import Foundation

/// 볼 자리 안에서 밝은 쪽 0.5% 경계(0~255). 글자가 하얗게 날아가는지 본다.
public enum ScreenLight {
    public static func highlight(_ p: LumaPlane, in q: Quad) -> Int {
        guard p.width >= 2, p.height >= 2 else { return 128 }
        let W = Double(p.width - 1), H = Double(p.height - 1)
        guard let m = Homography(q.points.map { (Double($0.x) * W, Double($0.y) * H) }) else { return 128 }
        var hist = [Int](repeating: 0, count: 256)
        let nu = 256, nv = 144
        for j in 0..<nv {
            for i in 0..<nu {
                let (x, y) = m.map(0.04 + 0.92 * (Double(i) + 0.5) / Double(nu), 0.04 + 0.92 * (Double(j) + 0.5) / Double(nv))
                let xi = Int(min(max(x, 0), W) + 0.5), yi = Int(min(max(y, 0), H) + 0.5)
                hist[Int(p.base[yi * p.rowBytes + xi])] += 1
            }
        }
        var left = nu * nv / 200, hl = 255
        while hl > 0 {
            left -= hist[hl]
            if left <= 0 { break }
            hl -= 1
        }
        return hl
    }
}

/// 셔터는 고정, ISO만 움직여 모니터 글자가 하얗게 날아가지 않게 맞춘다.
public enum ScreenExposure {
    public static let target: Float = 222

    /// 다음 ISO와 지금 밝기 차이(단계, 0이면 맞음).
    public static func next(iso: Float, highlight: Int, minISO: Float, maxISO: Float) -> (iso: Float, error: Float) {
        let hl = Float(max(highlight, 6))
        var ratio = pow(target / hl, 2.2)
        if highlight >= 250 { ratio = min(ratio, 0.6) }
        ratio = min(max(ratio, 0.3), 3)
        let want = min(max(iso * ratio, minISO), maxISO)
        let err = log2(want / iso)
        if abs(err) < 0.15 { return (iso, err) }
        return (min(max(iso * pow(2, err * 0.6), minISO), maxISO), err)
    }
}

/// 찍는 동안 폰이 돈 만큼 글자가 몇 픽셀 번졌는지.
public enum ShakeBlur {
    public static func pixels(rotationRate: Double, exposure: Double, fieldOfViewDegrees: Double, longEdge: Double) -> Double {
        let f = longEdge / 2 / tan(fieldOfViewDegrees / 2 * .pi / 180)
        return abs(rotationRate) * exposure * f
    }
}
