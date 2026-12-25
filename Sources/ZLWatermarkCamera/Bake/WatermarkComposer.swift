import UIKit

/// 绘制水印。
enum WatermarkComposer {
    /// 返回叠好水印的正向图。
    static func bake(source: UIImage, meta: WatermarkMeta) -> UIImage {
        let size = source.size
        guard size.width > 1, size.height > 1 else { return source }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            source.draw(in: CGRect(origin: .zero, size: size))
            SkinRenderer.draw(meta: meta, width: size.width, height: size.height)
        }
    }
}
