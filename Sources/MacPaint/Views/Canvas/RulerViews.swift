import SwiftUI

/// Horizontal pixel ruler bar matching Windows 10 MS Paint.
struct HorizontalRulerView: View {
    let zoom: CGFloat
    let cursorX: Int?

    var body: some View {
        Canvas { ctx, size in
            // Background
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.96)))
            // Bottom border
            ctx.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(Color(white: 0.78)))

            let originX: CGFloat = 10
            let stepPx: CGFloat = zoom < 0.5 ? 200 : (zoom < 1.0 ? 100 : (zoom >= 3.0 ? 20 : 100))
            let minorStep = stepPx / 10.0

            let maxPx = max(100, Int(ceil((size.width - originX) / max(0.125, zoom))))
            var px: CGFloat = 0
            while px <= CGFloat(maxPx) {
                let x = originX + px * zoom
                if x > size.width { break }
                let isMajor = abs(px.truncatingRemainder(dividingBy: stepPx)) < 0.01
                let isMid = abs(px.truncatingRemainder(dividingBy: stepPx / 2)) < 0.01
                let tickH: CGFloat = isMajor ? 10 : (isMid ? 7 : 4)
                ctx.fill(
                    Path(CGRect(x: floor(x), y: size.height - tickH, width: 1, height: tickH)),
                    with: .color(Color(white: 0.45))
                )
                if isMajor {
                    let text = Text("\(Int(px))").font(.system(size: 8.5)).foregroundColor(Color(white: 0.3))
                    ctx.draw(text, at: CGPoint(x: x + 3, y: 2), anchor: .topLeading)
                }
                px += minorStep
            }

            // Red live cursor tick
            if let cx = cursorX {
                let x = originX + CGFloat(cx) * zoom
                ctx.fill(Path(CGRect(x: floor(x), y: 0, width: 1.5, height: size.height)), with: .color(.red))
            }
        }
        .frame(height: 18)
    }
}

/// Vertical pixel ruler bar matching Windows 10 MS Paint.
struct VerticalRulerView: View {
    let zoom: CGFloat
    let cursorY: Int?

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.96)))
            ctx.fill(Path(CGRect(x: size.width - 1, y: 0, width: 1, height: size.height)), with: .color(Color(white: 0.78)))

            let originY: CGFloat = 10
            let stepPx: CGFloat = zoom < 0.5 ? 200 : (zoom < 1.0 ? 100 : (zoom >= 3.0 ? 20 : 100))
            let minorStep = stepPx / 10.0

            let maxPx = max(100, Int(ceil((size.height - originY) / max(0.125, zoom))))
            var px: CGFloat = 0
            while px <= CGFloat(maxPx) {
                let y = originY + px * zoom
                if y > size.height { break }
                let isMajor = abs(px.truncatingRemainder(dividingBy: stepPx)) < 0.01
                let isMid = abs(px.truncatingRemainder(dividingBy: stepPx / 2)) < 0.01
                let tickW: CGFloat = isMajor ? 10 : (isMid ? 7 : 4)
                ctx.fill(
                    Path(CGRect(x: size.width - tickW, y: floor(y), width: tickW, height: 1)),
                    with: .color(Color(white: 0.45))
                )
                if isMajor {
                    let text = Text("\(Int(px))").font(.system(size: 7.5)).foregroundColor(Color(white: 0.3))
                    ctx.draw(text, at: CGPoint(x: 1, y: y + 2), anchor: .topLeading)
                }
                px += minorStep
            }

            if let cy = cursorY {
                let y = originY + CGFloat(cy) * zoom
                ctx.fill(Path(CGRect(x: 0, y: floor(y), width: size.width, height: 1.5)), with: .color(.red))
            }
        }
        .frame(width: 22)
    }
}
