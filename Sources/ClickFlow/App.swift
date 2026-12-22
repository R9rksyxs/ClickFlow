import AppKit
import ApplicationServices
import ClickFlowCore
import Combine
import SwiftUI

@main
@MainActor
enum Main {
    static func main() {
        let arguments = CommandLine.arguments
        if arguments.contains("--selftest") {
            exit(Diagnostics.selfTest())
        }
        let app = NSApplication.shared
        if let index = arguments.firstIndex(of: "--snapshot"), arguments.count > index + 1 {
            app.setActivationPolicy(.accessory)
            Diagnostics.snapshot(into: URL(fileURLWithPath: arguments[index + 1]))
            exit(0)
        }
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = SettingsStore()
    private lazy var engine = Engine(store: store)
    private var statusItem: NSStatusItem!
    private var window: NSWindow?
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "computermouse.fill",
                                           accessibilityDescription: "ClickFlow")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        installEditMenu()

        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        store.trusted = AXIsProcessTrustedWithOptions(options)
        checkPermission()
        // Also stops the tap if the permission is revoked, so the mouse can never get stuck.
        let timer = Timer(timeInterval: 1.5, target: self, selector: #selector(checkPermission),
                          userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        let firstRun = !UserDefaults.standard.bool(forKey: "launched")
        UserDefaults.standard.set(true, forKey: "launched")
        if firstRun || !store.trusted { openSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine.stop()
    }

    @objc private func checkPermission() {
        let trusted = AXIsProcessTrusted()
        if store.trusted != trusted { store.trusted = trusted }
        if trusted && !engine.isRunning {
            _ = engine.start()
        } else if !trusted && engine.isRunning {
            engine.stop()
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let toggle = NSMenuItem(title: "ClickFlow activado", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.state = store.settings.enabled ? .on : .off
        toggle.target = self
        menu.addItem(toggle)
        if !store.trusted {
            menu.addItem(NSMenuItem(title: "⚠️ Falta el permiso de Accesibilidad", action: nil, keyEquivalent: ""))
        }
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Ajustes…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(NSMenuItem(title: "Salir de ClickFlow",
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func toggleEnabled() {
        store.settings.enabled.toggle()
    }

    /// Menu bar apps need an Edit menu for copy and paste to work in text fields.
    private func installEditMenu() {
        let main = NSMenu()
        let item = NSMenuItem()
        let edit = NSMenu(title: "Edición")
        edit.addItem(withTitle: "Cortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Pegar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Seleccionar todo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "Cerrar", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        item.submenu = edit
        main.addItem(item)
        NSApp.mainMenu = main
    }

    @objc private func openSettings() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: RootView(store: store)))
            window.title = "ClickFlow"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.setContentSize(NSSize(width: 820, height: 680))
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
