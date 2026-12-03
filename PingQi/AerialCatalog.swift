import AVFoundation
import AppKit
import SwiftUI

struct AerialAsset: Equatable {
    let id: String
    let title: String
    let videoURL: URL
}

enum AerialCatalog {
    private static let landscapeID = "A33A55D9-EDEA-4596-A850-6C10B54FBBB5"

    static var groups: [WallpaperGroup] { store.groups }

    static func item(id: String) -> AerialAsset? {
        store.assets[id]
    }

    static func thumbnail(id: String) -> NSImage? {
        if let cached = thumbCache[id] { return cached }
        let url = thumbRoot.appendingPathComponent("\(id).png")
        guard let image = NSImage(contentsOf: url) else { return nil }
        thumbCache[id] = image
        return image
    }

    private static var thumbCache: [String: NSImage] = [:]

    private static let thumbRoot = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/com.apple.wallpaper/aerials/thumbnails", isDirectory: true)

    private static let store: (groups: [WallpaperGroup], assets: [String: AerialAsset]) = load()

    private static func load() -> (groups: [WallpaperGroup], assets: [String: AerialAsset]) {
        let root = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/com.apple.wallpaper/aerials/manifest", isDirectory: true)
        guard let entries = try? Data(contentsOf: root.appendingPathComponent("entries.json")),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: entries),
              let category = manifest.categories.first(where: { $0.id == landscapeID }) else {
            return ([], [:])
        }
        let names = localizedNames(in: root)
        var assets: [String: AerialAsset] = [:]
        var grouped: [String: [Manifest.Asset]] = [:]
        for asset in manifest.assets where asset.categories.contains(landscapeID) {
            guard let subID = asset.subcategories.first, let video = asset.video else { continue }
            assets[asset.id] = AerialAsset(id: asset.id, title: names[asset.localizedNameKey] ?? asset.localizedNameKey, videoURL: video)
            grouped[subID, default: []].append(asset)
        }
        let groups = category.subcategories.sorted { $0.preferredOrder < $1.preferredOrder }.compactMap { sub -> WallpaperGroup? in
            let items = (grouped[sub.id] ?? []).sorted { $0.preferredOrder < $1.preferredOrder }.compactMap { asset -> WallpaperItem? in
                guard let resolved = assets[asset.id] else { return nil }
                return WallpaperItem.aerial(resolved)
            }
            guard !items.isEmpty else { return nil }
            return WallpaperGroup(title: names[sub.localizedNameKey] ?? sub.localizedNameKey, items: items)
        }
        return (groups, assets)
    }

    private static func localizedNames(in manifestRoot: URL) -> [String: String] {
        let url = manifestRoot.appendingPathComponent("TVIdleScreenStrings.bundle/Contents/Resources/Localizable.nocache.loctable")
        guard let data = try? Data(contentsOf: url),
              let root = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let zh = root["zh_CN"] as? [String: String] else { return [:] }
        return zh
    }
}

private struct Manifest: Decodable {
    struct Category: Decodable {
        struct Subcategory: Decodable {
            let id: String
            let localizedNameKey: String
            let preferredOrder: Int
        }

        let id: String
        let subcategories: [Subcategory]
    }

    struct Asset: Decodable {
        let id: String
        let localizedNameKey: String
        let preferredOrder: Int
        let categories: [String]
        let subcategories: [String]
        let video: URL?

        enum CodingKeys: String, CodingKey {
            case id, localizedNameKey, preferredOrder, categories, subcategories
            case video = "url-4K-SDR-240FPS"
        }
    }

    let assets: [Asset]
    let categories: [Category]
}

@MainActor
@Observable
final class AerialPlayback {
    static let shared = AerialPlayback()

    private(set) var revision = 0
    private(set) var downloadingID: String?
    private(set) var progress = 0.0

    private var queue: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var playingID: String?
    private var retain = 0
    private var task: URLSessionDownloadTask?
    private let sessionDelegate = AerialSessionDelegate()
    private var session: URLSession?

    func prefetch(_ key: String) {
        guard key.hasPrefix("aerial:"), let asset = AerialCatalog.item(id: String(key.dropFirst("aerial:".count))) else { return }
        cache(asset)
    }

    func isReady(_ id: String) -> Bool {
        cachedURL(id) != nil
    }

