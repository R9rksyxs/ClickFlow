import AppKit
import ApplicationServices
import ClickFlowCore

enum ActionRunner {
    /// Browsers that already understand the side buttons on their own.
    private static let nativeNavigation = [
        "com.google.Chrome", "org.mozilla.firefox", "com.microsoft.edgemac", "com.brave.Browser",
        "company.thebrowser.Browser", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
    ]

    static func run(_ action: Action, button: Int) {
        switch action.kind {
        case .none: break
        case .passthrough: click(button: button)
        case .back: navigate(forward: false)
        case .forward: navigate(forward: true)
        case .middleClick: click(button: 2)
        case .missionControl: dock("com.apple.expose.awake")
        case .appExpose: dock("com.apple.expose.front.awake")
        case .showDesktop: dock("com.apple.showdesktop.awake")
        case .previousSpace: Keyboard.press(123, flags: .maskControl)
        case .nextSpace: Keyboard.press(124, flags: .maskControl)
        case .copy: Keyboard.press("c", 8, .maskCommand)
        case .paste: Keyboard.press("v", 9, .maskCommand)
        case .cut: Keyboard.press("x", 7, .maskCommand)
        case .undo: Keyboard.press("z", 6, .maskCommand)
        case .redo: Keyboard.press("z", 6, [.maskCommand, .maskShift])
        case .newTab: Keyboard.press("t", 17, .maskCommand)
        case .closeTab: Keyboard.press("w", 13, .maskCommand)
        case .reopenTab: Keyboard.press("t", 17, [.maskCommand, .maskShift])
        case .previousTab: Keyboard.press(48, flags: [.maskControl, .maskShift])
        case .nextTab: Keyboard.press(48, flags: .maskControl)
        case .playPause: Keyboard.media(16)
        case .nextTrack: Keyboard.media(17)
        case .previousTrack: Keyboard.media(18)
        case .volumeUp: Keyboard.media(0)
        case .volumeDown: Keyboard.media(1)
        case .mute: Keyboard.media(7)
        case .spotlight: Keyboard.press(49, flags: .maskCommand)
        case .screenshotArea: Keyboard.press(21, flags: [.maskCommand, .maskShift])
        case .lockScreen: Keyboard.press("q", 12, [.maskCommand, .maskControl])
        case .shortcut:
            if !action.keyLabel.isEmpty {
                Keyboard.press(action.keyCode, flags: CGEventFlags(rawValue: action.modifiers))
            }
        case .shellCommand: shell(action.value)
        case .openApp:
            if !action.value.isEmpty {
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: action.value),
                                                   configuration: NSWorkspace.OpenConfiguration())
            }
        case .openURL:
            let text = action.value.trimmingCharacters(in: .whitespaces)
            if !text.isEmpty, let url = URL(string: text.contains("://") ? text : "https://" + text) {
                NSWorkspace.shared.open(url)
            }
        }
    }

    static func click(button: Int) {
        guard let location = CGEvent(source: nil)?.location,
              let mouseButton = CGMouseButton(rawValue: 2) else { return }
        for type in [CGEventType.otherMouseDown, .otherMouseUp] {
            let event = CGEvent(mouseEventSource: nil, mouseType: type,
                                mouseCursorPosition: location, mouseButton: mouseButton)
            event?.setIntegerValueField(.mouseEventButtonNumber, value: Int64(button))
            event?.setIntegerValueField(.eventSourceUserData, value: clickFlowMarker)
            event?.post(tap: .cgSessionEventTap)
        }
    }

    private static func shell(_ command: String) {
        guard !command.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", command]
        try? process.run()
    }

    private static func dock(_ name: String) {
        typealias Notify = @convention(c) (CFString, Int32) -> Void
        let path = "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices"
        guard let handle = dlopen(path, RTLD_LAZY),
              let symbol = dlsym(handle, "CoreDockSendNotification") else { return }
        unsafeBitCast(symbol, to: Notify.self)(name as CFString, 0)
    }

    // MARK: Back / forward

    private static func navigate(forward: Bool) {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        if let id = app.bundleIdentifier, nativeNavigation.contains(id) {
            click(button: forward ? 4 : 3)
            return
        }
        // Safari, Finder and most apps ignore the side buttons: press their own menu item,
        // which works with any keyboard layout.
        let pid = app.processIdentifier
        DispatchQueue.global(qos: .userInteractive).async {
            let titles = forward ? ["Adelante", "Forward", "Avanzar"] : ["Atrás", "Back", "Retroceder"]
            if pressMenuItem(pid: pid, titles: titles) { return }
            DispatchQueue.main.async { Keyboard.press(forward ? 124 : 123, flags: .maskCommand) }
        }
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value)
        return value as? [AXUIElement] ?? []
    }

    private static func pressMenuItem(pid: pid_t, titles: [String]) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        var bar: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXMenuBarAttribute as CFString, &bar) == .success,
              let menuBar = bar else { return false }
        for barItem in children(menuBar as! AXUIElement) {
            for menu in children(barItem) {
                for item in children(menu) {
                    var title: CFTypeRef?
                    AXUIElementCopyAttributeValue(item, kAXTitleAttribute as CFString, &title)
                    if let text = title as? String, titles.contains(text) {
                        return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
                    }
                }
            }
        }
        return false
    }
}
