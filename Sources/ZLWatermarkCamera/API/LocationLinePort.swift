import Foundation

/// 定位结果。
public struct LocationSnapshot {
    public let line: String
    public let latitude: Double
    public let longitude: Double

    /// 组装一条定位结果。
    public init(line: String, latitude: Double, longitude: Double) {
        self.line = line
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// 定位端口。
public protocol LocationLinePort: AnyObject {
    /// 解析地址与坐标。
    func resolve() async -> LocationSnapshot?
}
