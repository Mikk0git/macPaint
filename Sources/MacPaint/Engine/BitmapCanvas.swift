import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

enum ImageFileFormat: String, CaseIterable {
    case png = "png"
    case jpeg = "jpg"
    case heic = "heic"
    case webp = "webp"
    case bmp = "bmp"
    case gif = "gif"
    case tiff = "tiff"

    var utType: UTType {
        switch self {
        case .png: return .png
        case .jpeg: return .jpeg
        case .heic: return .heic
        case .webp: return .webP
        case .bmp: return .bmp
        case .gif: return .gif
        case .tiff: return .tiff
        }
    }

    static func from(url: URL) -> ImageFileFormat {
        switch url.pathExtension.lowercased() {
        case "jpg", "jpeg": return .jpeg
        case "heic", "heif": return .heic
        case "webp": return .webp
        case "bmp": return .bmp
        case "gif": return .gif
        case "tif", "tiff": return .tiff
        default: return .png
        }
    }
}

struct CanvasSnapshot: Sendable {
    let width: Int
    let height: Int
    let pixels: [UInt8]
}

/// Top-left origin 32-bit RGBA bitmap canvas backing store.
final class BitmapCanvas {
    private(set) var width: Int
    private(set) var height: Int
    private(set) var pixels: [UInt8]

    init(width: Int = 1152, height: Int = 648, fillColor: RGBAColor = .white) {
        self.width = max(1, width)
        self.height = max(1, height)
        self.pixels = [UInt8](repeating: 0, count: self.width * self.height * 4)
        fill(color: fillColor)
    }

    func fill(color: RGBAColor) {
        let count = width * height
        pixels.withUnsafeMutableBufferPointer { buf in
            for i in 0..<count {
                let idx = i * 4
                buf[idx] = color.r
                buf[idx + 1] = color.g
                buf[idx + 2] = color.b
                buf[idx + 3] = color.a
            }
        }
    }

    func snapshot() -> CanvasSnapshot {
        CanvasSnapshot(width: width, height: height, pixels: pixels)
    }

    func restore(from snapshot: CanvasSnapshot) {
        self.width = snapshot.width
        self.height = snapshot.height
        self.pixels = snapshot.pixels
    }

    func replaceContents(width: Int, height: Int, pixels: [UInt8]) {
        self.width = max(1, width)
        self.height = max(1, height)
        self.pixels = pixels
    }

    /// Extracts a clamped rectangular copy of pixels from the canvas.
    func extractRegion(x: Int, y: Int, width regionW: Int, height regionH: Int) -> [UInt8] {
        var out = [UInt8](repeating: 255, count: regionW * regionH * 4)
        for ry in 0..<regionH {
            let sy = y + ry
            guard sy >= 0 && sy < height else { continue }
            for rx in 0..<regionW {
                let sx = x + rx
                guard sx >= 0 && sx < width else { continue }
                let srcIdx = (sy * width + sx) * 4
                let dstIdx = (ry * regionW + rx) * 4
                out[dstIdx] = pixels[srcIdx]
                out[dstIdx + 1] = pixels[srcIdx + 1]
                out[dstIdx + 2] = pixels[srcIdx + 2]
                out[dstIdx + 3] = pixels[srcIdx + 3]
            }
        }
        return out
    }

    /// Fills a rectangular (or masked) region with `fillColor`.
    func clearRegion(x: Int, y: Int, width regionW: Int, height regionH: Int, mask: [UInt8]?, fillColor: RGBAColor) {
        pixels.withUnsafeMutableBufferPointer { buf in
            for ry in 0..<regionH {
                let sy = y + ry
                guard sy >= 0 && sy < height else { continue }
                for rx in 0..<regionW {
                    let sx = x + rx
                    guard sx >= 0 && sx < width else { continue }
                    if let m = mask, m[ry * regionW + rx] == 0 { continue }
                    let idx = (sy * width + sx) * 4
                    buf[idx] = fillColor.r
                    buf[idx + 1] = fillColor.g
                    buf[idx + 2] = fillColor.b
                    buf[idx + 3] = fillColor.a
                }
            }
        }
    }

