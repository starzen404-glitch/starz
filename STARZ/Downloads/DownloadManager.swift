import Foundation
import WebKit
import Combine
import UIKit

struct DownloadItem: Identifiable, Codable, Equatable {
    enum State: String, Codable {
        case downloading, paused, completed, failed, cancelled
    }

    var id: UUID = UUID()
    var sourceURL: URL
    var filename: String
    var state: State = .downloading
    var receivedBytes: Int64 = 0
    var totalBytes: Int64 = -1
    var bytesPerSecond: Double = 0
    var errorMessage: String?
    var createdAt: Date = Date()
    var completedAt: Date?
    var canResume: Bool = true
    var isWebKitDownload: Bool = false

    var fraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, max(0, Double(receivedBytes) / Double(totalBytes)))
    }
    var isActive: Bool { state == .downloading }
    var fileURL: URL { FileLocations.downloads.appendingPathComponent(filename) }
    var kind: FileKind { FileKind(filename: filename) }
    var canRetry: Bool {
        let scheme = sourceURL.scheme?.lowercased() ?? ""
        return scheme == "http" || scheme == "https"
    }
}

/// Downloads files with URLSession (pause / resume / cancel) and stores them in
/// Documents/Downloads, which the Files app shows under On My iPhone › STARZ.
@MainActor
final class DownloadManager: NSObject, ObservableObject {
    @Published private(set) var items: [DownloadItem] = []

    private var session: URLSession!
    private let sessionDelegate = DownloadSessionDelegate()
    private var tasks: [UUID: URLSessionDownloadTask] = [:]
    private var taskItems: [Int: UUID] = [:]
    private var resumeData: [UUID: Data] = [:]
    private var requests: [UUID: URLRequest] = [:]
    private var speedSamples: [UUID: (date: Date, bytes: Int64)] = [:]
    private var lastUIUpdate: [UUID: Date] = [:]
    private var webDownloads: [UUID: WKDownload] = [:]
    private var webObservers: [UUID: AnyCancellable] = [:]

    override init() {
        super.init()
        var loaded = Storage.load([DownloadItem].self, StorageFile.downloads) ?? []
        for i in loaded.indices {
            if loaded[i].state == .downloading {
                loaded[i].state = .failed
                loaded[i].errorMessage = "Interrupted when STARZ closed"
            }
            if loaded[i].state == .paused { loaded[i].canResume = false }
            loaded[i].bytesPerSecond = 0
        }
        loaded.removeAll { $0.state == .completed && !FileManager.default.fileExists(atPath: $0.fileURL.path) }
        items = loaded

        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.timeoutIntervalForRequest = 60
        config.waitsForConnectivity = false
        session = URLSession(configuration: config, delegate: sessionDelegate, delegateQueue: .main)
        sessionDelegate.manager = self
    }

    // MARK: - Summary

    var activeItems: [DownloadItem] { items.filter { $0.state == .downloading || $0.state == .paused } }
    var finishedItems: [DownloadItem] { items.filter { $0.state != .downloading && $0.state != .paused } }
    var activeCount: Int { items.filter { $0.state == .downloading }.count }

    /// Combined progress of running downloads, or nil when nothing is downloading.
    var overallProgress: Double? {
        let running = items.filter { $0.state == .downloading }
        guard !running.isEmpty else { return nil }
        let known = running.filter { $0.totalBytes > 0 }
        guard !known.isEmpty else { return 0.1 }
        let total = known.reduce(Int64(0)) { $0 + $1.totalBytes }
        let received = known.reduce(Int64(0)) { $0 + $1.receivedBytes }
        return total > 0 ? Double(received) / Double(total) : 0
    }

