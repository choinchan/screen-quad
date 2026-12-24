import XCTest
@testable import ScreenQuad

final class EdgeRefinerTests: XCTestCase {
    /// 책상(중간 회색) 위에 검은 테두리 틀이 있고 안쪽에 밝은 화면이 있다. 앞서 찾은 모서리가 화면 안쪽 글자 영역에 걸렸다고 본다.
    private func monitorScene() -> Canvas {
        var c = Canvas(width: 640, height: 480, fill: 120)
        c.rect(80, 60, 560, 420, 15)            // 검은 틀
        c.rect(100, 80, 540, 400, 215)          // 화면
        c.texture(120, 100, 520, 380, seed: 7, low: 150, high: 230)
        return c
    }

    func testExpandsToTheDarkFrame() {
        let scene = monitorScene()
        let inner = quad(100.0 / 640, 80.0 / 480, 540.0 / 640, 400.0 / 480)
        let refined = scene.withPlane { EdgeRefiner.refine(inner, in: $0) }
        // 화면은 그대로 들어 있고, 바깥 틀 가장자리(80,60 ~ 560,420) 근처까지 넓어졌다
        XCTAssertTrue(refined.covers(inner.expanded(by: -0.01)))
        XCTAssertGreaterThan(refined.area, inner.area)
        let frame = quad(80.0 / 640, 60.0 / 480, 560.0 / 640, 420.0 / 480)
        XCTAssertLessThanOrEqual(refined.area, frame.area * 1.08)
        XCTAssertTrue(refined.isConvex)
    }

    func testUniformPictureKeepsQuad() {
        let c = Canvas(width: 320, height: 240, fill: 128)
        let q = quad(0.2, 0.2, 0.8, 0.8)
        let refined = c.withPlane { EdgeRefiner.refine(q, in: $0) }
        // 경계가 보이지 않으면 조금 넉넉하게만 남기고 줄어들지는 않는다
        XCTAssertGreaterThanOrEqual(refined.area, q.area * 0.9)
        XCTAssertLessThanOrEqual(refined.area, q.area * 1.5)
    }

    func testAllDarkPictureDoesNotBreak() {
        let c = Canvas(width: 320, height: 240, fill: 0)
        let q = quad(0.1, 0.1, 0.9, 0.9)
        let refined = c.withPlane { EdgeRefiner.refine(q, in: $0) }
        XCTAssertTrue(refined.points.allSatisfy { $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y) })
        XCTAssertGreaterThanOrEqual(refined.area, q.area * 0.9)
    }

    func testDegenerateQuadIsReturnedAsIs() {
        let c = Canvas(width: 320, height: 240, fill: 90)
        let line = Quad(tl: CGPoint(x: 0.1, y: 0.5), tr: CGPoint(x: 0.4, y: 0.5), br: CGPoint(x: 0.7, y: 0.5), bl: CGPoint(x: 0.9, y: 0.5))
        XCTAssertEqual(c.withPlane { EdgeRefiner.refine(line, in: $0) }, line)
        let dot = quad(0.5, 0.5, 0.5, 0.5)
        XCTAssertEqual(c.withPlane { EdgeRefiner.refine(dot, in: $0) }, dot)
    }

    func testQuadTouchingPhotoEdgeStaysInsidePhoto() {
        let scene = monitorScene()
        let q = quad(0, 0, 1, 1)
        let refined = scene.withPlane { EdgeRefiner.refine(q, in: $0) }
        XCTAssertTrue(refined.points.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
    }

    func testTinyAndEmptyPlanesDoNotCrash() {
        let q = quad(0.1, 0.1, 0.9, 0.9)
        for (w, h) in [(0, 0), (1, 1), (2, 2), (3, 200), (200, 3)] {
            let c = Canvas(width: w, height: h, fill: 50)
            let r = c.withPlane { EdgeRefiner.refine(q, in: $0) }
            XCTAssertTrue(r.points.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "\(w)x\(h)")
        }
    }

    func testRefinedEdgeFollowsATiltedFrame() {
        // 틀이 조금 기울어 있어도 네 변이 모두 틀 바깥으로 벗어나지 않는다
        var c = Canvas(width: 640, height: 480, fill: 120)
        for y in 60..<420 {
            let shift = (y - 60) / 45                       // 8칸 정도 기울기
            c.rect(80 + shift, y, 560 + shift, y + 1, 15)
            c.rect(100 + shift, y, 540 + shift, y + 1, 215)
        }
        let inner = quad(106.0 / 640, 85.0 / 480, 546.0 / 640, 400.0 / 480)
        let refined = c.withPlane { EdgeRefiner.refine(inner, in: $0) }
        XCTAssertGreaterThanOrEqual(refined.area, inner.area * 0.9)
        XCTAssertLessThanOrEqual(refined.area, quad(70.0 / 640, 50.0 / 480, 580.0 / 640, 430.0 / 480).area)
    }
}
