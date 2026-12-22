import AppKit
import ApplicationServices
import ClickFlowCore

/// Owns the event tap and turns mouse input into actions. Lives on the main run loop.
final class Engine {
    private final class Session {
        var recognizer: ButtonRecognizer
        let config: ButtonConfig
        let origin: CGPoint
        var dragFired = false
        var dragX = 0.0
        var dragY = 0.0
        var axis = DragAxis.horizontal
        var lastWheel = 0.0

        init(recognizer: ButtonRecognizer, config: ButtonConfig, origin: CGPoint) {
            self.recognizer = recognizer
            self.config = config
            self.origin = origin
        }
    }

    private let store: SettingsStore
    private let scroll = ScrollEngine()
    private let swipe = DockSwipe()
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var sessions: [Int: Session] = [:]

    var isRunning: Bool { tap != nil }

    init(store: SettingsStore) {
        self.store = store
    }

    func start() -> Bool {
        guard tap == nil else { return true }
        let types: [CGEventType] = [.otherMouseDown, .otherMouseUp, .otherMouseDragged, .mouseMoved, .scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, info in
            let engine = Unmanaged<Engine>.fromOpaque(info!).takeUnretainedValue()
            guard let result = engine.handle(type: type, event: event) else { return nil }
            return Unmanaged.passUnretained(result)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                           options: .defaultTap, eventsOfInterest: mask,
                                           callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return false }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        return true
    }

    func stop() {
        reset()
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
    }

    private func reset() {
        swipe.end()
        scroll.stop()
        sessions.removeAll()
    }

