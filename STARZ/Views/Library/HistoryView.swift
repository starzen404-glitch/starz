import SwiftUI
import UIKit

struct HistoryView: View {
    var showsDone: Bool

    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @State private var search = ""
    @State private var confirmClearAll = false

    private struct DaySection: Identifiable {
        let id: String
        let entries: [HistoryEntry]
    }

    private var sections: [DaySection] {
        let entries = search.isEmpty ? store.history : store.history.filter {
            $0.title.localizedCaseInsensitiveContains(search) || $0.url.localizedCaseInsensitiveContains(search)
        }
        let calendar = Calendar.current
        var result: [DaySection] = []
        var currentKey = ""
        var bucket: [HistoryEntry] = []
        for entry in entries.prefix(1500) {
            let key: String
            if calendar.isDateInToday(entry.date) {
                key = "Today"
            } else if calendar.isDateInYesterday(entry.date) {
                key = "Yesterday"
            } else {
                key = entry.date.formatted(date: .complete, time: .omitted)
            }
            if key != currentKey && !bucket.isEmpty {
                result.append(DaySection(id: currentKey, entries: bucket))
                bucket = []
            }
            currentKey = key
            bucket.append(entry)
        }
        if !bucket.isEmpty { result.append(DaySection(id: currentKey, entries: bucket)) }
        return result
    }

    var body: some View {
        List {
            if !store.settings.historyEnabled {
                Label("History saving is off. Turn it on in Settings › Privacy.", systemImage: "pause.circle")
                    .font(.starz(14, .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .listRowBackground(Theme.surface)
            }
            let daySections = sections
            if daySections.isEmpty {
                EmptyStateView(icon: "clock",
                               title: search.isEmpty ? "No History" : "No Matches",
                               message: search.isEmpty ? "Websites you visit appear here. Private tabs are never recorded." : "")
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(daySections) { section in
                Section(section.id) {
                    ForEach(section.entries) { entry in
                        Button { open(entry, newTab: false) } label: {
                            LibraryRow(icon: IconGuess.symbol(forString: entry.url),
                                       title: entry.title,
                                       subtitle: URLHelpers.displayHost(URL(string: entry.url)),
                                       trailing: entry.date.formatted(date: .omitted, time: .shortened))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { open(entry, newTab: true) } label: {
                                Label("Open in New Tab", systemImage: "plus.square.on.square")
                            }
                            Button { UIPasteboard.general.string = entry.url } label: {
                                Label("Copy Link", systemImage: "doc.on.doc")
                            }
                            Button(role: .destructive) { store.deleteHistory([entry.id]) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { store.deleteHistory([entry.id]) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .listRowBackground(Theme.surface)
            }
        }
        .starzList()
        .searchable(text: $search, prompt: "Search history")
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button("Last Hour") { store.clearHistory(since: Date().addingTimeInterval(-3600)) }
                    Button("Today") { store.clearHistory(since: Calendar.current.startOfDay(for: Date())) }
                    Button("Last 7 Days") { store.clearHistory(since: Date().addingTimeInterval(-7 * 86_400)) }
                    Divider()
                    Button("All History", role: .destructive) { confirmClearAll = true }
                } label: {
                    Text("Clear").foregroundStyle(store.history.isEmpty ? Theme.textTertiary : Theme.danger)
                }
                .disabled(store.history.isEmpty)
            }
            if showsDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { router.sheet = nil }
                }
            }
        }
        .confirmationDialog("Clear all browsing history?", isPresented: $confirmClearAll, titleVisibility: .visible) {
            Button("Clear All History", role: .destructive) { store.clearHistory() }
        } message: {
            Text("This can't be undone. Cookies and website data are cleared separately in Settings.")
        }
    }

    private func open(_ entry: HistoryEntry, newTab: Bool) {
        guard let url = URL(string: entry.url) else { return }
        if newTab {
            tabs.newTab(url: url)
        } else {
            tabs.selectedTab.load(url)
        }
        router.showBrowser()
    }
}
