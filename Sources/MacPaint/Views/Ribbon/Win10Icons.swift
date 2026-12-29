import SwiftUI

/// Colorful vector icons modeled closely after Windows 10 MS Paint.
enum Win10Icons {

    struct PencilIcon: View {
        var body: some View {
            Canvas { ctx, size in
                let w = size.width, h = size.height
                // Yellow body
                var bodyPath = Path()
                bodyPath.move(to: CGPoint(x: w * 0.25, y: h * 0.72))
                bodyPath.addLine(to: CGPoint(x: w * 0.72, y: h * 0.22))
                bodyPath.addLine(to: CGPoint(x: w * 0.85, y: h * 0.34))
                bodyPath.addLine(to: CGPoint(x: w * 0.38, y: h * 0.84))
                bodyPath.closeSubpath()
                ctx.fill(bodyPath, with: .color(Color(red: 245/255, green: 204/255, blue: 55/255)))
                ctx.stroke(bodyPath, with: .color(Color(red: 130/255, green: 100/255, blue: 25/255)), lineWidth: 0.9)

                // Pink eraser cap
                var cap = Path()
                cap.move(to: CGPoint(x: w * 0.72, y: h * 0.22))
                cap.addLine(to: CGPoint(x: w * 0.80, y: h * 0.13))
                cap.addLine(to: CGPoint(x: w * 0.93, y: h * 0.25))
                cap.addLine(to: CGPoint(x: w * 0.85, y: h * 0.34))
                cap.closeSubpath()
                ctx.fill(cap, with: .color(Color(red: 238/255, green: 148/255, blue: 158/255)))
                ctx.stroke(cap, with: .color(Color(red: 155/255, green: 85/255, blue: 95/255)), lineWidth: 0.8)

                // Wood tip
                var tip = Path()
                tip.move(to: CGPoint(x: w * 0.25, y: h * 0.72))
                tip.addLine(to: CGPoint(x: w * 0.38, y: h * 0.84))
                tip.addLine(to: CGPoint(x: w * 0.14, y: h * 0.91))
                tip.closeSubpath()
                ctx.fill(tip, with: .color(Color(red: 235/255, green: 205/255, blue: 165/255)))
                ctx.stroke(tip, with: .color(Color(red: 130/255, green: 100/255, blue: 60/255)), lineWidth: 0.8)

                // Graphite point
                var lead = Path()
                lead.move(to: CGPoint(x: w * 0.19, y: h * 0.81))
                lead.addLine(to: CGPoint(x: w * 0.24, y: h * 0.87))
                lead.addLine(to: CGPoint(x: w * 0.13, y: h * 0.92))
                lead.closeSubpath()
                ctx.fill(lead, with: .color(.black))
            }
            .frame(width: 16, height: 16)
        }
    }

    struct BucketIcon: View {
        var body: some View {
            Canvas { ctx, size in
                let w = size.width, h = size.height
                // Tilted silver paint bucket
                var can = Path()
                can.move(to: CGPoint(x: w * 0.32, y: h * 0.42))
                can.addLine(to: CGPoint(x: w * 0.62, y: h * 0.16))
                can.addLine(to: CGPoint(x: w * 0.90, y: h * 0.48))
                can.addLine(to: CGPoint(x: w * 0.60, y: h * 0.76))
                can.closeSubpath()
                ctx.fill(can, with: .color(Color(red: 215/255, green: 222/255, blue: 232/255)))
                ctx.stroke(can, with: .color(Color(red: 95/255, green: 105/255, blue: 120/255)), lineWidth: 1)

                // Pouring blue paint stream + puddle
                var paint = Path()
                paint.move(to: CGPoint(x: w * 0.34, y: h * 0.42))
                paint.addCurve(
                    to: CGPoint(x: w * 0.16, y: h * 0.84),
                    control1: CGPoint(x: w * 0.14, y: h * 0.48),
                    control2: CGPoint(x: w * 0.10, y: h * 0.72)
                )
                paint.addLine(to: CGPoint(x: w * 0.34, y: h * 0.86))
                paint.addCurve(
                    to: CGPoint(x: w * 0.42, y: h * 0.50),
                    control1: CGPoint(x: w * 0.34, y: h * 0.68),
                    control2: CGPoint(x: w * 0.36, y: h * 0.56)
                )
                paint.closeSubpath()
                ctx.fill(paint, with: .color(Color(red: 40/255, green: 145/255, blue: 230/255)))
                ctx.stroke(paint, with: .color(Color(red: 20/255, green: 95/255, blue: 170/255)), lineWidth: 0.7)
            }
            .frame(width: 16, height: 16)
        }
    }

