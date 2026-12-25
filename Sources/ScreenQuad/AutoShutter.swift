import Foundation

/// '이어 찍기'에서 다음 쪽을 언제 찍을지 정한다.
/// 누르기 전에는 절대 저절로 찍지 않는다. 폰을 내렸다 다시 들면 새 화면으로 본다.
public struct AutoShutter {
    public enum State: String {
        case idle, moving, settling, same, busy, fire
    }

    public struct Input {
        public var following = false         // 이어 찍는 중
        public var rotationRate: Double = 0  // 초당 라디안
        public var changePercent: Double?    // 바로 앞 순간과 달라진 칸
        public var focusing = false
        public var exposureError: Float = 0
        public var busy = false

        // 저절로 생기는 초기화는 패키지 안에서만 보인다. 밖에서도 만들 수 있게 직접 적는다.
        public init(following: Bool = false, rotationRate: Double = 0, changePercent: Double? = nil,
                    focusing: Bool = false, exposureError: Float = 0, busy: Bool = false) {
            self.following = following
            self.rotationRate = rotationRate
            self.changePercent = changePercent
            self.focusing = focusing
            self.exposureError = exposureError
            self.busy = busy
        }
    }

    public static let needStable = 3
    public static let still = 0.12           // 이보다 덜 돌면 멈춘 것
    public static let lowered = 0.8          // 이보다 크게 돌면 폰을 내린 것
    public static let changeLimit = 2.0

    public private(set) var changed = true
    /// 마지막 사진 뒤로 화면이 넘어갔나(흔들린 사진을 바꿔 찍을지 가르는 데 쓴다).
    public private(set) var turned = false
    private var stable = 0

    public init() {}

    public mutating func markShot() {
        changed = false
        turned = false
        stable = 0
    }

    /// 흔들렸거나 실패한 사진: 같은 화면을 다시 찍게 한다.
    public mutating func retry() { changed = true }

    public mutating func step(_ i: Input) -> State {
        if i.rotationRate > Self.lowered {
            changed = true
            turned = true
            stable = 0
            return .moving
        }
        let jump = (i.changePercent ?? 0) >= (i.rotationRate > 0.35 ? 6 : Self.changeLimit)
        if jump { changed = true; turned = true }
        guard i.following else { stable = 0; return .idle }
        if !changed { stable = 0; return .same }
        if i.rotationRate > Self.still { stable = 0; return .moving }
        if jump || i.focusing || abs(i.exposureError) > 0.35 { stable = 0; return .settling }
        if i.busy { return .busy }
        stable += 1
        return stable >= Self.needStable ? .fire : .settling
    }
}
