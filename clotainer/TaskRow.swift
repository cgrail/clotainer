import SwiftUI
import WorkspaceCore

/// One task with its state. A click shows the conversation with Claude Code.
struct TaskRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let task: ProjectTask
    @FocusState private var typesFollowUp: Bool

    var body: some View {
        let progress = model.tasks.progress(of: task)
        HStack(alignment: .top, spacing: 12) {
            Button { model.showConversation(of: task) } label: {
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
            .help(model.taskTarget(task).map { "Show the conversation with Claude Code in the folder \($0.name)" } ?? "The task has no worktree yet")
            if progress.isIdle {
                Button("Follow Up", systemImage: "arrowshape.turn.up.left", action: writeFollowUp)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Ask Claude Code a question about the task, or ask for a change")
            }
            Button("Remove Task", systemImage: "trash") { model.tasks.list.removeAll { $0.id == task.id } }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Remove the task from the list. Its worktree stays, and Claude Code continues.")
        }
        .contextMenu {
            Button("Show Conversation") { model.showConversation(of: task) }.disabled(model.taskTarget(task) == nil)
            Button("Follow Up", action: writeFollowUp).disabled(!progress.isIdle)
            Button("Show VS Code") { model.showTask(task, view: .editor) }.disabled(model.taskTarget(task) == nil)
            Button("Start Again") { model.startTask(task, .again) }.disabled(progress.isActive)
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
        if model.tasks.followUps[task.id] != nil, !model.tasks.starting.contains(task.id) { followUpField }
    }

    private var followUpField: some View {
        let text = Binding(get: { model.tasks.followUps[task.id] ?? "" }, set: { model.tasks.followUps[task.id] = $0 })
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            TextField("Ask a question or describe a change", text: text, axis: .vertical)
                .lineLimit(1...8)
                .textFieldStyle(.roundedBorder)
                .focused($typesFollowUp)
                .onSubmit { model.sendFollowUp(of: task) }
                .onExitCommand { model.tasks.followUps[task.id] = nil }
                .onAppear { typesFollowUp = true }
            Button("Cancel") { model.tasks.followUps[task.id] = nil }
            Button("Send") { model.sendFollowUp(of: task) }
                .disabled(!model.canSendFollowUp(of: task) || text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .help("Claude Code continues the conversation of the task (Return)")
        }
        .padding(.leading, 36)
    }

    private func writeFollowUp() {
        if model.tasks.followUps[task.id] == nil { model.tasks.followUps[task.id] = "" }
        typesFollowUp = true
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
struct Thumbnail: View {
    let file: URL

    var body: some View {
        AsyncImage(url: file) { $0.resizable().scaledToFill() } placeholder: { Color.secondary.opacity(0.1) }
            .frame(width: 72, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .contentShape(Rectangle())
    }
}
