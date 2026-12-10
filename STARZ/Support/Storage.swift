import Foundation

/// File locations. Everything lives inside the app's own sandbox container, so it
/// survives app updates and re-signing as long as the bundle identifier stays the same.
enum FileLocations {
    /// Application Support/STARZ — workspaces, bookmarks, history, settings (not visible in Files).
    static let data: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("STARZ", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    /// Documents/Downloads — visible in the Files app under On My iPhone/iPad › STARZ.
    static let downloads: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
}

enum StorageFile {
    static let workspaces = "workspaces.json"
    static let bookmarks = "bookmarks.json"
    static let history = "history.json"
    static let settings = "settings.json"
    static let permissions = "site-permissions.json"
    static let tabs = "tabs.json"
    static let downloads = "downloads.json"
}

/// Small JSON persistence layer. Writes are atomic and happen off the main thread.
enum Storage {
    private static let queue = DispatchQueue(label: "com.starz.storage", qos: .utility)

    static func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        let url = FileLocations.data.appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            // Keep the unreadable file instead of silently overwriting it later.
            let backup = url.appendingPathExtension("unreadable")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: url, to: backup)
            return nil
        }
    }

    static func save<T: Encodable>(_ value: T, _ name: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        let url = FileLocations.data.appendingPathComponent(name)
        queue.async {
            try? data.write(to: url, options: [.atomic])
        }
    }

    static func remove(_ name: String) {
        let url = FileLocations.data.appendingPathComponent(name)
        queue.async { try? FileManager.default.removeItem(at: url) }
    }
}
