import Foundation
import WebKit
import Combine
import UIKit

struct DetectedMedia: Identifiable, Hashable {
    var id: String { url.absoluteString }
    let url: URL
    let kind: String
    let title: String

    var fileKind: FileKind { FileKind(mediaKind: kind, url: url) }

    var displayName: String {
        let last = url.lastPathComponent
        if !last.isEmpty, last != "/", last.contains(".") { return last.removingPercentEncoding ?? last }
        if !title.isEmpty { return title }
        return url.host ?? url.absoluteString
    }
}

/// One browser tab: owns a WKWebView and publishes its state to SwiftUI.
@MainActor
final class BrowserTab: NSObject, ObservableObject, Identifiable {
    let id = UUID()
    let isPrivate: Bool
    let webView: WKWebView
    let contentController: WKUserContentController
    weak var manager: TabManager?

    @Published var title: String = ""
    @Published var url: URL? = nil
    @Published var progress: Double = 0
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var hasOnlySecureContent = false
    /// True while the STARZ start page is shown instead of the web view.
    @Published var showingHome: Bool
    @Published var isDesktopMode: Bool
    @Published var snapshot: UIImage? = nil
    @Published var detectedMedia: [DetectedMedia] = []
    /// Requests on the current page that STARZ's blockers stopped (see `ContentBlocker`).
    @Published var blockedCount = 0
    /// A URL waiting to load until the tab is first shown (lazy "Open All" and restored tabs).
    @Published private(set) var pendingURL: URL? = nil

    var pendingTitle: String?
    var appliedBlockingSignature = ""
    private var suppressNextHistory = false
    /// The user asked for the navigation in progress (typed, tapped a bookmark, reloaded…).
    private var userNavigationPending = false
    /// The current page finished loading, so later script navigations are redirects.
    private var pageFinished = false
    /// When this page last opened a pop-up; a redirect right after one is a "tab-under".
    private var lastPopupAt: Date?
    private var cancellables = Set<AnyCancellable>()

    init(manager: TabManager, isPrivate: Bool, configuration: WKWebViewConfiguration?, desktopMode: Bool) {
        self.manager = manager
        self.isPrivate = isPrivate
        let config = configuration ?? manager.makeConfiguration(isPrivate: isPrivate)
        self.contentController = config.userContentController
        self.webView = WKWebView(frame: .zero, configuration: config)
        self.showingHome = configuration == nil
        self.isDesktopMode = desktopMode
        super.init()
        setUpWebView()
        observeWebView()
    }

    // MARK: Setup

    private func setUpWebView() {
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsLinkPreview = true
        webView.isOpaque = false
        webView.backgroundColor = Theme.backgroundUI
        webView.scrollView.backgroundColor = Theme.backgroundUI
        webView.underPageBackgroundColor = Theme.backgroundUI
        webView.scrollView.keyboardDismissMode = .interactive
        webView.isFindInteractionEnabled = true

        let refresh = UIRefreshControl()
        refresh.tintColor = Theme.accentUI
        refresh.addTarget(self, action: #selector(pullToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
    }

    private func observeWebView() {
        webView.publisher(for: \.title)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                guard let self else { return }
                let newTitle = value ?? ""
                self.title = newTitle
                if !self.isPrivate, let url = self.webView.url, !newTitle.isEmpty {
                    self.manager?.store.updateHistoryTitle(url: url, title: newTitle)
                }
            }
            .store(in: &cancellables)

        webView.publisher(for: \.url)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.url = value }
            .store(in: &cancellables)

