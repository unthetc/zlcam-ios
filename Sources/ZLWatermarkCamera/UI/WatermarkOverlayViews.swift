import SwiftUI
import UIKit

/// 可拖动预览层。
struct DraggableWatermark: View {
    @ObservedObject var model: ZlWatermarkCameraController
    /** 地点预览占位。 */
    let locationHint: String?
    @State private var dragging = false
    @State private var dragX: CGFloat = 0.5
    @State private var dragY: CGFloat = 0.5
    @State private var dragOriginX: CGFloat = 0.5
    @State private var dragOriginY: CGFloat = 0.5
    @State private var overlay: UIImage?
    @State private var overlayToken: String = ""

    /// 水印叠加图。
    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let overlay {
                    Image(uiImage: overlay)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .id(overlayToken)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(dragGesture(area: geo.size))
            .onAppear { redraw(size: geo.size) }
            .onChange(of: geo.size) { redraw(size: $0) }
            .onChange(of: model.state.skinId) { _ in
                dragging = false
                redraw(size: geo.size)
            }
            .onChange(of: model.state.timeLine) { _ in redraw(size: geo.size) }
            .onChange(of: model.state.locationLine) { _ in redraw(size: geo.size) }
            .onChange(of: model.state.weatherLine) { _ in redraw(size: geo.size) }
            .onChange(of: model.state.customLine) { _ in redraw(size: geo.size) }
            .onChange(of: model.state.logoEnabled) { _ in redraw(size: geo.size) }
            .onChange(of: model.state.locationEnabled) { _ in redraw(size: geo.size) }
            .onChange(of: model.state.anchorX) { _ in
                guard !dragging else { return }
                redraw(size: geo.size)
            }
            .onChange(of: model.state.anchorY) { _ in
                guard !dragging else { return }
                redraw(size: geo.size)
            }
            .onChange(of: locationHint) { _ in redraw(size: geo.size) }
            .onChange(of: dragFingerprint) { _ in
                guard dragging else { return }
                redraw(size: geo.size)
            }
        }
    }

    /// 拖动时重绘。
    private var dragFingerprint: String {
        String(format: "%.4f_%.4f_%d", dragX, dragY, dragging ? 1 : 0)
    }

    /// 拖动水印卡。
    private func dragGesture(area: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                if !dragging {
                    dragging = true
                    dragOriginX = model.state.anchorX
                    dragOriginY = model.state.anchorY
                }
                let nextX = dragOriginX + value.translation.width / max(area.width, 1)
                let nextY = dragOriginY + value.translation.height / max(area.height, 1)
                dragX = min(max(nextX, 0), 1)
                dragY = min(max(nextY, 0), 1)
            }
            .onEnded { _ in
                guard dragging else { return }
                model.commitAnchor(x: dragX, y: dragY)
                dragging = false
            }
    }

    /// 重绘水印。
    private func redraw(size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        var meta = model.previewMeta(
            anchorX: dragging ? dragX : nil,
            anchorY: dragging ? dragY : nil
        )
        if meta.locationLine == nil, let locationHint {
            meta.locationLine = locationHint
        }
        let token = [
            meta.skinId.id,
            meta.timeLine,
            meta.locationLine ?? "",
            meta.weatherLine ?? "",
            meta.customLine ?? "",
            meta.logoEnabled ? "1" : "0",
            locationHint ?? "0",
            String(format: "%.3f_%.3f", meta.anchorX, meta.anchorY),
            String(format: "%.0fx%.0f", size.width, size.height),
        ].joined(separator: "|")
        if token == overlayToken, overlay != nil, !dragging { return }
        overlayToken = token
        overlay = SkinRenderer.renderOverlay(
            meta: meta,
            size: size,
            scale: min(UIScreen.main.scale, 2)
        )
    }
}