    /// Blits a pixel buffer onto the canvas at (destX, destY), respecting optional mask and transparent color key.
    func blit(
        pixels srcPixels: [UInt8],
        width srcW: Int,
        height srcH: Int,
        mask: [UInt8]?,
        toX destX: Int,
        toY destY: Int,
        transparentColor: RGBAColor?
    ) {
        pixels.withUnsafeMutableBufferPointer { dst in
            for sy in 0..<srcH {
                let dy = destY + sy
                guard dy >= 0 && dy < height else { continue }
                for sx in 0..<srcW {
                    let dx = destX + sx
                    guard dx >= 0 && dx < width else { continue }
                    if let m = mask, m[sy * srcW + sx] == 0 { continue }
                    let sIdx = (sy * srcW + sx) * 4
                    let r = srcPixels[sIdx]
                    let g = srcPixels[sIdx + 1]
                    let b = srcPixels[sIdx + 2]
                    let a = srcPixels[sIdx + 3]
                    if let tc = transparentColor, r == tc.r && g == tc.g && b == tc.b {
                        continue
                    }
                    let dIdx = (dy * width + dx) * 4
                    dst[dIdx] = r
                    dst[dIdx + 1] = g
                    dst[dIdx + 2] = b
                    dst[dIdx + 3] = a
                }
            }
        }
    }

    @inline(__always)
    func pixel(atX x: Int, y: Int) -> RGBAColor? {
        guard x >= 0, x < width, y >= 0, y < height else { return nil }
        let idx = (y * width + x) * 4
        return RGBAColor(r: pixels[idx], g: pixels[idx + 1], b: pixels[idx + 2], a: pixels[idx + 3])
    }