        webView.publisher(for: \.estimatedProgress)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.progress = value }
            .store(in: &cancellables)

        webView.publisher(for: \.isLoading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.isLoading = value }
            .store(in: &cancellables)

        webView.publisher(for: \.canGoBack)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.canGoBack = value }
            .store(in: &cancellables)

        webView.publisher(for: \.canGoForward)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.canGoForward = value }
            .store(in: &cancellables)

        webView.publisher(for: \.hasOnlySecureContent)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.hasOnlySecureContent = value }
            .store(in: &cancellables)
    }

    // MARK: Display

    var displayTitle: String {
        if url == nil && pendingURL == nil { return isPrivate ? "Private Tab" : "New Tab" }
        if !title.isEmpty { return title }
        if let t = pendingTitle, !t.isEmpty { return t }
        if let u = url ?? pendingURL { return URLHelpers.displayHost(u) }
        return "New Tab"
    }

    var currentOrPendingURL: URL? { url ?? pendingURL }

    var isSecure: Bool { url?.scheme?.lowercased() == "https" }

    // MARK: Navigation

    func load(_ url: URL) {
        pendingURL = nil
        showingHome = false
        userNavigationPending = true
        webView.load(URLRequest(url: url))
    }

    /// Loads text typed in the address or search bar.
    func loadInput(_ text: String) {
        guard let engine = manager?.store.settings.searchEngine,
              let url = URLHelpers.url(from: text, engine: engine) else { return }
        load(url)
    }

    func setPending(_ url: URL, title: String?) {
        pendingURL = url
        pendingTitle = title
        showingHome = false
    }

    func loadPendingIfNeeded() {
        guard let pending = pendingURL, ContentBlocker.shared.isReady else { return }
        load(pending)
    }

    func goBack() {
        if showingHome && url != nil { showingHome = false; return }
        webView.goBack()
    }

    func goForward() { webView.goForward() }

    func reload() {
        if let pending = pendingURL { load(pending); return }
        webView.reload()
    }

    func stop() { webView.stopLoading() }

    func goHome() {
        showingHome = true
    }

    func returnToPage() {
        guard url != nil || pendingURL != nil else { return }
        showingHome = false
        loadPendingIfNeeded()
    }

    func toggleDesktopMode() {
        isDesktopMode.toggle()
        if let original = webView.backForwardList.currentItem?.initialURL {
            webView.load(URLRequest(url: original))
        } else {
            webView.reload()
        }
    }

    func findOnPage() {
        webView.findInteraction?.presentFindNavigator(showingReplace: false)
    }

    @objc private func pullToRefresh() {
        reload()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            self?.webView.scrollView.refreshControl?.endRefreshing()
        }
    }

    // MARK: Snapshots

    func captureSnapshot() {
        guard !showingHome, url != nil, webView.window != nil, webView.bounds.width > 0 else { return }
        let config = WKSnapshotConfiguration()
        config.snapshotWidth = NSNumber(value: 420)
        webView.takeSnapshot(with: config) { [weak self] image, _ in
            guard let image else { return }
            let tab = self
            Task { @MainActor in tab?.snapshot = image }
        }
    }

    // MARK: Media detection

    func handleScriptMessage(name: String, body: Any) {
        if name == Scripts.statsHandlerName {
            countBlocked(body as? [String] ?? [])
            return
        }
        guard name == Scripts.mediaHandlerName, let list = body as? [[String: Any]] else { return }
        var current = detectedMedia
        for entry in list {
            guard let s = entry["url"] as? String, let u = URL(string: s),
                  !current.contains(where: { $0.url == u }) else { continue }
            current.append(DetectedMedia(url: u,
                                         kind: entry["kind"] as? String ?? "file",
                                         title: entry["title"] as? String ?? ""))
        }
        if current.count != detectedMedia.count {
            detectedMedia = Array(current.prefix(80))
        }
    }

    // MARK: Blocking

    private func countBlocked(_ requestHosts: [String]) {
        guard let pageHost = url?.host, let manager, manager.isBlocking(host: pageHost) else { return }
        let blocker = ContentBlocker.shared
        for host in requestHosts {
            if let category = blocker.category(ofRequestHost: host, pageHost: pageHost) {
                blockedCount += 1
                blocker.record(category)
            }
        }
    }

    /// Why a script-started navigation of this page should be stopped, if it should.
    private func redirectBlockReason(_ action: WKNavigationAction, to target: URL) -> String? {
        guard let manager, !userNavigationPending, action.navigationType == .other,
              let current = webView.url?.host, let host = target.host,
              !URLHelpers.isSameSite(current, host), manager.isBlocking(host: current) else { return nil }
        if ContentBlocker.shared.isBlockedDestination(host) { return "Blocked redirect to \(URLHelpers.displayHost(host))" }
        let level = manager.store.settings.blockingLevel
        if level >= .high, pageFinished, let popup = lastPopupAt, Date().timeIntervalSince(popup) < 3 {
            return "Blocked tab-under redirect to \(URLHelpers.displayHost(host))"
        }
        return nil
    }

    /// Hands a non-web link (youtube://, itms-apps://, tel:…) to iOS. With "Block App Redirects" on,
    /// only a tap can do that, and the user confirms first (calls, mail and messages excepted).
    private func openExternally(_ url: URL, _ action: WKNavigationAction) {
        guard let manager else { return }
        let tapped = action.navigationType == .linkActivated
        guard manager.store.settings.blockAppRedirects else {
            if tapped || action.targetFrame?.isMainFrame == true { UIApplication.shared.open(url) }
            return
        }
        guard tapped else {
            ContentBlocker.shared.recordAppLaunch()
            manager.showToast("Blocked this page from opening an app", icon: "hand.raised")
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if ["tel", "mailto", "sms", "facetime", "facetime-audio"].contains(scheme) {
            UIApplication.shared.open(url)
            return
        }
        let alert = UIAlertController(title: "Open in another app?",
                                      message: "This page wants to open “\(scheme)”.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Open", style: .default) { _ in UIApplication.shared.open(url) })
        Presenter.present(alert)
    }

    // MARK: Teardown

    func tearDown() {
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.removeFromSuperview()
        cancellables.removeAll()
    }
}

