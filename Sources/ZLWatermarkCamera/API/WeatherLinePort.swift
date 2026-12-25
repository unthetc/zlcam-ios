import Foundation

/// 天气端口。
public protocol WeatherLinePort: AnyObject {
    /// 按 WGS84 解析天气短句。
    func resolveLine(latitude: Double, longitude: Double) async -> String?
}
