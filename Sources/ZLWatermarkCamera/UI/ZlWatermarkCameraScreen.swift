import AVFoundation
import SwiftUI
import UIKit

/// 库内强调色。
enum ZLWmColor {
    static let accent = Color(red: 61 / 255, green: 126 / 255, blue: 1)
}

/// 安全区高度。
enum ZLWmSafeArea {
    /// 顶部安全区。
    static func top(_ geometry: EdgeInsets) -> CGFloat {
        max(geometry.top, windowInsets().top)
    }

    /// 底部安全区。
    static func bottom(_ geometry: EdgeInsets) -> CGFloat {
        max(geometry.bottom, windowInsets().bottom)
    }

    /// 底部安全区。
    static func windowBottom() -> CGFloat {
        windowInsets().bottom
    }

    /// 读 keyWindow 安全区。
    private static func windowInsets() -> UIEdgeInsets {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap(\.windows)
        let raw = windows.first(where: \.isKeyWindow)?.safeAreaInsets
            ?? windows.first?.safeAreaInsets
            ?? .zero
        return UIEdgeInsets(
            top: max(raw.top, 47),
            left: raw.left,
            bottom: max(raw.bottom, 21),
            right: raw.right
        )
    }
}

/// 底栏实测高度。
struct ChromeHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    /// 取较大的高度。
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// 输入条避开键盘。
final class KeyboardInset: ObservableObject {
    @Published var height: CGFloat = 0
    private var token: NSObjectProtocol?

    /// 监听键盘帧变化。
    init() {
        token = NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillChangeFrameNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            self?.apply(note)
        }
    }

    /// 移除监听。
    deinit {
        if let token {
            NotificationCenter.default.removeObserver(token)
        }
    }

    /// 记录键盘避让。
    private func apply(_ note: Notification) {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let screen = UIScreen.main.bounds
        let overlap = screen.intersection(frame)
        height = frame.minY < screen.maxY ? max(overlap.height, 0) : 0
    }
}

/// 全屏水印相机。
public struct ZlWatermarkCameraScreen: View {
    @StateObject private var model: ZlWatermarkCameraController
    @State private var chromeHeight: CGFloat = 0
    private let onBack: () -> Void
    private let showPublishAction: Bool
    private let requestLocationPermission: (() -> Void)?
    private let locationGrantTick: Int

    /// 创建相机界面。
    public init(
        ownerKey: String,
        locationPort: LocationLinePort?,
        callbacks: WatermarkCameraCallbacks,
        onBack: @escaping () -> Void,
        showPublishAction: Bool = true,
        requestLocationPermission: (() -> Void)? = nil,
        locationGrantTick: Int = 0,
        weatherPort: WeatherLinePort? = nil
    ) {
        _model = StateObject(
            wrappedValue: ZlWatermarkCameraController(
                ownerKey: ownerKey,
                locationPort: locationPort,
                weatherPort: weatherPort,
                callbacks: callbacks
            )
        )
        self.onBack = onBack
        self.showPublishAction = showPublishAction
        self.requestLocationPermission = requestLocationPermission
        self.locationGrantTick = locationGrantTick
    }

    /// 取景、结果、文案编辑与权限提示。
    public var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black
                phaseContent(insets: proxy.safeAreaInsets)
                if model.state.baking {
                    Color.black.opacity(0.4)
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                }
                if let banner = model.state.banner {
                    bannerLabel(banner)
                }
                if model.state.showCustomEditor {
                    CustomEditor(model: model)
                }
            }
        }
        .ignoresSafeArea()
        .onAppear(perform: requestCameraAccess)
        .onChange(of: locationGrantTick) { tick in
            if tick > 0 {
                model.setLocationEnabled(true)
            }
        }
    }

    /// 按权限与阶段切换主界面。
    @ViewBuilder
    private func phaseContent(insets: EdgeInsets) -> some View {
        if !model.state.cameraPermissionResolved {
            Color.black
        } else if !model.state.cameraGranted {
            DeniedPane(onBack: onBack, insets: insets)
        } else if model.state.phase == .capture {
            CapturePane(
                model: model,
                insets: insets,
                chromeHeight: chromeHeight,
                locationHint: locationHint(),
                onBack: onBack,
                onToggleLocation: toggleLocation,
                onChromeHeight: { chromeHeight = $0 }
            )
        } else {
            ResultPane(
                model: model,
                insets: insets,
                showPublish: showPublishAction,
                onBack: onBack
            )
        }
    }

    /// 请求相机权限。
    private func requestCameraAccess() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            model.setCameraPermission(granted: true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    model.setCameraPermission(granted: granted)
                }
            }
        default:
            model.setCameraPermission(granted: false)
        }
    }

    /// 开关地点。
    private func toggleLocation() {
        let unavailable = model.state.locationEnabled &&
            !model.state.locating &&
            (model.state.locationLine ?? "").isEmpty
        if model.state.locationEnabled && !unavailable {
            model.setLocationEnabled(false)
        } else if let request = requestLocationPermission {
            request()
        } else {
            model.setLocationEnabled(true)
        }
    }

    /// 地点预览占位。
    private func locationHint() -> String? {
        guard model.state.locationEnabled, (model.state.locationLine ?? "").isEmpty else { return nil }
        return model.state.locating ? ZLWmStrings.locating : ZLWmStrings.locationUnavailable
    }

    /// 底部短暂提示。
    private func bannerLabel(_ text: String) -> some View {
        VStack {
            Spacer()
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.black.opacity(0.72))
                .cornerRadius(8)
                .padding(.bottom, 48 + ZLWmSafeArea.windowBottom())
        }
    }
}

