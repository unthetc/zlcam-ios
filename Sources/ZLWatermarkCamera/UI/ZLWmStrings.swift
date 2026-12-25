import Foundation

/// 库内文案。
enum ZLWmStrings {
    static var title: String { text("zl_wm_title") }
    static var toolText: String { text("zl_wm_tool_text") }
    static var toolLocation: String { text("zl_wm_tool_location") }
    static var toolFlip: String { text("zl_wm_tool_flip") }
    static var toolSkin: String { text("zl_wm_tool_skin") }
    static var toolLogo: String { text("zl_wm_tool_logo") }
    static var customTitle: String { text("zl_wm_custom_title") }
    static var customHint: String { text("zl_wm_custom_hint") }
    static var confirm: String { text("zl_wm_confirm") }
    static var retake: String { text("zl_wm_retake") }
    static var sendChat: String { text("zl_wm_send_chat") }
    static var publish: String { text("zl_wm_publish") }
    static var saveAlbum: String { text("zl_wm_save_album") }
    static var needCamera: String { text("zl_wm_need_camera") }
    static var goSettings: String { text("zl_wm_go_settings") }
    static var cancel: String { text("zl_wm_cancel") }
    static var saved: String { text("zl_wm_saved") }
    static var saveFailed: String { text("zl_wm_save_failed") }
    static var bakeFailed: String { text("zl_wm_bake_failed") }
    static var skinClassic: String { text("zl_wm_skin_a") }
    static var skinFilm: String { text("zl_wm_skin_film") }
    static var skinStamp: String { text("zl_wm_skin_stamp") }
    static var skinBadge: String { text("zl_wm_skin_badge") }
    static var locating: String { text("zl_wm_locating") }
    static var locationUnavailable: String { text("zl_wm_location_unavailable") }
    static var coordsPending: String { text("zl_wm_coords_pending") }
    static var cameraUnavailable: String { text("zl_wm_camera_unavailable") }
    static var back: String { text("zl_wm_back") }
    static var shutter: String { text("zl_wm_shutter") }

    /// 文案字数，形如 3/20。
    static func charCount(current: Int, max: Int) -> String {
        String(format: text("zl_wm_char_count"), current, max)
    }

    /// 皮肤芯片标题。
    static func skinTitle(_ skin: WatermarkSkinId) -> String {
        switch skin {
        case .classic: return skinClassic
        case .film: return skinFilm
        case .stamp: return skinStamp
        case .badge: return skinBadge
        }
    }

    /// 从库资源包取本地化串。
    private static func text(_ key: String) -> String {
        NSLocalizedString(key, bundle: resourceBundle, value: key, comment: "")
    }

    /// 解析资源包。
    private static var resourceBundle: Bundle {
        #if SWIFT_PACKAGE
        .module
        #else
        Bundle(for: ZLWmBundleToken.self)
        #endif
    }
}

/// 定位资源包。
private final class ZLWmBundleToken {}