    struct TextIcon: View {
        var body: some View {
            Text("A")
                .font(.system(size: 14, weight: .semibold, design: .serif))
                .foregroundColor(Color(red: 30/255, green: 30/255, blue: 30/255))
                .frame(width: 16, height: 16)
        }
    }

    struct EraserIcon: View {
        var body: some View {
            Canvas { ctx, size in
                let w = size.width, h = size.height
                // Pink bottom half
                var pink = Path()
                pink.move(to: CGPoint(x: w * 0.14, y: h * 0.62))
                pink.addLine(to: CGPoint(x: w * 0.44, y: h * 0.34))
                pink.addLine(to: CGPoint(x: w * 0.72, y: h * 0.62))
                pink.addLine(to: CGPoint(x: w * 0.42, y: h * 0.88))
                pink.closeSubpath()
                ctx.fill(pink, with: .color(Color(red: 245/255, green: 165/255, blue: 175/255)))
                ctx.stroke(pink, with: .color(Color(red: 160/255, green: 85/255, blue: 95/255)), lineWidth: 0.9)

                // White/blue sleeve top half
                var top = Path()
                top.move(to: CGPoint(x: w * 0.44, y: h * 0.34))
                top.addLine(to: CGPoint(x: w * 0.64, y: h * 0.15))
                top.addLine(to: CGPoint(x: w * 0.90, y: h * 0.42))
                top.addLine(to: CGPoint(x: w * 0.72, y: h * 0.62))
                top.closeSubpath()
                ctx.fill(top, with: .color(Color(red: 235/255, green: 242/255, blue: 250/255)))
                ctx.stroke(top, with: .color(Color(red: 110/255, green: 125/255, blue: 145/255)), lineWidth: 0.9)
            }
            .frame(width: 16, height: 16)
        }
    }

    struct EyedropperIcon: View {
        var body: some View {
            Canvas { ctx, size in
                let w = size.width, h = size.height
                // Glass tube
                var tube = Path()
                tube.move(to: CGPoint(x: w * 0.22, y: h * 0.78))
                tube.addLine(to: CGPoint(x: w * 0.60, y: h * 0.40))
                tube.addLine(to: CGPoint(x: w * 0.70, y: h * 0.50))
                tube.addLine(to: CGPoint(x: w * 0.32, y: h * 0.88))
                tube.addLine(to: CGPoint(x: w * 0.14, y: h * 0.90))
                tube.closeSubpath()
                ctx.fill(tube, with: .color(Color(red: 205/255, green: 235/255, blue: 252/255)))
                ctx.stroke(tube, with: .color(Color(red: 65/255, green: 95/255, blue: 120/255)), lineWidth: 0.9)

                // Dark bulb
                var bulb = Path()
                bulb.addEllipse(in: CGRect(x: w * 0.58, y: h * 0.12, width: w * 0.30, height: h * 0.30))
                ctx.fill(bulb, with: .color(Color(red: 75/255, green: 85/255, blue: 100/255)))
            }
            .frame(width: 16, height: 16)
        }
    }

    struct MagnifierIcon: View {
        var body: some View {
            Canvas { ctx, size in
                let w = size.width, h = size.height
                // Handle
                var handle = Path()
                handle.move(to: CGPoint(x: w * 0.62, y: h * 0.62))
                handle.addLine(to: CGPoint(x: w * 0.88, y: h * 0.88))
                ctx.stroke(handle, with: .color(Color(red: 80/255, green: 95/255, blue: 115/255)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                // Lens
                let lensRect = CGRect(x: w * 0.14, y: h * 0.14, width: w * 0.56, height: h * 0.56)
                ctx.fill(Path(ellipseIn: lensRect), with: .color(Color(red: 200/255, green: 232/255, blue: 252/255)))
                ctx.stroke(Path(ellipseIn: lensRect), with: .color(Color(red: 55/255, green: 115/255, blue: 175/255)), lineWidth: 1.5)
            }
            .frame(width: 16, height: 16)
        }
    }
}
