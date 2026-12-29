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
    var selectedTool: ToolType = .pencil
    var selectedBrush: BrushType = .brush
    var strokeSize: StrokeSize = .medium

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
    }

    var windowTitle: String {
        let name = currentFileURL?.lastPathComponent ?? "Untitled"
        let dirty = hasUnsavedChanges ? " *" : ""
        return "\(name)\(dirty) - Paint"
    }

    var zoomPercentage: Int {
        Int(round(zoom * 100))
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
        guard let previous = history.undo(current: canvas.snapshot()) else { return }
        canvas.restore(from: previous)
        canvasWidth = canvas.width
        canvasHeight = canvas.height
        hasUnsavedChanges = true
        canvasRevision &+= 1
        syncHistoryFlags()
    }

    func redo() {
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

    func resizeCanvas(width: Int, height: Int) {
        let clampedW = max(1, min(8192, width))
        let clampedH = max(1, min(8192, height))
        guard clampedW != canvas.width || clampedH != canvas.height else { return }
        beginCanvasMutation()
        canvas.resizeCanvas(newWidth: clampedW, newHeight: clampedH, fillColor: color2)
        notifyCanvasMutated()
    }

    // MARK: - File Operations

    func newDocument() {
        history.clear()
        canvas.resizeCanvas(newWidth: 1152, newHeight: 648, fillColor: .white)
        canvas.fill(color: .white)
        currentFileURL = nil
        hasUnsavedChanges = false
        canvasWidth = canvas.width
        canvasHeight = canvas.height
        canvasRevision &+= 1
        syncHistoryFlags()
    }

    func openDocument() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .bmp, .gif, .tiff]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Open"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        if canvas.load(from: url) {
            history.clear()
            currentFileURL = url
            hasUnsavedChanges = false
            canvasWidth = canvas.width
            canvasHeight = canvas.height
            canvasRevision &+= 1
            syncHistoryFlags()
        }
    }

    func saveDocument() {
        if let url = currentFileURL {
            if canvas.save(to: url) {
                hasUnsavedChanges = false
            }
        } else {
            saveDocumentAs()
        }
    }

    func saveDocumentAs(format: ImageFileFormat? = nil) {
        let panel = NSSavePanel()
        let chosenFormat = format ?? .png
        panel.allowedContentTypes = [chosenFormat.utType, .png, .jpeg, .bmp, .gif, .tiff]
        panel.nameFieldStringValue = currentFileURL?.lastPathComponent ?? "Untitled.\(chosenFormat.rawValue)"
        panel.title = "Save As"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        if canvas.save(to: url, format: format) {
            currentFileURL = url
            hasUnsavedChanges = false
        }
    }
}
