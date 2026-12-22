import Foundation

/// Spreads each wheel notch over several frames with an exponential ease-out.
public struct ScrollSmoother {
    public private(set) var pendingX = 0.0
    public private(set) var pendingY = 0.0
    private var carryX = 0.0
    private var carryY = 0.0
    public var timeConstant = 0.07

    public init() {}

    public var isIdle: Bool { pendingX == 0 && pendingY == 0 }

    public mutating func add(dx: Double, dy: Double) {
        // Reversing direction cancels the remaining glide immediately.
        if dx * pendingX < 0 { pendingX = 0; carryX = 0 }
        if dy * pendingY < 0 { pendingY = 0; carryY = 0 }
        pendingX += dx
        pendingY += dy
    }

    public mutating func reset() {
        pendingX = 0; pendingY = 0; carryX = 0; carryY = 0
    }

    /// Whole pixels to emit for a frame of `dt` seconds.
    public mutating func step(dt: Double) -> (x: Int, y: Int) {
        let factor = 1 - exp(-dt / timeConstant)
        return (advance(&pendingX, &carryX, factor), advance(&pendingY, &carryY, factor))
    }

    private func advance(_ pending: inout Double, _ carry: inout Double, _ factor: Double) -> Int {
        guard pending != 0 else { return 0 }
        var chunk = pending * factor
        if abs(pending) < 1.5 { chunk = pending }
        pending -= chunk
        carry += chunk
        var whole = carry.rounded(.towardZero)
        if pending == 0 {
            whole = carry.rounded()
            carry = 0
        } else {
            carry -= whole
        }
        return Int(whole)
    }
}