// MARK: - WKNavigationDelegate

extension BrowserTab: WKNavigationDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences,
                 decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel, preferences)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        let webSchemes: Set<String> = ["http", "https", "about", "data", "blob", "file", "javascript"]

        // tel:, mailto:, maps:, app links … hand over to iOS.
        if !webSchemes.contains(scheme) {
            openExternally(url, navigationAction)
            decisionHandler(.cancel, preferences)
            return
        }

        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        if isMainFrame, let manager {
            let settings = manager.store.settings
            let method = (navigationAction.request.httpMethod ?? "GET").uppercased()
            if settings.stripTrackingParameters, method == "GET",
               scheme == "http" || scheme == "https",
               let cleaned = URLHelpers.strippingTracking(url) {
                decisionHandler(.cancel, preferences)
                userNavigationPending = userNavigationPending || navigationAction.navigationType != .other
                webView.load(URLRequest(url: cleaned))
                return
            }

            if let reason = redirectBlockReason(navigationAction, to: url) {
                ContentBlocker.shared.recordRedirect()
                manager.showToast(reason, icon: "hand.raised")
                decisionHandler(.cancel, preferences)
                return
            }

            let host = url.host ?? ""
            preferences.preferredContentMode = isDesktopMode ? .desktop : .mobile
            preferences.allowsContentJavaScript = manager.isJavaScriptEnabled(host: host)
            manager.applyContentBlocking(to: self, host: host)
        }

        if navigationAction.shouldPerformDownload {
            decisionHandler(.download, preferences)
            return
        }
        if isMainFrame, scheme == "http" || scheme == "https", manager?.store.settings.blockAppRedirects == true {
            // Keep universal links (youtube.com, maps.google.com…) in STARZ instead of jumping to their apps.
            // The value is WebKit's "allow without trying app link" policy, which has no public name.
            decisionHandler(WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow,
                            preferences)
            return
        }
        decisionHandler(.allow, preferences)
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let response = navigationResponse.response
        var isAttachment = false
        if let http = response as? HTTPURLResponse,
           let disposition = http.value(forHTTPHeaderField: "Content-Disposition")?.lowercased(),
           disposition.hasPrefix("attachment") {
            isAttachment = true
        }

        guard navigationResponse.isForMainFrame, isAttachment || !navigationResponse.canShowMIMEType else {
            decisionHandler(.allow)
            return
        }

        // Download the file with STARZ's own download manager (supports pause / resume).
        if let url = response.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            decisionHandler(.cancel)
            manager?.startDownload(url: url, suggestedFilename: response.suggestedFilename, from: self, response: response)
            if webView.backForwardList.currentItem == nil && !isLoading {
                showingHome = true
            }
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        manager?.downloads.adopt(download)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        manager?.downloads.adopt(download)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        showingHome = false
        pageFinished = false
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        detectedMedia = []
        blockedCount = 0
        lastPopupAt = nil
        pendingURL = nil
        userNavigationPending = false
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.scrollView.refreshControl?.endRefreshing()
        pageFinished = true
        defer { manager?.scheduleSessionSave() }
        if suppressNextHistory {
            suppressNextHistory = false
            return
        }
        guard !isPrivate, let url = webView.url,
              ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return }
        manager?.store.recordVisit(url: url, title: webView.title ?? "")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        webView.scrollView.refreshControl?.endRefreshing()
        pageFinished = true
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        webView.scrollView.refreshControl?.endRefreshing()
        userNavigationPending = false
        pageFinished = true
        let ns = error as NSError
        // Cancelled navigations and "frame load interrupted" (downloads) are not real errors.
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        if ns.domain == "WebKitErrorDomain" && (ns.code == 102 || ns.code == 204) { return }

        let failingURL = (ns.userInfo[NSURLErrorFailingURLErrorKey] as? URL) ?? webView.url
        let title: String
        switch ns.code {
        case NSURLErrorNotConnectedToInternet: title = "You're offline"
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed: title = "Site can't be found"
        case NSURLErrorTimedOut: title = "The site took too long"
        case NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasBadDate,
             NSURLErrorServerCertificateNotYetValid, NSURLErrorServerCertificateHasUnknownRoot,
             NSURLErrorSecureConnectionFailed:
            title = "Connection isn't secure"
        default: title = "Can't open this page"
        }
        suppressNextHistory = true
        webView.loadHTMLString(Scripts.errorPage(title: title, message: ns.localizedDescription, url: failingURL),
                               baseURL: failingURL)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

