import AppKit
import Observation
import ServiceManagement
import UserNotifications

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    var eyesEnabled = true {
        didSet { enabledChanged(.eyes, isOn: eyesEnabled, wasOn: oldValue) }
    }
    var eyesIntervalMinutes = 20 {
        didSet { commit(eyesIntervalMinutes, Limits.eyesInterval, old: oldValue) { self.eyesIntervalMinutes = $0 } onChange: { self.intervalChanged(.eyes) } }
    }
    var eyesRestSeconds = 20 {
        didSet { commit(eyesRestSeconds, Limits.eyesRest, old: oldValue) { self.eyesRestSeconds = $0 } onChange: { self.restChanged(.eyes) } }
    }
    var standEnabled = true {
        didSet { enabledChanged(.stand, isOn: standEnabled, wasOn: oldValue) }
    }
    var standIntervalMinutes = 45 {
        didSet { commit(standIntervalMinutes, Limits.standInterval, old: oldValue) { self.standIntervalMinutes = $0 } onChange: { self.intervalChanged(.stand) } }
    }
    var standRestSeconds = 120 {
        didSet { commit(standRestSeconds, Limits.standRest, old: oldValue) { self.standRestSeconds = $0 } onChange: { self.restChanged(.stand) } }
    }
    var soundEnabled = true {
        didSet { guard !suppressPersist else { return }; persist() }
    }
    var quietEnabled = false {
        didSet { guard !suppressPersist else { return }; persist() }
    }
    var quietStartMinutes = 22 * 60 {
        didSet { commit(quietStartMinutes, 0...1439, old: oldValue) { self.quietStartMinutes = $0 } onChange: { self.persist() } }
    }
    var quietEndMinutes = 8 * 60 {
        didSet { commit(quietEndMinutes, 0...1439, old: oldValue) { self.quietEndMinutes = $0 } onChange: { self.persist() } }
    }
    var penaltyEnabled = true {
        didSet { guard !suppressPersist, penaltyEnabled != oldValue else { return }; persist() }
    }
    var theme: ThemeChoice = ThemeChoice.stored {
        didSet {
            guard theme != oldValue else { return }
            theme.store()
            theme.apply()
        }
    }
    var skin: AppSkin = AppSkin.stored {
        didSet {
            guard skin != oldValue else { return }
            skin.store()
        }
    }
    var languageChoice: LanguageChoice = Language.choice {
        didSet {
            guard languageChoice != oldValue else { return }
            Language.choice = languageChoice
            Language.retitle()
            applyLoginStatus()
        }
    }
    private(set) var penaltyLevel: [ReminderKind: Int] = [:]
    private(set) var snoozeCount: [ReminderKind: Int] = [:]

    var wallpaperKey = WallpaperCatalog.defaultKey {
        didSet {
            guard !suppressPersist, wallpaperKey != oldValue else { return }
            persist()
            AerialPlayback.shared.prefetch(wallpaperKey)
        }
    }

    private(set) var tick = Date()
    private(set) var launchAtLoginOn = false
    private(set) var launchAtLoginMessage: String?
    private(set) var notificationsDenied = false

    @ObservationIgnored private var nextFire: [ReminderKind: Date] = [:]
    @ObservationIgnored private var restEnds: [ReminderKind: Date] = [:]
    /// ⌘L 或菜单「现在开始」进来的休息，到点不自动关掉。
    @ObservationIgnored private var heldRest: Set<ReminderKind> = []
    @ObservationIgnored private var promptIndex: [ReminderKind: Int] = [:]
    private(set) var restPrompt: [ReminderKind: String] = [:]
    @ObservationIgnored private var frozenCountdown: [ReminderKind: TimeInterval] = [:]
    @ObservationIgnored private var frozenRest: [ReminderKind: TimeInterval] = [:]
    @ObservationIgnored private var lockFrozenRest: [ReminderKind: TimeInterval] = [:]
    @ObservationIgnored private var pauseUntil: Date?
    @ObservationIgnored private var screenLocked = false
    @ObservationIgnored private var suppressPersist = true
    @ObservationIgnored private var started = false
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private let panels = RestPanelController()
    @ObservationIgnored private let notificationDelegate = NotificationDelegate()
    @ObservationIgnored private let defaults = UserDefaults.standard

    private static let storageKey = "pingqi.snapshot"
    private static let hourMinute: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private init() {
        load()
        normalize()
        suppressPersist = false
        persist()
        Language.modelDidFinishLaunching()
    }

    func start() {
        guard !started else { return }
        started = true
        UNUserNotificationCenter.current().delegate = notificationDelegate
        requestNotifications()
        refreshSystemStatus()
        observeSystem()
        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated {
                AppModel.shared.refresh()
            }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
        AerialPlayback.shared.prefetch(wallpaperKey)
    }

    func refreshSystemStatus() {
        applyLoginStatus()
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let denied = settings.authorizationStatus == .denied
            Task { @MainActor in
                self.notificationsDenied = denied
            }
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        var failure: String?
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            failure = Language.s("没能更新登录项。可以把屏憩拖进「应用程序」文件夹后再试。", "The login item could not be changed. Move PingQi into Applications and try again.")
        }
        applyLoginStatus(failure: failure)
    }

    var isPaused: Bool {
        guard let pauseUntil else { return false }
        return pauseUntil > tick
    }

    var headerSubtitle: String {
        _ = tick
        if isPaused, let pauseUntil {
            let time = Self.hourMinute.string(from: pauseUntil)
            return Language.chinese ? "暂停到 \(time)" : "Paused until \(time)"
        }
        if !eyesEnabled && !standEnabled {
            return Language.s("两个提醒都关着", "Both reminders are off")
        }
        if screenLocked {
            return Language.s("锁屏时先不弹出", "Waiting while the screen is locked")
        }
        if isQuiet(at: tick) {
            return Language.s("免打扰中，到点不弹出", "Do Not Disturb. Nothing pops up")
        }
        return Language.s("到点会弹出休息卡片", "A rest card appears when it’s time")
    }

    var menuSymbol: String {
        _ = tick
        if !eyesEnabled && !standEnabled { return "eye.slash" }
        if isPaused { return "pause.fill" }
        if let kind = restingPriority {
            return kind == .eyes ? "eye.fill" : "figure.walk"
        }
        return upcomingPriority?.symbol ?? "eye"
    }

    var menuTitle: String {
        _ = tick
        if !eyesEnabled && !standEnabled || isPaused { return isPaused ? Language.s("暂停", "Paused") : "" }
        if let kind = restingPriority {
            return ClockFormat.menu(restRemaining(kind), precise: true)
        }
        if let kind = upcomingPriority {
            return ClockFormat.menu(timeUntil(kind), precise: false)
        }
        return ""
    }

    var menuAccessibilityLabel: String {
        if !eyesEnabled && !standEnabled { return Language.s("屏憩，提醒已关闭", "PingQi, reminders off") }
        if isPaused { return Language.s("屏憩已暂停", "PingQi is paused") }
        if let kind = restingPriority {
            let left = ClockFormat.words(max(0, Int(restRemaining(kind))))
            return Language.chinese ? "屏憩，\(kind.title)还剩 \(left)" : "PingQi, \(left) left in \(kind.title)"
        }
        if let kind = upcomingPriority {
            let wait = ClockFormat.words(max(0, Int(timeUntil(kind))))
            return Language.chinese ? "屏憩，距离\(kind.title) \(wait)" : "PingQi, \(kind.title) in \(wait)"
        }
        return Language.s("屏憩", "PingQi")
    }

    func isEnabled(_ kind: ReminderKind) -> Bool {
        switch kind {
        case .eyes: eyesEnabled
        case .stand: standEnabled
        }
    }

    func isResting(_ kind: ReminderKind) -> Bool {
        guard let end = restEnds[kind] else { return false }
        if heldRest.contains(kind) { return true }
        return end > tick
    }

    func phaseLabel(for kind: ReminderKind) -> String {
        if !isEnabled(kind) { return Language.s("未开启", "Off") }
        if isPaused { return Language.s("已暂停", "Paused") }
        if isResting(kind) { return Language.s("正在休息", "Resting") }
        if screenLocked { return Language.s("锁屏后继续", "After unlock") }
        if isQuiet(at: tick) { return Language.s("免打扰中", "Do Not Disturb") }
        return Language.s("距离下次", "Until next")
    }

    func primaryLabel(for kind: ReminderKind) -> String {
        if !isEnabled(kind) { return Language.s("已关闭", "Off") }
        if isResting(kind) { return ClockFormat.short(restRemaining(kind)) }
        if isPaused {
            if let rest = frozenRest[kind] { return ClockFormat.short(rest) }
            if let count = frozenCountdown[kind] { return ClockFormat.short(count) }
            return Language.s("暂停", "Paused")
        }
        if nextFire[kind] != nil {
            return ClockFormat.short(timeUntil(kind))
        }
        return "--:--"
    }

    func scheduleLine(_ kind: ReminderKind) -> String {
        let minutes = max(1, Int((effectiveInterval(kind) / 60).rounded()))
        let rest = Int(restDuration(kind).rounded())
        let restWords = ClockFormat.words(rest)
        let line = Language.chinese
            ? "每 \(minutes) 分钟 · \(kind.restVerb) \(restWords)"
            : "Every \(minutes) min · \(kind.restVerb) \(restWords)"
        let level = penaltyLevel[kind] ?? 0
        if penaltyEnabled, level > 0 {
            return Language.chinese ? line + " · 拖延 \(level)" : line + " · postponed \(level)"
        }
        return line
    }

    func canFinishRest(_ kind: ReminderKind) -> Bool {
        guard isResting(kind), penaltyEnabled else { return true }
        let total = restDuration(kind)
        guard total > 0 else { return true }
        return total - restRemaining(kind) + 0.2 >= total * 0.5
    }

    func canSnooze(_ kind: ReminderKind) -> Bool {
        guard penaltyEnabled else { return true }
        return (snoozeCount[kind] ?? 0) < 2
    }

    func penaltyNote(_ kind: ReminderKind) -> String? {
        guard isResting(kind) else { return nil }
        if heldRest.contains(kind), restRemaining(kind) <= 0 {
            return Language.s("时间到了，自己结束", "Time is up. End it yourself.")
        }
        guard penaltyEnabled else { return nil }
        if !canFinishRest(kind) { return Language.s("过半才能结束", "End it after halfway") }
        if !canSnooze(kind) { return Language.s("这轮不能再稍后", "This round can’t be postponed again") }
        let level = penaltyLevel[kind] ?? 0
        if level > 0 {
            return Language.chinese
                ? "拖延 \(level) 次，下次更早、休息更长"
                : "Postponed \(level) time\(level == 1 ? "" : "s"). The next one comes sooner and lasts longer."
        }
        return Language.s("稍后或提前结束会让下次更早、休息更长", "Postponing or ending early makes the next one sooner and longer.")
    }

    func restLine(_ kind: ReminderKind) -> String {
        if let index = promptIndex[kind] {
            let lines = kind.prompts
            if lines.indices.contains(index) { return lines[index] }
        }
        return kind.overlayTitle
    }

    func restRemaining(_ kind: ReminderKind) -> TimeInterval {
        _ = tick
        guard let end = restEnds[kind] else { return 0 }
        return max(0, end.timeIntervalSince(tick))
    }

    func restDuration(_ kind: ReminderKind) -> TimeInterval {
        let base: TimeInterval
        let cap: Int
        switch kind {
        case .eyes:
            base = TimeInterval(eyesRestSeconds)
            cap = Limits.eyesRest.upperBound
        case .stand:
            base = TimeInterval(standRestSeconds)
            cap = Limits.standRest.upperBound
        }
        guard penaltyEnabled else { return base }
        let level = Double(min(4, penaltyLevel[kind] ?? 0))
        return min(TimeInterval(cap), base * (1 + 0.5 * level))
    }

    func matches(_ preset: BreakPreset) -> Bool {
        eyesEnabled
            && standEnabled
            && eyesIntervalMinutes == preset.eyesInterval
            && eyesRestSeconds == preset.eyesRest
            && standIntervalMinutes == preset.standInterval
            && standRestSeconds == preset.standRest
    }

    func apply(_ preset: BreakPreset) {
        suppressPersist = true
        eyesEnabled = true
        standEnabled = true
        eyesIntervalMinutes = preset.eyesInterval
        eyesRestSeconds = preset.eyesRest
        standIntervalMinutes = preset.standInterval
        standRestSeconds = preset.standRest
        suppressPersist = false
        restEnds.removeAll()
        heldRest.removeAll()
        frozenRest.removeAll()
        lockFrozenRest.removeAll()
        let now = Date()
        if isPaused {
            frozenCountdown[.eyes] = interval(.eyes)
            frozenCountdown[.stand] = interval(.stand)
            nextFire.removeAll()
        } else {
            frozenCountdown.removeAll()
            nextFire[.eyes] = now.addingTimeInterval(interval(.eyes))
            nextFire[.stand] = now.addingTimeInterval(interval(.stand))
        }
        tick = now
        withdraw(.eyes)
        withdraw(.stand)
        persist()
        syncPanel()
    }

    func pause(minutes: Int) {
        guard minutes > 0 else { return }
        let now = Date()
        for kind in ReminderKind.allCases {
            if let end = restEnds[kind] {
                frozenRest[kind] = frozenRemain(until: end, now: now, kind: kind)
                restEnds[kind] = nil
            } else if let remain = lockFrozenRest[kind] {
                frozenRest[kind] = remain
                lockFrozenRest[kind] = nil
            } else if let next = nextFire[kind] {
                frozenCountdown[kind] = max(0, next.timeIntervalSince(now))
                nextFire[kind] = nil
            }
        }
        pauseUntil = now.addingTimeInterval(TimeInterval(minutes * 60))
        tick = now
        persist()
        syncPanel()
    }

    func resume() {
        pauseUntil = nil
        applyFrozen(now: Date())
        refresh()
        syncPanel()
    }

    func reset(_ kind: ReminderKind) {
        let resting = isResting(kind)
        clearRest(kind)
        snoozeCount[kind] = 0
        if penaltyEnabled, resting { recordDodge(kind) }
        let delay = effectiveInterval(kind)
        if isPaused {
            frozenCountdown[kind] = delay
            nextFire[kind] = nil
        } else {
            frozenCountdown[kind] = nil
            nextFire[kind] = Date().addingTimeInterval(delay)
        }
        tick = Date()
        withdraw(kind)
        persist()
        syncPanel()
    }

    /// ⌘L：优先开始眼睛休息。眼睛关着时改为站立活动。已经在休息或暂停中则不动。到点不自动结束。
    func beginQuickRest() {
        let kind: ReminderKind = isEnabled(.eyes) ? .eyes : .stand
        guard isEnabled(kind), !isResting(kind) else { return }
        beginRest(kind, userInitiated: true, holdsOpen: true)
    }

    func beginRest(_ kind: ReminderKind, userInitiated: Bool, holdsOpen: Bool = false) {
        guard isEnabled(kind), !isPaused else { return }
        if !userInitiated && (screenLocked || isQuiet(at: Date())) { return }
        if !userInitiated && restEnds[kind] != nil { return }
        rotatePrompt(kind)
        let now = Date()
        restEnds[kind] = now.addingTimeInterval(restDuration(kind))
        nextFire[kind] = nil
        frozenCountdown[kind] = nil
        frozenRest[kind] = nil
        lockFrozenRest[kind] = nil
        if holdsOpen {
            heldRest.insert(kind)
        } else {
            heldRest.remove(kind)
        }
        tick = now
        if !userInitiated {
            notify(kind)
            playChime()
        }
        persist()
        syncPanel()
    }

    func finishRest(_ kind: ReminderKind, completed: Bool = false) {
        let didFull = completed || (restEnds[kind] != nil && restRemaining(kind) <= 0.2)
        if penaltyEnabled {
            if didFull {
                penaltyLevel[kind] = 0
            } else {
                guard canFinishRest(kind) else { return }
                recordDodge(kind)
            }
            snoozeCount[kind] = 0
        }
        clearRest(kind)
        scheduleNext(kind, after: effectiveInterval(kind))
        tick = Date()
        withdraw(kind)
        persist()
        syncPanel()
    }

    func snooze(_ kind: ReminderKind, minutes: Int) {
        guard isResting(kind) else { return }
        if penaltyEnabled {
            guard canSnooze(kind) else { return }
            snoozeCount[kind] = (snoozeCount[kind] ?? 0) + 1
            recordDodge(kind)
        }
        clearRest(kind)
        scheduleNext(kind, after: TimeInterval(max(1, minutes) * 60))
        tick = Date()
        withdraw(kind)
        persist()
        syncPanel()
    }

    func refresh() {
        let now = Date()
        let before = restSignature
        tick = now
        var changed = false

        if let until = pauseUntil, now >= until {
            pauseUntil = nil
            applyFrozen(now: now)
            changed = true
        }
        if isPaused {
            if changed { persist() }
            if restSignature != before { syncPanel() }
            return
        }
        if screenLocked {
            for kind in ReminderKind.allCases {
                if let end = restEnds[kind] {
                    lockFrozenRest[kind] = frozenRemain(until: end, now: now, kind: kind)
                    restEnds[kind] = nil
                    changed = true
                }
            }
            if changed { persist() }
            panels.hide()
            return
        }

        for kind in ReminderKind.allCases where isEnabled(kind) {
            if let end = restEnds[kind] {
                if now >= end, !heldRest.contains(kind) {
                    finishRest(kind, completed: true)
                }
                continue
            }
            if isQuiet(at: now) { continue }
            if let next = nextFire[kind] {
                guard now >= next else { continue }
                // 离开太久就重新计时，避免一开盖就弹出。
                if now.timeIntervalSince(next) > interval(kind) {
                    nextFire[kind] = now.addingTimeInterval(interval(kind))
                    changed = true
                } else {
                    beginRest(kind, userInitiated: false)
                }
            } else if frozenCountdown[kind] == nil && frozenRest[kind] == nil && lockFrozenRest[kind] == nil {
                nextFire[kind] = now.addingTimeInterval(interval(kind))
                changed = true
            }
        }

        if changed { persist() }
        if ReminderKind.allCases.contains(where: { isResting($0) }) || restSignature != before {
            syncPanel()
        }
    }

    func setScreenLocked(_ locked: Bool) {
        guard locked != screenLocked else { return }
        screenLocked = locked
        let now = Date()
        tick = now
        if locked {
            for kind in ReminderKind.allCases {
                if let end = restEnds[kind] {
                    lockFrozenRest[kind] = frozenRemain(until: end, now: now, kind: kind)
                    restEnds[kind] = nil
                }
            }
            persist()
            syncPanel()
            return
        }
        for kind in ReminderKind.allCases {
            if let remain = lockFrozenRest[kind] {
                restEnds[kind] = now.addingTimeInterval(remain)
                lockFrozenRest[kind] = nil
            }
        }
        persist()
        refresh()
        syncPanel()
    }

    func persist() {
        var raw: [String: Any] = [
            "eyesEnabled": eyesEnabled,
            "eyesIntervalMinutes": eyesIntervalMinutes,
            "eyesRestSeconds": eyesRestSeconds,
            "standEnabled": standEnabled,
            "standIntervalMinutes": standIntervalMinutes,
            "standRestSeconds": standRestSeconds,
            "soundEnabled": soundEnabled,
            "quietEnabled": quietEnabled,
            "quietStartMinutes": quietStartMinutes,
            "quietEndMinutes": quietEndMinutes,
            "wallpaperKey": wallpaperKey,
            "penaltyEnabled": penaltyEnabled,
            "eyesPenalty": penaltyLevel[.eyes] ?? 0,
            "standPenalty": penaltyLevel[.stand] ?? 0,
            "eyesSnoozes": snoozeCount[.eyes] ?? 0,
            "standSnoozes": snoozeCount[.stand] ?? 0,
            "eyesHeld": heldRest.contains(.eyes),
            "standHeld": heldRest.contains(.stand),
        ]
        if let index = promptIndex[.eyes] { raw["eyesPromptIndex"] = index }
        if let index = promptIndex[.stand] { raw["standPromptIndex"] = index }
        func putDate(_ key: String, _ date: Date?) {
            if let date { raw[key] = date.timeIntervalSince1970 }
        }
        func putInterval(_ key: String, _ value: TimeInterval?) {
            if let value { raw[key] = value }
        }
        putDate("eyesNextFire", nextFire[.eyes])
        putDate("standNextFire", nextFire[.stand])
        putDate("eyesRestEnd", restEnds[.eyes])
        putDate("standRestEnd", restEnds[.stand])
        putDate("pauseUntil", pauseUntil)
        putInterval("eyesFrozenCountdown", frozenCountdown[.eyes])
        putInterval("standFrozenCountdown", frozenCountdown[.stand])
        putInterval("eyesFrozenRest", frozenRest[.eyes])
        putInterval("standFrozenRest", frozenRest[.stand])
        putInterval("eyesLockRest", lockFrozenRest[.eyes])
        putInterval("standLockRest", lockFrozenRest[.stand])
        defaults.set(raw, forKey: Self.storageKey)
    }

    private func load() {
        guard let raw = defaults.dictionary(forKey: Self.storageKey) else { return }
        func bool(_ key: String, _ fallback: Bool) -> Bool { raw[key] as? Bool ?? fallback }
        func int(_ key: String, _ fallback: Int) -> Int {
            if let value = raw[key] as? Int { return value }
            if let value = raw[key] as? Double { return Int(value.rounded()) }
            return fallback
        }
        func date(_ key: String) -> Date? {
            if let value = raw[key] as? Double { return Date(timeIntervalSince1970: value) }
            if let value = raw[key] as? Int { return Date(timeIntervalSince1970: Double(value)) }
            return nil
        }
        func interval(_ key: String) -> TimeInterval? {
            if let value = raw[key] as? Double { return value }
            if let value = raw[key] as? Int { return Double(value) }
            return nil
        }

        eyesEnabled = bool("eyesEnabled", true)
        eyesIntervalMinutes = int("eyesIntervalMinutes", 20)
        eyesRestSeconds = int("eyesRestSeconds", 20)
        standEnabled = bool("standEnabled", true)
        standIntervalMinutes = int("standIntervalMinutes", 45)
        standRestSeconds = int("standRestSeconds", 120)
        penaltyEnabled = bool("penaltyEnabled", true)
        penaltyLevel[.eyes] = min(4, int("eyesPenalty", 0))
        penaltyLevel[.stand] = min(4, int("standPenalty", 0))
        snoozeCount[.eyes] = min(2, int("eyesSnoozes", 0))
        snoozeCount[.stand] = min(2, int("standSnoozes", 0))
        if bool("eyesHeld", false) { heldRest.insert(.eyes) }
        if bool("standHeld", false) { heldRest.insert(.stand) }
        if raw["eyesPromptIndex"] != nil { restorePrompt(.eyes, index: int("eyesPromptIndex", 0)) }
        if raw["standPromptIndex"] != nil { restorePrompt(.stand, index: int("standPromptIndex", 0)) }
        soundEnabled = bool("soundEnabled", true)
        quietEnabled = bool("quietEnabled", false)
        quietStartMinutes = int("quietStartMinutes", 22 * 60)
        quietEndMinutes = int("quietEndMinutes", 8 * 60)
        if let value = raw["wallpaperKey"] as? String, !value.isEmpty {
            wallpaperKey = WallpaperCatalog.normalized(value)
        } else if let old = raw["background"] as? String {
            wallpaperKey = old == RestBackground.mist.rawValue ? WallpaperCatalog.defaultKey : "builtin:\(old)"
        }
        if let value = date("eyesNextFire") { nextFire[.eyes] = value }
        if let value = date("standNextFire") { nextFire[.stand] = value }
        if let value = date("eyesRestEnd") { restEnds[.eyes] = value }
        if let value = date("standRestEnd") { restEnds[.stand] = value }
        pauseUntil = date("pauseUntil")
        frozenCountdown[.eyes] = interval("eyesFrozenCountdown")
        frozenCountdown[.stand] = interval("standFrozenCountdown")
        frozenRest[.eyes] = interval("eyesFrozenRest")
        frozenRest[.stand] = interval("standFrozenRest")
        lockFrozenRest[.eyes] = interval("eyesLockRest")
        lockFrozenRest[.stand] = interval("standLockRest")
    }

    private func normalize() {
        let now = Date()
        eyesIntervalMinutes = Self.clamp(eyesIntervalMinutes, Limits.eyesInterval)
        eyesRestSeconds = Self.clamp(eyesRestSeconds, Limits.eyesRest)
        standIntervalMinutes = Self.clamp(standIntervalMinutes, Limits.standInterval)
        standRestSeconds = Self.clamp(standRestSeconds, Limits.standRest)
        quietStartMinutes = Self.clamp(quietStartMinutes, 0...1439)
        quietEndMinutes = Self.clamp(quietEndMinutes, 0...1439)

        if let until = pauseUntil, until <= now || until.timeIntervalSince(now) > 12 * 3600 {
            pauseUntil = nil
            applyFrozen(now: now)
        }
        for kind in ReminderKind.allCases {
            if let remain = lockFrozenRest[kind] {
                restEnds[kind] = now.addingTimeInterval(remain)
                lockFrozenRest[kind] = nil
            }
            if let end = restEnds[kind], end <= now, !heldRest.contains(kind) {
                let next = end.addingTimeInterval(interval(kind))
                restEnds[kind] = nil
                if nextFire[kind] == nil {
                    nextFire[kind] = next
                }
            }
            if let next = nextFire[kind], next.timeIntervalSince(now) > interval(kind) + 5 {
                nextFire[kind] = now.addingTimeInterval(interval(kind))
            }
            if isEnabled(kind),
               nextFire[kind] == nil,
               restEnds[kind] == nil,
               frozenCountdown[kind] == nil,
               frozenRest[kind] == nil,
               pauseUntil == nil {
                nextFire[kind] = now.addingTimeInterval(interval(kind))
            }
            if pauseUntil != nil, isEnabled(kind),
               frozenCountdown[kind] == nil, frozenRest[kind] == nil, nextFire[kind] == nil {
                frozenCountdown[kind] = interval(kind)
            }
        }
    }

    private func interval(_ kind: ReminderKind) -> TimeInterval {
        switch kind {
        case .eyes: TimeInterval(eyesIntervalMinutes * 60)
        case .stand: TimeInterval(standIntervalMinutes * 60)
        }
    }

    private func effectiveInterval(_ kind: ReminderKind) -> TimeInterval {
        let base = interval(kind)
        guard penaltyEnabled else { return base }
        let level = Double(min(4, penaltyLevel[kind] ?? 0))
        return max(60, base * (1 - 0.2 * level))
    }

    private func recordDodge(_ kind: ReminderKind) {
        penaltyLevel[kind] = min(4, (penaltyLevel[kind] ?? 0) + 1)
    }

    private func scheduleNext(_ kind: ReminderKind, after delay: TimeInterval) {
        if isPaused {
            frozenCountdown[kind] = delay
            nextFire[kind] = nil
        } else {
            frozenCountdown[kind] = nil
            nextFire[kind] = Date().addingTimeInterval(delay)
        }
    }

    private func clearRest(_ kind: ReminderKind) {
        restEnds[kind] = nil
        heldRest.remove(kind)
        frozenRest[kind] = nil
        lockFrozenRest[kind] = nil
    }

    private func rotatePrompt(_ kind: ReminderKind) {
        let lines = kind.prompts
        guard !lines.isEmpty else { return }
        let next = promptIndex[kind].map { ($0 + 1) % lines.count } ?? 0
        promptIndex[kind] = next
        var shown = restPrompt
        shown[kind] = lines[next]
        restPrompt = shown
    }

    private func restorePrompt(_ kind: ReminderKind, index: Int) {
        let lines = kind.prompts
        guard !lines.isEmpty else { return }
        let current = ((index % lines.count) + lines.count) % lines.count
        promptIndex[kind] = current
        restPrompt[kind] = lines[current]
    }

    private func frozenRemain(until end: Date, now: Date, kind: ReminderKind) -> TimeInterval {
        let remain = end.timeIntervalSince(now)
        if heldRest.contains(kind) { return max(0, remain) }
        return max(1, remain)
    }

    private func applyFrozen(now: Date) {
        for kind in ReminderKind.allCases {
            if let rest = frozenRest[kind] {
                restEnds[kind] = now.addingTimeInterval(rest)
                frozenRest[kind] = nil
            } else if let count = frozenCountdown[kind] {
                nextFire[kind] = now.addingTimeInterval(count)
                frozenCountdown[kind] = nil
            }
        }
    }

    private func intervalChanged(_ kind: ReminderKind) {
        guard !suppressPersist else { return }
        if let next = nextFire[kind], next.timeIntervalSinceNow > interval(kind) {
            nextFire[kind] = Date().addingTimeInterval(interval(kind))
        }
        if let frozen = frozenCountdown[kind], frozen > interval(kind) {
            frozenCountdown[kind] = interval(kind)
        }
        persist()
    }

    private func restChanged(_ kind: ReminderKind) {
        guard !suppressPersist else { return }
        if let end = restEnds[kind], end.timeIntervalSinceNow > restDuration(kind) {
            restEnds[kind] = Date().addingTimeInterval(restDuration(kind))
        }
        persist()
    }

    private func enabledChanged(_ kind: ReminderKind, isOn: Bool, wasOn: Bool) {
        guard !suppressPersist, isOn != wasOn else { return }
        if isOn {
            if nextFire[kind] == nil, restEnds[kind] == nil, !isPaused {
                nextFire[kind] = Date().addingTimeInterval(interval(kind))
            }
        } else {
            clearRest(kind)
            nextFire[kind] = nil
            frozenCountdown[kind] = nil
            withdraw(kind)
            syncPanel()
        }
        persist()
    }

    private func commit(_ value: Int, _ range: ClosedRange<Int>, old: Int, write: (Int) -> Void, onChange: () -> Void) {
        let next = Self.clamp(value, range)
        if value != next {
            write(next)
            return
        }
        guard !suppressPersist, value != old else { return }
        onChange()
    }

    private static func clamp(_ value: Int, _ range: ClosedRange<Int>) -> Int {
        min(range.upperBound, max(range.lowerBound, value))
    }

    private var restingPriority: ReminderKind? {
        ReminderKind.allCases.filter { isResting($0) }.min { restRemaining($0) < restRemaining($1) }
    }

    private var upcomingPriority: ReminderKind? {
        ReminderKind.allCases
            .filter { isEnabled($0) && !isResting($0) && (nextFire[$0] != nil || (isPaused && frozenCountdown[$0] != nil)) }
            .min { timeUntil($0) < timeUntil($1) }
    }

    private func timeUntil(_ kind: ReminderKind) -> TimeInterval {
        if isPaused, let frozen = frozenCountdown[kind] { return frozen }
        guard let next = nextFire[kind] else { return 0 }
        return max(0, next.timeIntervalSince(tick))
    }

    private var restSignature: String {
        ReminderKind.allCases.map { restEnds[$0] == nil ? "\($0.rawValue):-" : "\($0.rawValue):rest" }.joined(separator: "|")
    }

    private func isQuiet(at date: Date) -> Bool {
        guard quietEnabled else { return false }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        if quietStartMinutes == quietEndMinutes { return false }
        if quietStartMinutes < quietEndMinutes {
            return minute >= quietStartMinutes && minute < quietEndMinutes
        }
        return minute >= quietStartMinutes || minute < quietEndMinutes
    }

    private func syncPanel() {
        panels.sync(model: self)
    }

    private func observeSystem() {
        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppModel.shared.refresh() }
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppModel.shared.persist() }
        })
        let distributed = DistributedNotificationCenter.default()
        observers.append(distributed.addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated { AppModel.shared.setScreenLocked(true) }
        })
        observers.append(distributed.addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated { AppModel.shared.setScreenLocked(false) }
        })
    }

    private func requestNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
            Task { @MainActor in
                self.refreshSystemStatus()
            }
        }
    }

    private func notify(_ kind: ReminderKind) {
        let content = UNMutableNotificationContent()
        content.title = restLine(kind)
        content.body = kind.instruction
        content.threadIdentifier = "pingqi"
        let request = UNNotificationRequest(
            identifier: "pingqi-\(kind.rawValue)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func withdraw(_ kind: ReminderKind) {
        let identifier = "pingqi-\(kind.rawValue)"
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [identifier])
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    private func playChime() {
        guard soundEnabled else { return }
        NSSound(named: "Glass")?.play()
    }

    private func applyLoginStatus(failure: String? = nil) {
        switch SMAppService.mainApp.status {
        case .enabled:
            launchAtLoginOn = true
            launchAtLoginMessage = nil
        case .requiresApproval:
            launchAtLoginOn = true
            launchAtLoginMessage = Language.s("请到「系统设置 → 通用 → 登录项与扩展」里允许屏憩。", "Allow PingQi in System Settings → General → Login Items & Extensions.")
        default:
            launchAtLoginOn = false
            launchAtLoginMessage = failure
        }
    }
}

private final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}
