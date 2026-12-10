import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var downloads: DownloadManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        BrandMark(style: .inline, subtitle: "Version \(AppInfo.version)")
                        Spacer()
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Theme.accent)
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Theme.surface)

                Section("Websites") {
                    NavigationLink { WorkspacesSettingsView() } label: {
                        SettingsRowLabel(icon: "square.stack.3d.up", title: "Workspaces & Open All",
                                         value: "\(store.workspaces.count)")
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Browsing") {
                    NavigationLink { SearchEngineSettingsView() } label: {
                        SettingsRowLabel(icon: "magnifyingglass", title: "Search Engine",
                                         value: store.settings.searchEngine.name)
                    }
                    Toggle(isOn: $store.settings.defaultDesktopMode) {
                        SettingsRowLabel(icon: "desktopcomputer", title: "Request Desktop Websites")
                    }
                    Toggle(isOn: $store.settings.restoreTabsOnLaunch) {
                        SettingsRowLabel(icon: "square.on.square", title: "Reopen Tabs on Launch")
                    }
                    Toggle(isOn: $store.settings.showRecentlyVisited) {
                        SettingsRowLabel(icon: "clock", title: "Show Recently Visited")
                    }
                    Toggle(isOn: $store.settings.blockAutoplay) {
                        SettingsRowLabel(icon: "play.slash", title: "Block Video Autoplay")
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Privacy & Security") {
                    NavigationLink { PrivacySettingsView() } label: {
                        SettingsRowLabel(icon: "hand.raised", title: "Privacy")
                    }
                    NavigationLink { ContentBlockingSettingsView() } label: {
                        SettingsRowLabel(icon: "shield.lefthalf.filled", title: "Ad & Tracker Blocker",
                                         value: store.settings.adBlockingEnabled || store.settings.trackerBlockingEnabled ? "On" : "Off")
                    }
                    NavigationLink { SitePermissionsView() } label: {
                        SettingsRowLabel(icon: "checkmark.shield", title: "Website Permissions")
                    }
                    NavigationLink { ClearDataView() } label: {
                        SettingsRowLabel(icon: "trash", title: "Clear Browsing Data", iconTint: Theme.danger)
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Library") {
                    NavigationLink { BookmarksView(showsDone: false) } label: {
                        SettingsRowLabel(icon: "bookmark", title: "Bookmarks", value: "\(store.bookmarks.count)")
                    }
                    NavigationLink { HistoryView(showsDone: false) } label: {
                        SettingsRowLabel(icon: "clock.arrow.circlepath", title: "History")
                    }
                    NavigationLink { DownloadSettingsView() } label: {
                        SettingsRowLabel(icon: "arrow.down.circle", title: "Downloads")
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Data") {
                    NavigationLink { BackupSettingsView() } label: {
                        SettingsRowLabel(icon: "externaldrive", title: "Backup & Restore")
                    }
                    NavigationLink { AboutView() } label: {
                        SettingsRowLabel(icon: "info.circle", title: "About STARZ")
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .starzList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

enum AppInfo {
    static var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(short) (\(build))"
    }

    static var bundleID: String { Bundle.main.bundleIdentifier ?? "com.starz.browser" }
}

// MARK: - Search engine

struct SearchEngineSettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            Section {
                ForEach(SearchEngine.allCases) { engine in
                    Button {
                        store.settings.searchEngine = engine
                        Haptics.light()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(engine.name)
                                    .font(.starz(16, .medium))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(engine.detail)
                                    .font(.starz(12, .regular))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            if store.settings.searchEngine == engine {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("Searches go straight to the engine you choose. STARZ doesn't see or store them, apart from your local history.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Search Engine")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Privacy

struct PrivacySettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Private by design", systemImage: "lock.shield.fill")
                        .font(.starz(16, .semibold))
                        .foregroundStyle(Theme.accent)
                    Text("STARZ has no accounts, no cloud sync, no analytics and no telemetry. Your history, bookmarks, workspaces, settings and downloads are stored only on this device.")
                        .font(.starz(14, .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.vertical, 6)
            }
            .listRowBackground(Theme.surface)

            Section {
                Toggle(isOn: $store.settings.historyEnabled) {
                    SettingsRowLabel(icon: "clock", title: "Save Browsing History")
                }
                Toggle(isOn: $store.settings.stripTrackingParameters) {
                    SettingsRowLabel(icon: "link.badge.plus", title: "Remove Tracking from Links")
                }
                Toggle(isOn: $store.settings.popupBlockingEnabled) {
                    SettingsRowLabel(icon: "rectangle.on.rectangle.slash", title: "Block Pop-ups")
                }
                Toggle(isOn: $store.settings.javaScriptEnabled) {
                    SettingsRowLabel(icon: "curlybraces", title: "Allow JavaScript")
                }
            } footer: {
                Text("Remove Tracking strips identifiers such as utm_source, fbclid and gclid from addresses. Pop-up and autoplay changes apply to new tabs. Turning JavaScript off makes many sites stop working.")
            }
            .listRowBackground(Theme.surface)

            Section {
                NavigationLink { SitePermissionsView() } label: {
                    SettingsRowLabel(icon: "checkmark.shield", title: "Website Permissions")
                }
                NavigationLink { ClearDataView() } label: {
                    SettingsRowLabel(icon: "trash", title: "Clear Browsing Data", iconTint: Theme.danger)
                }
            } footer: {
                Text("Private tabs never save history, and their cookies and website data are erased when the last private tab closes.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Content blocking

struct ContentBlockingSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager

    private var exemptSites: [SitePermission] { store.sitePermissions.filter { $0.adBlockExempt } }

    var body: some View {
        List {
            Section {
                Toggle(isOn: $store.settings.adBlockingEnabled) {
                    SettingsRowLabel(icon: "rectangle.slash", title: "Block Ads")
                }
                Toggle(isOn: $store.settings.trackerBlockingEnabled) {
                    SettingsRowLabel(icon: "eye.trianglebadge.exclamationmark", title: "Block Trackers")
                }
                Toggle(isOn: $store.settings.cosmeticFilteringEnabled) {
                    SettingsRowLabel(icon: "wand.and.stars", title: "Hide Empty Ad Spaces")
                }
                .disabled(!store.settings.adBlockingEnabled)
            } footer: {
                Text("Built-in lists block \(BlockLists.adDomains.count) ad networks and \(BlockLists.trackerDomains.count + BlockLists.trackerPatterns.count) trackers. Blocking happens inside WebKit on this device; no list is downloaded and nothing is reported. Changes apply to the next page you load.")
            }
            .listRowBackground(Theme.surface)

            Section {
                if exemptSites.isEmpty {
                    Text("No exceptions. To allow ads on a site you want to support, open its menu and turn off Block Ads on This Site.")
                        .font(.starz(13, .regular))
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    ForEach(exemptSites) { site in
                        HStack {
                            Image(systemName: "globe").foregroundStyle(Theme.textSecondary)
                            Text(site.host).font(.starz(15, .medium))
                        }
                    }
                    .onDelete { offsets in
                        let hosts = offsets.map { exemptSites[$0].host }
                        for host in hosts { store.setAdBlockExempt(false, host: host) }
                    }
                }
            } header: {
                Text("Allowed Sites")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Ad & Tracker Blocker")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Site permissions

struct SitePermissionsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAdd = false
    @State private var newHost = ""

    var body: some View {
        List {
            Section {
                if store.sitePermissions.isEmpty {
                    Text("No custom permissions. Websites ask before using your camera or microphone.")
                        .font(.starz(13, .regular))
                        .foregroundStyle(Theme.textSecondary)
                }
                ForEach(store.sitePermissions) { site in
                    NavigationLink {
                        SitePermissionDetailView(host: site.host)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(site.host).font(.starz(15, .semibold))
                            Text(summary(site))
                                .font(.starz(12, .regular))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .onDelete { offsets in
                    let hosts = offsets.map { store.sitePermissions[$0].host }
                    for host in hosts { store.removePermission(host: host) }
                }
                Button {
                    newHost = ""
                    showAdd = true
                } label: {
                    Label("Add Website", systemImage: "plus").foregroundStyle(Theme.accent)
                }
            } footer: {
                Text("Choose per website whether it may use the camera and microphone, run JavaScript, or show ads.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Website Permissions")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Add Website", isPresented: $showAdd) {
            TextField("example.com", text: $newHost)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Add") {
                let host = URLHelpers.webURL(from: newHost)?.host ?? newHost
                guard !host.isEmpty else { return }
                var p = SitePermission(host: host)
                p.camera = .deny
                p.microphone = .deny
                store.updatePermission(p)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("New entries start with camera and microphone denied.")
        }
    }

    private func summary(_ site: SitePermission) -> String {
        var parts: [String] = []
        if site.camera != .ask { parts.append("Camera: \(site.camera.label)") }
        if site.microphone != .ask { parts.append("Mic: \(site.microphone.label)") }
        if site.javaScriptBlocked { parts.append("JavaScript off") }
        if site.adBlockExempt { parts.append("Ads allowed") }
        return parts.isEmpty ? "Default" : parts.joined(separator: " · ")
    }
}

struct SitePermissionDetailView: View {
    let host: String
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    private var permission: SitePermission { store.permission(for: host) ?? SitePermission(host: host) }

    private func binding<T>(_ keyPath: WritableKeyPath<SitePermission, T>) -> Binding<T> {
        Binding(
            get: { permission[keyPath: keyPath] },
            set: { newValue in
                var p = permission
                p[keyPath: keyPath] = newValue
                store.updatePermission(p)
            })
    }

    var body: some View {
        List {
            Section {
                Picker(selection: binding(\.camera)) {
                    ForEach(PermissionDecision.allCases) { Text($0.label).tag($0) }
                } label: {
                    SettingsRowLabel(icon: "camera", title: "Camera")
                }
                Picker(selection: binding(\.microphone)) {
                    ForEach(PermissionDecision.allCases) { Text($0.label).tag($0) }
                } label: {
                    SettingsRowLabel(icon: "mic", title: "Microphone")
                }
                Toggle(isOn: binding(\.javaScriptBlocked)) {
                    SettingsRowLabel(icon: "curlybraces", title: "Block JavaScript")
                }
                Toggle(isOn: binding(\.adBlockExempt)) {
                    SettingsRowLabel(icon: "rectangle.badge.checkmark", title: "Allow Ads")
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                Button("Reset Permissions", role: .destructive) {
                    store.removePermission(host: host)
                    dismiss()
                }
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle(host)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Clear data

struct ClearDataView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager
    @EnvironmentObject private var downloads: DownloadManager
    @State private var clearHistory = true
    @State private var clearCookies = true
    @State private var clearCache = true
    @State private var clearDownloadList = false
    @State private var closeTabs = false
    @State private var confirming = false
    @State private var working = false

    var body: some View {
        List {
            Section {
                Toggle("Browsing History", isOn: $clearHistory)
                Toggle("Cookies & Website Data", isOn: $clearCookies)
                Toggle("Cached Images & Files", isOn: $clearCache)
                Toggle("Download List", isOn: $clearDownloadList)
                Toggle("Close All Tabs", isOn: $closeTabs)
            } footer: {
                Text("Clearing cookies signs you out of websites. Downloaded files stay in the Files app; bookmarks and workspaces are kept.")
            }
            .listRowBackground(Theme.surface)

            Section {
                Button {
                    confirming = true
                } label: {
                    HStack {
                        Spacer()
                        if working {
                            ProgressView().tint(Theme.danger)
                        } else {
                            Text("Clear Selected Data").font(.starz(16, .semibold))
                        }
                        Spacer()
                    }
                    .foregroundStyle(Theme.danger)
                }
                .disabled(working || !(clearHistory || clearCookies || clearCache || clearDownloadList || closeTabs))
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Clear Browsing Data")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Clear the selected data?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Clear Data", role: .destructive, action: clear)
        } message: {
            Text("This can't be undone.")
        }
    }

    private func clear() {
        working = true
        if clearHistory { store.clearHistory() }
        if clearDownloadList { downloads.clearFinished() }
        if closeTabs {
            tabs.closeAll(isPrivate: true)
            tabs.closeAll(isPrivate: false)
        }
        tabs.clearWebsiteData(cookies: clearCookies, cache: clearCache) {
            working = false
            Haptics.success()
            tabs.showToast("Browsing data cleared", icon: "checkmark.circle")
        }
    }
}

// MARK: - Downloads

struct DownloadSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var downloads: DownloadManager

    var body: some View {
        List {
            Section {
                Toggle(isOn: $store.settings.askBeforeDownloading) {
                    SettingsRowLabel(icon: "questionmark.circle", title: "Ask Before Downloading")
                }
                Toggle(isOn: $store.settings.mediaDetectionEnabled) {
                    SettingsRowLabel(icon: "film.stack", title: "Detect Media on Pages")
                }
            } footer: {
                Text("Media detection lists videos, audio and files on the page so you can save them. Streams protected by DRM, or delivered only in pieces, can't be downloaded. Applies to new tabs.")
            }
            .listRowBackground(Theme.surface)

            Section {
                NavigationLink { DownloadsView(showsDone: false) } label: {
                    SettingsRowLabel(icon: "arrow.down.circle", title: "Downloads",
                                     value: ByteFormat.string(downloads.storageUsed))
                }
                Button { Presenter.openDownloadsInFiles() } label: {
                    SettingsRowLabel(icon: "folder", title: "Show Downloads in Files")
                }
                Button { downloads.clearFinished() } label: {
                    SettingsRowLabel(icon: "list.bullet.rectangle", title: "Clear Download List")
                }
            } footer: {
                Text("Downloads are saved to On My iPhone/iPad › STARZ › Downloads in the Files app. Use Save to Files on any download to copy it to iCloud Drive or another folder.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Downloads")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Backup

struct BackupSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var tabs: TabManager
    @State private var includeHistory = false
    @State private var importing = false
    @State private var pendingImport: URL? = nil
    @State private var errorMessage: String? = nil

    var body: some View {
        List {
            Section {
                Toggle("Include History", isOn: $includeHistory)
                Button {
                    do {
                        let url = try store.makeBackup(includeHistory: includeHistory)
                        Presenter.exportToFiles([url])
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                } label: {
                    SettingsRowLabel(icon: "square.and.arrow.up", title: "Export Backup…")
                }
            } header: {
                Text("Export")
            } footer: {
                Text("Saves your workspaces, websites, bookmarks, settings and permissions to a file you choose. Keep a copy before reinstalling STARZ.")
            }
            .listRowBackground(Theme.surface)

            Section {
                Button { importing = true } label: {
                    SettingsRowLabel(icon: "square.and.arrow.down", title: "Restore from Backup…")
                }
            } header: {
                Text("Restore")
            } footer: {
                Text("Replaces your current workspaces, bookmarks and settings with the ones in the backup.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Backup & Restore")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): pendingImport = url
            case .failure(let error): errorMessage = error.localizedDescription
            }
        }
        .confirmationDialog("Restore this backup?",
                            isPresented: Binding(get: { pendingImport != nil },
                                                 set: { if !$0 { pendingImport = nil } }),
                            titleVisibility: .visible) {
            Button("Replace Current Data", role: .destructive) {
                guard let url = pendingImport else { return }
                do {
                    try store.restoreBackup(from: url)
                    tabs.showToast("Backup restored", icon: "checkmark.circle")
                } catch {
                    errorMessage = error.localizedDescription
                }
                pendingImport = nil
            }
        }
        .alert("Something went wrong",
               isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }
}

// MARK: - About

struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    BrandMark(style: .stacked, subtitle: "Private Browser")
                    Text("Version \(AppInfo.version)")
                        .font(.starz(13, .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            .listRowBackground(Color.clear)

            Section("Your data") {
                infoRow("Storage", "On this device only")
                infoRow("Sync", "None")
                infoRow("Analytics & telemetry", "None")
                infoRow("Bundle ID", AppInfo.bundleID)
            }
            .listRowBackground(Theme.surface)

            Section {
                Text("STARZ keeps everything in its own app container. Re-signing or updating the app keeps your data as long as the bundle ID stays \(AppInfo.bundleID) and you install over the existing app rather than deleting it first. Use Backup & Restore as an extra safety net.")
                    .font(.starz(13, .regular))
                    .foregroundStyle(Theme.textSecondary)
            } header: {
                Text("Updating & re-signing")
            }
            .listRowBackground(Theme.surface)

            Section {
                Text("Built with SwiftUI and Apple WebKit.")
                    .font(.starz(13, .regular))
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.starz(15, .medium))
            Spacer()
            Text(value)
                .font(.starz(14, .regular))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}
