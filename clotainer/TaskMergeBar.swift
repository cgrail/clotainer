import SwiftUI
import WorkspaceCore

/// The merge of the selected tasks, under the list of **Tasks**. It shows when a task has changes for the main checkout.
struct TaskMergeBar: View {
    @Environment(AppModel.self) private var model
    let tasks: [ProjectTask]
    let project: Project
    @AppStorage(Self.pushesKey) private var pushes = false

    /// The button of each task uses this setting too.
    static let pushesKey = "pushesAfterTaskMerge"
    static let help = "Commit the changes of the worktree and merge them into the main checkout. If there is a conflict, the main checkout stays as it is."

    var body: some View {
        let ready = tasks.filter(model.tasks.canMerge)
        let selected = ready.filter { model.tasks.selected.contains($0.id) }
        let isMerging = model.tasks.merging.contains(project.path)
        if let branch = project.mainCheckout.branch, !ready.isEmpty || isMerging {
            HStack(spacing: 12) {
                Button(selected.count == ready.count ? "Select None" : "Select All") {
                    let ids = ready.map(\.id)
                    if selected.count == ready.count { model.tasks.selected.subtract(ids) } else { model.tasks.selected.formUnion(ids) }
                }
                .buttonStyle(.cardAction)
                Text("\(selected.count) of \(ready.count) selected").foregroundStyle(.secondary).monospacedDigit()
                Spacer()
                if isMerging { ProgressView().controlSize(.small) }
                Toggle("Push", isOn: $pushes)
                    .toggleStyle(.checkbox)
                    .help("After the merge, push \(branch) one time. Before the merge, get the new commits of the remote.")
                Button(TaskMerge.title(count: selected.count, branch: branch, pushes: pushes), systemImage: "arrow.triangle.merge") {
                    Task { await model.merge(selected, into: project.mainCheckout, pushes: pushes) }
                }
                .buttonStyle(.filled)
                .controlSize(.small)
                .disabled(selected.isEmpty)
                .help(Self.help)
            }
            .disabled(isMerging)
        }
    }
}
