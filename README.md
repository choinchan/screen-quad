# screen-quad

A small Swift package for photos of a monitor: it orders and refines the four corners of the screen, and computes things a camera app needs while shooting, namely exposure steps, shake blur, "has the screen changed" percentage and an auto-shutter state machine. It is pure Swift on Foundation, so the tests run on Linux too.

모니터를 찍는 카메라 앱에서 화면과 상관없이 계산만 하는 부분을 떼어 낸 Swift 패키지입니다. 사진에서 찾은 모니터 네 모서리를 정리하고 바깥 틀까지 다듬는 일, 밝기(ISO) 맞추기, 폰이 흔들려 글자가 몇 픽셀 번지는지 어림하기, 바로 앞 순간과 비교해 화면 내용이 몇 % 바뀌었는지 재기, 이어 찍기에서 셔터 시점 정하기를 합니다. AI 코딩 도구(Claude, Codex)와 함께 만들었습니다.

## 들어 있는 것

| 파일 | 하는 일 |
|---|---|
| `Quad.swift` | 네 모서리(좌표 0~1). 순서 정리, 넓이, 볼록 여부, 변 길이, 서로 안에 드는지, 사진 방향(EXIF) 바꾸기 |
| `EdgeRefiner.swift`, `Homography.swift` | 제목 줄이나 작업 표시줄에 걸린 모서리를 바깥 검은 틀까지 넓힘 |
| `ScreenExposure.swift` | 밝은 쪽 0.5% 경계 재기, 글자가 하얗게 날아가지 않게 다음 ISO 정하기, 손떨림 번짐 어림 |
| `ChangeWatcher.swift`, `GrayFrame.swift` | 손떨림만큼 먼저 맞춘 뒤 바뀐 칸의 비율(%) 재기 |
| `AutoShutter.swift` | 이어 찍기에서 "지금 찍을까"를 정하는 작은 상태 기계 |

## 입력과 결과 예

- 순서가 섞인 네 점 → 왼쪽 위부터 시계 방향으로 정리한 `Quad`.
- 화면 안쪽 글자 영역에 걸린 `Quad`와 흑백 사진 → 바깥 틀 가장자리 근처까지 넓힌 `Quad`(경계가 안 보이면 조금 넉넉하게 남기고, 줄어들거나 볼록하지 않게 되면 원래 값을 돌려줌).
- ISO 400인데 밝기 경계가 255(하얗게 날아감) → 더 낮은 ISO.
- 같은 화면 두 장 → 0%, 다른 쪽을 넘긴 화면 → 20% 넘게. 전체 밝기가 0.65~0.9배 달라져도 같은 화면으로 봅니다.

## 쓰는 예

```swift
import ScreenQuad

var shutter = AutoShutter()
shutter.markShot()
let state = shutter.step(.init(following: true, rotationRate: 0.03, changePercent: 9))   // .moving 이나 .settling …

LumaPlane.with(pixels: gray, width: 640, height: 480) { plane in
    let refined = EdgeRefiner.refine(found, in: plane)
}
```

`LumaPlane`은 8비트 흑백 픽셀을 가리키는 값입니다. 애플 기기에서는 `CGImage`에서 바로 만드는 `LumaPlane.with(_:_:)`도 컴파일되도록 해 두었으나(`#if canImport(CoreGraphics)`), 그 부분은 아직 맥에서 돌려 보지 않았습니다. 마찬가지로 `PhotoOrientation(_: CGImagePropertyOrientation)`도 맥에서 확인하지 못했습니다.

## 못 하는 것

- 사진에서 모니터를 찾는 일은 하지 않습니다. 원래 앱에서는 CoreML 모델과 화면 코드가 맡았고, 모델과 사진은 출처와 찍힌 내용을 확인하기 전이라 이 저장소에 넣지 않았습니다. 자르기(Cropper)도 CoreImage에 기대서 넣지 않았습니다.
- `GrayFrame`은 원래 앱에서 Accelerate(vImage)로 줄이고 흐렸지만, 여기서는 순수 Swift(칸 평균 줄이기, 3x3 평균 흐리기)로 다시 썼습니다. 그래서 원래 앱과 수치가 조금 다를 수 있습니다. 같은지 비교하지 않았습니다.
- 임곗값(밝기 목표 222, 변화 한계 2% 등)은 원래 앱의 실제 사진으로 맞춘 값입니다. 그 사진은 이 저장소에 없고, 여기 테스트는 코드로 그린 그림에서만 확인했습니다. 실제 모니터 사진에서도 맞는지는 이 저장소만으로는 알 수 없습니다.
- 맥·아이폰 실제 장치에서의 동작과 속도는 확인하지 않았습니다.

## 테스트

```
swift test
```

XCTest 52개입니다. 리눅스(swift:6.0 도커 이미지, 네트워크 없음)에서 52개 모두 통과했습니다. 맥에서는 아직 돌려 보지 않았습니다. `.github/workflows/ci.yml`이 macOS와 Ubuntu에서 같은 테스트를 돌리도록 해 두었습니다. 테스트 그림은 모두 코드로 그린 사각형과 무늬입니다.

테스트가 다루는 것: 뒤집힌(시계 반대 방향) 사각형, 나비 넥타이 꼴과 한 줄로 납작한 사각형, 한 점으로 모인 사각형, 거의 한 줄인 얇은 변환, 완전히 어두운 그림과 아주 작은(0x0 포함) 그림, 사진 끝에 닿은 모서리, 기울어진 틀, 손떨림과 밝기 변화, 글자 없는 화면끼리 비교.

테스트로 찾아 고친 것:

1. `Quad.covers`가 시계 반대 방향으로 적은 사각형에서는 안에 있어도 "아니오"를 돌려주던 것을 방향과 상관없이 맞게 고쳤습니다.
2. 가로나 세로가 0인 흑백 판을 `ScreenLight.highlight`에 주면 판 밖 메모리를 읽던 것(값 120을 돌려줌)을 128을 돌려주도록 막았습니다. `EdgeRefiner.refine`에도 같은 막이를 넣었습니다.
3. `ChangeWatcher.percent`가 전체 밝기가 0.8배쯤 달라진 같은 화면을 51.8%나 바뀐 것으로 잰 것을, 맞추는 점수를 밝기 비율로 먼저 보정해 2% 미만으로 고쳤습니다. 원인은 맞추는 점수가 모든 자리에서 같은 한계값(25)에 붙어 자리를 고르지 못한 것으로 보이며(추정), 보정 뒤 테스트가 통과했습니다.

## 라이선스

MIT. 자세한 내용은 [LICENSE](LICENSE).
