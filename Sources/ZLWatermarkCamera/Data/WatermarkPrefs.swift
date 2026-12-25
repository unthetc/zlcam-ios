import Foundation

/// 水印偏好。
final class WatermarkPrefs {
    private let defaults: UserDefaults
    private let centerAnchor: Float = 0.5
    private let centerFlag = "anchor_center_v1"

    /// 打开本库独立的偏好域。
    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults(suiteName: "zl_watermark_camera_prefs") ?? .standard
    }

    /// 读取自定义文案。
    func customLine(ownerKey: String) -> String {
        defaults.string(forKey: key("custom", ownerKey)) ?? ""
    }

    /// 保存自定义文案。
    func setCustomLine(ownerKey: String, value: String) {
        defaults.set(value, forKey: key("custom", ownerKey))
    }

    /// 地点行是否开启，默认开。
    func locationEnabled(ownerKey: String) -> Bool {
        if defaults.object(forKey: key("loc", ownerKey)) == nil { return true }
        return defaults.bool(forKey: key("loc", ownerKey))
    }

    /// 保存地点开关。
    func setLocationEnabled(ownerKey: String, enabled: Bool) {
        defaults.set(enabled, forKey: key("loc", ownerKey))
    }

    /// 角标是否开启，默认关。
    func logoEnabled(ownerKey: String) -> Bool {
        defaults.bool(forKey: key("logo", ownerKey))
    }

    /// 保存角标开关。
    func setLogoEnabled(ownerKey: String, enabled: Bool) {
        defaults.set(enabled, forKey: key("logo", ownerKey))
    }

    /// 读取皮肤。
    func skinId(ownerKey: String) -> WatermarkSkinId {
        WatermarkSkinId.fromId(defaults.string(forKey: key("skin", ownerKey)))
    }

    /// 保存皮肤 id。
    func setSkinId(ownerKey: String, skin: WatermarkSkinId) {
        defaults.set(skin.id, forKey: key("skin", ownerKey))
    }

    /// 读取水平锚点。
    func anchorX(ownerKey: String) -> Float {
        ensureCenterMigration(ownerKey: ownerKey)
        return clamp(defaults.object(forKey: key("ax", ownerKey)) as? Float ?? centerAnchor)
    }

    /// 读取垂直锚点。
    func anchorY(ownerKey: String) -> Float {
        ensureCenterMigration(ownerKey: ownerKey)
        return clamp(defaults.object(forKey: key("ay", ownerKey)) as? Float ?? centerAnchor)
    }

    /// 松手后写入锚点。
    func setAnchor(ownerKey: String, x: Float, y: Float) {
        defaults.set(clamp(x), forKey: key("ax", ownerKey))
        defaults.set(clamp(y), forKey: key("ay", ownerKey))
        defaults.set(true, forKey: key(centerFlag, ownerKey))
    }

    /// 迁移旧锚点。
    private func ensureCenterMigration(ownerKey: String) {
        let flag = key(centerFlag, ownerKey)
        if defaults.object(forKey: flag) != nil { return }
        defaults.set(centerAnchor, forKey: key("ax", ownerKey))
        defaults.set(centerAnchor, forKey: key("ay", ownerKey))
        defaults.set(true, forKey: flag)
    }

    /// 把锚点限制在 0...1。
    private func clamp(_ value: Float) -> Float {
        min(max(value, 0), 1)
    }

    /// 拼接带 owner 的键。
    private func key(_ prefix: String, _ ownerKey: String) -> String {
        "\(prefix)_\(ownerKey)"
    }
}
