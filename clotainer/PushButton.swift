import SwiftUI
import WorkspaceCore

/// **Push** for the branch of `target`, with the number of commits that the remote does not have.
/// It does not show when the branch has nothing to push.
struct PushButton: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    /// The main action of its page. In **Git**, the commit button is.
    var isPrimary = false
    /// The parent keeps it, because the button is a new view when the row changes its layout.
    @Binding var isPushing: Bool

    var body: some View {
        let sync = model.branchSyncs[target.path]
        if let detail = BranchSync.pushDetail(sync) {
            ActionButton(title: "Push", systemImage: "arrow.up", count: sync?.ahead ?? 0, isBusy: isPushing) {
                isPushing = true
                Task {
                    await model.push(target)
                    isPushing = false
                }
            }
            .buttonStyle(isPrimary ? .filled : .outlined)
            .help(detail + (sync == nil ? ". Push it to origin." : ". Push them to the upstream branch."))
        }
    }
}
