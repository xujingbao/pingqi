import AppKit
import ImageIO
import SwiftUI

enum WallpaperSource: Equatable {
    case painting(RestBackground)
    case file(String)
    case aerial(String)
}

struct WallpaperItem: Identifiable, Equatable {
    let key: String
    let title: String
    let source: WallpaperSource

    var id: String { key }

    @MainActor
    var displayTitle: String {
        switch source {
        case .painting(let background):
            background.title
        case .file where title == "地平线":
            Language.s("地平线", "Horizon")
        default:
            title
        }
    }

    static func painting(_ background: RestBackground) -> WallpaperItem {
        WallpaperItem(key: "builtin:\(background.rawValue)", title: background.rawValue, source: .painting(background))
    }

    static func file(_ url: URL, title: String) -> WallpaperItem {
        WallpaperItem(key: "file:\(url.path)", title: title, source: .file(url.path))
    }

    static func aerial(_ asset: AerialAsset) -> WallpaperItem {
        WallpaperItem(key: "aerial:\(asset.id)", title: asset.title, source: .aerial(asset.id))
    }
}

struct WallpaperGroup: Identifiable {
    let title: String
    let items: [WallpaperItem]
    var id: String { title }

    @MainActor
    var displayTitle: String {
        title == "山水插画" ? Language.s("山水插画", "Ink landscapes") : title
    }
}

enum WallpaperCatalog {
    static let defaultKey: String = {
        let horizon = "/System/Library/Desktop Pictures/.wallpapers/Sonoma Horizon/Sonoma Horizon.heic"
        if FileManager.default.fileExists(atPath: horizon) {
            return "file:\(horizon)"
        }
        return "builtin:\(RestBackground.mist.rawValue)"
    }()

    static func normalized(_ key: String) -> String {
        if key.hasPrefix("aerial:") {
            let id = String(key.dropFirst("aerial:".count))
            return AerialCatalog.item(id: id) == nil ? defaultKey : key
        }
        guard key.hasPrefix("file:") else { return key }
        let path = String(key.dropFirst("file:".count))
        let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        if name == "Sonoma" || path.contains("/Solid Colors/") || isColorWallpaper(path) { return defaultKey }
        return key
    }

    static func resolved(_ key: String) -> WallpaperSource {
        if let source = source(for: key) { return source }
        if key != defaultKey, let source = source(for: defaultKey) { return source }
        return .painting(.mist)
    }

    private static func source(for key: String) -> WallpaperSource? {
        if key.hasPrefix("builtin:") {
            let raw = String(key.dropFirst("builtin:".count))
            if let background = RestBackground(rawValue: raw) {
                return .painting(background)
            }
        }
        if key.hasPrefix("file:") {
            let path = String(key.dropFirst("file:".count))
            if FileManager.default.fileExists(atPath: path) {
                return .file(path)
            }
        }
        if key.hasPrefix("aerial:") {
            let id = String(key.dropFirst("aerial:".count))
            if AerialCatalog.item(id: id) != nil { return .aerial(id) }
        }
        if let background = RestBackground(rawValue: key) {
            return .painting(background)
        }
        return nil
    }

    static let groups: [WallpaperGroup] = {
        let paintings = WallpaperGroup(
            title: "山水插画",
            items: RestBackground.allCases.map(WallpaperItem.painting)
        )
        var groups = AerialCatalog.groups
        if let horizon = horizonItem() {
            if let index = groups.firstIndex(where: { $0.title == "Sonoma" }) {
                groups[index] = WallpaperGroup(title: groups[index].title, items: [horizon] + groups[index].items)
            } else {
                groups.insert(WallpaperGroup(title: "Sonoma", items: [horizon]), at: 0)
            }
        }
        return groups + [paintings]
    }()

    private static func horizonItem() -> WallpaperItem? {
        let path = "/System/Library/Desktop Pictures/.wallpapers/Sonoma Horizon/Sonoma Horizon.heic"
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        return .file(URL(fileURLWithPath: path), title: "地平线")
    }

    static func fullImage(for key: String) -> CGImage? {
        switch resolved(key) {
        case .painting, .aerial:
            return nil
        case .file(let path):
            return ImageStore.shared.full(path: path)
        }
    }

    static func thumbnail(for item: WallpaperItem) -> NSImage? {
        switch item.source {
        case .painting:
            return nil
        case .file(let path):
            return ImageStore.shared.thumb(path: path)
        case .aerial(let id):
            return AerialCatalog.thumbnail(id: id)
        }
    }

    private static func isColorWallpaper(_ path: String) -> Bool {
        let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        return name.hasPrefix("iMac") || name.hasPrefix("Mac ") || name.hasPrefix("Radial")
    }

}

