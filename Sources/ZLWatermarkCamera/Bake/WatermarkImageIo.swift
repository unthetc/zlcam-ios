import UIKit

/// 烘焙拍照图。
enum WatermarkImageIo {
    /// 长边上限。
    static let maxEdge: CGFloat = 4096

    /// 转正并限制长边。
    static func uprightImage(from data: Data) -> UIImage? {
        if let thumb = thumbnail(data) { return thumb }
        guard let image = UIImage(data: data) else { return nil }
        return redrawUpright(image)
    }

    /// 写出 JPEG。
    static func writeJpeg(_ image: UIImage) -> String? {
        guard let jpeg = image.jpegData(compressionQuality: 0.92) else { return nil }
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("zl_watermark_camera", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("wm_\(Int(Date().timeIntervalSince1970 * 1000)).jpg")
            try jpeg.write(to: url, options: .atomic)
            return url.path
        } catch {
            return nil
        }
    }

    /// 解码并烘焙。
    static func bakeToFile(data: Data, meta: WatermarkMeta) -> String? {
        guard let upright = uprightImage(from: data) else { return nil }
        let baked = WatermarkComposer.bake(source: upright, meta: meta)
        return writeJpeg(baked)
    }

    /// 用图像源生成已套用方向的缩略图。
    private static func thumbnail(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxEdge,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cg, scale: 1, orientation: .up)
    }

    /// 转正并限制长边。
    private static func redrawUpright(_ image: UIImage) -> UIImage {
        let pixelW = image.size.width * image.scale
        let pixelH = image.size.height * image.scale
        let longEdge = max(pixelW, pixelH)
        let ratio = longEdge > maxEdge ? maxEdge / longEdge : 1
        let target = CGSize(width: max(pixelW * ratio, 1), height: max(pixelH * ratio, 1))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
