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
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            ReminderCard(kind: .eyes, model: model, enabled: $model.eyesEnabled)
            ReminderCard(kind: .stand, model: model, enabled: $model.standEnabled)
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 332)
        .onAppear { model.start() }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("屏憩")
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
            Button("继续") { model.resume() }
                .controlSize(.small)
        } else {
            Menu {
                Button("15 分钟") { model.pause(minutes: 15) }
                Button("30 分钟") { model.pause(minutes: 30) }
                Button("1 小时") { model.pause(minutes: 60) }
                Button("2 小时") { model.pause(minutes: 120) }
            } label: {
                Label("暂停", systemImage: "pause.fill")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private var footer: some View {
        HStack {
            Button("设置…") { openSettings() }
                .buttonStyle(.bordered)
            Spacer()
            Text("⌘L 休息")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .help("立刻开始休息")
            Spacer()
            Button("退出") { NSApp.terminate(nil) }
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
        NSApp.windows.first { $0.title == "屏憩设置" }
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
                        .fill(kind.accent.opacity(0.16))
                        .frame(width: 32, height: 32)
                    Image(systemName: kind.symbol)
                        .foregroundStyle(kind.accent)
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
                    .foregroundStyle(model.isResting(kind) ? kind.accent : .primary)
            }

            HStack(spacing: 8) {
                Button(model.isResting(kind) ? (model.canFinishRest(kind) ? "结束" : "未过半") : "现在开始") {
                    if model.isResting(kind) {
                        model.finishRest(kind)
                    } else {
                        model.beginRest(kind, userInitiated: true, holdsOpen: true)
                    }
                }
                .disabled(!enabled || model.isPaused || (model.isResting(kind) && !model.canFinishRest(kind)))
                Button("重置") { model.reset(kind) }
                    .disabled(!enabled)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(kind.accent)
        }
        .padding(12)
        .background(
            kind.accent.opacity(enabled ? 0.09 : 0.04),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }
}
