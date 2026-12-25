import CoreLocation
import Foundation
import UIKit
import ZLWatermarkCamera

/// 示例定位。
final class GeocoderLocationLinePort: NSObject, LocationLinePort, CLLocationManagerDelegate {
    /// 授权成功后通知示例刷新地点。
    var onAuthorized: (() -> Void)?

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var fixContinuation: CheckedContinuation<CLLocation?, Never>?
    private var authContinuation: CheckedContinuation<Void, Never>?

    /// 在主线程创建定位器。
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// 处理定位授权。
    func requestPermission() {
        DispatchQueue.main.async {
            let status = self.manager.authorizationStatus
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.onAuthorized?()
                return
            }
            if status == .notDetermined {
                self.manager.requestWhenInUseAuthorization()
                return
            }
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        }
    }

    /// 10 秒内解析街道级地址与坐标。
    func resolve() async -> LocationSnapshot? {
        let deadline = Date().addingTimeInterval(10)
        await ensureAuthorized()
        guard Date() < deadline, let location = await requestFix(deadline: deadline) else { return nil }
        guard Date() < deadline, let line = await reverseLine(location, deadline: deadline) else { return nil }
        return LocationSnapshot(
            line: line,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
    }

    /// 等待定位授权。
    private func ensureAuthorized() async {
        let status = await readStatus()
        if status == .authorizedWhenInUse || status == .authorizedAlways { return }
        guard status == .notDetermined else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.async {
                self.authContinuation = continuation
                self.manager.requestWhenInUseAuthorization()
                DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in
                    self?.finishAuth()
                }
            }
        }
    }

    /// 读取授权状态。
    private func readStatus() async -> CLAuthorizationStatus {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume(returning: self.manager.authorizationStatus)
            }
        }
    }

    /// 要一次定位，超时则返回 nil。
    private func requestFix(deadline: Date) async -> CLLocation? {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                self.beginFix(continuation, deadline: deadline)
            }
        }
    }

    /// 在主线程发起单次定位。
    private func beginFix(_ continuation: CheckedContinuation<CLLocation?, Never>, deadline: Date) {
        let status = manager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            continuation.resume(returning: nil)
            return
        }
        fixContinuation = continuation
        manager.requestLocation()
        let delay = max(deadline.timeIntervalSinceNow, 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.finishFix(nil)
        }
    }

    /// 结束定位等待。
    private func finishFix(_ location: CLLocation?) {
        guard let continuation = fixContinuation else { return }
        fixContinuation = nil
        continuation.resume(returning: location)
    }

    /// 结束授权等待。
    private func finishAuth() {
        guard let continuation = authContinuation else { return }
        authContinuation = nil
        continuation.resume()
    }

    /// 逆地理并挑最长可用地址。
    private func reverseLine(_ location: CLLocation, deadline: Date) async -> String? {
        let remain = max(deadline.timeIntervalSinceNow, 0)
        return await withCheckedContinuation { continuation in
            var resumed = false
            let finish: ([CLPlacemark]) -> Void = { marks in
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: marks.compactMap { self.format($0) }.max { $0.count < $1.count })
            }
            geocoder.reverseGeocodeLocation(location) { marks, _ in
                finish(marks ?? [])
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + remain) { [weak self] in
                self?.geocoder.cancelGeocode()
                finish([])
            }
        }
    }

    /// 拼接地址。
    private func format(_ mark: CLPlacemark) -> String? {
        let country = mark.country?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let street = [clean(mark.thoroughfare, country: country), clean(mark.subThoroughfare, country: country)]
            .compactMap { $0 }
            .joined()
        let name = clean(mark.name, country: country).flatMap { value -> String? in
            if value == mark.thoroughfare || value == mark.locality || value == street { return nil }
            return value
        }
        let raw = [
            name,
            street.isEmpty ? nil : street,
            clean(mark.subLocality, country: country),
            clean(mark.locality, country: country),
            clean(mark.subAdministrativeArea, country: country),
            clean(mark.administrativeArea, country: country),
        ]
        var parts: [String] = []
        for item in raw {
            guard let item, !parts.contains(item) else { continue }
            parts.append(item)
        }
        let zh = Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") == true
        let line = parts.joined(separator: zh ? "" : ", ")
        return line.count >= 4 ? line : nil
    }

    /// 去掉空白、国家名和纯数字。
    private func clean(_ raw: String?, country: String) -> String? {
        let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if text.isEmpty || text == country { return nil }
        if text.range(of: #"^-?\d+(\.\d+)?$"#, options: .regularExpression) != nil { return nil }
        return text
    }

    /// 收到定位点后结束等待。
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finishFix(locations.last)
    }

    /// 定位失败处理。
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finishFix(nil)
    }

    /// 授权变化后放行等待中的解析。
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        guard status != .notDetermined else { return }
        finishAuth()
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            onAuthorized?()
        }
    }
}