    private func handle(type: CGEventType, event: CGEvent) -> CGEvent? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reset()
            if let tap, AXIsProcessTrusted() { CGEvent.tapEnable(tap: tap, enable: true) }
            return event
        }
        if event.getIntegerValueField(.eventSourceUserData) == clickFlowMarker { return event }

        switch type {
        case .otherMouseDown: return down(event)
        case .otherMouseUp: return up(event)
        case .otherMouseDragged, .mouseMoved: return moved(event)
        case .scrollWheel: return wheel(event)
        default: return event
        }
    }

    private var frontmost: String? { NSWorkspace.shared.frontmostApplication?.bundleIdentifier }

    private func down(_ event: CGEvent) -> CGEvent? {
        let number = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        store.lastButton = number
        guard let config = store.settings.config(forButton: number, bundleID: frontmost) else { return event }
        let session: Session
        if let existing = sessions[number], !existing.recognizer.isDown {
            session = existing   // waiting for the second click
        } else {
            let recognizer = ButtonRecognizer(hasDoubleClick: config.doubleClick.kind != .none,
                                              hasHold: config.hold.kind != .none,
                                              hasDrag: config.drag != .none,
                                              threshold: store.settings.gestures.dragThreshold)
            session = Session(recognizer: recognizer, config: config, origin: event.location)
            sessions[number] = session
        }
        process(session.recognizer.down(), session: session, button: number)
        return nil
    }

    private func up(_ event: CGEvent) -> CGEvent? {
        let number = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        guard let session = sessions[number] else { return event }
        process(session.recognizer.up(), session: session, button: number)
        return nil
    }

    private func moved(_ event: CGEvent) -> CGEvent? {
        guard !sessions.isEmpty else { return event }
        let dx = event.getDoubleValueField(.mouseEventDeltaX)
        let dy = event.getDoubleValueField(.mouseEventDeltaY)
        for (number, session) in sessions where session.recognizer.isDown {
            process(session.recognizer.move(dx: dx, dy: dy), session: session, button: number)
        }
        return event
    }

    private func wheel(_ event: CGEvent) -> CGEvent? {
        // Continuous events come from trackpads and Magic Mouse: leave them alone.
        guard event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 else { return event }
        if let (number, session) = sessions.first(where: { $0.value.recognizer.isDown && $0.value.config.wheel != .normal }) {
            _ = number
            session.recognizer.consume()
            wheelAction(event, session: session)
            return nil
        }
        if store.settings.isDisabled(in: frontmost) { return event }
        return scroll.handle(event, settings: store.settings.scroll)
    }

    private func wheelAction(_ event: CGEvent, session: Session) {
        var delta = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        if delta == 0 { delta = event.getIntegerValueField(.scrollWheelEventDeltaAxis2) }
        guard delta != 0 else { return }
        if NSEvent(cgEvent: event)?.isDirectionInvertedFromDevice == true { delta = -delta }
        let up = delta > 0
        let now = CACurrentMediaTime()
        let interval: Double
        switch session.config.wheel {
        case .spaces: interval = 0.35
        case .tabs: interval = 0.12
        default: interval = 0
        }
        guard now - session.lastWheel >= interval else { return }
        session.lastWheel = now
        switch session.config.wheel {
        case .normal: break
        case .volume: Keyboard.media(up ? 0 : 1)
        case .horizontal: ScrollEngine.postPixels(x: up ? 80 : -80, y: 0)
        case .zoom:
            if up { Keyboard.press("+", 24, .maskCommand) } else { Keyboard.press("-", 27, .maskCommand) }
        case .tabs: ActionRunner.run(Action(up ? .previousTab : .nextTab), button: 0)
        case .spaces: ActionRunner.run(Action(up ? .previousSpace : .nextSpace), button: 0)
        }
    }

    private func process(_ outputs: [GestureOutput], session: Session, button: Int) {
        let gestures = store.settings.gestures
        for output in outputs {
            switch output {
            case .click: ActionRunner.run(session.config.click, button: button)
            case .doubleClick: ActionRunner.run(session.config.doubleClick, button: button)
            case .hold: ActionRunner.run(session.config.hold, button: button)
            case .startHoldTimer(let token):
                DispatchQueue.main.asyncAfter(deadline: .now() + gestures.holdDelay) { [weak self] in
                    guard let self, self.sessions[button] === session else { return }
                    self.process(session.recognizer.holdTimerFired(token: token), session: session, button: button)
                }
            case .startDoubleClickTimer(let token):
                DispatchQueue.main.asyncAfter(deadline: .now() + gestures.doubleClickInterval) { [weak self] in
                    guard let self, self.sessions[button] === session else { return }
                    self.process(session.recognizer.doubleClickTimerFired(token: token), session: session, button: button)
                }
            case .dragStart(let axis, let dx, let dy):
                session.axis = axis
                session.dragX = 0
                session.dragY = 0
                session.dragFired = false
                if session.config.drag == .trackpad && gestures.fluid { swipe.begin(axis: axis) }
                drag(session, dx: dx, dy: dy)
            case .dragMove(let dx, let dy):
                drag(session, dx: dx, dy: dy)
            case .dragEnd:
                swipe.end()
                if gestures.keepPointer && session.config.drag != .none {
                    CGWarpMouseCursorPosition(session.origin)
                    CGAssociateMouseAndMouseCursorPosition(1)
                }
            }
        }
    }

    private func drag(_ session: Session, dx: Double, dy: Double) {
        let gestures = store.settings.gestures
        session.dragX += dx
        session.dragY += dy
        // Same mapping as natural trackpad swipes: hand left → next space, hand up → Mission Control.
        let flipX = gestures.invertHorizontal ? -1.0 : 1.0
        let flipY = gestures.invertVertical ? -1.0 : 1.0

        switch session.config.drag {
        case .none:
            break
        case .scroll:
            ScrollEngine.postPixels(x: Int(dx.rounded()), y: Int(dy.rounded()))
        case .trackpad where gestures.fluid:
            let distance = (session.axis == .horizontal ? 500.0 : 350.0) / gestures.sensitivity
            let delta = session.axis == .horizontal ? -dx * flipX : -dy * flipY
            swipe.move(delta: delta / distance)
        case .trackpad:
            guard !session.dragFired else { return }
            let main = session.axis == .horizontal ? session.dragX * flipX : session.dragY * flipY
            guard abs(main) >= 60 / gestures.sensitivity else { return }
            session.dragFired = true
            let kind: ActionKind
            if session.axis == .horizontal {
                kind = main < 0 ? .nextSpace : .previousSpace
            } else {
                kind = main < 0 ? .missionControl : .appExpose
            }
            ActionRunner.run(Action(kind), button: 0)
        case .directions:
            guard !session.dragFired else { return }
            let main = session.axis == .horizontal ? session.dragX : session.dragY
            guard abs(main) >= 40 / gestures.sensitivity else { return }
            session.dragFired = true
            let action: Action
            if session.axis == .horizontal {
                action = main < 0 ? session.config.dragLeft : session.config.dragRight
            } else {
                action = main < 0 ? session.config.dragUp : session.config.dragDown
            }
            ActionRunner.run(action, button: 0)
        }
    }
}
