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
                    BrandMark(style: .inline, subtitle: "Version \(AppInfo.version)")
                        .padding(.vertical, 4)
                }
                .listRowBackground(Theme.surface)

                Section("General") {
                    Toggle(isOn: Binding(get: { store.settings.blockingLevel != .off },
                                         set: { store.settings.blockingLevel = $0 ? .balanced : .off })) {
                        SettingsRowLabel(icon: "shield.lefthalf.filled", title: "Ad Blocker")
                    }
                    Toggle(isOn: $store.settings.blockAppRedirects) {
                        SettingsRowLabel(icon: "arrow.up.forward.app", title: "Block App Redirects")
                    }
                    NavigationLink { AppearanceSettingsView() } label: {
                        SettingsRowLabel(icon: "paintpalette", title: "Theme",
                                         value: store.settings.theme.title)
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Websites") {
                    NavigationLink { WorkspacesSettingsView() } label: {
                        SettingsRowLabel(icon: "square.stack.3d.up", title: "Collections & Open All",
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
                                         value: store.settings.blockingLevel.title)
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

// MARK: - Appearance

struct AppearanceSettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            Section("Theme") {
                ForEach(ThemeName.allCases) { theme in
                    let palette = Palette.named(theme)
                    Button {
                        store.settings.theme = theme
                        store.settings.accentHex = nil
                    } label: {
                        HStack(spacing: 12) {
                            HStack(spacing: 0) {
                                Color(hex: palette.background)
                                Color(hex: palette.surface)
                                Color(hex: palette.accent)
                            }
                            .frame(width: 42, height: 18)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.stroke))
                            Text(theme.title.uppercased())
                                .font(.starz(13, .semibold))
                                .tracking(1)
                                .foregroundStyle(Theme.textPrimary)
                            if theme == .arctic {
                                Text("Default").font(.starz(12, .regular)).foregroundStyle(Theme.textTertiary)
                            }
                            Spacer()
                            if store.settings.theme == theme {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                    ForEach(Palette.accents, id: \.self) { hex in
                        let selected = Theme.palette.accent == hex
                        Button {
                            store.settings.accentHex = Int(hex) == Int(Palette.named(store.settings.theme).accent) ? nil : Int(hex)
                        } label: {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(hex: hex))
                                .frame(height: 28)
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selected ? Theme.textPrimary : Color.clear, lineWidth: 1.5)
                                    .padding(-3))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(format: "Accent #%06X", hex))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 8)
            } header: {
                Text("Accent")
            } footer: {
                Text("Choosing a theme resets the accent to the theme's own.")
            }
            .listRowBackground(Theme.surface)

            Section("Font") {
                ForEach(FontStyle.allCases) { style in
                    Button { store.settings.fontStyle = style } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(style.title)
                                    .font(preview(style))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(style.detail)
                                    .font(.starz(12, .regular))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                            Spacer()
                            if store.settings.fontStyle == style {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Font size").font(.starz(14, .medium))
                        Spacer()
                        Text("\(Int((store.settings.fontScale * 100).rounded()))%")
                            .font(.starzMono(12))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Slider(value: $store.settings.fontScale, in: 0.85...1.3, step: 0.05)
                        .tint(Theme.accent)
                }
                .padding(.vertical, 4)
                Picker(selection: $store.settings.controlDensity) {
                    ForEach(ControlDensity.allCases) { Text($0.title).tag($0) }
                } label: {
                    Text("Controls").font(.starz(14, .medium))
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 4)
            } header: {
                Text("Size")
            } footer: {
                Text("Controls sets the size of toolbar buttons, the address bar and list rows.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Theme")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Each font option is shown in its own face, at the normal size.
    private func preview(_ style: FontStyle) -> Font {
        switch style {
        case .system: return .system(size: 15, weight: .medium)
        case .sfMono: return .system(size: 14, weight: .medium, design: .monospaced)
        case .orbitron, .futuristic: return .custom("Orbitron-Medium", fixedSize: 13)
        case .rajdhani: return .custom("Rajdhani-SemiBold", fixedSize: 16)
        case .shareTechMono: return .custom("ShareTechMono-Regular", fixedSize: 15)
        }
    }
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
                    Text("STARZ has no accounts, no cloud sync, no analytics and no telemetry. Your history, bookmarks, collections, settings and downloads are stored only on this device.")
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
            } footer: {
                Text("Remove Tracking strips identifiers such as utm_source, fbclid and gclid from addresses. Pop-ups, redirects and JavaScript are under Ad & Tracker Blocker.")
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
    @ObservedObject private var blocker = ContentBlocker.shared
    @State private var showAddList = false
    @State private var newListURL = ""
    @State private var showAddSite = false
    @State private var newSite = ""

    private var allowedSites: [SitePermission] { store.sitePermissions.filter { $0.adBlockExempt } }
    private var level: BlockingLevel { store.settings.blockingLevel }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Slider(value: Binding(
                        get: { Double(level.rawValue) },
                        set: { store.settings.blockingLevel = BlockingLevel(rawValue: Int($0.rounded())) ?? .balanced }),
                           in: 0...4, step: 1)
                    .tint(Theme.accent)
                    HStack {
                        ForEach(BlockingLevel.allCases) { item in
                            Text(item.title.uppercased())
                                .font(.starz(10, item == level ? .bold : .regular))
                                .foregroundStyle(item == level ? Theme.accent : Theme.textTertiary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    Text(level.summary)
                        .font(.starz(13, .regular))
                        .foregroundStyle(level == .extreme ? Theme.danger : Theme.textSecondary)
                    if blocker.isWorking {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(blocker.status.isEmpty ? "Preparing filters…" : blocker.status)
                                .font(.starz(12, .regular))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
                .padding(.vertical, 6)
            } header: {
                Text("Blocking Strength")
            } footer: {
                Text("Blocking happens inside WebKit on this device. Changes apply to the next page you load.")
            }
            .listRowBackground(Theme.surface)

            Section {
                Toggle(isOn: $store.settings.blockAppRedirects) {
                    SettingsRowLabel(icon: "arrow.up.forward.app", title: "Block App Redirects")
                }
                Toggle(isOn: $store.settings.javaScriptEnabled) {
                    SettingsRowLabel(icon: "curlybraces", title: "Allow JavaScript")
                }
            } header: {
                Text("Protection")
            } footer: {
                Text("Block App Redirects keeps YouTube, Google and App Store links inside STARZ, and pages may open another app only after you tap and confirm. Turning JavaScript off stops most ads and scripts, but many sites stop working; you can switch it per site from the page menu.")
            }
            .listRowBackground(Theme.surface)

            Section {
                statRow("Requests blocked", blocker.stats.requests)
                statRow("Ads", blocker.stats.ads)
                statRow("Trackers", blocker.stats.trackers)
                statRow("Malware", blocker.stats.malware)
                statRow("Pop-ups", blocker.stats.popups)
                statRow("Redirects", blocker.stats.redirects)
                statRow("App launches", blocker.stats.appLaunches)
                Button("Reset Statistics", role: .destructive) { blocker.resetStats() }
            } header: {
                Text("Statistics")
            } footer: {
                Text("Since \(blocker.stats.since.formatted(date: .abbreviated, time: .omitted)). WebKit doesn't report what it blocks, so STARZ counts the requests pages make to blocked servers. Rules that match only part of an address aren't counted, so the real numbers are higher.")
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(blocker.sources) { source in
                    Toggle(isOn: Binding(get: { source.isEnabled },
                                         set: { blocker.setEnabled($0, id: source.id) })) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(source.name).font(.starz(15, .medium))
                            Text(detail(source))
                                .font(.starz(11, .regular))
                                .foregroundStyle(source.lastError == nil ? Theme.textTertiary : Theme.danger)
                        }
                    }
                    .swipeActions {
                        if source.isUserList {
                            Button("Delete", role: .destructive) { blocker.removeList(id: source.id) }
                        }
                    }
                }
                NavigationLink { CustomFiltersView() } label: {
                    Label("Edit My Filters", systemImage: "pencil").foregroundStyle(Theme.accent)
                }
                Button {
                    newListURL = ""
                    showAddList = true
                } label: {
                    Label("Add List by URL", systemImage: "plus").foregroundStyle(Theme.accent)
                }
                Button {
                    blocker.updateNow()
                } label: {
                    Label("Update Lists Now", systemImage: "arrow.clockwise").foregroundStyle(Theme.accent)
                }
                .disabled(blocker.isWorking)
            } header: {
                Text("Filter Lists")
            } footer: {
                Text("Lists update automatically every 4 days. Each list applies from the level shown. Some filters use features WebKit doesn't have (scriptlets, procedural hiding); those are counted as unsupported.")
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(allowedSites) { site in
                    HStack {
                        Image(systemName: "globe").foregroundStyle(Theme.textSecondary)
                        Text(site.host).font(.starz(15, .medium))
                    }
                }
                .onDelete { offsets in
                    let hosts = offsets.map { allowedSites[$0].host }
                    for host in hosts { store.setAdBlockExempt(false, host: host) }
                }
                Button {
                    newSite = ""
                    showAddSite = true
                } label: {
                    Label("Add Website", systemImage: "plus").foregroundStyle(Theme.accent)
                }
            } header: {
                Text("Allowlist")
            } footer: {
                Text("Nothing is blocked on these sites. You can also use Block Ads on This Site in the page menu.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("Ad & Tracker Blocker")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Add Filter List", isPresented: $showAddList) {
            TextField("https://example.com/list.txt", text: $newListURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Button("Add") {
                if let url = URL(string: newListURL.trimmingCharacters(in: .whitespaces)) { blocker.addList(url: url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Adblock Plus–style lists and hosts files are supported. User lists apply from Low.")
        }
        .alert("Allow Website", isPresented: $showAddSite) {
            TextField("example.com", text: $newSite)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Add") {
                let host = URLHelpers.webURL(from: newSite)?.host ?? newSite
                if !host.isEmpty { store.setAdBlockExempt(true, host: host) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func statRow(_ title: String, _ value: Int) -> some View {
        HStack {
            Text(title).font(.starz(14, .regular))
            Spacer()
            Text(value.formatted())
                .font(.starz(14, .medium))
                .foregroundStyle(Theme.textSecondary)
                .monospacedDigit()
        }
    }

    private func detail(_ source: FilterSource) -> String {
        var parts = ["From \(source.minLevel.title)"]
        if let error = source.lastError {
            parts.append(error)
        } else if source.isCompiled {
            parts.append("\(source.ruleCount.formatted()) rules")
            if source.skipped > 0 { parts.append("\(source.skipped.formatted()) unsupported") }
        } else if source.url != nil && source.lastUpdated == nil && Bundle.main.url(forResource: source.id, withExtension: "txt") == nil {
            parts.append("Not downloaded yet")
        } else if source.minLevel > level {
            parts.append("Not in use")
        } else {
            parts.append("Preparing")
        }
        if let date = source.lastUpdated {
            parts.append("updated " + date.formatted(.relative(presentation: .named)))
        }
        return parts.joined(separator: " · ")
    }
}

struct CustomFiltersView: View {
    @State private var text = ContentBlocker.shared.customFilters

    var body: some View {
        List {
            Section {
                TextEditor(text: $text)
                    .font(.system(size: 13, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(minHeight: 260)
                    .scrollContentBackground(.hidden)
            } footer: {
                Text("One filter per line in Adblock Plus syntax, for example:\n||ads.example.com^\n||example.com/banner/*\nexample.com##.sponsor-box\n@@||example.com/needed.js\nLines starting with ! are comments.")
            }
            .listRowBackground(Theme.surface)
        }
        .starzList()
        .navigationTitle("My Filters")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { ContentBlocker.shared.setCustomFilters(text) }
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
        if site.javaScriptAllowed { parts.append("JavaScript on") }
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
                Picker(selection: Binding(
                    get: { permission.javaScriptBlocked ? PermissionDecision.deny : permission.javaScriptAllowed ? .allow : .ask },
                    set: { choice in
                        var p = permission
                        p.javaScriptBlocked = choice == .deny
                        p.javaScriptAllowed = choice == .allow
                        store.updatePermission(p)
                    })) {
                    Text("Default").tag(PermissionDecision.ask)
                    Text("Allow").tag(PermissionDecision.allow)
                    Text("Block").tag(PermissionDecision.deny)
                } label: {
                    SettingsRowLabel(icon: "curlybraces", title: "JavaScript")
                }
                Toggle(isOn: binding(\.adBlockExempt)) {
                    SettingsRowLabel(icon: "rectangle.badge.checkmark", title: "Don't Block Anything")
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
                Text("Clearing cookies signs you out of websites. Downloaded files stay in the Files app; bookmarks and collections are kept.")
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
                Text("Saves your collections, websites, bookmarks, settings and permissions to a file you choose. Keep a copy before reinstalling STARZ.")
            }
            .listRowBackground(Theme.surface)

            Section {
                Button { importing = true } label: {
                    SettingsRowLabel(icon: "square.and.arrow.down", title: "Restore from Backup…")
                }
            } header: {
                Text("Restore")
            } footer: {
                Text("Replaces your current collections, bookmarks and settings with the ones in the backup.")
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

            Section {
                Text("The ad blocker uses EasyList and EasyPrivacy by The EasyList authors (easylist.to), and Fanboy's Annoyance List by Fanboy (fanboy.co.nz), dual-licensed under GPLv3 and CC BY-SA 3.0, plus the URLhaus malware domain list by abuse.ch (CC0). The lists are bundled and updated unchanged.")
                    .font(.starz(13, .regular))
                    .foregroundStyle(Theme.textSecondary)
            } header: {
                Text("Filter lists")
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
