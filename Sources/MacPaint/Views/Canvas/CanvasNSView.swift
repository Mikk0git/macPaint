import AppKit
import SwiftUI

/// Resize handle positions on the canvas perimeter.
private enum CanvasResizeHandle {
    case right
    case bottom
    case bottomRight
}

/// 8 resize handle positions on an active floating selection box.
private enum SelectionHandle: CaseIterable {
    case topLeft, top, topRight
    case left, right
    case bottomLeft, bottom, bottomRight
}

/// Flipped NSView inside an NSScrollView that renders the bitmap canvas, drop shadow,
/// pixel gridlines, canvas resize handles, floating selection overlay, and handles low-latency mouse & keyboard events.
final class CanvasDocumentNSView: NSView, NSTextViewDelegate {
    let appState: AppState

    private let canvasOrigin = CGPoint(x: 10, y: 10)
    private let extraTrailingSpace: CGFloat = 120
    private let handleSize: CGFloat = 6

    private var cachedImage: CGImage?
    private var cachedRevision: Int = -1

    // Drawing state
    private let brushEngine = BrushEngine()
    private var isDrawing = false
    private var isColorErasing = false
    private var activeStrokeColor: RGBAColor = .black
    private var lastPixelPoint: (Int, Int)?
    private var lastCGPoint: CGPoint?
    private var hoverPixelPoint: (Int, Int)?
    private var airbrushTimer: Timer?

    // Canvas resize handle dragging state
    private var activeCanvasResizeHandle: CanvasResizeHandle?
    private var previewCanvasResizeDimensions: (w: Int, h: Int)?

    // Selection creation / manipulation state
    private var isCreatingRectSelection = false
    private var rectSelectionStart: CGPoint = .zero
    private var rectSelectionCurrent: CGPoint = .zero
    private var isCreatingFreeFormSelection = false
    private var freeFormPoints: [CGPoint] = []

    private var isDraggingSelection = false
    private var selectionDragOriginMouse: CGPoint = .zero
    private var selectionDragOriginRect: CGRect = .zero

    private var activeSelectionHandle: SelectionHandle?
    private var selectionResizeOriginMouse: CGPoint = .zero
    private var selectionResizeOriginRect: CGRect = .zero

    // Shape creation / editing state
    private var isDraggingNewShape = false
    private var shapeDragStart: CGPoint = .zero
    private var isMovingActiveShape = false
    private var shapeMoveOriginMouse: CGPoint = .zero
    private var shapeMoveOriginRect: CGRect = .zero
    private var shapeMoveOriginStart: CGPoint = .zero
    private var shapeMoveOriginEnd: CGPoint = .zero
    private var activeShapeHandle: SelectionHandle?
    private var shapeResizeOriginMouse: CGPoint = .zero
    private var shapeResizeOriginRect: CGRect = .zero

    // Live Text tool editor & manipulation
    private var textEditorView: NSTextView?
    private var isMovingTextBox = false
    private var textBoxMoveOriginMouse: CGPoint = .zero
    private var textBoxMoveOriginRect: CGRect = .zero
    private var activeTextBoxHandle: SelectionHandle?
    private var textBoxResizeOriginMouse: CGPoint = .zero
    private var textBoxResizeOriginRect: CGRect = .zero
    private var pinchAccumulatedDelta: CGFloat = 0

    // Previous tool for Color Picker auto-return (Win10 Paint behavior)
    private var toolBeforePicker: ToolType = .pencil

    init(appState: AppState) {
        self.appState = appState
        super.init(frame: .zero)
        wantsLayer = true
        registerForDraggedTypes([.fileURL])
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
        syncTextEditor()
        needsDisplay = true
    }

