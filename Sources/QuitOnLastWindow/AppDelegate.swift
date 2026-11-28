import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = AppSettings()
    private let permission = AccessibilityPermission()
    private lazy var monitor = WindowMonitor(settings: settings)
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()

        settings.$isEnabled.receive(on: RunLoop.main).sink { [weak self] _ in self?.updateIcon() }.store(in: &cancellables)
        permission.$isTrusted.removeDuplicates().sink { [weak self] trusted in
            if trusted { self?.monitor.start() }
        }.store(in: &cancellables)

        if !permission.isTrusted { showSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggle = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.state = settings.isEnabled ? .on : .off
        toggle.target = self
        menu.addItem(toggle)

        if !permission.isTrusted {
            let warning = NSMenuItem(title: "Accessibility Access Needed…", action: #selector(openSettings), keyEquivalent: "")
            warning.target = self
            menu.addItem(warning)
        }

        menu.addItem(.separator())

        if let app = frontmostApp(), let bundleID = app.bundleIdentifier {
            let name = app.localizedName ?? bundleID
            let item = NSMenuItem(title: "Exclude \(name)", action: #selector(toggleExcludeFrontmost(_:)), keyEquivalent: "")
            item.representedObject = bundleID
            item.state = settings.isExcluded(bundleID) ? .on : .off
            item.target = self
            menu.addItem(item)
        } else {
            let item = NSMenuItem(title: "Exclude Frontmost App", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(NSMenuItem(title: "Quit QuitOnLastWindow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func frontmostApp() -> NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        return app
    }

    @objc private func toggleEnabled() {
        settings.isEnabled.toggle()
    }

    @objc private func toggleExcludeFrontmost(_ sender: NSMenuItem) {
        guard let bundleID = sender.representedObject as? String else { return }
        settings.setExcluded(bundleID, !settings.isExcluded(bundleID))
    }

    @objc private func openSettings() {
        showSettings()
    }

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        let symbol = settings.isEnabled ? "xmark.rectangle" : "rectangle.dashed"
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "QuitOnLastWindow") {
            image.isTemplate = true
            button.image = image
            button.title = ""
        } else {
            button.image = nil
            button.title = "QOLW"
        }
        button.appearsDisabled = !settings.isEnabled
        button.toolTip = settings.isEnabled ? "QuitOnLastWindow: on" : "QuitOnLastWindow: off"
    }

    // MARK: - Settings window

    private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 520, height: 540),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.title = "QuitOnLastWindow Settings"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: SettingsView(settings: settings, permission: permission))
            window.center()
            settingsWindow = window
        }
        permission.refresh()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
