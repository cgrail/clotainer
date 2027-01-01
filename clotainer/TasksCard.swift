import SwiftUI
import UniformTypeIdentifiers
import WorkspaceCore

/// The tasks of a project, with a field for the next one. Return or Tab starts the task: Claude Code works on it in a new worktree.
struct TasksCard: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var picksPhotos = false
    @AppStorage("showsTaskGraph") private var showsGraph = true
    @FocusState private var fieldFocused: Bool

    private var tasks: [ProjectTask] { model.tasks.list.filter { $0.projectPath == project.path } }
    private var draft: TaskDraft { model.tasks.drafts[project.path] ?? TaskDraft() }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader("Tasks", systemImage: "checklist", count: tasks.count) {
                if !tasks.isEmpty {
                    Toggle("Graph", systemImage: "arrow.triangle.branch", isOn: $showsGraph)
                        .toggleStyle(.button)
                        .help(showsGraph ? "Hide the graph of the branches" : "Show the branches of the tasks as a graph")
                }
            }
            if showsGraph, let branch = project.mainCheckout.branch { TaskGraph(tasks: tasks, main: branch) }
            ForEach(tasks) { task in
                TaskRow(task: task, project: project)
                Divider()
            }
            TaskMergeBar(tasks: tasks, project: project)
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
