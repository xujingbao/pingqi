import AppKit
import Carbon

/// 全局 ⌘L：立刻进入休息。不依赖辅助功能权限。
/// 必须挂在事件分发器上。挂在应用目标上时，菜单栏应用在被点开之前收不到按键。
enum RestHotKey {
    private static var hotKey: EventHotKeyRef?
    private static var handler: EventHandlerRef?
    private static let signature: OSType = 0x706E7169
    private static let hotKeyID: UInt32 = 1
    private static var attempts = 0

    static func install() {
        guard hotKey == nil else { return }
        if handler == nil {
            var spec = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            )
            InstallEventHandler(GetEventDispatcherTarget(), hotKeyPressed, 1, &spec, nil, &handler)
        }
        let id = EventHotKeyID(signature: signature, id: hotKeyID)
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_L),
            UInt32(cmdKey),
            id,
            GetEventDispatcherTarget(),
            0,
            &hotKey
        )
        guard status == noErr else {
            hotKey = nil
            attempts += 1
            guard attempts < 8 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                install()
            }
            return
        }
    }

    /// SwiftUI 菜单栏场景起来时可能丢掉第一次注册，启动后再挂一次。
    static func reinstall() {
        remove()
        install()
    }

    static func remove() {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
            self.hotKey = nil
        }
        if let handler {
            RemoveEventHandler(handler)
            self.handler = nil
        }
    }
}

private func hotKeyPressed(
    _ next: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    var pressed = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &pressed
    )
    guard status == noErr, pressed.signature == 0x706E7169, pressed.id == 1 else {
        return OSStatus(eventNotHandledErr)
    }
    DispatchQueue.main.async {
        AppModel.shared.beginQuickRest()
    }
    return noErr
}
