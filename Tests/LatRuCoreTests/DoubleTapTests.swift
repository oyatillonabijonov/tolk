import XCTest
import LatRuCore

final class DoubleTapTests: XCTestCase {
    func testTriggersOnSecondReleaseAndCanToggleAgain() {
        var gesture = DoubleTap()
        for base in [0.0, 1.0] {
            XCTAssertFalse(gesture.receive(.press, at: base))
            XCTAssertFalse(gesture.receive(.release, at: base + 0.10))
            XCTAssertFalse(gesture.receive(.press, at: base + 0.25))
            XCTAssertTrue(gesture.receive(.release, at: base + 0.35))
        }
    }

    func testTwoDeliberateTapsStillSwitch() {
        var gesture = DoubleTap()
        XCTAssertFalse(gesture.receive(.press, at: 0))
        XCTAssertFalse(gesture.receive(.release, at: 0.27))
        XCTAssertFalse(gesture.receive(.press, at: 0.76))
        XCTAssertTrue(gesture.receive(.release, at: 1.02))
    }

    func testTypingOrAnotherModifierCancelsTheGesture() {
        var gesture = DoubleTap()
        XCTAssertFalse(gesture.receive(.press, at: 0.0))
        XCTAssertFalse(gesture.receive(.release, at: 0.1))
        XCTAssertFalse(gesture.receive(.press, at: 0.2))
        XCTAssertFalse(gesture.receive(.interrupt, at: 0.23))
        XCTAssertFalse(gesture.receive(.release, at: 0.3))
    }

    func testLongShiftHoldAndSlowTapsDoNotSwitch() {
        var gesture = DoubleTap()
        XCTAssertFalse(gesture.receive(.press, at: 0.0))
        XCTAssertFalse(gesture.receive(.release, at: 0.45))
        XCTAssertFalse(gesture.receive(.press, at: 0.55))
        XCTAssertFalse(gesture.receive(.release, at: 0.65))
        XCTAssertFalse(gesture.receive(.press, at: 1.3))
        XCTAssertFalse(gesture.receive(.release, at: 1.4))
    }
}
