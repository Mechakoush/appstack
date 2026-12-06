import AppKit
import ServiceManagement

/// AppStack has no menu bar icon, panels or background process. It runs only
/// (a) as the AppStack window, opened from Finder/Spotlight, or
/// (b) briefly and invisibly, to open an app clicked in the widget, then quits.
@main
@MainActor
enum AppStackMain {
    static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.mainMenu = MainMenu.make(target: delegate)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var handledURL = false

    /// Unit tests load the app as a host; do nothing visible then.
    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleGetURL(_:withReply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isRunningTests else { return }
        let launchedNormally = (notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool) ?? true
        // Opening AppStack also re-requests a widget reload, so widgets that missed one catch up.
        // Not on a widget click: those reloads would count against WidgetKit's refresh budget.
        model.start(reloadWidgets: launchedNormally)

        if launchedNormally {
            // Launch at login was removed before the first public release; clean up an old
            // registration. Not on the widget-click path, where this system query would add latency.
            if SMAppService.mainApp.status == .enabled { try? SMAppService.mainApp.unregister() }
            model.showWindow()
        } else {
            // Launched to open a widget link; if none arrives, show the window instead of idling invisibly.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self, !self.handledURL, !self.model.isWindowVisible else { return }
                self.model.showWindow()
            }
        }
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, withReply reply: NSAppleEventDescriptor) {
        guard let string = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: string) else { return }
        handledURL = true
        model.handleURL(url) { [weak self] in
            // Nothing else to do: quit unless the user has the AppStack window open.
            guard let self, !self.model.isWindowVisible else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if !self.model.isWindowVisible { NSApp.terminate(nil) }
            }
        }
    }

    /// Opening AppStack from Finder or Spotlight while it runs shows its window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.showWindow()
        return false
    }

    /// Closing the window quits AppStack; widgets keep working without it running.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !isRunningTests
    }

    /// Flushes unsaved changes and lets the widget reload request reach WidgetKit before exiting.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !isRunningTests else { return .terminateNow }
        let waiting = model.prepareForTermination { NSApp.reply(toApplicationShouldTerminate: true) }
        return waiting ? .terminateLater : .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }

    @objc func refreshWidgets(_ sender: Any?) {
        model.refreshWidgets()
    }
}

/// Standard menus for the AppStack window (shown only while the window is open).
@MainActor
enum MainMenu {
    static func make(target: AppDelegate) -> NSMenu {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About AppStack", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let refresh = appMenu.addItem(withTitle: "Refresh Widgets", action: #selector(AppDelegate.refreshWidgets(_:)), keyEquivalent: "r")
        refresh.target = target
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide AppStack", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit AppStack", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(submenu(appMenu, title: "AppStack"))

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        main.addItem(submenu(edit, title: "Edit"))

        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        main.addItem(submenu(window, title: "Window"))
        NSApplication.shared.windowsMenu = window
        return main
    }

    private static func submenu(_ menu: NSMenu, title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }
}
