import AppKit
import SwiftUI

/// Resize handle positions on the canvas perimeter.
private enum ResizeHandle {
    case right
    case bottom
    case bottomRight
}

/// Flipped NSView inside an NSScrollView that renders the bitmap canvas, drop shadow,
/// pixel gridlines, canvas resize handles, and handles low-latency mouse drawing.
final class CanvasDocumentNSView: NSView {
    let appState: AppState

    private let canvasOrigin = CGPoint(x: 10, y: 10)
    private let extraTrailingSpace: CGFloat = 120
    private let handleSize: CGFloat = 6

    private var cachedImage: CGImage?
    private var cachedRevision: Int = -1

    // Drawing state
    private var isDrawing = false
    private var activeStrokeColor: RGBAColor = .black
    private var lastPixelPoint: (Int, Int)?
    private var lastCGPoint: CGPoint?
    private var hoverPixelPoint: (Int, Int)?

    // Canvas resize handle dragging state
    private var activeResizeHandle: ResizeHandle?
    private var previewResizeDimensions: (w: Int, h: Int)?

    // Previous tool for Color Picker auto-return (Win10 Paint behavior)
    private var toolBeforePicker: ToolType = .pencil

    init(appState: AppState) {
        self.appState = appState
        super.init(frame: .zero)
        wantsLayer = true
        updateDocumentFrame()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    func syncWithState() {
        if cachedRevision != appState.canvasRevision {
            cachedImage = appState.canvas.makeCGImage()
            cachedRevision = appState.canvasRevision
        }
        updateDocumentFrame()
        needsDisplay = true
    }

    private func canvasDisplayRect() -> CGRect {
        let zoom = appState.zoom
        return CGRect(
            x: canvasOrigin.x,
            y: canvasOrigin.y,
            width: CGFloat(appState.canvas.width) * zoom,
            height: CGFloat(appState.canvas.height) * zoom
        )
    }

    func updateDocumentFrame() {
        let rect = canvasDisplayRect()
        let requiredW = max(rect.maxX + extraTrailingSpace, enclosingScrollView?.contentSize.width ?? 0)
        let requiredH = max(rect.maxY + extraTrailingSpace, enclosingScrollView?.contentSize.height ?? 0)
        let newSize = CGSize(width: ceil(requiredW), height: ceil(requiredH))
        if frame.size != newSize {
            frame.size = newSize
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        let options: NSTrackingArea.Options = [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect]
        addTrackingArea(NSTrackingArea(rect: bounds, options: options, owner: self, userInfo: nil))
    }

    // MARK: - Coordinate Conversion

    private func pixelPoint(for viewPoint: CGPoint) -> (Int, Int) {
        let zoom = appState.zoom
        let px = Int(floor((viewPoint.x - canvasOrigin.x) / zoom))
        let py = Int(floor((viewPoint.y - canvasOrigin.y) / zoom))
        return (px, py)
    }

    private func canvasCGPoint(for viewPoint: CGPoint) -> CGPoint {
        let zoom = appState.zoom
        return CGPoint(
            x: (viewPoint.x - canvasOrigin.x) / zoom,
            y: (viewPoint.y - canvasOrigin.y) / zoom
        )
    }

    private func isInsideCanvas(_ p: (Int, Int)) -> Bool {
        p.0 >= 0 && p.0 < appState.canvas.width && p.1 >= 0 && p.1 < appState.canvas.height
    }

    // MARK: - Resize Handle Hit Testing

    private func handleRects(for canvasRect: CGRect) -> [(ResizeHandle?, CGRect)] {
        let s = handleSize
        let midX = canvasRect.midX - s / 2
        let midY = canvasRect.midY - s / 2
        return [
            // Inactive handles (visual parity with Windows 10 Paint)
            (nil, CGRect(x: canvasRect.minX - s, y: canvasRect.minY - s, width: s, height: s)),
            (nil, CGRect(x: midX, y: canvasRect.minY - s, width: s, height: s)),
            (nil, CGRect(x: canvasRect.maxX, y: canvasRect.minY - s, width: s, height: s)),
            (nil, CGRect(x: canvasRect.minX - s, y: midY, width: s, height: s)),
            (nil, CGRect(x: canvasRect.minX - s, y: canvasRect.maxY, width: s, height: s)),
            // Active handles
            (.right, CGRect(x: canvasRect.maxX, y: midY, width: s, height: s)),
            (.bottom, CGRect(x: midX, y: canvasRect.maxY, width: s, height: s)),
            (.bottomRight, CGRect(x: canvasRect.maxX, y: canvasRect.maxY, width: s, height: s)),
        ]
    }

    private func hitTestResizeHandle(at point: CGPoint) -> ResizeHandle? {
        let rect = canvasDisplayRect()
        for (handle, hRect) in handleRects(for: rect) {
            if let handle, hRect.insetBy(dx: -3, dy: -3).contains(point) {
                return handle
            }
        }
        return nil
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        // Windows 10 Paint classic blue-gray workspace background (#CFD8E6)
        ctx.setFillColor(NSColor(srgbRed: 207/255, green: 216/255, blue: 230/255, alpha: 1).cgColor)
        ctx.fill(dirtyRect)

        let canvasRect = canvasDisplayRect()

        // Subtle drop shadow behind canvas
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 2, height: 2),
            blur: 5,
            color: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.22).cgColor
        )
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(canvasRect)
        ctx.restoreGState()

