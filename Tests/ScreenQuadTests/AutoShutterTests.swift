import XCTest
@testable import ScreenQuad

final class AutoShutterTests: XCTestCase {
    private struct Run {
        var shutter = AutoShutter()
        var fired = 0
        var last = AutoShutter.State.idle

        mutating func steps(_ n: Int, following: Bool, rate: Double = 0.03, change: Double? = 0.1, focusing: Bool = false, busy: Bool = false) {
            for _ in 0..<n {
                last = shutter.step(.init(following: following, rotationRate: rate, changePercent: change, focusing: focusing, busy: busy))
                if last == .fire { fired += 1; shutter.markShot() }
            }
        }
    }

    func testNeverFiresBeforeFollowing() {
        var r = Run()
        r.steps(40, following: false)
        r.steps(2, following: false, change: 20)
        r.steps(40, following: false)
        XCTAssertEqual(r.fired, 0)
        XCTAssertEqual(r.last, .idle)
    }

    func testSameScreenIsNotShot() {
        var r = Run()
        r.shutter.markShot()
        r.steps(40, following: true)
        XCTAssertEqual(r.fired, 0)
        XCTAssertEqual(r.last, .same)
    }

    func testFiresOnceAfterPageTurnAndSettle() {
        var r = Run()
        r.shutter.markShot()
        r.steps(4, following: true, change: 9)
        XCTAssertEqual(r.fired, 0)
        r.steps(10, following: true)
        XCTAssertEqual(r.fired, 1)
    }

    func testShakingBlocksShooting() {
        var r = Run()
        r.shutter.markShot()
        r.steps(1, following: true, change: 9)
        r.steps(30, following: true, rate: 0.5)
        XCTAssertEqual(r.fired, 0)
        XCTAssertEqual(r.last, .moving)
    }

    func testLoweringThePhoneCountsAsNewScreen() {
        var r = Run()
        r.shutter.markShot()
        r.steps(3, following: true, rate: 1.5)
        XCTAssertTrue(r.shutter.turned)
        r.steps(20, following: true)
        XCTAssertEqual(r.fired, 1)
    }

    func testRetryShootsSameScreenAgain() {
        var r = Run()
        r.shutter.markShot()
        r.steps(4, following: true, change: 9)
        r.steps(10, following: true)
        XCTAssertEqual(r.fired, 1)
        r.shutter.retry()
        r.steps(10, following: true)
        XCTAssertEqual(r.fired, 2)
        XCTAssertFalse(r.shutter.turned)
    }

    func testFocusingAndExposureBlock() {
        var r = Run()
        r.shutter.markShot()
        r.steps(2, following: true, change: 9)
        r.steps(10, following: true, focusing: true)
        XCTAssertEqual(r.fired, 0)
        var s = AutoShutter()
        s.markShot()
        _ = s.step(.init(following: true, rotationRate: 0.03, changePercent: 9))
        var result = AutoShutter.State.idle
        for _ in 0..<10 { result = s.step(.init(following: true, rotationRate: 0.03, changePercent: 0.1, exposureError: 0.6)) }
        XCTAssertEqual(result, .settling)
    }

    func testBusyHoldsTheShot() {
        var r = Run()
        r.shutter.markShot()
        r.steps(2, following: true, change: 9)
        r.steps(10, following: true, busy: true)
        XCTAssertEqual(r.fired, 0)
    }

    func testNilChangeCountsAsNoChange() {
        var r = Run()
        r.shutter.markShot()
        r.steps(10, following: true, change: nil)
        XCTAssertEqual(r.fired, 0)
    }
}
