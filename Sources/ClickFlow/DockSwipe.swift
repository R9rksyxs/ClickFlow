import AppKit
import CDockSwipe
import ClickFlowCore

/// Synthesises the continuous "three finger swipe" the Dock receives from a trackpad.
/// Uses undocumented event fields; macOS 27 also needs an embedded IOHID payload.
final class DockSwipe {
    private enum Phase: Int64 { case began = 1, changed = 2, ended = 4, cancelled = 8 }

    private var axis = DragAxis.horizontal
    private var progress = 0.0
    private var sentProgress = 0.0
    private var velocity = 0.0
    private var lastSample = 0.0
    private var lastPost = 0.0
    private(set) var active = false

    func begin(axis: DragAxis) {
        self.axis = axis
        progress = 0
        sentProgress = 0
        velocity = 0
        lastSample = CACurrentMediaTime()
        lastPost = 0
        active = true
        post(.began, progress: 0.000016, velocity: 0)
    }

    /// `delta` is a fraction of a full swipe (1.0 moves one whole space).
    func move(delta: Double) {
        guard active else { return }
        let now = CACurrentMediaTime()
        let dt = max(now - lastSample, 0.001)
        lastSample = now
        velocity = velocity * 0.7 + (delta / dt) * 0.3
        progress = max(-2, min(2, progress + delta))
        // Trackpads report about once per 8 ms; flooding the Dock makes the animation stutter.
        guard now - lastPost >= 0.008 else { return }
        lastPost = now
        sentProgress = progress
        post(.changed, progress: progress, velocity: 0)
    }

    func end() {
        guard active else { return }
        active = false
        if progress != sentProgress { post(.changed, progress: progress, velocity: 0) }
        if CACurrentMediaTime() - lastSample > 0.1 { velocity = 0 }
        let flick = velocity * progress > 0 && abs(velocity) > 0.8
        let farEnough = abs(progress) > 0.35 && velocity * progress >= 0
        if flick || farEnough {
            let speed = min(max(abs(velocity), 3), 100) * (progress < 0 ? -1 : 1)
            post(.ended, progress: progress, velocity: speed)
        } else {
            post(.cancelled, progress: progress, velocity: 0)
        }
    }

    static func makeEvent(phase: Int64, motion: Int64, progress: Double, velocity: Double) -> CGEvent? {
        guard let event = CGEvent(source: nil) else { return nil }
        func setInt(_ field: UInt32, _ value: Int64) {
            if let f = CGEventField(rawValue: field) { event.setIntegerValueField(f, value: value) }
        }
        func setDouble(_ field: UInt32, _ value: Double) {
            if let f = CGEventField(rawValue: field) { event.setDoubleValueField(f, value: value) }
        }
        setInt(55, Int64(30))          // DockControl event
        setInt(110, Int64(23))         // HID DockSwipe
        setInt(132, phase)
        setInt(134, phase)
        setInt(123, motion)            // 1 horizontal, 2 vertical
        setDouble(124, progress)
        setDouble(129, velocity)
        setDouble(130, velocity)
        guard iss_requires_event_augmentation() else { return event }
        // macOS 27 expects the extra fields a real trackpad swipe carries.
        setDouble(125, 0.1)
        setDouble(138, 3.0)
        setDouble(169, Double(mach_absolute_time()))
        return iss_augment_dock_swipe_event(event)?.takeRetainedValue()
    }

    private func post(_ phase: Phase, progress: Double, velocity: Double) {
        var sign = 1.0
        if iss_requires_event_augmentation() {
            // macOS 27 flips the direction and reads it through the natural scrolling preference.
            let natural = UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true
            sign = natural ? -1 : 1
        }
        guard let event = DockSwipe.makeEvent(phase: phase.rawValue,
                                              motion: axis == .horizontal ? 1 : 2,
                                              progress: progress * sign,
                                              velocity: velocity * sign),
              let companion = CGEvent(source: nil),
              let typeField = CGEventField(rawValue: 55) else { return }
        companion.setIntegerValueField(typeField, value: 29)
        event.post(tap: .cgSessionEventTap)
        companion.post(tap: .cgSessionEventTap)
    }
}
