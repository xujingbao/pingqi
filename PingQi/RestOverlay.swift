import AppKit
import SwiftUI

struct RestOverlayView: View {
    var model: AppModel

    private var active: [ReminderKind] {
        ReminderKind.allCases.filter { model.isResting($0) }
    }

    var body: some View {
        GeometryReader { proxy in
            stack
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
        }
        .ignoresSafeArea()
        .onExitCommand {
            for kind in active {
                model.snooze(kind, minutes: 5)
            }
        }
    }

    private var stack: some View {
        ZStack {
            Color.black
            WallpaperFill(key: model.wallpaperKey, playbackRevision: AerialPlayback.shared.revision)
                .equatable()
                .allowsHitTesting(false)
            LinearGradient(
                colors: [
                    .black.opacity(0.18),
                    .black.opacity(0.28),
                    .black.opacity(0.42),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [.black.opacity(0.28), .clear],
                center: .center,
                startRadius: 80,
                endRadius: 520
            )
            Group {
                if active.count > 1 {
                    combined
                } else if let kind = active.first {
                    block(kind)
                }
            }
            .padding(40)
        }
    }

    /// 两项同时出现时共用一个倒计时，取还剩更久的那一项。
    private var clockKind: ReminderKind {
        active.max { model.restRemaining($0) < model.restRemaining($1) } ?? .eyes
    }

    private var combined: some View {
        VStack(spacing: 28) {
            brand
            HStack(alignment: .center, spacing: 36) {
                scene(active[0])
                countdown(clockKind, diameter: 240, timeSize: 68)
                if active.count > 1 {
                    scene(active[1])
                }
            }
        }
        .shadow(color: .black.opacity(0.35), radius: 10, y: 2)
    }

    private func block(_ kind: ReminderKind) -> some View {
        VStack(spacing: 22) {
            brand
            Text(model.restLine(kind))
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white)
            countdown(kind, diameter: 240, timeSize: 68)
            Text(kind.instruction)
                .font(.title3)
                .foregroundStyle(.white.opacity(0.92))
                .multilineTextAlignment(.center)
            actions(kind)
        }
        .shadow(color: .black.opacity(0.35), radius: 10, y: 2)
    }

    private func scene(_ kind: ReminderKind) -> some View {
        VStack(spacing: 22) {
            Text(model.restLine(kind))
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(kind.instruction)
                .font(.title3)
                .foregroundStyle(.white.opacity(0.92))
                .multilineTextAlignment(.center)
            actions(kind)
        }
        .frame(maxWidth: 320)
    }

    private var brand: some View {
        Text(Language.s("屏憩", "PingQi"))
            .font(.caption.weight(.medium))
            .tracking(6)
            .foregroundStyle(.white.opacity(0.82))
    }

