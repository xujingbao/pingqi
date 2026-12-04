import AppKit
import SwiftUI

struct MenuBarLabel: View {
    var model: AppModel

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: model.menuSymbol)
            if !model.menuTitle.isEmpty {
                Text(model.menuTitle)
                    .monospacedDigit()
            }
        }
        .fixedSize()
        .accessibilityLabel(model.menuAccessibilityLabel)
    }
}

struct MenuContentView: View {
    @Bindable var model: AppModel
    private let updates = UpdateCenter.shared
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            ReminderCard(kind: .eyes, model: model, enabled: $model.eyesEnabled)
            ReminderCard(kind: .stand, model: model, enabled: $model.standEnabled)
            if case .available(let version, let url) = updates.state {
                Button(Language.s("有新版本 \(version)", "Version \(version) is available")) {
                    updates.open(url)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 332)
        .preferredColorScheme(model.theme.colorScheme)
        .onAppear {
            model.start()
            model.theme.apply()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Language.s("屏憩", "PingQi"))
                    .font(.headline)
                Text(model.headerSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            pauseControl
        }
    }

    @ViewBuilder
    private var pauseControl: some View {
        if model.isPaused {
            Button(Language.s("继续", "Resume")) { model.resume() }
                .controlSize(.small)
        } else {
            Menu {
                Button(Language.s("15 分钟", "15 minutes")) { model.pause(minutes: 15) }
                Button(Language.s("30 分钟", "30 minutes")) { model.pause(minutes: 30) }
                Button(Language.s("1 小时", "1 hour")) { model.pause(minutes: 60) }
                Button(Language.s("2 小时", "2 hours")) { model.pause(minutes: 120) }
            } label: {
                Label(Language.s("暂停", "Pause"), systemImage: "pause.fill")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private var footer: some View {
        HStack {
            Button(Language.s("设置…", "Settings…")) { openSettings() }
                .buttonStyle(.bordered)
            Spacer()
            Text(Language.s("⌘L 休息", "⌘L rest"))
                .font(.caption)
                .foregroundStyle(.tertiary)
                .help(Language.s("立刻开始休息", "Start a rest now"))
            Spacer()
            Button(Language.s("退出", "Quit")) { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
        .controlSize(.small)
    }

    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            return
        }
        openWindow(id: "settings")
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            settingsWindow?.makeKeyAndOrderFront(nil)
        }
    }

    private var settingsWindow: NSWindow? {
        Language.settingsWindow
    }
}

private struct ReminderCard: View {
    let kind: ReminderKind
    var model: AppModel
    @Binding var enabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(model.skin.accent(for: kind).opacity(0.16))
                        .frame(width: 32, height: 32)
                    Image(systemName: kind.symbol)
                        .foregroundStyle(model.skin.accent(for: kind))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title)
                        .font(.headline)
                    Text(model.scheduleLine(kind))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Toggle(kind.title, isOn: $enabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(model.phaseLabel(for: kind))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(model.primaryLabel(for: kind))
                    .font(enabled ? .system(size: 26, weight: .semibold, design: .rounded) : .title3)
                    .monospacedDigit()
                    .foregroundStyle(model.isResting(kind) ? model.skin.accent(for: kind) : .primary)
            }

            HStack(spacing: 8) {
                Button(model.isResting(kind) ? (model.canFinishRest(kind) ? Language.s("结束", "End") : Language.s("未过半", "Not halfway")) : Language.s("现在开始", "Start now")) {
                    if model.isResting(kind) {
                        model.finishRest(kind)
                    } else {
                        model.beginRest(kind, userInitiated: true, holdsOpen: true)
                    }
                }
                .disabled(!enabled || model.isPaused || (model.isResting(kind) && !model.canFinishRest(kind)))
                Button(Language.s("重置", "Reset")) { model.reset(kind) }
                    .disabled(!enabled)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(model.skin.accent(for: kind))
        }
        .padding(12)
        .background(
            model.skin.accent(for: kind).opacity(enabled ? 0.09 : 0.04),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }
}
