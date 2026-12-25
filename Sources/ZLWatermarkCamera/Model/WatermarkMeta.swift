import Foundation

/// 烘焙与预览共用的水印字段。
public struct WatermarkMeta: Equatable {
    public var timeLine: String
    public var locationLine: String?
    public var weatherLine: String?
    public var customLine: String?
    public var skinId: WatermarkSkinId
    public var logoEnabled: Bool
    public var anchorX: CGFloat
    public var anchorY: CGFloat
    public var latitude: Double?
    public var longitude: Double?

    /// 组装一条水印元数据。
    public init(
        timeLine: String,
        locationLine: String? = nil,
        weatherLine: String? = nil,
        customLine: String? = nil,
        skinId: WatermarkSkinId = .classic,
        logoEnabled: Bool = false,
        anchorX: CGFloat = 0.5,
        anchorY: CGFloat = 0.5,
        latitude: Double? = nil,
        longitude: Double? = nil
    ) {
        self.timeLine = timeLine
        self.locationLine = locationLine
        self.weatherLine = weatherLine
        self.customLine = customLine
        self.skinId = skinId
        self.logoEnabled = logoEnabled
        self.anchorX = anchorX
        self.anchorY = anchorY
        self.latitude = latitude
        self.longitude = longitude
    }

    /// 水印文本行。
    public func textLines() -> [String] {
        var lines: [String] = []
        if !timeLine.isEmpty { lines.append(timeLine) }
        appendTrimmed(locationLine, to: &lines)
        appendTrimmed(weatherLine, to: &lines)
        appendTrimmed(customLine, to: &lines)
        return lines
    }

    /// 印章坐标行。
    public func coordLine() -> String? {
        guard let latitude, let longitude else { return nil }
        let ns = latitude >= 0 ? "N" : "S"
        let ew = longitude >= 0 ? "E" : "W"
        return String(
            format: "%.5f°%@  %.5f°%@",
            locale: Locale(identifier: "en_US_POSIX"),
            abs(latitude),
            ns,
            abs(longitude),
            ew
        )
    }

    /// 时间行里的 HH:mm。
    public func clockPart() -> String {
        guard let space = timeLine.lastIndex(of: " ") else { return timeLine }
        let clock = String(timeLine[timeLine.index(after: space)...])
        return clock.isEmpty ? timeLine : clock
    }

    /// 时间中的日期。
    public func datePart() -> String? {
        guard let space = timeLine.lastIndex(of: " ") else { return nil }
        let date = String(timeLine[..<space])
        if date.isEmpty || date == timeLine { return nil }
        return date
    }

    /// 去掉空白后追加非空行。
    private func appendTrimmed(_ raw: String?, to lines: inout [String]) {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return }
        lines.append(trimmed)
    }
}
