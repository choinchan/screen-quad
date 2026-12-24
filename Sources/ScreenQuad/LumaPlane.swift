import Foundation

/// 영상 한 장의 밝기(Y) 판. 한 줄이 rowBytes 바이트인 8비트 흑백 픽셀을 가리킬 뿐 소유하지 않는다.
public struct LumaPlane {
    public var base: UnsafePointer<UInt8>
    public var width: Int
    public var height: Int
    public var rowBytes: Int

    public init(base: UnsafePointer<UInt8>, width: Int, height: Int, rowBytes: Int) {
        self.base = base
        self.width = width
        self.height = height
        self.rowBytes = rowBytes
    }

    /// 픽셀 배열을 잠깐 판으로 빌려준다(테스트나 CoreGraphics 없는 곳에서 쓴다).
    public static func with<T>(pixels: [UInt8], width: Int, height: Int, _ body: (LumaPlane) -> T) -> T {
        precondition(pixels.count >= width * height, "픽셀 수가 모자란다")
        return pixels.withUnsafeBufferPointer { buffer in
            body(LumaPlane(base: buffer.baseAddress ?? UnsafePointer(bitPattern: 1)!, width: width, height: height, rowBytes: width))
        }
    }
}

#if canImport(CoreGraphics) && canImport(Darwin)
import CoreGraphics

extension LumaPlane {
    /// 사진을 흑백으로 펴서 잠깐 빌려준다(애플 기기에서만 컴파일).
    public static func with<T>(_ c: CGImage, _ body: (LumaPlane) -> T) -> T? {
        let w = c.width, h = c.height
        var px = [UInt8](repeating: 0, count: w * h)
        let ok = px.withUnsafeMutableBytes { b -> Bool in
            guard let x = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            x.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        return px.withUnsafeBufferPointer { body(LumaPlane(base: $0.baseAddress!, width: w, height: h, rowBytes: w)) }
    }
}
#endif
