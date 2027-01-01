import SwiftUI
import WorkspaceCore

/// **Chat** of a task: the saved conversation with Claude Code and the screenshots. It needs no sandbox, so it also shows when the terminal cannot open.
/// A sub view of the page with **Tasks**, with **Back** in the toolbar.
struct TaskChatView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let task: ProjectTask
    /// `nil` when the app does not find the conversation.
    @State private var messages: [ClaudeChat.Message]?
    @State private var isLoading = true

    private static let screenshotSize = CGSize(width: 180, height: 120)

    var body: some View {
        let progress = model.tasks.progress(of: task)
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
                            if !progress.screenshots.isEmpty {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.screenshotSize.width), spacing: 8, alignment: .leading)],
                                          alignment: .leading, spacing: 8) {
                                    ScreenshotButtons(paths: progress.screenshots, size: Self.screenshotSize)
                                }
                            }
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
                Divider()
                terminalBar(progress).padding(.horizontal, margin).padding(.vertical, 12)
            }
        }
        .background(theme.cardPage)
        // Reads the conversation again when the state changes, and every 3 seconds while Claude Code works.
        .task(id: progress.state) {
            let task = task
            repeat {
                let new = await Task.detached { task.chat() }.value
                // Each read makes new IDs. Without a new text, the selection of the user stays.
                if new?.map(\.text) != messages?.map(\.text) { messages = new }
                isLoading = false
                guard progress.isActive, !progress.isIdle else { return }
                try? await Task.sleep(for: .seconds(3))
            } while !Task.isCancelled
        }
    }

    private var header: some View {
        PageHeader("Chat", systemImage: "bubble.left", details: {
            Text(verbatim: task.text).foregroundStyle(.secondary).lineLimit(2)
        })
    }

    private func terminalBar(_ progress: TaskProgress) -> some View {
        HStack(spacing: 8) {
            // The last message already says what Claude did.
            if progress.state != .ready {
                TaskStateIcon(state: progress.state)
                Text(verbatim: progress.detail).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 8)
            Button(progress.isIdle ? "Continue in Terminal" : "Show Terminal", systemImage: "terminal") { model.showConversation(of: task) }
                .disabled(model.taskTarget(task) == nil)
                .help(model.taskTarget(task) == nil ? "The task has no worktree" : "Show Claude Code in the terminal of the worktree, to answer it or to see each step")
        }
    }
}
