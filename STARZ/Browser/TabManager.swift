import Foundation
import WebKit
import Combine
import UIKit

struct Toast: Equatable, Identifiable {
    let id = UUID()
    let message: String
    let icon: String
}

/// What the download confirmation panel shows.
struct PendingDownload: Identifiable {
    let id = UUID()
    let url: URL
    var filename: String
    var title: String
    var mimeType: String?
    /// nil while unknown; the server doesn't always say.
    var size: Int64?
    var isChecking = false
    let tab: BrowserTab?

    var format: String {
        let ext = (filename as NSString).pathExtension.uppercased()
        if !ext.isEmpty { return ext }
        if let mimeType, let sub = mimeType.split(separator: "/").last { return sub.uppercased() }
        return "Unknown"
    }
}

/// Owns every open tab, the shared WebKit configuration, and the "Open All Websites" action.
@MainActor
final class TabManager: ObservableObject {
    @Published private(set) var tabs: [BrowserTab] = []
    @Published var selectedTabID: UUID
    @Published var toast: Toast? = nil
    /// A download waiting for the user to confirm it.
    @Published var pendingDownload: PendingDownload? = nil
    /// A collection whose websites wait for the Open All confirmation.
    @Published var openAllRequest: Workspace? = nil

    let store: AppStore
    let downloads: DownloadManager

