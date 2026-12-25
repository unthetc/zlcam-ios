import Foundation

/// 结果页回调。
public struct WatermarkCameraCallbacks {
    public var onSendChat: (String) -> Void
    public var onPublish: (String) -> Void
    public var onSavedToAlbum: () -> Void
    public var onSaveAlbumFailed: () -> Void
    public var onBakeFailed: () -> Void

    /// 组装结果回调。
    public init(
        onSendChat: @escaping (String) -> Void,
        onPublish: @escaping (String) -> Void = { _ in },
        onSavedToAlbum: @escaping () -> Void = {},
        onSaveAlbumFailed: @escaping () -> Void = {},
        onBakeFailed: @escaping () -> Void = {}
    ) {
        self.onSendChat = onSendChat
        self.onPublish = onPublish
        self.onSavedToAlbum = onSavedToAlbum
        self.onSaveAlbumFailed = onSaveAlbumFailed
        self.onBakeFailed = onBakeFailed
    }
}
