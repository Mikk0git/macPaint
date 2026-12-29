import Foundation
import CoreGraphics

enum SelectionMode: String, CaseIterable, Sendable {
    case rectangular = "Rectangular selection"
    case freeForm = "Free-form selection"
}

enum RotateOperation: Sendable {
    case rotateRight90
    case rotateLeft90
    case rotate180
    case flipVertical
    case flipHorizontal
}

/// Holds a detached pixel buffer (with optional free-form mask) that can be moved, resized,
/// flipped, rotated, copied, or committed back onto the main BitmapCanvas.
struct FloatingSelection {
    /// Original unscaled bitmap of the selected region (top-left RGBA).
    var sourceWidth: Int
    var sourceHeight: Int
    var sourcePixels: [UInt8]
    /// Optional 1-byte-per-pixel mask (255 = included, 0 = outside lasso). Nil means full rectangle.
    var sourceMask: [UInt8]?

    /// Current display rectangle on the canvas in pixel coordinates.
    var rect: CGRect

    /// Whether the pixels have already been lifted out of the underlying canvas (hole filled with Color 2).
    var isLifted: Bool

    var intRect: (x: Int, y: Int, w: Int, h: Int) {
        (
            Int(round(rect.origin.x)),
            Int(round(rect.origin.y)),
            max(1, Int(round(rect.size.width))),
            max(1, Int(round(rect.size.height)))
        )
    }

    /// Produces a scaled RGBA + optional mask buffer matching `intRect`'s current width & height.
    func renderedBuffer() -> (width: Int, height: Int, pixels: [UInt8], mask: [UInt8]?) {
        let (_, _, dstW, dstH) = intRect
        if dstW == sourceWidth && dstH == sourceHeight {
            return (sourceWidth, sourceHeight, sourcePixels, sourceMask)
        }

        var outPixels = [UInt8](repeating: 0, count: dstW * dstH * 4)
        var outMask: [UInt8]? = sourceMask != nil ? [UInt8](repeating: 0, count: dstW * dstH) : nil

        let scaleX = Double(sourceWidth) / Double(dstW)
        let scaleY = Double(sourceHeight) / Double(dstH)

        for y in 0..<dstH {
            let sy = min(sourceHeight - 1, Int(Double(y) * scaleY))
            for x in 0..<dstW {
                let sx = min(sourceWidth - 1, Int(Double(x) * scaleX))
                let srcIdx = (sy * sourceWidth + sx) * 4
                let dstIdx = (y * dstW + x) * 4
                outPixels[dstIdx] = sourcePixels[srcIdx]
                outPixels[dstIdx + 1] = sourcePixels[srcIdx + 1]
                outPixels[dstIdx + 2] = sourcePixels[srcIdx + 2]
                outPixels[dstIdx + 3] = sourcePixels[srcIdx + 3]
                if let srcMask = sourceMask {
                    outMask?[y * dstW + x] = srcMask[sy * sourceWidth + sx]
                }
            }
        }
        return (dstW, dstH, outPixels, outMask)
    }
}
