import Foundation

// MARK: - Search engines

enum SearchEngine: String, Codable, CaseIterable, Identifiable {
    case duckDuckGo, google, bing, brave, startpage, ecosia

    var id: String { rawValue }

    var name: String {
        switch self {
        case .duckDuckGo: return "DuckDuckGo"
        case .google: return "Google"
        case .bing: return "Bing"
        case .brave: return "Brave Search"
        case .startpage: return "Startpage"
        case .ecosia: return "Ecosia"
        }
    }

    var detail: String {
        switch self {
        case .duckDuckGo: return "Private search, no profiling"
        case .google: return "Most comprehensive results"
        case .bing: return "Microsoft search"
        case .brave: return "Independent, private index"
        case .startpage: return "Google results, privately"
        case .ecosia: return "Plants trees with ad revenue"
        }
    }

    func searchURL(for query: String) -> URL {
        let base: String
        let param: String
        switch self {
        case .duckDuckGo: base = "https://duckduckgo.com/"; param = "q"
        case .google: base = "https://www.google.com/search"; param = "q"
        case .bing: base = "https://www.bing.com/search"; param = "q"
        case .brave: base = "https://search.brave.com/search"; param = "q"
        case .startpage: base = "https://www.startpage.com/do/search"; param = "query"
        case .ecosia: base = "https://www.ecosia.org/search"; param = "q"
        }
        guard var components = URLComponents(string: base) else { return URL(string: "https://duckduckgo.com")! }
        components.queryItems = [URLQueryItem(name: param, value: query)]
        // "+" is legal in a query but servers read it as a space; encode it explicitly.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url ?? URL(string: base)!
    }
}

// MARK: - Shortcuts & workspaces

struct Shortcut: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var url: String
    var icon: String = "globe"
    var includeInOpenAll: Bool = true
}

extension Shortcut {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        url = (try? c.decode(String.self, forKey: .url)) ?? ""
        icon = (try? c.decode(String.self, forKey: .icon)) ?? "globe"
        includeInOpenAll = (try? c.decode(Bool.self, forKey: .includeInOpenAll)) ?? true
    }
}

/// A named collection of websites (shown as "Collection" in the UI).
struct Workspace: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var icon: String = "square.stack.3d.up"
    var shortcuts: [Shortcut] = []

    var openAllCount: Int { shortcuts.filter { $0.includeInOpenAll }.count }
}

extension Workspace {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = (try? c.decode(String.self, forKey: .name)) ?? "Collection"
        icon = (try? c.decode(String.self, forKey: .icon)) ?? "square.stack.3d.up"
        shortcuts = (try? c.decode([Shortcut].self, forKey: .shortcuts)) ?? []
    }

    static var defaults: [Workspace] {
        [
            Workspace(name: "Main", icon: "star", shortcuts: [
                Shortcut(title: "Wikipedia", url: "https://www.wikipedia.org", icon: "book"),
                Shortcut(title: "YouTube", url: "https://www.youtube.com", icon: "play.rectangle"),
                Shortcut(title: "GitHub", url: "https://github.com", icon: "chevron.left.forwardslash.chevron.right"),
                Shortcut(title: "Gmail", url: "https://mail.google.com", icon: "envelope"),
                Shortcut(title: "Reddit", url: "https://www.reddit.com", icon: "bubble.left.and.bubble.right"),
                Shortcut(title: "News", url: "https://news.ycombinator.com", icon: "newspaper"),
                Shortcut(title: "Maps", url: "https://www.openstreetmap.org", icon: "map")
            ]),
            Workspace(name: "Study", icon: "graduationcap", shortcuts: [
                Shortcut(title: "Wikipedia", url: "https://www.wikipedia.org", icon: "book"),
                Shortcut(title: "Khan Academy", url: "https://www.khanacademy.org", icon: "graduationcap"),
                Shortcut(title: "Wolfram", url: "https://www.wolframalpha.com", icon: "function"),
                Shortcut(title: "Scholar", url: "https://scholar.google.com", icon: "magnifyingglass")
            ]),
            Workspace(name: "Entertainment", icon: "play.rectangle", shortcuts: [
                Shortcut(title: "YouTube", url: "https://www.youtube.com", icon: "play.rectangle"),
                Shortcut(title: "Twitch", url: "https://www.twitch.tv", icon: "gamecontroller"),
                Shortcut(title: "Netflix", url: "https://www.netflix.com", icon: "film"),
                Shortcut(title: "Spotify", url: "https://open.spotify.com", icon: "music.note")
            ]),
            Workspace(name: "Work", icon: "briefcase", shortcuts: [
                Shortcut(title: "Gmail", url: "https://mail.google.com", icon: "envelope"),
                Shortcut(title: "Calendar", url: "https://calendar.google.com", icon: "calendar"),
                Shortcut(title: "Drive", url: "https://drive.google.com", icon: "folder"),
                Shortcut(title: "Notion", url: "https://www.notion.so", icon: "doc.text")
            ])
        ]
    }
}

