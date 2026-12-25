import Foundation

/// 内置皮肤。
public enum WatermarkSkinId: String, CaseIterable, Equatable, Hashable {
    /// 深色浮动卡。
    case classic = "style_a"
    /// 近全宽字幕条。
    case film = "style_film"
    /// 双环红印与坐标。
    case stamp = "style_stamp"
    /// 左时钟右详情。
    case badge = "style_badge"

    /// 持久化用的皮肤 id。
    public var id: String { rawValue }

    /// 解析皮肤 id。
    public static func fromId(_ raw: String?) -> WatermarkSkinId {
        guard let raw, let skin = WatermarkSkinId(rawValue: raw) else { return .classic }
        return skin
    }
}