    @inline(__always)
    func setPixel(x: Int, y: Int, color: RGBAColor) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        let idx = (y * width + x) * 4
        pixels[idx] = color.r
        pixels[idx + 1] = color.g
        pixels[idx + 2] = color.b
        pixels[idx + 3] = color.a
    }

    /// Draws an aliased pixel-exact square stamp (used by Pencil and Eraser).
    func stampSquare(centerX cx: Int, centerY cy: Int, size: Int, color: RGBAColor) {
        let s = max(1, size)
        let half = s / 2
        let minX = max(0, cx - half)
        let maxX = min(width - 1, cx - half + s - 1)
        let minY = max(0, cy - half)
        let maxY = min(height - 1, cy - half + s - 1)
        guard minX <= maxX, minY <= maxY else { return }

        pixels.withUnsafeMutableBufferPointer { buf in
            for y in minY...maxY {
                let rowOffset = y * width * 4
                for x in minX...maxX {
                    let idx = rowOffset + x * 4
                    buf[idx] = color.r
                    buf[idx + 1] = color.g
                    buf[idx + 2] = color.b
                    buf[idx + 3] = color.a
                }
            }
        }
    }

    /// Draws a crisp aliased line using Bresenham's algorithm + square stamp.
    func drawAliasedLine(from p0: (Int, Int), to p1: (Int, Int), size: Int, color: RGBAColor) {
        var x0 = p0.0
        var y0 = p0.1
        let x1 = p1.0
        let y1 = p1.1

        let dx = abs(x1 - x0)
        let dy = -abs(y1 - y0)
        let sx = x0 < x1 ? 1 : -1
        let sy = y0 < y1 ? 1 : -1
        var err = dx + dy

        while true {
            stampSquare(centerX: x0, centerY: y0, size: size, color: color)
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy {
                err += dy
                x0 += sx
            }
            if e2 <= dx {
                err += dx
                y0 += sy
            }
        }
    }

    /// Classic MS Paint Color Eraser (Right-click + Eraser): replaces ONLY pixels matching `targetColor` (Color 1) with `replacementColor` (Color 2).
    func stampColorEraserSquare(centerX cx: Int, centerY cy: Int, size: Int, targetColor: RGBAColor, replacementColor: RGBAColor) {
        let s = max(1, size)
        let half = s / 2
        let minX = max(0, cx - half)
        let maxX = min(width - 1, cx - half + s - 1)
        let minY = max(0, cy - half)
        let maxY = min(height - 1, cy - half + s - 1)
        guard minX <= maxX, minY <= maxY else { return }

        pixels.withUnsafeMutableBufferPointer { buf in
            for y in minY...maxY {
                let rowOffset = y * width * 4
                for x in minX...maxX {
                    let idx = rowOffset + x * 4
                    if buf[idx] == targetColor.r && buf[idx + 1] == targetColor.g && buf[idx + 2] == targetColor.b {
                        buf[idx] = replacementColor.r
                        buf[idx + 1] = replacementColor.g
                        buf[idx + 2] = replacementColor.b
                        buf[idx + 3] = replacementColor.a
                    }
                }
            }
        }
    }

    func drawColorEraserLine(from p0: (Int, Int), to p1: (Int, Int), size: Int, targetColor: RGBAColor, replacementColor: RGBAColor) {
        var x0 = p0.0
        var y0 = p0.1
        let x1 = p1.0
        let y1 = p1.1
        let dx = abs(x1 - x0)
        let dy = -abs(y1 - y0)
        let sx = x0 < x1 ? 1 : -1
        let sy = y0 < y1 ? 1 : -1
        var err = dx + dy

        while true {
            stampColorEraserSquare(centerX: x0, centerY: y0, size: size, targetColor: targetColor, replacementColor: replacementColor)
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
    }

    /// Draws a smooth anti-aliased round brush stroke via CoreGraphics directly onto the pixel buffer.
    func drawSmoothBrushLine(from p0: CGPoint, to p1: CGPoint, size: CGFloat, color: RGBAColor) {
        withCGContext { ctx in
            ctx.setShouldAntialias(true)
            ctx.setAllowsAntialiasing(true)
            ctx.setStrokeColor(color.cgColor)
            ctx.setFillColor(color.cgColor)
            ctx.setLineWidth(max(1, size))
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            if p0 == p1 {
                let r = max(0.5, size / 2.0)
                ctx.fillEllipse(in: CGRect(x: p0.x - r, y: p0.y - r, width: r * 2, height: r * 2))
            } else {
                ctx.beginPath()
                ctx.move(to: p0)
                ctx.addLine(to: p1)
                ctx.strokePath()
            }
        }
    }

    /// Iterative scanline flood fill (zero recursion, handles large canvases instantly).
    @discardableResult
    func floodFill(atX startX: Int, y startY: Int, replacementColor: RGBAColor) -> Bool {
        guard let targetColor = pixel(atX: startX, y: startY) else { return false }
        if targetColor == replacementColor { return false }

        let w = width
        let h = height
        let tr = targetColor.r, tg = targetColor.g, tb = targetColor.b, ta = targetColor.a
        let rr = replacementColor.r, rg = replacementColor.g, rb = replacementColor.b, ra = replacementColor.a

        pixels.withUnsafeMutableBufferPointer { buf in
            @inline(__always)
            func matchesTarget(_ x: Int, _ y: Int) -> Bool {
                let idx = (y * w + x) * 4
                return buf[idx] == tr && buf[idx + 1] == tg && buf[idx + 2] == tb && buf[idx + 3] == ta
            }

            @inline(__always)
            func setTarget(_ x: Int, _ y: Int) {
                let idx = (y * w + x) * 4
                buf[idx] = rr
                buf[idx + 1] = rg
                buf[idx + 2] = rb
                buf[idx + 3] = ra
            }

            var stack: [(Int, Int)] = [(startX, startY)]
            stack.reserveCapacity(1024)

            while let (sx, sy) = stack.popLast() {
                var x = sx
                while x >= 0 && matchesTarget(x, sy) {
                    x -= 1
                }
                x += 1

                var spanAbove = false
                var spanBelow = false

                while x < w && matchesTarget(x, sy) {
                    setTarget(x, sy)

                    if sy > 0 {
                        let aboveMatches = matchesTarget(x, sy - 1)
                        if !spanAbove && aboveMatches {
                            stack.append((x, sy - 1))
                            spanAbove = true
                        } else if spanAbove && !aboveMatches {
                            spanAbove = false
                        }
                    }

                    if sy < h - 1 {
                        let belowMatches = matchesTarget(x, sy + 1)
                        if !spanBelow && belowMatches {
                            stack.append((x, sy + 1))
                            spanBelow = true
                        } else if spanBelow && !belowMatches {
                            spanBelow = false
                        }
                    }

                    x += 1
                }
            }
        }
        return true
    }

    /// Resizes canvas bounds while preserving top-left image content (Windows Paint behavior).
    func resizeCanvas(newWidth: Int, newHeight: Int, fillColor: RGBAColor) {
        let nw = max(1, min(8192, newWidth))
        let nh = max(1, min(8192, newHeight))
        guard nw != width || nh != height else { return }

        var newPixels = [UInt8](repeating: 0, count: nw * nh * 4)
        let total = nw * nh
        newPixels.withUnsafeMutableBufferPointer { dst in
            for i in 0..<total {
                let idx = i * 4
                dst[idx] = fillColor.r
                dst[idx + 1] = fillColor.g
                dst[idx + 2] = fillColor.b
                dst[idx + 3] = fillColor.a
            }

            let copyW = min(width, nw)
            let copyH = min(height, nh)
            let rowBytes = copyW * 4
            pixels.withUnsafeBufferPointer { src in
                for y in 0..<copyH {
                    let srcStart = y * width * 4
                    let dstStart = y * nw * 4
                    for b in 0..<rowBytes {
                        dst[dstStart + b] = src[srcStart + b]
                    }
                }
            }
        }

        self.width = nw
        self.height = nh
        self.pixels = newPixels
    }

    /// Executes CoreGraphics drawing operations in top-left coordinate space.
    func withCGContext(_ body: (CGContext) -> Void) {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let bytesPerRow = width * 4
        pixels.withUnsafeMutableBytes { rawBuf in
            guard let baseAddress = rawBuf.baseAddress,
                  let ctx = CGContext(
                    data: baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return }

            // Flip vertically so (0, 0) is top-left, matching our pixel buffer and MS Paint coordinates.
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            body(ctx)
        }
    }

    func makeCGImage() -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
        let bytesPerRow = width * 4
        let data = Data(pixels) as CFData
        guard let provider = CGDataProvider(data: data) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    func load(from url: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return false
        }

        let newW = cgImage.width
        let newH = cgImage.height
        guard newW > 0, newH > 0 else { return false }

        self.width = newW
        self.height = newH
        self.pixels = [UInt8](repeating: 255, count: newW * newH * 4)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        pixels.withUnsafeMutableBytes { rawBuf in
            guard let baseAddress = rawBuf.baseAddress,
                  let ctx = CGContext(
                    data: baseAddress,
                    width: newW,
                    height: newH,
                    bitsPerComponent: 8,
                    bytesPerRow: newW * 4,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return }
            ctx.setFillColor(RGBAColor.white.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: newW, height: newH))
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: newW, height: newH))
        }
        return true
    }

    func save(to url: URL, format: ImageFileFormat? = nil) -> Bool {
        guard let cgImage = makeCGImage() else { return false }
        let fmt = format ?? ImageFileFormat.from(url: url)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, fmt.utType.identifier as CFString, 1, nil) else {
            return false
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        return CGImageDestinationFinalize(dest)
    }
}
