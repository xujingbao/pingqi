import SwiftUI

enum ReminderKind: String, CaseIterable, Identifiable {
    case eyes
    case stand

    var id: String { rawValue }

    var title: String {
        switch self {
        case .eyes: "眼睛休息"
        case .stand: "站起来活动"
        }
    }

    var overlayTitle: String {
        switch self {
        case .eyes: "眼睛该休息了"
        case .stand: "站起来活动一下"
        }
    }

    var instruction: String {
        switch self {
        case .eyes: "看向约 6 米外，让眼睛放松"
        case .stand: "离开椅子，站立走动一下"
        }
    }

    var symbol: String {
        switch self {
        case .eyes: "eye"
        case .stand: "figure.walk"
        }
    }

    var accent: Color {
        switch self {
        case .eyes: Color(red: 0.12, green: 0.55, blue: 0.52)
        case .stand: Color(red: 0.86, green: 0.46, blue: 0.20)
        }
    }

    var restVerb: String {
        switch self {
        case .eyes: "放松"
        case .stand: "活动"
        }
    }
}

enum Limits {
    static let eyesInterval = 1...180
    static let eyesRest = 5...300
    static let standInterval = 1...240
    static let standRest = 15...900
}

enum BreakPreset: String, CaseIterable, Identifiable {
    case office
    case intense
    case relaxed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .office: "标准办公"
        case .intense: "密集用眼"
        case .relaxed: "宽松"
        }
    }

    var detail: String {
        switch self {
        case .office: "眼睛 20 分钟，站立 45 分钟"
        case .intense: "眼睛 15 分钟，站立 30 分钟"
        case .relaxed: "眼睛 30 分钟，站立 60 分钟"
        }
    }

    var eyesInterval: Int {
        switch self {
        case .office: 20
        case .intense: 15
        case .relaxed: 30
        }
    }

    var eyesRest: Int { 20 }

    var standInterval: Int {
        switch self {
        case .office: 45
        case .intense: 30
        case .relaxed: 60
        }
    }

    var standRest: Int {
        switch self {
        case .office: 120
        case .intense: 180
        case .relaxed: 120
        }
    }
}

enum RestBackground: String, CaseIterable, Identifiable {
    case mist
    case river
    case snow
    case dusk

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mist: "云山"
        case .river: "江岸"
        case .snow: "雪峰"
        case .dusk: "暮色"
        }
    }

    var assetName: String {
        switch self {
        case .mist: "RestMist"
        case .river: "RestRiver"
        case .snow: "RestSnow"
        case .dusk: "RestDusk"
        }
    }
}

enum ClockFormat {
    static func short(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    static func menu(_ interval: TimeInterval, precise: Bool) -> String {
        let total = max(0, Int(interval.rounded(.down)))
        if precise || total < 10 * 60 {
            let minutes = total / 60
            let seconds = total % 60
            return String(format: "%d:%02d", minutes, seconds)
        }
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return "\(hours)时\(minutes)分"
        }
        return "\(minutes)分"
    }

    static func words(_ seconds: Int) -> String {
        let seconds = max(0, seconds)
        if seconds >= 60 && seconds.isMultiple(of: 60) {
            return "\(seconds / 60) 分钟"
        }
        if seconds > 60 {
            return "\(seconds / 60) 分 \(seconds % 60) 秒"
        }
        return "\(seconds) 秒"
    }
}
