// Linux stand-ins for the WebKit and Combine APIs ContentBlocker uses. The rule-list store keeps
// lists in memory, validates the JSON, and rejects rules whose url-filter contains "REJECT"
// to exercise the bad-rule recovery path.
import Foundation

public final class WKContentRuleList {
    public let identifier: String
    public let ruleCount: Int
    init(identifier: String, ruleCount: Int) { self.identifier = identifier; self.ruleCount = ruleCount }
}

public final class WKContentRuleListStore {
    nonisolated(unsafe) public static var shared = WKContentRuleListStore()
    public var lists: [String: WKContentRuleList] = [:]
    public var compileCalls = 0
    public static func `default`() -> WKContentRuleListStore! { shared }

    public func compileContentRuleList(forIdentifier id: String, encodedContentRuleList json: String,
                                       completionHandler: @escaping (WKContentRuleList?, Error?) -> Void) {
        compileCalls += 1
        let error = NSError(domain: "WKErrorDomain", code: 6)
        guard let rules = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [[String: Any]],
              !rules.isEmpty, rules.count <= 150_000,
              !rules.contains(where: { (($0["trigger"] as? [String: Any])?["url-filter"] as? String)?.contains("REJECT") == true })
        else { DispatchQueue.main.async { completionHandler(nil, error) }; return }
        let list = WKContentRuleList(identifier: id, ruleCount: rules.count)
        lists[id] = list
        DispatchQueue.main.async { completionHandler(list, nil) }
    }

    public func lookUpContentRuleList(forIdentifier id: String, completionHandler: @escaping (WKContentRuleList?, Error?) -> Void) {
        let list = lists[id]
        DispatchQueue.main.async { completionHandler(list, nil) }
    }

    public func getAvailableContentRuleListIdentifiers(_ completionHandler: @escaping ([String]?) -> Void) {
        let ids = Array(lists.keys)
        DispatchQueue.main.async { completionHandler(ids) }
    }

    public func removeContentRuleList(forIdentifier id: String, completionHandler: @escaping (Error?) -> Void) {
        lists[id] = nil
        DispatchQueue.main.async { completionHandler(nil) }
    }
}