// MARK: - Library

struct Bookmark: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var url: String
    var dateAdded: Date = Date()
}

extension Bookmark {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        url = (try? c.decode(String.self, forKey: .url)) ?? ""
        dateAdded = (try? c.decode(Date.self, forKey: .dateAdded)) ?? Date()
    }
}

struct HistoryEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var url: String
    var date: Date = Date()
}

extension HistoryEntry {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        url = (try? c.decode(String.self, forKey: .url)) ?? ""
        date = (try? c.decode(Date.self, forKey: .date)) ?? Date()
    }
}

/// A saved (non-private) tab, used to restore the session on launch.
struct TabRecord: Codable {
    var url: String
    var title: String
    var isSelected: Bool
}

// MARK: - Site permissions

enum PermissionDecision: String, Codable, CaseIterable, Identifiable {
    case ask, allow, deny
    var id: String { rawValue }
    var label: String {
        switch self {
        case .ask: return "Ask"
        case .allow: return "Allow"
        case .deny: return "Deny"
        }
    }
}

struct SitePermission: Identifiable, Codable, Hashable {
    var host: String
    var camera: PermissionDecision = .ask
    var microphone: PermissionDecision = .ask
    var javaScriptBlocked: Bool = false
    /// Runs JavaScript on this site even when it is switched off globally.
    var javaScriptAllowed: Bool = false
    var adBlockExempt: Bool = false

    var id: String { host }

    /// True when the entry still carries any non-default choice.
    var isMeaningful: Bool {
        camera != .ask || microphone != .ask || javaScriptBlocked || javaScriptAllowed || adBlockExempt
    }
}

extension SitePermission {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        host = (try? c.decode(String.self, forKey: .host)) ?? ""
        camera = (try? c.decode(PermissionDecision.self, forKey: .camera)) ?? .ask
        microphone = (try? c.decode(PermissionDecision.self, forKey: .microphone)) ?? .ask
        javaScriptBlocked = (try? c.decode(Bool.self, forKey: .javaScriptBlocked)) ?? false
        javaScriptAllowed = (try? c.decode(Bool.self, forKey: .javaScriptAllowed)) ?? false
        adBlockExempt = (try? c.decode(Bool.self, forKey: .adBlockExempt)) ?? false
    }
}

// MARK: - Settings

enum ThemeName: String, Codable, CaseIterable, Identifiable {
    case arctic, matrix, nebula, titanium, crimson, pink
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum FontStyle: String, Codable, CaseIterable, Identifiable {
    case futuristic, orbitron, rajdhani, shareTechMono, system, sfMono
    var id: String { rawValue }

    var title: String {
        switch self {
        case .futuristic: return "Futuristic"
        case .orbitron: return "Orbitron"
        case .rajdhani: return "Rajdhani"
        case .shareTechMono: return "Share Tech Mono"
        case .system: return "System"
        case .sfMono: return "SF Mono"
        }
    }

    var detail: String {
        switch self {
        case .futuristic: return "Orbitron titles, Rajdhani text"
        case .orbitron: return "Wide geometric"
        case .rajdhani: return "Narrow technical"
        case .shareTechMono: return "Terminal monospace"
        case .system: return "San Francisco"
        case .sfMono: return "San Francisco monospace"
        }
    }
}

enum ControlDensity: String, Codable, CaseIterable, Identifiable {
    case compact, standard, large
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var scale: CGFloat {
        switch self {
        case .compact: return 0.86
        case .standard: return 1
        case .large: return 1.14
        }
    }
}


/// How hard the content blocker works. Each level adds to the one before it.
enum BlockingLevel: Int, Codable, CaseIterable, Identifiable, Comparable {
    case off, low, balanced, high, extreme

    var id: Int { rawValue }
    static func < (a: BlockingLevel, b: BlockingLevel) -> Bool { a.rawValue < b.rawValue }

    var title: String {
        switch self {
        case .off: return "Off"
        case .low: return "Low"
        case .balanced: return "Balanced"
        case .high: return "High"
        case .extreme: return "Extreme"
        }
    }

