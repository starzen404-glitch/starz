import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking // Linux self-check only
#endif
import WebKit
import Combine

/// A filter list STARZ compiles into WebKit content blockers.
struct FilterSource: Codable, Identifiable, Equatable {
    enum Category: String, Codable {
        case ads, trackers, malware
    }

    var id: String
    var name: String
    /// Where updates come from; nil for STARZ's own lists and the user's custom filters.
    var url: String?
    /// The lowest blocking level that uses this list.
    var minLevel: BlockingLevel
    var category: Category
    var isEnabled = true
    var isUserList = false
    /// Bumped whenever the list's text changes, so its compiled copy is rebuilt.
    var revision = 0
    var lastUpdated: Date?
    var lastChecked: Date?
    var etag: String?
    var lastModified: String?
    var lastError: String?
    var total = 0
    var skipped = 0
    var ruleCount = 0
    /// Number of compiled lists per part, for the version named by `compiledKey`.
    var chunkCounts: [String: Int] = [:]
    var compiledKey: String?

    /// Identifies this revision of the list and of the converter.
    var key: String {
        let builtIn = id.hasPrefix("starz-") ? BlockLists.revision : 0
        return "r\(revision).\(builtIn).v\(FilterConverter.version)"
    }

    func identifier(_ part: FilterPart, _ chunk: Int) -> String {
        "starz.\(id).\(key).\(part.rawValue).\(chunk)"
    }

    var isCompiled: Bool { compiledKey == key }
}

/// Blocked-request counts. WebKit doesn't report what its content blockers block, so these
/// come from matching the requests a page makes against the blocked hosts (see `Scripts.blockStats`).
struct BlockingStats: Codable, Equatable {
    var ads = 0
    var trackers = 0
    var malware = 0
    var popups = 0
    var redirects = 0
    var appLaunches = 0
    var since = Date()

    var requests: Int { ads + trackers + malware }
}

/// Compiles filter lists (STARZ's own, EasyList, EasyPrivacy, Fanboy, URLhaus, custom filters and
/// user-added lists) into WebKit content rule lists, keeps them up to date, and counts what they block.
/// Blocking happens inside WebKit itself, so blocked requests never leave the device.
@MainActor
final class ContentBlocker: ObservableObject {
    static let shared = ContentBlocker()

    static let customID = "custom"
    static let updateInterval: TimeInterval = 4 * 24 * 3600
    /// When the bundled copies of EasyList, EasyPrivacy and Fanboy were downloaded.
    private static let bundledListsDate = Date(timeIntervalSince1970: 1_796_986_200) // 11 Dec 2026

    @Published private(set) var sources: [FilterSource]
    @Published private(set) var isReady = false
    @Published private(set) var isWorking = false
    @Published private(set) var status = ""
    @Published private(set) var stats: BlockingStats
    /// Changes whenever the set of compiled lists changes, so tabs know to re-apply them.
    @Published private(set) var generation = 0

    /// The level in use; set by TabManager from the settings.
    var level: BlockingLevel = .balanced {
        didSet { if level != oldValue { refresh() } }
    }

    private let store: WKContentRuleListStore? = WKContentRuleListStore.default()
    private var compiled: [String: WKContentRuleList] = [:]
    private var hosts: [String: Set<String>] = [:]
    private var extremeList: WKContentRuleList?
    private var running = false
    private var rerun = false
    private var forceUpdate = false
    private var waiters: [() -> Void] = []
    private var statsSaveTask: Task<Void, Never>?

