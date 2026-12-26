import CoreServices
import Foundation

/// Reports the files that change in a folder and its subfolders, also when a container writes them.
/// It stops when nothing holds it anymore.
public final class FolderWatcher: @unchecked Sendable {
    public let path: String
    private var stream: FSEventStreamRef?

    /// The stream owns this object, so a last report can still use it while the watcher goes away.
    private final class Handler {
        let path: String
        let realPath: String
        let report: @Sendable ([String]) -> Void

        init(path: String, report: @escaping @Sendable ([String]) -> Void) {
            self.path = path
            // macOS reports paths without links, but the rest of the app uses `path`.
            let resolved = realpath(path, nil)
            realPath = resolved.map { String(cString: $0) } ?? path
            free(resolved)
            self.report = report
        }
    }

    /// Calls `report` on a background queue with the paths of the changed files: at once, then at most one time in `latency` seconds.
    public init(path: String, latency: TimeInterval = 1, report: @escaping @Sendable ([String]) -> Void) {
        self.path = path
        let handler = Handler(path: path, report: report)
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passRetained(handler).toOpaque(), retain: nil,
                                           release: { $0.map { Unmanaged<Handler>.fromOpaque($0).release() } }, copyDescription: nil)
        stream = FSEventStreamCreate(nil, { _, info, count, paths, _, _ in
            guard let info else { return }
            let handler = Unmanaged<Handler>.fromOpaque(info).takeUnretainedValue()
            let names = paths.assumingMemoryBound(to: UnsafePointer<CChar>.self)
            handler.report((0..<count).map { index in
                let name = String(cString: names[index])
                return name.hasPrefix(handler.realPath) ? handler.path + name.dropFirst(handler.realPath.count) : name
            })
        }, &context, [handler.realPath] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency,
        FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer))
        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "FolderWatcher"))
        FSEventStreamStart(stream)
    }

    deinit {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}

extension WorkspaceSnapshot {
    /// The paths of all main checkouts and worktrees.
    public var folderPaths: [String] {
        projects.flatMap { [$0.mainCheckout] + $0.worktrees }.map(\.path)
    }

    /// The folders whose list of changed files can be different after a change of the files in `paths`.
    /// In `.git`, only the index and HEAD matter. They are there for all worktrees of the project.
    public func folders(changedBy paths: [String]) -> Set<String> {
        let gitPaths = paths.filter { $0.contains("/.git/") }
        let filePaths = paths.filter { !$0.contains("/.git/") }
        let stagePaths = gitPaths.filter { $0.hasSuffix("/index") || $0.hasSuffix("/HEAD") }
        var folders = Set(folderPaths.filter { folder in filePaths.contains { $0.hasPrefix(folder + "/") } })
        for project in projects where stagePaths.contains(where: { $0.hasPrefix(project.path + "/") }) {
            folders.formUnion(([project.mainCheckout] + project.worktrees).map(\.path))
        }
        return folders
    }
}
