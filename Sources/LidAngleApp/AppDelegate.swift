import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private var window: NSWindow!
    private var controller: LidAngleViewController!
    private var menuBarDisplayMenuItem: NSMenuItem!
    private let alwaysOnTopMenuItem = NSMenuItem(title: "Always on Top", action: #selector(toggleAlwaysOnTop), keyEquivalent: "y")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        controller = LidAngleViewController()
        configureMainMenu()
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 430),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Lid Angle"
        window.minSize = NSSize(width: 560, height: 430)
        window.maxSize = NSSize(width: 560, height: 430)
        window.contentViewController = controller
        window.delegate = self
        applyAlwaysOnTop()
        window.centreOnMainScreen()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showWindow()
        }
        return true
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
    }

    private func showWindow() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func configureMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu(title: "Lid Angle")
        appMenu.delegate = self
        appMenuItem.submenu = appMenu

        appMenu.addItem(NSMenuItem(title: "About Lid Angle", action: #selector(showAboutPanel), keyEquivalent: ""))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Show Lid Angle", action: #selector(showWindowFromAppMenu), keyEquivalent: ""))

        menuBarDisplayMenuItem = NSMenuItem(title: "Enable Menu Bar Display", action: #selector(toggleMenuBarDisplayFromAppMenu), keyEquivalent: "")
        appMenu.addItem(menuBarDisplayMenuItem)

        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Support Lid Angle", action: #selector(openSupportPage), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem(title: "GitHub Page", action: #selector(openGitHubPage), keyEquivalent: ""))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Quit Lid Angle", action: #selector(quitFromAppMenu), keyEquivalent: "q"))
        appMenu.items.forEach { $0.target = self }

        let windowMenuItem = NSMenuItem(title: "Window", action: nil, keyEquivalent: "")
        let windowMenu = NSMenu(title: "Window")
        alwaysOnTopMenuItem.target = self
        alwaysOnTopMenuItem.keyEquivalentModifierMask = [.control, .shift, .command]
        windowMenu.addItem(alwaysOnTopMenuItem)
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)
        NSApp.windowsMenu = windowMenu
        NSApp.mainMenu = mainMenu
    }

    @objc private func toggleAlwaysOnTop() {
        let preferences = UserDefaults.standard
        preferences.set(!preferences.bool(forKey: "alwaysOnTop"), forKey: "alwaysOnTop")
        applyAlwaysOnTop()
    }

    private func applyAlwaysOnTop() {
        let enabled = UserDefaults.standard.bool(forKey: "alwaysOnTop")
        window.level = enabled ? .floating : .normal
        alwaysOnTopMenuItem.state = enabled ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) {
        let isEnabled = controller.isMenuBarDisplayEnabled
        menuBarDisplayMenuItem.title = isEnabled ? "Disable Menu Bar Display" : "Enable Menu Bar Display"
        menuBarDisplayMenuItem.state = isEnabled ? .on : .off
    }

    @objc private func showAboutPanel() {
        let version = AppVersion.current
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationVersion: version.version,
            .version: version.build,
            NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): "© 2026 Andrew Moss"
        ])
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showWindowFromAppMenu() {
        showWindow()
    }

    @objc private func toggleMenuBarDisplayFromAppMenu() {
        controller.setMenuBarDisplayEnabled(!controller.isMenuBarDisplayEnabled)
    }

    @objc private func openSupportPage() {
        openURL("https://buymeacoffee.com/andrewcharlesmoss")
    }

    @objc private func openGitHubPage() {
        openURL("https://github.com/andrewcharlesmoss/lid-angle")
    }

    @objc private func quitFromAppMenu() {
        NSApp.terminate(nil)
    }

    private func openURL(_ string: String) {
        guard let url = URL(string: string) else {
            return
        }

        NSWorkspace.shared.open(url)
    }
}

private extension NSWindow {
    func centreOnMainScreen() {
        guard let screenFrame = NSScreen.main?.visibleFrame else {
            center()
            return
        }
        let origin = NSPoint(
            x: screenFrame.midX - frame.width / 2,
            y: screenFrame.midY - frame.height / 2
        )
        setFrameOrigin(origin)
    }
}
