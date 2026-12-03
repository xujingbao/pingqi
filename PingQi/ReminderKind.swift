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

    var overlayTitle: String { prompts[0] }

    var prompts: [String] {
        switch self {
        case .eyes: [
            "眼睛该休息了",
            "看远处一会儿",
            "让眼睛歇一歇",
            "屏幕先放一放",
            "目光离开屏幕",
            "眼睛需要远眺",
            "停一下看远处",
            "给眼睛歇二十秒",
            "视线放到远处",
            "先别盯着屏幕",
            "眼睛也透透气",
            "把焦点放远些",
            "休息片刻再看",
            "眼睛累了就停",
            "先看看远处",
            "让眼睛松一下",
            "这一眼看向远处",
            "眨眨眼再远眺",
        ]
        case .stand: [
            "站起来活动一下",
            "离开椅子走走",
            "起来活动一会儿",
            "坐久了，站一站",
            "起来转一转",
            "让身体动一动",
            "站起来舒展一下",
            "该起来走走了",
            "别一直坐着",
            "起身活动片刻",
            "站直，走几步",
            "给腰背松一松",
            "起来倒杯水吧",
            "离开座位一会儿",
            "起来伸个懒腰",
            "走两步再坐下",
        ]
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
