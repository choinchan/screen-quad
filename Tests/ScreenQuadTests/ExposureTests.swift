import XCTest
@testable import ScreenQuad

final class ExposureTests: XCTestCase {
    func testHighlightOfFlatPictures() {
        let white = Canvas(width: 400, height: 300, fill: 255)
        let dark = Canvas(width: 400, height: 300, fill: 0)
        let mid = Canvas(width: 400, height: 300, fill: 100)
        XCTAssertEqual(white.withPlane { ScreenLight.highlight($0, in: .full) }, 255)
        XCTAssertEqual(dark.withPlane { ScreenLight.highlight($0, in: .full) }, 0)
        XCTAssertEqual(mid.withPlane { ScreenLight.highlight($0, in: .full) }, 100)
    }

    func testHighlightIgnoresTinySpecklesButSeesWhiteText() {
        // 밝은 쪽 0.5% 경계라서 아주 작은 점은 무시하고 넓은 흰 영역은 잡는다
        var speck = Canvas(width: 400, height: 300, fill: 100)
        speck.rect(200, 150, 202, 152, 255)               // 4칸 = 0.003%
        XCTAssertEqual(speck.withPlane { ScreenLight.highlight($0, in: .full) }, 100)
        var white = Canvas(width: 400, height: 300, fill: 100)
        white.rect(100, 100, 200, 150, 255)               // 약 4%
        XCTAssertEqual(white.withPlane { ScreenLight.highlight($0, in: .full) }, 255)
    }

    func testHighlightWithBrokenQuadFallsBack() {
        let c = Canvas(width: 100, height: 100, fill: 77)
        XCTAssertEqual(c.withPlane { ScreenLight.highlight($0, in: quad(0.5, 0.5, 0.5, 0.5)) }, 128)
    }

    func testHighlightOnEmptyPlaneDoesNotCrash() {
        let c = Canvas(width: 0, height: 0, fill: 0)
        XCTAssertEqual(c.withPlane { ScreenLight.highlight($0, in: .full) }, 128)
    }

    func testBlownOutLowersISO() {
        let r = ScreenExposure.next(iso: 400, highlight: 255, minISO: 40, maxISO: 1600)
        XCTAssertLessThan(r.iso, 340)
        XCTAssertLessThan(r.error, 0)
    }

    func testRightExposureStays() {
        let r = ScreenExposure.next(iso: 200, highlight: 222, minISO: 40, maxISO: 1600)
        XCTAssertEqual(r.iso, 200)
    }

    func testDarkRaisesISOButStaysInRange() {
        XCTAssertGreaterThan(ScreenExposure.next(iso: 100, highlight: 120, minISO: 40, maxISO: 1600).iso, 150)
        XCTAssertLessThanOrEqual(ScreenExposure.next(iso: 1500, highlight: 0, minISO: 40, maxISO: 1600).iso, 1600)
        XCTAssertGreaterThanOrEqual(ScreenExposure.next(iso: 41, highlight: 255, minISO: 40, maxISO: 1600).iso, 40)
    }

    func testPurelyBlackPictureDoesNotProduceNaN() {
        // 완전히 어두운 그림(밝기 0)도 유한한 ISO 를 내야 한다
        let r = ScreenExposure.next(iso: 100, highlight: 0, minISO: 40, maxISO: 1600)
        XCTAssertTrue(r.iso.isFinite && r.error.isFinite)
        XCTAssertLessThanOrEqual(r.iso, 1600)
    }

    func testShakeBlurPixels() {
        let blur = ShakeBlur.pixels(rotationRate: 0.05, exposure: 1.0 / 120, fieldOfViewDegrees: 72, longEdge: 8064)
        XCTAssertGreaterThan(blur, 1.5)
        XCTAssertLessThan(blur, 3)
        XCTAssertEqual(ShakeBlur.pixels(rotationRate: -0.05, exposure: 1.0 / 120, fieldOfViewDegrees: 72, longEdge: 8064), blur, accuracy: 1e-12)
        XCTAssertEqual(ShakeBlur.pixels(rotationRate: 0, exposure: 1, fieldOfViewDegrees: 72, longEdge: 8064), 0)
    }
}
