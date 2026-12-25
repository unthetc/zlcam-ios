import Combine
import Foundation
import UIKit

/// 取景或结果。
enum ZlWmPhase: Equatable {
    case capture
    case result
}

/// 界面快照。
struct ZlWmUiState: Equatable {
    var phase: ZlWmPhase = .capture
    var cameraGranted = false
    var cameraPermissionResolved = false
    var cameraUnavailable = false
    var useFrontCamera = false
    var locationEnabled = true
    var logoEnabled = false
    var skinId: WatermarkSkinId = .classic
    var showSkinPicker = false
    var customLine = ""
    var timeLine = ""
    var locationLine: String?
    var weatherLine: String?
    var latitude: Double?
    var longitude: Double?
    var locating = false
    var baking = false
    var capturing = false
    var resultPath: String?
    var showCustomEditor = false
    var anchorX: CGFloat = 0.5
    var anchorY: CGFloat = 0.5
    var banner: String?
}

/// 水印相机控制器。
@MainActor
final class ZlWatermarkCameraController: ObservableObject {
    /// 自定义文案上限。
    static let customMax = 20

    @Published private(set) var state: ZlWmUiState
    let camera = CameraSessionController()

    private let ownerKey: String
    private let prefs: WatermarkPrefs
    private let locationPort: LocationLinePort?
    private let weatherPort: WeatherLinePort
    private let callbacks: WatermarkCameraCallbacks
    private var clockTask: Task<Void, Never>?
    private var locationTask: Task<Void, Never>?
    private var locationGeneration = 0
    private var bannerToken = 0

    /// 从偏好恢复状态并开始时钟。
    init(
        ownerKey: String,
        locationPort: LocationLinePort?,
        weatherPort: WeatherLinePort?,
        callbacks: WatermarkCameraCallbacks,
        prefs: WatermarkPrefs = WatermarkPrefs()
    ) {
        self.ownerKey = ownerKey
        self.locationPort = locationPort
        self.weatherPort = weatherPort ?? OpenMeteoWeatherPort()
        self.callbacks = callbacks
        self.prefs = prefs
        var initial = ZlWmUiState()
        initial.locationEnabled = prefs.locationEnabled(ownerKey: ownerKey)
        initial.logoEnabled = prefs.logoEnabled(ownerKey: ownerKey)
        initial.skinId = prefs.skinId(ownerKey: ownerKey)
        initial.customLine = String(prefs.customLine(ownerKey: ownerKey).prefix(Self.customMax))
        initial.timeLine = Self.formatNow()
        initial.anchorX = CGFloat(prefs.anchorX(ownerKey: ownerKey))
        initial.anchorY = CGFloat(prefs.anchorY(ownerKey: ownerKey))
        state = initial
        camera.onUnavailable = { [weak self] unavailable in
            Task { @MainActor in
                self?.update { $0.cameraUnavailable = unavailable }
            }
        }
        startClock()
        if state.locationEnabled {
            refreshLocation()
        }
    }

    /// 停止时钟与定位。
    deinit {
        clockTask?.cancel()
        locationTask?.cancel()
        camera.stop()
    }

    /// 记录相机权限结果。
    func setCameraPermission(granted: Bool) {
        update {
            $0.cameraPermissionResolved = true
            $0.cameraGranted = granted
        }
    }

    /// 切换摄像头。
    func toggleCameraFacing() {
        update { $0.useFrontCamera.toggle() }
    }

    /// 开关地点。
    func setLocationEnabled(_ enabled: Bool) {
        prefs.setLocationEnabled(ownerKey: ownerKey, enabled: enabled)
        if enabled {
            update { $0.locationEnabled = true }
            refreshLocation()
        } else {
            locationGeneration += 1
            locationTask?.cancel()
            update {
                $0.locationEnabled = false
                $0.locating = false
                $0.locationLine = nil
                $0.weatherLine = nil
                $0.latitude = nil
                $0.longitude = nil
            }
        }
    }

    /// 开关几何角标。
    func setLogoEnabled(_ enabled: Bool) {
        prefs.setLogoEnabled(ownerKey: ownerKey, enabled: enabled)
        update { $0.logoEnabled = enabled }
    }

    /// 切换皮肤。
    func setSkin(_ skin: WatermarkSkinId) {
        prefs.setSkinId(ownerKey: ownerKey, skin: skin)
        prefs.setAnchor(ownerKey: ownerKey, x: 0.5, y: 0.5)
        update {
            $0.skinId = skin
            $0.anchorX = 0.5
            $0.anchorY = 0.5
        }
    }

    /// 展开或收起皮肤条。
    func setSkinPickerVisible(_ visible: Bool) {
        update { $0.showSkinPicker = visible }
    }

    /// 松手后保存锚点。
    func commitAnchor(x: CGFloat, y: CGFloat) {
        let ax = min(max(x, 0), 1)
        let ay = min(max(y, 0), 1)
        prefs.setAnchor(ownerKey: ownerKey, x: Float(ax), y: Float(ay))
        update {
            $0.anchorX = ax
            $0.anchorY = ay
        }
    }

    /// 打开或关闭文案编辑。
    func setCustomEditorVisible(_ visible: Bool) {
        update { $0.showCustomEditor = visible }
    }

    /// 更新文案，最多 20 个字符。
    func updateCustomLine(_ raw: String) {
        let clipped = String(raw.prefix(Self.customMax))
        prefs.setCustomLine(ownerKey: ownerKey, value: clipped)
        update { $0.customLine = clipped }
    }

