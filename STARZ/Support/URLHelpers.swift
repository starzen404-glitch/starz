import Foundation

enum URLHelpers {
    /// Turns address-bar input into a URL: a website address if it looks like one, otherwise a search.
    static func url(from input: String, engine: SearchEngine) -> URL? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let direct = webURL(from: text) { return direct }
        return engine.searchURL(for: text)
    }

    /// Returns a URL when the text is clearly a web address (with or without a scheme).
    static func webURL(from raw: String) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(" ") else { return nil }
        let lower = text.lowercased()

        for scheme in ["http://", "https://", "about:", "data:", "file://"] where lower.hasPrefix(scheme) {
            return URL(string: text)
        }
        if lower.hasPrefix("localhost") {
            return URL(string: "http://" + text)
        }
        guard let candidate = URL(string: "https://" + text),
              let host = candidate.host, host.contains(".") else { return nil }

        if isIPv4(host) {
            return URL(string: "http://" + text)
        }
        let labels = host.split(separator: ".")
        guard labels.count >= 2, let tld = labels.last, tld.count >= 2,
              tld.allSatisfy({ $0.isLetter }) else { return nil }
        return candidate
    }

    /// Normalises what the user typed for a shortcut into a full URL string.
    static func normalizedShortcutURL(_ raw: String) -> String? {
        webURL(from: raw)?.absoluteString
    }

    static func isIPv4(_ host: String) -> Bool {
        let parts = host.split(separator: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { part in
            guard let n = Int(part) else { return false }
            return (0...255).contains(n)
        }
    }

    static func displayHost(_ url: URL?) -> String {
        guard let host = url?.host else { return url?.absoluteString ?? "" }
        return displayHost(host)
    }

    static func displayHost(_ host: String) -> String {
        host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    static func normalizedHost(_ host: String) -> String {
        displayHost(host.lowercased())
    }

    /// True when both hosts belong to the same site, e.g. cdn.example.com and www.example.com.
    /// shortcut: compares the last two labels, so example.co.uk sites all look alike; a public-suffix list would fix that.
    static func isSameSite(_ a: String, _ b: String) -> Bool {
        func site(_ host: String) -> String {
            host.lowercased().split(separator: ".").suffix(2).joined(separator: ".")
        }
        return !a.isEmpty && site(a) == site(b)
    }

    // MARK: Tracking parameter removal

    private static let trackingParameters: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "mc_cid", "mc_eid",
        "igshid", "yclid", "_hsenc", "_hsmi", "mkt_tok", "oly_anon_id", "oly_enc_id",
        "vero_id", "twclid", "ttclid", "srsltid", "_ga", "_gl", "ref_src"
    ]

    /// Returns the URL without known tracking parameters, or nil if nothing was removed.
    static func strippingTracking(_ url: URL) -> URL? {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.percentEncodedQueryItems, !items.isEmpty else { return nil }
        let kept = items.filter { item in
            let name = item.name.lowercased()
            return !name.hasPrefix("utm_") && !trackingParameters.contains(name)
        }
        guard kept.count != items.count else { return nil }
        components.percentEncodedQueryItems = kept.isEmpty ? nil : kept
        return components.url
    }
}

/// Picks a sensible line icon for a website.
enum IconGuess {
    static func symbol(for url: URL?) -> String {
        guard let host = url?.host?.lowercased() else { return "globe" }
        return symbol(forHost: host)
    }

    static func symbol(forString string: String) -> String {
        let lower = string.lowercased()
        if let url = URL(string: lower.contains("://") ? lower : "https://" + lower), let host = url.host {
            return symbol(forHost: host)
        }
        return "globe"
    }