/// 无相机权限时的说明。
private struct DeniedPane: View {
    let onBack: () -> Void
    let insets: EdgeInsets

    /// 权限说明与设置入口。
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                backButton(onBack)
                Spacer()
            }
            Spacer()
            Text(ZLWmStrings.needCamera)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Button(action: openSettings) {
                Text(ZLWmStrings.goSettings)
                    .foregroundColor(.white)
            }
            Button(action: onBack) {
                Text(ZLWmStrings.cancel)
                    .foregroundColor(.white)
            }
            Spacer()
        }
        .padding(.top, ZLWmSafeArea.top(insets))
        .padding(.horizontal, 24)
    }

    /// 打开系统设置。
    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

/// 取景页：预览、水印卡与底栏。
private struct CapturePane: View {
    @ObservedObject var model: ZlWatermarkCameraController
    let insets: EdgeInsets
    let chromeHeight: CGFloat
    let locationHint: String?
    let onBack: () -> Void
    let onToggleLocation: () -> Void
    let onChromeHeight: (CGFloat) -> Void

    /// 取景层布局。
    var body: some View {
        ZStack(alignment: .bottom) {
            CameraPreview(front: model.state.useFrontCamera, session: model.camera)
            VStack(spacing: 0) {
                topBar(insets: insets, onBack: onBack, trailing: Color.clear.frame(width: 44, height: 44))
                DraggableWatermark(
                    model: model,
                    locationHint: locationHint
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
            .padding(.bottom, chromeHeight)
            chrome
        }
        .onDisappear {
            model.stopCamera()
        }
    }

    /// 底栏控件。
    private var chrome: some View {
        VStack(spacing: 8) {
            if model.state.cameraUnavailable {
                Text(ZLWmStrings.cameraUnavailable)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
            }
            if model.state.showSkinPicker {
                skinChips
            }
            toolRow
            shutter
        }
        .padding(.top, 12)
        .padding(.horizontal, 12)
        .padding(.bottom, 16 + ZLWmSafeArea.bottom(insets))
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0), Color.black.opacity(0.8), Color.black.opacity(0.95)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: ChromeHeightKey.self, value: proxy.size.height)
            }
        )
        .onPreferenceChange(ChromeHeightKey.self, perform: onChromeHeight)
    }

    /// 11pt 皮肤芯片。
    private var skinChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(WatermarkSkinId.allCases, id: \.self) { skin in
                    Button {
                        model.setSkin(skin)
                    } label: {
                        Text(ZLWmStrings.skinTitle(skin))
                            .font(.system(size: 11))
                            .foregroundColor(model.state.skinId == skin ? Color.white : Color.white.opacity(0.6))
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(model.state.skinId == skin ? ZLWmColor.accent : Color.white.opacity(0.15))
                            .cornerRadius(10)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .accessibilityLabel(ZLWmStrings.skinTitle(skin))
                    .accessibilityAddTraits(model.state.skinId == skin ? [.isSelected] : [])
                }
            }
        }
        .frame(height: 28)
    }

    /// 文案、地点、皮肤、角标、翻转。
    private var toolRow: some View {
        HStack {
            WmToolButton(systemImage: "pencil", title: ZLWmStrings.toolText, active: true) {
                model.setCustomEditorVisible(true)
            }
            WmToolButton(
                systemImage: model.state.locationEnabled ? "location.fill" : "location.slash.fill",
                title: ZLWmStrings.toolLocation,
                active: model.state.locationEnabled,
                action: onToggleLocation
            )
            WmToolButton(systemImage: "paintbrush.fill", title: ZLWmStrings.toolSkin, active: true) {
                model.setSkinPickerVisible(!model.state.showSkinPicker)
            }
            WmToolButton(
                systemImage: model.state.logoEnabled ? "star.fill" : "star",
                title: ZLWmStrings.toolLogo,
                active: model.state.logoEnabled
            ) {
                model.setLogoEnabled(!model.state.logoEnabled)
            }
            WmToolButton(systemImage: "camera.rotate.fill", title: ZLWmStrings.toolFlip, active: true) {
                model.toggleCameraFacing()
            }
        }
    }

    /// 圆形快门。
    private var shutter: some View {
        Button(action: model.shutter) {
            Circle()
                .fill(Color.white)
                .frame(width: 62, height: 62)
                .padding(5)
                .overlay(Circle().stroke(Color.white, lineWidth: 3))
                .frame(width: 72, height: 72)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(model.state.baking || model.state.capturing)
        .accessibilityLabel(ZLWmStrings.shutter)
    }
}

