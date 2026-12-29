import SwiftUI
import AppKit

/// 32-bit RGBA pixel color matching the bitmap backing store.
struct RGBAColor: Equatable, Hashable, Sendable {
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var a: UInt8 = 255

    init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    init(hex: UInt32, a: UInt8 = 255) {
        self.r = UInt8((hex >> 16) & 0xFF)
        self.g = UInt8((hex >> 8) & 0xFF)
        self.b = UInt8(hex & 0xFF)
        self.a = a
    }

    init(nsColor: NSColor) {
        let converted = nsColor.usingColorSpace(.sRGB) ?? nsColor
        self.r = UInt8(max(0, min(255, Int(round(converted.redComponent * 255)))))
        self.g = UInt8(max(0, min(255, Int(round(converted.greenComponent * 255)))))
        self.b = UInt8(max(0, min(255, Int(round(converted.blueComponent * 255)))))
        self.a = UInt8(max(0, min(255, Int(round(converted.alphaComponent * 255)))))
    }

    var swiftUIColor: Color {
        Color(.sRGB, red: Double(r) / 255.0, green: Double(g) / 255.0, blue: Double(b) / 255.0, opacity: Double(a) / 255.0)
    }

    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(r) / 255.0, green: CGFloat(g) / 255.0, blue: CGFloat(b) / 255.0, alpha: CGFloat(a) / 255.0)
    }

    var cgColor: CGColor {
        nsColor.cgColor
    }

    static let black = RGBAColor(hex: 0x000000)
    static let white = RGBAColor(hex: 0xFFFFFF)

    /// Exact 20 default colors from Windows 10 MS Paint.
    static let win10Defaults: [RGBAColor] = [
        // Row 1
        RGBAColor(hex: 0x000000), // Black
        RGBAColor(hex: 0x7F7F7F), // Gray-50%
        RGBAColor(hex: 0x880015), // Dark red
        RGBAColor(hex: 0xED1C24), // Red
        RGBAColor(hex: 0xFF7F27), // Orange
        RGBAColor(hex: 0xFFF200), // Yellow
        RGBAColor(hex: 0x22B14C), // Green
        RGBAColor(hex: 0x00A2E8), // Turquoise
        RGBAColor(hex: 0x3F48CC), // Indigo
        RGBAColor(hex: 0xA349A4), // Purple
        // Row 2
        RGBAColor(hex: 0xFFFFFF), // White
        RGBAColor(hex: 0xC3C3C3), // Gray-25%
        RGBAColor(hex: 0xB97A57), // Brown
        RGBAColor(hex: 0xFFAEC9), // Rose
        RGBAColor(hex: 0xFFC90E), // Gold
        RGBAColor(hex: 0xEFE4B0), // Light yellow
        RGBAColor(hex: 0xB5E61D), // Lime
        RGBAColor(hex: 0x99D9EA), // Light turquoise
        RGBAColor(hex: 0x7092BE), // Blue-gray
        RGBAColor(hex: 0xC8BFE7), // Lavender
    ]
}

enum RibbonTab: String, CaseIterable, Sendable {
    case home = "Home"
    case view = "View"
    case text = "Text"
}

enum ToolType: String, CaseIterable, Sendable {
    case pencil = "Pencil"
    case fill = "Fill with color"
    case text = "Text"
    case eraser = "Eraser"
    case colorPicker = "Color picker"
    case magnifier = "Magnifier"
    case brush = "Brushes"
    case select = "Select"
    case shape = "Shapes"
}

enum BrushType: String, CaseIterable, Sendable {
    case brush = "Brush"
    case calligraphy1 = "Calligraphy brush 1"
    case calligraphy2 = "Calligraphy brush 2"
    case airbrush = "Airbrush"
    case oil = "Oil brush"
    case crayon = "Crayon"
    case marker = "Marker"
    case naturalPencil = "Natural pencil"
    case watercolor = "Watercolor brush"
}

enum StrokeSize: Int, CaseIterable, Sendable {
    case thin = 1
    case medium = 3
    case thick = 5
    case extraThick = 8

    var label: String {
        "\(rawValue) px"
    }

    /// Eraser in Windows 10 Paint uses larger square sizes (4, 6, 8, 10 px).
    var eraserSize: Int {
        switch self {
        case .thin: return 4
        case .medium: return 6
        case .thick: return 8
        case .extraThick: return 10
        }
    }

    /// Pencil in Windows 10 Paint uses 1, 2, 3, 4 px.
    var pencilSize: Int {
        switch self {
        case .thin: return 1
        case .medium: return 2
        case .thick: return 3
        case .extraThick: return 4
        }
    }
}
