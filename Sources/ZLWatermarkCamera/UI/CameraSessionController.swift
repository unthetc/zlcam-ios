import AVFoundation
import SwiftUI
import UIKit

/// 相机预览层，按比例铺满。
final class PreviewHost: UIView {
    /// 预览层。
    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    /// 相机预览层。
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    /// 创建黑色预览容器。
    override init(frame: CGRect) {
        super.init(frame: frame)
        common()
    }

    /// 配置预览层。
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        common()
    }

    /// 填充模式与底色。
    private func common() {
        backgroundColor = .black
        previewLayer.videoGravity = .resizeAspectFill
    }
}

/// 持有 AVCaptureSession。
final class CameraSessionController {
    let session = AVCaptureSession()
    var onUnavailable: ((Bool) -> Void)?

    private let photoOutput = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "zl.wm.capture")
    private weak var previewLayer: AVCaptureVideoPreviewLayer?
    private var configuredFront: Bool?
    private var photoProxy: PhotoCaptureProxy?

    /// 绑定预览层。
    func attach(layer: AVCaptureVideoPreviewLayer, front: Bool) {
        if layer.session !== session {
            layer.session = session
        }
        previewLayer = layer
        bind(front: front)
    }

    /// 朝向未变且已在运行时直接返回。
    func bind(front: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            if self.configuredFront == front, self.session.isRunning { return }
            self.configuredFront = front
            self.configure(front: front)
        }
    }

    /// 停止相机会话。
    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.configuredFront = nil
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    /// 拍摄照片。
    func capturePhoto() async -> Data? {
        await withCheckedContinuation { continuation in
            queue.async { [weak self] in
                guard let self, self.session.isRunning else {
                    continuation.resume(returning: nil)
                    return
                }
                let settings = AVCapturePhotoSettings()
                if self.photoOutput.supportedFlashModes.contains(.off) {
                    settings.flashMode = .off
                }
                if self.photoOutput.isHighResolutionCaptureEnabled {
                    settings.isHighResolutionPhotoEnabled = true
                }
                self.applyPortraitConnection(self.photoOutput.connection(with: .video), mirrored: false)
                let proxy = PhotoCaptureProxy { data in
                    continuation.resume(returning: data)
                }
                self.photoProxy = proxy
                self.photoOutput.capturePhoto(with: settings, delegate: proxy)
            }
        }
    }

    /// 切换摄像头。
    private func configure(front: Bool) {
        session.beginConfiguration()
        if session.canSetSessionPreset(.photo) {
            session.sessionPreset = .photo
        }
        for input in session.inputs {
            session.removeInput(input)
        }
        let position: AVCaptureDevice.Position = front ? .front : .back
        guard
            let device = Self.videoDevice(position: position),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.onUnavailable?(true) }
            return
        }
        session.addInput(input)
        if !session.outputs.contains(where: { $0 === photoOutput }) {
            if session.canAddOutput(photoOutput) {
                session.addOutput(photoOutput)
            }
        }
        photoOutput.isHighResolutionCaptureEnabled = true
        applyPortraitConnection(photoOutput.connection(with: .video), mirrored: false)
        session.commitConfiguration()
        if !session.isRunning {
            session.startRunning()
        }
        DispatchQueue.main.async { [weak self] in
            self?.applyPreviewMirror(front: front)
            self?.onUnavailable?(false)
        }
    }

    /// 按朝向找可用视频设备。
    private static func videoDevice(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInWideAngleCamera,
            .builtInDualWideCamera,
            .builtInDualCamera,
            .builtInTripleCamera,
            .builtInUltraWideCamera,
        ]
        if let match = AVCaptureDevice.DiscoverySession(
            deviceTypes: types,
            mediaType: .video,
            position: position
        ).devices.first {
            return match
        }
        return AVCaptureDevice.DiscoverySession(
            deviceTypes: types,
            mediaType: .video,
            position: .unspecified
        ).devices.first
    }

    /// 预览层镜像。
    private func applyPreviewMirror(front: Bool) {
        applyPortraitConnection(previewLayer?.connection, mirrored: front)
    }

    /// 配置采集连接。
    private func applyPortraitConnection(_ connection: AVCaptureConnection?, mirrored: Bool) {
        guard let connection else { return }
        if connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = mirrored
        }
    }
}

/// 保留到拍照回调结束。
private final class PhotoCaptureProxy: NSObject, AVCapturePhotoCaptureDelegate {
    private let done: (Data?) -> Void
    private var finished = false

    /// 记录完成回调。
    init(done: @escaping (Data?) -> Void) {
        self.done = done
    }

    /// 把 JPEG 数据交回调用方。
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        guard !finished else { return }
        finished = true
        done(error == nil ? photo.fileDataRepresentation() : nil)
    }
}

/// SwiftUI 预览。
struct CameraPreview: UIViewRepresentable {
    let front: Bool
    let session: CameraSessionController

    /// 创建预览并完成首次绑定。
    func makeUIView(context: Context) -> PreviewHost {
        let view = PreviewHost()
        session.attach(layer: view.previewLayer, front: front)
        return view
    }

    /// 朝向变化时才重新绑定。
    func updateUIView(_ uiView: PreviewHost, context: Context) {
        session.bind(front: front)
    }
}
