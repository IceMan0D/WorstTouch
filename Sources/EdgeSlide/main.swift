import AppKit
import ApplicationServices
import CMultitouch
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let controller = SlideController()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    private var isOn: Bool {
        get { UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "enabled") }
    }

    private var vibrates: Bool {
        get { UserDefaults.standard.object(forKey: "vibrate") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "vibrate") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        controller.vibrates = vibrates
        apply()
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.monitor.stop()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !es_multitouch_available() {
            menu.addItem(withTitle: "Trackpad access isn't available on this macOS", action: nil, keyEquivalent: "")
        }
        add(to: menu, "Edge Slides On", #selector(toggle)).state = isOn ? .on : .off
        add(to: menu, "Vibrate While Sliding", #selector(toggleVibration)).state = vibrates ? .on : .off
        add(to: menu, "Launch at Login", #selector(toggleLogin)).state =
            SMAppService.mainApp.status == .enabled ? .on : .off
        if !AXIsProcessTrusted() {
            add(to: menu, "Grant Accessibility Permission…", #selector(openAccessibility))
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit EdgeSlide", action: #selector(NSApplication.terminate), keyEquivalent: "q")
    }

    @discardableResult
    private func add(to menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func apply() {
        isOn ? controller.monitor.start() : controller.monitor.stop()
        statusItem.button?.image = NSImage(systemSymbolName: "arrow.up.and.down", accessibilityDescription: "EdgeSlide")
        statusItem.button?.appearsDisabled = !isOn
    }

    @objc private func toggle() {
        isOn.toggle()
        apply()
    }

    @objc private func toggleVibration() {
        vibrates.toggle()
        controller.vibrates = vibrates
    }

    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            try service.status == .enabled ? service.unregister() : service.register()
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }

    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
