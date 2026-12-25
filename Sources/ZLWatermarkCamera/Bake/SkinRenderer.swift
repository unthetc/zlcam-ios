import UIKit

/// 在已正向的全图像素上绘制四套皮肤。
enum SkinRenderer {
    private static let classicMaxRatio: CGFloat = 0.80
    private static let filmMaxRatio: CGFloat = 0.96

    /// 随长边缩放的字号与边距。
    private struct EdgeMetrics {
        let textSize: CGFloat
        let lineGap: CGFloat
        let pad: CGFloat
        let barPadH: CGFloat
        let barPadV: CGFloat
    }

    /// 按皮肤绘制水印。
    static func draw(meta: WatermarkMeta, width: CGFloat, height: CGFloat) {
        guard width > 1, height > 1 else { return }
        switch meta.skinId {
        case .classic:
            drawClassic(meta, width: width, height: height)
        case .film:
            drawFilm(meta, width: width, height: height)
        case .stamp:
            drawStamp(meta, width: width, height: height)
        case .badge:
            drawBadge(meta, width: width, height: height)
        }
    }

    /// 透明画布上按锚点绘制水印。
    static func renderOverlay(meta: WatermarkMeta, size: CGSize, scale: CGFloat = UIScreen.main.scale) -> UIImage {
        let w = max(size.width, 1)
        let h = max(size.height, 1)
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(scale, 1)
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format).image { _ in
            UIColor.clear.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: w, height: h))
            draw(meta: meta, width: w, height: h)
        }
    }

    /// 按图像长边计算字号与边距。
    private static func metrics(width: CGFloat, height: CGFloat) -> EdgeMetrics {
        let edge = max(width, height)
        return EdgeMetrics(
            textSize: max(edge * 0.032, 8),
            lineGap: edge * 0.011,
            pad: edge * 0.04,
            barPadH: edge * 0.018,
            barPadV: edge * 0.012
        )
    }

    /// 测量单行宽度。
    private static func measure(_ text: String, font: UIFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }

    /// 文本行高。
    private static func lineBox(_ font: UIFont) -> CGFloat {
        ceil(font.lineHeight)
    }

    /// 以字框顶边绘制。
    private static func drawLineTop(
        _ text: String,
        x: CGFloat,
        top: CGFloat,
        font: UIFont,
        color: UIColor
    ) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        (text as NSString).draw(at: CGPoint(x: x, y: top), withAttributes: attrs)
    }

    /// 基线转字框顶边。
    private static func drawLine(_ text: String, x: CGFloat, baseline: CGFloat, font: UIFont, color: UIColor) {
        drawLineTop(text, x: x, top: baseline - font.ascender, font: font, color: color)
    }

    /// 按宽度逐字折行。
    private static func wrap(_ text: String, font: UIFont, maxWidth: CGFloat) -> [String] {
        if text.isEmpty { return [] }
        if measure(text, font: font) <= maxWidth { return [text] }
        let chars = Array(text)
        var out: [String] = []
        var start = 0
        while start < chars.count {
            var end = start + 1
            while end <= chars.count {
                let slice = String(chars[start..<end])
                if measure(slice, font: font) > maxWidth { break }
                end += 1
            }
            let cut = max(end - 1, start + 1)
            out.append(String(chars[start..<cut]))
            start = cut
        }
        return out
    }

    /// 把多行正文按宽度折开。
    private static func wrappedText(_ meta: WatermarkMeta, font: UIFont, maxWidth: CGFloat) -> [String] {
        meta.textLines().flatMap { wrap($0, font: font, maxWidth: maxWidth) }
    }

    /// 计算锚点原点。
    private static func anchorOrigin(
        width: CGFloat,
        height: CGFloat,
        barW: CGFloat,
        barH: CGFloat,
        ax: CGFloat,
        ay: CGFloat,
        pad: CGFloat
    ) -> CGPoint {
        let clampedX = min(max(ax, 0), 1)
        let clampedY = min(max(ay, 0), 1)
        let left = pad + (width - 2 * pad - barW) * clampedX
        let top = pad + (height - 2 * pad - barH) * clampedY
        return CGPoint(x: left, y: top)
    }

    /// 填充圆角底并返回左上角。
    private static func placeBar(
        width: CGFloat,
        height: CGFloat,
        barW: CGFloat,
        barH: CGFloat,
        ax: CGFloat,
        ay: CGFloat,
        pad: CGFloat,
        radius: CGFloat,
        color: UIColor
    ) -> CGPoint {
        let origin = anchorOrigin(width: width, height: height, barW: barW, barH: barH, ax: ax, ay: ay, pad: pad)
        let rect = CGRect(x: origin.x, y: origin.y, width: barW, height: barH)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        color.setFill()
        path.fill()
        return origin
    }

    /// 绘制双圆环几何角标。
    private static func drawLogo(left: CGFloat, top: CGFloat, size: CGFloat) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        ctx.setStrokeColor(UIColor(white: 1, alpha: 0.9).cgColor)
        ctx.setLineWidth(max(1, size * 0.08))
        let cx = left + size * 0.55
        let cy = top + size * 0.55
        ctx.strokeEllipse(in: CGRect(x: cx - size * 0.32, y: cy - size * 0.32, width: size * 0.64, height: size * 0.64))
        ctx.strokeEllipse(in: CGRect(x: cx - size * 0.12, y: cy - size * 0.12, width: size * 0.24, height: size * 0.24))
        ctx.restoreGState()
    }

    /// 系统字体，可选加粗。
    private static func font(size: CGFloat, bold: Bool) -> UIFont {
        bold ? .boldSystemFont(ofSize: size) : .systemFont(ofSize: size)
    }

    /// 解析颜色。
    private static func argb(_ hex: UInt32) -> UIColor {
        let a = CGFloat((hex >> 24) & 0xFF) / 255
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }

    /// 经典皮肤。
    private static func drawClassic(_ meta: WatermarkMeta, width: CGFloat, height: CGFloat) {
        let m = metrics(width: width, height: height)
        let textFont = font(size: m.textSize, bold: true)
        let step = lineBox(textFont)
        let maxContentW = width * classicMaxRatio - m.barPadH * 2
        let lines = wrappedText(meta, font: textFont, maxWidth: max(maxContentW, m.textSize))
        if lines.isEmpty && !meta.logoEnabled { return }
        var maxLineW: CGFloat = 0
        for line in lines { maxLineW = max(maxLineW, measure(line, font: textFont)) }
        let logoSlot: CGFloat = meta.logoEnabled ? m.textSize * 1.6 : 0
        let blockH = lines.isEmpty
            ? max(logoSlot, step)
            : CGFloat(lines.count) * step + CGFloat(max(lines.count - 1, 0)) * m.lineGap
        let natural = max(maxLineW, meta.logoEnabled ? logoSlot * 0.8 : 0) + m.barPadH * 2 + logoSlot
        let barW = min(natural, width * classicMaxRatio)
        let barH = blockH + m.barPadV * 2
        let origin = placeBar(
            width: width,
            height: height,
            barW: barW,
            barH: barH,
            ax: meta.anchorX,
            ay: meta.anchorY,
            pad: m.pad,
            radius: m.barPadV * 1.2,
            color: argb(0x9900_0000)
        )
        if meta.logoEnabled {
            drawLogo(left: origin.x + m.barPadH * 0.3, top: origin.y + m.barPadV * 0.2, size: logoSlot)
        }
        var top = origin.y + m.barPadV
        let x = origin.x + m.barPadH + logoSlot
        for line in lines {
            drawLineTop(line, x: x, top: top, font: textFont, color: .white)
            top += step + m.lineGap
        }
    }

    /// 字幕皮肤。
    private static func drawFilm(_ meta: WatermarkMeta, width: CGFloat, height: CGFloat) {
        let m = metrics(width: width, height: height)
        let timeFont = font(size: m.textSize * 1.05, bold: true)
        let bodyFont = font(size: m.textSize * 0.92, bold: false)
        let metaFont = font(size: m.textSize * 0.82, bold: false)
        let metaColor = argb(0xCCFF_FFFF)
        let timeStep = lineBox(timeFont)
        let bodyStep = lineBox(bodyFont)
        let barW = min(width * filmMaxRatio, width - m.pad * 2)
        let contentW = max(barW - m.barPadH * 2.4, m.textSize)
        let locLines = meta.locationLine.map { wrap($0, font: bodyFont, maxWidth: contentW) } ?? []
        let capLines = meta.customLine.map { wrap($0, font: bodyFont, maxWidth: contentW) } ?? []
        let locBlock = locLines.isEmpty
            ? 0
            : CGFloat(locLines.count) * bodyStep + CGFloat(max(locLines.count - 1, 0)) * m.lineGap * 0.6
        let capBlock = capLines.isEmpty ? 0 : m.lineGap + CGFloat(capLines.count) * bodyStep
        let barH = m.barPadV * 2.2 + timeStep
            + (locBlock > 0 ? m.lineGap * 0.8 + locBlock : 0)
            + capBlock
        let origin = placeBar(
            width: width,
            height: height,
            barW: barW,
            barH: barH,
            ax: meta.anchorX,
            ay: meta.anchorY,
            pad: m.pad,
            radius: m.barPadV * 0.6,
            color: argb(0xCC00_0000)
        )
        let hairW = max(1.5, m.textSize * 0.04)
        let hair = UIBezierPath()
        hair.move(to: CGPoint(x: origin.x + m.barPadH, y: origin.y + hairW))
        hair.addLine(to: CGPoint(x: origin.x + barW - m.barPadH, y: origin.y + hairW))
        argb(0x66FF_FFFF).setStroke()
        hair.lineWidth = hairW
        hair.stroke()
        let x0 = origin.x + m.barPadH * 1.2
        var top = origin.y + m.barPadV * 1.15
        drawLineTop(meta.timeLine, x: x0, top: top, font: timeFont, color: .white)
        let logoSize = m.textSize * 1.2
        var rightLimit = origin.x + barW - m.barPadH * 1.2
        if meta.logoEnabled {
            drawLogo(left: rightLimit - logoSize, top: origin.y + m.barPadV * 0.35, size: logoSize)
            rightLimit -= logoSize + m.barPadH * 0.4
        }
        if let weather = meta.weatherLine, !weather.isEmpty {
            let ww = measure(weather, font: metaFont)
            drawLineTop(weather, x: rightLimit - ww, top: top, font: metaFont, color: metaColor)
        }
        top += timeStep
        for line in locLines {
            top += m.lineGap * 0.85
            drawLineTop(line, x: x0, top: top, font: bodyFont, color: .white)
            top += bodyStep
        }
        for line in capLines {
            top += m.lineGap * 0.7
            drawLineTop(line, x: x0, top: top, font: bodyFont, color: .white)
            top += bodyStep
        }
    }

    /// 印章皮肤。
    private static func drawStamp(_ meta: WatermarkMeta, width: CGFloat, height: CGFloat) {
        let m = metrics(width: width, height: height)
        let sealSize = min(width, height) * 0.22
        let seal = argb(0xFFC6_2828)
        let clockFont = font(size: sealSize * 0.22, bold: true)
        let dateFont = font(size: sealSize * 0.11, bold: false)
        let coordFont = UIFont.monospacedSystemFont(ofSize: m.textSize * 0.72, weight: .regular)
        let locFont = font(size: m.textSize * 0.78, bold: false)
        let coordStep = lineBox(coordFont)
        let locStep = lineBox(locFont)
        let maxBlock = min(width * classicMaxRatio, width - m.pad * 2)
        let coords = meta.coordLine()
        let weather = trimmed(meta.weatherLine)
        let caption = trimmed(meta.customLine)
        let location = trimmed(meta.locationLine)
        var preferred = sealSize
        if let coords { preferred = max(preferred, measure(coords, font: coordFont)) }
        if let weather { preferred = max(preferred, measure(weather, font: locFont)) }
        if let caption { preferred = max(preferred, measure(caption, font: locFont)) }
        if let location { preferred = max(preferred, measure(location, font: locFont)) }
        let blockW = min(preferred, maxBlock)
        let locLines = Array((location.map { wrap($0, font: locFont, maxWidth: blockW) } ?? []).prefix(3))
        var below: CGFloat = 0
        if coords != nil { below += coordStep + m.lineGap }
        if !locLines.isEmpty {
            below += CGFloat(locLines.count) * locStep + CGFloat(max(locLines.count - 1, 0)) * m.lineGap * 0.45
        }
        if weather != nil { below += (below > 0 ? m.lineGap * 0.45 : 0) + locStep }
        if caption != nil { below += m.lineGap * 0.45 + locStep }
        let blockH = sealSize + m.lineGap + below
        let origin = anchorOrigin(
            width: width,
            height: height,
            barW: blockW,
            barH: blockH,
            ax: meta.anchorX,
            ay: meta.anchorY,
            pad: m.pad
        )
        let plate = CGRect(
            x: origin.x - m.barPadH * 0.4,
            y: origin.y - m.barPadV * 0.3,
            width: blockW + m.barPadH * 0.8,
            height: blockH + m.barPadV * 0.5
        )
        let platePath = UIBezierPath(roundedRect: plate, cornerRadius: m.barPadV)
        argb(0x6600_0000).setFill()
        platePath.fill()
        let cx = origin.x + blockW / 2
        let cy = origin.y + sealSize / 2
        strokeRing(cx: cx, cy: cy, radius: sealSize * 0.42, width: sealSize * 0.045, color: seal)
        strokeRing(cx: cx, cy: cy, radius: sealSize * 0.36, width: sealSize * 0.045, color: seal)
        let clock = meta.clockPart()
        let clockW = measure(clock, font: clockFont)
        drawLine(clock, x: cx - clockW / 2, baseline: cy + clockFont.pointSize * 0.35, font: clockFont, color: seal)
        if let date = meta.datePart() {
            let dw = measure(date, font: dateFont)
            drawLine(date, x: cx - dw / 2, baseline: cy - sealSize * 0.12, font: dateFont, color: seal)
        }
        var top = origin.y + sealSize + m.lineGap * 1.2
        let locColor = argb(0xEEFF_FFFF)
        if let coords {
            let cw = measure(coords, font: coordFont)
            drawLineTop(coords, x: origin.x + (blockW - cw) / 2, top: top, font: coordFont, color: argb(0xDDFF_FFFF))
            top += coordStep + m.lineGap
        }
        for (index, line) in locLines.enumerated() {
            if index > 0 { top += m.lineGap * 0.45 }
            let lw = measure(line, font: locFont)
            drawLineTop(line, x: origin.x + (blockW - lw) / 2, top: top, font: locFont, color: locColor)
            top += locStep
        }
        if let weather {
            top += m.lineGap * 0.45
            let ww = measure(weather, font: locFont)
            drawLineTop(weather, x: origin.x + (blockW - ww) / 2, top: top, font: locFont, color: locColor)
            top += locStep
        }
        if let caption {
            top += m.lineGap * 0.45
            let cw = measure(caption, font: locFont)
            drawLineTop(caption, x: origin.x + (blockW - cw) / 2, top: top, font: locFont, color: locColor)
        }
        if meta.logoEnabled {
            drawLogo(left: origin.x + blockW - m.textSize * 1.3, top: origin.y, size: m.textSize * 1.2)
        }
    }

    /// 双栏工牌。
    private static func drawBadge(_ meta: WatermarkMeta, width: CGFloat, height: CGFloat) {
        let m = metrics(width: width, height: height)
        let clock = meta.clockPart()
        let date = meta.datePart()
        let weather = trimmed(meta.weatherLine)
        let clockFont = font(size: m.textSize * 1.85, bold: true)
        let dateFont = font(size: m.textSize * 0.78, bold: false)
        let bodyFont = font(size: m.textSize * 0.88, bold: false)
        let metaFont = font(size: m.textSize * 0.8, bold: false)
        let dateStep = lineBox(dateFont)
        let clockStep = lineBox(clockFont)
        let metaStep = lineBox(metaFont)
        let bodyStep = lineBox(bodyFont)
        let gapDateClock = m.lineGap * 0.35
        let gapClockWeather = m.lineGap * 0.55
        let gapLoc = m.lineGap * 0.45
        let gapCap = m.lineGap * 0.4
        let dateW = date.map { measure($0, font: dateFont) } ?? 0
        let weatherW = weather.map { measure($0, font: metaFont) } ?? 0
        // 左栏取三行最宽。
        let leftColW = max(measure(clock, font: clockFont), dateW, weatherW) + m.barPadH * 1.6
        let rightBudget = width * classicMaxRatio - leftColW - m.textSize * 0.35 - m.barPadH * 2.2
        var rightContentW = max(rightBudget, m.textSize * 5)
        let idealW = leftColW + m.textSize * 0.35 + rightContentW + m.barPadH * 2.2
        let barW = min(idealW, width * classicMaxRatio)
        if idealW > barW + 0.5 {
            rightContentW = max(barW - leftColW - m.textSize * 0.35 - m.barPadH * 2.2, m.textSize * 4)
        }
        let locLines = Array((meta.locationLine.map { wrap($0, font: bodyFont, maxWidth: rightContentW) } ?? []).prefix(4))
        let capLines = Array((meta.customLine.map { wrap($0, font: bodyFont, maxWidth: rightContentW) } ?? []).prefix(2))
        var leftH: CGFloat = 0
        if date != nil { leftH += dateStep + gapDateClock }
        leftH += clockStep
        if weather != nil { leftH += gapClockWeather + metaStep }
        var rightH: CGFloat = 0
        if !locLines.isEmpty {
            rightH += CGFloat(locLines.count) * bodyStep + CGFloat(locLines.count - 1) * gapLoc
        }
        if !capLines.isEmpty {
            rightH += (locLines.isEmpty ? 0 : gapCap) + CGFloat(capLines.count) * bodyStep
                + CGFloat(capLines.count - 1) * gapCap
        }
        let barH = max(leftH, rightH) + m.barPadV * 2.4
        let origin = placeBar(
            width: width,
            height: height,
            barW: barW,
            barH: barH,
            ax: meta.anchorX,
            ay: meta.anchorY,
            pad: m.pad,
            radius: m.barPadV * 1.6,
            color: argb(0xB800_0000)
        )
        let dividerX = origin.x + leftColW + m.barPadH * 0.3
        let div = UIBezierPath()
        div.move(to: CGPoint(x: dividerX, y: origin.y + m.barPadV * 0.9))
        div.addLine(to: CGPoint(x: dividerX, y: origin.y + barH - m.barPadV * 0.9))
        argb(0x44FF_FFFF).setStroke()
        div.lineWidth = max(1.5, m.textSize * 0.05)
        div.stroke()
        var topL = origin.y + m.barPadV * 1.1
        let xL = origin.x + m.barPadH * 1.1
        if let date {
            drawLineTop(date, x: xL, top: topL, font: dateFont, color: argb(0xCCFF_FFFF))
            topL += dateStep + gapDateClock
        }
        drawLineTop(clock, x: xL, top: topL, font: clockFont, color: .white)
        topL += clockStep
        if let weather {
            topL += gapClockWeather
            drawLineTop(weather, x: xL, top: topL, font: metaFont, color: argb(0xBBFF_FFFF))
        }
        var topR = origin.y + m.barPadV * 1.15
        let xR = dividerX + m.barPadH * 1.1
        if meta.logoEnabled {
            drawLogo(left: origin.x + barW - m.textSize * 1.5, top: origin.y + m.barPadV * 0.3, size: m.textSize * 1.2)
        }
        for (index, line) in locLines.enumerated() {
            if index > 0 { topR += gapLoc }
            drawLineTop(line, x: xR, top: topR, font: bodyFont, color: .white)
            topR += bodyStep
        }
        for line in capLines {
            topR += gapCap
            drawLineTop(line, x: xR, top: topR, font: bodyFont, color: .white)
            topR += bodyStep
        }
    }

    /// 描一圈圆环。
    private static func strokeRing(cx: CGFloat, cy: CGFloat, radius: CGFloat, width: CGFloat, color: UIColor) {
        let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
        let path = UIBezierPath(ovalIn: rect)
        path.lineWidth = width
        color.setStroke()
        path.stroke()
    }

    /// 去掉空白。
    private static func trimmed(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}
