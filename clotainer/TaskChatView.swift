import SwiftUI
import WorkspaceCore

/// **Chat** of a task: the saved conversation with Claude Code. It needs no sandbox, so it also shows when the terminal cannot open.
/// A sub view of the page with **Tasks**, with **Back** in the toolbar.
struct TaskChatView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let task: ProjectTask
    /// `nil` when the app does not find the conversation.
    @State private var messages: [ClaudeChat.Message]?
    @State private var isLoading = true

    var body: some View {
        GeometryReader { geometry in
            // The same width as the chat of **Claude**.
            let margin = max(Metrics.pagePadding, (geometry.size.width - 760) / 2)
            VStack(spacing: 0) {
                header.padding(.horizontal, margin).padding(.vertical, Metrics.pagePadding)
                Divider()
                if let messages, !messages.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: Metrics.groupGap) {
                            // Each read makes new IDs, and the place of a message stays.
                            ForEach(Array(messages.enumerated()), id: \.offset) { ChatMessageRow(message: $0.element) }
                        }
                        .padding(.vertical, Metrics.pagePadding)
                    }
                    .contentMargins(.horizontal, margin, for: .scrollContent)
                    .defaultScrollAnchor(.bottom)
                } else if isLoading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentUnavailableView("No Conversation", systemImage: "bubble.left",
                                           description: Text("The app finds no saved conversation of this task. The conversation of a task in a VM is only in the VM."))
                }
            }
        }
        .background(theme.cardPage)
        // Reads the conversation again when Claude Code starts or ends its work.
        .task(id: model.tasks.progress(of: task).state) {
            let task = task
            messages = await Task.detached { task.chat() }.value
            isLoading = false
        }
    }

    private var header: some View {
        PageHeader("Chat", systemImage: "bubble.left", details: {
            Text(verbatim: task.text).foregroundStyle(.secondary).lineLimit(2)
        }, trailing: {
            Button("Show Terminal", systemImage: "terminal") {
                model.tasks.chatID = nil
                model.showConversation(of: task)
            }
            .disabled(model.taskTarget(task) == nil)
            .help(model.taskTarget(task) == nil ? "The task has no worktree" : "Continue the conversation in the terminal of the worktree")
        })
    }
}
