import Foundation
import CoreGraphics

/// Procedural brush engine implementing all 9 classic Windows 10 MS Paint brushes.
final class BrushEngine {
    /// Tracks distance along the current stroke so Oil & Watercolor subtly deplete paint like Win10 Paint.
    private var strokeDistance: CGFloat = 0

    func beginStroke() {
        strokeDistance = 0
    }

    func drawSegment(
        on canvas: BitmapCanvas,
        brush: BrushType,
        from p0: CGPoint,
        to p1: CGPoint,
        strokeSize: StrokeSize,
        color: RGBAColor
    ) {
        let baseSize = CGFloat(strokeSize.rawValue)
        let dist = hypot(p1.x - p0.x, p1.y - p0.y)
        let steps = max(1, Int(ceil(dist / max(1.0, baseSize * 0.25))))

        switch brush {
        case .brush:
            canvas.drawSmoothBrushLine(from: p0, to: p1, size: baseSize * 1.5, color: color)

        case .calligraphy1:
            drawCalligraphy(on: canvas, from: p0, to: p1, size: baseSize * 2.0, angle: -.pi / 4, color: color)

        case .calligraphy2:
            drawCalligraphy(on: canvas, from: p0, to: p1, size: baseSize * 2.0, angle: .pi / 4, color: color)

        case .airbrush:
            let radius = baseSize * 3.0 + 4.0
            let dotsPerStep = max(6, Int(baseSize * 4))
            for s in 0...steps {
                let t = steps == 0 ? 0 : CGFloat(s) / CGFloat(steps)
                let cx = p0.x + (p1.x - p0.x) * t
                let cy = p0.y + (p1.y - p0.y) * t
                for _ in 0..<dotsPerStep {
                    let angle = CGFloat.random(in: 0..<(2 * .pi))
                    let r = sqrt(CGFloat.random(in: 0...1)) * radius
                    let px = Int(round(cx + cos(angle) * r))
                    let py = Int(round(cy + sin(angle) * r))
                    canvas.setPixel(x: px, y: py, color: color)
                }
            }

        case .oil:
            let width = baseSize * 2.2 + 2
            canvas.withCGContext { ctx in
                ctx.setShouldAntialias(true)
                let bristles = max(5, Int(width * 1.2))
                for s in 0...steps {
                    let t = steps == 0 ? 0 : CGFloat(s) / CGFloat(steps)
                    let cx = p0.x + (p1.x - p0.x) * t
                    let cy = p0.y + (p1.y - p0.y) * t
                    strokeDistance += dist / CGFloat(max(1, steps))
                    // Paint gradually thins out over long strokes like Win10 Oil brush
                    let depletion = max(0.18, 1.0 - strokeDistance / 900.0)
                    for b in 0..<bristles {
                        let frac = (CGFloat(b) / CGFloat(max(1, bristles - 1))) - 0.5
                        let jitter = CGFloat.random(in: -0.8...0.8)
                        let bx = cx + frac * width + jitter
                        let by = cy + frac * width * 0.35 + jitter
                        let alpha = depletion * CGFloat.random(in: 0.35...0.85)
                        ctx.setFillColor(color.nsColor.withAlphaComponent(alpha).cgColor)
                        let dotR = max(0.8, width * 0.14)
                        ctx.fillEllipse(in: CGRect(x: bx - dotR, y: by - dotR, width: dotR * 2, height: dotR * 2))
                    }
                }
            }

        case .crayon:
            let radius = baseSize * 1.4 + 2.0
            for s in 0...steps {
                let t = steps == 0 ? 0 : CGFloat(s) / CGFloat(steps)
                let cx = Int(round(p0.x + (p1.x - p0.x) * t))
                let cy = Int(round(p0.y + (p1.y - p0.y) * t))
                let rInt = Int(ceil(radius))
                for dy in -rInt...rInt {
                    for dx in -rInt...rInt {
                        if dx * dx + dy * dy <= rInt * rInt {
                            // Deterministic paper-grain + slight randomness for authentic wax crayon look
                            let grain = ((cx + dx) &* 73856093 ^ (cy + dy) &* 19349663) & 0xFF
                            if grain < 165 && Int.random(in: 0..<100) < 72 {
                                canvas.setPixel(x: cx + dx, y: cy + dy, color: color)
                            }
                        }
                    }
                }
            }

        case .marker:
            let width = baseSize * 2.4 + 4
            canvas.withCGContext { ctx in
                ctx.setShouldAntialias(true)
                ctx.setStrokeColor(color.nsColor.withAlphaComponent(0.28).cgColor)
                ctx.setLineWidth(width)
                ctx.setLineCap(.butt)
                ctx.setLineJoin(.round)
                ctx.beginPath()
                ctx.move(to: p0)
                ctx.addLine(to: p1 == p0 ? CGPoint(x: p0.x + 0.5, y: p0.y + 0.5) : p1)
                ctx.strokePath()
            }

        case .naturalPencil:
            let radius = max(1, Int(round(baseSize * 0.75)))
            for s in 0...steps {
                let t = steps == 0 ? 0 : CGFloat(s) / CGFloat(steps)
                let cx = Int(round(p0.x + (p1.x - p0.x) * t))
                let cy = Int(round(p0.y + (p1.y - p0.y) * t))
                for dy in -radius...radius {
                    for dx in -radius...radius {
                        if dx * dx + dy * dy <= radius * radius {
                            if Int.random(in: 0..<100) < 55 {
                                blendPixel(on: canvas, x: cx + dx, y: cy + dy, color: color, alpha: 0.55)
                            }
                        }
                    }
                }
            }

        case .watercolor:
            let width = baseSize * 2.6 + 4
            canvas.withCGContext { ctx in
                ctx.setShouldAntialias(true)
                let depletion = max(0.08, 0.22 - strokeDistance / 3500.0)
                strokeDistance += dist
                ctx.setStrokeColor(color.nsColor.withAlphaComponent(depletion).cgColor)
                ctx.setLineWidth(width)
                ctx.setLineCap(.round)
                ctx.setLineJoin(.round)
                ctx.beginPath()
                ctx.move(to: p0)
                ctx.addLine(to: p1 == p0 ? CGPoint(x: p0.x + 0.2, y: p0.y) : p1)
                ctx.strokePath()
            }
        }
    }

