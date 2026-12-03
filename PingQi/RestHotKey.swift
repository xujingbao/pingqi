import AppKit
import Carbon

/// 全局 ⌘L：立刻进入休息。不依赖辅助功能权限。
enum RestHotKey {
    private static var hotKey: EventHotKeyRef?
    private static var handler: EventHandlerRef?
    private static let signature: OSType = 0x706E7169
    private static let hotKeyID: UInt32 = 1

    static func install() {
        guard hotKey == nil else { return }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(GetApplicationEventTarget(), hotKeyPressed, 1, &spec, nil, &handler)
        let id = EventHotKeyID(signature: signature, id: hotKeyID)
        RegisterEventHotKey(
            UInt32(kVK_ANSI_L),
            UInt32(cmdKey),
            id,
            GetApplicationEventTarget(),
            0,
            &hotKey
        )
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
