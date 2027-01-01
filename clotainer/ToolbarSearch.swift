import SwiftUI
import WorkspaceCore

/// The search field at the right of the toolbar, in the shape of the fields of VS Code.
/// It is not `.searchable`, because the toolbar always draws that one as a capsule.
/// The results of **Open Quickly** show below the field, as its suggestions. ↑ and ↓ select, ↩ opens.
/// ⌘G shows the same search in the middle of the window. In a narrow window, a button for it replaces the field.
struct ToolbarSearch: View {
    /// The width of the content column. The toolbar does not make the field smaller itself.
    let contentWidth: CGFloat
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var search = QuickOpenSearch()
    /// The most results below the field. Type more to find the others.
    private static let limit = 12

    var body: some View {
        if let width = QuickOpen.toolbarFieldWidth(contentWidth: contentWidth) {
            field.frame(width: width)
        } else {
            Button { model.showsQuickOpen = true } label: {
                Image(systemName: "magnifyingglass").frame(width: 28, height: 26).hoverFill()
            }
            .buttonStyle(.plain)
            .help("Search (⌘G)")
            .accessibilityLabel("Search")
        }
    }

    private var field: some View {
        FilterField(text: $query, prompt: "Search  ⌘G")
            .textInputSuggestions {
                ForEach(Array(search.results.prefix(Self.limit).enumerated()), id: \.element.id) { index, item in
                    Label("\(item.title)   \(item.detail)", systemImage: QuickOpenView.icon(item))
                        .textInputCompletion(QuickOpen.completion(index: index))
                }
            }
            .task(id: query) {
                guard QuickOpen.pickedIndex(query) == nil else { return }
                await search.search(query, model: model)
            }
            // A picked suggestion puts its completion into the field.
            .onChange(of: query) {
                if let index = QuickOpen.pickedIndex(query) { open(index) }
            }
            // ↩ without a picked suggestion opens the first result.
            .onSubmit {
                if !query.isEmpty, QuickOpen.pickedIndex(query) == nil { open(0) }
            }
    }

    private func open(_ index: Int) {
        let results = search.results
        query = ""
        search.reset()
        guard results.indices.contains(index) else { return }
        let item = results[index]
        if let action = item.action {
            model.pendingQuickAction = action
            model.runPendingQuickAction()
        } else {
            model.quickOpen(item)
        }
    }
}
