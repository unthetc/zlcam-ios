import Combine
import SwiftUI
import ZLWatermarkCamera

/// 示例页状态。
final class SampleBridge: ObservableObject {
    let port = GeocoderLocationLinePort()
    @Published var grantTick = 0
    @Published var message: String?
    private var toastToken = 0

    /// 刷新地点。
    init() {
        port.onAuthorized = { [weak self] in
            self?.grantTick += 1
        }
    }

    /// 显示两秒提示。
    func toast(_ text: String) {
        toastToken += 1
        let token = toastToken
        message = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, token == self.toastToken else { return }
            self.message = nil
        }
    }
}

/// 示例根界面。
struct SampleRootView: View {
    @StateObject private var bridge = SampleBridge()

    /// 全屏相机加底部提示。
    var body: some View {
        ZStack {
            ZlWatermarkCameraScreen(
                ownerKey: "sample",
                locationPort: bridge.port,
                callbacks: WatermarkCameraCallbacks(
                    onSendChat: { path in bridge.toast(SampleStrings.send(path)) },
                    onPublish: { path in bridge.toast(SampleStrings.publish(path)) }
                ),
                onBack: { bridge.toast(SampleStrings.closed) },
                showPublishAction: true,
                requestLocationPermission: { bridge.port.requestPermission() },
                locationGrantTick: bridge.grantTick
            )
            if let message = bridge.message {
                VStack {
                    Spacer()
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.8))
                        .cornerRadius(8)
                        .padding(.bottom, 28)
                }
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            bridge.port.requestPermission()
        }
    }
}
