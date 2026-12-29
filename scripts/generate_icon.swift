#!/usr/bin/env swift
import Foundation
import AppKit
import CoreGraphics

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/AppIcon.png"
let size = 1024

let colorSpace = CGColorSpaceCreateDeviceRGB()
let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: size * 4,
    space: colorSpace,
    bitmapInfo: bitmapInfo
) else {
    fatalError("Failed to create CGContext")
}

let s = CGFloat(size)

// Flip to top-left
ctx.translateBy(x: 0, y: s)
ctx.scaleBy(x: 1, y: -1)

// Rounded macOS squircle background
let bgRect = CGRect(x: s * 0.06, y: s * 0.06, width: s * 0.88, height: s * 0.88)
let bgPath = CGPath(roundedRect: bgRect, cornerWidth: s * 0.20, cornerHeight: s * 0.20, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 14), blur: 28, color: NSColor(white: 0, alpha: 0.22).cgColor)
ctx.addPath(bgPath)
ctx.setFillColor(NSColor(srgbRed: 245/255, green: 248/255, blue: 252/255, alpha: 1).cgColor)
ctx.fillPath()
ctx.restoreGState()

// Subtle border
ctx.addPath(bgPath)
ctx.setStrokeColor(NSColor(srgbRed: 190/255, green: 205/255, blue: 225/255, alpha: 1).cgColor)
ctx.setLineWidth(6)
ctx.strokePath()

// Classic Painter's Palette (warm wood/cream)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 18, color: NSColor(white: 0, alpha: 0.18).cgColor)
let palette = CGMutablePath()
palette.move(to: CGPoint(x: s * 0.50, y: s * 0.19))
palette.addCurve(to: CGPoint(x: s * 0.84, y: s * 0.50), control1: CGPoint(x: s * 0.72, y: s * 0.19), control2: CGPoint(x: s * 0.85, y: s * 0.33))
palette.addCurve(to: CGPoint(x: s * 0.64, y: s * 0.68), control1: CGPoint(x: s * 0.84, y: s * 0.62), control2: CGPoint(x: s * 0.73, y: s * 0.62))
palette.addCurve(to: CGPoint(x: s * 0.56, y: s * 0.82), control1: CGPoint(x: s * 0.56, y: s * 0.72), control2: CGPoint(x: s * 0.64, y: s * 0.82))
palette.addCurve(to: CGPoint(x: s * 0.16, y: s * 0.52), control1: CGPoint(x: s * 0.34, y: s * 0.84), control2: CGPoint(x: s * 0.16, y: s * 0.70))
palette.addCurve(to: CGPoint(x: s * 0.50, y: s * 0.19), control1: CGPoint(x: s * 0.16, y: s * 0.32), control2: CGPoint(x: s * 0.30, y: s * 0.19))
palette.closeSubpath()

ctx.addPath(palette)
ctx.setFillColor(NSColor(srgbRed: 238/255, green: 210/255, blue: 165/255, alpha: 1).cgColor)
ctx.fillPath()
ctx.restoreGState()

ctx.addPath(palette)
ctx.setStrokeColor(NSColor(srgbRed: 175/255, green: 135/255, blue: 85/255, alpha: 1).cgColor)
ctx.setLineWidth(10)
ctx.strokePath()

// Thumb hole
let thumbHole = CGRect(x: s * 0.62, y: s * 0.52, width: s * 0.10, height: s * 0.085)
ctx.setFillColor(NSColor(srgbRed: 245/255, green: 248/255, blue: 252/255, alpha: 1).cgColor)
ctx.fillEllipse(in: thumbHole)
ctx.setStrokeColor(NSColor(srgbRed: 175/255, green: 135/255, blue: 85/255, alpha: 1).cgColor)
ctx.setLineWidth(6)
ctx.strokeEllipse(in: thumbHole)

// 5 Vibrant MS Paint dabs (Red, Yellow, Green, Blue, Purple)
let dabs: [(CGFloat, CGFloat, NSColor)] = [
    (0.32, 0.34, NSColor(srgbRed: 237/255, green: 28/255, blue: 36/255, alpha: 1)),
    (0.50, 0.29, NSColor(srgbRed: 255/255, green: 210/255, blue: 0/255, alpha: 1)),
    (0.68, 0.36, NSColor(srgbRed: 34/255, green: 177/255, blue: 76/255, alpha: 1)),
    (0.28, 0.54, NSColor(srgbRed: 0/255, green: 162/255, blue: 232/255, alpha: 1)),
    (0.41, 0.68, NSColor(srgbRed: 163/255, green: 73/255, blue: 164/255, alpha: 1)),
]
for (cx, cy, color) in dabs {
    let r = s * 0.068
    let rect = CGRect(x: s * cx - r, y: s * cy - r, width: r * 2, height: r * 2)
    ctx.setFillColor(color.cgColor)
    ctx.fillEllipse(in: rect)
    ctx.setFillColor(NSColor(white: 1, alpha: 0.35).cgColor)
    ctx.fillEllipse(in: CGRect(x: rect.minX + r * 0.35, y: rect.minY + r * 0.25, width: r * 0.55, height: r * 0.35))
}

// Angled classic blue paintbrush
ctx.saveGState()
ctx.translateBy(x: s * 0.64, y: s * 0.54)
ctx.rotate(by: -0.68)

// Handle
let handle = CGPath(roundedRect: CGRect(x: -24, y: -270, width: 48, height: 290), cornerWidth: 20, cornerHeight: 20, transform: nil)
ctx.addPath(handle)
ctx.setFillColor(NSColor(srgbRed: 25/255, green: 121/255, blue: 202/255, alpha: 1).cgColor)
ctx.fillPath()
ctx.setStrokeColor(NSColor(srgbRed: 14/255, green: 75/255, blue: 135/255, alpha: 1).cgColor)
ctx.setLineWidth(6)
ctx.strokePath()

// Metal ferrule
let ferrule = CGRect(x: -28, y: 12, width: 56, height: 64)
ctx.setFillColor(NSColor(srgbRed: 205/255, green: 212/255, blue: 222/255, alpha: 1).cgColor)
ctx.fill(ferrule)
ctx.setStrokeColor(NSColor(srgbRed: 110/255, green: 120/255, blue: 135/255, alpha: 1).cgColor)
ctx.setLineWidth(5)
ctx.stroke(ferrule)

// Bristles with blue paint tip
let tip = CGMutablePath()
tip.move(to: CGPoint(x: -26, y: 76))
tip.addQuadCurve(to: CGPoint(x: 0, y: 185), control: CGPoint(x: -36, y: 145))
tip.addQuadCurve(to: CGPoint(x: 26, y: 76), control: CGPoint(x: 36, y: 145))
tip.closeSubpath()
ctx.addPath(tip)
ctx.setFillColor(NSColor(srgbRed: 40/255, green: 155/255, blue: 240/255, alpha: 1).cgColor)
ctx.fillPath()
ctx.setStrokeColor(NSColor(srgbRed: 20/255, green: 95/255, blue: 165/255, alpha: 1).cgColor)
ctx.setLineWidth(5)
ctx.strokePath()
ctx.restoreGState()

guard let cgImg = ctx.makeImage() else { fatalError("Failed to make CGImage") }
let rep = NSBitmapImageRep(cgImage: cgImg)
guard let pngData = rep.representation(using: .png, properties: [:]) else { fatalError("Failed to encode PNG") }
try pngData.write(to: URL(fileURLWithPath: outputPath))
print("Generated icon PNG at \(outputPath)")
