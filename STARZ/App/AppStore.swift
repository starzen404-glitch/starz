import Foundation
import SwiftUI

/// The single source of truth for everything STARZ keeps on the device:
/// workspaces & shortcuts, bookmarks, history, settings and site permissions.
/// All of it is stored as JSON in the app's private container. Nothing is ever synced or uploaded.
@MainActor
final class AppStore: ObservableObject {
    @Published var workspaces: [Workspace] {
        didSet { Storage.save(workspaces, StorageFile.workspaces) }
    }
    @Published var bookmarks: [Bookmark] {
        didSet { Storage.save(bookmarks, StorageFile.bookmarks) }
    }
    @Published var history: [HistoryEntry] {
        didSet { Storage.save(history, StorageFile.history) }
    }
    @Published var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            Storage.save(settings, StorageFile.settings)
            if settings.appearanceKey != oldValue.appearanceKey {
                Theme.apply(settings)
                Appearance.configure()
            }
        }
    }
    @Published var sitePermissions: [SitePermission] {
        didSet { Storage.save(sitePermissions, StorageFile.permissions) }
    }

    private let historyLimit = 5000

    init() {
        let loadedWorkspaces = Storage.load([Workspace].self, StorageFile.workspaces) ?? []
        workspaces = loadedWorkspaces.isEmpty ? Workspace.defaults : loadedWorkspaces
        bookmarks = Storage.load([Bookmark].self, StorageFile.bookmarks) ?? []
        history = Storage.load([HistoryEntry].self, StorageFile.history) ?? []
        let loadedSettings = Storage.load(AppSettings.self, StorageFile.settings) ?? AppSettings()
        settings = loadedSettings
        Theme.apply(loadedSettings)
        sitePermissions = Storage.load([SitePermission].self, StorageFile.permissions) ?? []
        if loadedWorkspaces.isEmpty {
            Storage.save(workspaces, StorageFile.workspaces)
        }
    }

    // MARK: - Workspaces

    var activeWorkspace: Workspace {
        if let id = settings.activeWorkspaceID, let ws = workspaces.first(where: { $0.id == id }) {
            return ws
        }
        return workspaces.first ?? Workspace(name: "Main")
    }

    func workspace(_ id: UUID) -> Workspace? {
        workspaces.first { $0.id == id }
    }

    func setActiveWorkspace(_ id: UUID) {
        settings.activeWorkspaceID = id
    }

    @discardableResult
    func addWorkspace(name: String, icon: String = "square.stack.3d.up") -> UUID {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let ws = Workspace(name: trimmed.isEmpty ? "New Collection" : trimmed, icon: icon)
        workspaces.append(ws)
        return ws.id
    }

    func renameWorkspace(_ id: UUID, to name: String) {
        guard let i = workspaces.firstIndex(where: { $0.id == id }) else { return }
        workspaces[i].name = name
    }

    func setWorkspaceIcon(_ id: UUID, icon: String) {
        guard let i = workspaces.firstIndex(where: { $0.id == id }) else { return }
        workspaces[i].icon = icon
    }

    func deleteWorkspace(_ id: UUID) {
        guard workspaces.count > 1 else { return }
        workspaces.removeAll { $0.id == id }
        if settings.activeWorkspaceID == id {
            settings.activeWorkspaceID = workspaces.first?.id
        }
    }

    func deleteWorkspaces(at offsets: IndexSet) {
        let ids = offsets.map { workspaces[$0].id }
        for id in ids where workspaces.count > 1 {
            deleteWorkspace(id)
        }
    }

    func moveWorkspaces(from source: IndexSet, to destination: Int) {
        workspaces.move(fromOffsets: source, toOffset: destination)
    }

    // MARK: - Shortcuts

    func shortcut(_ id: UUID, in workspaceID: UUID) -> Shortcut? {
        workspace(workspaceID)?.shortcuts.first { $0.id == id }
    }

    /// Adds or updates a shortcut, moving it to another workspace if requested.
    func saveShortcut(_ shortcut: Shortcut, originalWorkspace: UUID, targetWorkspace: UUID) {
        if originalWorkspace != targetWorkspace,
           let from = workspaces.firstIndex(where: { $0.id == originalWorkspace }) {
            workspaces[from].shortcuts.removeAll { $0.id == shortcut.id }
        }
        guard let to = workspaces.firstIndex(where: { $0.id == targetWorkspace }) else { return }
        if let existing = workspaces[to].shortcuts.firstIndex(where: { $0.id == shortcut.id }) {
            workspaces[to].shortcuts[existing] = shortcut
        } else {
            workspaces[to].shortcuts.append(shortcut)
        }
    }

    func addShortcut(title: String, url: String, to workspaceID: UUID) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspaceID }),
              let normalized = URLHelpers.normalizedShortcutURL(url) else { return }
        let name = title.isEmpty ? URLHelpers.displayHost(URL(string: normalized)) : title
        workspaces[i].shortcuts.append(
            Shortcut(title: name, url: normalized, icon: IconGuess.symbol(forString: normalized)))
    }

    func deleteShortcut(_ id: UUID, in workspaceID: UUID) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspaceID }) else { return }
        workspaces[i].shortcuts.removeAll { $0.id == id }
    }

    func deleteShortcuts(in workspaceID: UUID, at offsets: IndexSet) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspaceID }) else { return }
        workspaces[i].shortcuts.remove(atOffsets: offsets)
    }

    func moveShortcuts(in workspaceID: UUID, from source: IndexSet, to destination: Int) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspaceID }) else { return }
        workspaces[i].shortcuts.move(fromOffsets: source, toOffset: destination)
    }

    /// Drag-and-drop reordering on the homepage grid.
    func moveShortcut(_ id: UUID, onto targetID: UUID, in workspaceID: UUID) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspaceID }),
              let from = workspaces[i].shortcuts.firstIndex(where: { $0.id == id }),
              let to = workspaces[i].shortcuts.firstIndex(where: { $0.id == targetID }),
              from != to else { return }
        workspaces[i].shortcuts.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
    }

    func setIncludeInOpenAll(_ include: Bool, shortcut id: UUID, in workspaceID: UUID) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspaceID }),
              let j = workspaces[i].shortcuts.firstIndex(where: { $0.id == id }) else { return }
        workspaces[i].shortcuts[j].includeInOpenAll = include
    }

    func setAllIncluded(_ include: Bool, in workspaceID: UUID) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspaceID }) else { return }
        for j in workspaces[i].shortcuts.indices {
            workspaces[i].shortcuts[j].includeInOpenAll = include
        }
    }

    // MARK: - Bookmarks

    func isBookmarked(_ url: URL?) -> Bool {
        guard let s = url?.absoluteString else { return false }
        return bookmarks.contains { $0.url == s }
    }

    /// Returns true if the page is bookmarked after the call.
    @discardableResult
    func toggleBookmark(url: URL, title: String) -> Bool {
        let s = url.absoluteString
        if bookmarks.contains(where: { $0.url == s }) {
            bookmarks.removeAll { $0.url == s }
            return false
        }
        let name = title.isEmpty ? URLHelpers.displayHost(url) : title
        bookmarks.insert(Bookmark(title: name, url: s), at: 0)
        return true
    }

    func removeBookmark(_ id: UUID) {
        bookmarks.removeAll { $0.id == id }
    }

    func renameBookmark(_ id: UUID, to title: String) {
        guard let i = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        bookmarks[i].title = title
    }

    func moveBookmarks(from source: IndexSet, to destination: Int) {
        bookmarks.move(fromOffsets: source, toOffset: destination)
    }

    // MARK: - History

    func recordVisit(url: URL, title: String) {
        guard settings.historyEnabled else { return }
        let s = url.absoluteString
        if let first = history.first, first.url == s {
            history[0].date = Date()
            if !title.isEmpty { history[0].title = title }
            return
        }
        history.insert(HistoryEntry(title: title, url: s), at: 0)
        if history.count > historyLimit {
            history.removeLast(history.count - historyLimit)
        }
    }

    func updateHistoryTitle(url: URL, title: String) {
        guard settings.historyEnabled, !title.isEmpty else { return }
        let s = url.absoluteString
        if let i = history.prefix(5).firstIndex(where: { $0.url == s }), history[i].title != title {
            history[i].title = title
        }
    }

    func deleteHistory(_ ids: Set<UUID>) {
        history.removeAll { ids.contains($0.id) }
    }

    /// Clears history visited after the given date (all history when nil).
    func clearHistory(since date: Date? = nil) {
        if let date {
            history.removeAll { $0.date >= date }
        } else {
            history.removeAll()
        }
    }

    func recentHistory(limit: Int) -> [HistoryEntry] {
        var seen = Set<String>()
        var result: [HistoryEntry] = []
        for entry in history where !seen.contains(entry.url) {
            seen.insert(entry.url)
            result.append(entry)
            if result.count == limit { break }
        }
        return result
    }

    // MARK: - Site permissions

    func permission(for host: String) -> SitePermission? {
        let h = URLHelpers.normalizedHost(host)
        return sitePermissions.first { $0.host == h }
    }

    func updatePermission(_ permission: SitePermission) {
        var p = permission
        p.host = URLHelpers.normalizedHost(p.host)
        if let i = sitePermissions.firstIndex(where: { $0.host == p.host }) {
            if p.isMeaningful { sitePermissions[i] = p } else { sitePermissions.remove(at: i) }
        } else if p.isMeaningful {
            sitePermissions.append(p)
            sitePermissions.sort { $0.host < $1.host }
        }
    }

    func removePermission(host: String) {
        let h = URLHelpers.normalizedHost(host)
        sitePermissions.removeAll { $0.host == h }
    }

    func isAdBlockExempt(_ host: String) -> Bool {
        permission(for: host)?.adBlockExempt ?? false
    }

    func setAdBlockExempt(_ exempt: Bool, host: String) {
        var p = permission(for: host) ?? SitePermission(host: URLHelpers.normalizedHost(host))
        p.adBlockExempt = exempt
        updatePermission(p)
    }

    /// Saves a per-site JavaScript choice; matching the global setting clears it.
    func setJavaScript(_ enabled: Bool, host: String) {
        var p = permission(for: host) ?? SitePermission(host: URLHelpers.normalizedHost(host))
        p.javaScriptBlocked = !enabled && settings.javaScriptEnabled
        p.javaScriptAllowed = enabled && !settings.javaScriptEnabled
        updatePermission(p)
    }

    // MARK: - Backup & restore

    func makeBackup(includeHistory: Bool) throws -> URL {
        let backup = BackupFile(workspaces: workspaces,
                                bookmarks: bookmarks,
                                settings: settings,
                                sitePermissions: sitePermissions,
                                history: includeHistory ? history : nil)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(backup)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("STARZ Backup \(formatter.string(from: Date())).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    func restoreBackup(from url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup: BackupFile
        do {
            backup = try decoder.decode(BackupFile.self, from: data)
        } catch {
            throw STARZError(message: "This file isn't a STARZ backup.")
        }
        guard !backup.workspaces.isEmpty else {
            throw STARZError(message: "The backup doesn't contain any collections.")
        }
        workspaces = backup.workspaces
        bookmarks = backup.bookmarks
        settings = backup.settings
        sitePermissions = backup.sitePermissions
        if let h = backup.history { history = h }
    }
}
