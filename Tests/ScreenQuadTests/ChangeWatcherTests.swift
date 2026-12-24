import XCTest
@testable import ScreenQuad

final class ChangeWatcherTests: XCTestCase {
    private let w = GrayFrame.width, h = GrayFrame.height

    private func page(seed: UInt32, low: Int = 30, high: Int = 220) -> Canvas {
        var c = Canvas(width: w, height: h, fill: 128)
        c.texture(100, 80, 1340, 1000, seed: seed, low: low, high: high)
        return c
    }

    private func frame(_ c: Canvas) -> GrayFrame { GrayFrame(pixels: c.pixels)! }

    private let region = quad(0.08, 0.08, 0.92, 0.92)

    private func percent(_ a: Canvas, _ b: Canvas, offset: CGPoint = .zero) -> Double {
        ChangeWatcher.percent(from: frame(a), to: frame(b), region: region, offset: offset)
    }

    func testSameFrameIsZero() {
        let a = page(seed: 1)
        XCTAssertEqual(percent(a, a), 0, accuracy: 0.01)
    }

    func testDifferentPageIsBigChange() {
        XCTAssertGreaterThan(percent(page(seed: 1), page(seed: 2)), 20)
    }

    func testPartialChangeIsBetween() {
        let a = page(seed: 1)
        var b = a
        b.texture(100, 80, 1340, 400, seed: 99)          // 위쪽 약 1/3 만 다른 내용
        let v = percent(a, b)
        XCTAssertGreaterThan(v, 10)
        XCTAssertLessThan(v, 60)
    }

    func testBlankScreensAreNotChanged() {
        // 글자가 없는 판끼리는 변화로 보지 않는다
        let a = Canvas(width: w, height: h, fill: 0)
        let b = Canvas(width: w, height: h, fill: 255)
        XCTAssertEqual(percent(a, b), 0, accuracy: 0.01)
        XCTAssertEqual(percent(a, a), 0, accuracy: 0.01)
    }

    func testBrightnessChangeIsIgnored() {
        let a = page(seed: 3, low: 60, high: 200)
        for factor in [0.9, 0.8, 0.65] {
            var b = a
            b.pixels = b.pixels.map { UInt8(Double($0) * factor) }
            XCTAssertLessThan(percent(a, b), 2, "밝기 \(factor)배")
        }
    }

    func testBrightnessChangePlusShiftStillAligns() {
        let a = page(seed: 6, low: 60, high: 200)
        var b = Canvas(width: w, height: h, fill: 100)
        for y in 0..<(h - 3) {
            for x in 0..<(w - 5) { b.pixels[(y + 3) * w + x + 5] = UInt8(Double(a.pixels[y * w + x]) * 0.8) }
        }
        XCTAssertLessThan(percent(a, b, offset: CGPoint(x: 5, y: 3)), 3)
    }

    func testHandShakeShiftIsAbsorbed() {
        let a = page(seed: 5)
        // b 는 a 를 오른쪽으로 6칸, 아래로 4칸 옮긴 것(8칸 덩어리 무늬라 가장자리만 어긋난다)
        var b = Canvas(width: w, height: h, fill: 128)
        for y in 0..<(h - 4) {
            for x in 0..<(w - 6) { b.pixels[(y + 4) * w + x + 6] = a.pixels[y * w + x] }
        }
        XCTAssertLessThan(percent(a, b, offset: CGPoint(x: 6, y: 4)), 2)
        XCTAssertLessThan(percent(a, b, offset: .zero), 2)
    }

    func testBrokenRegionReturnsZero() {
        let a = page(seed: 1), b = page(seed: 2)
        XCTAssertEqual(ChangeWatcher.percent(from: frame(a), to: frame(b), region: quad(0.5, 0.5, 0.5, 0.5), offset: .zero), 0)
    }

    func testGrayFrameFromWrongSizeIsNil() {
        XCTAssertNil(GrayFrame(pixels: [1, 2, 3]))
        let empty = Canvas(width: 0, height: 0, fill: 0)
        XCTAssertNil(empty.withPlane { GrayFrame($0) })
    }

    func testGrayFrameFromLargerAndSmallerPlane() throws {
        for (pw, ph) in [(2880, 2160), (720, 540), (1441, 1081)] {
            let c = Canvas(width: pw, height: ph, fill: 100)
            let g = try XCTUnwrap(c.withPlane { GrayFrame($0) })
            XCTAssertEqual(g.px[0], 100)
            XCTAssertEqual(g.px[w * h - 1], 100)
            XCTAssertEqual(g.px[(h / 2) * w + w / 2], 100)
        }
    }

    func testGrayFrameBlursASharpEdge() throws {
        var c = Canvas(width: w, height: h, fill: 0)
        c.rect(w / 2, 0, w, h, 255)
        let g = try XCTUnwrap(c.withPlane { GrayFrame($0) })
        XCTAssertEqual(g.px[10 * w + 100], 0)
        XCTAssertEqual(g.px[10 * w + w - 100], 255)
        let edge = Int(g.px[10 * w + w / 2])
        XCTAssertTrue(edge > 0 && edge < 255)   // 3칸 평균으로 흐려진다
    }
}