    static func symbol(forHost host: String) -> String {
        let table: [(String, String)] = [
            ("youtube", "play.rectangle"), ("youtu.be", "play.rectangle"), ("vimeo", "play.rectangle"),
            ("twitch", "gamecontroller"), ("steam", "gamecontroller"), ("game", "gamecontroller"),
            ("netflix", "film"), ("disney", "film"), ("hulu", "film"), ("primevideo", "film"), ("imdb", "film"),
            ("spotify", "music.note"), ("soundcloud", "music.note"), ("music", "music.note"),
            ("mail", "envelope"), ("outlook", "envelope"), ("proton", "envelope"),
            ("calendar", "calendar"),
            ("drive", "folder"), ("dropbox", "folder"), ("icloud", "cloud"),
            ("docs.", "doc.text"), ("notion", "doc.text"),
            ("github", "chevron.left.forwardslash.chevron.right"), ("gitlab", "chevron.left.forwardslash.chevron.right"),
            ("stackoverflow", "chevron.left.forwardslash.chevron.right"),
            ("reddit", "bubble.left.and.bubble.right"), ("discord", "bubble.left.and.bubble.right"),
            ("twitter", "person.2"), ("x.com", "person.2"), ("facebook", "person.2"),
            ("instagram", "camera"), ("linkedin", "briefcase"), ("tiktok", "music.note"),
            ("news", "newspaper"), ("bbc", "newspaper"), ("cnn", "newspaper"), ("nytimes", "newspaper"),
            ("wiki", "book"), ("khan", "graduationcap"), ("coursera", "graduationcap"),
            ("udemy", "graduationcap"), ("edu", "graduationcap"), ("scholar", "graduationcap"),
            ("amazon", "cart"), ("ebay", "cart"), ("shop", "cart"), ("store", "bag"),
            ("map", "map"), ("bank", "building.columns"), ("paypal", "dollarsign.circle"),
            ("chatgpt", "sparkles"), ("claude", "sparkles"), ("weather", "cloud.sun")
        ]
        for (needle, icon) in table where host.contains(needle) { return icon }
        return "globe"
    }
}

/// SF Symbols offered in the shortcut editor.
enum IconCatalog {
    static let all: [String] = [
        "globe", "play.rectangle", "graduationcap", "envelope", "folder", "gamecontroller",
        "chart.bar", "newspaper", "book", "film", "music.note", "cart",
        "bag", "briefcase", "calendar", "doc.text", "bubble.left.and.bubble.right", "person.2",
        "camera", "photo", "map", "house", "star", "heart",
        "bolt", "cloud", "cloud.sun", "sparkles", "tv", "airplane",
        "building.columns", "dollarsign.circle", "paintpalette", "terminal",
        "chevron.left.forwardslash.chevron.right", "function", "magnifyingglass", "link"
    ]
}

/// Broad file categories for downloads and detected media.
enum FileKind {
    case video, audio, image, document, archive, other

    init(filename: String) {
        let ext = (filename as NSString).pathExtension.lowercased()
        switch ext {
        case "mp4", "m4v", "mov", "webm", "mkv", "avi", "3gp", "ts": self = .video
        case "mp3", "m4a", "aac", "wav", "flac", "ogg", "oga", "opus", "aiff": self = .audio
        case "jpg", "jpeg", "png", "gif", "heic", "webp", "svg", "bmp", "tiff": self = .image
        case "pdf", "doc", "docx", "txt", "rtf", "pages", "xls", "xlsx", "csv", "ppt", "pptx", "key", "epub", "md": self = .document
        case "zip", "rar", "7z", "tar", "gz", "dmg", "ipa", "apk": self = .archive
        default: self = .other
        }
    }

    init(mediaKind: String, url: URL) {
        switch mediaKind {
        case "video": self = .video
        case "audio": self = .audio
        default: self = FileKind(filename: url.lastPathComponent)
        }
    }

    var icon: String {
        switch self {
        case .video: return "film"
        case .audio: return "waveform"
        case .image: return "photo"
        case .document: return "doc.text"
        case .archive: return "archivebox"
        case .other: return "doc"
        }
    }

    var label: String {
        switch self {
        case .video: return "Video"
        case .audio: return "Audio"
        case .image: return "Image"
        case .document: return "Document"
        case .archive: return "Archive"
        case .other: return "File"
        }
    }
}