    var storageUsed: Int64 {
        let urls = (try? FileManager.default.contentsOfDirectory(at: FileLocations.downloads,
                                                                  includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return urls.reduce(Int64(0)) { sum, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return sum + Int64(size)
        }
    }

    // MARK: - Starting

    /// A request that carries the page's cookies, referer and user agent, as many file hosts require.
    static func request(url: URL, cookies: [HTTPCookie], referer: String?, userAgent: String?) -> URLRequest {
        var request = URLRequest(url: url)
        let matching = cookies.filter { cookie($0, matches: url) }
        for (field, value) in HTTPCookie.requestHeaderFields(with: matching) {
            request.setValue(value, forHTTPHeaderField: field)
        }
        if let referer { request.setValue(referer, forHTTPHeaderField: "Referer") }
        if let userAgent { request.setValue(userAgent, forHTTPHeaderField: "User-Agent") }
        return request
    }

    func start(url: URL, suggestedFilename: String?, cookies: [HTTPCookie], referer: String?, userAgent: String?) {
        let request = Self.request(url: url, cookies: cookies, referer: referer, userAgent: userAgent)
        let name = Self.sanitizedFilename(suggestedFilename ?? url.lastPathComponent, fallback: url)
        let item = DownloadItem(sourceURL: url, filename: name)
        items.insert(item, at: 0)
        requests[item.id] = request
        launch(item.id, task: session.downloadTask(with: request))
        persist()
        Haptics.light()
    }

    /// Takes over a download that WebKit started itself (for example a blob: or data: file).
    func adopt(_ download: WKDownload) {
        let source = download.originalRequest?.url ?? URL(string: "about:blank")!
        var item = DownloadItem(sourceURL: source, filename: "Download")
        item.isWebKitDownload = true
        item.canResume = false
        items.insert(item, at: 0)
        let id = item.id
        webDownloads[id] = download
        download.delegate = self
        webObservers[id] = download.progress.publisher(for: \.completedUnitCount)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak download] completed in
                guard let self, let download, let idx = self.index(of: id) else { return }
                self.items[idx].receivedBytes = completed
                self.items[idx].totalBytes = download.progress.totalUnitCount
            }
        persist()
    }

    private func launch(_ id: UUID, task: URLSessionDownloadTask) {
        tasks[id] = task
        taskItems[task.taskIdentifier] = id
        speedSamples[id] = nil
        task.resume()
    }

    // MARK: - Controls

    func pause(_ id: UUID) {
        guard let idx = index(of: id), items[idx].state == .downloading,
              !items[idx].isWebKitDownload, let task = tasks[id] else { return }
        items[idx].state = .paused
        items[idx].bytesPerSecond = 0
        tasks[id] = nil
        taskItems[task.taskIdentifier] = nil
        task.cancel(byProducingResumeData: { [weak self] data in
            let manager = self
            Task { @MainActor in manager?.storeResumeData(data, for: id) }
        })
        persist()
    }

    private func storeResumeData(_ data: Data?, for id: UUID) {
        if let data {
            resumeData[id] = data
        } else if let idx = index(of: id) {
            items[idx].canResume = false
        }
    }

    /// Resumes a paused download, or restarts a failed one.
    func resume(_ id: UUID) {
        guard let idx = index(of: id), items[idx].canRetry else { return }
        let task: URLSessionDownloadTask
        if let data = resumeData.removeValue(forKey: id) {
            task = session.downloadTask(withResumeData: data)
        } else {
            let request = requests[id] ?? URLRequest(url: items[idx].sourceURL)
            requests[id] = request
            task = session.downloadTask(with: request)
            items[idx].receivedBytes = 0
        }
        items[idx].state = .downloading
        items[idx].errorMessage = nil
        items[idx].isWebKitDownload = false
        items[idx].canResume = true
        launch(id, task: task)
        persist()
    }

    func cancel(_ id: UUID) {
        guard let idx = index(of: id) else { return }
        if let download = webDownloads.removeValue(forKey: id) {
            download.cancel { _ in }
            webObservers[id] = nil
        }
        if let task = tasks.removeValue(forKey: id) {
            taskItems[task.taskIdentifier] = nil
            task.cancel()
        }
        resumeData[id] = nil
        items[idx].state = .cancelled
        items[idx].bytesPerSecond = 0
        persist()
    }