    private static let sourcesFile = "filter-lists.json"
    private static let statsFile = "blocker-stats.json"
    private static let folder: URL = {
        let dir = FileLocations.data.appendingPathComponent("FilterLists", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    /// Internal rather than private so the Linux self-check can simulate a relaunch.
    init() {
        let saved = Storage.load([FilterSource].self, Self.sourcesFile) ?? []
        var merged = Self.defaultSources.map { builtIn -> FilterSource in
            guard var stored = saved.first(where: { $0.id == builtIn.id }) else { return builtIn }
            stored.name = builtIn.name
            stored.url = builtIn.url
            stored.minLevel = builtIn.minLevel
            stored.category = builtIn.category
            return stored
        }
        merged += saved.filter { $0.isUserList }
        sources = merged
        stats = Storage.load(BlockingStats.self, Self.statsFile) ?? BlockingStats()
    }

    private static let defaultSources: [FilterSource] = [
        FilterSource(id: "starz-ads", name: "STARZ Ads", minLevel: .low, category: .ads),
        FilterSource(id: "starz-trackers", name: "STARZ Trackers", minLevel: .low, category: .trackers),
        FilterSource(id: "urlhaus", name: "URLhaus Malware Domains",
                     url: "https://urlhaus.abuse.ch/downloads/hostfile/", minLevel: .low, category: .malware),
        FilterSource(id: customID, name: "My Filters", minLevel: .low, category: .ads),
        FilterSource(id: "easylist", name: "EasyList", url: "https://easylist.to/easylist/easylist.txt",
                     minLevel: .balanced, category: .ads),
        FilterSource(id: "easyprivacy", name: "EasyPrivacy", url: "https://easylist.to/easylist/easyprivacy.txt",
                     minLevel: .balanced, category: .trackers),
        FilterSource(id: "fanboy-annoyance", name: "Fanboy's Annoyances",
                     url: "https://secure.fanboy.co.nz/fanboy-annoyance.txt", minLevel: .high, category: .ads)
    ]

    // MARK: - Public

    /// Calls `completion` once the lists for the current level are ready (or failed).
    func prepare(_ completion: @escaping () -> Void) {
        if isReady { completion(); return }
        waiters.append(completion)
        refresh()
        // The first compile of the big lists can take a while; don't hold pages back for long.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            self?.finishPreparing()
        }
    }

    /// Rule lists for a page at the given level, in a stable order.
    func ruleLists(for level: BlockingLevel) -> [WKContentRuleList] {
        var lists: [WKContentRuleList] = []
        for source in active(level) where source.isCompiled {
            for part in parts(for: level) {
                for chunk in 0..<(source.chunkCounts[part.rawValue] ?? 0) {
                    if let list = compiled[source.identifier(part, chunk)] { lists.append(list) }
                }
            }
        }
        if level == .extreme, let extremeList { lists.append(extremeList) }
        return lists
    }

    /// The list category that blocks requests to `host` on a page from `pageHost`, if any.
    func category(ofRequestHost host: String, pageHost: String) -> FilterSource.Category? {
        guard level != .off, !URLHelpers.isSameSite(host, pageHost) else { return nil }
        var match: FilterSource.Category?
        for source in active(level) {
            guard let set = hosts[source.id], Self.matches(host, set) else { continue }
            if source.category == .malware { return .malware }
            if match == nil || source.category == .ads { match = source.category }
        }
        return match
    }

    /// True when `host` is an ad or malware server that pages must not open or redirect to.
    func isBlockedDestination(_ host: String) -> Bool {
        guard level != .off, !host.isEmpty else { return false }
        return active(level).contains { source in
            source.category != .trackers && hosts[source.id].map { Self.matches(host, $0) } == true
        }
    }

    func record(_ category: FilterSource.Category) {
        switch category {
        case .ads: stats.ads += 1
        case .trackers: stats.trackers += 1
        case .malware: stats.malware += 1
        }
        saveStatsSoon()
    }

    func recordPopup() { stats.popups += 1; saveStatsSoon() }
    func recordRedirect() { stats.redirects += 1; saveStatsSoon() }
    func recordAppLaunch() { stats.appLaunches += 1; saveStatsSoon() }

    func resetStats() {
        stats = BlockingStats()
        Storage.save(stats, Self.statsFile)
    }

    /// Downloads every list now, whatever its age.
    func updateNow() {
        forceUpdate = true
        refresh()
    }

    func setEnabled(_ enabled: Bool, id: String) {
        guard let i = sources.firstIndex(where: { $0.id == id }) else { return }
        sources[i].isEnabled = enabled
        saveSources()
        generation += 1
        refresh()
    }

    var customFilters: String {
        (try? String(contentsOf: textURL(Self.customID), encoding: .utf8)) ?? ""
    }

    func setCustomFilters(_ text: String) {
        guard text != customFilters, let i = sources.firstIndex(where: { $0.id == Self.customID }) else { return }
        try? text.write(to: textURL(Self.customID), atomically: true, encoding: .utf8)
        sources[i].revision += 1
        saveSources()
        refresh()
    }

    /// Adds a list by URL (Adblock Plus syntax or a hosts file) and downloads it.
    @discardableResult
    func addList(url: URL) -> Bool {
        guard ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              !sources.contains(where: { $0.url == url.absoluteString }) else { return false }
        let name = url.deletingPathExtension().lastPathComponent
        sources.append(FilterSource(id: "user-" + UUID().uuidString.prefix(8).lowercased(),
                                    name: name.isEmpty ? (url.host ?? "Filter list") : name,
                                    url: url.absoluteString, minLevel: .low, category: .ads, isUserList: true))
        saveSources()
        refresh()
        return true
    }

    func removeList(id: String) {
        sources.removeAll { $0.id == id && $0.isUserList }
        hosts[id] = nil
        try? FileManager.default.removeItem(at: textURL(id))
        try? FileManager.default.removeItem(at: hostsURL(id))
        saveSources()
        generation += 1
        refresh()
    }

    // MARK: - Pipeline

    /// Compiles whatever the current level needs, removes stale lists, then downloads due updates.
    func refresh() {
        guard !running else { rerun = true; return }
        running = true
        isWorking = true
        Task {
            repeat {
                rerun = false
                await compileNeeded()
                finishPreparing()
                await removeStaleLists()
                await updateDueLists()
            } while rerun
            running = false
            isWorking = false
            status = ""
        }
    }

    private func finishPreparing() {
        guard !waiters.isEmpty || !isReady else { return }
        isReady = true
        let pending = waiters
        waiters = []
        pending.forEach { $0() }
    }

    private func active(_ level: BlockingLevel) -> [FilterSource] {
        sources.filter { $0.isEnabled && $0.minLevel <= level && level != .off }
    }

    private func parts(for level: BlockingLevel) -> [FilterPart] {
        level >= .high ? [.net, .hide, .site] : [.net, .hide]
    }

    private func compileNeeded() async {
        guard let store else { return }
        if level == .extreme && extremeList == nil {
            extremeList = await store.compile("starz.extreme.v1", Self.extremeRules)
        }
        for source in active(level) {
            await ensureCompiled(source.id, store: store)
        }
    }

    /// Looks up the compiled lists of one source, converting and compiling it when they're missing.
    private func ensureCompiled(_ id: String, store: WKContentRuleListStore) async {
        guard let source = sources.first(where: { $0.id == id }) else { return }
        if source.isCompiled, hosts[id] != nil || loadHosts(source) {
            var found: [String: WKContentRuleList] = [:]
            for part in FilterPart.allCases {
                for chunk in 0..<(source.chunkCounts[part.rawValue] ?? 0) {
                    let identifier = source.identifier(part, chunk)
                    var list = compiled[identifier]
                    if list == nil { list = await store.lookUp(identifier) }
                    if let list { found[identifier] = list }
                }
            }
            if found.count == source.chunkCounts.values.reduce(0, +) {
                if found.keys.contains(where: { compiled[$0] == nil }) {
                    compiled.merge(found) { $1 }
                    generation += 1
                }
                return
            }
        }
        guard let text = await text(for: source) else { return }
        status = "Preparing \(source.name)…"
        let conversion = await Task.detached(priority: .userInitiated) { FilterConverter.convert(text) }.value

        var counts: [String: Int] = [:]
        var dropped = 0
        for part in FilterPart.allCases {
            let (rules, exceptions) = conversion.part(part)
            let chunks = FilterConverter.chunks(rules)
            counts[part.rawValue] = chunks.count
            for (index, chunk) in chunks.enumerated() {
                let identifier = source.identifier(part, index)
                let result = await compileRobustly(identifier, rules: chunk, exceptions: exceptions, store: store)
                dropped += result.dropped
                if let list = result.list { compiled[identifier] = list }
            }
        }
        saveHosts(conversion.blockedHosts, for: source)
        hosts[id] = conversion.blockedHosts

        guard let i = sources.firstIndex(where: { $0.id == id }), sources[i].key == source.key else { return }
        sources[i].chunkCounts = counts
        sources[i].compiledKey = source.key
        sources[i].total = conversion.total
        sources[i].skipped = conversion.skipped + dropped
        sources[i].ruleCount = conversion.ruleCount - dropped
        saveSources()
        generation += 1
    }

    /// Compiles one chunk. If WebKit rejects it, finds and drops the rules it can't compile,
    /// so one unusual filter doesn't disable a whole list.
    private func compileRobustly(_ identifier: String, rules: [[String: Any]], exceptions: [[String: Any]],
                                 store: WKContentRuleListStore) async -> (list: WKContentRuleList?, dropped: Int) {
        if let list = await compile(identifier, rules + exceptions, store) { return (list, 0) }
        let goodRules = await usable(rules, store)
        let goodExceptions = await usable(exceptions, store)
        await removeProbe(store)
        let list = await compile(identifier, goodRules + goodExceptions, store)
        let dropped = rules.count + exceptions.count - goodRules.count - goodExceptions.count
        print("STARZ: \(identifier) dropped \(dropped) rules WebKit couldn't compile")
        return (list, list == nil ? rules.count : dropped)
    }

    private func usable(_ rules: [[String: Any]], _ store: WKContentRuleListStore) async -> [[String: Any]] {
        if rules.isEmpty { return [] }
        if await compile("starz.probe", rules, store) != nil { return rules }
        if rules.count == 1 { return [] }
        let mid = rules.count / 2
        let first = await usable(Array(rules[..<mid]), store)
        return first + (await usable(Array(rules[mid...]), store))
    }

    private func compile(_ identifier: String, _ rules: [[String: Any]],
                         _ store: WKContentRuleListStore) async -> WKContentRuleList? {
        guard !rules.isEmpty else { return nil }
        let json = await Task.detached(priority: .userInitiated) { FilterConverter.json(rules) }.value
        return await store.compile(identifier, json)
    }

    private func removeProbe(_ store: WKContentRuleListStore) async {
        await store.remove("starz.probe")
    }

    /// Deletes compiled lists of older revisions and of removed lists.
    private func removeStaleLists() async {
        guard let store else { return }
        let identifiers = await store.identifiers()
        let current = Set(sources.filter(\.isCompiled).flatMap { source in
            FilterPart.allCases.flatMap { part in
                (0..<(source.chunkCounts[part.rawValue] ?? 0)).map { source.identifier(part, $0) }
            }
        } + ["starz.extreme.v1"])
        for identifier in identifiers where !current.contains(identifier) {
            await store.remove(identifier)
            compiled[identifier] = nil
        }
    }

    // MARK: - Text and host files

    private func textURL(_ id: String) -> URL { Self.folder.appendingPathComponent(id + ".txt") }
    private func hostsURL(_ id: String) -> URL { Self.folder.appendingPathComponent(id + ".hosts") }

    private func text(for source: FilterSource) async -> String? {
        switch source.id {
        case "starz-ads": return BlockLists.adsFilters
        case "starz-trackers": return BlockLists.trackerFilters
        default:
            let downloaded = textURL(source.id)
            let bundled = Bundle.main.url(forResource: source.id, withExtension: "txt")
            guard let url = FileManager.default.fileExists(atPath: downloaded.path) ? downloaded : bundled else {
                return source.id == Self.customID ? "" : nil // not downloaded yet
            }
            return await Task.detached { try? String(contentsOf: url, encoding: .utf8) }.value
        }
    }

    /// Host files start with the source key they were made from.
    private func saveHosts(_ set: Set<String>, for source: FilterSource) {
        let text = source.key + "\n" + set.joined(separator: "\n")
        try? text.write(to: hostsURL(source.id), atomically: true, encoding: .utf8)
    }

    private func loadHosts(_ source: FilterSource) -> Bool {
        guard let text = try? String(contentsOf: hostsURL(source.id), encoding: .utf8) else { return false }
        var lines = text.split(separator: "\n").map(String.init)
        guard lines.first == source.key else { return false }
        lines.removeFirst()
        hosts[source.id] = Set(lines)
        return true
    }

    private static func matches(_ host: String, _ set: Set<String>) -> Bool {
        var candidate = Substring(host.lowercased())
        while true {
            if set.contains(String(candidate)) { return true }
            guard let dot = candidate.firstIndex(of: ".") else { return false }
            candidate = candidate[candidate.index(after: dot)...]
        }
    }

    // MARK: - Updates

    private func updateDueLists() async {
        let force = forceUpdate
        forceUpdate = false
        let now = Date()
        for source in sources where source.isEnabled && source.url != nil && (force || source.minLevel <= level) {
            let last = source.lastChecked ?? source.lastUpdated ?? (Bundle.main.url(forResource: source.id, withExtension: "txt") != nil ? Self.bundledListsDate : nil)
            if !force, let last, now.timeIntervalSince(last) < Self.updateInterval { continue }
            status = "Updating \(source.name)…"
            await download(source)
        }
        if let store, sources.contains(where: { $0.minLevel <= level && $0.isEnabled && !$0.isCompiled }) {
            for source in active(level) where !source.isCompiled { await ensureCompiled(source.id, store: store) }
        }
    }

    private func download(_ source: FilterSource) async {
        guard let string = source.url, let url = URL(string: string) else { return }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 60)
        // Send the validators only when the list was downloaded before (not for bundled copies).
        if FileManager.default.fileExists(atPath: textURL(source.id).path) {
            if let etag = source.etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
            if let modified = source.lastModified { request.setValue(modified, forHTTPHeaderField: "If-Modified-Since") }
        }
        var update = source
        update.lastChecked = Date()
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let http = response as? HTTPURLResponse
            switch http?.statusCode ?? 0 {
            case 304:
                update.lastError = nil
            case 200:
                guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1),
                      data.count < 40_000_000, Self.looksLikeFilterList(text) else {
                    update.lastError = "Not a filter list"
                    break
                }
                try text.write(to: textURL(source.id), atomically: true, encoding: .utf8)
                update.revision += 1
                update.lastUpdated = Date()
                update.etag = http?.value(forHTTPHeaderField: "ETag")
                update.lastModified = http?.value(forHTTPHeaderField: "Last-Modified")
                update.lastError = nil
            default:
                update.lastError = "Server answered \(http?.statusCode ?? 0)"
            }
        } catch {
            update.lastError = error.localizedDescription
        }
        guard let i = sources.firstIndex(where: { $0.id == source.id }) else { return }
        sources[i] = update
        saveSources()
    }

    /// Rejects web pages (captive portals, error pages) served instead of a list.
    static func looksLikeFilterList(_ text: String) -> Bool {
        let start = text.prefix(512).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !start.hasPrefix("<"), !start.contains("<html") else { return false }
        return FilterConverter.convert(String(text.prefix(200_000))).ruleCount > 0
    }

    // MARK: - Persistence

    private func saveSources() { Storage.save(sources, Self.sourcesFile) }

    private func saveStatsSoon() {
        statsSaveTask?.cancel()
        statsSaveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled, let self else { return }
            Storage.save(self.stats, Self.statsFile)
        }
    }

    /// Extreme level: no third-party scripts, frames or cookies.
    private static let extremeRules = """
    [{"trigger":{"url-filter":".*","resource-type":["script","document"],"load-type":["third-party"]},"action":{"type":"block"}},
     {"trigger":{"url-filter":".*","load-type":["third-party"]},"action":{"type":"block-cookies"}}]
    """
}

/// The completion-handler API, wrapped for async use.
private extension WKContentRuleListStore {
    func lookUp(_ identifier: String) async -> WKContentRuleList? {
        await withCheckedContinuation { done in
            lookUpContentRuleList(forIdentifier: identifier) { list, _ in done.resume(returning: list) }
        }
    }

    func compile(_ identifier: String, _ json: String) async -> WKContentRuleList? {
        await withCheckedContinuation { done in
            compileContentRuleList(forIdentifier: identifier, encodedContentRuleList: json) { list, error in
                if let error { print("STARZ: \(identifier) didn't compile: \(error.localizedDescription)") }
                done.resume(returning: list)
            }
        }
    }

    func identifiers() async -> [String] {
        await withCheckedContinuation { done in
            getAvailableContentRuleListIdentifiers { done.resume(returning: $0 ?? []) }
        }
    }

    func remove(_ identifier: String) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            removeContentRuleList(forIdentifier: identifier) { _ in done.resume() }
        }
    }
}