// MARK: - WKUIDelegate

extension BrowserTab: WKUIDelegate {
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        // target="_blank" links and window.open() after a tap open in a new tab. WebKit already stops
        // pop-ups without a tap; the blocking level decides about the rest.
        guard let manager else { return nil }
        if let reason = popupBlockReason(navigationAction) {
            ContentBlocker.shared.recordPopup()
            manager.showToast(reason, icon: "hand.raised")
            return nil
        }
        lastPopupAt = Date()
        return manager.openPopupTab(configuration: configuration, from: self).webView
    }

    private func popupBlockReason(_ action: WKNavigationAction) -> String? {
        guard let manager, let pageHost = url?.host, manager.isBlocking(host: pageHost) else { return nil }
        let target = action.request.url?.host ?? ""
        if ContentBlocker.shared.isBlockedDestination(target) { return "Blocked pop-up to \(URLHelpers.displayHost(target))" }
        guard action.navigationType != .linkActivated else { return nil } // a real link with target="_blank"
        switch manager.store.settings.blockingLevel {
        case .extreme: return "Blocked a pop-up"
        case .high where !target.isEmpty && !URLHelpers.isSameSite(target, pageHost):
            return "Blocked pop-up to \(URLHelpers.displayHost(target))"
        default: return nil
        }
    }

    func webViewDidClose(_ webView: WKWebView) {
        manager?.close(self)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: frame.securityOrigin.host, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        if !Presenter.present(alert) { completionHandler() }
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: frame.securityOrigin.host, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        if !Presenter.present(alert) { completionHandler(false) }
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: frame.securityOrigin.host, message: prompt, preferredStyle: .alert)
        alert.addTextField { field in field.text = defaultText }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text)
        })
        if !Presenter.present(alert) { completionHandler(nil) }
    }

    func webView(_ webView: WKWebView,
                 requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let permission = manager?.store.permission(for: origin.host)
        let decisions: [PermissionDecision]
        switch type {
        case .camera: decisions = [permission?.camera ?? .ask]
        case .microphone: decisions = [permission?.microphone ?? .ask]
        case .cameraAndMicrophone: decisions = [permission?.camera ?? .ask, permission?.microphone ?? .ask]
        @unknown default: decisions = [.ask]
        }
        if decisions.contains(.deny) {
            decisionHandler(.deny)
        } else if decisions.allSatisfy({ $0 == .allow }) {
            decisionHandler(.grant)
        } else {
            decisionHandler(.prompt)
        }
    }

    func webView(_ webView: WKWebView,
                 contextMenuConfigurationForElement elementInfo: WKContextMenuElementInfo,
                 completionHandler: @escaping (UIContextMenuConfiguration?) -> Void) {
        guard let linkURL = elementInfo.linkURL else {
            completionHandler(nil)
            return
        }
        let configuration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            guard let self else { return nil }
            let isPrivate = self.isPrivate
            let openNew = UIAction(title: "Open in New Tab", image: UIImage(systemName: "plus.square.on.square")) { [weak self] _ in
                self?.manager?.newTab(url: linkURL, isPrivate: isPrivate, select: false)
                self?.manager?.showToast("Opened in a background tab", icon: "plus.square.on.square")
            }
            let openPrivate = UIAction(title: "Open in Private Tab", image: UIImage(systemName: "eye.slash")) { [weak self] _ in
                self?.manager?.newTab(url: linkURL, isPrivate: true, select: true)
            }
            let copy = UIAction(title: "Copy Link", image: UIImage(systemName: "doc.on.doc")) { [weak self] _ in
                UIPasteboard.general.url = linkURL
                self?.manager?.showToast("Link copied", icon: "doc.on.doc")
            }
            let download = UIAction(title: "Download Linked File", image: UIImage(systemName: "arrow.down.circle")) { [weak self] _ in
                guard let self else { return }
                self.manager?.startDownload(url: linkURL, suggestedFilename: nil, from: self)
            }
            let share = UIAction(title: "Share", image: UIImage(systemName: "square.and.arrow.up")) { _ in
                Presenter.share([linkURL])
            }
            return UIMenu(title: linkURL.absoluteString, children: [openNew, openPrivate, copy, download, share])
        }
        completionHandler(configuration)
    }
}

// MARK: - Script messages

/// Routes messages from injected scripts to the tab that owns the sending web view.
@MainActor
final class ScriptMessageRouter: NSObject, WKScriptMessageHandler {
    weak var manager: TabManager?

    init(manager: TabManager?) {
        self.manager = manager
        super.init()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let webView = message.webView, let tab = manager?.tab(for: webView) else { return }
        tab.handleScriptMessage(name: message.name, body: message.body)
    }
}