    private func countdown(_ kind: ReminderKind, diameter: CGFloat, timeSize: CGFloat) -> some View {
        let remain = model.restRemaining(kind)
        let total = model.restDuration(kind)
        let fraction = total > 0 ? max(0, min(1, remain / total)) : 0
        return ZStack {
            Circle()
                .stroke(.white.opacity(0.28), lineWidth: 3)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(ClockFormat.short(remain))
                .font(.system(size: timeSize, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityLabel(clockLabel(remain))
    }

    private func clockLabel(_ remain: TimeInterval) -> String {
        let seconds = max(0, Int(remain))
        if Language.chinese {
            let names = active.map(\.title).joined(separator: "、")
            return "\(names)还剩 \(ClockFormat.words(seconds))"
        }
        let names = active.map(\.title).joined(separator: ", ")
        return "\(ClockFormat.words(seconds)) left for \(names)"
    }

    private func actions(_ kind: ReminderKind) -> some View {
        VStack(spacing: 12) {
            restButton(model.canFinishRest(kind) ? Language.s("休息好了", "Done") : Language.s("未过半", "Not halfway"), prominent: true, enabled: model.canFinishRest(kind)) {
                model.finishRest(kind)
            }
            .keyboardShortcut(active.count == 1 && model.canFinishRest(kind) ? .defaultAction : nil)
            HStack(spacing: 12) {
                restButton(Language.s("稍后 5 分钟", "Later, 5 min"), prominent: false, enabled: model.canSnooze(kind)) {
                    model.snooze(kind, minutes: 5)
                }
                restButton(Language.s("稍后 10 分钟", "Later, 10 min"), prominent: false, enabled: model.canSnooze(kind)) {
                    model.snooze(kind, minutes: 10)
                }
            }
            if let note = model.penaltyNote(kind) {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.78))
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func restButton(_ title: String, prominent: Bool, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(prominent ? Color.black : Color.white)
                .frame(minWidth: prominent ? 168 : 148)
                .padding(.vertical, 12)
                .padding(.horizontal, 8)
                .background(
                    prominent ? AnyShapeStyle(Color.white) : AnyShapeStyle(Color.white.opacity(0.16)),
                    in: Capsule()
                )
                .overlay {
                    Capsule().strokeBorder(.white.opacity(prominent ? 0 : 0.45), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }
}

@MainActor
final class RestPanelController {
    private var panels: [BreakPanel] = []
    private var presentGeneration = 0
    private var screenObserver: NSObjectProtocol?

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.screensChanged()
            }
        }
    }

    func hide() {
        presentGeneration += 1
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    func sync(model: AppModel) {
        let showing = ReminderKind.allCases.contains { model.isResting($0) }
        guard showing else {
            hide()
            return
        }
        ensure(model)
        place()
        guard panels.contains(where: { !$0.isVisible }) else { return }
        let generation = presentGeneration
        DispatchQueue.main.async {
            self.present(generation)
        }
    }

    private func screensChanged() {
        guard panels.contains(where: \.isVisible) else {
            panels.forEach { $0.orderOut(nil) }
            panels.removeAll()
            return
        }
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        ensure(AppModel.shared)
        present(presentGeneration)
    }

    private func present(_ generation: Int) {
        guard generation == presentGeneration else { return }
        place()
        NSApp.activate(ignoringOtherApps: true)
        panels.forEach { $0.orderFrontRegardless() }
        keyPanel()?.makeKey()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            guard generation == self.presentGeneration else { return }
            self.place()
            NSApp.activate(ignoringOtherApps: true)
            self.panels.forEach { $0.orderFrontRegardless() }
            self.keyPanel()?.makeKey()
        }
    }

    private func ensure(_ model: AppModel) {
        let screens = currentScreens()
        if panels.count == screens.count, zip(panels, screens).allSatisfy({ $0.0.screenNumber == $0.1.screenNumber }) {
            return
        }
        panels.forEach { $0.orderOut(nil) }
        panels = screens.map { makePanel(on: $0, model: model) }
    }

    private func makePanel(on screen: NSScreen, model: AppModel) -> BreakPanel {
        let panel = BreakPanel(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = true
        panel.backgroundColor = .black
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.screenNumber = screen.screenNumber
        panel.setFrame(screen.frame, display: false)

        let hosting = ClickHostingView(rootView: RestOverlayView(model: model))
        hosting.sizingOptions = []
        hosting.safeAreaRegions = []
        hosting.autoresizingMask = [.width, .height]
        hosting.frame = NSRect(origin: .zero, size: screen.frame.size)
        panel.contentView = hosting
        return panel
    }

    private func place() {
        let screens = currentScreens()
        guard screens.count == panels.count else { return }
        for (panel, screen) in zip(panels, screens) {
            if !panel.frame.equalTo(screen.frame) {
                panel.setFrame(screen.frame, display: true)
            }
            let bounds = NSRect(origin: .zero, size: panel.frame.size)
            if let content = panel.contentView, content.frame != bounds {
                content.setFrameOrigin(.zero)
                content.setFrameSize(bounds.size)
            }
            panel.contentView?.layoutSubtreeIfNeeded()
        }
    }

    private func keyPanel() -> BreakPanel? {
        let mainNumber = NSScreen.main?.screenNumber
        return panels.first { $0.screenNumber == mainNumber } ?? panels.first
    }

    private func currentScreens() -> [NSScreen] {
        let screens = NSScreen.screens
        if screens.isEmpty, let main = NSScreen.main {
            return [main]
        }
        return screens.sorted { lhs, rhs in
            if lhs.frame.minX != rhs.frame.minX { return lhs.frame.minX < rhs.frame.minX }
            return lhs.frame.minY < rhs.frame.minY
        }
    }
}

private extension NSScreen {
    var screenNumber: Int {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return (deviceDescription[key] as? NSNumber)?.intValue ?? 0
    }
}

private final class BreakPanel: NSPanel {
    var screenNumber = 0
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class ClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func layout() {
        if let superview {
            let target = superview.bounds
            if frame != target {
                frame = target
            }
        }
        super.layout()
    }
}
