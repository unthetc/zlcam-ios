import Foundation

/// Open-Meteo 当前天气，无密钥。
public final class OpenMeteoWeatherPort: WeatherLinePort {
    private let cacheTTL: TimeInterval = 20 * 60
    private let lock = NSLock()
    private var cache: [String: CacheEntry] = [:]
    private let session: URLSession

    /// 使用默认会话，超时 3 秒。
    public init(session: URLSession = .shared) {
        self.session = session
    }

    /// 拉取天气。
    public func resolveLine(latitude: Double, longitude: Double) async -> String? {
        let language = Self.prefersChinese() ? "zh" : "en"
        let key = String(
            format: "%.2f,%.2f|%@",
            locale: Locale(identifier: "en_US_POSIX"),
            latitude,
            longitude,
            language
        )
        if let hit = cached(key) { return hit }
        guard let url = forecastURL(latitude: latitude, longitude: longitude) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        request.httpMethod = "GET"
        let data = await load(request)
        guard let data, let line = parse(data) else { return nil }
        store(line, key: key)
        return line
    }

    /// 命中未过期缓存则返回文案。
    private func cached(_ key: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let entry = cache[key], Date().timeIntervalSince(entry.at) < cacheTTL else { return nil }
        return entry.line
    }

    /// 写入缓存。
    private func store(_ line: String, key: String) {
        lock.lock()
        cache[key] = CacheEntry(line: line, at: Date())
        lock.unlock()
    }

    /// 组装天气 URL。
    private func forecastURL(latitude: Double, longitude: Double) -> URL? {
        let lat = String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), latitude)
        let lon = String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), longitude)
        let raw = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,weather_code&timezone=auto"
        return URL(string: raw)
    }

    /// 请求天气。
    private func load(_ request: URLRequest) async -> Data? {
        await withCheckedContinuation { continuation in
            let task = session.dataTask(with: request) { data, response, _ in
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200, let data {
                    continuation.resume(returning: data)
                } else {
                    continuation.resume(returning: nil)
                }
            }
            task.resume()
        }
    }

    /// 拼接天气文案。
    private func parse(_ data: Data) -> String? {
        guard
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let current = root["current"] as? [String: Any],
            let temp = current["temperature_2m"] as? NSNumber,
            let code = current["weather_code"] as? NSNumber
        else { return nil }
        return "\(Self.wmoLabel(code.intValue)) \(temp.intValue)°"
    }

    /// 设备语言是否为中文。
    private static func prefersChinese() -> Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") == true
    }

    /// 天气码标签。
    private static func wmoLabel(_ code: Int) -> String {
        let zh = prefersChinese()
        switch code {
        case 0: return zh ? "晴" : "Clear"
        case 1, 2: return zh ? "多云" : "Partly cloudy"
        case 3: return zh ? "阴" : "Overcast"
        case 45, 48: return zh ? "雾" : "Fog"
        case 51, 53, 55, 56, 57: return zh ? "毛毛雨" : "Drizzle"
        case 61, 63, 65, 66, 67: return zh ? "雨" : "Rain"
        case 71, 73, 75, 77: return zh ? "雪" : "Snow"
        case 80, 81, 82: return zh ? "阵雨" : "Showers"
        case 85, 86: return zh ? "阵雪" : "Snow showers"
        case 95, 96, 99: return zh ? "雷雨" : "Thunder"
        default: return zh ? "云" : "Clouds"
        }
    }

    /// 一条天气缓存。
    private struct CacheEntry {
        let line: String
        let at: Date
    }
}
