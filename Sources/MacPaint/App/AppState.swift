import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum ActiveColorSlot: Sendable {
    case color1
    case color2
}

@MainActor
@Observable
final class AppState {
    // Document & Canvas
    let canvas: BitmapCanvas
    let history = HistoryManager(maxSnapshots: 50)
    var currentFileURL: URL?
    var hasUnsavedChanges: Bool = false

    /// Incremented whenever the bitmap pixels or dimensions change so CanvasNSView redraws.
    var canvasRevision: Int = 0
    var canvasWidth: Int
    var canvasHeight: Int

    // Ribbon & Tools
    var selectedTab: RibbonTab = .home
    var selectedTool: ToolType = .pencil {
        didSet {
            if oldValue == .select && selectedTool != .select {
                commitSelection()
            }
            if oldValue == .shape && selectedTool != .shape {
                commitShape()
            }
            if oldValue == .text && selectedTool != .text {
                commitTextBox()
            }
        }
    }
    var selectedBrush: BrushType = .brush
    var strokeSize: StrokeSize = .medium

    // Shapes
    var selectedShape: ShapeType = .rectangle
    var shapeOutlineStyle: ShapeMediumStyle = .solid
    var shapeFillStyle: ShapeMediumStyle = .none
    var activeShape: ActiveShape? = nil

    // Text tool
    var activeTextBox: ActiveTextBox? = nil
    var textFontFamily: String = "Helvetica"
    var textFontSize: CGFloat = 18
    var textBold: Bool = false
    var textItalic: Bool = false
    var textUnderline: Bool = false
    var textStrikethrough: Bool = false
    var textOpaqueBackground: Bool = false

    // Selection & Dialogs
    var selectionMode: SelectionMode = .rectangular
    var transparentSelection: Bool = false
    var floatingSelection: FloatingSelection? = nil
    var showResizeSkewSheet: Bool = false
    var showPropertiesSheet: Bool = false

    // Colors
    var activeColorSlot: ActiveColorSlot = .color1
    var color1: RGBAColor = .black
    var color2: RGBAColor = .white
    var customColors: [RGBAColor?] = Array(repeating: nil, count: 10)
    var nextCustomColorIndex: Int = 0

    // Color editor popover
    var showColorEditor: Bool = false
    var editingColor: Color = .blue

    // View options
    var zoom: CGFloat = 1.0 // 0.125 ... 8.0
    var showRulers: Bool = false
    var showGridlines: Bool = false
    var showStatusBar: Bool = true
    var showThumbnail: Bool = false
    var isBlackAndWhite: Bool = false
    var scrollOffset: CGPoint = .zero

    // Recent files
    var recentFileURLs: [URL] = []
    private let recentFilesKey = "MacPaint.RecentFiles"

    // Live status bar info
    var cursorPosition: (x: Int, y: Int)? = nil
    var activeDragSize: (w: Int, h: Int)? = nil

    // History reactive state
    var canUndo: Bool = false
    var canRedo: Bool = false

    static let zoomLevels: [CGFloat] = [0.125, 0.25, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0]

    init(width: Int = 1152, height: Int = 648) {
        self.canvas = BitmapCanvas(width: width, height: height, fillColor: .white)
        self.canvasWidth = width
        self.canvasHeight = height
        loadRecentFiles()
    }

    var windowTitle: String {
        let name = currentFileURL?.lastPathComponent ?? "Untitled"
        let dirty = hasUnsavedChanges ? " *" : ""
        return "\(name)\(dirty) - Paint"
    }

    var zoomPercentage: Int {
        Int(round(zoom * 100))
    }

    var hasActiveSelection: Bool {
        floatingSelection != nil
    }

    func selectPaletteColor(_ color: RGBAColor) {
        switch activeColorSlot {
        case .color1: color1 = color
        case .color2: color2 = color
        }
    }

    func addCustomColor(_ color: RGBAColor) {
        customColors[nextCustomColorIndex] = color
        nextCustomColorIndex = (nextCustomColorIndex + 1) % customColors.count
        selectPaletteColor(color)
    }

