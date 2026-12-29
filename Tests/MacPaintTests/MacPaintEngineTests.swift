import Testing
import CoreGraphics
@testable import MacPaint

@Suite("MacPaint Engine Tests")
struct MacPaintEngineTests {

    @Test("BitmapCanvas pixel drawing and scanline flood fill")
    func bitmapCanvasPixelAndFloodFill() {
        let canvas = BitmapCanvas(width: 20, height: 20, fillColor: .white)
        let red = RGBAColor(hex: 0xED1C24)
        let blue = RGBAColor(hex: 0x00A2E8)

        canvas.drawAliasedLine(from: (4, 4), to: (13, 4), size: 1, color: red)
        canvas.drawAliasedLine(from: (13, 4), to: (13, 13), size: 1, color: red)
        canvas.drawAliasedLine(from: (13, 13), to: (4, 13), size: 1, color: red)
        canvas.drawAliasedLine(from: (4, 13), to: (4, 4), size: 1, color: red)

        let filled = canvas.floodFill(atX: 8, y: 8, replacementColor: blue)
        #expect(filled)
        #expect(canvas.pixel(atX: 8, y: 8) == blue)
        #expect(canvas.pixel(atX: 5, y: 5) == blue)
        #expect(canvas.pixel(atX: 4, y: 4) == red)
        #expect(canvas.pixel(atX: 0, y: 0) == .white)
        #expect(canvas.pixel(atX: 19, y: 19) == .white)
    }

    @Test("BitmapCanvas resize preserves top-left pixels and fills Color 2")
    func bitmapCanvasResizePreservesTopLeftAndFillsColor2() {
        let canvas = BitmapCanvas(width: 10, height: 10, fillColor: .white)
        let green = RGBAColor(hex: 0x22B14C)
        let yellow = RGBAColor(hex: 0xFFF200)
        canvas.setPixel(x: 2, y: 3, color: green)

        canvas.resizeCanvas(newWidth: 16, newHeight: 14, fillColor: yellow)
        #expect(canvas.width == 16)
        #expect(canvas.height == 14)
        #expect(canvas.pixel(atX: 2, y: 3) == green)
        #expect(canvas.pixel(atX: 15, y: 13) == yellow)
    }

    @Test("BitmapCanvas blit respects transparent color key")
    func bitmapCanvasBlitWithTransparentColorKey() {
        let canvas = BitmapCanvas(width: 6, height: 6, fillColor: .black)
        let white = RGBAColor.white
        let red = RGBAColor(hex: 0xED1C24)

        let sprite: [UInt8] = [
            white.r, white.g, white.b, 255,
            red.r, red.g, red.b, 255
        ]
        canvas.blit(pixels: sprite, width: 2, height: 1, mask: nil, toX: 2, toY: 2, transparentColor: white)

        #expect(canvas.pixel(atX: 2, y: 2) == .black)
        #expect(canvas.pixel(atX: 3, y: 2) == red)
    }

    @Test("HistoryManager undo/redo and capacity cap")
    func historyManagerUndoRedoAndCapacity() {
        let history = HistoryManager(maxSnapshots: 3)
        let canvas = BitmapCanvas(width: 4, height: 4, fillColor: .white)

        #expect(!history.canUndo)
        #expect(!history.canRedo)

        for i in 0..<5 {
            history.recordBeforeChange(canvas.snapshot())
            canvas.setPixel(x: 0, y: 0, color: RGBAColor(r: UInt8(i * 40), g: 0, b: 0))
        }

        var undoCount = 0
        while let prev = history.undo(current: canvas.snapshot()) {
            canvas.restore(from: prev)
            undoCount += 1
        }
        #expect(undoCount == 3)
        #expect(history.canRedo)

        let redone = history.redo(current: canvas.snapshot())
        #expect(redone != nil)
    }

    @Test("TransformEngine rotate, flip, and invert colors")
    func transformEngineRotateFlipAndInvert() {
        let red = RGBAColor(hex: 0xED1C24)
        let blue = RGBAColor(hex: 0x00A2E8)
        let pixels: [UInt8] = [
            red.r, red.g, red.b, 255,
            blue.r, blue.g, blue.b, 255
        ]

        let rot = TransformEngine.rotateOrFlip(pixels: pixels, width: 2, height: 1, operation: .rotateRight90)
        #expect(rot.width == 1)
        #expect(rot.height == 2)
        #expect(rot.pixels[0] == red.r)
        #expect(rot.pixels[4] == blue.r)

        let flipH = TransformEngine.rotateOrFlip(pixels: pixels, width: 2, height: 1, operation: .flipHorizontal)
        #expect(flipH.pixels[0] == blue.r)
        #expect(flipH.pixels[4] == red.r)

        let inv = TransformEngine.invertColors(pixels: pixels)
        #expect(inv[0] == 255 &- red.r)
        #expect(inv[1] == 255 &- red.g)
        #expect(inv[2] == 255 &- red.b)
        #expect(inv[3] == 255)
    }

    @Test("All 23 Windows 10 shapes produce non-empty CGPaths")
    func all23ShapesProduceValidPaths() {
        #expect(ShapeType.allCases.count == 23)
        let bounds = CGRect(x: 0, y: 0, width: 100, height: 80)
        for shape in ShapeType.allCases {
            let path = ShapeRenderer.path(for: shape, in: bounds)
            #expect(!path.isEmpty)
        }
    }

    @Test("Color Eraser replaces only Color 1 pixels with Color 2")
    func colorEraserReplacesOnlyTargetColor() {
        let canvas = BitmapCanvas(width: 6, height: 6, fillColor: .white)
        let red = RGBAColor(hex: 0xED1C24)
        let blue = RGBAColor(hex: 0x00A2E8)
        let green = RGBAColor(hex: 0x22B14C)
        canvas.setPixel(x: 2, y: 2, color: red)
        canvas.setPixel(x: 3, y: 2, color: blue)

        canvas.stampColorEraserSquare(centerX: 2, centerY: 2, size: 4, targetColor: red, replacementColor: green)
        #expect(canvas.pixel(atX: 2, y: 2) == green) // matched Color 1 -> replaced with Color 2
        #expect(canvas.pixel(atX: 3, y: 2) == blue)  // untouched!
        #expect(canvas.pixel(atX: 1, y: 1) == .white) // untouched!
    }

    @Test("EditColorsModel HSL/RGB round-trip accuracy")
    @MainActor
    func hslRGBRoundTrip() {
        for color in RGBAColor.win10Defaults {
            let (h, s, l) = EditColorsModel.rgbaToHSL(color)
            let roundTripped = EditColorsModel.hslToRGBA(h: h, s: s, l: l)
            #expect(abs(Int(color.r) - Int(roundTripped.r)) <= 1)
            #expect(abs(Int(color.g) - Int(roundTripped.g)) <= 1)
            #expect(abs(Int(color.b) - Int(roundTripped.b)) <= 1)
        }
    }
}