    private func drawCalligraphy(
        on canvas: BitmapCanvas,
        from p0: CGPoint,
        to p1: CGPoint,
        size: CGFloat,
        angle: CGFloat,
        color: RGBAColor
    ) {
        let dx = cos(angle) * size * 0.5
        let dy = sin(angle) * size * 0.5
        canvas.withCGContext { ctx in
            ctx.setShouldAntialias(true)
            ctx.setFillColor(color.cgColor)
            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(1.5)
            // Parallelogram sweep of angled nib
            ctx.beginPath()
            ctx.move(to: CGPoint(x: p0.x - dx, y: p0.y - dy))
            ctx.addLine(to: CGPoint(x: p0.x + dx, y: p0.y + dy))
            ctx.addLine(to: CGPoint(x: p1.x + dx, y: p1.y + dy))
            ctx.addLine(to: CGPoint(x: p1.x - dx, y: p1.y - dy))
            ctx.closePath()
            ctx.fillPath()
            ctx.strokePath()
        }
    }

    private func blendPixel(on canvas: BitmapCanvas, x: Int, y: Int, color: RGBAColor, alpha: CGFloat) {
        guard let existing = canvas.pixel(atX: x, y: y) else { return }
        let inv = 1.0 - alpha
        let r = UInt8(max(0, min(255, Int(round(CGFloat(color.r) * alpha + CGFloat(existing.r) * inv)))))
        let g = UInt8(max(0, min(255, Int(round(CGFloat(color.g) * alpha + CGFloat(existing.g) * inv)))))
        let b = UInt8(max(0, min(255, Int(round(CGFloat(color.b) * alpha + CGFloat(existing.b) * inv)))))
        canvas.setPixel(x: x, y: y, color: RGBAColor(r: r, g: g, b: b, a: 255))
    }
}