    /// 预览水印字段。
    func previewMeta(anchorX: CGFloat? = nil, anchorY: CGFloat? = nil) -> WatermarkMeta {
        var meta = snapshot(freezeClock: false)
        if let anchorX {
            meta.anchorX = min(max(anchorX, 0), 1)
        }
        if let anchorY {
            meta.anchorY = min(max(anchorY, 0), 1)
        }
        return meta
    }

    /// 拍摄、烘焙并进入结果页。
    func shutter() {
        guard !state.baking, !state.capturing, state.cameraGranted else { return }
        update { $0.capturing = true }
        Task { [weak self] in
            guard let self else { return }
            let data = await self.camera.capturePhoto()
            self.update { $0.capturing = false }
            guard let data else {
                self.callbacks.onBakeFailed()
                self.showBanner(ZLWmStrings.bakeFailed)
                return
            }
            self.bake(data)
        }
    }

    /// 丢掉结果图并回到取景。
    func retake() {
        let old = state.resultPath
        update {
            $0.phase = .capture
            $0.resultPath = nil
        }
        if let old {
            try? FileManager.default.removeItem(atPath: old)
        }
        if state.locationEnabled {
            refreshLocation()
        }
    }

    /// 把成品路径交给发送回调。
    func sendChat() {
        guard let path = state.resultPath else { return }
        callbacks.onSendChat(path)
    }

    /// 把成品路径交给发布回调。
    func publish() {
        guard let path = state.resultPath else { return }
        callbacks.onPublish(path)
    }

    /// 把成品 JPEG 写入相册。
    func saveToAlbum() {
        guard let path = state.resultPath, let image = UIImage(contentsOfFile: path) else {
            callbacks.onSaveAlbumFailed()
            showBanner(ZLWmStrings.saveFailed)
            return
        }
        Task { [weak self] in
            let ok = await WatermarkAlbumSaver.saveJpeg(image)
            guard let self else { return }
            if ok {
                self.callbacks.onSavedToAlbum()
                self.showBanner(ZLWmStrings.saved)
            } else {
                self.callbacks.onSaveAlbumFailed()
                self.showBanner(ZLWmStrings.saveFailed)
            }
        }
    }

    /// 离开取景时释放相机会话。
    func stopCamera() {
        camera.stop()
    }

    /// 烘焙成片。
    private func bake(_ data: Data) {
        update { $0.baking = true }
        let meta = snapshot(freezeClock: true)
        Task.detached { [weak self] in
            let path = WatermarkImageIo.bakeToFile(data: data, meta: meta)
            await MainActor.run {
                guard let self else { return }
                self.update { $0.baking = false }
                guard let path else {
                    self.callbacks.onBakeFailed()
                    self.showBanner(ZLWmStrings.bakeFailed)
                    return
                }
                self.update {
                    $0.phase = .result
                    $0.resultPath = path
                }
            }
        }
    }

    /// 组装预览或烘焙共用的字段。
    private func snapshot(freezeClock: Bool) -> WatermarkMeta {
        let current = state
        let custom = current.customLine.trimmingCharacters(in: .whitespacesAndNewlines)
        return WatermarkMeta(
            timeLine: freezeClock ? Self.formatNow() : current.timeLine,
            locationLine: current.locationEnabled ? current.locationLine : nil,
            weatherLine: current.locationEnabled ? current.weatherLine : nil,
            customLine: custom.isEmpty ? nil : custom,
            skinId: current.skinId,
            logoEnabled: current.logoEnabled,
            anchorX: current.anchorX,
            anchorY: current.anchorY,
            latitude: current.locationEnabled ? current.latitude : nil,
            longitude: current.locationEnabled ? current.longitude : nil
        )
    }

    /// 每秒刷新时间行。
    private func startClock() {
        clockTask?.cancel()
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                let line = Self.formatNow()
                if let self, self.state.timeLine != line {
                    self.update { $0.timeLine = line }
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    /// 刷新地点与天气。
    private func refreshLocation() {
        locationGeneration += 1
        let generation = locationGeneration
        locationTask?.cancel()
        guard let port = locationPort else {
            update {
                $0.locating = false
                $0.locationLine = nil
                $0.weatherLine = nil
                $0.latitude = nil
                $0.longitude = nil
            }
            return
        }
        update { $0.locating = true }
        locationTask = Task { [weak self] in
            let snap = await port.resolve()
            guard let self, !Task.isCancelled, generation == self.locationGeneration else { return }
            guard self.state.locationEnabled else { return }
            self.update {
                $0.locating = false
                $0.locationLine = snap?.line
                $0.weatherLine = snap == nil ? nil : $0.weatherLine
                $0.latitude = snap?.latitude
                $0.longitude = snap?.longitude
            }
            guard let snap else { return }
            let weather = await self.weatherPort.resolveLine(latitude: snap.latitude, longitude: snap.longitude)
            guard !Task.isCancelled, generation == self.locationGeneration, self.state.locationEnabled else { return }
            self.update { $0.weatherLine = weather }
        }
    }

    /// 短暂展示一条库内提示。
    private func showBanner(_ text: String) {
        bannerToken += 1
        let token = bannerToken
        update { $0.banner = text }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self, token == self.bannerToken else { return }
            self.update { $0.banner = nil }
        }
    }

    /// 替换界面快照。
    private func update(_ body: (inout ZlWmUiState) -> Void) {
        var next = state
        body(&next)
        guard next != state else { return }
        state = next
    }

    /// 快门/时钟共用的时间文本。
    private static func formatNow() -> String {
        clockFormatter.string(from: Date())
    }

    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()
}
