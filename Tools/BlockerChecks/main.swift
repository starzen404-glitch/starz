// Runs ContentBlocker's real pipeline (convert, compile, cache, update, stats) on Linux against
// stand-in WebKit/Combine modules. See README.md › Ad blocker checks.
import Foundation
import WebKit

var failures = 0
func check(_ ok: Bool, _ what: String) {
    print((ok ? "ok   " : "FAIL ") + what)
    if !ok { failures += 1 }
}

@MainActor func settle(_ blocker: ContentBlocker) async {
    try? await Task.sleep(nanoseconds: 100_000_000)
    while blocker.isWorking { try? await Task.sleep(nanoseconds: 50_000_000) }
}

let store = WKContentRuleListStore.shared
let listServer = CommandLine.arguments.dropFirst().first // optional http URL of a list to add

@MainActor func run() async {
    // Fresh install at the default level.
    let blocker = ContentBlocker()
    var ready = false
    blocker.prepare { ready = true }
    await settle(blocker)
    check(ready && blocker.isReady, "prepare() completes")
    func src(_ id: String) -> FilterSource { blocker.sources.first { $0.id == id }! }
    for id in ["starz-ads", "starz-trackers", "custom", "easylist", "easyprivacy"] {
        check(src(id).isCompiled, "\(id) compiled at Balanced (\(src(id).ruleCount) rules, \(src(id).skipped) unsupported)")
    }
    check(!src("fanboy-annoyance").isCompiled, "Fanboy not compiled below High")
    check(!src("urlhaus").isCompiled, "URLhaus waits for its first download")
    check(src("easylist").chunkCounts["net"] == 2, "EasyList network rules split into 2 lists")
    let balancedLists = blocker.ruleLists(for: .balanced)
    check(balancedLists.allSatisfy { $0.ruleCount <= 150_000 } && balancedLists.count >= 7, "\(balancedLists.count) lists at Balanced, none over 150k rules")
    check(blocker.ruleLists(for: .off).isEmpty, "no lists when Off")
    check(blocker.ruleLists(for: .low).count < balancedLists.count, "Low uses fewer lists")

    check(blocker.category(ofRequestHost: "securepubads.g.doubleclick.net", pageHost: "news.example") == .ads, "doubleclick counted as an ad")
    check(blocker.category(ofRequestHost: "www.google-analytics.com", pageHost: "news.example") == .trackers, "google-analytics counted as a tracker")
    check(blocker.category(ofRequestHost: "cdn.news.example", pageHost: "www.news.example") == nil, "same-site request not counted")
    check(blocker.category(ofRequestHost: "fonts.gstatic.com", pageHost: "news.example") == nil, "fonts.gstatic.com not counted")
    check(blocker.isBlockedDestination("popads.net"), "popads.net is a blocked destination")
    check(!blocker.isBlockedDestination("www.youtube.com"), "youtube.com is not")

    // Relaunch: everything comes from the store, nothing is compiled again.
    let callsBefore = store.compileCalls
    let relaunched = ContentBlocker()
    relaunched.prepare {}
    await settle(relaunched)
    check(store.compileCalls == callsBefore, "relaunch reuses compiled lists (\(store.compileCalls - callsBefore) compiles)")
    check(relaunched.ruleLists(for: .balanced).count == balancedLists.count, "relaunch has the same lists")
    check(relaunched.category(ofRequestHost: "securepubads.g.doubleclick.net", pageHost: "x.example") == .ads, "relaunch reloads blocked hosts")

    // Higher levels.
    relaunched.level = .high
    await settle(relaunched)
    check(relaunched.sources.first { $0.id == "fanboy-annoyance" }!.isCompiled, "Fanboy compiled at High")
    check(relaunched.ruleLists(for: .high).count > relaunched.ruleLists(for: .balanced).count, "High adds site hiding and Fanboy")
    relaunched.level = .extreme
    await settle(relaunched)
    check(relaunched.ruleLists(for: .extreme).count == relaunched.ruleLists(for: .high).count + 1, "Extreme adds its own list")

    // Custom filters, including one the store rejects.
    relaunched.setCustomFilters("||badhost.example^\n||other.example^$script\n/REJECT/\n||x.example/REJECT^")
    await settle(relaunched)
    let custom = relaunched.sources.first { $0.id == "custom" }!
    check(custom.isCompiled && custom.ruleCount == 2, "custom filters compiled, rejected rule dropped (rules \(custom.ruleCount), unsupported \(custom.skipped))")
    check(relaunched.category(ofRequestHost: "badhost.example", pageHost: "a.example") == .ads, "custom host counted")
    check(!store.lists.keys.contains { $0.hasPrefix("starz.custom.r0.") }, "old custom revision removed from the store")
    check(store.lists["starz.probe"] == nil, "probe list cleaned up")

    // Disabling a list removes it from the page lists.
    let withEasyPrivacy = relaunched.ruleLists(for: .balanced).count
    relaunched.setEnabled(false, id: "easyprivacy")
    await settle(relaunched)
    let easyPrivacyLists = relaunched.sources.first { $0.id == "easyprivacy" }!.chunkCounts.filter { $0.key != "site" }.values.reduce(0, +)
    check(relaunched.ruleLists(for: .balanced).count == withEasyPrivacy - easyPrivacyLists, "disabled list not applied")
    check(relaunched.category(ofRequestHost: "www.google-analytics.com", pageHost: "n.example") != .trackers || relaunched.sources.contains { $0.id == "starz-trackers" && $0.isEnabled }, "tracker stats follow enabled lists")
    relaunched.setEnabled(true, id: "easyprivacy")
    await settle(relaunched)

    // User list download.
    if let listServer, let url = URL(string: listServer) {
        check(relaunched.addList(url: url), "user list added")
        check(!relaunched.addList(url: url), "same URL not added twice")
        await settle(relaunched)
        let user = relaunched.sources.first { $0.isUserList }!
        check(user.isCompiled && user.lastError == nil && user.lastUpdated != nil, "user list downloaded and compiled (\(user.ruleCount) rules, error: \(user.lastError ?? "none"))")
        check(relaunched.category(ofRequestHost: "tracker.userlist.example", pageHost: "a.example") == .ads, "user list hosts counted")
        relaunched.removeList(id: user.id)
        await settle(relaunched)
        check(!store.lists.keys.contains { $0.contains(user.id) }, "removed user list deleted from the store")
    }

    check(!ContentBlocker.looksLikeFilterList("<!DOCTYPE html><html><body>Login</body></html>"), "HTML page rejected as a list")
    check(ContentBlocker.looksLikeFilterList("127.0.0.1 evil.example\n"), "hosts file accepted")

    let failedUpdates = relaunched.sources.filter { $0.lastError != nil }.map { "\($0.name): \($0.lastError!)" }
    print("update errors (expected here: only listed hosts are reachable):", failedUpdates)
    print(failures == 0 ? "ALL CHECKS PASSED" : "\(failures) CHECK(S) FAILED")
    exit(failures == 0 ? 0 : 1)
}

Task { await run() }
dispatchMain()
