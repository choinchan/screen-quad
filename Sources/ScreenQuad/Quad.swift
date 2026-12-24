import Foundation

/// 사진이 저장된 방향(EXIF 방향 값 중 모니터 사진에 쓰는 네 가지). 거울상 값은 위(up)로 본다.
public enum PhotoOrientation: Int, Sendable {
    case up = 1, down = 3, right = 6, left = 8

    public init(exif value: Int) { self = PhotoOrientation(rawValue: value) ?? .up }
}

/// 네 모서리. 좌표는 0~1, 왼쪽 위가 (0,0). 기준은 센서 원본 방향(EXIF 회전 전).
public struct Quad: Equatable, Sendable {
    public var tl: CGPoint
    public var tr: CGPoint
    public var br: CGPoint
    public var bl: CGPoint

    public init(tl: CGPoint, tr: CGPoint, br: CGPoint, bl: CGPoint) {
        self.tl = tl; self.tr = tr; self.br = br; self.bl = bl
    }

    /// 순서가 섞인 네 점을 왼쪽 위부터 시계 방향으로 정리한다.
    public init?(ordering pts: [CGPoint]) {
        guard pts.count == 4 else { return nil }
        let cx = pts.map(\.x).reduce(0, +) / 4
        let cy = pts.map(\.y).reduce(0, +) / 4
        let s = pts.sorted { atan2($0.y - cy, $0.x - cx) < atan2($1.y - cy, $1.x - cx) }
        self.init(tl: s[0], tr: s[1], br: s[2], bl: s[3])
    }

    public static let full = Quad(tl: CGPoint(x: 0, y: 0), tr: CGPoint(x: 1, y: 0), br: CGPoint(x: 1, y: 1), bl: CGPoint(x: 0, y: 1))

    public var points: [CGPoint] { [tl, tr, br, bl] }
    public var center: CGPoint {
        CGPoint(x: points.map(\.x).reduce(0, +) / 4, y: points.map(\.y).reduce(0, +) / 4)
    }

    public var area: CGFloat {
        let p = points
        var s: CGFloat = 0
        for i in 0..<4 {
            let a = p[i], b = p[(i + 1) % 4]
            s += a.x * b.y - b.x * a.y
        }
        return abs(s) / 2
    }

    public var isConvex: Bool {
        let p = points
        var sign: CGFloat = 0
        for i in 0..<4 {
            let a = p[i], b = p[(i + 1) % 4], c = p[(i + 2) % 4]
            let z = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
            if z == 0 { return false }
            if sign == 0 { sign = z } else if sign * z < 0 { return false }
        }
        return true
    }

    /// 픽셀로 잰 긴 변과 짧은 변(마주 보는 두 변 중 긴 쪽).
    public func sides(in size: CGSize) -> (long: CGFloat, short: CGFloat) {
        func d(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
            hypot((a.x - b.x) * size.width, (a.y - b.y) * size.height)
        }
        let w = max(d(tl, tr), d(bl, br))
        let h = max(d(tl, bl), d(tr, br))
        return (max(w, h), min(w, h))
    }

    /// o 의 네 모서리가 모두 안에 있나.
    public func covers(_ o: Quad) -> Bool {
        let p = points
        // 모서리를 시계 방향으로 적었든 반대로 적었든 같은 답이 나오도록 방향 부호를 맞춘다
        var signed: CGFloat = 0
        for i in 0..<4 {
            let a = p[i], b = p[(i + 1) % 4]
            signed += a.x * b.y - b.x * a.y
        }
        let direction: CGFloat = signed < 0 ? -1 : 1
        for c in o.points {
            for i in 0..<4 {
                let a = p[i], b = p[(i + 1) % 4]
                let ex: CGFloat = b.x - a.x, ey: CGFloat = b.y - a.y
                let side: CGFloat = ex * (c.y - a.y) - ey * (c.x - a.x)
                if side * direction < 0 { return false }
            }
        }
        return true
    }

    public func maxShift(to o: Quad) -> CGFloat {
        zip(points, o.points).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 1
    }

    /// 모서리가 사진 끝에 닿았나(모니터가 잘렸나).
    public func touchesEdge(_ m: CGFloat = 0.004) -> Bool {
        points.contains { $0.x < m || $0.y < m || $0.x > 1 - m || $0.y > 1 - m }
    }

    public func expanded(by f: CGFloat) -> Quad {
        let c = center
        func e(_ p: CGPoint) -> CGPoint {
            CGPoint(x: min(1, max(0, c.x + (p.x - c.x) * (1 + f))), y: min(1, max(0, c.y + (p.y - c.y) * (1 + f))))
        }
        return Quad(tl: e(tl), tr: e(tr), br: e(br), bl: e(bl))
    }

    /// 센서 원본 좌표 → 눈으로 보는 방향 좌표.
    public static func toUpright(_ p: CGPoint, _ o: PhotoOrientation) -> CGPoint {
        switch o {
        case .right: return CGPoint(x: 1 - p.y, y: p.x)
        case .down: return CGPoint(x: 1 - p.x, y: 1 - p.y)
        case .left: return CGPoint(x: p.y, y: 1 - p.x)
        default: return p
        }
    }

    public static func toNative(_ p: CGPoint, _ o: PhotoOrientation) -> CGPoint {
        switch o {
        case .right: return CGPoint(x: p.y, y: 1 - p.x)
        case .down: return CGPoint(x: 1 - p.x, y: 1 - p.y)
        case .left: return CGPoint(x: 1 - p.y, y: p.x)
        default: return p
        }
    }

    public func upright(_ o: PhotoOrientation) -> Quad {
        Quad(ordering: points.map { Quad.toUpright($0, o) }) ?? self
    }

    public func native(_ o: PhotoOrientation) -> Quad {
        Quad(ordering: points.map { Quad.toNative($0, o) }) ?? self
    }
}

#if canImport(ImageIO)
import ImageIO

extension PhotoOrientation {
    /// 애플 이미지 방향 값에서(맥·아이폰에서만 컴파일되며 이 패키지의 리눅스 테스트에는 들어 있지 않다)
    public init(_ o: CGImagePropertyOrientation) { self.init(exif: Int(o.rawValue)) }
}
#endif
