import SwiftUI
import WorkspaceCore

/// One task with its state. A click shows the conversation with Claude Code.
struct TaskRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let task: ProjectTask
    let project: Project
    @AppStorage(TaskMergeBar.pushesKey) private var pushes = false
    @FocusState private var typesFollowUp: Bool

    var body: some View {
        let progress = model.tasks.progress(of: task)
        HStack(alignment: .top, spacing: 12) {
            if model.tasks.canMerge(task) {
                Toggle("Select for a Merge", isOn: isSelected)
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .help("Select the task, to merge it together with others")
            }
            Button { model.showConversation(of: task) } label: {
                HStack(alignment: .top, spacing: 12) {
                    TaskStateIcon(state: progress.state).frame(width: 24, height: 20)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(task.text).fontWeight(.medium).lineLimit(2)
                        // Claude wrote the text, so it is plain text without links.
                        Text(verbatim: progress.detail).foregroundStyle(progress.state == .ready ? .primary : .secondary).lineLimit(4)
                        branchLine
                        results(progress)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(model.taskTarget(task).map { "Show the conversation with Claude Code in the folder \($0.name)" } ?? "The task has no worktree yet")
            if progress.state == .ready, model.tasks.canMerge(task), model.tasks.selected.isEmpty, let branch = project.mainCheckout.branch {
                Button(TaskMerge.title(count: 1, branch: branch, pushes: pushes), systemImage: "arrow.triangle.merge") {
                    Task { await model.merge([task], into: project.mainCheckout, pushes: pushes) }
                }
                .controlSize(.small)
                .disabled(model.tasks.merging.contains(project.path))
                .help(TaskMergeBar.help)
            }
            if task.conversationID != nil {
                Button("Show Chat", systemImage: "bubble.left") { model.tasks.chatID = task.id }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.icon)
                    .foregroundStyle(.secondary)
                    .help("Read the saved conversation with Claude Code, without the sandbox")
            }
            if progress.isIdle {
                Button("Follow Up", systemImage: "arrowshape.turn.up.left", action: writeFollowUp)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.icon)
                    .foregroundStyle(.secondary)
                    .help("Ask Claude Code a question about the task, or ask for a change")
            }
            Button("Remove Task", systemImage: "trash") { model.tasks.list.removeAll { $0.id == task.id } }
                .labelStyle(.iconOnly)
                .buttonStyle(.icon)
                .foregroundStyle(.secondary)
                .help("Remove the task from the list. Its worktree stays, and Claude Code continues.")
        }
        .contextMenu {
            Button("Show Conversation") { model.showConversation(of: task) }.disabled(model.taskTarget(task) == nil)
            Button("Show Chat") { model.tasks.chatID = task.id }.disabled(task.conversationID == nil)
            Button("Follow Up", action: writeFollowUp).disabled(!progress.isIdle)
            Button("Show VS Code") { model.showTask(task, view: .editor) }.disabled(model.taskTarget(task) == nil)
            Button("Start Again") { model.startTask(task, .again) }.disabled(progress.isActive)
        }
        if !progress.screenshots.isEmpty {
            let files = progress.screenshots.map { URL(fileURLWithPath: $0) }
            HStack(spacing: 8) {
                ForEach(files, id: \.self) { file in
                    Button { model.tasks.imagePreview = ImagePreview(files: files, shown: file) } label: { Thumbnail(file: file) }
                        .buttonStyle(.plain)
                        .help("Show \(file.lastPathComponent)")
                        .accessibilityLabel("Show \(file.lastPathComponent)")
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
                .buttonStyle(.filled)
                .disabled(!model.canSendFollowUp(of: task) || text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .help("Claude Code continues the conversation of the task (Return)")
        }
        .controlSize(.small)
        .padding(.leading, 36)
    }

    private func writeFollowUp() {
        if model.tasks.followUps[task.id] == nil { model.tasks.followUps[task.id] = "" }
        typesFollowUp = true
    }

    private var isSelected: Binding<Bool> {
        Binding(get: { model.tasks.selected.contains(task.id) },
                set: { if $0 { model.tasks.selected.insert(task.id) } else { model.tasks.selected.remove(task.id) } })
    }

    @ViewBuilder
    private var branchLine: some View {
        if let target = model.taskTarget(task), let branch = model.tasks.branches[task.id] {
            HStack(spacing: 8) {
                Text(target.branch ?? "detached").font(.callout.monospaced()).lineLimit(1).truncationMode(.middle)
                if model.tasks.isMerged(task) {
                    Label("Merged into \(project.mainCheckout.branch ?? "the main checkout")", systemImage: "arrow.triangle.merge")
                        .foregroundStyle(theme.success)
                } else {
                    Text(branch.detail).font(.callout.monospacedDigit())
                }
            }
            .font(.callout)
            .foregroundStyle(.secondary)
        }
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

/// What Claude Code does with a task, in the list and in the graph of **Tasks**.
struct TaskStateIcon: View {
    @Environment(\.theme) private var theme
    let state: TaskProgress.State

    var body: some View {
        switch state {
        case .starting, .working, .checking: ProgressView().controlSize(.small).accessibilityLabel("Working")
        case .question: symbol("questionmark.circle.fill", theme.warning, "Question")
        case .ready: symbol("checkmark.circle.fill", theme.success, "Ready")
        case .stopped: symbol("pause.circle", .secondary, "Stopped")
        case .failed: symbol("exclamationmark.triangle.fill", theme.danger, "Failed")
        }
    }

    private func symbol(_ name: String, _ color: Color, _ label: String) -> some View {
        Image(systemName: name).font(.title3).foregroundStyle(color).accessibilityLabel(label)
    }
}

/// A small picture of an image file on the Mac.
struct Thumbnail: View {
    let file: URL

    var body: some View {
        AsyncImage(url: file) { $0.resizable().scaledToFill() } placeholder: { Color.secondary.opacity(0.1) }
            .frame(width: 72, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous))
            .contentShape(Rectangle())
    }
}
