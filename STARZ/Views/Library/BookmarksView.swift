import SwiftUI
import UIKit

struct BookmarksView: View {
    var showsDone: Bool

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @State private var search = ""
    @State private var renaming: Bookmark? = nil
    @State private var renameText = ""

    private var filtered: [Bookmark] {
        guard !search.isEmpty else { return store.bookmarks }
        return store.bookmarks.filter {
            $0.title.localizedCaseInsensitiveContains(search) || $0.url.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        List {
            if filtered.isEmpty {
                EmptyStateView(icon: "bookmark",
                               title: search.isEmpty ? "No Bookmarks Yet" : "No Matches",
                               message: search.isEmpty ? "Tap the star in the address bar or the menu to save a page." : "")
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                Section {
                    ForEach(filtered) { bookmark in
                        Button { open(bookmark, newTab: false) } label: {
                            LibraryRow(icon: IconGuess.symbol(forString: bookmark.url),
                                       title: bookmark.title,
                                       subtitle: URLHelpers.displayHost(URL(string: bookmark.url)))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { open(bookmark, newTab: true) } label: {
                                Label("Open in New Tab", systemImage: "plus.square.on.square")
                            }
                            Button { open(bookmark, newTab: true, isPrivate: true) } label: {
                                Label("Open in Private Tab", systemImage: "eye.slash")
                            }
                            Button {
                                renameText = bookmark.title
                                renaming = bookmark
                            } label: { Label("Rename", systemImage: "pencil") }
                            Button { UIPasteboard.general.string = bookmark.url } label: {
                                Label("Copy Link", systemImage: "doc.on.doc")
                            }
                            Button(role: .destructive) { store.removeBookmark(bookmark.id) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { store.removeBookmark(bookmark.id) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                    .onMove(perform: search.isEmpty ? { store.moveBookmarks(from: $0, to: $1) } : nil)
                }
                .listRowBackground(Theme.surface)
            }
        }
        .starzList()
        .searchable(text: $search, prompt: "Search bookmarks")
        .navigationTitle("Bookmarks")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if !store.bookmarks.isEmpty { EditButton() }
            }
            if showsDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { router.sheet = nil }
                }
            }
        }
        .alert("Rename Bookmark", isPresented: Binding(get: { renaming != nil },
                                                       set: { if !$0 { renaming = nil } })) {
            TextField("Title", text: $renameText)
            Button("Save") {
                if let b = renaming { store.renameBookmark(b.id, to: renameText) }
                renaming = nil
            }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
    }

    private func open(_ bookmark: Bookmark, newTab: Bool, isPrivate: Bool = false) {
        guard let url = URL(string: bookmark.url) else { return }
        if newTab {
            tabs.newTab(url: url, isPrivate: isPrivate)
        } else {
            tabs.selectedTab.load(url)
        }
        router.showBrowser()
    }
}

/// Shared row style for bookmarks and history.
struct LibraryRow: View {
    let icon: String
    let title: String
    let subtitle: String
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Theme.accent)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.accent.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title.isEmpty ? subtitle : title)
                    .font(.starz(15, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.starz(12, .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.starz(12, .regular))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
    }
}
