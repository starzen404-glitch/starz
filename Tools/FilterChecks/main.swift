// Self-check for STARZ's filter converter. Runs outside Xcode:
//   swiftc STARZ/Browser/FilterConverter.swift Tools/FilterChecks/main.swift -o /tmp/filterchecks
//   /tmp/filterchecks [list.txt …] [--json out-dir]
// With list files it also prints conversion statistics and can write the WebKit JSON for inspection.
import Foundation

func check(_ condition: Bool, _ message: String) {
    if !condition { print("FAIL: \(message)"); exit(1) }
}

func filter(_ rule: [String: Any]) -> String { (rule["trigger"] as? [String: Any])?["url-filter"] as? String ?? "" }
func matches(_ pattern: String, _ url: String) -> Bool { url.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }

// Domain anchor: matches the host and its subdomains, not look-alikes.
var c = FilterConverter.convert("||ads.example.com^")
check(c.blocking.count == 1 && c.blockedHosts == ["ads.example.com"], "domain rule")
let domainFilter = filter(c.blocking[0])
check(matches(domainFilter, "https://ads.example.com/x.js"), "domain matches host")
check(matches(domainFilter, "https://cdn.ads.example.com/x.js"), "domain matches subdomain")
check(!matches(domainFilter, "https://badads.example.com.evil.net/"), "domain no partial host")
check(!matches(domainFilter, "https://site.com/?u=ads.example.com"), "domain not in query")

// Options: third-party, types, domains, exceptions.
c = FilterConverter.convert("||tracker.net^$script,third-party,domain=a.com|b.org")
let trigger = c.blocking[0]["trigger"] as! [String: Any]
check(trigger["resource-type"] as! [String] == ["script"], "type option")
check(trigger["load-type"] as! [String] == ["third-party"], "third-party option")
check(trigger["if-domain"] as! [String] == ["*a.com", "*b.org"], "domain option")
check(c.blockedHosts.isEmpty, "restricted rule is not a blanket host block")

c = FilterConverter.convert("/banner/*/ad_\n@@||good.com/banner/$image")
check(c.blocking.count == 1 && c.exceptions.count == 1, "exception kept separately")
check((c.blocking[0]["trigger"] as! [String: Any])["resource-type"] as! [String] == FilterConverter.subresourceTypes,
      "path rules never block the page itself")
check(matches(filter(c.blocking[0]), "https://x.com/banner/300/ad_1.png"), "wildcard path")
check((c.exceptions[0]["action"] as! [String: Any])["type"] as! String == "ignore-previous-rules", "exception action")

c = FilterConverter.convert("@@||news.com^$document\n@@||blog.com^$generichide")
check(c.exceptions.count == 1 && c.hideExceptions.count == 2, "whole-site vs hide-only exceptions")

// Unsupported syntax is skipped, not mistranslated.
c = FilterConverter.convert("||x.com^$redirect=noop.js\n/ad(s|v)/\nexample.com#?#div:has-text(Ad)\n##+js(nobab)\n/ads?{3}/")
check(c.blocking.isEmpty && c.skipped == 5, "unsupported filters skipped (\(c.skipped))")

// Element hiding.
c = FilterConverter.convert("##.ad-box\n##.keep\n#@#.keep\nexample.com,~sub.example.com##.promo\n~a.com##.x")
check(c.genericHide == [".ad-box"], "generic hide with exception")
check(c.siteHide.count == 2, "site hide rules")

// Hosts files and comments.
c = FilterConverter.convert("# comment\n0.0.0.0 malware.test\n127.0.0.1 localhost\nphish.example\n")
check(c.blockedHosts == ["malware.test", "phish.example"], "hosts file \(c.blockedHosts)")

c = FilterConverter.convert("*$ping,third-party\n||beacon.net^$ping")
check(c.blocking.count == 1 && c.skipped == 1, "approximate types never become match-all rules")

check(FilterConverter.urlFilter("|https://a.com/x.js|") == "^https://a\\.com/x\\.js$", "anchors")
print("All converter checks passed")

// Optional: convert real lists.
var args = Array(CommandLine.arguments.dropFirst())
var outDir: String?
if let i = args.firstIndex(of: "--json"), i + 1 < args.count { outDir = args[i + 1]; args.removeSubrange(i...(i + 1)) }
for path in args {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { print("can't read \(path)"); continue }
    let start = Date()
    let r = FilterConverter.convert(text)
    let ms = Int(Date().timeIntervalSince(start) * 1000)
    print("\((path as NSString).lastPathComponent): \(r.total) filters → \(r.blocking.count) block, \(r.exceptions.count) exceptions, "
          + "\(r.genericHide.count) generic hide, \(r.siteHide.count) site hide, \(r.blockedHosts.count) hosts, "
          + "\(r.skipped) skipped, \(ms) ms")
    if let outDir {
        let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        let lists: [String: [[String: Any]]] = [
            "net": r.blocking + r.exceptions,
            "hide": FilterConverter.genericHideRules(r.genericHide) + r.hideExceptions,
            "site": r.siteHide + r.hideExceptions,
        ]
        for (part, rules) in lists where !rules.isEmpty {
            try? FilterConverter.json(rules).write(toFile: "\(outDir)/\(name).\(part).json", atomically: true, encoding: .utf8)
        }
        try? r.blockedHosts.sorted().joined(separator: "\n").write(toFile: "\(outDir)/\(name).hosts", atomically: true, encoding: .utf8)
    }
}
