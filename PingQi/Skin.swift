import SwiftUI

enum AppSkin: String, CaseIterable, Identifiable {
    case ink
    case split
    case violet
    case teal
    case amber
    case moss

    var id: String { rawValue }

    static let storageKey = "pingqi.skin"

    static var stored: AppSkin {
        AppSkin(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .ink
    }

    func store() {
        if self == .ink {
            UserDefaults.standard.removeObject(forKey: Self.storageKey)
        } else {
            UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
        }
    }

    @MainActor
    var swatch: Color { accent(for: .eyes) }

    @MainActor
    func accent(for kind: ReminderKind) -> Color {
        let pair = colors(for: kind)
        return Color(red: pair.red, green: pair.green, blue: pair.blue)
    }

    func name(chinese: Bool) -> String {
        switch self {
        case .split: chinese ? "青暖" : "Teal & amber"
        case .violet: chinese ? "紫" : "Violet"
        case .teal: chinese ? "青" : "Teal"
        case .amber: chinese ? "暖" : "Amber"
        case .moss: chinese ? "苔" : "Moss"
        case .ink: chinese ? "墨" : "Ink"
        }
    }

    @MainActor
    private func colors(for kind: ReminderKind) -> RGB {
        switch (self, kind) {
        case (.split, .eyes): RGB(0.12, 0.55, 0.52)
        case (.split, .stand): RGB(0.86, 0.46, 0.20)
        case (.violet, .eyes): RGB(0.48, 0.30, 0.86)
        case (.violet, .stand): RGB(0.66, 0.36, 0.72)
        case (.teal, .eyes): RGB(0.12, 0.55, 0.52)
        case (.teal, .stand): RGB(0.18, 0.50, 0.40)
        case (.amber, .eyes): RGB(0.86, 0.50, 0.22)
        case (.amber, .stand): RGB(0.74, 0.34, 0.24)
        case (.moss, .eyes): RGB(0.28, 0.54, 0.32)
        case (.moss, .stand): RGB(0.46, 0.50, 0.22)
        case (.ink, .eyes): RGB(0.20, 0.36, 0.52)
        case (.ink, .stand): RGB(0.32, 0.42, 0.50)
        }
    }
}

struct RGB {
    var red: Double
    var green: Double
    var blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}
