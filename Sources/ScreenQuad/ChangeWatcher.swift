import Foundation

/// 바로 앞 순간과 견줘 모니터 내용이 바뀐 칸의 비율(%)을 잰다. 손떨림만큼 먼저 맞춘 뒤 비교한다.
/// 원래 앱의 실제 사진으로 본 값: 같은 화면 0~0.6%, 스크롤·다음 쪽·팝업 3~60%(그 사진은 이 저장소에 없다).
public enum ChangeWatcher {
    private static let cols = 64, rows = 36, sub = 3
    private static var nu: Int { cols * sub }
    private static var nv: Int { rows * sub }

    /// region: 볼 자리(0~1), offset: 앞 순간보다 모니터가 옮겨간 픽셀(1440x1080 기준, 어림값).
    public static func percent(from a: GrayFrame, to b: GrayFrame, region: Quad, offset: CGPoint) -> Double {
        let W = Double(GrayFrame.width - 1), H = Double(GrayFrame.height - 1)
        guard let m = Homography(region.points.map { (Double($0.x) * W, Double($0.y) * H) }) else { return 0 }
        let n = nu * nv
        var xs = [Float](repeating: 0, count: n), ys = xs, va = xs, vb = xs
        for j in 0..<nv {
            for i in 0..<nu {
                let (x, y) = m.map(0.03 + 0.94 * (Double(i) + 0.5) / Double(nu), 0.03 + 0.94 * (Double(j) + 0.5) / Double(nv))
                xs[j * nu + i] = Float(x)
                ys[j * nu + i] = Float(y)
            }
        }
        sample(a, xs, ys, 0, 0, 1, &va)

        // 밝기가 달라진 장면에서는 맞추는 점수가 모든 자리에서 같은 한계값(25)에 붙어 자리를 못 고르므로,
        // 전체 밝기 비율을 먼저 구해 그만큼 맞춘 뒤 겨눈다.
        sample(b, xs, ys, Float(offset.x), Float(offset.y), 1, &vb)
        let meanA = va.reduce(0, +), meanB = vb.reduce(0, +)
        let align: Float = meanB > 0 ? min(max(meanA / meanB, 0.6), 1.7) : 1

        var best = (cost: Float.infinity, dx: Float(offset.x), dy: Float(offset.y))
        for (step, range, skip) in [(Float(6), 2, 2), (3, 1, 2), (1.5, 1, 1), (0.7, 1, 1)] {
            let (cx, cy) = (best.dx, best.dy)
            if skip == 1 { best.cost = .infinity }
            for iy in -range...range {
                for ix in -range...range {
                    let dx = cx + Float(ix) * step, dy = cy + Float(iy) * step
                    let c = cost(b, va, xs, ys, dx, dy, skip, align)
                    if c < best.cost { best = (c, dx, dy) }
                }
            }
        }
        sample(b, xs, ys, best.dx, best.dy, 1, &vb)

        let ca = cells(va)
        var cb = cells(vb)
        // 밝기를 맞추는 중이면 전체 밝기 차이는 빼고 본다.
        var ab: Float = 0, bb: Float = 0
        for k in ca.indices { ab += ca[k] * cb[k]; bb += cb[k] * cb[k] }
        let gain = bb > 0 ? min(max(ab / bb, 0.6), 1.7) : 1
        for k in cb.indices { cb[k] *= gain }
        let sa = spread(ca), sb = spread(cb)
        var changed = 0
        for k in ca.indices {
            let s = max(sa[k], sb[k])
            if s > 2, abs(ca[k] - cb[k]) > s / 2 + 3 { changed += 1 }
        }
        return 100 * Double(changed) / Double(cols * rows)
    }

    @inline(__always)
    private static func read(_ p: UnsafePointer<UInt8>, _ x: Float, _ y: Float) -> Float {
        let w = GrayFrame.width, h = GrayFrame.height
        let cx = min(max(x, 0), Float(w - 2)), cy = min(max(y, 0), Float(h - 2))
        let xi = Int(cx), yi = Int(cy)
        let fx = cx - Float(xi), fy = cy - Float(yi)
        let q = p + yi * w + xi
        let t = Float(q[0]) * (1 - fx) + Float(q[1]) * fx
        let u = Float(q[w]) * (1 - fx) + Float(q[w + 1]) * fx
        return t * (1 - fy) + u * fy
    }

    private static func sample(_ f: GrayFrame, _ xs: [Float], _ ys: [Float], _ dx: Float, _ dy: Float, _ skip: Int, _ out: inout [Float]) {
        for k in stride(from: 0, to: xs.count, by: skip) { out[k] = read(f.px, xs[k] + dx, ys[k] + dy) }
    }

    private static func cost(_ f: GrayFrame, _ a: [Float], _ xs: [Float], _ ys: [Float], _ dx: Float, _ dy: Float, _ skip: Int, _ gain: Float) -> Float {
        var s: Float = 0
        var n = 0
        xs.withUnsafeBufferPointer { X in
            ys.withUnsafeBufferPointer { Y in
                a.withUnsafeBufferPointer { A in
                    for j in stride(from: 0, to: nv, by: skip) {
                        var k = j * nu
                        let end = k + nu
                        while k < end {
                            s += min(abs(read(f.px, X[k] + dx, Y[k] + dy) * gain - A[k]), 25)
                            n += 1
                            k += skip
                        }
                    }
                }
            }
        }
        return s / Float(max(n, 1))
    }

    private static func cells(_ v: [Float]) -> [Float] {
        var c = [Float](repeating: 0, count: cols * rows)
        for j in 0..<nv { for i in 0..<nu { c[(j / sub) * cols + i / sub] += v[j * nu + i] } }
        for k in c.indices { c[k] /= Float(sub * sub) }
        return c
    }

    /// 둘레 5x5 칸의 흩어짐(글자가 있는 자리인가).
    private static func spread(_ c: [Float]) -> [Float] {
        var out = [Float](repeating: 0, count: c.count)
        for y in 0..<rows {
            for x in 0..<cols {
                var s: Float = 0, s2: Float = 0
                for dy in -2...2 {
                    let yy = min(max(y + dy, 0), rows - 1) * cols
                    for dx in -2...2 {
                        let v = c[yy + min(max(x + dx, 0), cols - 1)]
                        s += v
                        s2 += v * v
                    }
                }
                out[y * cols + x] = max(s2 / 25 - (s / 25) * (s / 25), 0).squareRoot()
            }
        }
        return out
    }
}
