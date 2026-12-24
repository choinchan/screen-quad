import XCTest
@testable import ScreenQuad

final class QuadTests: XCTestCase {
    func testOrderingFromShuffledPoints() throws {
        let pts = [CGPoint(x: 0.9, y: 0.8), CGPoint(x: 0.1, y: 0.2), CGPoint(x: 0.1, y: 0.8), CGPoint(x: 0.9, y: 0.2)]
        let q = try XCTUnwrap(Quad(ordering: pts))
        XCTAssertEqual(q, quad(0.1, 0.2, 0.9, 0.8))
    }

    func testOrderingNeedsExactlyFourPoints() {
        XCTAssertNil(Quad(ordering: []))
        XCTAssertNil(Quad(ordering: [.zero, .zero, .zero]))
        XCTAssertNil(Quad(ordering: Array(repeating: .zero, count: 5)))
    }

    func testOrderingRotatedSlightly() throws {
        // 조금 돌아간 모니터도 왼쪽 위부터 시계 방향이어야 한다
        let pts = [CGPoint(x: 0.12, y: 0.15), CGPoint(x: 0.88, y: 0.2), CGPoint(x: 0.85, y: 0.85), CGPoint(x: 0.1, y: 0.8)]
        let q = try XCTUnwrap(Quad(ordering: pts.reversed()))
        XCTAssertEqual(q.points, pts)
    }

    func testAreaAndConvex() {
        XCTAssertEqual(Quad.full.area, 1, accuracy: 1e-12)
        XCTAssertTrue(Quad.full.isConvex)
        XCTAssertEqual(quad(0.2, 0.2, 0.2, 0.2).area, 0)
    }

    func testBowtieIsNotConvex() {
        // 위쪽 두 점이 바뀐 '나비 넥타이' 모양
        let bow = Quad(tl: CGPoint(x: 1, y: 0), tr: CGPoint(x: 0, y: 0), br: CGPoint(x: 1, y: 1), bl: CGPoint(x: 0, y: 1))
        XCTAssertFalse(bow.isConvex)
    }

    func testFlatQuadIsNotConvex() {
        // 네 점이 한 줄 위에 있다
        let flat = Quad(tl: CGPoint(x: 0, y: 0.5), tr: CGPoint(x: 0.3, y: 0.5), br: CGPoint(x: 0.6, y: 0.5), bl: CGPoint(x: 1, y: 0.5))
        XCTAssertFalse(flat.isConvex)
    }

    func testReversedQuadStillCoversInnerQuad() {
        // 같은 사각형을 시계 반대 방향으로 적었을 때도 '안에 있나' 판정은 같아야 한다
        let outer = quad(0.1, 0.1, 0.9, 0.9)
        let inner = quad(0.3, 0.3, 0.6, 0.6)
        let reversed = Quad(tl: outer.tl, tr: outer.bl, br: outer.br, bl: outer.tr)
        XCTAssertTrue(outer.covers(inner))
        XCTAssertTrue(reversed.covers(inner))
        XCTAssertFalse(reversed.covers(quad(0.05, 0.3, 0.6, 0.6)))
    }

    func testCoversRequiresAllCorners() {
        let outer = quad(0.1, 0.1, 0.9, 0.9)
        XCTAssertFalse(outer.covers(quad(0.05, 0.3, 0.6, 0.6)))
        XCTAssertTrue(outer.covers(outer))
    }

    func testSidesPickLongerOfOppositePairs() {
        let size = CGSize(width: 1000, height: 500)
        let s = quad(0, 0, 0.5, 0.5).sides(in: size)
        XCTAssertEqual(s.long, 500, accuracy: 1e-9)
        XCTAssertEqual(s.short, 250, accuracy: 1e-9)
        // 세로로 긴 모양도 긴 변이 long
        let tall = quad(0, 0, 0.2, 1).sides(in: size)
        XCTAssertEqual(tall.long, 500, accuracy: 1e-9)
        XCTAssertEqual(tall.short, 200, accuracy: 1e-9)
    }

