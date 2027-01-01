import SwiftUI
import WorkspaceCore

/// The input for the next task of a project: the text with its attachments, and below it **+**, the results that the user
/// wants, the agent and the start button. Return or Tab starts the task.
struct TaskComposer: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var picksFiles = false
    @FocusState private var isFocused: Bool

    private struct Result: Identifiable {
        let title: String
        let systemImage: String
        let help: String
        let key: WritableKeyPath<TaskDraft, Bool>
        var id: String { title }
    }

    private static let results = [
        Result(title: "Build", systemImage: "hammer", help: "The app builds the project when Claude Code is done", key: \.wantsBuild),
        Result(title: "Unit Tests", systemImage: "checkmark.seal", help: "The app runs the unit tests when Claude Code is done, and measures the coverage", key: \.wantsTests),
        Result(title: "Screenshots", systemImage: "camera.viewfinder", help: "Claude Code makes screenshots of the result", key: \.wantsScreenshots)]

    private var draft: TaskDraft { model.tasks.drafts[project.path] ?? TaskDraft() }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 12) {
            if !draft.photos.isEmpty || !draft.files.isEmpty { attachments }
            TextField("Describe a task", text: binding(\.text), axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(2...10)
                .focused($isFocused)
                .onSubmit(start)
                .onKeyPress(.tab) {
                    // In an empty field, Tab goes to the next control.
                    guard draft.canStart else { return .ignored }
                    start()
                    return .handled
                }
            HStack(spacing: 8) {
                addMenu
                // In a narrow card, the results show only their icons.
                ViewThatFits(in: .horizontal) {
                    selectedResults.labelStyle(.titleAndIcon)
                    selectedResults.labelStyle(.iconOnly)
                }
                Spacer(minLength: 0)
                agentMenu
                Button(action: start) {
                    Image(systemName: "arrow.up.circle.fill").font(.title)
                        .foregroundStyle(draft.canStart ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                }
                    .buttonStyle(.plain)
                    .disabled(!draft.canStart)
                    .help("Start the task in a new worktree (Return)")
                    .accessibilityLabel("Start")
            }
        }
        .padding(12)
        .contentShape(shape)
        // A click next to the text also starts the input.
        .onTapGesture { isFocused = true }
        .overlay { shape.strokeBorder(isFocused ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator)) }
        .fileImporter(isPresented: $picksFiles, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
            if case .success(let files) = result { Task { await model.addAttachments(files, projectPath: project.path) } }
        }
        if let message = draft.message { Text(message).foregroundStyle(theme.danger) }
    }

    private var addMenu: some View {
        Menu {
            Group {
                Button("Add Attachments…", systemImage: "paperclip") { picksFiles = true }
                Divider()
                ForEach(Self.results) { result in
                    Toggle(result.title, systemImage: result.systemImage, isOn: binding(result.key))
                }
            }
            .labelStyle(.titleAndIcon)
        } label: {
            Image(systemName: "plus").frame(width: 28, height: 28).hoverFill()
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Add attachments, or select the results that you want. You can also drop files on the card.")
        .accessibilityLabel("Add")
    }

    private var selectedResults: some View {
        HStack(spacing: 6) {
            ForEach(Self.results.filter { draft[keyPath: $0.key] }) { result in
                Button { binding(result.key).wrappedValue = false } label: {
                    HStack(spacing: 4) {
                        Label(result.title, systemImage: result.systemImage)
                        Image(systemName: "xmark").imageScale(.small).foregroundStyle(.secondary)
                    }
                    .font(.callout)
                    .lineLimit(1)
                    .padding(.horizontal, 8).frame(height: Metrics.smallControlHeight)
                    .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(result.help + ". Click to remove it.")
                .accessibilityLabel("Remove \(result.title)")
            }
        }
    }

    private var agentMenu: some View {
        Menu {
            Picker("Agent", selection: binding(\.agent)) {
                ForEach(TaskAgent.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Text(draft.agent.title)
                Image(systemName: "chevron.down").imageScale(.small)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8).frame(height: 28)
            .hoverFill()
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("The agent that works on the task. Claude uses the model of your Claude Code settings.")
    }

    private var attachments: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                let photos = draft.photos.map { ProjectTask.photoFolder.appendingPathComponent($0) }
                ForEach(photos, id: \.self) { photo in
                    Button { model.tasks.imagePreview = ImagePreview(files: photos, shown: photo) } label: { Thumbnail(file: photo) }
                        .help("Show the photo")
                        .accessibilityLabel("Show Photo")
                        .overlay(alignment: .topTrailing) {
                            Button { remove(photo.lastPathComponent, from: \.photos) } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.6))
                                    .padding(3).contentShape(Rectangle())
                            }
                            .help("Remove the photo from the task")
                            .accessibilityLabel("Remove Photo")
                        }
                }
                ForEach(draft.files, id: \.self) { name in
                    let title = ProjectTask.title(ofFile: name)
                    Button { remove(name, from: \.files) } label: {
                        Label(title, systemImage: "doc")
                            .lineLimit(1).truncationMode(.middle)
                            .padding(.horizontal, 12)
                            .frame(maxWidth: 200).frame(height: 48)
                            .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.itemRadius, style: .continuous))
                    }
                    .help("Remove \(title) from the task")
                    .accessibilityLabel("Remove \(title)")
                }
            }
            .buttonStyle(.plain)
        }
        .scrollIndicators(.hidden)
    }

    private func remove(_ name: String, from key: WritableKeyPath<TaskDraft, [String]>) {
        model.tasks.drafts[project.path]?[keyPath: key].removeAll { $0 == name }
    }

    private func binding<Value>(_ key: WritableKeyPath<TaskDraft, Value>) -> Binding<Value> {
        Binding(get: { draft[keyPath: key] }, set: { model.tasks.drafts[project.path, default: TaskDraft()][keyPath: key] = $0 })
    }

    private func start() {
        model.startDraft(of: project)
        isFocused = true
    }
}
