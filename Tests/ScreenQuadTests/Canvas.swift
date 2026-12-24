import Foundation
@testable import ScreenQuad

/// 코드로 그리는 8비트 흑백 그림. 사진 파일은 쓰지 않는다.
struct Canvas {
    let width: Int
    let height: Int
    var pixels: [UInt8]

    init(width: Int, height: Int, fill: UInt8) {
        self.width = width
        self.height = height
        pixels = [UInt8](repeating: fill, count: width * height)
    }

    mutating func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ value: UInt8) {
        for y in max(y0, 0)..<min(y1, height) {
            for x in max(x0, 0)..<min(x1, width) { pixels[y * width + x] = value }
        }
    }

    /// 글자가 있는 화면 흉내: 8칸 크기 덩어리마다 정해진 순서로 밝기를 바꾼다.
    mutating func texture(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, seed: UInt32, low: Int = 30, high: Int = 220) {
        var state = seed
        for by in stride(from: y0, to: y1, by: 8) {
            for bx in stride(from: x0, to: x1, by: 8) {
                state = state &* 1664525 &+ 1013904223
                let level = low + Int((state >> 16) % UInt32(high - low))
                rect(bx, by, min(bx + 8, x1), min(by + 8, y1), UInt8(level))
            }
        }
    }

    func withPlane<T>(_ body: (LumaPlane) -> T) -> T {
        LumaPlane.with(pixels: pixels, width: width, height: height, body)
    }
}

func quad(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Quad {
    Quad(tl: CGPoint(x: x0, y: y0), tr: CGPoint(x: x1, y: y0), br: CGPoint(x: x1, y: y1), bl: CGPoint(x: x0, y: y1))
}
