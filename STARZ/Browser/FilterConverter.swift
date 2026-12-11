import Foundation

/// The result of converting one filter list into WebKit content-blocker rules.
struct FilterConversion: @unchecked Sendable {
    /// Network rules that block requests.
    var blocking: [[String: Any]] = []
    /// `@@` exception rules (ignore-previous-rules). They must come after the rules they cancel.
    var exceptions: [[String: Any]] = []
    /// Element-hiding selectors that apply on every site.
    var genericHide: [String] = []
    /// Element-hiding rules limited to particular sites.
    var siteHide: [[String: Any]] = []
    /// Sites where element hiding (or all blocking) is switched off by the list itself.
    var hideExceptions: [[String: Any]] = []
    /// Hosts blocked outright (`||host^` and hosts-file entries); used for statistics and redirect checks.
    var blockedHosts: Set<String> = []
    /// Filters in the list, and how many of them WebKit can't express.
    var total = 0
    var skipped = 0

    var ruleCount: Int { blocking.count + exceptions.count + genericHide.count + siteHide.count + hideExceptions.count }

    /// One compiled part: its rules, then the exceptions that cancel them. WebKit only lets
    /// `ignore-previous-rules` cancel rules in the same compiled list, so every chunk repeats them.
    func part(_ part: FilterPart) -> (rules: [[String: Any]], exceptions: [[String: Any]]) {
        switch part {
        case .net: return (blocking, exceptions)
        case .hide: return (FilterConverter.genericHideRules(genericHide), hideExceptions)
        case .site: return (siteHide, hideExceptions)
        }
    }
}

/// Network blocking, generic element hiding, and site-specific element hiding are compiled
/// separately so each blocking level can switch them on and off.
enum FilterPart: String, CaseIterable, Sendable {
    case net, hide, site
}

/// Converts Adblock Plus–style filter lists (EasyList, EasyPrivacy, custom filters) and hosts files
/// into WebKit content-blocker JSON rules. Pure Foundation, so it can be tested outside iOS.
enum FilterConverter {
    /// Bump when the conversion changes, so cached compiled lists are rebuilt.
    static let version = 1

    // WebKit's classic resource types (supported on every iOS version STARZ targets).
    static let subresourceTypes = ["image", "style-sheet", "script", "font", "raw", "svg-document", "media"]
    private static let allTypes = subresourceTypes + ["document"]
    private static let typeMap: [String: String] = [
        "script": "script", "image": "image", "stylesheet": "style-sheet", "font": "font",
        "media": "media", "xmlhttprequest": "raw", "websocket": "raw", "ping": "raw", "other": "raw",
        "object": "raw", "object-subrequest": "raw", "subdocument": "document", "popup": "popup"
    ]
    /// Types WebKit can only approximate with "raw", which also covers ordinary fetch/XHR requests.
    private static let approximateTypes: Set<String> = ["websocket", "ping", "other", "object", "object-subrequest"]
    /// Procedural or scripted cosmetic syntax WebKit can't run.
    private static let unsupportedSelectorTokens = [
        ":-abp-", ":has-text", ":contains", ":xpath", ":upward", ":remove", ":style", ":matches-css",
        ":min-text-length", ":watch-attr", ":others", ":nth-ancestor", ":matches-path", ":matches-attr",
        ":matches-prop", ":if", ":-ext-"
    ]

    static func convert(_ text: String) -> FilterConversion {
        var out = FilterConversion()
        var generic: [String] = []
        var genericSeen = Set<String>()
        var genericExceptions = Set<String>()

        text.enumerateLines { raw, _ in
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("!") || line.hasPrefix("[") { return }
            if line.hasPrefix("#") && !line.hasPrefix("##") && !line.hasPrefix("#@#") { return } // hosts-file comment
            out.total += 1

            if let host = hostsEntry(line) {
                out.blockedHosts.insert(host)
                out.blocking.append(rule(filter: hostPrefix + escape(host) + "[/:]", action: "block"))
                return
            }
            if let range = line.range(of: "#@#") {
                // Only "show again everywhere" exceptions can be honoured: the selector is simply not hidden.
                if line[..<range.lowerBound].isEmpty { genericExceptions.insert(String(line[range.upperBound...])) }
                else { out.skipped += 1 }
                return
            }
            if line.contains("#?#") || line.contains("#$#") || line.contains("#%#") || line.contains("#@") {
                out.skipped += 1
                return
            }
            if let range = line.range(of: "##") {
                let selector = String(line[range.upperBound...])
                guard isSupportedSelector(selector) else { out.skipped += 1; return }
                let domains = String(line[..<range.lowerBound])
                if domains.isEmpty {
                    if genericSeen.insert(selector).inserted { generic.append(selector) }
                } else if let trigger = domainTrigger(domains.split(separator: ",").map(String.init)) {
                    out.siteHide.append(["trigger": trigger, "action": ["type": "css-display-none", "selector": selector]])
                } else {
                    out.skipped += 1
                }
                return
            }
            guard let converted = network(line) else { out.skipped += 1; return }
            switch converted.kind {
            case .block:
                out.blocking.append(converted.rule)
                if let host = converted.host { out.blockedHosts.insert(host) }
            case .exception: out.exceptions.append(converted.rule)
            case .wholeSiteException:
                out.exceptions.append(converted.rule)
                out.hideExceptions.append(converted.rule)
            case .hideException: out.hideExceptions.append(converted.rule)
            }
        }
        out.genericHide = generic.filter { !genericExceptions.contains($0) }
        return out
    }

