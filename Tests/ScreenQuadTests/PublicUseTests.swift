import XCTest
import ScreenQuad   // @testable 없이: 패키지를 쓰는 앱과 같은 눈으로 본다

final class PublicUseTests: XCTestCase {
    /// README 의 예가 패키지 밖에서도 컴파일되는지
    func testReadmeExampleCompilesFromOutside() {
        var shutter = AutoShutter()
        shutter.markShot()
        let state = shutter.step(.init(following: true, rotationRate: 0.03, changePercent: 9))
        XCTAssertEqual(state, .settling)
        XCTAssertEqual(shutter.step(AutoShutter.Input()), .idle)
    }
}
