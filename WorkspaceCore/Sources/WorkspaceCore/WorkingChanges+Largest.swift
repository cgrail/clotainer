import Foundation

/// The largest changes of a folder, for its row in the sidebar.
extension WorkingChanges {
    /// The most files that a row in the sidebar names.
    static let largestLimit = 3
    // shortcut: only the first 300 new files count their lines, because the sidebar asks after each change of a file. Cache the counts if people miss a file.
    static let newFileLimit = 300

    /// The files with the most added and removed lines. A binary file has no lines.
    /// The files that a tool writes come last: their changes are large, but say little.
    public func largest(of files: [ChangedFile], in path: String) async throws -> [ChangedFile] {
        guard !files.isEmpty else { return [] }
        var sizes = Self.parseNumStat(try await git(path, ["diff", "HEAD"] + GitHistory.plainDiffOptions + ["--numstat", "-z"]))
        for file in files.filter({ $0.status == "?" && !Self.isGenerated($0.path) }).prefix(Self.newFileLimit) {
            sizes[file.path] = Self.lineCount(ofNewFiles: [file.path], in: path)
        }
        func rank(_ file: ChangedFile) -> (Int, Int) { (Self.isGenerated(file.path) ? 0 : 1, sizes[file.path] ?? 0) }
        let sorted = files.sorted { rank($0) == rank($1) ? $0.path < $1.path : rank($0) > rank($1) }
        return Array(sorted.prefix(Self.largestLimit))
    }

    /// The text for the changed files that the sidebar does not name, for example "+50 other files". `nil` when it names all.
    public static func othersTitle(count: Int, named: Int) -> String? {
        let others = count - named
        guard others > 0 else { return nil }
        return "+\(others) other " + (others == 1 ? "file" : "files")
    }

    /// `true` for lock files, source maps and minified files, for example `package-lock.json`.
    static func isGenerated(_ path: String) -> Bool {
        let name = (path as NSString).lastPathComponent.lowercased()
        return ["package-lock.json", "npm-shrinkwrap.json", "pnpm-lock.yaml", "packages.lock.json", "package.resolved", "go.sum"].contains(name)
            || [".lock", ".lockb", ".lockfile", ".map", ".min.js", ".min.css"].contains { name.hasSuffix($0) }
    }

    /// Reads `--numstat -z`: added, removed and path with tabs between them. For a rename, the path is empty
    /// and the old and the new path follow. A binary file has "-" for its numbers.
    static func parseNumStat(_ output: String) -> [String: Int] {
        var fields = output.components(separatedBy: "\0")[...]
        var sizes: [String: Int] = [:]
        while let field = fields.popFirst() {
            let parts = field.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 3 else { continue }
            var path = parts[2]
            if path.isEmpty {
                _ = fields.popFirst()
                guard let newPath = fields.popFirst() else { break }
                path = newPath
            }
            sizes[path] = (Int(parts[0]) ?? 0) + (Int(parts[1]) ?? 0)
        }
        return sizes
    }
}
