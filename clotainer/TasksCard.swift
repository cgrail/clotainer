import SwiftUI
import UniformTypeIdentifiers
import WorkspaceCore

/// The tasks of a project, with a field for the next one. Return or Tab starts the task: Claude Code works on it in a new worktree.
struct TasksCard: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var picksPhotos = false
    @FocusState private var fieldFocused: Bool

    private var tasks: [ProjectTask] { model.tasks.list.filter { $0.projectPath == project.path } }
    private var draft: TaskDraft { model.tasks.drafts[project.path] ?? TaskDraft() }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader("Tasks", systemImage: "checklist", count: tasks.count) { EmptyView() }
            ForEach(tasks) { task in
                TaskRow(task: task)
                Divider()
            }
            field
            if !draft.photos.isEmpty { photos }
            if let message = draft.message { Text(message).foregroundStyle(theme.danger) }
            Text("Return or Tab starts the task. Claude Code works on it in a new worktree, in the default sandbox of the project.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .dropDestination(for: URL.self) { files, _ in
            add(files)
            return true
        }
        .fileImporter(isPresented: $picksPhotos, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            if case .success(let files) = result { add(files) }
        }
    }

    private var field: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            TextField("Describe a task", text: binding(\.text), axis: .vertical)
                .lineLimit(1...8)
                .textFieldStyle(.roundedBorder)
                .focused($fieldFocused)
                .onSubmit(start)
                .onKeyPress(.tab) {
                    // In an empty field, Tab goes to the next control.
                    guard draft.canStart else { return .ignored }
                    start()
                    return .handled
                }
            Button("Add Photos…", systemImage: "photo.badge.plus") { picksPhotos = true }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Add photos to the task. You can also drop them on the card.")
            Toggle("Screenshots", isOn: binding(\.wantsScreenshots))
                .toggleStyle(.checkbox)
                .help("Ask Claude Code for screenshots of the result")
            Button("Start", action: start)
                .disabled(!draft.canStart)
                .help("Start the task in a new worktree (Return)")
        }
    }

    private var photos: some View {
        HStack(spacing: 8) {
            ForEach(draft.photos, id: \.self) { name in
                Button { model.tasks.drafts[project.path]?.photos.removeAll { $0 == name } } label: {
                    Thumbnail(file: ProjectTask.photoFolder.appendingPathComponent(name))
                }
                .buttonStyle(.plain)
                .help("Remove the photo from the task")
                .accessibilityLabel("Remove Photo")
            }
        }
    }

    private func binding<Value>(_ key: WritableKeyPath<TaskDraft, Value>) -> Binding<Value> {
        Binding(get: { draft[keyPath: key] }, set: { model.tasks.drafts[project.path, default: TaskDraft()][keyPath: key] = $0 })
    }

    private func add(_ files: [URL]) {
        Task { await model.addPhotos(files, projectPath: project.path) }
    }

    private func start() {
        model.startDraft(of: project)
        fieldFocused = true
    }
}

/// One task with its state. A click shows its worktree.
private struct TaskRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let task: ProjectTask

    var body: some View {
        let progress = model.tasks.progress(of: task)
        HStack(alignment: .top, spacing: 12) {
            Button { model.showTask(task) } label: {
                HStack(alignment: .top, spacing: 12) {
                    icon(progress.state).frame(width: 24, height: 20)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(task.text).fontWeight(.medium).lineLimit(2)
                        // Claude wrote the text, so it is plain text without links.
                        Text(verbatim: progress.detail).foregroundStyle(.secondary).lineLimit(4)
                        results(progress)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(model.taskTarget(task).map { "Show the folder \($0.name)" } ?? "The task has no worktree yet")
            Button("Remove Task", systemImage: "trash") { model.tasks.list.removeAll { $0.id == task.id } }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Remove the task from the list. Its worktree stays, and Claude Code continues.")
        }
        .contextMenu {
            Button("Show VS Code") { model.showTask(task, view: .editor) }.disabled(model.taskTarget(task) == nil)
            Button("Start Again") { model.startTask(task) }.disabled(progress.isActive)
        }
        if !progress.screenshots.isEmpty {
            HStack(spacing: 8) {
                ForEach(progress.screenshots, id: \.self) { path in
                    let file = URL(fileURLWithPath: path)
                    Button { NSWorkspace.shared.activateFileViewerSelecting([file]) } label: { Thumbnail(file: file) }
                        .buttonStyle(.plain)
                        .help("Show \(file.lastPathComponent) in the Finder")
                        .accessibilityLabel("Show \(file.lastPathComponent) in the Finder")
                }
            }
            .padding(.leading, 36)
        }
    }

    @ViewBuilder
    private func icon(_ state: TaskProgress.State) -> some View {
        switch state {
        case .starting, .working: ProgressView().controlSize(.small).accessibilityLabel("Working")
        case .question: symbol("questionmark.circle.fill", theme.warning, "Question")
        case .ready: symbol("checkmark.circle.fill", theme.success, "Ready")
        case .stopped: symbol("pause.circle", .secondary, "Stopped")
        case .failed: symbol("exclamationmark.triangle.fill", theme.danger, "Failed")
        }
    }

    private func symbol(_ name: String, _ color: Color, _ label: String) -> some View {
        Image(systemName: name).font(.title3).foregroundStyle(color).accessibilityLabel(label)
    }

    @ViewBuilder
    private func results(_ progress: TaskProgress) -> some View {
        HStack(spacing: 6) {
            if let build = progress.buildSucceeded { Text(build ? "Build OK" : "Build failed").chip(build ? theme.success : theme.danger) }
            if let tests = progress.testsSucceeded { Text(tests ? "Tests OK" : "Tests failed").chip(tests ? theme.success : theme.danger) }
            if let coverage = progress.coverage { Text("Coverage \(coverage, format: .number.precision(.fractionLength(0...1)))%").chip() }
        }
    }
}

/// A small picture of an image file on the Mac.
private struct Thumbnail: View {
    let file: URL

    var body: some View {
        AsyncImage(url: file) { $0.resizable().scaledToFill() } placeholder: { Color.secondary.opacity(0.1) }
            .frame(width: 72, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .contentShape(Rectangle())
    }
}