    // MARK: - Network filters

    private enum Kind { case block, exception, wholeSiteException, hideException }
    private static let hostPrefix = "^[^:]+:(//)?([^/]+\\.)?"

    private static func network(_ line: String) -> (rule: [String: Any], kind: Kind, host: String?)? {
        var body = Substring(line)
        let isException = body.hasPrefix("@@")
        if isException { body = body.dropFirst(2) }

        var options: [String] = []
        if let dollar = body.lastIndex(of: "$") {
            let tail = body[body.index(after: dollar)...]
            if !tail.isEmpty, tail.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "~_,=|.*-".contains($0)) }) {
                options = tail.split(separator: ",").map { $0.lowercased() }
                body = body[..<dollar]
            }
        }

        var trigger: [String: Any] = [:]
        var types: [String] = []
        var negatedTypes = Set<String>()
        var wholeSite = false
        var hideOnly = false
        var approximate = false
        for option in options {
            let negated = option.hasPrefix("~")
            let name = negated ? String(option.dropFirst()) : option
            switch name {
            case "third-party", "3p": trigger["load-type"] = [negated ? "first-party" : "third-party"]
            case "first-party", "1p": trigger["load-type"] = [negated ? "third-party" : "first-party"]
            case "match-case": trigger["url-filter-is-case-sensitive"] = true
            case "important", "all": break
            case "document", "doc": if isException && !negated { wholeSite = true } else { return nil }
            case "elemhide", "ehide", "generichide", "ghide":
                if isException && !negated { hideOnly = true } else { return nil }
            default:
                if name.hasPrefix("domain=") {
                    let list = name.dropFirst("domain=".count).split(separator: "|").map(String.init)
                    guard let domains = domainTrigger(list) else { return nil }
                    trigger.merge(domains) { _, new in new }
                } else if let type = typeMap[name] {
                    if negated { negatedTypes.insert(type) } else { types.append(type) }
                    if !negated && approximateTypes.contains(name) { approximate = true }
                } else {
                    return nil // redirect=, csp=, removeparam= … can't be expressed
                }
            }
        }

        // Whole-site exceptions (@@||site^$document / $elemhide) switch rules off on that site.
        if wholeSite || hideOnly {
            guard let host = plainHost(body) else { return nil }
            let rule: [String: Any] = ["trigger": ["url-filter": ".*", "if-domain": ["*" + host]],
                                       "action": ["type": "ignore-previous-rules"]]
            return (rule, wholeSite ? .wholeSiteException : .hideException, nil)
        }

        guard let filter = urlFilter(body) else { return nil }
        // e.g. "*$ping,third-party" would become "block every third-party fetch" and break sites.
        if approximate, filter == ".*", trigger["if-domain"] == nil, trigger["unless-domain"] == nil { return nil }
        trigger["url-filter"] = filter
        let anchoredToHost = body.hasPrefix("||")
        if !types.isEmpty {
            trigger["resource-type"] = Array(Set(types)).sorted()
        } else if !negatedTypes.isEmpty {
            trigger["resource-type"] = allTypes.filter { !negatedTypes.contains($0) }
        } else if !anchoredToHost {
            // Path filters must not block the page itself, only what it loads.
            trigger["resource-type"] = subresourceTypes
        }
        let host = options.isEmpty || options.allSatisfy({ $0 == "third-party" || $0 == "3p" }) ? plainHost(body) : nil
        return (["trigger": trigger, "action": ["type": isException ? "ignore-previous-rules" : "block"]],
                isException ? .exception : .block, host)
    }

    /// Translates the filter pattern into WebKit's regular-expression subset.
    static func urlFilter(_ pattern: Substring) -> String? {
        guard pattern.allSatisfy({ $0.isASCII }) else { return nil }
        if pattern.count > 2, pattern.hasPrefix("/"), pattern.hasSuffix("/") {
            let regex = String(pattern.dropFirst().dropLast())
            return isWebKitCompatible(regex) ? regex : nil
        }
        var p = pattern
        var result = ""
        if p.hasPrefix("||") { result = hostPrefix; p = p.dropFirst(2) }
        else if p.hasPrefix("|") { result = "^"; p = p.dropFirst() }
        var end = ""
        if p.hasSuffix("|") { end = "$"; p = p.dropLast() }
        for ch in p {
            switch ch {
            case "*": result += ".*"
            // shortcut: "^" at the very end of a URL is not matched (WebKit has no "|"), only real separators.
            case "^": result += "[^a-zA-Z0-9_.%-]"
            case ".", "+", "?", "{", "}", "(", ")", "[", "]", "\\", "|", "$": result += "\\" + String(ch)
            default: result.append(ch)
            }
        }
        result += end
        while result.hasPrefix(".*") { result.removeFirst(2) }
        if result.isEmpty { result = ".*" }
        return result
    }

    /// WebKit supports only a subset of regular expressions; anything else fails the whole list.
    static func isWebKitCompatible(_ regex: String) -> Bool {
        guard regex.allSatisfy({ $0.isASCII }) else { return false }
        for token in ["|", "{", "}", "\\d", "\\D", "\\w", "\\W", "\\s", "\\S", "\\b", "\\B", "(?", "*?", "+?", "??"] where regex.contains(token) {
            return false
        }
        return true
    }

    /// `||example.com^` → "example.com"
    private static func plainHost(_ body: Substring) -> String? {
        guard body.hasPrefix("||") else { return nil }
        var host = body.dropFirst(2)
        if host.hasSuffix("^") { host = host.dropLast() }
        guard !host.isEmpty, host.contains("."),
              host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") })
        else { return nil }
        return host.lowercased()
    }

    /// Hosts-file ("0.0.0.0 ads.example") and plain-domain list lines.
    private static func hostsEntry(_ line: String) -> String? {
        let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
        let candidate: Substring
        if parts.count >= 2, ["0.0.0.0", "127.0.0.1", "::", "::1"].contains(String(parts[0])) {
            candidate = parts[1]
        } else if parts.count == 1 {
            candidate = parts[0]
        } else {
            return nil
        }
        let host = candidate.lowercased()
        guard host.contains("."), !host.hasPrefix("."), !host.hasSuffix("."), host != "localhost",
              host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }),
              host.rangeOfCharacter(from: .letters) != nil
        else { return nil }
        return host
    }

    /// `a.com|~b.com` style domain lists → WebKit if-domain / unless-domain.
    /// WebKit can't combine both, so mixed lists keep only the sites they apply to.
    private static func domainTrigger(_ domains: [String]) -> [String: Any]? {
        var include: [String] = []
        var exclude: [String] = []
        for raw in domains {
            let d = raw.lowercased()
            let negated = d.hasPrefix("~")
            let name = negated ? String(d.dropFirst()) : d
            guard !name.isEmpty, !name.contains("*"), !name.contains("/"),
                  name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") })
            else { continue }
            if negated { exclude.append("*" + name) } else { include.append("*" + name) }
        }
        if !include.isEmpty { return ["url-filter": ".*", "if-domain": include] }
        if !exclude.isEmpty { return ["url-filter": ".*", "unless-domain": exclude] }
        return nil
    }

    private static func isSupportedSelector(_ selector: String) -> Bool {
        guard !selector.isEmpty, selector.allSatisfy({ $0.isASCII }),
              !selector.hasPrefix("+js"), !selector.hasPrefix("^") else { return false }
        return !unsupportedSelectorTokens.contains { selector.contains($0) }
    }

    // MARK: - Rule assembly

    static func rule(filter: String, action: String) -> [String: Any] {
        ["trigger": ["url-filter": filter], "action": ["type": action]]
    }

    /// Generic element hiding, grouped so one unsupported selector only disables its own group.
    static func genericHideRules(_ selectors: [String], groupSize: Int = 50) -> [[String: Any]] {
        stride(from: 0, to: selectors.count, by: groupSize).map { start in
            let group = selectors[start..<min(start + groupSize, selectors.count)]
            return ["trigger": ["url-filter": ".*"],
                    "action": ["type": "css-display-none", "selector": group.joined(separator: ", ")]]
        }
    }

    /// Splits rules into pieces small enough for one compiled list (WebKit's limit is 150,000).
    static func chunks(_ rules: [[String: Any]], limit: Int = 50_000) -> [[[String: Any]]] {
        stride(from: 0, to: rules.count, by: limit).map { Array(rules[$0..<min($0 + limit, rules.count)]) }
    }

    static func escape(_ host: String) -> String {
        host.replacingOccurrences(of: ".", with: "\\.")
    }

    static func json(_ rules: [[String: Any]]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: rules),
              let text = String(data: data, encoding: .utf8) else { return "[]" }
        return text
    }
}