    private lazy var scriptRouter = ScriptMessageRouter(manager: self)
    private var privateDataStore: WKWebsiteDataStore
    private var cancellables = Set<AnyCancellable>()
    private var sessionSaveTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    static let downloadUserAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    init(store: AppStore, downloads: DownloadManager) {
        self.store = store
        self.downloads = downloads
        self.selectedTabID = UUID()
        self.privateDataStore = WKWebsiteDataStore.nonPersistent()

        restoreSession()
        if tabs.isEmpty {
            let tab = makeTab(isPrivate: false)
            tabs = [tab]
            selectedTabID = tab.id
        }

        ContentBlocker.shared.level = store.settings.blockingLevel
        store.$settings
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] settings in
                ContentBlocker.shared.level = settings.blockingLevel
                self?.applyContentBlockingToAll()
            }
            .store(in: &cancellables)

        ContentBlocker.shared.$generation
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyContentBlockingToAll() }
            .store(in: &cancellables)

        store.$sitePermissions
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.applyContentBlockingToAll() }
            .store(in: &cancellables)

        ContentBlocker.shared.prepare { [weak self] in
            guard let self else { return }
            self.applyContentBlockingToAll()
            self.selectedTab.loadPendingIfNeeded()
        }
    }

    // MARK: - Accessors

    var selectedTab: BrowserTab {
        tabs.first(where: { $0.id == selectedTabID }) ?? tabs[0]
    }

    func tab(for webView: WKWebView) -> BrowserTab? {
        tabs.first { $0.webView === webView }
    }

    func tabList(isPrivate: Bool) -> [BrowserTab] {
        tabs.filter { $0.isPrivate == isPrivate }
    }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    // MARK: - Configuration

    func makeConfiguration(isPrivate: Bool) -> WKWebViewConfiguration {
        let settings = store.settings
        let config = WKWebViewConfiguration()
        config.websiteDataStore = isPrivate ? privateDataStore : .default()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = settings.blockAutoplay ? .all : .audio
        // Pop-ups need a tap; BrowserTab then filters them by blocking level.
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isFraudulentWebsiteWarningEnabled = true
        config.preferences.isElementFullscreenEnabled = true
        config.defaultWebpagePreferences.allowsContentJavaScript = settings.javaScriptEnabled

        let controller = WKUserContentController()
        controller.add(scriptRouter, name: Scripts.mediaHandlerName)
        controller.add(scriptRouter, name: Scripts.statsHandlerName)
        controller.addUserScript(WKUserScript(source: Scripts.blockStats,
                                              injectionTime: .atDocumentStart,
                                              forMainFrameOnly: false))
        if settings.mediaDetectionEnabled {
            controller.addUserScript(WKUserScript(source: Scripts.mediaDetection,
                                                  injectionTime: .atDocumentEnd,
                                                  forMainFrameOnly: false))
        }
        config.userContentController = controller
        return config
    }

    private func makeTab(isPrivate: Bool) -> BrowserTab {
        BrowserTab(manager: self,
                   isPrivate: isPrivate,
                   configuration: nil,
                   desktopMode: store.settings.defaultDesktopMode || isPad)
    }

    // MARK: - Content blocking

    /// True when content blocking applies to pages from `host` (blocking is on and the site isn't allowlisted).
    func isBlocking(host: String?) -> Bool {
        store.settings.blockingLevel != .off && !(host.map { !$0.isEmpty && store.isAdBlockExempt($0) } ?? false)
    }

    /// JavaScript for pages from `host`: the site's own choice, otherwise the global setting.
    func isJavaScriptEnabled(host: String) -> Bool {
        guard !host.isEmpty, let permission = store.permission(for: host) else { return store.settings.javaScriptEnabled }
        if permission.javaScriptBlocked { return false }
        return permission.javaScriptAllowed || store.settings.javaScriptEnabled
    }

    /// Swaps in the rule lists for the page's level and allowlist state. Called while deciding a
    /// main-frame navigation; WebKit applies the change to that same navigation.
    func applyContentBlocking(to tab: BrowserTab, host: String?) {
        let blocker = ContentBlocker.shared
        let level = isBlocking(host: host) ? store.settings.blockingLevel : .off
        let signature = "\(level.rawValue)|\(blocker.generation)"
        guard signature != tab.appliedBlockingSignature else { return }
        tab.contentController.removeAllContentRuleLists()
        for list in blocker.ruleLists(for: level) { tab.contentController.add(list) }
        tab.appliedBlockingSignature = signature
    }

    func applyContentBlockingToAll() {
        for tab in tabs {
            applyContentBlocking(to: tab, host: tab.url?.host)
        }
    }

    // MARK: - Tab lifecycle

    @discardableResult
    func newTab(url: URL? = nil, isPrivate: Bool = false, select shouldSelect: Bool = true) -> BrowserTab {
        let tab = makeTab(isPrivate: isPrivate)
        if let index = tabs.firstIndex(where: { $0.id == selectedTabID }), !shouldSelect {
            tabs.insert(tab, at: index + 1)
        } else {
            tabs.append(tab)
        }
        if let url { tab.load(url) }
        if shouldSelect { select(tab) }
        scheduleSessionSave()
        return tab
    }

    /// Called by WebKit for target="_blank" links and window.open().
    func openPopupTab(configuration: WKWebViewConfiguration, from parent: BrowserTab) -> BrowserTab {
        let tab = BrowserTab(manager: self, isPrivate: parent.isPrivate,
                             configuration: configuration, desktopMode: parent.isDesktopMode)
        if let index = tabs.firstIndex(where: { $0.id == parent.id }) {
            tabs.insert(tab, at: index + 1)
        } else {
            tabs.append(tab)
        }
        select(tab)
        return tab
    }

    func select(_ tab: BrowserTab) {
        if tab.id != selectedTabID {
            selectedTab.captureSnapshot()
            selectedTabID = tab.id
            scheduleSessionSave()
        }
        tab.loadPendingIfNeeded()
    }

    func close(_ tab: BrowserTab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        let wasSelected = tab.id == selectedTabID
        tab.tearDown()
        tabs.remove(at: index)

        if tab.isPrivate && !tabs.contains(where: { $0.isPrivate }) {
            // Last private tab closed: throw away its cookies, cache and storage.
            privateDataStore = WKWebsiteDataStore.nonPersistent()
        }
        if tabs.isEmpty {
            let fresh = makeTab(isPrivate: false)
            tabs = [fresh]
            selectedTabID = fresh.id
        } else if wasSelected {
            let sameKind = tabs.enumerated().filter { $0.element.isPrivate == tab.isPrivate }
            let candidate = sameKind.last(where: { $0.offset < index })?.element
                ?? sameKind.first?.element
                ?? tabs[min(index, tabs.count - 1)]
            selectedTabID = candidate.id
            candidate.loadPendingIfNeeded()
        }
        scheduleSessionSave()
    }

    func closeAll(isPrivate: Bool) {
        for tab in tabs where tab.isPrivate == isPrivate {
            tab.tearDown()
        }
        tabs.removeAll { $0.isPrivate == isPrivate }
        if isPrivate { privateDataStore = WKWebsiteDataStore.nonPersistent() }
        if tabs.isEmpty {
            let fresh = makeTab(isPrivate: isPrivate)
            tabs = [fresh]
            selectedTabID = fresh.id
        } else if !tabs.contains(where: { $0.id == selectedTabID }) {
            selectedTabID = tabs[tabs.count - 1].id
            selectedTab.loadPendingIfNeeded()
        }
        scheduleSessionSave()
    }

    func closeOthers(than keep: BrowserTab) {
        for tab in tabs where tab.id != keep.id && tab.isPrivate == keep.isPrivate {
            close(tab)
        }
    }

    // MARK: - Open All Websites

    /// Shows the Open All confirmation for the collection (or says it has nothing selected).
    func requestOpenAll(_ workspace: Workspace) {
        if workspace.openAllCount == 0 { openAll(workspace) } else { openAllRequest = workspace }
    }

    func confirmOpenAll() {
        guard let workspace = openAllRequest else { return }
        openAllRequest = nil
        openAll(workspace)
    }

    /// Opens every website marked "Include in Open All" in the workspace, each in its own tab.
    func openAll(_ workspace: Workspace) {
        let targets: [(URL, String)] = workspace.shortcuts
            .filter { $0.includeInOpenAll }
            .compactMap { shortcut in
                guard let url = URLHelpers.webURL(from: shortcut.url) else { return nil }
                return (url, shortcut.title)
            }
        guard !targets.isEmpty else {
            showToast("No websites selected in “\(workspace.name)”", icon: "exclamationmark.circle")
            return
        }

        let settings = store.settings
        let isPrivate = selectedTab.isPrivate

        if settings.openAllReplacesTabs {
            let old = tabs.filter { $0.isPrivate == isPrivate }
            for tab in old { tab.tearDown() }
            tabs.removeAll { $0.isPrivate == isPrivate }
        }

        var opened: [BrowserTab] = []
        for (index, target) in targets.enumerated() {
            let tab: BrowserTab
            if index == 0, !settings.openAllReplacesTabs,
               let blank = tabs.first(where: { $0.id == selectedTabID }),
               blank.isPrivate == isPrivate, blank.url == nil, blank.pendingURL == nil,
               !blank.webView.isLoading {
                tab = blank                         // reuse the empty start-page tab
            } else {
                tab = makeTab(isPrivate: isPrivate)
                tabs.append(tab)
            }
            let shouldShowNow = settings.openAllSwitchToFirst ? index == 0 : index == targets.count - 1
            if settings.openAllLazyLoad && !shouldShowNow {
                tab.setPending(target.0, title: target.1)
            } else {
                tab.load(target.0)
            }
            opened.append(tab)
        }

        if let focus = settings.openAllSwitchToFirst ? opened.first : opened.last {
            if tabs.contains(where: { $0.id == selectedTabID }) { selectedTab.captureSnapshot() }
            selectedTabID = focus.id
            focus.loadPendingIfNeeded()
        }
        Haptics.success()
        let noun = targets.count == 1 ? "website" : "websites"
        showToast("Opened \(targets.count) \(noun) from \(workspace.name)", icon: "square.stack.3d.up")
        scheduleSessionSave()
    }

    // MARK: - Downloads

    /// Asks before downloading (when that setting is on), showing what the file is first.
    func startDownload(url: URL, suggestedFilename: String?, from tab: BrowserTab?,
                       response: URLResponse? = nil, title: String? = nil) {
        guard store.settings.askBeforeDownloading else {
            performDownload(url: url, suggestedFilename: suggestedFilename, from: tab)
            return
        }
        let length = response?.expectedContentLength ?? -1
        var pending = PendingDownload(url: url,
                                      filename: DownloadManager.sanitizedFilename(suggestedFilename ?? url.lastPathComponent, fallback: url),
                                      title: title ?? tab?.title ?? "",
                                      mimeType: response?.mimeType,
                                      size: length > 0 ? length : nil,
                                      tab: tab)
        pending.isChecking = pending.size == nil
        pendingDownload = pending
        if pending.isChecking { inspect(pending, keepName: suggestedFilename != nil) }
    }

    func confirmDownload() {
        guard let pending = pendingDownload else { return }
        pendingDownload = nil
        performDownload(url: pending.url, suggestedFilename: pending.filename, from: pending.tab)
    }

    /// Asks the server for the file's size, type and name without downloading it.
    private func inspect(_ pending: PendingDownload, keepName: Bool) {
        Task { [weak self] in
            guard let self else { return }
            let request = await self.downloadRequest(url: pending.url, from: pending.tab)
            let response = await Self.headers(for: request)
            guard var current = self.pendingDownload, current.id == pending.id else { return }
            current.isChecking = false
            if let response {
                if let size = Self.totalSize(response) { current.size = size }
                current.mimeType = response.mimeType ?? current.mimeType
                if !keepName, let name = response.suggestedFilename, current.filename == pending.filename,
                   (name as NSString).pathExtension.isEmpty == false {
                    current.filename = DownloadManager.sanitizedFilename(name, fallback: pending.url)
                }
            }
            self.pendingDownload = current
        }
    }

    /// HEAD first; servers that refuse it get a one-byte ranged GET, cancelled after the headers.
    private static func headers(for request: URLRequest) async -> HTTPURLResponse? {
        var head = request
        head.httpMethod = "HEAD"
        head.timeoutInterval = 15
        if let (_, response) = try? await URLSession.shared.data(for: head),
           let http = response as? HTTPURLResponse, http.statusCode < 400, totalSize(http) != nil {
            return http
        }
        var ranged = request
        ranged.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        ranged.timeoutInterval = 15
        guard let (bytes, response) = try? await URLSession.shared.bytes(for: ranged) else { return nil }
        bytes.task.cancel()
        return (response as? HTTPURLResponse).flatMap { $0.statusCode < 400 ? $0 : nil }
    }

    private static func totalSize(_ response: HTTPURLResponse) -> Int64? {
        if let range = response.value(forHTTPHeaderField: "Content-Range"),
           let total = range.split(separator: "/").last.flatMap({ Int64($0) }), total > 0 {
            return total
        }
        if response.statusCode != 206, response.expectedContentLength > 0 { return response.expectedContentLength }
        return nil
    }

    private func downloadRequest(url: URL, from tab: BrowserTab?) async -> URLRequest {
        let dataStore = tab?.webView.configuration.websiteDataStore ?? WKWebsiteDataStore.default()
        let cookies = await dataStore.httpCookieStore.allCookies()
        return DownloadManager.request(url: url, cookies: cookies, referer: tab?.url?.absoluteString,
                                       userAgent: TabManager.downloadUserAgent)
    }

    private func performDownload(url: URL, suggestedFilename: String?, from tab: BrowserTab?) {
        let dataStore = tab?.webView.configuration.websiteDataStore ?? WKWebsiteDataStore.default()
        let referer = tab?.url?.absoluteString
        let cookieStore = dataStore.httpCookieStore
        Task { [weak self] in
            let cookies = await cookieStore.allCookies()
            guard let self else { return }
            self.downloads.start(url: url,
                                 suggestedFilename: suggestedFilename,
                                 cookies: cookies,
                                 referer: referer,
                                 userAgent: TabManager.downloadUserAgent)
            self.showToast("Download started", icon: "arrow.down.circle")
        }
    }

    // MARK: - Session persistence

    func scheduleSessionSave() {
        sessionSaveTask?.cancel()
        sessionSaveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            self?.saveSession()
        }
    }

    func saveSession() {
        guard store.settings.restoreTabsOnLaunch else {
            Storage.remove(StorageFile.tabs)
            return
        }
        let records: [TabRecord] = tabs.filter { !$0.isPrivate }.compactMap { tab in
            guard let url = tab.webView.url ?? tab.pendingURL,
                  ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
            return TabRecord(url: url.absoluteString, title: tab.displayTitle,
                             isSelected: tab.id == selectedTabID && !tab.showingHome)
        }
        Storage.save(records, StorageFile.tabs)
    }

    private func restoreSession() {
        guard store.settings.restoreTabsOnLaunch,
              let records = Storage.load([TabRecord].self, StorageFile.tabs) else { return }
        for record in records {
            guard let url = URL(string: record.url) else { continue }
            let tab = makeTab(isPrivate: false)
            tab.setPending(url, title: record.title)
            tabs.append(tab)
            if record.isSelected { selectedTabID = tab.id }
        }
        if !tabs.isEmpty && !tabs.contains(where: { $0.id == selectedTabID }) {
            // The user was on the start page: open a fresh one, keep the others in the background.
            let blank = makeTab(isPrivate: false)
            tabs.append(blank)
            selectedTabID = blank.id
        }
    }

    // MARK: - Private data

    /// Clears website data. Private-tab data is wiped too.
    func clearWebsiteData(cookies: Bool, cache: Bool, completion: @escaping () -> Void) {
        var types = Set<String>()
        if cache {
            types.formUnion([WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache,
                             WKWebsiteDataTypeFetchCache, WKWebsiteDataTypeOfflineWebApplicationCache])
            URLCache.shared.removeAllCachedResponses()
        }
        if cookies {
            types.formUnion(WKWebsiteDataStore.allWebsiteDataTypes())
            types.subtract([WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache,
                            WKWebsiteDataTypeFetchCache, WKWebsiteDataTypeOfflineWebApplicationCache])
            if cache { types.formUnion(WKWebsiteDataStore.allWebsiteDataTypes()) }
            HTTPCookieStorage.shared.removeCookies(since: .distantPast)
        }
        guard !types.isEmpty else { completion(); return }
        let store = WKWebsiteDataStore.default()
        Task {
            await store.removeData(ofTypes: types, modifiedSince: .distantPast)
            completion()
        }
    }

    // MARK: - Toasts

    func showToast(_ message: String, icon: String = "sparkles") {
        toastTask?.cancel()
        toast = Toast(message: message, icon: icon)
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }
}