    func testMaxShiftAndTouchesEdge() {
        XCTAssertEqual(quad(0.1, 0.1, 0.9, 0.9).maxShift(to: quad(0.1, 0.1, 0.9, 0.7)), 0.2, accuracy: 1e-12)
        XCTAssertTrue(quad(0.0, 0.1, 0.9, 0.9).touchesEdge())
        XCTAssertTrue(quad(0.1, 0.1, 0.999, 0.9).touchesEdge())
        XCTAssertFalse(quad(0.1, 0.1, 0.9, 0.9).touchesEdge())
    }

    func testExpandedStaysInsidePhoto() {
        let big = quad(0.02, 0.02, 0.98, 0.98).expanded(by: 0.5)
        for p in big.points {
            XCTAssertTrue((0...1).contains(p.x) && (0...1).contains(p.y))
        }
        let small = quad(0.2, 0.2, 0.8, 0.8).expanded(by: -0.5)
        XCTAssertEqual(small.area, 0.36 * 0.25, accuracy: 1e-9)
    }

    func testOrientationRoundTrip() {
        let p = CGPoint(x: 0.2, y: 0.7)
        for o in [PhotoOrientation.up, .right, .down, .left] {
            let back = Quad.toNative(Quad.toUpright(p, o), o)
            XCTAssertEqual(back.x, p.x, accuracy: 1e-12)
            XCTAssertEqual(back.y, p.y, accuracy: 1e-12)
        }
    }

    func testUprightKeepsClockwiseOrder() {
        let q = quad(0.1, 0.2, 0.5, 0.6)
        for o in [PhotoOrientation.up, .right, .down, .left] {
            let u = q.upright(o)
            XCTAssertEqual(u.area, q.area, accuracy: 1e-12)
            for (a, b) in zip(u.native(o).points, q.points) {
                XCTAssertEqual(a.x, b.x, accuracy: 1e-12, "방향 \(o)")
                XCTAssertEqual(a.y, b.y, accuracy: 1e-12, "방향 \(o)")
            }
        }
        // 오른쪽으로 돌려 저장된 사진: 원본 왼쪽 위 모서리는 눈으로 보면 오른쪽 위
        XCTAssertEqual(Quad.toUpright(CGPoint(x: 0, y: 0), .right), CGPoint(x: 1, y: 0))
    }

    func testExifValues() {
        XCTAssertEqual(PhotoOrientation(exif: 6), .right)
        XCTAssertEqual(PhotoOrientation(exif: 3), .down)
        XCTAssertEqual(PhotoOrientation(exif: 8), .left)
        XCTAssertEqual(PhotoOrientation(exif: 1), .up)
        XCTAssertEqual(PhotoOrientation(exif: 5), .up)   // 거울상은 위로 본다
        XCTAssertEqual(PhotoOrientation(exif: 99), .up)
    }

    func testHomographyMapsCorners() throws {
        let h = try XCTUnwrap(Homography([(10, 20), (110, 25), (105, 90), (8, 80)]))
        let c = h.map(0, 0), d = h.map(1, 1)
        XCTAssertEqual(c.0, 10, accuracy: 1e-9); XCTAssertEqual(c.1, 20, accuracy: 1e-9)
        XCTAssertEqual(d.0, 105, accuracy: 1e-9); XCTAssertEqual(d.1, 90, accuracy: 1e-9)
    }

    func testHomographyRejectsLineAndSliver() {
        XCTAssertNil(Homography([(0, 0), (10, 10), (20, 20), (30, 30)]))
        XCTAssertNil(Homography([(5, 5), (5, 5), (5, 5), (5, 5)]))
        // 거의 한 줄인 얇은 조각: 만들어진다면 결과가 유한해야 한다
        if let sliver = Homography([(0, 0), (100, 0), (100, 1e-7), (0, 1e-7)]) {
            let m = sliver.map(0.5, 0.5)
            XCTAssertTrue(m.0.isFinite && m.1.isFinite)
        }
    }
}
