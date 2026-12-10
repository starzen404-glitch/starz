import SwiftUI

@main
@MainActor
struct STARZApp: App {
    @StateObject private var store: AppStore
    @StateObject private var downloads: DownloadManager
    @StateObject private var tabs: TabManager
    @StateObject private var router = Router()

    init() {
        Appearance.configure()
        let store = AppStore()
        let downloads = DownloadManager()
        let tabs = TabManager(store: store, downloads: downloads)
        _store = StateObject(wrappedValue: store)
        _downloads = StateObject(wrappedValue: downloads)
        _tabs = StateObject(wrappedValue: tabs)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(downloads)
                .environmentObject(tabs)
                .environmentObject(router)
        }
    }
}
