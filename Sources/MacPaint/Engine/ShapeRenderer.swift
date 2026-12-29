import Foundation
import CoreGraphics
import SwiftUI

/// Renders all 23 Windows 10 MS Paint shapes into a CGPath (for both Canvas rendering and Ribbon icons).
enum ShapeRenderer {

    static func path(for shape: ShapeType, in rect: CGRect) -> CGPath {
        let p = CGMutablePath()
        let x = rect.minX
        let y = rect.minY
        let w = rect.width
        let h = rect.height
        let cx = rect.midX
        let cy = rect.midY

        switch shape {
        case .line:
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x + w, y: y + h))

        case .curve:
            p.move(to: CGPoint(x: x, y: y + h * 0.75))
            p.addCurve(
                to: CGPoint(x: x + w, y: y + h * 0.25),
                control1: CGPoint(x: x + w * 0.35, y: y),
                control2: CGPoint(x: x + w * 0.65, y: y + h)
            )

        case .oval:
            p.addEllipse(in: rect)

        case .rectangle:
            p.addRect(rect)

        case .roundedRectangle:
            let radius = min(abs(w), abs(h)) * 0.22
            p.addRoundedRect(in: rect.standardized, cornerWidth: radius, cornerHeight: radius)

        case .polygon:
            // Default icon representation (L-shaped polygon like Win10 Paint icon)
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x + w * 0.45, y: y))
            p.addLine(to: CGPoint(x: x + w * 0.45, y: y + h * 0.45))
            p.addLine(to: CGPoint(x: x + w, y: y + h * 0.45))
            p.addLine(to: CGPoint(x: x + w, y: y + h))
            p.addLine(to: CGPoint(x: x, y: y + h))
            p.closeSubpath()

        case .triangle:
            p.move(to: CGPoint(x: cx, y: y))
            p.addLine(to: CGPoint(x: x + w, y: y + h))
            p.addLine(to: CGPoint(x: x, y: y + h))
            p.closeSubpath()

        case .rightTriangle:
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x + w, y: y + h))
            p.addLine(to: CGPoint(x: x, y: y + h))
            p.closeSubpath()

        case .diamond:
            p.move(to: CGPoint(x: cx, y: y))
            p.addLine(to: CGPoint(x: x + w, y: cy))
            p.addLine(to: CGPoint(x: cx, y: y + h))
            p.addLine(to: CGPoint(x: x, y: cy))
            p.closeSubpath()

        case .pentagon:
            addRegularPolygon(to: p, sides: 5, in: rect, startAngle: -.pi / 2)

        case .hexagon:
            addRegularPolygon(to: p, sides: 6, in: rect, startAngle: -.pi / 2)

        case .rightArrow:
            p.move(to: CGPoint(x: x, y: y + h * 0.27))
            p.addLine(to: CGPoint(x: x + w * 0.52, y: y + h * 0.27))
            p.addLine(to: CGPoint(x: x + w * 0.52, y: y))
            p.addLine(to: CGPoint(x: x + w, y: cy))
            p.addLine(to: CGPoint(x: x + w * 0.52, y: y + h))
            p.addLine(to: CGPoint(x: x + w * 0.52, y: y + h * 0.73))
            p.addLine(to: CGPoint(x: x, y: y + h * 0.73))
            p.closeSubpath()

        case .leftArrow:
            p.move(to: CGPoint(x: x + w, y: y + h * 0.27))
            p.addLine(to: CGPoint(x: x + w * 0.48, y: y + h * 0.27))
            p.addLine(to: CGPoint(x: x + w * 0.48, y: y))
            p.addLine(to: CGPoint(x: x, y: cy))
            p.addLine(to: CGPoint(x: x + w * 0.48, y: y + h))
            p.addLine(to: CGPoint(x: x + w * 0.48, y: y + h * 0.73))
            p.addLine(to: CGPoint(x: x + w, y: y + h * 0.73))
            p.closeSubpath()

        case .upArrow:
            p.move(to: CGPoint(x: x + w * 0.27, y: y + h))
            p.addLine(to: CGPoint(x: x + w * 0.27, y: y + h * 0.48))
            p.addLine(to: CGPoint(x: x, y: y + h * 0.48))
            p.addLine(to: CGPoint(x: cx, y: y))
            p.addLine(to: CGPoint(x: x + w, y: y + h * 0.48))
            p.addLine(to: CGPoint(x: x + w * 0.73, y: y + h * 0.48))
            p.addLine(to: CGPoint(x: x + w * 0.73, y: y + h))
            p.closeSubpath()

        case .downArrow:
            p.move(to: CGPoint(x: x + w * 0.27, y: y))
            p.addLine(to: CGPoint(x: x + w * 0.27, y: y + h * 0.52))
            p.addLine(to: CGPoint(x: x, y: y + h * 0.52))
            p.addLine(to: CGPoint(x: cx, y: y + h))
            p.addLine(to: CGPoint(x: x + w, y: y + h * 0.52))
            p.addLine(to: CGPoint(x: x + w * 0.73, y: y + h * 0.52))
            p.addLine(to: CGPoint(x: x + w * 0.73, y: y))
            p.closeSubpath()

        case .fourPointStar:
            addStar(to: p, points: 4, innerRatio: 0.32, in: rect)

        case .fivePointStar:
            addStar(to: p, points: 5, innerRatio: 0.38, in: rect)

        case .sixPointStar:
            addStar(to: p, points: 6, innerRatio: 0.55, in: rect)

        case .roundedRectCallout:
            let bodyH = h * 0.74
            let r = min(abs(w), abs(bodyH)) * 0.18
            p.move(to: CGPoint(x: x + r, y: y))
            p.addLine(to: CGPoint(x: x + w - r, y: y))
            p.addQuadCurve(to: CGPoint(x: x + w, y: y + r), control: CGPoint(x: x + w, y: y))
            p.addLine(to: CGPoint(x: x + w, y: y + bodyH - r))
            p.addQuadCurve(to: CGPoint(x: x + w - r, y: y + bodyH), control: CGPoint(x: x + w, y: y + bodyH))
            p.addLine(to: CGPoint(x: x + w * 0.40, y: y + bodyH))
            p.addLine(to: CGPoint(x: x + w * 0.20, y: y + h))
            p.addLine(to: CGPoint(x: x + w * 0.25, y: y + bodyH))
            p.addLine(to: CGPoint(x: x + r, y: y + bodyH))
            p.addQuadCurve(to: CGPoint(x: x, y: y + bodyH - r), control: CGPoint(x: x, y: y + bodyH))
            p.addLine(to: CGPoint(x: x, y: y + r))
            p.addQuadCurve(to: CGPoint(x: x + r, y: y), control: CGPoint(x: x, y: y))
            p.closeSubpath()

        case .ovalCallout:
            let bodyRect = CGRect(x: x, y: y, width: w, height: h * 0.76)
            p.addEllipse(in: bodyRect)
            // Tail
            p.move(to: CGPoint(x: x + w * 0.25, y: y + h * 0.68))
            p.addLine(to: CGPoint(x: x + w * 0.15, y: y + h))
            p.addLine(to: CGPoint(x: x + w * 0.42, y: y + h * 0.74))
            p.closeSubpath()

        case .cloudCallout:
            let bw = w
            let bh = h * 0.74
            p.move(to: CGPoint(x: x + bw * 0.22, y: y + bh * 0.78))
            p.addCurve(to: CGPoint(x: x + bw * 0.08, y: y + bh * 0.42),
                       control1: CGPoint(x: x + bw * 0.02, y: y + bh * 0.78),
                       control2: CGPoint(x: x, y: y + bh * 0.56))
            p.addCurve(to: CGPoint(x: x + bw * 0.34, y: y + bh * 0.14),
                       control1: CGPoint(x: x + bw * 0.06, y: y + bh * 0.18),
                       control2: CGPoint(x: x + bw * 0.22, y: y + bh * 0.06))
            p.addCurve(to: CGPoint(x: x + bw * 0.70, y: y + bh * 0.16),
                       control1: CGPoint(x: x + bw * 0.42, y: y - bh * 0.02),
                       control2: CGPoint(x: x + bw * 0.64, y: y - bh * 0.02))
            p.addCurve(to: CGPoint(x: x + bw * 0.94, y: y + bh * 0.48),
                       control1: CGPoint(x: x + bw * 0.88, y: y + bh * 0.14),
                       control2: CGPoint(x: x + bw * 1.0, y: y + bh * 0.30))
            p.addCurve(to: CGPoint(x: x + bw * 0.74, y: y + bh * 0.82),
                       control1: CGPoint(x: x + bw * 0.98, y: y + bh * 0.72),
                       control2: CGPoint(x: x + bw * 0.86, y: y + bh * 0.84))
            p.addCurve(to: CGPoint(x: x + bw * 0.22, y: y + bh * 0.78),
                       control1: CGPoint(x: x + bw * 0.58, y: y + bh * 0.94),
                       control2: CGPoint(x: x + bw * 0.34, y: y + bh * 0.92))
            p.closeSubpath()
            // Thought bubbles
            p.addEllipse(in: CGRect(x: x + bw * 0.22, y: y + h * 0.78, width: bw * 0.12, height: h * 0.11))
            p.addEllipse(in: CGRect(x: x + bw * 0.10, y: y + h * 0.90, width: bw * 0.08, height: h * 0.08))

        case .heart:
            p.move(to: CGPoint(x: cx, y: y + h))
            p.addCurve(
                to: CGPoint(x: x, y: y + h * 0.30),
                control1: CGPoint(x: x + w * 0.15, y: y + h * 0.75),
                control2: CGPoint(x: x, y: y + h * 0.55)
            )
            p.addCurve(
                to: CGPoint(x: cx, y: y + h * 0.24),
                control1: CGPoint(x: x, y: y),
                control2: CGPoint(x: x + w * 0.45, y: y)
            )
            p.addCurve(
                to: CGPoint(x: x + w, y: y + h * 0.30),
                control1: CGPoint(x: x + w * 0.55, y: y),
                control2: CGPoint(x: x + w, y: y)
            )
            p.addCurve(
                to: CGPoint(x: cx, y: y + h),
                control1: CGPoint(x: x + w, y: y + h * 0.55),
                control2: CGPoint(x: x + w * 0.85, y: y + h * 0.75)
            )
            p.closeSubpath()

        case .lightning:
            p.move(to: CGPoint(x: x + w * 0.40, y: y))
            p.addLine(to: CGPoint(x: x + w * 0.06, y: y + h * 0.32))
            p.addLine(to: CGPoint(x: x + w * 0.36, y: y + h * 0.42))
            p.addLine(to: CGPoint(x: x + w * 0.20, y: y + h * 0.64))
            p.addLine(to: CGPoint(x: x + w * 0.46, y: y + h * 0.72))
            p.addLine(to: CGPoint(x: x + w * 0.36, y: y + h))
            p.addLine(to: CGPoint(x: x + w * 0.94, y: y + h * 0.62))
            p.addLine(to: CGPoint(x: x + w * 0.64, y: y + h * 0.54))
            p.addLine(to: CGPoint(x: x + w * 0.86, y: y + h * 0.32))
            p.addLine(to: CGPoint(x: x + w * 0.58, y: y + h * 0.24))
            p.addLine(to: CGPoint(x: x + w * 0.74, y: y))
            p.closeSubpath()
        }

        return p
    }

    static func path(for active: ActiveShape) -> CGPath {
        switch active.type {
        case .line:
            let p = CGMutablePath()
            p.move(to: active.startPoint)
            p.addLine(to: active.endPoint)
            return p

        case .curve:
            let p = CGMutablePath()
            p.move(to: active.startPoint)
            p.addCurve(to: active.endPoint, control1: active.controlPoint1, control2: active.controlPoint2)
            return p

        case .polygon:
            let p = CGMutablePath()
            if let first = active.polygonPoints.first {
                p.move(to: first)
                for pt in active.polygonPoints.dropFirst() {
                    p.addLine(to: pt)
                }
                if active.polygonClosed {
                    p.closeSubpath()
                }
            }
            return p

        default:
            return path(for: active.type, in: active.rect)
        }
    }

    static func draw(
        activeShape: ActiveShape,
        in ctx: CGContext,
        outlineColor: RGBAColor,
        fillColor: RGBAColor,
        outlineStyle: ShapeMediumStyle,
        fillStyle: ShapeMediumStyle,
        lineWidth: CGFloat
    ) {
        let cgPath = path(for: activeShape)
        let effectiveOutline = activeShape.swappedColors ? fillColor : outlineColor
        let effectiveFill = activeShape.swappedColors ? outlineColor : fillColor

        ctx.saveGState()
        ctx.setShouldAntialias(true)
        ctx.setAllowsAntialiasing(true)

        // Fill (for closed shapes)
        if !activeShape.type.isOpenStrokeOnly && fillStyle != .none {
            ctx.saveGState()
            ctx.addPath(cgPath)
            ctx.clip()
            drawTexturedMedium(style: fillStyle, color: effectiveFill, bounds: cgPath.boundingBox, in: ctx)
            ctx.restoreGState()
        }

        // Outline
        if outlineStyle != .none {
            let strokeWidth = max(1, lineWidth)
            if outlineStyle == .solid || outlineStyle == .marker || outlineStyle == .watercolor {
                let strokeAlpha: CGFloat = alphaForStyle(outlineStyle)
                ctx.addPath(cgPath)
                ctx.setStrokeColor(effectiveOutline.nsColor.withAlphaComponent(strokeAlpha).cgColor)
                ctx.setLineWidth(strokeWidth)
                ctx.setLineJoin(.miter)
                ctx.setLineCap(.round)
                ctx.strokePath()
            } else {
                // Textured outline via stroked path clipping
                let stroked = cgPath.copy(
                    strokingWithWidth: strokeWidth,
                    lineCap: .round,
                    lineJoin: .miter,
                    miterLimit: 4
                )
                ctx.saveGState()
                ctx.addPath(stroked)
                ctx.clip()
                drawTexturedMedium(style: outlineStyle, color: effectiveOutline, bounds: stroked.boundingBox, in: ctx)
                ctx.restoreGState()
            }
        }

        ctx.restoreGState()
    }

    /// Renders procedural medium textures (Crayon, Oil, Natural Pencil, Watercolor, Marker, Solid) inside the clipped region.
    private static func drawTexturedMedium(style: ShapeMediumStyle, color: RGBAColor, bounds: CGRect, in ctx: CGContext) {
        guard !bounds.isEmpty else { return }
        switch style {
        case .none:
            return
        case .solid:
            ctx.setFillColor(color.cgColor)
            ctx.fill(bounds)
        case .marker:
            ctx.setFillColor(color.nsColor.withAlphaComponent(0.62).cgColor)
            ctx.fill(bounds)
        case .watercolor:
            ctx.setFillColor(color.nsColor.withAlphaComponent(0.38).cgColor)
            ctx.fill(bounds)
            // Soft mottled watercolor bands
            ctx.setFillColor(color.nsColor.withAlphaComponent(0.14).cgColor)
            let step: CGFloat = 10
            var y = floor(bounds.minY)
            while y < bounds.maxY {
                let h = step * 0.6
                ctx.fill(CGRect(x: bounds.minX, y: y, width: bounds.width, height: h))
                y += step * 1.4
            }
        case .oil:
            ctx.setFillColor(color.nsColor.withAlphaComponent(0.84).cgColor)
            ctx.fill(bounds)
            // Diagonal bristle streaks
            ctx.setStrokeColor(color.nsColor.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(1.5)
            var x = bounds.minX - bounds.height
            while x < bounds.maxX + bounds.height {
                ctx.move(to: CGPoint(x: x, y: bounds.minY))
                ctx.addLine(to: CGPoint(x: x + bounds.height * 0.35, y: bounds.maxY))
                x += 4
            }
            ctx.strokePath()
        case .crayon, .naturalPencil:
            let density = (style == .crayon) ? 175 : 135
            let alpha: CGFloat = (style == .crayon) ? 0.88 : 0.65
            let step: CGFloat = (style == .crayon) ? 2.0 : 1.5
            ctx.setFillColor(color.nsColor.withAlphaComponent(alpha).cgColor)
            let minX = Int(floor(bounds.minX))
            let maxX = Int(ceil(bounds.maxX))
            let minY = Int(floor(bounds.minY))
            let maxY = Int(ceil(bounds.maxY))
            let stride = max(1, Int(step))
            var y = minY
            while y <= maxY {
                var x = minX
                while x <= maxX {
                    let hash = ((x &* 73856093) ^ (y &* 19349663)) & 0xFF
                    if hash < density {
                        ctx.fill(CGRect(x: CGFloat(x), y: CGFloat(y), width: step, height: step))
                    }
                    x += stride
                }
                y += stride
            }
        }
    }

    private static func alphaForStyle(_ style: ShapeMediumStyle) -> CGFloat {
        switch style {
        case .none: return 0
        case .solid: return 1.0
        case .marker: return 0.65
        case .watercolor: return 0.45
        case .oil: return 0.88
        case .crayon: return 0.82
        case .naturalPencil: return 0.72
        }
    }

    private static func addRegularPolygon(to p: CGMutablePath, sides: Int, in rect: CGRect, startAngle: CGFloat) {
        let rx = rect.width / 2
        let ry = rect.height / 2
        let cx = rect.midX
        let cy = rect.midY
        for i in 0..<sides {
            let angle = startAngle + CGFloat(i) * (2 * .pi / CGFloat(sides))
            let pt = CGPoint(x: cx + cos(angle) * rx, y: cy + sin(angle) * ry)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
    }

    private static func addStar(to p: CGMutablePath, points: Int, innerRatio: CGFloat, in rect: CGRect) {
        let rx = rect.width / 2
        let ry = rect.height / 2
        let cx = rect.midX
        let cy = rect.midY
        let total = points * 2
        for i in 0..<total {
            let angle = -.pi / 2 + CGFloat(i) * (.pi / CGFloat(points))
            let factor: CGFloat = (i % 2 == 0) ? 1.0 : innerRatio
            let pt = CGPoint(x: cx + cos(angle) * rx * factor, y: cy + sin(angle) * ry * factor)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
    }
}

/// SwiftUI Shape wrapper so the Ribbon Shapes gallery renders crisp vector thumbnails of all 23 shapes!
struct PaintShapePreview: Shape {
    let shapeType: ShapeType

    func path(in rect: CGRect) -> Path {
        Path(ShapeRenderer.path(for: shapeType, in: rect.insetBy(dx: 1.5, dy: 1.5)))
    }
}
