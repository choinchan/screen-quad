import Foundation

/// 비교용으로 줄이고 살짝 흐린 흑백 한 장(1440x1080).
/// 원래 앱은 Accelerate(vImage)로 줄이고 흐렸지만, 이 패키지는 어디서나 돌도록 순수 Swift(칸 평균 줄이기 + 3x3 평균 흐리기)로 한다.
public final class GrayFrame {
    public static let width = 1440
    public static let height = 1080
    let px: UnsafeMutablePointer<UInt8>

    /// 이미 1440x1080 인 흑백 픽셀을 그대로 쓴다(개수가 맞지 않으면 nil).
    public init?(pixels: [UInt8]) {
        let n = Self.width * Self.height
        guard pixels.count == n else { return nil }
        px = .allocate(capacity: n)
        pixels.withUnsafeBufferPointer { px.update(from: $0.baseAddress!, count: n) }
    }

    /// 어떤 크기의 판이든 1440x1080 으로 줄이거나 늘린 뒤 3x3 평균으로 흐린다.
    public init?(_ p: LumaPlane) {
        let w = Self.width, h = Self.height
        guard p.width > 0, p.height > 0, p.rowBytes >= p.width else { return nil }
        px = .allocate(capacity: w * h)
        var mid = [UInt8](repeating: 0, count: w * h)
        // 보려는 칸이 덮는 원본 범위의 평균(줄일 때), 늘릴 때는 가장 가까운 칸
        for y in 0..<h {
            let y0 = y * p.height / h
            let y1 = max(y0 + 1, (y + 1) * p.height / h)
            for x in 0..<w {
                let x0 = x * p.width / w
                let x1 = max(x0 + 1, (x + 1) * p.width / w)
                var sum = 0
                for yy in y0..<min(y1, p.height) {
                    let row = p.base + yy * p.rowBytes
                    for xx in x0..<min(x1, p.width) { sum += Int(row[xx]) }
                }
                let count = (min(y1, p.height) - y0) * (min(x1, p.width) - x0)
                mid[y * w + x] = UInt8(sum / max(count, 1))
            }
        }
        for y in 0..<h {
            for x in 0..<w {
                var sum = 0
                for dy in -1...1 {
                    let yy = min(max(y + dy, 0), h - 1) * w
                    for dx in -1...1 { sum += Int(mid[yy + min(max(x + dx, 0), w - 1)]) }
                }
                px[y * w + x] = UInt8((sum + 4) / 9)
            }
        }
    }

    deinit { px.deallocate() }
}
