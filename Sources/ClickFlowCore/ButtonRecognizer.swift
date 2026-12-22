import Foundation

public enum DragAxis: Equatable { case horizontal, vertical }

public enum GestureOutput: Equatable {
    case click
    case doubleClick
    case hold
    case dragStart(DragAxis, dx: Double, dy: Double)
    case dragMove(dx: Double, dy: Double)
    case dragEnd
    case startHoldTimer(token: Int)
    case startDoubleClickTimer(token: Int)
}

/// Turns the raw down / move / up stream of one mouse button into gestures.
public struct ButtonRecognizer {
    private enum State: Equatable {
        case idle, pressed, dragging, finished, waitingSecond, secondPressed
    }

    public var hasDoubleClick: Bool
    public var hasHold: Bool
    public var hasDrag: Bool
    public var threshold: Double

    private var state = State.idle
    private var token = 0
    private var totalX = 0.0
    private var totalY = 0.0

    public init(hasDoubleClick: Bool, hasHold: Bool, hasDrag: Bool, threshold: Double) {
        self.hasDoubleClick = hasDoubleClick
        self.hasHold = hasHold
        self.hasDrag = hasDrag
        self.threshold = threshold
    }

    /// Released once and waiting to see whether a second click follows.
    public var isWaiting: Bool { state == .waitingSecond }

    public var isDown: Bool {
        state == .pressed || state == .dragging || state == .secondPressed || state == .finished
    }

    public mutating func down() -> [GestureOutput] {
        token += 1
        totalX = 0
        totalY = 0
        if state == .waitingSecond {
            state = .secondPressed
            return []
        }
        state = .pressed
        return hasHold ? [.startHoldTimer(token: token)] : []
    }

    public mutating func move(dx: Double, dy: Double) -> [GestureOutput] {
        switch state {
        case .dragging:
            return [.dragMove(dx: dx, dy: dy)]
        case .pressed, .secondPressed:
            guard hasDrag else { return [] }
            totalX += dx
            totalY += dy
            guard max(abs(totalX), abs(totalY)) >= threshold else { return [] }
            state = .dragging
            token += 1
            let axis: DragAxis = abs(totalX) >= abs(totalY) ? .horizontal : .vertical
            return [.dragStart(axis, dx: totalX, dy: totalY)]
        default:
            return []
        }
    }

    public mutating func up() -> [GestureOutput] {
        switch state {
        case .dragging:
            state = .idle
            return [.dragEnd]
        case .secondPressed:
            state = .idle
            return [.doubleClick]
        case .pressed:
            token += 1
            if hasDoubleClick {
                state = .waitingSecond
                return [.startDoubleClickTimer(token: token)]
            }
            state = .idle
            return [.click]
        default:
            state = .idle
            return []
        }
    }

    /// The wheel was used while the button was held: the release must not count as a click.
    public mutating func consume() {
        if state == .pressed || state == .secondPressed {
            state = .finished
            token += 1
        }
    }

    public mutating func holdTimerFired(token fired: Int) -> [GestureOutput] {
        guard fired == token, state == .pressed else { return [] }
        state = .finished
        return [.hold]
    }

    public mutating func doubleClickTimerFired(token fired: Int) -> [GestureOutput] {
        guard fired == token, state == .waitingSecond else { return [] }
        state = .idle
        return [.click]
    }
}
