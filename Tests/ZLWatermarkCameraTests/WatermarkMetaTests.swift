import XCTest
@testable import ZLWatermarkCamera

/// 元数据与皮肤 id 的纯逻辑断言。
final class WatermarkMetaTests: XCTestCase {
    /// 坐标格式固定 5 位小数与半球字母。
    func testCoordLineFormatsHemisphere() {
        let north = WatermarkMeta(timeLine: "2026-10-21 12:00", latitude: 31.2304, longitude: 121.4737)
        XCTAssertEqual(north.coordLine(), "31.23040°N  121.47370°E")
        let south = WatermarkMeta(timeLine: "2026-10-21 12:00", latitude: -33.5, longitude: -70.1)
        XCTAssertEqual(south.coordLine(), "33.50000°S  70.10000°W")
    }

    /// 空行不展示。
    func testTextLinesSkipBlanks() {
        let meta = WatermarkMeta(
            timeLine: "2026-10-21 08:05",
            locationLine: "  ",
            weatherLine: nil,
            customLine: " hi "
        )
        XCTAssertEqual(meta.textLines(), ["2026-10-21 08:05", "hi"])
        XCTAssertEqual(meta.datePart(), "2026-10-21")
        XCTAssertEqual(meta.clockPart(), "08:05")
    }

    /// 皮肤 id 回落。
    func testSkinIdFallback() {
        XCTAssertEqual(WatermarkSkinId.fromId(nil), .classic)
        XCTAssertEqual(WatermarkSkinId.fromId("nope"), .classic)
        XCTAssertEqual(WatermarkSkinId.fromId("style_a"), .classic)
        XCTAssertEqual(WatermarkSkinId.fromId("style_film"), .film)
        XCTAssertEqual(WatermarkSkinId.fromId("style_stamp"), .stamp)
        XCTAssertEqual(WatermarkSkinId.fromId("style_badge"), .badge)
        XCTAssertEqual(WatermarkSkinId.allCases.map(\.id), ["style_a", "style_film", "style_stamp", "style_badge"])
    }
}