    var summary: String {
        switch self {
        case .off: return "Nothing is blocked."
        case .low: return "Known ad, tracker and malware servers, plus your own filters."
        case .balanced: return "Adds EasyList and EasyPrivacy: most ads, trackers and pop-unders."
        case .high: return "Adds site-specific hiding, Fanboy's Annoyances (cookie banners, pop-ups) and blocks tab-under redirects."
        case .extreme: return "Adds blocking of all third-party scripts, frames and cookies, and all script pop-ups. Breaks many sites, embedded video players included."
        }
    }
}

struct AppSettings: Codable, Equatable {
    var searchEngine: SearchEngine = .duckDuckGo
    var activeWorkspaceID: UUID? = nil

    // Open All
    var openAllReplacesTabs: Bool = false
    var openAllSwitchToFirst: Bool = true
    var openAllLazyLoad: Bool = false

    // Browsing
    var defaultDesktopMode: Bool = false
    var restoreTabsOnLaunch: Bool = true
    var showRecentlyVisited: Bool = true
    var blockAutoplay: Bool = false

    // Privacy
    var historyEnabled: Bool = true
    var stripTrackingParameters: Bool = true
    var javaScriptEnabled: Bool = true

    // Content blocking
    var blockingLevel: BlockingLevel = .balanced
    /// Websites may only open other apps (YouTube, Google, App Store…) after a tap and a confirmation.
    var blockAppRedirects: Bool = true

    // Appearance
    var theme: ThemeName = .arctic
    /// A custom accent (0xRRGGBB); nil uses the theme's own.
    var accentHex: Int? = nil
    var fontStyle: FontStyle = .futuristic
    var fontScale: Double = 1
    var controlDensity: ControlDensity = .compact

    // Downloads
    var mediaDetectionEnabled: Bool = true
    var askBeforeDownloading: Bool = true

    init() {}
}

extension AppSettings {
    /// Lenient decoding: unknown or missing keys fall back to defaults, so settings
    /// written by older or newer versions of STARZ always load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decode(T.self, forKey: key)) ?? fallback
        }
        self.init()
        searchEngine = value(.searchEngine, d.searchEngine)
        activeWorkspaceID = try? c.decode(UUID.self, forKey: .activeWorkspaceID)
        openAllReplacesTabs = value(.openAllReplacesTabs, d.openAllReplacesTabs)
        openAllSwitchToFirst = value(.openAllSwitchToFirst, d.openAllSwitchToFirst)
        openAllLazyLoad = value(.openAllLazyLoad, d.openAllLazyLoad)
        defaultDesktopMode = value(.defaultDesktopMode, d.defaultDesktopMode)
        restoreTabsOnLaunch = value(.restoreTabsOnLaunch, d.restoreTabsOnLaunch)
        showRecentlyVisited = value(.showRecentlyVisited, d.showRecentlyVisited)
        blockAutoplay = value(.blockAutoplay, d.blockAutoplay)
        historyEnabled = value(.historyEnabled, d.historyEnabled)
        stripTrackingParameters = value(.stripTrackingParameters, d.stripTrackingParameters)
        javaScriptEnabled = value(.javaScriptEnabled, d.javaScriptEnabled)
        blockAppRedirects = value(.blockAppRedirects, d.blockAppRedirects)
        if let level = try? c.decode(BlockingLevel.self, forKey: .blockingLevel) {
            blockingLevel = level
        } else if let legacy = try? decoder.container(keyedBy: LegacyKeys.self),
                  (try? legacy.decode(Bool.self, forKey: .adBlockingEnabled)) == false,
                  (try? legacy.decode(Bool.self, forKey: .trackerBlockingEnabled)) == false {
            blockingLevel = .off // the user had switched both old blockers off
        }
        theme = value(.theme, d.theme)
        accentHex = try? c.decode(Int.self, forKey: .accentHex)
        fontStyle = value(.fontStyle, d.fontStyle)
        fontScale = value(.fontScale, d.fontScale)
        controlDensity = value(.controlDensity, d.controlDensity)
        mediaDetectionEnabled = value(.mediaDetectionEnabled, d.mediaDetectionEnabled)
        askBeforeDownloading = value(.askBeforeDownloading, d.askBeforeDownloading)
    }
}

extension AppSettings {
    /// Changes whenever anything that affects how STARZ looks changes.
    var appearanceKey: String {
        "\(theme.rawValue)|\(accentHex ?? -1)|\(fontStyle.rawValue)|\(fontScale)|\(controlDensity.rawValue)"
    }
}

private enum LegacyKeys: String, CodingKey {
    case adBlockingEnabled, trackerBlockingEnabled
}

// MARK: - Backup

struct BackupFile: Codable {
    var app: String = "STARZ"
    var formatVersion: Int = 1
    var exportedAt: Date = Date()
    var workspaces: [Workspace]
    var bookmarks: [Bookmark]
    var settings: AppSettings
    var sitePermissions: [SitePermission]
    var history: [HistoryEntry]?
}

struct STARZError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
