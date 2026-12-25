import Foundation

/// 示例里的提示文案。
enum SampleStrings {
    /// 发送回调提示，带成品路径。
    static func send(_ path: String) -> String {
        String(format: text("zl_wm_sample_send"), path)
    }

    /// 发布回调提示，带成品路径。
    static func publish(_ path: String) -> String {
        String(format: text("zl_wm_sample_publish"), path)
    }

    /// 返回回调提示。
    static var closed: String { text("zl_wm_sample_closed") }

    /// 从示例包取本地化串。
    private static func text(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }
}
