import Foundation

/// 0~1 정사각형 → 네 점.
public struct Homography {
    private let a, b, c, d, e, f, g, h: Double

    public init?(_ p: [(Double, Double)]) {
        let dx1 = p[1].0 - p[2].0, dx2 = p[3].0 - p[2].0, sx = p[0].0 - p[1].0 + p[2].0 - p[3].0
        let dy1 = p[1].1 - p[2].1, dy2 = p[3].1 - p[2].1, sy = p[0].1 - p[1].1 + p[2].1 - p[3].1
        let det = dx1 * dy2 - dx2 * dy1
        guard abs(det) > 1e-9 else { return nil }
        g = (sx * dy2 - dx2 * sy) / det
        h = (dx1 * sy - sx * dy1) / det
        a = p[1].0 - p[0].0 + g * p[1].0
        b = p[3].0 - p[0].0 + h * p[3].0
        c = p[0].0
        d = p[1].1 - p[0].1 + g * p[1].1
        e = p[3].1 - p[0].1 + h * p[3].1
        f = p[0].1
    }

    public func map(_ u: Double, _ v: Double) -> (Double, Double) {
        let w = g * u + h * v + 1
        return ((a * u + b * v + c) / w, (d * u + e * v + f) / w)
    }
}