    func beginCanvasMutation() {
        history.recordBeforeChange(canvas.snapshot())
        syncHistoryFlags()
    }

    func notifyCanvasMutated() {
        canvasWidth = canvas.width
        canvasHeight = canvas.height
        hasUnsavedChanges = true
        canvasRevision &+= 1
        syncHistoryFlags()
    }

    func undo() {
        floatingSelection = nil
        activeShape = nil
        activeTextBox = nil
        if selectedTab == .text { selectedTab = .home }
        activeDragSize = nil
        guard let previous = history.undo(current: canvas.snapshot()) else { return }
        canvas.restore(from: previous)
        canvasWidth = canvas.width
        canvasHeight = canvas.height
        hasUnsavedChanges = true
        canvasRevision &+= 1
        syncHistoryFlags()
    }

    func redo() {
        floatingSelection = nil
        activeShape = nil
        activeTextBox = nil
        if selectedTab == .text { selectedTab = .home }
        activeDragSize = nil
        guard let next = history.redo(current: canvas.snapshot()) else { return }
        canvas.restore(from: next)
        canvasWidth = canvas.width
        canvasHeight = canvas.height
        hasUnsavedChanges = true
        canvasRevision &+= 1
        syncHistoryFlags()
    }

    func syncHistoryFlags() {
        canUndo = history.canUndo
        canRedo = history.canRedo
    }

    func zoomIn() {
        if let next = Self.zoomLevels.first(where: { $0 > zoom + 0.001 }) {
            zoom = next
        }
    }

    func zoomOut() {
        if let prev = Self.zoomLevels.last(where: { $0 < zoom - 0.001 }) {
            zoom = prev
        }
    }

    func resetZoom() {
        zoom = 1.0
    }

    func increaseToolSize() {
        let all = StrokeSize.allCases
        if let idx = all.firstIndex(of: strokeSize), idx + 1 < all.count {
            strokeSize = all[idx + 1]
        }
    }

    func decreaseToolSize() {
        let all = StrokeSize.allCases
        if let idx = all.firstIndex(of: strokeSize), idx > 0 {
            strokeSize = all[idx - 1]
        }
    }

    func convertToBlackAndWhite() {
        commitSelection()
        commitShape()
        commitTextBox()
        beginCanvasMutation()
        let w = canvas.width
        let h = canvas.height
        var pixels = canvas.pixels
        let count = w * h
        for i in 0..<count {
            let idx = i * 4
            let lum = 0.299 * Double(pixels[idx]) + 0.587 * Double(pixels[idx + 1]) + 0.114 * Double(pixels[idx + 2])
            let v: UInt8 = lum >= 128.0 ? 255 : 0
            pixels[idx] = v
            pixels[idx + 1] = v
            pixels[idx + 2] = v
            pixels[idx + 3] = 255
        }
        canvas.replaceContents(width: w, height: h, pixels: pixels)
        isBlackAndWhite = true
        notifyCanvasMutated()
    }

    func resizeCanvas(width: Int, height: Int) {
        commitSelection()
        let clampedW = max(1, min(8192, width))
        let clampedH = max(1, min(8192, height))
        guard clampedW != canvas.width || clampedH != canvas.height else { return }
        beginCanvasMutation()
        canvas.resizeCanvas(newWidth: clampedW, newHeight: clampedH, fillColor: color2)
        notifyCanvasMutated()
    }

    func selectShape(_ shape: ShapeType) {
        commitShape()
        selectedShape = shape
        selectedTool = .shape
    }

    func commitShape() {
        guard let shape = activeShape else { return }
        activeShape = nil
        activeDragSize = nil
        beginCanvasMutation()
        canvas.withCGContext { ctx in
            ShapeRenderer.draw(
                activeShape: shape,
                in: ctx,
                outlineColor: color1,
                fillColor: color2,
                outlineStyle: shapeOutlineStyle,
                fillStyle: shapeFillStyle,
                lineWidth: CGFloat(strokeSize.rawValue)
            )
        }
        notifyCanvasMutated()
    }