    private func syncTextEditor() {
        guard let box = appState.activeTextBox else {
            if let tv = textEditorView {
                tv.removeFromSuperview()
                textEditorView = nil
            }
            return
        }

        let dispRect = displayRect(forCanvasRect: box.rect)
        let tv: NSTextView
        if let existing = textEditorView {
            tv = existing
        } else {
            tv = NSTextView(frame: dispRect)
            tv.delegate = self
            tv.isRichText = false
            tv.importsGraphics = false
            tv.isVerticallyResizable = true
            tv.isHorizontallyResizable = false
            tv.textContainerInset = NSSize(width: 2, height: 2)
            tv.textContainer?.lineFragmentPadding = 0
            addSubview(tv)
            textEditorView = tv
            window?.makeFirstResponder(tv)
        }

        if tv.frame != dispRect {
            tv.frame = dispRect
        }
        tv.drawsBackground = appState.textOpaqueBackground
        tv.backgroundColor = appState.textOpaqueBackground ? appState.color2.nsColor : .clear
        tv.insertionPointColor = appState.color1.nsColor

        let scaledFont = NSFont(
            descriptor: appState.currentNSFont().fontDescriptor,
            size: max(6, appState.textFontSize * appState.zoom)
        ) ?? appState.currentNSFont()
        var typingAttrs: [NSAttributedString.Key: Any] = [
            .font: scaledFont,
            .foregroundColor: appState.color1.nsColor
        ]
        if appState.textUnderline {
            typingAttrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        if appState.textStrikethrough {
            typingAttrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }
        tv.typingAttributes = typingAttrs
        if tv.string != box.text {
            tv.string = box.text
        }
        if let storage = tv.textStorage, storage.length > 0 {
            storage.setAttributes(typingAttrs, range: NSRange(location: 0, length: storage.length))
        }
    }

    func textDidChange(_ notification: Notification) {
        guard let tv = textEditorView, var box = appState.activeTextBox else { return }
        box.text = tv.string
        // Auto-expand box height if text grows
        if let lm = tv.layoutManager, let tc = tv.textContainer {
            lm.ensureLayout(for: tc)
            let usedH = lm.usedRect(for: tc).height + 10
            let minCanvasH = usedH / max(0.125, appState.zoom)
            if minCanvasH > box.rect.height {
                box.rect.size.height = ceil(minCanvasH)
            }
        }
        appState.activeTextBox = box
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

    private func displayRect(forCanvasRect r: CGRect) -> CGRect {
        let zoom = appState.zoom
        return CGRect(
            x: canvasOrigin.x + r.origin.x * zoom,
            y: canvasOrigin.y + r.origin.y * zoom,
            width: r.size.width * zoom,
            height: r.size.height * zoom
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

    // MARK: - Drag & Drop Image Files

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        return imageURLFromDragging(sender) != nil ? .copy : []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let url = imageURLFromDragging(sender) else { return false }
        appState.openDocument(url: url)
        return true
    }

    private func imageURLFromDragging(_ sender: NSDraggingInfo) -> URL? {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
              let first = urls.first else { return nil }
        let ext = first.pathExtension.lowercased()
        let allowed: Set<String> = ["png", "jpg", "jpeg", "heic", "heif", "webp", "bmp", "gif", "tif", "tiff"]
        return allowed.contains(ext) ? first : nil
    }

    // MARK: - Trackpad Pinch-to-Zoom

    override func magnify(with event: NSEvent) {
        pinchAccumulatedDelta += event.magnification
        if pinchAccumulatedDelta > 0.18 {
            appState.zoomIn()
            pinchAccumulatedDelta = 0
        } else if pinchAccumulatedDelta < -0.18 {
            appState.zoomOut()
            pinchAccumulatedDelta = 0
        }
    }

    // MARK: - Context Menu on Active Selection

    private func showSelectionContextMenu(with event: NSEvent) {
        let menu = NSMenu(title: "Selection")
        menu.addItem(makeMenuItem("Cut", action: #selector(ctxCut)))
        menu.addItem(makeMenuItem("Copy", action: #selector(ctxCopy)))
        menu.addItem(makeMenuItem("Paste", action: #selector(ctxPaste)))
        menu.addItem(.separator())
        menu.addItem(makeMenuItem("Crop", action: #selector(ctxCrop)))
        menu.addItem(makeMenuItem("Select all", action: #selector(ctxSelectAll)))
        menu.addItem(makeMenuItem("Invert selection", action: #selector(ctxInvertSelection)))
        menu.addItem(makeMenuItem("Delete", action: #selector(ctxDelete)))
        menu.addItem(.separator())

        let rotateItem = NSMenuItem(title: "Rotate", action: nil, keyEquivalent: "")
        let rotateMenu = NSMenu(title: "Rotate")
        rotateMenu.addItem(makeMenuItem("Rotate right 90°", action: #selector(ctxRotateRight)))
        rotateMenu.addItem(makeMenuItem("Rotate left 90°", action: #selector(ctxRotateLeft)))
        rotateMenu.addItem(makeMenuItem("Rotate 180°", action: #selector(ctxRotate180)))
        rotateMenu.addItem(.separator())
        rotateMenu.addItem(makeMenuItem("Flip vertical", action: #selector(ctxFlipV)))
        rotateMenu.addItem(makeMenuItem("Flip horizontal", action: #selector(ctxFlipH)))
        rotateItem.submenu = rotateMenu
        menu.addItem(rotateItem)

        menu.addItem(makeMenuItem("Resize...", action: #selector(ctxResize)))
        menu.addItem(makeMenuItem("Invert color", action: #selector(ctxInvertColor)))
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    private func makeMenuItem(_ title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func ctxCut() { appState.cutSelection(); syncWithState() }
    @objc private func ctxCopy() { appState.copySelection() }
    @objc private func ctxPaste() { appState.pasteFromClipboard(); syncWithState() }
    @objc private func ctxCrop() { appState.cropToSelection(); syncWithState() }
    @objc private func ctxSelectAll() { appState.selectAll(); syncWithState() }
    @objc private func ctxInvertSelection() { appState.invertSelection(); syncWithState() }
    @objc private func ctxDelete() { appState.deleteSelection(); syncWithState() }
    @objc private func ctxRotateRight() { appState.applyRotate(.rotateRight90); syncWithState() }
    @objc private func ctxRotateLeft() { appState.applyRotate(.rotateLeft90); syncWithState() }
    @objc private func ctxRotate180() { appState.applyRotate(.rotate180); syncWithState() }
    @objc private func ctxFlipV() { appState.applyRotate(.flipVertical); syncWithState() }
    @objc private func ctxFlipH() { appState.applyRotate(.flipHorizontal); syncWithState() }
    @objc private func ctxResize() { appState.showResizeSkewSheet = true }
    @objc private func ctxInvertColor() { appState.invertColors(); syncWithState() }

    private func hitTestTextBoxHandle(at point: CGPoint) -> SelectionHandle? {
        guard let box = appState.activeTextBox else { return nil }
        let disp = displayRect(forCanvasRect: box.rect)
        for (handle, hRect) in selectionHandleRects(for: disp) {
            if hRect.insetBy(dx: -5, dy: -5).contains(point) {
                return handle
            }
        }
        return nil
    }

    private func isOnTextBoxBorder(_ point: CGPoint) -> Bool {
        guard let box = appState.activeTextBox else { return false }
        let disp = displayRect(forCanvasRect: box.rect)
        let outer = disp.insetBy(dx: -5, dy: -5)
        let inner = disp.insetBy(dx: 5, dy: 5)
        return outer.contains(point) && !inner.contains(point)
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

    private func canvasHandleRects(for canvasRect: CGRect) -> [(CanvasResizeHandle?, CGRect)] {
        let s = handleSize
        let midX = canvasRect.midX - s / 2
        let midY = canvasRect.midY - s / 2
        return [
            (nil, CGRect(x: canvasRect.minX - s, y: canvasRect.minY - s, width: s, height: s)),
            (nil, CGRect(x: midX, y: canvasRect.minY - s, width: s, height: s)),
            (nil, CGRect(x: canvasRect.maxX, y: canvasRect.minY - s, width: s, height: s)),
            (nil, CGRect(x: canvasRect.minX - s, y: midY, width: s, height: s)),
            (nil, CGRect(x: canvasRect.minX - s, y: canvasRect.maxY, width: s, height: s)),
            (.right, CGRect(x: canvasRect.maxX, y: midY, width: s, height: s)),
            (.bottom, CGRect(x: midX, y: canvasRect.maxY, width: s, height: s)),
            (.bottomRight, CGRect(x: canvasRect.maxX, y: canvasRect.maxY, width: s, height: s)),
        ]
    }

    private func hitTestCanvasResizeHandle(at point: CGPoint) -> CanvasResizeHandle? {
        let rect = canvasDisplayRect()
        for (handle, hRect) in canvasHandleRects(for: rect) {
            if let handle, hRect.insetBy(dx: -3, dy: -3).contains(point) {
                return handle
            }
        }
        return nil
    }

    private func selectionHandleRects(for selDisplayRect: CGRect) -> [(SelectionHandle, CGRect)] {
        let s: CGFloat = 5
        let hs = s / 2
        return [
            (.topLeft, CGRect(x: selDisplayRect.minX - hs, y: selDisplayRect.minY - hs, width: s, height: s)),
            (.top, CGRect(x: selDisplayRect.midX - hs, y: selDisplayRect.minY - hs, width: s, height: s)),
            (.topRight, CGRect(x: selDisplayRect.maxX - hs, y: selDisplayRect.minY - hs, width: s, height: s)),
            (.left, CGRect(x: selDisplayRect.minX - hs, y: selDisplayRect.midY - hs, width: s, height: s)),
            (.right, CGRect(x: selDisplayRect.maxX - hs, y: selDisplayRect.midY - hs, width: s, height: s)),
            (.bottomLeft, CGRect(x: selDisplayRect.minX - hs, y: selDisplayRect.maxY - hs, width: s, height: s)),
            (.bottom, CGRect(x: selDisplayRect.midX - hs, y: selDisplayRect.maxY - hs, width: s, height: s)),
            (.bottomRight, CGRect(x: selDisplayRect.maxX - hs, y: selDisplayRect.maxY - hs, width: s, height: s)),
        ]
    }

    private func hitTestSelectionHandle(at point: CGPoint) -> SelectionHandle? {
        guard let sel = appState.floatingSelection else { return nil }
        let selDisplay = displayRect(forCanvasRect: sel.rect)
        for (handle, hRect) in selectionHandleRects(for: selDisplay) {
            if hRect.insetBy(dx: -4, dy: -4).contains(point) {
                return handle
            }
        }
        return nil
    }

    private func hitTestActiveShapeHandle(at point: CGPoint) -> SelectionHandle? {
        guard let shape = appState.activeShape,
              shape.type != .line, shape.type != .curve, shape.type != .polygon else { return nil }
        let disp = displayRect(forCanvasRect: shape.rect)
        for (handle, hRect) in selectionHandleRects(for: disp) {
            if hRect.insetBy(dx: -4, dy: -4).contains(point) {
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

        // Crisp bitmap rendering (nearest-neighbor)
        if let cgImage = cachedImage ?? appState.canvas.makeCGImage() {
            cachedImage = cgImage
            ctx.saveGState()
            ctx.interpolationQuality = .none
            ctx.translateBy(x: canvasRect.minX, y: canvasRect.maxY)
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: canvasRect.width, height: canvasRect.height))
            ctx.restoreGState()
        }

        // Floating selection pixels (clipped to canvas bounds)
        if let sel = appState.floatingSelection {
            if sel.isLifted {
                drawFloatingSelectionPixels(sel, in: ctx, canvasRect: canvasRect)
            }
        }

        // Active shape live preview (clipped to canvas bounds)
        if let shape = appState.activeShape {
            ctx.saveGState()
            ctx.clip(to: canvasRect)
            ctx.translateBy(x: canvasOrigin.x, y: canvasOrigin.y)
            ctx.scaleBy(x: appState.zoom, y: appState.zoom)
            ShapeRenderer.draw(
                activeShape: shape,
                in: ctx,
                outlineColor: appState.color1,
                fillColor: appState.color2,
                outlineStyle: appState.shapeOutlineStyle,
                fillStyle: appState.shapeFillStyle,
                lineWidth: CGFloat(appState.strokeSize.rawValue)
            )
            ctx.restoreGState()
        }

        // Optional pixel gridlines when zoomed in >= 200%
        if appState.showGridlines && appState.zoom >= 2.0 {
            drawGridlines(in: ctx, canvasRect: canvasRect)
        }

        // Floating selection dashed frame & 8 resize handles
        if let sel = appState.floatingSelection {
            drawSelectionOverlay(for: sel.rect, in: ctx)
        }

        // Active shape dashed frame & 8 resize handles
        if let shape = appState.activeShape, !isDraggingNewShape {
            if shape.type != .line && shape.type != .curve && shape.type != .polygon {
                drawSelectionOverlay(for: shape.rect, in: ctx)
            } else {
                let bounds = ShapeRenderer.path(for: shape).boundingBox
                if bounds.width > 0 || bounds.height > 0 {
                    drawDashedBox(displayRect(forCanvasRect: bounds.insetBy(dx: -2, dy: -2)), in: ctx)
                }
            }
        }

        // Active text box dashed frame & 8 resize handles
        if let box = appState.activeTextBox {
            drawSelectionOverlay(for: box.rect, in: ctx)
        }

        // Live marquee when dragging a new rectangular selection
        if isCreatingRectSelection {
            let r = normalizedRect(from: rectSelectionStart, to: rectSelectionCurrent)
            let disp = displayRect(forCanvasRect: r)
            drawDashedBox(disp, in: ctx)
        }

        // Live lasso when dragging a new free-form selection
        if isCreatingFreeFormSelection && freeFormPoints.count >= 2 {
            drawFreeFormPreview(in: ctx)
        }

        // Canvas resize handles
        drawCanvasResizeHandles(in: ctx, canvasRect: canvasRect)

        // Eraser square cursor preview on hover
        if appState.selectedTool == .eraser, let hp = hoverPixelPoint, isInsideCanvas(hp), activeCanvasResizeHandle == nil {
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

        // Magnifier zoom viewport preview box on hover (authentic Win10 Paint detail)
        if appState.selectedTool == .magnifier, let hp = hoverPixelPoint, isInsideCanvas(hp),
           let visible = enclosingScrollView?.contentView.bounds {
            let nextZoom = AppState.zoomLevels.first(where: { $0 > appState.zoom + 0.001 }) ?? appState.zoom
            if nextZoom > appState.zoom {
                let ratio = appState.zoom / nextZoom
                let boxW = visible.width * ratio
                let boxH = visible.height * ratio
                let centerX = canvasOrigin.x + CGFloat(hp.0) * appState.zoom
                let centerY = canvasOrigin.y + CGFloat(hp.1) * appState.zoom
                let magRect = CGRect(x: centerX - boxW / 2, y: centerY - boxH / 2, width: boxW, height: boxH)
                    .intersection(canvasRect)
                ctx.saveGState()
                ctx.setStrokeColor(NSColor.black.cgColor)
                ctx.setLineWidth(1)
                ctx.stroke(magRect.insetBy(dx: 0.5, dy: 0.5))
                ctx.restoreGState()
            }
        }

        // Live dashed preview rectangle when dragging a canvas resize handle
        if let preview = previewCanvasResizeDimensions {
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

    private func drawFloatingSelectionPixels(_ sel: FloatingSelection, in ctx: CGContext, canvasRect: CGRect) {
        let rendered = sel.renderedBuffer()
        var displayPixels = rendered.pixels
        let keyColor: RGBAColor? = appState.transparentSelection ? appState.color2 : nil

        if rendered.mask != nil || keyColor != nil {
            let count = rendered.width * rendered.height
            displayPixels.withUnsafeMutableBufferPointer { buf in
                for i in 0..<count {
                    let idx = i * 4
                    let maskedOut = rendered.mask != nil && rendered.mask![i] == 0
                    let keyedOut = keyColor != nil &&
                        buf[idx] == keyColor!.r &&
                        buf[idx + 1] == keyColor!.g &&
                        buf[idx + 2] == keyColor!.b
                    if maskedOut || keyedOut {
                        buf[idx] = 0
                        buf[idx + 1] = 0
                        buf[idx + 2] = 0
                        buf[idx + 3] = 0
                    }
                }
            }
        }

        guard let img = TransformEngine.makeCGImage(pixels: displayPixels, width: rendered.width, height: rendered.height) else {
            return
        }

        let selDisp = displayRect(forCanvasRect: sel.rect)
        ctx.saveGState()
        ctx.clip(to: canvasRect)
        ctx.interpolationQuality = .none
        ctx.translateBy(x: selDisp.minX, y: selDisp.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: selDisp.width, height: selDisp.height))
        ctx.restoreGState()
    }

    private func drawDashedBox(_ rect: CGRect, in ctx: CGContext) {
        let r = rect.insetBy(dx: 0.5, dy: 0.5)
        ctx.saveGState()
        // White backing
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(1)
        ctx.stroke(r)
        // Windows 10 Paint blue dashes
        ctx.setStrokeColor(NSColor(srgbRed: 0.15, green: 0.55, blue: 0.90, alpha: 1).cgColor)
        ctx.setLineWidth(1)
        ctx.setLineDash(phase: 0, lengths: [4, 4])
        ctx.stroke(r)
        ctx.restoreGState()
    }

    private func drawSelectionOverlay(for canvasSelRect: CGRect, in ctx: CGContext) {
        let disp = displayRect(forCanvasRect: canvasSelRect)
        drawDashedBox(disp, in: ctx)

        for (_, hRect) in selectionHandleRects(for: disp) {
            ctx.saveGState()
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(hRect)
            ctx.setStrokeColor(NSColor(srgbRed: 0.15, green: 0.45, blue: 0.78, alpha: 1).cgColor)
            ctx.setLineWidth(1)
            ctx.stroke(hRect.insetBy(dx: 0.5, dy: 0.5))
            ctx.restoreGState()
        }
    }

    private func drawFreeFormPreview(in ctx: CGContext) {
        let zoom = appState.zoom
        ctx.saveGState()
        ctx.setStrokeColor(NSColor(srgbRed: 0.15, green: 0.55, blue: 0.90, alpha: 1).cgColor)
        ctx.setLineWidth(1)
        ctx.setLineDash(phase: 0, lengths: [4, 3])
        ctx.beginPath()
        for (i, pt) in freeFormPoints.enumerated() {
            let vp = CGPoint(x: canvasOrigin.x + pt.x * zoom, y: canvasOrigin.y + pt.y * zoom)
            if i == 0 { ctx.move(to: vp) } else { ctx.addLine(to: vp) }
        }
        ctx.strokePath()
        ctx.restoreGState()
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

    private func drawCanvasResizeHandles(in ctx: CGContext, canvasRect: CGRect) {
        for (handle, hRect) in canvasHandleRects(for: canvasRect) {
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

    // MARK: - Keyboard Events

    override func keyDown(with event: NSEvent) {
        if appState.activeShape != nil {
            switch event.keyCode {
            case 36, 76: // Return / Enter -> commit shape
                appState.commitShape()
                syncWithState()
                return
            case 53, 51, 117: // Escape / Delete -> cancel shape
                appState.cancelActiveShape()
                syncWithState()
                return
            default:
                break
            }
        }

        if appState.floatingSelection != nil {
            let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
            switch event.keyCode {
            case 51, 117: // Backspace / Forward Delete
                appState.deleteSelection()
                syncWithState()
                return
            case 53, 36, 76: // Escape / Return / Enter
                appState.commitSelection()
                syncWithState()
                return
            case 123: // Left
                appState.nudgeSelection(dx: -step, dy: 0)
                needsDisplay = true
                return
            case 124: // Right
                appState.nudgeSelection(dx: step, dy: 0)
                needsDisplay = true
                return
            case 125: // Down
                appState.nudgeSelection(dx: 0, dy: step)
                needsDisplay = true
                return
            case 126: // Up
                appState.nudgeSelection(dx: 0, dy: -step)
                needsDisplay = true
                return
            default:
                break
            }
        }
        super.keyDown(with: event)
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
        if appState.selectedTool == .eraser || appState.selectedTool == .magnifier {
            needsDisplay = true
        }
    }

    private func updateCursorAndStatus(at viewPoint: CGPoint) {
        if let selHandle = hitTestSelectionHandle(at: viewPoint) {
            switch selHandle {
            case .left, .right: NSCursor.resizeLeftRight.set()
            case .top, .bottom: NSCursor.resizeUpDown.set()
            default: NSCursor.crosshair.set()
            }
            return
        }

        if let sel = appState.floatingSelection, displayRect(forCanvasRect: sel.rect).contains(viewPoint) {
            NSCursor.openHand.set()
            let px = pixelPoint(for: viewPoint)
            appState.cursorPosition = isInsideCanvas(px) ? px : nil
            return
        }

        if let handle = hitTestCanvasResizeHandle(at: viewPoint) {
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
            case .pencil:
                ToolCursors.pencil.set()
            case .fill:
                ToolCursors.bucket.set()
            case .colorPicker:
                ToolCursors.eyedropper.set()
            case .magnifier:
                ToolCursors.magnifier.set()
                needsDisplay = true
            case .brush, .select, .shape:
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
        let cgPt = canvasCGPoint(for: viewPt)

        // 0. Active Text Box: check 8 resize handles, border move, or clicking outside to commit
        if let box = appState.activeTextBox {
            if !isRightButton, let tHandle = hitTestTextBoxHandle(at: viewPt) {
                activeTextBoxHandle = tHandle
                textBoxResizeOriginMouse = cgPt
                textBoxResizeOriginRect = box.rect
                return
            }
            if !isRightButton && isOnTextBoxBorder(viewPt) {
                isMovingTextBox = true
                textBoxMoveOriginMouse = cgPt
                textBoxMoveOriginRect = box.rect
                NSCursor.closedHand.set()
                return
            }
            if !displayRect(forCanvasRect: box.rect).contains(viewPt) {
                appState.commitTextBox()
                syncWithState()
                if appState.selectedTool == .text {
                    let px = pixelPoint(for: viewPt)
                    if isInsideCanvas(px) && !isRightButton {
                        appState.startTextBox(at: cgPt)
                        syncWithState()
                    }
                    return
                }
            } else {
                return
            }
        }

        // 0.5 Active Shape editing (curve bends, polygon vertices, move, resize, or commit on outside click)
        if var shape = appState.activeShape {
            // Curve 2-stage bending
            if shape.type == .curve && shape.curveStage > 0 {
                if shape.curveStage == 1 {
                    shape.controlPoint1 = cgPt
                    shape.controlPoint2 = cgPt
                } else {
                    shape.controlPoint2 = cgPt
                }
                appState.activeShape = shape
                needsDisplay = true
                return
            }

            // Polygon multi-click vertices
            if shape.type == .polygon && !shape.polygonClosed {
                if let first = shape.polygonPoints.first,
                   hypot(cgPt.x - first.x, cgPt.y - first.y) < 8 || event.clickCount >= 2 {
                    shape.polygonClosed = true
                    appState.activeShape = shape
                    needsDisplay = true
                    return
                } else {
                    shape.polygonPoints.append(cgPt)
                    appState.activeShape = shape
                    needsDisplay = true
                    return
                }
            }

            // Standard shape handle resize or move
            if !isRightButton {
                if let sHandle = hitTestActiveShapeHandle(at: viewPt) {
                    activeShapeHandle = sHandle
                    shapeResizeOriginMouse = cgPt
                    shapeResizeOriginRect = shape.rect
                    return
                }
                let hitBox: CGRect = (shape.type == .line || shape.type == .curve || shape.type == .polygon)
                    ? displayRect(forCanvasRect: ShapeRenderer.path(for: shape).boundingBox.insetBy(dx: -6, dy: -6))
                    : displayRect(forCanvasRect: shape.rect)
                if hitBox.contains(viewPt) {
                    isMovingActiveShape = true
                    shapeMoveOriginMouse = cgPt
                    shapeMoveOriginRect = shape.rect
                    shapeMoveOriginStart = shape.startPoint
                    shapeMoveOriginEnd = shape.endPoint
                    NSCursor.closedHand.set()
                    return
                }
            }

            // Clicked outside active shape -> commit it!
            appState.commitShape()
            refreshBitmapAndRedraw()
        }

        // 1. Active selection: right-click shows Win10 Paint context menu; left-click handles resize/move/commit
        if let sel = appState.floatingSelection {
            if isRightButton && displayRect(forCanvasRect: sel.rect).contains(viewPt) {
                showSelectionContextMenu(with: event)
                return
            }
            if !isRightButton {
                if let selHandle = hitTestSelectionHandle(at: viewPt) {
                    appState.ensureSelectionLifted()
                    activeSelectionHandle = selHandle
                    selectionResizeOriginMouse = cgPt
                    selectionResizeOriginRect = appState.floatingSelection?.rect ?? sel.rect
                    needsDisplay = true
                    return
                }
                if displayRect(forCanvasRect: sel.rect).contains(viewPt) {
                    let optionClone = event.modifierFlags.contains(.option)
                    if optionClone && sel.isLifted {
                        appState.stampSelectionWithoutDismissing()
                    } else {
                        appState.ensureSelectionLifted(cloneInPlace: optionClone)
                    }
                    isDraggingSelection = true
                    selectionDragOriginMouse = cgPt
                    selectionDragOriginRect = appState.floatingSelection?.rect ?? sel.rect
                    NSCursor.closedHand.set()
                    needsDisplay = true
                    return
                }
                // Clicked outside floating selection -> commit it!
                appState.commitSelection()
                refreshBitmapAndRedraw()
            }
        }

        // 2. Canvas resize handles (left button only)
        if !isRightButton, let handle = hitTestCanvasResizeHandle(at: viewPt) {
            activeCanvasResizeHandle = handle
            previewCanvasResizeDimensions = (appState.canvas.width, appState.canvas.height)
            appState.activeDragSize = previewCanvasResizeDimensions
            needsDisplay = true
            return
        }

        let px = pixelPoint(for: viewPt)
        guard isInsideCanvas(px) else { return }

        if appState.selectedTool != .colorPicker {
            toolBeforePicker = appState.selectedTool
        }

        switch appState.selectedTool {
        case .select:
            guard !isRightButton else { return }
            if appState.selectionMode == .rectangular {
                isCreatingRectSelection = true
                rectSelectionStart = CGPoint(x: floor(cgPt.x), y: floor(cgPt.y))
                rectSelectionCurrent = rectSelectionStart
                appState.activeDragSize = (0, 0)
            } else {
                isCreatingFreeFormSelection = true
                freeFormPoints = [cgPt]
            }
            needsDisplay = true

        case .magnifier:
            let oldZoom = appState.zoom
            if isRightButton {
                appState.zoomOut()
            } else {
                appState.zoomIn()
            }
            if appState.zoom != oldZoom {
                centerScrollView(onCanvasPoint: cgPt)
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
            isColorErasing = isRightButton
            activeStrokeColor = appState.color2
            lastPixelPoint = px
            if isColorErasing {
                // Classic MS Paint Right-click Color Eraser: replaces ONLY Color 1 with Color 2
                appState.canvas.stampColorEraserSquare(
                    centerX: px.0,
                    centerY: px.1,
                    size: appState.strokeSize.eraserSize,
                    targetColor: appState.color1,
                    replacementColor: appState.color2
                )
            } else {
                appState.canvas.stampSquare(centerX: px.0, centerY: px.1, size: appState.strokeSize.eraserSize, color: activeStrokeColor)
            }
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        case .brush:
            appState.beginCanvasMutation()
            brushEngine.beginStroke()
            isDrawing = true
            activeStrokeColor = isRightButton ? appState.color2 : appState.color1
            lastCGPoint = cgPt
            brushEngine.drawSegment(
                on: appState.canvas,
                brush: appState.selectedBrush,
                from: cgPt,
                to: cgPt,
                strokeSize: appState.strokeSize,
                color: activeStrokeColor
            )
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()
            if appState.selectedBrush == .airbrush {
                startAirbrushTimer()
            }

        case .shape:
            isDraggingNewShape = true
            shapeDragStart = cgPt
            let swapped = isRightButton
            var newShape = ActiveShape(
                type: appState.selectedShape,
                rect: CGRect(origin: cgPt, size: .zero),
                startPoint: cgPt,
                endPoint: cgPt,
                controlPoint1: cgPt,
                controlPoint2: cgPt,
                curveStage: 0,
                polygonPoints: appState.selectedShape == .polygon ? [cgPt, cgPt] : [],
                polygonClosed: false,
                swappedColors: swapped
            )
            if appState.selectedShape == .polygon {
                newShape.polygonPoints = [cgPt, cgPt]
            }
            appState.activeShape = newShape
            appState.activeDragSize = (0, 0)
            needsDisplay = true

        case .text:
            guard !isRightButton else { return }
            appState.startTextBox(at: cgPt)
            syncWithState()
        }
    }

    private func handlePointerDragged(with event: NSEvent) {
        let viewPt = convert(event.locationInWindow, from: nil)
        let cgPt = canvasCGPoint(for: viewPt)

        // Text box handle resize
        if let tHandle = activeTextBoxHandle, var box = appState.activeTextBox {
            let dx = round(cgPt.x - textBoxResizeOriginMouse.x)
            let dy = round(cgPt.y - textBoxResizeOriginMouse.y)
            var r = textBoxResizeOriginRect
            switch tHandle {
            case .topLeft:
                let newMinX = min(r.maxX - 30, r.minX + dx)
                let newMinY = min(r.maxY - 20, r.minY + dy)
                r = CGRect(x: newMinX, y: newMinY, width: r.maxX - newMinX, height: r.maxY - newMinY)
            case .top:
                let newMinY = min(r.maxY - 20, r.minY + dy)
                r = CGRect(x: r.minX, y: newMinY, width: r.width, height: r.maxY - newMinY)
            case .topRight:
                let newMaxX = max(r.minX + 30, r.maxX + dx)
                let newMinY = min(r.maxY - 20, r.minY + dy)
                r = CGRect(x: r.minX, y: newMinY, width: newMaxX - r.minX, height: r.maxY - newMinY)
            case .left:
                let newMinX = min(r.maxX - 30, r.minX + dx)
                r = CGRect(x: newMinX, y: r.minY, width: r.maxX - newMinX, height: r.height)
            case .right:
                r.size.width = max(30, r.width + dx)
            case .bottomLeft:
                let newMinX = min(r.maxX - 30, r.minX + dx)
                let newMaxY = max(r.minY + 20, r.maxY + dy)
                r = CGRect(x: newMinX, y: r.minY, width: r.maxX - newMinX, height: newMaxY - r.minY)
            case .bottom:
                r.size.height = max(20, r.height + dy)
            case .bottomRight:
                r.size.width = max(30, r.width + dx)
                r.size.height = max(20, r.height + dy)
            }
            box.rect = r
            appState.activeTextBox = box
            syncTextEditor()
            needsDisplay = true
            return
        }

        // Text box move
        if isMovingTextBox, var box = appState.activeTextBox {
            let dx = round(cgPt.x - textBoxMoveOriginMouse.x)
            let dy = round(cgPt.y - textBoxMoveOriginMouse.y)
            box.rect.origin = CGPoint(x: textBoxMoveOriginRect.origin.x + dx, y: textBoxMoveOriginRect.origin.y + dy)
            appState.activeTextBox = box
            syncTextEditor()
            needsDisplay = true
            return
        }

        // Active shape handle resize
        if let sHandle = activeShapeHandle, var shape = appState.activeShape {
            let dx = round(cgPt.x - shapeResizeOriginMouse.x)
            let dy = round(cgPt.y - shapeResizeOriginMouse.y)
            var r = shapeResizeOriginRect
            switch sHandle {
            case .topLeft:
                let newMinX = min(r.maxX - 1, r.minX + dx)
                let newMinY = min(r.maxY - 1, r.minY + dy)
                r = CGRect(x: newMinX, y: newMinY, width: r.maxX - newMinX, height: r.maxY - newMinY)
            case .top:
                let newMinY = min(r.maxY - 1, r.minY + dy)
                r = CGRect(x: r.minX, y: newMinY, width: r.width, height: r.maxY - newMinY)
            case .topRight:
                let newMaxX = max(r.minX + 1, r.maxX + dx)
                let newMinY = min(r.maxY - 1, r.minY + dy)
                r = CGRect(x: r.minX, y: newMinY, width: newMaxX - r.minX, height: r.maxY - newMinY)
            case .left:
                let newMinX = min(r.maxX - 1, r.minX + dx)
                r = CGRect(x: newMinX, y: r.minY, width: r.maxX - newMinX, height: r.height)
            case .right:
                r.size.width = max(1, r.width + dx)
            case .bottomLeft:
                let newMinX = min(r.maxX - 1, r.minX + dx)
                let newMaxY = max(r.minY + 1, r.maxY + dy)
                r = CGRect(x: newMinX, y: r.minY, width: r.maxX - newMinX, height: newMaxY - r.minY)
            case .bottom:
                r.size.height = max(1, r.height + dy)
            case .bottomRight:
                r.size.width = max(1, r.width + dx)
                r.size.height = max(1, r.height + dy)
            }
            shape.rect = r
            appState.activeShape = shape
            appState.activeDragSize = (Int(round(r.width)), Int(round(r.height)))
            needsDisplay = true
            return
        }

        // Active shape move
        if isMovingActiveShape, var shape = appState.activeShape {
            let dx = round(cgPt.x - shapeMoveOriginMouse.x)
            let dy = round(cgPt.y - shapeMoveOriginMouse.y)
            shape.rect.origin = CGPoint(x: shapeMoveOriginRect.origin.x + dx, y: shapeMoveOriginRect.origin.y + dy)
            shape.startPoint = CGPoint(x: shapeMoveOriginStart.x + dx, y: shapeMoveOriginStart.y + dy)
            shape.endPoint = CGPoint(x: shapeMoveOriginEnd.x + dx, y: shapeMoveOriginEnd.y + dy)
            appState.activeShape = shape
            needsDisplay = true
            return
        }

        // Curve bending drag (stages 1 & 2)
        if var shape = appState.activeShape, shape.type == .curve, shape.curveStage > 0, !isDraggingNewShape {
            if shape.curveStage == 1 {
                shape.controlPoint1 = cgPt
                shape.controlPoint2 = cgPt
            } else {
                shape.controlPoint2 = cgPt
            }
            appState.activeShape = shape
            needsDisplay = true
            return
        }

        // Dragging new shape creation
        if isDraggingNewShape, var shape = appState.activeShape {
            let shiftHeld = event.modifierFlags.contains(.shift)
            var endPt = cgPt

            if shape.type == .line || shape.type == .curve {
                if shiftHeld {
                    // Snap to 45-degree increments (horizontal, vertical, diagonal)
                    let dx = endPt.x - shapeDragStart.x
                    let dy = endPt.y - shapeDragStart.y
                    let angle = atan2(dy, dx)
                    let snapped = round(angle / (.pi / 4)) * (.pi / 4)
                    let dist = hypot(dx, dy)
                    endPt = CGPoint(x: shapeDragStart.x + cos(snapped) * dist, y: shapeDragStart.y + sin(snapped) * dist)
                }
                shape.endPoint = endPt
                shape.controlPoint1 = CGPoint(x: (shapeDragStart.x + endPt.x) / 2, y: (shapeDragStart.y + endPt.y) / 2)
                shape.controlPoint2 = shape.controlPoint1
                shape.rect = normalizedRect(from: shapeDragStart, to: endPt)
            } else if shape.type == .polygon {
                if shape.polygonPoints.count >= 2 {
                    shape.polygonPoints[shape.polygonPoints.count - 1] = endPt
                }
                shape.rect = normalizedRect(from: shapeDragStart, to: endPt)
            } else {
                if shiftHeld {
                    let dx = endPt.x - shapeDragStart.x
                    let dy = endPt.y - shapeDragStart.y
                    let side = max(abs(dx), abs(dy))
                    endPt = CGPoint(
                        x: shapeDragStart.x + (dx >= 0 ? side : -side),
                        y: shapeDragStart.y + (dy >= 0 ? side : -side)
                    )
                }
                shape.rect = normalizedRect(from: shapeDragStart, to: endPt)
            }

            appState.activeShape = shape
            appState.activeDragSize = (Int(round(shape.rect.width)), Int(round(shape.rect.height)))
            needsDisplay = true
            return
        }

        // Selection handle resize
        if let selHandle = activeSelectionHandle, var sel = appState.floatingSelection {
            let dx = round(cgPt.x - selectionResizeOriginMouse.x)
            let dy = round(cgPt.y - selectionResizeOriginMouse.y)
            var r = selectionResizeOriginRect

            switch selHandle {
            case .topLeft:
                let newMinX = min(r.maxX - 1, r.minX + dx)
                let newMinY = min(r.maxY - 1, r.minY + dy)
                r = CGRect(x: newMinX, y: newMinY, width: r.maxX - newMinX, height: r.maxY - newMinY)
            case .top:
                let newMinY = min(r.maxY - 1, r.minY + dy)
                r = CGRect(x: r.minX, y: newMinY, width: r.width, height: r.maxY - newMinY)
            case .topRight:
                let newMaxX = max(r.minX + 1, r.maxX + dx)
                let newMinY = min(r.maxY - 1, r.minY + dy)
                r = CGRect(x: r.minX, y: newMinY, width: newMaxX - r.minX, height: r.maxY - newMinY)
            case .left:
                let newMinX = min(r.maxX - 1, r.minX + dx)
                r = CGRect(x: newMinX, y: r.minY, width: r.maxX - newMinX, height: r.height)
            case .right:
                r.size.width = max(1, r.width + dx)
            case .bottomLeft:
                let newMinX = min(r.maxX - 1, r.minX + dx)
                let newMaxY = max(r.minY + 1, r.maxY + dy)
                r = CGRect(x: newMinX, y: r.minY, width: r.maxX - newMinX, height: newMaxY - r.minY)
            case .bottom:
                r.size.height = max(1, r.height + dy)
            case .bottomRight:
                r.size.width = max(1, r.width + dx)
                r.size.height = max(1, r.height + dy)
            }

            sel.rect = r
            appState.floatingSelection = sel
            appState.activeDragSize = (Int(round(r.width)), Int(round(r.height)))
            needsDisplay = true
            return
        }

        // Selection move (hold Shift for classic MS Paint trail/smear stamping!)
        if isDraggingSelection, var sel = appState.floatingSelection {
            let dx = round(cgPt.x - selectionDragOriginMouse.x)
            let dy = round(cgPt.y - selectionDragOriginMouse.y)
            sel.rect.origin = CGPoint(x: selectionDragOriginRect.origin.x + dx, y: selectionDragOriginRect.origin.y + dy)
            appState.floatingSelection = sel
            if event.modifierFlags.contains(.shift) {
                appState.stampSelectionWithoutDismissing()
                refreshBitmapAndRedraw()
            } else {
                needsDisplay = true
            }
            return
        }

        // Rectangular selection creation
        if isCreatingRectSelection {
            let clampedX = max(0, min(CGFloat(appState.canvas.width), round(cgPt.x)))
            let clampedY = max(0, min(CGFloat(appState.canvas.height), round(cgPt.y)))
            rectSelectionCurrent = CGPoint(x: clampedX, y: clampedY)
            let r = normalizedRect(from: rectSelectionStart, to: rectSelectionCurrent)
            appState.activeDragSize = (Int(r.width), Int(r.height))
            needsDisplay = true
            return
        }

        // Free-form selection creation
        if isCreatingFreeFormSelection {
            let clampedX = max(0, min(CGFloat(appState.canvas.width), cgPt.x))
            let clampedY = max(0, min(CGFloat(appState.canvas.height), cgPt.y))
            freeFormPoints.append(CGPoint(x: clampedX, y: clampedY))
            needsDisplay = true
            return
        }

        // Canvas resize handle drag
        if let handle = activeCanvasResizeHandle {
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
            previewCanvasResizeDimensions = (newW, newH)
            appState.activeDragSize = (newW, newH)
            needsDisplay = true
            return
        }

        guard isDrawing else { return }
        let px = pixelPoint(for: viewPt)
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
            if isColorErasing {
                appState.canvas.drawColorEraserLine(
                    from: start,
                    to: px,
                    size: appState.strokeSize.eraserSize,
                    targetColor: appState.color1,
                    replacementColor: appState.color2
                )
            } else {
                appState.canvas.drawAliasedLine(from: start, to: px, size: appState.strokeSize.eraserSize, color: activeStrokeColor)
            }
            lastPixelPoint = px
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        case .brush:
            let start = lastCGPoint ?? cgPt
            brushEngine.drawSegment(
                on: appState.canvas,
                brush: appState.selectedBrush,
                from: start,
                to: cgPt,
                strokeSize: appState.strokeSize,
                color: activeStrokeColor
            )
            lastCGPoint = cgPt
            appState.notifyCanvasMutated()
            refreshBitmapAndRedraw()

        default:
            break
        }
    }

    private func handlePointerUp() {
        if activeTextBoxHandle != nil {
            activeTextBoxHandle = nil
            needsDisplay = true
            return
        }

        if isMovingTextBox {
            isMovingTextBox = false
            NSCursor.arrow.set()
            needsDisplay = true
            return
        }

        if activeShapeHandle != nil {
            activeShapeHandle = nil
            needsDisplay = true
            return
        }

        if isMovingActiveShape {
            isMovingActiveShape = false
            NSCursor.openHand.set()
            needsDisplay = true
            return
        }

        if isDraggingNewShape {
            isDraggingNewShape = false
            if var shape = appState.activeShape {
                if shape.type == .curve {
                    shape.curveStage = 1
                    appState.activeShape = shape
                } else if shape.type == .polygon {
                    // Stay in polygon vertex-adding mode
                } else if shape.rect.width < 1 && shape.rect.height < 1 && shape.type != .line {
                    appState.cancelActiveShape()
                }
            }
            needsDisplay = true
            return
        }

        if var shape = appState.activeShape, shape.type == .curve, shape.curveStage > 0 {
            if shape.curveStage == 1 {
                shape.curveStage = 2
                appState.activeShape = shape
            } else {
                appState.commitShape()
                refreshBitmapAndRedraw()
            }
            needsDisplay = true
            return
        }

        if activeSelectionHandle != nil {
            activeSelectionHandle = nil
            needsDisplay = true
            return
        }

        if isDraggingSelection {
            isDraggingSelection = false
            NSCursor.openHand.set()
            needsDisplay = true
            return
        }

        if isCreatingRectSelection {
            isCreatingRectSelection = false
            let r = normalizedRect(from: rectSelectionStart, to: rectSelectionCurrent)
            if r.width >= 2 && r.height >= 2 {
                appState.createRectangularSelection(rect: r)
            } else {
                appState.activeDragSize = nil
            }
            needsDisplay = true
            return
        }

        if isCreatingFreeFormSelection {
            isCreatingFreeFormSelection = false
            let pts = freeFormPoints
            freeFormPoints = []
            if pts.count >= 3 {
                appState.createFreeFormSelection(points: pts)
            }
            needsDisplay = true
            return
        }

        if activeCanvasResizeHandle != nil, let preview = previewCanvasResizeDimensions {
            activeCanvasResizeHandle = nil
            previewCanvasResizeDimensions = nil
            appState.activeDragSize = nil
            appState.resizeCanvas(width: preview.w, height: preview.h)
            syncWithState()
            return
        }

        stopAirbrushTimer()
        isDrawing = false
        isColorErasing = false
        lastPixelPoint = nil
        lastCGPoint = nil
    }

    private func startAirbrushTimer() {
        stopAirbrushTimer()
        airbrushTimer = Timer.scheduledTimer(withTimeInterval: 0.035, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isDrawing, let pt = self.lastCGPoint else { return }
                self.brushEngine.drawSegment(
                    on: self.appState.canvas,
                    brush: .airbrush,
                    from: pt,
                    to: pt,
                    strokeSize: self.appState.strokeSize,
                    color: self.activeStrokeColor
                )
                self.appState.notifyCanvasMutated()
                self.refreshBitmapAndRedraw()
            }
        }
    }

    private func stopAirbrushTimer() {
        airbrushTimer?.invalidate()
        airbrushTimer = nil
    }

    private func centerScrollView(onCanvasPoint canvasPt: CGPoint) {
        updateDocumentFrame()
        guard let scrollView = enclosingScrollView else { return }
        let visible = scrollView.contentView.bounds.size
        let targetX = max(0, canvasOrigin.x + canvasPt.x * appState.zoom - visible.width / 2)
        let targetY = max(0, canvasOrigin.y + canvasPt.y * appState.zoom - visible.height / 2)
        scrollView.contentView.scroll(to: CGPoint(x: targetX, y: targetY))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private func normalizedRect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(b.x - a.x),
            height: abs(b.y - a.y)
        )
    }

    private func refreshBitmapAndRedraw() {
        cachedImage = appState.canvas.makeCGImage()
        cachedRevision = appState.canvasRevision
        needsDisplay = true
    }
}
