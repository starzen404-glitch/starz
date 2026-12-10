import SwiftUI

enum SheetRoute: Identifiable, Equatable {
    case menu
    case bookmarks
    case history
    case downloads
    case settings
    case media
    case workspaces
    case workspaceDetail(UUID)
    case shortcutEditor(workspaceID: UUID, shortcutID: UUID?)

    var id: String {
        switch self {
        case .menu: return "menu"
        case .bookmarks: return "bookmarks"
        case .history: return "history"
        case .downloads: return "downloads"
        case .settings: return "settings"
        case .media: return "media"
        case .workspaces: return "workspaces"
        case .workspaceDetail(let id): return "workspace-\(id.uuidString)"
        case .shortcutEditor(let ws, let s): return "shortcut-\(ws.uuidString)-\(s?.uuidString ?? "new")"
        }
    }
}

enum PadSection: Hashable {
    case browser, tabs, bookmarks, history, downloads
}

/// UI navigation state shared by the iPhone and iPad layouts.
@MainActor
final class Router: ObservableObject {
    @Published var sheet: SheetRoute? = nil
    @Published var padSection: PadSection = .browser
    @Published var showTabSwitcher = false
    @Published var showPadMenu = false
    var isPad = false

    func present(_ route: SheetRoute) {
        if isPad {
            switch route {
            case .bookmarks: closeOverlays(); padSection = .bookmarks; return
            case .history: closeOverlays(); padSection = .history; return
            case .downloads: closeOverlays(); padSection = .downloads; return
            default: break
            }
        }
        if sheet != nil || showPadMenu || showTabSwitcher {
            closeOverlays()
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 450_000_000)
                self?.sheet = route
            }
        } else {
            sheet = route
        }
    }

    func showTabs() {
        if isPad {
            closeOverlays()
            padSection = .tabs
        } else if sheet != nil {
            sheet = nil
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 450_000_000)
                self?.showTabSwitcher = true
            }
        } else {
            showTabSwitcher = true
        }
    }

    /// Returns to the web page / start page after opening something from a list.
    func showBrowser() {
        closeOverlays()
        padSection = .browser
    }

    func closeOverlays() {
        sheet = nil
        showPadMenu = false
        showTabSwitcher = false
    }
}
