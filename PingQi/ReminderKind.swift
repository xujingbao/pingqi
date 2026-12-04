import SwiftUI

@MainActor
enum ReminderKind: String, CaseIterable, Identifiable {
    case eyes
    case stand

    var id: String { rawValue }

    var title: String {
        switch self {
        case .eyes: Language.s("眼睛休息", "Eye rest")
        case .stand: Language.s("站起来活动", "Stand and move")
        }
    }

    var overlayTitle: String { prompts[0] }

    var prompts: [String] {
        let zh = Language.chinese
        switch self {
        case .eyes:
            return zh
                ? ["眼睛该休息了", "看远处一会儿", "让眼睛歇一歇", "屏幕先放一放", "目光离开屏幕", "眼睛需要远眺", "停一下看远处", "给眼睛歇二十秒", "视线放到远处", "先别盯着屏幕", "眼睛也透透气", "把焦点放远些", "休息片刻再看", "眼睛累了就停", "先看看远处", "让眼睛松一下", "这一眼看向远处", "眨眨眼再远眺"]
                : ["Time for the eyes", "Look far for a moment", "Let the eyes rest", "Set the screen down", "Look away from the screen", "The eyes need a far view", "Stop and look far", "Give the eyes twenty seconds", "Put your gaze far away", "Don’t keep staring", "Let the eyes breathe", "Move the focus farther", "Rest a moment, then look", "If the eyes are tired, stop", "Look into the distance", "Let the eyes loosen", "This glance goes far", "Blink, then look far"]
        case .stand:
            return zh
                ? ["站起来活动一下", "离开椅子走走", "起来活动一会儿", "坐久了，站一站", "起来转一转", "让身体动一动", "站起来舒展一下", "该起来走走了", "别一直坐着", "起身活动片刻", "站直，走几步", "给腰背松一松", "起来倒杯水吧", "离开座位一会儿", "起来伸个懒腰", "走两步再坐下"]
                : ["Stand up and move", "Leave the chair and walk", "Get up for a moment", "You’ve sat a while. Stand.", "Get up and turn", "Let the body move", "Stand and stretch", "Time to get up and walk", "Don’t stay seated", "Stand and move a little", "Stand straight and take a few steps", "Ease the back", "Get up and pour some water", "Leave the seat for a moment", "Stand up and stretch", "Walk a little, then sit"]
        }
    }

    var instruction: String {
        switch self {
        case .eyes: Language.s("看向约 6 米外，让眼睛放松", "Look about 6 meters away and let the eyes rest")
        case .stand: Language.s("离开椅子，站立走动一下", "Leave the chair, stand, and walk")
        }
    }

    var symbol: String {
        switch self {
        case .eyes: "eye"
        case .stand: "figure.walk"
        }
    }

    var restVerb: String {
        switch self {
        case .eyes: Language.s("放松", "rest")
        case .stand: Language.s("活动", "move")
        }
    }
}

enum Limits {
    static let eyesInterval = 1...180
    static let eyesRest = 5...300
    static let standInterval = 1...240
    static let standRest = 15...900
}

@MainActor
enum BreakPreset: String, CaseIterable, Identifiable {
    case office
    case intense
    case relaxed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .office: Language.s("标准办公", "Office")
        case .intense: Language.s("密集用眼", "Heavy screen")
        case .relaxed: Language.s("宽松", "Easy")
        }
    }

    var detail: String {
        switch self {
        case .office: Language.s("眼睛 20 分钟，站立 45 分钟", "Eyes 20 min, standing 45 min")
        case .intense: Language.s("眼睛 15 分钟，站立 30 分钟", "Eyes 15 min, standing 30 min")
        case .relaxed: Language.s("眼睛 30 分钟，站立 60 分钟", "Eyes 30 min, standing 60 min")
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

@MainActor
enum RestBackground: String, CaseIterable, Identifiable {
    case mist
    case river
    case snow
    case dusk

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mist: Language.s("云山", "Cloud mountain")
        case .river: Language.s("江岸", "River bank")
        case .snow: Language.s("雪峰", "Snow peak")
        case .dusk: Language.s("暮色", "Dusk")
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

@MainActor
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
            return Language.chinese ? "\(hours)时\(minutes)分" : "\(hours)h \(minutes)m"
        }
        return Language.chinese ? "\(minutes)分" : "\(minutes)m"
    }

    static func words(_ seconds: Int) -> String {
        let seconds = max(0, seconds)
        let zh = Language.chinese
        if seconds >= 60 && seconds.isMultiple(of: 60) {
            let minutes = seconds / 60
            if zh { return "\(minutes) 分钟" }
            return minutes == 1 ? "1 minute" : "\(minutes) minutes"
        }
        if seconds > 60 {
            let minutes = seconds / 60
            let remain = seconds % 60
            return zh ? "\(minutes) 分 \(remain) 秒" : "\(minutes) min \(remain) sec"
        }
        if zh { return "\(seconds) 秒" }
        return seconds == 1 ? "1 second" : "\(seconds) seconds"
    }
}
