import XCTest
@testable import ClickFlowCore

final class RecognizerTests: XCTestCase {
    private func make(double: Bool = false, hold: Bool = false, drag: Bool = true) -> ButtonRecognizer {
        ButtonRecognizer(hasDoubleClick: double, hasHold: hold, hasDrag: drag, threshold: 8)
    }

    func testSimpleClick() {
        var r = make()
        XCTAssertEqual(r.down(), [])
        XCTAssertEqual(r.move(dx: 2, dy: 1), [])
        XCTAssertEqual(r.up(), [.click])
    }

    func testDragLocksAxisAndNeverClicks() {
        var r = make()
        _ = r.down()
        XCTAssertEqual(r.move(dx: -10, dy: 3), [.dragStart(.horizontal, dx: -10, dy: 3)])
        XCTAssertEqual(r.move(dx: -1, dy: 20), [.dragMove(dx: -1, dy: 20)])
        XCTAssertEqual(r.up(), [.dragEnd])
    }

    func testHoldSuppressesClick() {
        var r = make(hold: true)
        XCTAssertEqual(r.down(), [.startHoldTimer(token: 1)])
        XCTAssertEqual(r.holdTimerFired(token: 1), [.hold])
        XCTAssertEqual(r.up(), [])
    }

    func testStaleHoldTimerIsIgnored() {
        var r = make(hold: true)
        _ = r.down()
        _ = r.up()
        _ = r.down()
        XCTAssertEqual(r.holdTimerFired(token: 1), [])
    }

    func testDoubleClick() {
        var r = make(double: true)
        _ = r.down()
        XCTAssertEqual(r.up(), [.startDoubleClickTimer(token: 2)])
        _ = r.down()
        XCTAssertEqual(r.up(), [.doubleClick])
        XCTAssertEqual(r.doubleClickTimerFired(token: 2), [])
    }

    func testDelayedSingleClick() {
        var r = make(double: true)
        _ = r.down()
        _ = r.up()
        XCTAssertEqual(r.doubleClickTimerFired(token: 2), [.click])
    }

    func testWheelConsumesClick() {
        var r = make()
        _ = r.down()
        r.consume()
        XCTAssertEqual(r.up(), [])
    }
}

final class SmootherTests: XCTestCase {
    func testEmitsExactlyWhatWasAdded() {
        var s = ScrollSmoother()
        s.add(dx: 0, dy: 100)
        var total = 0
        for _ in 0..<600 { total += s.step(dt: 1.0 / 120).y }
        XCTAssertEqual(total, 100)
        XCTAssertTrue(s.isIdle)
    }

    func testReversalDropsGlide() {
        var s = ScrollSmoother()
        s.add(dx: 0, dy: 100)
        s.add(dx: 0, dy: -40)
        XCTAssertEqual(s.pendingY, -40)
    }
}

final class SettingsTests: XCTestCase {
    func testRoundTrip() throws {
        let data = try JSONEncoder().encode(Settings())
        XCTAssertEqual(try JSONDecoder().decode(Settings.self, from: data), Settings())
    }

    func testProfilesOverrideAndDisable() {
        var s = Settings()
        XCTAssertNil(s.config(forButton: 2, bundleID: nil), "untouched middle button passes through")
        XCTAssertEqual(s.config(forButton: 3, bundleID: "x")?.click.kind, .back)
        s.profiles = [AppProfile(bundleID: "game", name: "Game", disabled: true, buttons: [])]
        XCTAssertNil(s.config(forButton: 3, bundleID: "game"))
        s.enabled = false
        XCTAssertNil(s.config(forButton: 3, bundleID: "x"))
    }
}
