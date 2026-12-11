import SwiftUI

struct RootView: View {
    @Environment(\.horizontalSizeClass) private var hSize
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if hSize == .regular {
                PadRootView()
            } else {
                PhoneRootView()
            }
            ToastOverlay(bottomPadding: hSize == .regular ? 28 : 74)
            if let workspace = tabs.openAllRequest {
                OpenAllConfirmPanel(workspace: workspace)
            } else if let download = tabs.pendingDownload {
                DownloadConfirmPanel(download: download)
            }
        }
        .id(store.settings.appearanceKey) // redraw everything in the new theme, font or size
        .animation(.easeOut(duration: 0.18), value: tabs.openAllRequest?.id)
        .animation(.easeOut(duration: 0.18), value: tabs.pendingDownload?.id)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .sheet(item: $router.sheet) { route in
            SheetHost(route: route)
        }
        .onAppear { router.isPad = hSize == .regular }
        .onChange(of: hSize) { _, newValue in
            router.isPad = newValue == .regular
            router.padSection = .browser
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { tabs.saveSession() }
        }
    }
}

/// Content for every modal sheet.
struct SheetHost: View {
    let route: SheetRoute
    @EnvironmentObject private var router: Router
    /// Observed so the sheet picks up appearance changes made inside it.
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Group {
            switch route {
            case .menu:
                MenuSheet()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            case .bookmarks:
                NavigationStack { BookmarksView(showsDone: true) }
            case .history:
                NavigationStack { HistoryView(showsDone: true) }
            case .downloads:
                NavigationStack { DownloadsView(showsDone: true) }
            case .settings:
                SettingsView()
            case .media:
                MediaSheet()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            case .workspaces:
                NavigationStack {
                    WorkspacesSettingsView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { router.sheet = nil }
                            }
                        }
                }
            case .workspaceDetail(let id):
                NavigationStack {
                    WorkspaceDetailView(workspaceID: id)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { router.sheet = nil }
                            }
                        }
                }
            case .shortcutEditor(let workspaceID, let shortcutID):
                ShortcutEditorView(workspaceID: workspaceID, shortcutID: shortcutID)
            }
        }
        .presentationBackground(Theme.background)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
    }
}
