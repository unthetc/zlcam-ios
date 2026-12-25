import XCTest
import UIKit
@testable import ZLWatermarkCamera

/// 皮肤绘制可区分。
final class SkinRendererTests: XCTestCase {
    /// 皮肤位图可区分。
    func testFourSkinsProduceDistinctBitmaps() {
        let size = CGSize(width: 390, height: 520)
        var hashes: [WatermarkSkinId: Int] = [:]
        for skin in WatermarkSkinId.allCases {
            let meta = sampleMeta(skin: skin)
            let image = SkinRenderer.renderOverlay(meta: meta, size: size, scale: 1)
            XCTAssertGreaterThan(image.size.width, 1)
            let hash = bitmapHash(image)
            XCTAssertFalse(hash == 0, "skin \(skin.id) rendered empty")
            hashes[skin] = hash
        }
        let unique = Set(hashes.values)
        XCTAssertEqual(unique.count, WatermarkSkinId.allCases.count, "skins collided: \(hashes)")
    }

    /// 皮肤标题顺序。
    func testSkinTitleOrderMatchesAllCases() {
        XCTAssertEqual(
            WatermarkSkinId.allCases.map(\.id),
            ["style_a", "style_film", "style_stamp", "style_badge"]
        )
    }

    /// 印章板宽随坐标/地址撑开。
    func testStampWidthFollowsContentUpToEightyPercent() {
        let size = CGSize(width: 390, height: 520)
        var narrow = sampleMeta(skin: .stamp)
        narrow.locationLine = "短址"
        narrow.weatherLine = nil
        var wide = narrow
        wide.locationLine = String(repeating: "锦江区成都市超长地址段", count: 6)
        let narrowSpan = opaqueHorizontalSpan(SkinRenderer.renderOverlay(meta: narrow, size: size, scale: 1))
        let wideSpan = opaqueHorizontalSpan(SkinRenderer.renderOverlay(meta: wide, size: size, scale: 1))
        XCTAssertGreaterThan(wideSpan, narrowSpan + 12, "wide address should widen stamp plate")
        // 内容宽封顶 80%。
        XCTAssertLessThanOrEqual(wideSpan, size.width * 0.80 + 24)
    }

    /// 构造样例水印。
    private func sampleMeta(skin: WatermarkSkinId) -> WatermarkMeta {
        WatermarkMeta(
            timeLine: "2026-10-22 13:20",
            locationLine: "莲花北路6-附1-2号 锦江区 成都市 四川省",
            weatherLine: "阴 19°",
            customLine: nil,
            skinId: skin,
            logoEnabled: false,
            anchorX: 0.5,
            anchorY: 0.5,
            latitude: 30.57,
            longitude: 104.07
        )
    }

    /// 估算板宽。
    private func opaqueHorizontalSpan(_ image: UIImage) -> CGFloat {
        guard let cg = image.cgImage else { return 0 }
        let w = cg.width
        let h = cg.height
        guard w > 0, h > 0 else { return 0 }
        let bytesPerPixel = 4
        let bytesPerRow = w * bytesPerPixel
        var data = [UInt8](repeating: 0, count: h * bytesPerRow)
        guard let ctx = CGContext(
            data: &data,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return 0 }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w
        var maxX = 0
        for y in 0..<h {
            for x in 0..<w {
                let i = y * bytesPerRow + x * bytesPerPixel
                if data[i + 3] > 16 {
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                }
            }
        }
        guard maxX >= minX else { return 0 }
        return CGFloat(maxX - minX + 1) / image.scale
    }

    /// 抽样像素指纹。
    private func bitmapHash(_ image: UIImage) -> Int {
        guard let cg = image.cgImage else { return 0 }
        let w = cg.width
        let h = cg.height
        guard w > 0, h > 0 else { return 0 }
        let bytesPerPixel = 4
        let bytesPerRow = w * bytesPerPixel
        var data = [UInt8](repeating: 0, count: h * bytesPerRow)
        guard let ctx = CGContext(
            data: &data,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return 0 }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var hash = 0
        let stepX = max(w / 32, 1)
        let stepY = max(h / 32, 1)
        var y = 0
        while y < h {
            var x = 0
            while x < w {
                let i = y * bytesPerRow + x * bytesPerPixel
                let a = Int(data[i + 3])
                if a > 8 {
                    hash = hash &+ Int(data[i]) &+ Int(data[i + 1]) &+ Int(data[i + 2]) &+ a &+ x &+ y
                }
                x += stepX
            }
            y += stepY
        }
        return hash
    }
}
