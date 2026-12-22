import AppKit
import ClickFlowCore

/// Reverses, accelerates and smooths the wheel of a regular mouse. Trackpads are never touched.
final class ScrollEngine {
    private var smoother = ScrollSmoother()
    private var timer: Timer?
    private var flags = CGEventFlags()
    private var last = 0.0

    /// Returns the event to deliver, or nil when ClickFlow replaces it.
    func handle(_ event: CGEvent, settings: ScrollSettings) -> CGEvent? {
        let y = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let x = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
        let direction: Int64 = settings.reverse ? -1 : 1

        if settings.commandZoom, event.flags.contains(.maskCommand), y != 0 {
            // Use the physical wheel direction so zoom does not depend on "natural scrolling".
            let inverted = NSEvent(cgEvent: event)?.isDirectionInvertedFromDevice ?? false
            zoom(in: (inverted ? -y : y) > 0)
            return nil
        }

        let boost = settings.optionBoost && event.flags.contains(.maskAlternate) ? 4.0 : 1.0

        if settings.smooth {
            var dx = Double(x * direction)
            var dy = Double(y * direction)
            var newFlags = event.flags
            if newFlags.contains(.maskShift), dx == 0 {
                dx = dy
                dy = 0
                newFlags.remove(.maskShift)
            }
            if boost > 1 { newFlags.remove(.maskAlternate) }
            flags = newFlags
            let step = 45.0 * settings.speed * boost
            smoother.add(dx: dx * step, dy: dy * step)
            start()
            return nil
        }

        let factor = Int64((settings.speed * boost).rounded().clamped(to: 1...12)) * direction
        if factor != 1 {
            // Setting the line delta rewrites the other fields, so read them all first.
            let fixed1 = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
            let fixed2 = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)
            let point1 = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
            let point2 = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: y * factor)
            event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: x * factor)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: fixed1 * Double(factor))
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: fixed2 * Double(factor))
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: point1 * factor)
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: point2 * factor)
        }
        return event
    }

    private func zoom(in zoomIn: Bool) {
        if zoomIn {
            Keyboard.press("+", 24, .maskCommand)
        } else {
            Keyboard.press("-", 27, .maskCommand)
        }
    }

    static func postPixels(x: Int, y: Int, flags: CGEventFlags = []) {
        guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                                  wheel1: Int32(y), wheel2: Int32(x), wheel3: 0) else { return }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: clickFlowMarker)
        event.post(tap: .cgSessionEventTap)
    }

    private func start() {
        guard timer == nil else { return }
        last = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let (x, y) = smoother.step(dt: min(now - last, 0.05))
        last = now
        if x != 0 || y != 0 { ScrollEngine.postPixels(x: x, y: y, flags: flags) }
        if smoother.isIdle { stop() }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        smoother.reset()
    }
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double { min(max(self, range.lowerBound), range.upperBound) }
}
