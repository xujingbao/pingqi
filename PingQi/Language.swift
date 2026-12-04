import AppKit
import SwiftUI

enum LanguageChoice: String, CaseIterable {
    case system
    case zh
    case en
}

enum ThemeChoice: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    static let storageKey = "pingqi.theme"

    static var stored: ThemeChoice {
        ThemeChoice(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }

    func store() {
        if self == .system {
            UserDefaults.standard.removeObject(forKey: Self.storageKey)
        } else {
            UserDefaults.standard.set(rawValue, forKey: Self.storageKey)
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    func apply() {
        let appearance = nsAppearance
        for window in NSApp.windows {
            let restScreen = window.styleMask.contains(.borderless) && window.level == .screenSaver
            if restScreen { continue }
            window.appearance = appearance
        }
    }
}

@MainActor
enum Language {
    static let storageKey = "pingqi.language"
    static let settingsWindowID = "pingqi-settings"

    static var choice: LanguageChoice {
        get { LanguageChoice(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system }
        set {
            if newValue == .system {
                UserDefaults.standard.removeObject(forKey: storageKey)
            } else {
                UserDefaults.standard.set(newValue.rawValue, forKey: storageKey)
            }
        }
    }

    static func chinese(_ choice: LanguageChoice) -> Bool {
        switch choice {
        case .zh:
            true
        case .en:
            false
        case .system:
            Locale.preferredLanguages.first?.hasPrefix("zh") == true
        }
    }

    private static var modelReady = false

    static func modelDidFinishLaunching() {
        modelReady = true
    }

    static var chinese: Bool {
        chinese(modelReady ? AppModel.shared.languageChoice : choice)
    }

    static func s(_ zh: String, _ en: String) -> String {
        chinese ? zh : en
    }

    static func retitle() {
        let title = s("屏憩设置", "PingQi Settings")
        for window in NSApp.windows {
            if window.identifier?.rawValue == settingsWindowID || window.title == "屏憩设置" || window.title == "PingQi Settings" {
                window.identifier = NSUserInterfaceItemIdentifier(settingsWindowID)
                window.title = title
            }
        }
    }

    static var settingsWindow: NSWindow? {
        NSApp.windows.first {
            $0.identifier?.rawValue == settingsWindowID || $0.title == "屏憩设置" || $0.title == "PingQi Settings"
        }
    }
}
