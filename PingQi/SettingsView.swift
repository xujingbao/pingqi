import AppKit
import SwiftUI

private enum SettingsTab: Hashable {
    case reminders
    case background
    case about
}

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var tab = SettingsTab.reminders
    @State private var aboutEntry = 0

    var body: some View {
        TabView(selection: $tab) {
            reminderPage
                .tag(SettingsTab.reminders)
                .tabItem { Label(Language.s("提醒", "Reminders"), systemImage: "bell") }
            WallpaperSettingsSection(model: model)
                .tag(SettingsTab.background)
                .tabItem { Label(Language.s("背景", "Background"), systemImage: "photo.on.rectangle") }
            aboutPage
                .id(aboutEntry)
                .tag(SettingsTab.about)
                .tabItem { Label(Language.s("关于", "About"), systemImage: "info.circle") }
        }
        .frame(minWidth: 560, idealWidth: 680, minHeight: 640)
        .preferredColorScheme(model.theme.colorScheme)
        .onAppear {
            model.refreshSystemStatus()
            Language.retitle()
            model.theme.apply()
        }
        .onChange(of: tab) { _, new in
            if new == .about { aboutEntry += 1 }
        }
        .onChange(of: model.languageChoice) { _, _ in
            aboutEntry += 1
            Language.retitle()
        }
    }

    private var reminderPage: some View {
        ScrollView {
            Form {
                    Section {
                        Picker(Language.s("语言", "Language"), selection: $model.languageChoice) {
                            Text(Language.s("跟随系统", "System")).tag(LanguageChoice.system)
                            Text("中文").tag(LanguageChoice.zh)
                            Text("English").tag(LanguageChoice.en)
                        }
                        Picker(Language.s("主题", "Theme"), selection: $model.theme) {
                            Text(Language.s("跟随系统", "System")).tag(ThemeChoice.system)
                            Text(Language.s("亮色", "Light")).tag(ThemeChoice.light)
                            Text(Language.s("暗色", "Dark")).tag(ThemeChoice.dark)
                        }
                        LabeledContent(Language.s("皮肤", "Skin")) {
                            HStack(spacing: 8) {
                                ForEach(AppSkin.allCases) { skin in
                                    Button {
                                        model.skin = skin
                                    } label: {
                                        Circle()
                                            .fill(skin.swatch)
                                            .frame(width: 16, height: 16)
                                            .padding(3)
                                            .overlay {
                                                Circle()
                                                    .strokeBorder(model.skin == skin ? Color.primary : Color.clear, lineWidth: 1.5)
                                            }
                                    }
                                    .buttonStyle(.plain)
                                    .help(skin.name(chinese: Language.chinese))
                                }
                            }
                        }
                    }
                    Section {
                        Text(Language.s(
                            "菜单栏里的屏憩按你设的间隔提醒。眼睛看远处，人站起来走一走。按 ⌘L 立刻开始休息，到点不会自己关掉。",
                            "PingQi in the menu bar reminds you on the intervals you set. Look far, then stand and walk. ⌘L starts a rest now, and it does not close itself when time is up."
                        ))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Section {
                        Toggle(Language.s("开启眼睛休息", "Eye rest"), isOn: $model.eyesEnabled)
                        NumberRow(
                            title: Language.s("间隔", "Interval"),
                            unit: Language.s("分钟", "min"),
                            value: $model.eyesIntervalMinutes,
                            range: Limits.eyesInterval
                        )
                        .disabled(!model.eyesEnabled)
                        NumberRow(
                            title: Language.s("放松", "Rest"),
                            unit: Language.s("秒", "sec"),
                            value: $model.eyesRestSeconds,
                            range: Limits.eyesRest
                        )
                        .disabled(!model.eyesEnabled)
                        Button(Language.s("现在预览", "Preview now")) { model.beginRest(.eyes, userInitiated: true) }
                            .disabled(!model.eyesEnabled || model.isPaused)
                    } header: {
                        Text(Language.s("眼睛休息", "Eye rest"))
                    } footer: {
                        Text(Language.s("看向约 6 米外。默认 20 分钟一次，放松 20 秒。", "Look about 6 meters away. Every 20 minutes, rest for 20 seconds."))
                    }

                    Section {
                        Toggle(Language.s("开启站立活动", "Stand and move"), isOn: $model.standEnabled)
                        NumberRow(
                            title: Language.s("间隔", "Interval"),
                            unit: Language.s("分钟", "min"),
                            value: $model.standIntervalMinutes,
                            range: Limits.standInterval
                        )
                        .disabled(!model.standEnabled)
                        NumberRow(
                            title: Language.s("活动", "Move"),
                            unit: Language.s("秒", "sec"),
                            value: $model.standRestSeconds,
                            range: Limits.standRest
                        )
                        .disabled(!model.standEnabled)
                        Button(Language.s("现在预览", "Preview now")) { model.beginRest(.stand, userInitiated: true) }
                            .disabled(!model.standEnabled || model.isPaused)
                    } header: {
                        Text(Language.s("站起来活动", "Stand and move"))
                    } footer: {
                        Text(Language.s("离开椅子走动。默认 45 分钟一次，活动 2 分钟。", "Leave the chair and walk. Every 45 minutes, move for 2 minutes."))
                    }

                    Section {
                        Toggle(Language.s("拖延惩罚", "Postponement"), isOn: $model.penaltyEnabled)
                        if model.penaltyEnabled {
                            Text(Language.s(
                                "休息没过半不能结束。稍后最多两次。每躲一次，下次更早响起，休息更长。做满一次就清零。",
                                "You can’t end before halfway. Postpone at most twice. Each dodge makes the next one sooner and longer. Finish one and it clears."
                            ))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Toggle(Language.s("提示音", "Sound"), isOn: $model.soundEnabled)
                        Toggle(Language.s("免打扰", "Do Not Disturb"), isOn: $model.quietEnabled)
                        if model.quietEnabled {
                            DatePicker(Language.s("开始", "Start"), selection: quietStart, displayedComponents: .hourAndMinute)
                            DatePicker(Language.s("结束", "End"), selection: quietEnd, displayedComponents: .hourAndMinute)
                            if model.quietStartMinutes == model.quietEndMinutes {
                                Text(Language.s("开始和结束相同，不会进入免打扰。", "Start and end are the same, so Do Not Disturb stays off."))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Toggle(Language.s("登录时启动", "Open at login"), isOn: launchAtLogin)
                        if let message = model.launchAtLoginMessage {
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if model.notificationsDenied {
                            Text(Language.s("系统通知已关闭。到点仍会弹出休息卡片。", "System notifications are off. The rest card still appears."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } header: {
                        Text(Language.s("提醒", "Reminders"))
                    } footer: {
                        Text(Language.s("免打扰期间不弹出。结束后如果刚过点会补一次，隔太久就重新计时。", "Nothing appears during Do Not Disturb. If the time just passed, it catches up once. If it has been too long, the timer starts over."))
                    }

                    Section {
                        ForEach(BreakPreset.allCases) { preset in
                            Button {
                                model.apply(preset)
                            } label: {
                                HStack(alignment: .center, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(preset.title)
                                            .foregroundStyle(.primary)
                                        Text(preset.detail)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if model.matches(preset) {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text(Language.s("预设", "Presets"))
                    } footer: {
                        Text(Language.s("选用预设会打开两项提醒，并重新开始这一轮计时。", "A preset turns both reminders on and starts the timers over."))
                    }
            }
            .formStyle(.grouped)
            .padding(.bottom, 8)
        }
    }

    private var aboutPage: some View {
        VStack(spacing: 10) {
            Spacer(minLength: 0)
            Image(nsImage: appIcon)
                .resizable()
                .frame(width: 96, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            Text(Language.s("屏憩", "PingQi"))
                .font(.title.weight(.semibold))
            Text(Language.chinese ? "版本 \(appVersion)" : "Version \(appVersion)")
                .foregroundStyle(.secondary)
            UpdateControls(chinese: Language.chinese)
                .padding(.top, 4)
            Text(Language.s("到点提醒你看远处，站起来走一走。", "When it’s time, look far, then stand and walk."))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
                .padding(.top, 6)
            RisingLines(paragraphs: Language.chinese ? chineseMeaning : englishMeaning)
            .frame(maxWidth: 380)
            .padding(.top, 22)
            Text("© 2026 UEC Studio")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 16)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private var chineseMeaning: [String] {
        [
            "《素问》里写着五劳所伤：久视伤血，久坐伤肉。眼睛停在一处太久，人坐在椅子上太久，都是劳。",
            "屏憩只做这两下。看远处，让眼睛换一个距离。站起来走一走，让人离开椅子。不计数，也不评分。停完再继续。",
            "工作越来越在屏幕里完成，人却更难从屏幕前走开。到点这一憩，是把眼睛和人先请开一会儿。",
        ]
    }

    private var englishMeaning: [String] {
        [
            "The Suwen names five strains: looking too long wears the blood, sitting too long wears the flesh. Eyes held on one place, a person left in a chair — both are strain.",
            "PingQi does only these two things. Look far, so the eyes change distance. Stand up and walk, so you leave the chair. No count, and no score. Stop, then go on.",
            "More of the work is finished on a screen, and it gets harder to walk away. When the time comes, this rest asks the eyes and the person to step away for a while.",
        ]
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { model.launchAtLoginOn },
            set: { model.setLaunchAtLogin($0) }
        )
    }

    private var quietStart: Binding<Date> {
        Binding(
            get: { Self.date(fromMinutes: model.quietStartMinutes) },
            set: { model.quietStartMinutes = Self.minutes(from: $0) }
        )
    }

    private var quietEnd: Binding<Date> {
        Binding(
            get: { Self.date(fromMinutes: model.quietEndMinutes) },
            set: { model.quietEndMinutes = Self.minutes(from: $0) }
        )
    }

    private var appIcon: NSImage {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        return NSApp.applicationIconImage
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    private static func date(fromMinutes minutes: Int) -> Date {
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        parts.hour = (minutes / 60) % 24
        parts.minute = minutes % 60
        return Calendar.current.date(from: parts) ?? Date()
    }

    private static func minutes(from date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}

private struct NumberRow: View {
    let title: String
    let unit: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
            Spacer(minLength: 8)
            TextField("", value: $value, format: IntegerFormatStyle<Int>.number.grouping(.never))
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 64)
            Text(unit)
                .foregroundStyle(.secondary)
            Stepper(title, value: $value, in: range)
                .labelsHidden()
        }
    }
}