        // Crisp bitmap rendering (nearest-neighbor, no blurring when zoomed in)
        if let cgImage = cachedImage ?? appState.canvas.makeCGImage() {
            cachedImage = cgImage
            ctx.saveGState()
            ctx.interpolationQuality = .none
            // Because NSView is flipped, unflip locally for CGContext.draw(_:in:)
            ctx.translateBy(x: canvasRect.minX, y: canvasRect.maxY)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: canvasRect.width, height: canvasRect.height))
            ctx.restoreGState()
        }

        // Optional pixel gridlines when zoomed in >= 200%
        if appState.showGridlines && appState.zoom >= 2.0 {
            drawGridlines(in: ctx, canvasRect: canvasRect)
        }

        // Canvas resize handles
        drawResizeHandles(in: ctx, canvasRect: canvasRect)

        // Eraser square cursor preview on hover
        if appState.selectedTool == .eraser, let hp = hoverPixelPoint, isInsideCanvas(hp), activeResizeHandle == nil {
            let eSize = appState.strokeSize.eraserSize
            let half = eSize / 2
            let zoom = appState.zoom
            let previewRect = CGRect(
                x: canvasOrigin.x + CGFloat(hp.0 - half) * zoom,
                y: canvasOrigin.y + CGFloat(hp.1 - half) * zoom,
                width: CGFloat(eSize) * zoom,
                height: CGFloat(eSize) * zoom
            )
            ctx.saveGState()
            ctx.setFillColor(appState.color2.cgColor)
            ctx.fill(previewRect)
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineWidth(1)
            ctx.stroke(previewRect.insetBy(dx: 0.5, dy: 0.5))
            ctx.restoreGState()
        }

        // Live dashed preview rectangle when dragging a canvas resize handle
        if let preview = previewResizeDimensions {
            let zoom = appState.zoom
            let previewRect = CGRect(
                x: canvasOrigin.x,
                y: canvasOrigin.y,
                width: CGFloat(preview.w) * zoom,
                height: CGFloat(preview.h) * zoom
            )
            ctx.saveGState()
            ctx.setStrokeColor(NSColor.black.cgColor)
            ctx.setLineWidth(1)
            ctx.setLineDash(phase: 0, lengths: [4, 3])
            ctx.stroke(previewRect.insetBy(dx: 0.5, dy: 0.5))
            ctx.restoreGState()
        }
    }

    private func drawGridlines(in ctx: CGContext, canvasRect: CGRect) {
        let zoom = appState.zoom
        let w = appState.canvas.width
        let h = appState.canvas.height

        ctx.saveGState()
        ctx.setStrokeColor(NSColor(srgbRed: 0.55, green: 0.55, blue: 0.55, alpha: 0.35).cgColor)
        ctx.setLineWidth(0.5)

        for x in 1..<w {
            let vx = canvasRect.minX + CGFloat(x) * zoom
            ctx.move(to: CGPoint(x: vx, y: canvasRect.minY))
            ctx.addLine(to: CGPoint(x: vx, y: canvasRect.maxY))
        }
        for y in 1..<h {
            let vy = canvasRect.minY + CGFloat(y) * zoom
            ctx.move(to: CGPoint(x: canvasRect.minX, y: vy))
            ctx.addLine(to: CGPoint(x: canvasRect.maxX, y: vy))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawResizeHandles(in ctx: CGContext, canvasRect: CGRect) {
        for (handle, hRect) in handleRects(for: canvasRect) {
            ctx.saveGState()
            if handle != nil {
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fill(hRect)
                ctx.setStrokeColor(NSColor(srgbRed: 0.35, green: 0.45, blue: 0.65, alpha: 1).cgColor)
                ctx.setLineWidth(1)
                ctx.stroke(hRect.insetBy(dx: 0.5, dy: 0.5))
            } else {
                ctx.setFillColor(NSColor(srgbRed: 0.85, green: 0.89, blue: 0.94, alpha: 0.9).cgColor)
                ctx.fill(hRect)
                ctx.setStrokeColor(NSColor(srgbRed: 0.68, green: 0.74, blue: 0.82, alpha: 1).cgColor)
                ctx.setLineWidth(1)
                ctx.stroke(hRect.insetBy(dx: 0.5, dy: 0.5))
            }
            ctx.restoreGState()
        }
    }

    // MARK: - Mouse Events

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        updateCursorAndStatus(at: pt)
    }

    override func mouseExited(with event: NSEvent) {
        appState.cursorPosition = nil
        hoverPixelPoint = nil
        NSCursor.arrow.set()
        if appState.selectedTool == .eraser {
            needsDisplay = true
        }
    }

    private func updateCursorAndStatus(at viewPoint: CGPoint) {
        if let handle = hitTestResizeHandle(at: viewPoint) {
            switch handle {
            case .right: NSCursor.resizeLeftRight.set()
            case .bottom: NSCursor.resizeUpDown.set()
            case .bottomRight: NSCursor.crosshair.set()
            }
            appState.cursorPosition = nil
            return
        }

        let px = pixelPoint(for: viewPoint)
        if isInsideCanvas(px) {
            appState.cursorPosition = px
            hoverPixelPoint = px
            switch appState.selectedTool {
            case .pencil, .brush, .fill, .colorPicker, .magnifier, .select:
                NSCursor.crosshair.set()
            case .text:
                NSCursor.iBeam.set()
            case .eraser:
                NSCursor.crosshair.set()
                needsDisplay = true
            }
        } else {
            appState.cursorPosition = nil
            hoverPixelPoint = nil
            NSCursor.arrow.set()
        }
    }

    override func mouseDown(with event: NSEvent) {
        handlePointerDown(with: event, isRightButton: false)
    }

    override func rightMouseDown(with event: NSEvent) {
        handlePointerDown(with: event, isRightButton: true)
    }

    override func mouseDragged(with event: NSEvent) {
        handlePointerDragged(with: event)
    }

    override func rightMouseDragged(with event: NSEvent) {
        handlePointerDragged(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        handlePointerUp()
    }

    override func rightMouseUp(with event: NSEvent) {
        handlePointerUp()
    }

    private func handlePointerDown(with event: NSEvent, isRightButton: Bool) {
        window?.makeFirstResponder(self)
        let viewPt = convert(event.locationInWindow, from: nil)

        // Check canvas resize handles first (left button only)
        if !isRightButton, let handle = hitTestResizeHandle(at: viewPt) {
            activeResizeHandle = handle
            previewResizeDimensions = (appState.canvas.width, appState.canvas.height)
            appState.activeDragSize = previewResizeDimensions
            needsDisplay = true
            return
        }

        let px = pixelPoint(for: viewPt)
        let cgPt = canvasCGPoint(for: viewPt)
        guard isInsideCanvas(px) else { return }

        if appState.selectedTool != .colorPicker {
            toolBeforePicker = appState.selectedTool
        }

        switch appState.selectedTool {
        case .magnifier:
            if isRightButton {
                appState.zoomOut()
            } else {
                appState.zoomIn()
            }

        case .colorPicker:
            if let sampled = appState.canvas.pixel(atX: px.0, y: px.1) {
                if isRightButton {
                    appState.color2 = sampled
                } else {
                    appState.color1 = sampled
                }
                appState.selectedTool = toolBeforePicker
            }

        case .fill:
            let fillColor = isRightButton ? appState.color2 : appState.color1
            appState.beginCanvasMutation()
            if appState.canvas.floodFill(atX: px.0, y: px.1, replacementColor: fillColor) {
                appState.notifyCanvasMutated()
                refreshBitmapAndRedraw()
            }

        case .pencil:
            appState.beginCanvasMutation()
            isDrawing = true
            activeStrokeColor = isRightButton ? appState.color2 : appState.color1
            lastPixelPoint = px
            appState.canvas.stampSquare(centerX: px.0, centerY: px.1, size: appState.strokeSize.pencilSize, color: activeStrokeColor)
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        case .eraser:
            appState.beginCanvasMutation()
            isDrawing = true
            // Eraser always erases to Color 2 in Windows 10 Paint
            activeStrokeColor = appState.color2
            lastPixelPoint = px
            appState.canvas.stampSquare(centerX: px.0, centerY: px.1, size: appState.strokeSize.eraserSize, color: activeStrokeColor)
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        case .brush:
            appState.beginCanvasMutation()
            isDrawing = true
            activeStrokeColor = isRightButton ? appState.color2 : appState.color1
            lastCGPoint = cgPt
            let brushWidth = CGFloat(appState.strokeSize.rawValue) * 1.5
            appState.canvas.drawSmoothBrushLine(from: cgPt, to: cgPt, size: brushWidth, color: activeStrokeColor)
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        case .text, .select:
            // Coming in Phase 3 & 4
            break
        }
    }

    private func handlePointerDragged(with event: NSEvent) {
        let viewPt = convert(event.locationInWindow, from: nil)

        if let handle = activeResizeHandle {
            let px = pixelPoint(for: viewPt)
            var newW = appState.canvas.width
            var newH = appState.canvas.height
            switch handle {
            case .right:
                newW = max(1, px.0)
            case .bottom:
                newH = max(1, px.1)
            case .bottomRight:
                newW = max(1, px.0)
                newH = max(1, px.1)
            }
            previewResizeDimensions = (newW, newH)
            appState.activeDragSize = (newW, newH)
            needsDisplay = true
            return
        }

        guard isDrawing else { return }
        let px = pixelPoint(for: viewPt)
        let cgPt = canvasCGPoint(for: viewPt)
        appState.cursorPosition = isInsideCanvas(px) ? px : nil
        hoverPixelPoint = px

        switch appState.selectedTool {
        case .pencil:
            let start = lastPixelPoint ?? px
            appState.canvas.drawAliasedLine(from: start, to: px, size: appState.strokeSize.pencilSize, color: activeStrokeColor)
            lastPixelPoint = px
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        case .eraser:
            let start = lastPixelPoint ?? px
            appState.canvas.drawAliasedLine(from: start, to: px, size: appState.strokeSize.eraserSize, color: activeStrokeColor)
            lastPixelPoint = px
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        case .brush:
            let start = lastCGPoint ?? cgPt
            let brushWidth = CGFloat(appState.strokeSize.rawValue) * 1.5
            appState.canvas.drawSmoothBrushLine(from: start, to: cgPt, size: brushWidth, color: activeStrokeColor)
            lastCGPoint = cgPt
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        default:
            break
        }
    }

    private func handlePointerUp() {
        if activeResizeHandle != nil, let preview = previewResizeDimensions {
            activeResizeHandle = nil
            previewResizeDimensions = nil
            appState.activeDragSize = nil
            appState.resizeCanvas(width: preview.w, height: preview.h)
            syncWithState()
            return
        }

        isDrawing = false
        lastPixelPoint = nil
        lastCGPoint = nil
    }

    private func refreshBitmapAndRedraw() {
        cachedImage = appState.canvas.makeCGImage()
        cachedRevision = appState.canvasRevision
        needsDisplay = true
    }
}
