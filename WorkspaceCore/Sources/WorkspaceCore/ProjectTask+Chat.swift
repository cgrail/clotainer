import Foundation

extension ProjectTask {
    /// The Claude Code folders with the conversations of the tasks: first the one of the sandboxes, then the one of the Mac.
    public static var claudeFolders: [String] {
        [SharedFolders.standard.path(of: SharedFolders.claude), NSHomeDirectory() + "/.claude"]
    }

    /// The texts of the user and of Claude in the saved conversation, without the tool calls. `nil` when the app does not find it,
    /// for example in a VM. A sandbox can write the file, so show the texts only as text, without images.
    public func chat(claudeFolders: [String] = claudeFolders) -> [ClaudeChat.Message]? {
        guard let conversationID else { return nil }
        let name = conversationID.uuidString.lowercased() + ".jsonl"
        for folder in claudeFolders {
            // The user can have a link to the folder. Below it, a sandbox could make a link to a secret of the Mac.
            guard let root = realpath(folder, nil) else { continue }
            defer { free(root) }
            let projects = String(cString: root) + "/projects"
            // The ID is unique, so the app does not need to know how Claude Code names the folder of a worktree.
            for project in (try? FileManager.default.contentsOfDirectory(atPath: projects)) ?? [] {
                if let data = Self.readConversation("\(projects)/\(project)/\(name)") { return messages(in: data) }
            }
        }
        return nil
    }

    /// The end of a normal file on a path without links. A pipe does not block the app.
    /// shortcut: reads the last 64 MB, show older messages when a task has a longer conversation.
    private static func readConversation(_ path: String) -> Data? {
        let descriptor = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW_ANY)
        guard descriptor >= 0 else { return nil }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        let limit = 64_000_000
        try? file.seek(toOffset: UInt64(max(0, Int(info.st_size) - limit)))
        return try? file.read(upToCount: limit) ?? Data()
    }

    /// One line is one JSON object. Claude Code can write the last line now, so the app leaves out a line that it cannot read.
    private func messages(in data: Data) -> [ClaudeChat.Message] {
        data.split(separator: UInt8(ascii: "\n")).compactMap { line in
            guard let entry = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
                  let type = entry["type"] as? String, type == "user" || type == "assistant",
                  // Texts of Claude Code itself and of its subagents.
                  !["isMeta", "isSidechain", "isCompactSummary"].contains(where: { entry[$0] as? Bool == true }),
                  let content = (entry["message"] as? [String: Any])?["content"] else { return nil }
            let blocks = content as? [[String: Any]] ?? []
            let text = (content as? String ?? blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }
                .joined(separator: "\n\n")).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            if type == "assistant" { return .init(role: entry["isApiErrorMessage"] as? Bool == true ? .error : .claude, text: text) }
            // Claude Code saves its own notes for Claude as texts of the user, in such a tag.
            guard ProjectFile.match("^<(command-|local-command-|system-reminder|agent-message|task-notification)", in: text) == nil else { return nil }
            return .init(role: .user, text: typedText(text))
        }
    }

    /// The text that the user typed in the app, in place of the prompt that names its file. See `command`.
    private func typedText(_ prompt: String) -> String {
        if prompt == Self.prompt(.first) { return text }
        guard let file = ProjectFile.match(#"^Do the follow-up in \.clotainer/(follow-up-[0-9a-f]{8}\.md) of the task"#, in: prompt),
              let worktreePath, let followUp = ProjectFile.read("\(worktreePath)/\(Self.folderName)/\(file)") else { return prompt }
        return followUp.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
