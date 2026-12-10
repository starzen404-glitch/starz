import Foundation
import WebKit

/// Compiles STARZ's built-in blocklists into WebKit content rule lists.
/// Blocking happens inside WebKit itself, so blocked requests never leave the device.
@MainActor
final class ContentBlocker {
    static let shared = ContentBlocker()

    private(set) var ads: WKContentRuleList?
    private(set) var trackers: WKContentRuleList?
    private(set) var cosmetic: WKContentRuleList?
    private(set) var isReady = false

    private var waiters: [() -> Void] = []
    private var started = false

    func prepare(_ completion: @escaping () -> Void) {
        if isReady { completion(); return }
        waiters.append(completion)
        guard !started else { return }
        started = true
        Task { await self.compileAll() }
    }

    private func compileAll() async {
        let store: WKContentRuleListStore? = WKContentRuleListStore.default()
        if let store {
            ads = await compile(store, "starz.ads.v1", BlockLists.adsJSON())
            trackers = await compile(store, "starz.trackers.v1", BlockLists.trackersJSON())
            cosmetic = await compile(store, "starz.cosmetic.v1", BlockLists.cosmeticJSON())
        }
        isReady = true
        let pending = waiters
        waiters = []
        pending.forEach { $0() }
    }

    private func compile(_ store: WKContentRuleListStore, _ identifier: String, _ json: String) async -> WKContentRuleList? {
        do {
            return try await store.compileContentRuleList(forIdentifier: identifier, encodedContentRuleList: json)
        } catch {
            print("STARZ: could not compile \(identifier): \(error)")
            return nil
        }
    }
}

/// Built-in filter lists. Domain rules only apply to third-party requests, so visiting
/// a listed site directly still works.
enum BlockLists {
    static let adDomains: [String] = [
        "doubleclick.net", "googlesyndication.com", "googleadservices.com", "adservice.google.com",
        "2mdn.net", "adnxs.com", "adsrvr.org", "amazon-adsystem.com", "criteo.com", "criteo.net",
        "taboola.com", "outbrain.com", "pubmatic.com", "rubiconproject.com", "openx.net",
        "casalemedia.com", "indexww.com", "smartadserver.com", "adform.net", "yieldmo.com",
        "sharethrough.com", "triplelift.com", "33across.com", "media.net", "revcontent.com",
        "mgid.com", "zedo.com", "advertising.com", "adcolony.com", "applovin.com",
        "moatads.com", "serving-sys.com", "teads.tv", "spotxchange.com", "springserve.com",
        "contextweb.com", "gumgum.com", "lijit.com", "sovrn.com", "bidswitch.net",
        "adsafeprotected.com", "doubleverify.com", "popads.net", "popcash.net", "propellerads.com",
        "adsterra.com", "exoclick.com", "juicyads.com", "trafficjunky.net", "adcash.com",
        "hilltopads.net", "clickadu.com", "adroll.com", "bidr.io", "mathtag.com",
        "lkqd.net", "innovid.com", "tremorhub.com", "undertone.com", "adition.com",
        "smaato.net", "inmobi.com", "chartboost.com", "vungle.com", "mopub.com",
        "flashtalking.com", "yieldlab.net", "connatix.com", "primis.tech", "buysellads.com",
        "servedby-buysellads.com", "adblade.com", "nativo.com", "kargo.com", "emxdgt.com",
        "adkernel.com", "onetag-sys.com", "seedtag.com", "richaudience.com", "improvedigital.com",
        "360yield.com", "sonobi.com", "adsymptotic.com", "ads.yahoo.com", "zergnet.com",
        "infolinks.com", "admixer.net", "adtelligent.com", "yieldlove.com", "adhese.com",
        "e-planning.net", "smartclip.net", "stickyadstv.com", "videohub.tv", "adzerk.net",
        "carbonads.net", "admanmedia.com", "popmyads.com", "onclickads.net", "onclkds.com",
        "adskeeper.com", "adspyglass.com", "a-ads.com", "coinzilla.com", "bitmedia.io",
        "ad-maven.com", "admaven.com", "richpush.co", "pushame.com", "pushwhy.com"
    ]

