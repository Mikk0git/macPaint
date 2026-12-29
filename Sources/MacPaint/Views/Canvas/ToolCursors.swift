import AppKit

/// Custom pixel-crisp NSCursors with exact tool-tip hotspots matching Windows 10 MS Paint.
@MainActor
enum ToolCursors {
    static let pencil: NSCursor = makeCursor(size: 20, hotSpot: NSPoint(x: 2, y: 18)) { ctx, s in
        // Yellow pencil tilted at 45° with tip at bottom-left (2, 18)
        ctx.setLineWidth(1.2)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 5, y: 12))
        ctx.addLine(to: CGPoint(x: 14, y: 3))
        ctx.addLine(to: CGPoint(x: 17, y: 6))
        ctx.addLine(to: CGPoint(x: 8, y: 15))
        ctx.closePath()
        ctx.setFillColor(NSColor(srgbRed: 245/255, green: 204/255, blue: 55/255, alpha: 1).cgColor)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.strokePath()

        ctx.beginPath()
        ctx.move(to: CGPoint(x: 5, y: 12))
        ctx.addLine(to: CGPoint(x: 8, y: 15))
        ctx.addLine(to: CGPoint(x: 2, y: 18))
        ctx.closePath()
        ctx.setFillColor(NSColor(srgbRed: 235/255, green: 205/255, blue: 165/255, alpha: 1).cgColor)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.strokePath()
    }

    static let bucket: NSCursor = makeCursor(size: 20, hotSpot: NSPoint(x: 3, y: 16)) { ctx, _ in
        ctx.setLineWidth(1.2)
        // Pouring drop at bottom-left
        ctx.setFillColor(NSColor(srgbRed: 35/255, green: 145/255, blue: 230/255, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 1.5, y: 12.5, width: 4.5, height: 5.5))
        // Tilted bucket
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 6, y: 10))
        ctx.addLine(to: CGPoint(x: 12, y: 4))
        ctx.addLine(to: CGPoint(x: 18, y: 10))
        ctx.addLine(to: CGPoint(x: 12, y: 16))
        ctx.closePath()
        ctx.setFillColor(NSColor(white: 0.88, alpha: 1).cgColor)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.strokePath()
    }

    static let eyedropper: NSCursor = makeCursor(size: 20, hotSpot: NSPoint(x: 2, y: 18)) { ctx, _ in
        ctx.setLineWidth(1.2)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: 2, y: 18))
        ctx.addLine(to: CGPoint(x: 5, y: 13))
        ctx.addLine(to: CGPoint(x: 12, y: 6))
        ctx.addLine(to: CGPoint(x: 14, y: 8))
        ctx.addLine(to: CGPoint(x: 7, y: 15))
        ctx.closePath()
        ctx.setFillColor(NSColor(white: 0.96, alpha: 0.92).cgColor)
        ctx.fillPath()
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.strokePath()

        ctx.setFillColor(NSColor(white: 0.25, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 11, y: 2, width: 6.5, height: 6.5))
    }

    static let magnifier: NSCursor = makeCursor(size: 20, hotSpot: NSPoint(x: 7, y: 7)) { ctx, _ in
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.setLineWidth(2.2)
        ctx.move(to: CGPoint(x: 12, y: 12))
        ctx.addLine(to: CGPoint(x: 18, y: 18))
        ctx.strokePath()

        ctx.setFillColor(NSColor(srgbRed: 200/255, green: 232/255, blue: 252/255, alpha: 0.6).cgColor)
        ctx.fillEllipse(in: CGRect(x: 2, y: 2, width: 11, height: 11))
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.setLineWidth(1.5)
        ctx.strokeEllipse(in: CGRect(x: 2, y: 2, width: 11, height: 11))
    }

    private static func makeCursor(size: CGFloat, hotSpot: NSPoint, draw: (CGContext, CGFloat) -> Void) -> NSCursor {
        let img = NSImage(size: NSSize(width: size, height: size))
        img.lockFocus()
        if let ctx = NSGraphicsContext.current?.cgContext {
            ctx.translateBy(x: 0, y: size)
            ctx.scaleBy(x: 1, y: -1)
            draw(ctx, size)
        }
        img.unlockFocus()
        return NSCursor(image: img, hotSpot: hotSpot)
    }
}