private final class ImageStore {
    static let shared = ImageStore()
    private var fullImages: [String: CGImage] = [:]
    private var thumbs: [String: NSImage] = [:]

    func full(path: String) -> CGImage? {
        if let cached = fullImages[path] { return cached }
        let url = URL(fileURLWithPath: path)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        var best: CGImage?
        var bestPixels = 0
        for index in 0..<CGImageSourceGetCount(source) {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            let pixels = image.width * image.height
            if pixels > bestPixels {
                bestPixels = pixels
                best = image
            }
        }
        if let best { fullImages[path] = best }
        return best
    }

    func thumb(path: String) -> NSImage? {
        if let cached = thumbs[path] { return cached }
        let url = URL(fileURLWithPath: path)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 360,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let thumbnail = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        thumbs[path] = thumbnail
        return thumbnail
    }
}

struct WallpaperFill: View, Equatable {
    let key: String
    var playbackRevision = 0

    static func == (lhs: WallpaperFill, rhs: WallpaperFill) -> Bool {
        lhs.key == rhs.key && lhs.playbackRevision == rhs.playbackRevision
    }

    var body: some View {
        GeometryReader { proxy in
            picture
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
        }
    }

    @ViewBuilder
    private var picture: some View {
        switch WallpaperCatalog.resolved(key) {
        case .painting(let background):
            Image(background.assetName)
                .resizable()
                .scaledToFill()
        case .file:
            if let image = WallpaperCatalog.fullImage(for: key) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.black
            }
        case .aerial(let id):
            AerialFill(id: id)
        }
    }
}

struct WallpaperSettingsSection: View {
    @Bindable var model: AppModel
    private let columns = [GridItem(.adaptive(minimum: 128, maximum: 180), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(Language.s(
                    "自然景观选中后在后台缓存。没下完就先在线播放，下完后直接用本地原片。地平线是静态 4K。山水插画是另外画的。",
                    "A landscape is cached in the background after you choose it. Until it finishes, it plays online. Horizon is a still 4K picture. The ink landscapes are drawn separately."
                ))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(WallpaperCatalog.groups) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.displayTitle)
                            .font(.headline)
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                            ForEach(group.items) { item in
                                WallpaperThumb(item: item, selected: model.wallpaperKey == item.key) {
                                    model.wallpaperKey = item.key
                                    AerialPlayback.shared.prefetch(item.key)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

@MainActor
private enum AerialCacheMark: Equatable {
    case remote
    case downloading
    case cached

    var symbol: String {
        switch self {
        case .remote: "arrow.down.circle"
        case .downloading: "arrow.down.circle.fill"
        case .cached: "checkmark.circle.fill"
        }
    }

    var label: String {
        switch self {
        case .remote: Language.s("未缓存", "Not cached")
        case .downloading: Language.s("下载中", "Downloading")
        case .cached: Language.s("已缓存", "Cached")
        }
    }

    var tint: Color {
        switch self {
        case .remote: Color.black.opacity(0.45)
        case .downloading: Color.black.opacity(0.55)
        case .cached: Color.green
        }
    }
}

private struct WallpaperThumb: View {
    let item: WallpaperItem
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Color.clear
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay { preview }
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: selected ? 2 : 1)
                    }
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.accentColor)
                                .padding(4)
                        }
                    }
                    .overlay(alignment: .bottomLeading) {
                        if let mark = cacheMark {
                            Image(systemName: mark.symbol)
                                .font(.body)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, mark.tint)
                                .symbolEffect(.pulse, isActive: mark == .downloading)
                                .padding(4)
                                .accessibilityLabel(mark.label)
                        }
                    }
                Text(item.displayTitle)
                    .font(.caption2)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let name = item.displayTitle
        if Language.chinese {
            var text = selected ? "\(name)，已选中" : name
            if let mark = cacheMark { text += "，\(mark.label)" }
            return text
        }
        var text = selected ? "\(name), selected" : name
        if let mark = cacheMark { text += ", \(mark.label)" }
        return text
    }

    private var cacheMark: AerialCacheMark? {
        guard case .aerial(let id) = item.source else { return nil }
        let playback = AerialPlayback.shared
        _ = playback.revision
        if playback.downloadingID == id { return .downloading }
        if playback.isReady(id) { return .cached }
        return .remote
    }

    @ViewBuilder
    private var preview: some View {
        switch item.source {
        case .painting(let background):
            Image(background.assetName)
                .resizable()
                .scaledToFill()
        case .file, .aerial:
            if let image = WallpaperCatalog.thumbnail(for: item) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.secondary.opacity(0.2)
            }
        }
    }
}