    static let trackerDomains: [String] = [
        "google-analytics.com", "googletagmanager.com", "analytics.google.com", "googleoptimize.com",
        "scorecardresearch.com", "quantserve.com", "quantcount.com", "hotjar.com", "hotjar.io",
        "mixpanel.com", "mxpnl.com", "segment.io", "cdn.segment.com", "api.segment.io",
        "amplitude.com", "fullstory.com", "mouseflow.com", "crazyegg.com", "clarity.ms",
        "nr-data.net", "chartbeat.com", "chartbeat.net", "parsely.com", "parse.ly",
        "comscore.com", "krxd.net", "bluekai.com", "demdex.net", "omtrdc.net",
        "everesttech.net", "2o7.net", "agkn.com", "tapad.com", "rlcdn.com",
        "liveramp.com", "bounceexchange.com", "exelator.com", "crwdcntrl.net", "addthis.com",
        "sharethis.com", "heapanalytics.com", "kissmetrics.com", "statcounter.com",
        "analytics.tiktok.com", "tr.snapchat.com", "ct.pinterest.com", "px.ads.linkedin.com",
        "snap.licdn.com", "static.ads-twitter.com", "analytics.twitter.com", "bat.bing.com",
        "mc.yandex.ru", "hs-analytics.net", "hsadspixel.net", "track.hubspot.com",
        "cdn.optimizely.com", "stats.wp.com", "pixel.wp.com", "mparticle.com",
        "adobedtm.com", "tealiumiq.com", "tiqcdn.com",
        "omniture.com", "newrelic.com", "luckyorange.com", "luckyorange.net",
        "inspectlet.com", "smartlook.com", "logrocket.io", "contentsquare.net",
        "quantummetric.com", "glassboxdigital.io", "pingdom.net", "trackcmp.net",
        "criteo.com", "outbrain.com", "taboola.com", "media6degrees.com", "dotomi.com",
        "zemanta.com", "yieldify.com", "permutive.com", "permutive.app", "ipredictive.com",
        "adsrvr.org", "eyeota.net", "lotame.com", "id5-sync.com", "33across.com"
    ]

    /// Path-level tracker rules for first-party SDKs that sites also use for logins.
    static let trackerPatterns: [String] = [
        "^https?://connect\\.facebook\\.net/.*/fbevents\\.js",
        "^https?://([^/:]+\\.)?facebook\\.com/tr[/?]",
        "^https?://([^/:]+\\.)?google\\.com/pagead/",
        "^https?://([^/:]+\\.)?youtube\\.com/api/stats/ads",
        "^https?://([^/:]+\\.)?youtube\\.com/pagead/"
    ]

    static let cosmeticSelectors: [String] = [
        "ins.adsbygoogle", ".adsbygoogle", "[id^=\"google_ads_iframe\"]", "[id^=\"div-gpt-ad\"]",
        "[data-ad-slot]", "[data-google-query-id]", "amp-ad", "amp-embed[type=\"taboola\"]",
        ".trc_rbox_container", ".OUTBRAIN", "#taboola-below-article-thumbnails",
        ".ad-banner", ".ad-container", ".ad-slot", ".advertisement", ".adsbox",
        ".sponsored-ad", ".ad-unit", "#ad-banner", ".banner-ad", ".top-ad", ".sidebar-ad"
    ]

    static func adsJSON() -> String {
        serialize(adDomains.map(domainRule))
    }

    static func trackersJSON() -> String {
        var rules = trackerDomains.map(domainRule)
        for pattern in trackerPatterns {
            let trigger: [String: Any] = ["url-filter": pattern, "load-type": ["third-party"]]
            let rule: [String: Any] = ["trigger": trigger, "action": ["type": "block"]]
            rules.append(rule)
        }
        return serialize(rules)
    }

    static func cosmeticJSON() -> String {
        let trigger: [String: Any] = ["url-filter": ".*"]
        let action: [String: Any] = ["type": "css-display-none", "selector": cosmeticSelectors.joined(separator: ", ")]
        let rule: [String: Any] = ["trigger": trigger, "action": action]
        return serialize([rule])
    }

    private static func domainRule(_ domain: String) -> [String: Any] {
        let escaped = domain.replacingOccurrences(of: ".", with: "\\.")
        let trigger: [String: Any] = [
            "url-filter": "^https?://([^/:]+\\.)?" + escaped + "[/:]",
            "load-type": ["third-party"]
        ]
        return ["trigger": trigger, "action": ["type": "block"]]
    }

    private static func serialize(_ rules: [[String: Any]]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: rules),
              let json = String(data: data, encoding: .utf8) else { return "[]" }
        return json
    }
}