    func remove(_ id: UUID, deleteFile: Bool) {
        guard let idx = index(of: id) else { return }
        if items[idx].state == .downloading || items[idx].state == .paused { cancel(id) }
        if deleteFile, items[idx].state == .completed {
            try? FileManager.default.removeItem(at: items[idx].fileURL)
        }
        items.removeAll { $0.id == id }
        requests[id] = nil
        persist()
    }

    /// Removes finished entries from the list. Downloaded files stay in the Downloads folder.
    func clearFinished() {
        items.removeAll { $0.state != .downloading && $0.state != .paused }
        persist()
    }

    func deleteAllFiles() {
        for item in items where item.state == .downloading || item.state == .paused { cancel(item.id) }
        let urls = (try? FileManager.default.contentsOfDirectory(at: FileLocations.downloads,
                                                                  includingPropertiesForKeys: nil)) ?? []
        for url in urls { try? FileManager.default.removeItem(at: url) }
        items.removeAll()
        persist()
    }

    // MARK: - URLSession callbacks (main queue)

    fileprivate func didWrite(taskID: Int, total: Int64, expected: Int64) {
        guard let id = taskItems[taskID], let idx = index(of: id) else { return }
        let now = Date()
        if let sample = speedSamples[id] {
            let dt = now.timeIntervalSince(sample.date)
            if dt >= 0.5 {
                let speed = Double(total - sample.bytes) / dt
                let previous = items[idx].bytesPerSecond
                items[idx].bytesPerSecond = previous == 0 ? speed : previous * 0.6 + speed * 0.4
                speedSamples[id] = (now, total)
            }
        } else {
            speedSamples[id] = (now, total)
        }
        if let last = lastUIUpdate[id], now.timeIntervalSince(last) < 0.12, total < expected { return }
        lastUIUpdate[id] = now
        items[idx].receivedBytes = total
        items[idx].totalBytes = expected
    }

    fileprivate func didFinish(taskID: Int, location: URL, response: URLResponse?) {
        guard let id = taskItems[taskID], let idx = index(of: id) else {
            try? FileManager.default.removeItem(at: location)
            return
        }
        taskItems[taskID] = nil
        tasks[id] = nil

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            items[idx].state = .failed
            items[idx].errorMessage = "The server responded with error \(http.statusCode)"
            try? FileManager.default.removeItem(at: location)
            persist()
            return
        }

        var name = items[idx].filename
        if let suggested = response?.suggestedFilename, !suggested.isEmpty,
           !name.contains(".") || name == "Download" {
            name = Self.sanitizedFilename(suggested, fallback: items[idx].sourceURL)
        }
        let destination = Self.uniqueURL(for: name)
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            let attributes = try? FileManager.default.attributesOfItem(atPath: destination.path)
            let size = (attributes?[.size] as? NSNumber)?.int64Value ?? items[idx].receivedBytes
            items[idx].filename = destination.lastPathComponent
            items[idx].receivedBytes = size
            items[idx].totalBytes = size
            items[idx].state = .completed
            items[idx].completedAt = Date()
            items[idx].bytesPerSecond = 0
            Haptics.success()
        } catch {
            items[idx].state = .failed
            items[idx].errorMessage = "Couldn't save the file: \(error.localizedDescription)"
        }
        requests[id] = nil
        persist()
    }

    fileprivate func didComplete(taskID: Int, error: Error?) {
        guard let id = taskItems.removeValue(forKey: taskID) else { return }
        tasks[id] = nil
        guard let error, let idx = index(of: id), items[idx].state == .downloading else { return }
        let ns = error as NSError
        if let data = ns.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            resumeData[id] = data
            items[idx].canResume = true
        }
        items[idx].state = .failed
        items[idx].errorMessage = ns.localizedDescription
        items[idx].bytesPerSecond = 0
        persist()
    }

    // MARK: - Helpers

    private func index(of id: UUID) -> Int? {
        items.firstIndex { $0.id == id }
    }

    private func persist() {
        Storage.save(items, StorageFile.downloads)
    }

    private func webDownloadID(_ download: WKDownload) -> UUID? {
        webDownloads.first(where: { $0.value === download })?.key
    }

    static func cookie(_ cookie: HTTPCookie, matches url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        var domain = cookie.domain.lowercased()
        if cookie.isSecure && url.scheme?.lowercased() != "https" { return false }
        if let expires = cookie.expiresDate, expires < Date() { return false }
        if domain.hasPrefix(".") { domain.removeFirst() }
        guard host == domain || host.hasSuffix("." + domain) else { return false }
        let path = url.path.isEmpty ? "/" : url.path
        return path.hasPrefix(cookie.path)
    }

    static func sanitizedFilename(_ raw: String, fallback: URL?) -> String {
        var name = raw.removingPercentEncoding ?? raw
        let illegal = CharacterSet(charactersIn: "/\\:?%*|\"<>\n\r\t")
        name = name.components(separatedBy: illegal).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty || name == "-" {
            name = fallback?.host.map { URLHelpers.displayHost($0) } ?? "Download"
        }
        if name.count > 120 {
            let ext = (name as NSString).pathExtension
            let base = String((name as NSString).deletingPathExtension.prefix(100))
            name = ext.isEmpty ? base : base + "." + ext
        }
        return name
    }

    static func uniqueURL(for name: String) -> URL {
        let directory = FileLocations.downloads
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var candidate = directory.appendingPathComponent(name)
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            let numbered = ext.isEmpty ? "\(base) (\(counter))" : "\(base) (\(counter)).\(ext)"
            candidate = directory.appendingPathComponent(numbered)
            counter += 1
        }
        return candidate
    }
}

