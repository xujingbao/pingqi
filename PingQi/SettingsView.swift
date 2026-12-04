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
                .tabItem { Label("提醒", systemImage: "bell") }
            WallpaperSettingsSection(model: model)
                .tag(SettingsTab.background)
                .tabItem { Label("背景", systemImage: "photo.on.rectangle") }
            aboutPage
                .id(aboutEntry)
                .tag(SettingsTab.about)
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .frame(minWidth: 560, idealWidth: 680, minHeight: 640)
        .onAppear { model.refreshSystemStatus() }
        .onChange(of: tab) { _, new in
            if new == .about { aboutEntry += 1 }
        }
    }

    private var reminderPage: some View {
        ScrollView {
            Form {
                    Section {
                        Text("菜单栏里的屏憩按你设的间隔提醒。眼睛看远处，人站起来走一走。按 ⌘L 立刻开始休息，到点不会自己关掉。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Section {
                        Toggle("开启眼睛休息", isOn: $model.eyesEnabled)
                        NumberRow(
                            title: "间隔",
                            unit: "分钟",
                            value: $model.eyesIntervalMinutes,
                            range: Limits.eyesInterval
                        )
                        .disabled(!model.eyesEnabled)
                        NumberRow(
                            title: "放松",
                            unit: "秒",
                            value: $model.eyesRestSeconds,
                            range: Limits.eyesRest
                        )
                        .disabled(!model.eyesEnabled)
                        Button("现在预览") { model.beginRest(.eyes, userInitiated: true) }
                            .disabled(!model.eyesEnabled || model.isPaused)
                    } header: {
                        Text("眼睛休息")
                    } footer: {
                        Text("看向约 6 米外。默认 20 分钟一次，放松 20 秒。")
                    }

                    Section {
                        Toggle("开启站立活动", isOn: $model.standEnabled)
                        NumberRow(
                            title: "间隔",
                            unit: "分钟",
                            value: $model.standIntervalMinutes,
                            range: Limits.standInterval
                        )
                        .disabled(!model.standEnabled)
                        NumberRow(
                            title: "活动",
                            unit: "秒",
                            value: $model.standRestSeconds,
                            range: Limits.standRest
                        )
                        .disabled(!model.standEnabled)
                        Button("现在预览") { model.beginRest(.stand, userInitiated: true) }
                            .disabled(!model.standEnabled || model.isPaused)
                    } header: {
                        Text("站起来活动")
                    } footer: {
                        Text("离开椅子走动。默认 45 分钟一次，活动 2 分钟。")
                    }

                    Section {
                        Toggle("拖延惩罚", isOn: $model.penaltyEnabled)
                        if model.penaltyEnabled {
                            Text("休息没过半不能结束。稍后最多两次。每躲一次，下次更早响起，休息更长。做满一次就清零。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Toggle("提示音", isOn: $model.soundEnabled)
                        Toggle("免打扰", isOn: $model.quietEnabled)
                        if model.quietEnabled {
                            DatePicker("开始", selection: quietStart, displayedComponents: .hourAndMinute)
                            DatePicker("结束", selection: quietEnd, displayedComponents: .hourAndMinute)
                            if model.quietStartMinutes == model.quietEndMinutes {
                                Text("开始和结束相同，不会进入免打扰。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Toggle("登录时启动", isOn: launchAtLogin)
                        if let message = model.launchAtLoginMessage {
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if model.notificationsDenied {
                            Text("系统通知已关闭。到点仍会弹出休息卡片。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } header: {
                        Text("提醒")
                    } footer: {
                        Text("免打扰期间不弹出。结束后如果刚过点会补一次，隔太久就重新计时。")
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
                        Text("预设")
                    } footer: {
                        Text("选用预设会打开两项提醒，并重新开始这一轮计时。")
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
            Text("屏憩")
                .font(.title.weight(.semibold))
            Text("版本 \(appVersion)")
                .foregroundStyle(.secondary)
            Text("到点提醒你看远处，站起来走一走。")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
                .padding(.top, 6)
            RisingLines(paragraphs: [
                "《素问》里写着五劳所伤：久视伤血，久坐伤肉。眼睛停在一处太久，人坐在椅子上太久，都是劳。",
                "屏憩只做这两下。看远处，让眼睛换一个距离。站起来走一走，让人离开椅子。不计数，也不评分。停完再继续。",
                "工作越来越在屏幕里完成，人却更难从屏幕前走开。到点这一憩，是把眼睛和人先请开一会儿。",
            ])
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
