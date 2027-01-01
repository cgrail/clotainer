import Foundation
import UniformTypeIdentifiers

/// Who works on a task: Claude Code with one of its models. Keep each case, because the saved tasks have its name.
public enum TaskAgent: String, Codable, CaseIterable, Sendable {
    /// The model of the Claude Code settings of the user.
    case claude
    case fable, opus, sonnet, haiku

    /// Claude Code has no command that lists its models, so a new version needs a change here.
    private var version: String? {
        switch self {
        case .claude: nil
        case .fable: "5.2"
        case .opus: "5.6"
        case .sonnet: "5.6"
        case .haiku: "5.5"
        }
    }

    public var title: String { version.map { "Claude \(rawValue.capitalized) \($0)" } ?? "Claude" }

    /// The exact model, like `claude-opus-5-6`, so that the task runs with the version of the title.
    var arguments: [String] { version.map { ["--model", "claude-\(rawValue)-" + $0.replacing(".", with: "-")] } ?? [] }
}

/// A file that the user added to a task, with its name in `ProjectTask.photoFolder`.
public enum TaskAttachment: Equatable, Sendable {
    /// An image that the app converted, so that Claude can see it.
    case photo(String)
    case file(String)
}

extension ProjectTask {
    /// Copies `file` into `folder`. An image becomes a photo, if the Mac can convert it.
    public static func attach(_ file: URL, to folder: URL = photoFolder, runner: CommandRunner) async throws -> TaskAttachment {
        // Not a link: a container can write one that points to a secret of the Mac, and the task would give it to the sandbox.
        guard ProjectFile.readStart(file.path) != nil else { throw ProjectTaskError.notAFile(file.lastPathComponent) }
        if UTType(filenameExtension: file.pathExtension)?.conforms(to: .image) == true,
           let photo = try? await addPhoto(file, to: folder, runner: runner) { return .photo(photo) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The name goes into the text for Claude, so it has only simple characters.
        let safe = String(file.lastPathComponent.map { $0.isLetter || $0.isNumber || "._-".contains($0) ? $0 : "-" }.suffix(60))
        let name = UUID().uuidString + "-" + safe
        try FileManager.default.copyItem(at: file, to: folder.appendingPathComponent(name))
        return .file(name)
    }

    /// The name of a file without the ID that `attach` adds.
    public static func title(ofFile name: String) -> String { String(name.dropFirst(UUID().uuidString.count + 1)) }

    /// The path of the file at `index` in the folder of the task. The number keeps two files with the same name apart.
    static func path(ofFile name: String, at index: Int) -> String { "files/\(index + 1)-" + title(ofFile: name) }

    /// Saves the image `file` as a JPEG of at most 2000 pixels in `folder` and returns its name. Claude cannot read each format, like HEIC.
    static func addPhoto(_ file: URL, to folder: URL, runner: CommandRunner) async throws -> String {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString + ".jpg"
        try await runner.runChecked("sips", ["-s", "format", "jpeg", "-Z", "2000", file.path, "--out", folder.appendingPathComponent(name).path])
        return name
    }

    /// Deletes the photos and files that no task of `tasks` has, for example of a deleted task.
    public static func deleteUnusedPhotos(tasks: [ProjectTask], folder: URL = photoFolder) {
        let used = Set(tasks.flatMap { $0.photos + ($0.files ?? []) })
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where !used.contains(name) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}
