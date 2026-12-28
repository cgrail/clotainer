import SwiftUI
import WorkspaceCore

/// A list in a form to select one item, with a filter field above it. It has its own scroll bar, so the form stays short.
/// No native list: SwiftUI does not let a list in a form scroll. After a click on a row, ↑ and ↓ select the next one.
struct FilteredList<Item, ID: Hashable, Row: View>: View {
    let prompt: String
    let id: KeyPath<Item, ID>
    @Binding var selection: ID?
    /// Shows when no item matches the filter.
    let emptyText: String
    /// Another filter outside the list, like a person. A change searches again, also without a text.
    var scope = ""
    /// Shows **Load More** after the last item while nothing filters. `nil` when the list has all items.
    var loadMore: (() async -> Void)?
    /// Finds more items for a filter, for example on GitHub, a moment after the user types.
    var search: ((_ filter: String) async -> Void)?
    /// The items that match the filter.
    let items: (_ filter: String) -> [Item]
    @ViewBuilder let row: (Item) -> Row
    @State private var filter = ""
    @State private var isSearching = false
    @State private var isLoadingMore = false

    private var isFiltering: Bool { !scope.isEmpty || !filter.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let shown = items(filter)
        let ids = shown.map { $0[keyPath: id] }
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                FilterField(text: $filter, prompt: prompt)
                if isSearching { ProgressView().controlSize(.small) }
            }
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(shown, id: id) { button($0) }
                        if let loadMore, !isFiltering { loadMoreButton(loadMore) }
                    }
                }
                .onArrowKeys { key in
                    guard selection != nil, key == .up || key == .down else { return false }
                    let names = ids.map { "\($0)" }
                    guard let next = ListSelection.move(from: selection.map { "\($0)" }, by: key == .up ? -1 : 1, in: names),
                          let index = names.firstIndex(of: next) else { return false }
                    selection = ids[index]
                    reader.scrollTo(ids[index])
                    return true
                }
            }
            .frame(height: 420)
            .overlay {
                if shown.isEmpty, !isSearching { Text(emptyText).foregroundStyle(.secondary) }
            }
        }
        // The user must see what **Create** uses.
        .onChange(of: ids) {
            if let selection, !ids.contains(selection) { self.selection = nil }
        }
        .task(id: [filter, scope]) {
            guard let search, isFiltering else { return isSearching = false }
            isSearching = true
            // Each key starts this again, so only the last text goes to GitHub.
            guard (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
            await search(filter)
            if !Task.isCancelled { isSearching = false }
        }
    }

    private func button(_ item: Item) -> some View {
        let isSelected = item[keyPath: id] == selection
        return Button {
            selection = item[keyPath: id]
            // The arrow keys come only while no view has the keyboard focus.
            NSApp.keyWindow?.makeFirstResponder(nil)
        } label: {
            row(item)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .gitSelected(isSelected)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .overlay(alignment: .bottom) { Divider().padding(.horizontal, 10) }
    }

    private func loadMoreButton(_ loadMore: @escaping () async -> Void) -> some View {
        Button("Load More") {
            isLoadingMore = true
            Task {
                await loadMore()
                isLoadingMore = false
            }
        }
        .buttonStyle(.link)
        .disabled(isLoadingMore)
        .padding(12)
    }
}
