import SwiftUI
import WorkspaceCore

/// The tasks of a project, with a field for the next one. Return or Tab starts the task: Claude Code works on it in a new worktree.
struct TasksCard: View {
    @Environment(AppModel.self) private var model
    let project: Project
    @AppStorage("showsTaskGraph") private var showsGraph = true

    private var tasks: [ProjectTask] { model.tasks.list.filter { $0.projectPath == project.path } }

    var body: some View {
        CardStack(spacing: 12) {
            CardHeader("Tasks", systemImage: "checklist", count: tasks.count) {
                if !tasks.isEmpty, !model.settings.pageLayout[isCollapsed: PageItem.tasks.rawValue] {
                    Button(showsGraph ? "Hide Graph" : "Show Graph") { showsGraph.toggle() }
                        .buttonStyle(.cardAction)
                        .help(showsGraph ? "Hide the graph of the branches" : "Show the branches of the tasks as a graph")
                }
            }
            if showsGraph, let branch = project.mainCheckout.branch { TaskGraph(tasks: tasks, main: branch) }
            ForEach(tasks) { task in
                TaskRow(task: task, project: project)
                Divider()
            }
            TaskMergeBar(tasks: tasks, project: project)
            TaskComposer(project: project)
            Text("Return or Tab starts the task. Claude Code works on it in a new worktree, in the default sandbox of the project.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .dropDestination(for: URL.self) { files, _ in
            Task { await model.addAttachments(files, projectPath: project.path) }
            return true
        }
    }
}
