import Photos
import UIKit

/// 把烘焙后的 JPEG 写入系统相册。
enum WatermarkAlbumSaver {
    /// 成功写入返回 true。
    static func saveJpeg(_ image: UIImage) async -> Bool {
        let allowed = await requestAddAccess()
        guard allowed else { return false }
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }) { ok, _ in
                continuation.resume(returning: ok)
            }
        }
    }

    /// 请求仅添加权限。
    private static func requestAddAccess() async -> Bool {
        let current = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        switch current {
        case .authorized, .limited:
            return true
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                    continuation.resume(returning: status == .authorized || status == .limited)
                }
            }
        default:
            return false
        }
    }
}
