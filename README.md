# zlcam-ios

找事 App 组件库 · [github.com/unthetc/zlcam-ios](https://github.com/unthetc/zlcam-ios)

Download 找事: [website](https://quzhaoshi.com/) · [App Store](https://apps.apple.com/cn/app/%E6%89%BE%E4%BA%8B/id1619284612)

Swift watermark camera: live preview, draggable card, four code-drawn skins, optional geometric logo, and Open-Meteo weather. Standalone Swift Package plus a runnable sample.

- **Preview**: full-screen portrait camera. The capture session starts when the preview is ready and rebinds only when the user flips cameras.
- **Card**: default anchor is centered (`0.5, 0.5`). Dragging commits on finger-up. Changing skin recenters. Width follows the text, capped at 80% of the placeable area (cinema bar about 96%).
- **Bake**: upright full-resolution JPEG, then CoreGraphics. The preview is not screenshotted.
- **Skins**: `style_a` classic card, `style_film` time-left / weather-right bar, `style_stamp` double red ring plus `xx.xxxxx°N  xx.xxxxx°E`, `style_badge` clock | details. Unknown ids fall back to classic. Only the stamp prints coordinates.
- **Out of scope**: custom uploaded logos, altitude, video watermarks, host navigation.

License: [Apache-2.0](LICENSE) · [NOTICE](NOTICE)

## Integration

```swift
.package(url: "https://github.com/unthetc/zlcam-ios.git", exact: "0.1.0")
```

## Layout

| Path | Role |
|------|------|
| `Package.swift`, `Sources/ZLWatermarkCamera` | Library (module `ZLWatermarkCamera`, iOS 14+) |
| `Sources/ZLWatermarkCamera/API` | `LocationLinePort`, `WeatherLinePort`, callbacks |
| `Sources/ZLWatermarkCamera/Model` | `WatermarkMeta`, skin ids |
| `Sources/ZLWatermarkCamera/Data` | Per-owner preferences, Open-Meteo |
| `Sources/ZLWatermarkCamera/Bake` | Upright decode, four skins, album save |
| `Sources/ZLWatermarkCamera/UI` | SwiftUI screen, controller, camera session |
| `Tests/ZLWatermarkCameraTests` | Metadata / skin id tests |
| `Sample` | Runnable app, `CLGeocoder` location, toast callbacks |

## Public API

```swift
import ZLWatermarkCamera

ZlWatermarkCameraScreen(
    ownerKey: userId,
    locationPort: myLocationPort, // nil omits place and weather
    callbacks: WatermarkCameraCallbacks(
        onSendChat: { path in /* host uploads and forwards */ },
        onPublish: { path in /* host opens its composer */ },
        onSavedToAlbum: { /* optional host toast */ },
        onSaveAlbumFailed: { },
        onBakeFailed: { }
    ),
    onBack: { /* host dismisses */ },
    showPublishAction: true
)
```

Weather defaults to Open-Meteo inside the controller. Pass `weatherPort` to replace it. The view does not call the network itself. There is no separate weather toggle: turning location off clears the weather line.

The host owns location. Return a street-level line plus WGS84, or `nil` on timeout. The sample uses `CLGeocoder` and drops country-only or very short lines.

Add these keys to the host `Info.plist` (localize them with `InfoPlist.strings` if you ship more than one language):

- `NSCameraUsageDescription`
- `NSLocationWhenInUseUsageDescription`
- `NSPhotoLibraryAddUsageDescription`

Keep the interface portrait.

## Sample

Open `Sample/ZLWatermarkCameraSample.xcodeproj` and run the **ZLWatermarkCameraSample** scheme on a simulator or device.

The sample **does not** use a local Swift package reference. XcodeGen embeds `../Sources/ZLWatermarkCamera` as a normal framework target so Xcode.app never hits **Missing package product** (a known XcodeGen gap on local SPM). Host apps still add this repo via `Package.swift`.

`Sample/project.yml` can regenerate the committed project:

```bash
cd Sample
xcodegen generate
```

Callbacks in the sample only toast the baked file path. Nothing is uploaded.

## Build

```bash
cd zlcam-ios
xcodebuild -scheme ZLWatermarkCamera -destination 'generic/platform=iOS Simulator' build

cd Sample
xcodebuild -project ZLWatermarkCameraSample.xcodeproj -scheme ZLWatermarkCameraSample \
  -destination 'generic/platform=iOS Simulator' build
```