    func acquire(id: String) -> AVPlayer? {
        let local = cachedURL(id)
        if local == nil {
            pauseDownload()
        }
        guard let url = local ?? AerialCatalog.item(id: id)?.videoURL else { return nil }
        if playingID == id, let queue {
            retain += 1
            queue.play()
            return queue
        }
        queue?.pause()
        looper = nil
        let item = AVPlayerItem(url: url)
        let player = AVQueuePlayer()
        looper = AVPlayerLooper(player: player, templateItem: item)
        player.isMuted = true
        player.automaticallyWaitsToMinimizeStalling = local == nil
        player.play()
        queue = player
        playingID = id
        retain = 1
        return player
    }

    func release(id: String) {
        guard playingID == id else { return }
        retain = max(0, retain - 1)
        guard retain == 0 else { return }
        queue?.pause()
        queue = nil
        looper = nil
        playingID = nil
        if let asset = AerialCatalog.item(id: id) { cache(asset) }
    }

    private func pauseDownload() {
        task?.cancel()
        task = nil
        downloadingID = nil
        progress = 0
    }

    fileprivate func noteProgress(_ id: String, _ value: Double) {
        guard downloadingID == id else { return }
        progress = min(1, max(0, value))
    }

    fileprivate func noteFinished(_ id: String) {
        guard downloadingID == id else { return }
        downloadingID = nil
        progress = 0
        revision += 1
    }

    private func cache(_ asset: AerialAsset) {
        if isReady(asset.id) || downloadingID == asset.id { return }
        task?.cancel()
        downloadingID = asset.id
        progress = 0
        let task = makeSession().downloadTask(with: asset.videoURL)
        task.taskDescription = asset.id
        self.task = task
        task.resume()
    }

    private func makeSession() -> URLSession {
        if let session { return session }
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForResource = 60 * 30
        let created = URLSession(configuration: configuration, delegate: sessionDelegate, delegateQueue: nil)
        session = created
        return created
    }

    nonisolated fileprivate static func fileURL(_ id: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PingQi/Aerials/\(id).mov", isDirectory: false)
    }

    private func cachedURL(_ id: String) -> URL? {
        let url = Self.fileURL(id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
        return size > 1_000_000 ? url : nil
    }
}

private final class AerialSessionDelegate: NSObject, URLSessionDownloadDelegate {
    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard let id = downloadTask.taskDescription, totalBytesExpectedToWrite > 0 else { return }
        let value = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        Task { @MainActor in
            AerialPlayback.shared.noteProgress(id, value)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = downloadTask.taskDescription else { return }
        let destination = AerialPlayback.fileURL(id)
        let folder = destination.deletingLastPathComponent()
        let partial = destination.appendingPathExtension("partial")
        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        try? manager.removeItem(at: partial)
        do {
            try manager.moveItem(at: location, to: partial)
            let size = (try? manager.attributesOfItem(atPath: partial.path)[.size] as? NSNumber)?.int64Value ?? 0
            guard size > 1_000_000 else {
                try? manager.removeItem(at: partial)
                return
            }
            try? manager.removeItem(at: destination)
            try manager.moveItem(at: partial, to: destination)
        } catch {
            try? manager.removeItem(at: partial)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let id = task.taskDescription else { return }
        Task { @MainActor in
            AerialPlayback.shared.noteFinished(id)
        }
    }
}

final class PlayerHostView: NSView {
    let playerLayer = AVPlayerLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.backgroundColor = NSColor.clear.cgColor
        layer?.addSublayer(playerLayer)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        playerLayer.frame = bounds
    }
}

struct AerialFill: View {
    let id: String

    var body: some View {
        AerialPlayer(id: id)
    }
}

private struct AerialPlayer: NSViewRepresentable {
    let id: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> PlayerHostView {
        let view = PlayerHostView()
        attach(view, context: context)
        return view
    }

    func updateNSView(_ view: PlayerHostView, context: Context) {
        guard context.coordinator.id != id else { return }
        if let old = context.coordinator.id {
            AerialPlayback.shared.release(id: old)
        }
        attach(view, context: context)
    }

    static func dismantleNSView(_ view: PlayerHostView, coordinator: Coordinator) {
        view.playerLayer.player = nil
        if let id = coordinator.id {
            AerialPlayback.shared.release(id: id)
        }
    }

    private func attach(_ view: PlayerHostView, context: Context) {
        context.coordinator.id = id
        view.playerLayer.player = AerialPlayback.shared.acquire(id: id)
    }

    final class Coordinator {
        var id: String?
    }
}