/// 底栏工具按钮。
private struct WmToolButton: View {
    let systemImage: String
    let title: String
    let active: Bool
    let action: () -> Void

    /// 图标加单行短标题。
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(active ? 0.18 : 0.08))
                    .clipShape(Circle())
                Text(title)
                    .font(.system(size: 11))
                    .foregroundColor(Color.white.opacity(active ? 0.88 : 0.45))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(title)
    }
}

/// 结果页：重拍、成品图、发送与保存。
private struct ResultPane: View {
    @ObservedObject var model: ZlWatermarkCameraController
    let insets: EdgeInsets
    let showPublish: Bool
    let onBack: () -> Void

    /// 结果页按钮。
    var body: some View {
        VStack(spacing: 0) {
            topBar(insets: insets, onBack: onBack, trailing: retakeButton)
            resultImage
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            actions
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 12 + ZLWmSafeArea.bottom(insets))
        }
    }

    /// 按路径显示烘焙后的 JPEG。
    @ViewBuilder
    private var resultImage: some View {
        if let path = model.state.resultPath, let image = UIImage(contentsOfFile: path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .cornerRadius(10)
        } else {
            Color.clear
        }
    }

    /// 重拍按钮。
    private var retakeButton: some View {
        Button(action: model.retake) {
            Text(ZLWmStrings.retake)
                .foregroundColor(.white)
                .frame(minWidth: 44, minHeight: 44)
        }
    }

    /// 结果出口。
    private var actions: some View {
        let enabled = !model.state.baking && model.state.resultPath != nil
        return VStack(spacing: 4) {
            HStack(spacing: 12) {
                resultButton(
                    title: ZLWmStrings.sendChat,
                    filled: true,
                    enabled: enabled,
                    action: model.sendChat
                )
                if showPublish {
                    resultButton(
                        title: ZLWmStrings.publish,
                        filled: false,
                        enabled: enabled,
                        action: model.publish
                    )
                }
            }
            Button(action: model.saveToAlbum) {
                Text(ZLWmStrings.saveAlbum)
                    .foregroundColor(enabled ? Color.white.opacity(0.72) : Color.gray)
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .disabled(!enabled)
        }
    }

    /// 实心或描边的结果按钮。
    private func resultButton(title: String, filled: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .foregroundColor(enabled ? Color.white : Color.gray)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(filled ? (enabled ? ZLWmColor.accent : Color.gray) : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(filled ? Color.clear : (enabled ? Color.white.opacity(0.55) : Color.gray), lineWidth: 1)
                )
                .cornerRadius(24)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(!enabled)
    }
}

/// 文案编辑条。
private struct CustomEditor: View {
    @ObservedObject var model: ZlWatermarkCameraController
    @StateObject private var keyboard = KeyboardInset()

    /// 底部浅色面板。
    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.6)
                .onTapGesture { model.setCustomEditorVisible(false) }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(ZLWmStrings.customTitle)
                        .foregroundColor(Color(white: 0.1))
                    Spacer()
                    Button(ZLWmStrings.confirm) {
                        model.setCustomEditorVisible(false)
                    }
                    .foregroundColor(ZLWmColor.accent)
                }
                TextField(
                    ZLWmStrings.customHint,
                    text: Binding(
                        get: { model.state.customLine },
                        set: { model.updateCustomLine($0) }
                    )
                )
                .foregroundColor(Color(white: 0.1))
                Text(ZLWmStrings.charCount(current: model.state.customLine.count, max: ZlWatermarkCameraController.customMax))
                    .font(.system(size: 12))
                    .foregroundColor(Color.gray)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.white)
            .cornerRadius(16)
            .padding(.bottom, keyboard.height)
        }
        .environment(\.colorScheme, .light)
    }
}

/// 顶栏。
private func topBar<Trailing: View>(insets: EdgeInsets, onBack: @escaping () -> Void, trailing: Trailing) -> some View {
    HStack {
        backButton(onBack)
        Spacer()
        Text(ZLWmStrings.title)
            .foregroundColor(.white)
        Spacer()
        trailing
    }
    .padding(.top, ZLWmSafeArea.top(insets))
    .padding(.horizontal, 4)
}

/// 返回按钮。
private func backButton(_ action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Image(systemName: "chevron.backward")
            .foregroundColor(.white)
            .frame(width: 44, height: 44)
    }
    .accessibilityLabel(ZLWmStrings.back)
}
