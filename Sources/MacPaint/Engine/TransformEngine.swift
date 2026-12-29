import Foundation
import CoreGraphics

/// Pure pixel-buffer transforms matching Windows 10 MS Paint (Resize, Skew, Rotate, Flip, Invert, Mask).
enum TransformEngine {

    /// Resizes an RGBA pixel buffer using high-quality CoreGraphics resampling (matching Win10 Paint Resize).
    static func resizeBuffer(
        pixels: [UInt8],
        width: Int,
        height: Int,
        newWidth: Int,
        newHeight: Int
    ) -> [UInt8] {
        let nw = max(1, min(8192, newWidth))
        let nh = max(1, min(8192, newHeight))
        guard let srcImage = makeCGImage(pixels: pixels, width: width, height: height) else {
            return pixels
        }

        var dst = [UInt8](repeating: 255, count: nw * nh * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        dst.withUnsafeMutableBytes { rawBuf in
            guard let base = rawBuf.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: nw,
                    height: nh,
                    bitsPerComponent: 8,
                    bytesPerRow: nw * 4,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return }
            ctx.interpolationQuality = .high
            ctx.draw(srcImage, in: CGRect(x: 0, y: 0, width: nw, height: nh))
        }
        return dst
    }

    /// Skews an RGBA pixel buffer horizontally and/or vertically by degrees (-89...89),
    /// expanding dimensions as needed and filling uncovered areas with `fillColor` (Color 2).
    static func skewBuffer(
        pixels: [UInt8],
        width: Int,
        height: Int,
        horizontalDegrees: Double,
        verticalDegrees: Double,
        fillColor: RGBAColor
    ) -> (width: Int, height: Int, pixels: [UInt8]) {
        let hDeg = max(-89.0, min(89.0, horizontalDegrees))
        let vDeg = max(-89.0, min(89.0, verticalDegrees))
        if abs(hDeg) < 0.001 && abs(vDeg) < 0.001 {
            return (width, height, pixels)
        }

        let tanH = tan(hDeg * .pi / 180.0)
        let tanV = tan(vDeg * .pi / 180.0)

        let extraX = Int(ceil(abs(tanH) * Double(height)))
        let extraY = Int(ceil(abs(tanV) * Double(width)))
        let newW = max(1, min(8192, width + extraX))
        let newH = max(1, min(8192, height + extraY))

        let offsetX = tanH < 0 ? Double(extraX) : 0.0
        let offsetY = tanV < 0 ? Double(extraY) : 0.0

        var out = [UInt8](repeating: 0, count: newW * newH * 4)
        for i in 0..<(newW * newH) {
            let idx = i * 4
            out[idx] = fillColor.r
            out[idx + 1] = fillColor.g
            out[idx + 2] = fillColor.b
            out[idx + 3] = fillColor.a
        }

        guard let srcImage = makeCGImage(pixels: pixels, width: width, height: height) else {
            return (newW, newH, out)
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        out.withUnsafeMutableBytes { rawBuf in
            guard let base = rawBuf.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: newW,
                    height: newH,
                    bitsPerComponent: 8,
                    bytesPerRow: newW * 4,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return }

            ctx.interpolationQuality = .high
            // Flip to top-left space
            ctx.translateBy(x: 0, y: CGFloat(newH))
            ctx.scaleBy(x: 1, y: -1)
            ctx.translateBy(x: CGFloat(offsetX), y: CGFloat(offsetY))

            // Apply shear matrix: x' = x + tanH * y, y' = y + tanV * x
            let shear = CGAffineTransform(a: 1, b: CGFloat(tanV), c: CGFloat(tanH), d: 1, tx: 0, ty: 0)
            ctx.concatenate(shear)

            // Unflip image locally when drawing CGImage
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(srcImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        }

        return (newW, newH, out)
    }

    /// Rotates or flips an RGBA buffer (and optional 1-byte mask) with exact pixel fidelity.
    static func rotateOrFlip(
        pixels: [UInt8],
        mask: [UInt8]? = nil,
        width: Int,
        height: Int,
        operation: RotateOperation
    ) -> (width: Int, height: Int, pixels: [UInt8], mask: [UInt8]?) {
        let newW: Int
        let newH: Int
        switch operation {
        case .rotateRight90, .rotateLeft90:
            newW = height
            newH = width
        case .rotate180, .flipVertical, .flipHorizontal:
            newW = width
            newH = height
        }

        var outPixels = [UInt8](repeating: 0, count: newW * newH * 4)
        var outMask: [UInt8]? = mask != nil ? [UInt8](repeating: 0, count: newW * newH) : nil

        for y in 0..<height {
            for x in 0..<width {
                let dx: Int
                let dy: Int
                switch operation {
                case .rotateRight90:
                    dx = height - 1 - y
                    dy = x
                case .rotateLeft90:
                    dx = y
                    dy = width - 1 - x
                case .rotate180:
                    dx = width - 1 - x
                    dy = height - 1 - y
                case .flipHorizontal:
                    dx = width - 1 - x
                    dy = y
                case .flipVertical:
                    dx = x
                    dy = height - 1 - y
                }
                let srcIdx = (y * width + x) * 4
                let dstIdx = (dy * newW + dx) * 4
                outPixels[dstIdx] = pixels[srcIdx]
                outPixels[dstIdx + 1] = pixels[srcIdx + 1]
                outPixels[dstIdx + 2] = pixels[srcIdx + 2]
                outPixels[dstIdx + 3] = pixels[srcIdx + 3]
                if let m = mask {
                    outMask?[dy * newW + dx] = m[y * width + x]
                }
            }
        }
        return (newW, newH, outPixels, outMask)
    }

    /// Inverts RGB channels of a buffer (preserving alpha).
    static func invertColors(pixels: [UInt8], mask: [UInt8]? = nil) -> [UInt8] {
        var out = pixels
        let count = pixels.count / 4
        for i in 0..<count {
            if let m = mask, m[i] == 0 { continue }
            let idx = i * 4
            out[idx] = 255 &- out[idx]
            out[idx + 1] = 255 &- out[idx + 1]
            out[idx + 2] = 255 &- out[idx + 2]
        }
        return out
    }

    /// Rasterizes a closed polygon (free-form lasso points in local coordinates) into a 1-byte-per-pixel mask.
    static func rasterizePolygonMask(points: [CGPoint], width: Int, height: Int) -> [UInt8] {
        var mask = [UInt8](repeating: 0, count: width * height)
        guard points.count >= 3, width > 0, height > 0 else { return mask }

        let colorSpace = CGColorSpaceCreateDeviceGray()
        mask.withUnsafeMutableBytes { rawBuf in
            guard let base = rawBuf.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                  ) else { return }
            // Flip to top-left
            ctx.translateBy(x: 0, y: CGFloat(height))
            ctx.scaleBy(x: 1, y: -1)
            ctx.setShouldAntialias(false)
            ctx.setFillColor(gray: 1.0, alpha: 1.0)
            ctx.beginPath()
            ctx.move(to: points[0])
            for pt in points.dropFirst() {
                ctx.addLine(to: pt)
            }
            ctx.closePath()
            ctx.fillPath()
        }
        return mask
    }

    static func makeCGImage(pixels: [UInt8], width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0 else { return nil }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
        let data = Data(pixels) as CFData
        guard let provider = CGDataProvider(data: data) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    /// Extracts RGBA top-left pixel bytes from any CGImage (compositing alpha over white).
    static func extractPixels(from cgImage: CGImage) -> (width: Int, height: Int, pixels: [UInt8])? {
        let w = cgImage.width
        let h = cgImage.height
        guard w > 0, h > 0 else { return nil }
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        pixels.withUnsafeMutableBytes { rawBuf in
            guard let base = rawBuf.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: w,
                    height: h,
                    bitsPerComponent: 8,
                    bytesPerRow: w * 4,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return }
            ctx.setFillColor(RGBAColor.white.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return (w, h, pixels)
    }
}
