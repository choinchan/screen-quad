import Foundation

/// 제목 줄이나 작업 표시줄을 테두리로 잘못 잡았을 때, 바깥쪽 검은 틀까지 네 변을 넓힌다.
/// 끝내 못 찾은 변은 조금 넉넉하게 남긴다(내용이 잘리는 것보다 책상이 조금 들어오는 편이 낫다).
/// 원래 앱의 실제 사진 테스트로 맞춘 값이다(그 사진은 이 저장소에 없다).
public enum EdgeRefiner {
    private static let n = 64
    private static let step = 0.004
    private static let inner = 5          // 안쪽으로 2%
    private static let slopes = (-5...5).map { Double($0) * 0.01 }
    private static let minShare = 0.72    // 변의 72% 이상에서 보이는 경계만
    private static let minGradient: Float = 7
    private static let dark: Float = 85

    private struct Line { var slope: Double; var offset: Double }
    private struct Best { var score: Float; var sign: Float; var pos: [Int]; var good: [Bool]; var inside: Float; var slope: Double }

    public static func refine(_ q: Quad, in p: LumaPlane) -> Quad {
        // 가로나 세로가 1픽셀 이하인 판에는 읽을 이웃이 없다
        guard p.width >= 2, p.height >= 2 else { return q }
        let W = Double(p.width - 1), H = Double(p.height - 1)
        let c = q.points.map { (Double($0.x) * W, Double($0.y) * H) }
        guard let m = Homography(c) else { return q }
        func len(_ i: Int) -> Double { hypot(c[(i + 1) % 4].0 - c[i].0, c[(i + 1) % 4].1 - c[i].1) }
        let wide = len(0) + len(2) >= len(1) + len(3)
        let t = (0..<n).map { 0.04 + 0.92 * (Double($0) + 0.5) / Double(n) }
        // 0 위, 1 오른쪽, 2 아래, 3 왼쪽
        let lines = (0..<4).map { side -> Line in
            let long = wide == (side % 2 == 0)
            return edge(p, m, side: side, t: t, reach: long ? 0.25 : 0.05, spare: long ? 0.05 : 0.02, W: W, H: H)
        }
        func cross(_ hv: (Double, Double), _ vh: (Double, Double)) -> CGPoint {
            let v = (hv.0 * vh.1 + hv.1) / (1 - hv.0 * vh.0)
            let (x, y) = m.map(vh.0 * v + vh.1, v)
            return CGPoint(x: min(1, max(0, x / W)), y: min(1, max(0, y / H)))
        }
        let top = (-lines[0].slope, -lines[0].offset), bottom = (lines[2].slope, 1 + lines[2].offset)
        let left = (-lines[3].slope, -lines[3].offset), right = (lines[1].slope, 1 + lines[1].offset)
        let r = Quad(tl: cross(top, left), tr: cross(top, right), br: cross(bottom, right), bl: cross(bottom, left))
        return r.isConvex && r.area >= q.area * 0.9 ? r : q
    }

    private static func edge(_ p: LumaPlane, _ m: Homography, side: Int, t: [Double], reach: Double, spare: Double, W: Double, H: Double) -> Line {
        let rows = inner + Int(reach / step) + 2
        var a = [Float](repeating: 0, count: rows * n)
        var inside = [Int](repeating: 0, count: rows)
        for j in 0..<rows {
            let d = Double(j - inner) * step
            for i in 0..<n {
                let (u, v): (Double, Double)
                switch side {
                case 0: (u, v) = (t[i], -d)
                case 1: (u, v) = (1 + d, t[i])
                case 2: (u, v) = (t[i], 1 + d)
                default: (u, v) = (-d, t[i])
                }
                let (x, y) = m.map(u, v)
                if x >= 0, y >= 0, x <= W, y <= H { inside[j] += 1 }
                let xi = Int(min(max(x, 0), W) + 0.5), yi = Int(min(max(y, 0), H) + 0.5)
                a[j * n + i] = Float(p.base[yi * p.rowBytes + xi])
            }
            // 변을 따라 세 칸 평균
            let row = Array(a[j * n..<(j + 1) * n])
            for i in 0..<n { a[j * n + i] = (row[max(i - 1, 0)] + row[i] + row[min(i + 1, n - 1)]) / 3 }
        }
        var g = [Float](repeating: 0, count: rows * n)
        for j in 2..<(rows - 2) {
            for i in 0..<n {
                g[j * n + i] = (a[(j + 1) * n + i] + a[(j + 2) * n + i] - a[(j - 1) * n + i] - a[(j - 2) * n + i]) / 2
            }
        }
        var best: Best?
        for j in 2..<(rows - 2) {
            if Double(inside[min(j + 2, rows - 1)]) < 0.95 * Double(n) { break }
            var here: Best?
            for s in slopes {
                let at = t.map { Int((Double(j) + s * ($0 - 0.5) / step).rounded()) }
                for sign in [Float(1), -1] {
                    var count = 0
                    var sum: Float = 0
                    var pos = [Int](repeating: 0, count: n)
                    var good = [Bool](repeating: false, count: n)
                    for i in 0..<n {
                        var top: Float = -.infinity
                        for e in -1...1 {
                            let k = at[i] + e
                            let v = k >= 0 && k < rows ? g[k * n + i] * sign : 0
                            if v > top { top = v; pos[i] = min(max(k, 0), rows - 1) }
                        }
                        if top > minGradient { count += 1; good[i] = true }
                        sum += min(top, 60)
                    }
                    let share = Double(count) / Double(n)
                    guard share >= minShare else { continue }
                    let score = Float(share) * sum / Float(n)
                    if score > (here?.score ?? -.infinity) {
                        let ins = (0..<n).map { a[max(pos[$0] - 4, 0) * n + $0] }.sorted()[n / 2]
                        here = Best(score: score, sign: sign, pos: pos, good: good, inside: ins, slope: s)
                    }
                }
            }
            guard let h = here else { continue }
            let bezel = h.sign > 0 && h.inside < dark
            if Double(j - inner) * step > 0.06, !bezel { continue }
            best = h   // 가장 바깥 것
        }
        guard let b = best else { return Line(slope: 0, offset: spare) }
        // 튀는 점을 빼고 직선으로 맞춘다.
        let pts = (0..<n).filter { b.good[$0] }.map { (t[$0], Double(b.pos[$0] - inner) * step) }
        let rest = pts.map { $0.1 - b.slope * ($0.0 - 0.5) }
        let med = rest.sorted()[rest.count / 2]
        let keep = zip(pts, rest).filter { abs($0.1 - med) <= 0.010 }.map(\.0)
        var line = Line(slope: 0, offset: med)
        if keep.count > 8 {
            let mx = keep.map(\.0).reduce(0, +) / Double(keep.count), my = keep.map(\.1).reduce(0, +) / Double(keep.count)
            let sxx = keep.reduce(0) { $0 + ($1.0 - mx) * ($1.0 - mx) }
            let sxy = keep.reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) }
            let k = sxx > 0 ? sxy / sxx : 0
            line = Line(slope: k, offset: my - k * mx)
        }
        if !(b.sign > 0 && b.inside < dark) { line.offset += spare }
        return line
    }
}