// MARK: - WKDownloadDelegate

extension DownloadManager: WKDownloadDelegate {
    func download(_ download: WKDownload,
                  decideDestinationUsing response: URLResponse,
                  suggestedFilename: String,
                  completionHandler: @escaping (URL?) -> Void) {
        let name = Self.sanitizedFilename(suggestedFilename, fallback: response.url)
        let destination = Self.uniqueURL(for: name)
        if let id = webDownloadID(download), let idx = index(of: id) {
            items[idx].filename = destination.lastPathComponent
            if response.expectedContentLength > 0 { items[idx].totalBytes = response.expectedContentLength }
        }
        completionHandler(destination)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let id = webDownloadID(download), let idx = index(of: id) else { return }
        webDownloads[id] = nil
        webObservers[id] = nil
        let attributes = try? FileManager.default.attributesOfItem(atPath: items[idx].fileURL.path)
        let size = (attributes?[.size] as? NSNumber)?.int64Value ?? items[idx].receivedBytes
        items[idx].receivedBytes = size
        items[idx].totalBytes = size
        items[idx].state = .completed
        items[idx].completedAt = Date()
        Haptics.success()
        persist()
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        guard let id = webDownloadID(download), let idx = index(of: id) else { return }
        webDownloads[id] = nil
        webObservers[id] = nil
        if items[idx].state != .cancelled {
            items[idx].state = .failed
            items[idx].errorMessage = error.localizedDescription
        }
        persist()
    }
}

// MARK: - URLSession delegate

/// URLSession calls this on the main queue (see `delegateQueue: .main`), so it hops
/// straight into the main-actor manager.
final class DownloadSessionDelegate: NSObject, URLSessionDownloadDelegate {
    weak var manager: DownloadManager?

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        let id = downloadTask.taskIdentifier
        MainActor.assumeIsolated {
            self.manager?.didWrite(taskID: id, total: totalBytesWritten, expected: totalBytesExpectedToWrite)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didResumeAtOffset fileOffset: Int64, expectedTotalBytes: Int64) {
        let id = downloadTask.taskIdentifier
        MainActor.assumeIsolated {
            self.manager?.didWrite(taskID: id, total: fileOffset, expected: expectedTotalBytes)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        let id = downloadTask.taskIdentifier
        let response = downloadTask.response
        MainActor.assumeIsolated {
            self.manager?.didFinish(taskID: id, location: location, response: response)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let id = task.taskIdentifier
        MainActor.assumeIsolated {
            self.manager?.didComplete(taskID: id, error: error)
        }
    }
}
