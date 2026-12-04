import AppKit
import SwiftUI

@main
struct PingQiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(model: AppModel.shared)
        } label: {
            MenuBarLabel(model: AppModel.shared)
        }
        .menuBarExtraStyle(.window)

        Window(Language.s("屏憩设置", "PingQi Settings"), id: "settings") {
            SettingsView(model: AppModel.shared)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 680, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AppModel.shared.start()
        UpdateCenter.shared.check(reportFailure: false)
        RestHotKey.install()
        DispatchQueue.main.async {
            RestHotKey.reinstall()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        RestHotKey.remove()
        AppModel.shared.persist()
    }
}
