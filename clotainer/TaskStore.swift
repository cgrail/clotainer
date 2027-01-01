import Foundation
import Observation
import WorkspaceCore

/// The task that the user types now. It stays when the user looks at another page.
struct TaskDraft {
    var text = ""
    /// The names of the photos in `ProjectTask.photoFolder`.
    var photos: [String] = []
    /// The names of the other files in the same folder.
    var files: [String] = []
    var wantsBuild = true
    var wantsTests = true
    var wantsScreenshots = false
    var agent = TaskAgent.claude
    /// Why a file was not added.
    var message: String?

    var canStart: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The draft after the start of this one: it keeps the agent and the results that the user selected.
    var next: TaskDraft {
        TaskDraft(wantsBuild: wantsBuild, wantsTests: wantsTests, wantsScreenshots: wantsScreenshots, agent: agent)
    }
}

/// The screenshots of a task in the sub view that shows one of them large.
struct ScreenshotPreview: Equatable {
    let files: [URL]
    var index: Int
}

/// The tasks of all projects and what Claude Code does with them. `AppModel+Tasks.swift` starts them.
@MainActor
@Observable
final class TaskStore {
    var list = ProjectTask.load() {
        didSet { try? ProjectTask.save(list) }
    }
    /// The draft of each project, by project path.
    var drafts: [String: TaskDraft] = [:]
    /// The follow-up that the user types now, by task ID. It stays when the start fails.
    var followUps: [UUID: String] = [:]
    /// The last read of the files of each task. See `AppModel.readTaskProgress`.
    var progress: [UUID: TaskProgress] = [:]
    /// How the branch of each task stands against the main checkout. See `AppModel.readTaskBranches`.
    var branches: [UUID: TaskBranch] = [:]
    /// The tasks that the user selected for a merge.
    var selected: Set<UUID> = []
    /// The screenshots that show in place of the page. See `AppModel.shownScreenshots`.
    var screenshots: ScreenshotPreview?
    /// The projects with a merge that runs now, by path.
    var merging: Set<String> = []
    /// The tasks whose worktree or sandbox starts now.
    var starting: Set<UUID> = []
    /// The terminal pane of Claude Code of each task, by task ID.
    @ObservationIgnored var panes: [UUID: String] = [:]
    /// The last start of Claude Code of each task, by task ID.
    @ObservationIgnored var starts: [UUID: TaskStart] = [:]
    /// The last start of a worktree. The next one waits for it, so that two tasks do not get the same branch.
    @ObservationIgnored var lastStart: Task<Void, Never>?

    init() { ProjectTask.deleteUnusedPhotos(tasks: list) }

    func progress(of task: ProjectTask) -> TaskProgress {
        if starting.contains(task.id) { return TaskProgress(.starting) }
        if let error = task.error { return TaskProgress(.failed(error)) }
        return progress[task.id] ?? TaskProgress(.stopped)
    }

    /// `true` when the task has changes for the main checkout and Claude Code does not work on it.
    func canMerge(_ task: ProjectTask) -> Bool {
        progress(of: task).isIdle && branches[task.id]?.hasWork == true
    }

    /// `true` when the main checkout has all changes of the task.
    func isMerged(_ task: ProjectTask) -> Bool {
        task.wasMerged == true && branches[task.id]?.hasWork != true
    }

    /// `true` while a terminal of a task starts in the worktree `path`.
    func opensTerminal(path: String) -> Bool {
        list.contains { $0.worktreePath == path && starting.contains($0.id) }
    }

    func update(_ id: UUID, _ change: (inout ProjectTask) -> Void) {
        if let index = list.firstIndex(where: { $0.id == id }) { change(&list[index]) }
    }
}