    func cancelActiveShape() {
        activeShape = nil
        activeDragSize = nil
        canvasRevision &+= 1
    }

    // MARK: - Text Tool

    func startTextBox(at point: CGPoint) {
        commitTextBox()
        let defaultW: CGFloat = min(220, max(80, CGFloat(canvas.width) - point.x))
        let defaultH: CGFloat = max(44, textFontSize * 2.2)
        activeTextBox = ActiveTextBox(
            rect: CGRect(x: floor(point.x), y: floor(point.y), width: defaultW, height: defaultH),
            text: ""
        )
        selectedTab = .text
        canvasRevision &+= 1
    }

    func currentNSFont() -> NSFont {
        var traits: NSFontTraitMask = []
        if textBold { traits.insert(.boldFontMask) }
        if textItalic { traits.insert(.italicFontMask) }
        if let font = NSFontManager.shared.font(withFamily: textFontFamily, traits: traits, weight: textBold ? 9 : 5, size: textFontSize) {
            return font
        }
        let fallback = NSFont(name: textFontFamily, size: textFontSize) ?? NSFont.systemFont(ofSize: textFontSize)
        return fallback
    }

    func currentTextAttributes() -> [NSAttributedString.Key: Any] {
        var attrs: [NSAttributedString.Key: Any] = [
            .font: currentNSFont(),
            .foregroundColor: color1.nsColor
        ]
        if textUnderline {
            attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        if textStrikethrough {
            attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }
        return attrs
    }

    func commitTextBox() {
        guard let box = activeTextBox else { return }
        activeTextBox = nil
        if selectedTab == .text {
            selectedTab = .home
        }
        let trimmed = box.text
        guard !trimmed.isEmpty || textOpaqueBackground else {
            canvasRevision &+= 1
            return
        }

        beginCanvasMutation()
        canvas.withCGContext { ctx in
            if textOpaqueBackground {
                ctx.setFillColor(color2.cgColor)
                ctx.fill(box.rect)
            }
            let nsGraphicsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsGraphicsCtx
            let attributed = NSAttributedString(string: trimmed, attributes: currentTextAttributes())
            attributed.draw(in: box.rect.insetBy(dx: 2, dy: 2))
            NSGraphicsContext.restoreGraphicsState()
        }
        notifyCanvasMutated()
    }

    func cancelTextBox() {
        activeTextBox = nil
        if selectedTab == .text {
            selectedTab = .home
        }
        canvasRevision &+= 1
    }

    // MARK: - Selection Lifecycle

    func createRectangularSelection(rect: CGRect) {
        commitSelection()
        let clamped = rect.intersection(CGRect(x: 0, y: 0, width: canvas.width, height: canvas.height))
        let x = Int(floor(clamped.minX))
        let y = Int(floor(clamped.minY))
        let w = Int(ceil(clamped.maxX)) - x
        let h = Int(ceil(clamped.maxY)) - y
        guard w >= 1, h >= 1 else { return }

        let pixels = canvas.extractRegion(x: x, y: y, width: w, height: h)
        floatingSelection = FloatingSelection(
            sourceWidth: w,
            sourceHeight: h,
            sourcePixels: pixels,
            sourceMask: nil,
            rect: CGRect(x: x, y: y, width: w, height: h),
            isLifted: false
        )
        activeDragSize = (w, h)
        canvasRevision &+= 1
    }

    func createFreeFormSelection(points: [CGPoint]) {
        commitSelection()
        guard points.count >= 3 else { return }
        var minX = CGFloat.infinity, minY = CGFloat.infinity
        var maxX = -CGFloat.infinity, maxY = -CGFloat.infinity
        for p in points {
            minX = min(minX, p.x)
            minY = min(minY, p.y)
            maxX = max(maxX, p.x)
            maxY = max(maxY, p.y)
        }
        let rawRect = CGRect(x: floor(minX), y: floor(minY), width: ceil(maxX - floor(minX)), height: ceil(maxY - floor(minY)))
        let clamped = rawRect.intersection(CGRect(x: 0, y: 0, width: canvas.width, height: canvas.height))
        let x = Int(floor(clamped.minX))
        let y = Int(floor(clamped.minY))
        let w = Int(ceil(clamped.maxX)) - x
        let h = Int(ceil(clamped.maxY)) - y
        guard w >= 1, h >= 1 else { return }

        let localPoints = points.map { CGPoint(x: $0.x - CGFloat(x), y: $0.y - CGFloat(y)) }
        let mask = TransformEngine.rasterizePolygonMask(points: localPoints, width: w, height: h)
        guard mask.contains(where: { $0 > 0 }) else { return }

        let pixels = canvas.extractRegion(x: x, y: y, width: w, height: h)
        floatingSelection = FloatingSelection(
            sourceWidth: w,
            sourceHeight: h,
            sourcePixels: pixels,
            sourceMask: mask,
            rect: CGRect(x: x, y: y, width: w, height: h),
            isLifted: false
        )
        activeDragSize = (w, h)
        canvasRevision &+= 1
    }

    /// Stamps the current floating selection onto the canvas WITHOUT dismissing it (used for Shift-smear & Option-clone).
    func stampSelectionWithoutDismissing() {
        guard let sel = floatingSelection else { return }
        let (destX, destY, _, _) = sel.intRect
        let rendered = sel.renderedBuffer()
        let keyColor: RGBAColor? = transparentSelection ? color2 : nil
        canvas.blit(
            pixels: rendered.pixels,
            width: rendered.width,
            height: rendered.height,
            mask: rendered.mask,
            toX: destX,
            toY: destY,
            transparentColor: keyColor
        )
        notifyCanvasMutated()
    }

    /// Lifts an unlifted selection off the canvas (recording an undo snapshot and filling the hole with Color 2).
    func ensureSelectionLifted(cloneInPlace: Bool = false) {
        guard var sel = floatingSelection, !sel.isLifted else { return }
        beginCanvasMutation()
        if !cloneInPlace {
            let (x, y, w, h) = sel.intRect
            canvas.clearRegion(x: x, y: y, width: w, height: h, mask: sel.sourceMask, fillColor: color2)
        }
        sel.isLifted = true
        floatingSelection = sel
        notifyCanvasMutated()
    }

    /// Stamps the floating selection back onto the bitmap canvas and clears selection state.
    func commitSelection() {
        guard let sel = floatingSelection else { return }
        if sel.isLifted {
            let (destX, destY, _, _) = sel.intRect
            let rendered = sel.renderedBuffer()
            let keyColor: RGBAColor? = transparentSelection ? color2 : nil
            canvas.blit(
                pixels: rendered.pixels,
                width: rendered.width,
                height: rendered.height,
                mask: rendered.mask,
                toX: destX,
                toY: destY,
                transparentColor: keyColor
            )
            notifyCanvasMutated()
        } else {
            canvasRevision &+= 1
        }
        floatingSelection = nil
        activeDragSize = nil
    }

    func selectAll() {
        selectedTool = .select
        createRectangularSelection(rect: CGRect(x: 0, y: 0, width: canvas.width, height: canvas.height))
    }

    func invertSelection() {
        guard let sel = floatingSelection else {
            selectAll()
            return
        }
        // Build inverted mask over the entire canvas
        let cw = canvas.width
        let ch = canvas.height
        let (sx, sy, sw, sh) = sel.intRect
        let rendered = sel.renderedBuffer()

        // Commit if lifted before re-selecting inverted region
        if sel.isLifted {
            commitSelection()
        } else {
            floatingSelection = nil
        }

        var invMask = [UInt8](repeating: 255, count: cw * ch)
        for ry in 0..<sh {
            let cy = sy + ry
            guard cy >= 0 && cy < ch else { continue }
            for rx in 0..<sw {
                let cx = sx + rx
                guard cx >= 0 && cx < cw else { continue }
                let wasSelected = rendered.mask == nil || rendered.mask![ry * sw + rx] > 0
                if wasSelected {
                    invMask[cy * cw + cx] = 0
                }
            }
        }

        guard invMask.contains(where: { $0 > 0 }) else {
            activeDragSize = nil
            canvasRevision &+= 1
            return
        }

        floatingSelection = FloatingSelection(
            sourceWidth: cw,
            sourceHeight: ch,
            sourcePixels: canvas.pixels,
            sourceMask: invMask,
            rect: CGRect(x: 0, y: 0, width: cw, height: ch),
            isLifted: false
        )
        activeDragSize = (cw, ch)
        canvasRevision &+= 1
    }

    func deleteSelection() {
        guard let sel = floatingSelection else { return }
        if !sel.isLifted {
            beginCanvasMutation()
            let (x, y, w, h) = sel.intRect
            canvas.clearRegion(x: x, y: y, width: w, height: h, mask: sel.sourceMask, fillColor: color2)
        }
        floatingSelection = nil
        activeDragSize = nil
        notifyCanvasMutated()
    }

    func nudgeSelection(dx: CGFloat, dy: CGFloat) {
        guard floatingSelection != nil else { return }
        ensureSelectionLifted()
        floatingSelection?.rect.origin.x += dx
        floatingSelection?.rect.origin.y += dy
        canvasRevision &+= 1
    }

    // MARK: - Clipboard (Copy / Cut / Paste / Paste from)

    func copySelection() {
        guard let sel = floatingSelection else { return }
        let rendered = sel.renderedBuffer()
        var copyPixels = rendered.pixels
        // Fill non-masked areas with Color 2 for clipboard export
        if let mask = rendered.mask {
            for i in 0..<(rendered.width * rendered.height) where mask[i] == 0 {
                let idx = i * 4
                copyPixels[idx] = color2.r
                copyPixels[idx + 1] = color2.g
                copyPixels[idx + 2] = color2.b
                copyPixels[idx + 3] = 255
            }
        }
        guard let cgImage = TransformEngine.makeCGImage(pixels: copyPixels, width: rendered.width, height: rendered.height) else {
            return
        }
        let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: rendered.width, height: rendered.height))
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([nsImage])
    }

    func cutSelection() {
        guard floatingSelection != nil else { return }
        copySelection()
        deleteSelection()
    }

    func pasteFromClipboard() {
        let pb = NSPasteboard.general
        var cgImage: CGImage?
        if let images = pb.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage],
           let first = images.first {
            cgImage = first.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }
        guard let image = cgImage,
              let extracted = TransformEngine.extractPixels(from: image) else {
            return
        }
        pasteImageBuffer(width: extracted.width, height: extracted.height, pixels: extracted.pixels)
    }

    func pasteFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .webP, .bmp, .gif, .tiff]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Paste From"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let extracted = TransformEngine.extractPixels(from: cgImage) else {
            return
        }
        pasteImageBuffer(width: extracted.width, height: extracted.height, pixels: extracted.pixels)
    }

    private func pasteImageBuffer(width w: Int, height h: Int, pixels: [UInt8]) {
        commitSelection()
        selectedTool = .select
        beginCanvasMutation()

        // Windows 10 Paint automatically expands the canvas if pasted image is larger
        if w > canvas.width || h > canvas.height {
            canvas.resizeCanvas(
                newWidth: max(canvas.width, w),
                newHeight: max(canvas.height, h),
                fillColor: color2
            )
        }

        floatingSelection = FloatingSelection(
            sourceWidth: w,
            sourceHeight: h,
            sourcePixels: pixels,
            sourceMask: nil,
            rect: CGRect(x: 0, y: 0, width: w, height: h),
            isLifted: true
        )
        activeDragSize = (w, h)
        notifyCanvasMutated()
    }

    // MARK: - Image Transforms (Crop, Resize & Skew, Rotate/Flip, Invert Colors)

    func cropToSelection() {
        guard let sel = floatingSelection else { return }
        let rendered = sel.renderedBuffer()
        var outPixels = rendered.pixels
        if let mask = rendered.mask {
            for i in 0..<(rendered.width * rendered.height) where mask[i] == 0 {
                let idx = i * 4
                outPixels[idx] = color2.r
                outPixels[idx + 1] = color2.g
                outPixels[idx + 2] = color2.b
                outPixels[idx + 3] = 255
            }
        }
        if !sel.isLifted {
            beginCanvasMutation()
        }
        floatingSelection = nil
        activeDragSize = nil
        canvas.replaceContents(width: rendered.width, height: rendered.height, pixels: outPixels)
        notifyCanvasMutated()
    }

    func applyResizeAndSkew(newWidth: Int, newHeight: Int, skewHorizontal: Double, skewVertical: Double) {
        if floatingSelection != nil {
            ensureSelectionLifted()
            guard var sel = floatingSelection else { return }
            let rendered = sel.renderedBuffer()
            let resized = TransformEngine.resizeBuffer(
                pixels: rendered.pixels,
                width: rendered.width,
                height: rendered.height,
                newWidth: newWidth,
                newHeight: newHeight
            )
            let skewed = TransformEngine.skewBuffer(
                pixels: resized,
                width: newWidth,
                height: newHeight,
                horizontalDegrees: skewHorizontal,
                verticalDegrees: skewVertical,
                fillColor: color2
            )
            sel.sourceWidth = skewed.width
            sel.sourceHeight = skewed.height
            sel.sourcePixels = skewed.pixels
            sel.sourceMask = nil
            sel.rect.size = CGSize(width: skewed.width, height: skewed.height)
            floatingSelection = sel
            activeDragSize = (skewed.width, skewed.height)
            notifyCanvasMutated()
        } else {
            beginCanvasMutation()
            let resized = TransformEngine.resizeBuffer(
                pixels: canvas.pixels,
                width: canvas.width,
                height: canvas.height,
                newWidth: newWidth,
                newHeight: newHeight
            )
            let skewed = TransformEngine.skewBuffer(
                pixels: resized,
                width: newWidth,
                height: newHeight,
                horizontalDegrees: skewHorizontal,
                verticalDegrees: skewVertical,
                fillColor: color2
            )
            canvas.replaceContents(width: skewed.width, height: skewed.height, pixels: skewed.pixels)
            notifyCanvasMutated()
        }
    }

    func applyRotate(_ operation: RotateOperation) {
        if floatingSelection != nil {
            ensureSelectionLifted()
            guard var sel = floatingSelection else { return }
            let rendered = sel.renderedBuffer()
            let result = TransformEngine.rotateOrFlip(
                pixels: rendered.pixels,
                mask: rendered.mask,
                width: rendered.width,
                height: rendered.height,
                operation: operation
            )
            sel.sourceWidth = result.width
            sel.sourceHeight = result.height
            sel.sourcePixels = result.pixels
            sel.sourceMask = result.mask
            sel.rect.size = CGSize(width: result.width, height: result.height)
            floatingSelection = sel
            activeDragSize = (result.width, result.height)
            notifyCanvasMutated()
        } else {
            beginCanvasMutation()
            let result = TransformEngine.rotateOrFlip(
                pixels: canvas.pixels,
                mask: nil,
                width: canvas.width,
                height: canvas.height,
                operation: operation
            )
            canvas.replaceContents(width: result.width, height: result.height, pixels: result.pixels)
            notifyCanvasMutated()
        }
    }

    func invertColors() {
        if floatingSelection != nil {
            ensureSelectionLifted()
            guard var sel = floatingSelection else { return }
            sel.sourcePixels = TransformEngine.invertColors(pixels: sel.sourcePixels, mask: sel.sourceMask)
            floatingSelection = sel
            notifyCanvasMutated()
        } else {
            beginCanvasMutation()
            let inverted = TransformEngine.invertColors(pixels: canvas.pixels)
            canvas.replaceContents(width: canvas.width, height: canvas.height, pixels: inverted)
            notifyCanvasMutated()
        }
    }

    // MARK: - File Operations & Unsaved Changes Prompt

    /// Returns true if it is safe to proceed (either no unsaved changes, saved, or user chose Don't Save).
    @discardableResult
    func confirmDiscardUnsavedChanges() -> Bool {
        commitSelection()
        commitShape()
        commitTextBox()
        guard hasUnsavedChanges else { return true }

        let alert = NSAlert()
        let docName = currentFileURL?.lastPathComponent ?? "Untitled"
        alert.messageText = "Do you want to save changes to \(docName)?"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Don't Save")
        alert.addButton(withTitle: "Cancel")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            saveDocument()
            return !hasUnsavedChanges
        case .alertSecondButtonReturn:
            return true
        default:
            return false
        }
    }

    private func loadRecentFiles() {
        let paths = UserDefaults.standard.stringArray(forKey: recentFilesKey) ?? []
        recentFileURLs = paths.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func recordRecentFile(_ url: URL) {
        recentFileURLs.removeAll { $0 == url }
        recentFileURLs.insert(url, at: 0)
        if recentFileURLs.count > 10 {
            recentFileURLs = Array(recentFileURLs.prefix(10))
        }
        UserDefaults.standard.set(recentFileURLs.map { $0.path }, forKey: recentFilesKey)
    }

    func newDocument() {
        guard confirmDiscardUnsavedChanges() else { return }
        floatingSelection = nil
        activeShape = nil
        activeTextBox = nil
        activeDragSize = nil
        history.clear()
        canvas.resizeCanvas(newWidth: 1152, newHeight: 648, fillColor: .white)
        canvas.fill(color: .white)
        currentFileURL = nil
        hasUnsavedChanges = false
        isBlackAndWhite = false
        canvasWidth = canvas.width
        canvasHeight = canvas.height
        canvasRevision &+= 1
        syncHistoryFlags()
    }

    func openDocument() {
        guard confirmDiscardUnsavedChanges() else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .webP, .bmp, .gif, .tiff]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Open"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openDocument(url: url, skipPrompt: true)
    }

    func openDocument(url: URL, skipPrompt: Bool = false) {
        if !skipPrompt {
            guard confirmDiscardUnsavedChanges() else { return }
        }
        if canvas.load(from: url) {
            floatingSelection = nil
            activeShape = nil
            activeTextBox = nil
            activeDragSize = nil
            history.clear()
            currentFileURL = url
            hasUnsavedChanges = false
            isBlackAndWhite = false
            canvasWidth = canvas.width
            canvasHeight = canvas.height
            canvasRevision &+= 1
            syncHistoryFlags()
            recordRecentFile(url)
        }
    }

    func saveDocument() {
        commitSelection()
        commitShape()
        commitTextBox()
        if let url = currentFileURL {
            if canvas.save(to: url) {
                hasUnsavedChanges = false
                recordRecentFile(url)
            }
        } else {
            saveDocumentAs()
        }
    }

    func saveDocumentAs(format: ImageFileFormat? = nil) {
        commitSelection()
        commitShape()
        commitTextBox()
        let panel = NSSavePanel()
        let chosenFormat = format ?? .png
        panel.allowedContentTypes = [chosenFormat.utType, .png, .jpeg, .heic, .bmp, .gif, .tiff]
        panel.nameFieldStringValue = currentFileURL?.lastPathComponent ?? "Untitled.\(chosenFormat.rawValue)"
        panel.title = "Save As"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        if canvas.save(to: url, format: format) {
            currentFileURL = url
            hasUnsavedChanges = false
            recordRecentFile(url)
        }
    }

    func printDocument() {
        commitSelection()
        commitShape()
        commitTextBox()
        guard let cgImage = canvas.makeCGImage() else { return }
        let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: canvas.width, height: canvas.height))
        let imageView = NSImageView(frame: NSRect(x: 0, y: 0, width: canvas.width, height: canvas.height))
        imageView.image = nsImage
        let op = NSPrintOperation(view: imageView)
        op.run()
    }

    func toggleFullScreen() {
        NSApplication.shared.keyWindow?.toggleFullScreen(nil)
    }
}
