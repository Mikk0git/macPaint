import SwiftUI
import AppKit

/// Hosts `CanvasDocumentNSView` inside an AppKit `NSScrollView` for crisp native scrolling
/// and reports live scroll offsets to `AppState` so Rulers stay synchronized 1:1 with the canvas.
struct CanvasWorkspaceView: NSViewRepresentable {
    var appState: AppState

    func makeCoordinator() -> Coordinator {
        Coordinator(appState: appState)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = false
        scrollView.borderType = .noBorder
        scrollView.backgroundColor = NSColor(srgbRed: 207/255, green: 216/255, blue: 230/255, alpha: 1)
        scrollView.drawsBackground = true

        let docView = CanvasDocumentNSView(appState: appState)
        scrollView.documentView = docView

        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator,
            selector: #selector(Coordinator.boundsDidChange(_:)),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        // Trigger observation of reactive canvas, selection, shape & text properties
        _ = appState.canvasRevision
        _ = appState.zoom
        _ = appState.showGridlines
        _ = appState.selectedTool
        _ = appState.strokeSize
        _ = appState.color1
        _ = appState.color2
        _ = appState.transparentSelection
        _ = appState.floatingSelection?.rect
        _ = appState.shapeOutlineStyle
        _ = appState.shapeFillStyle
        _ = appState.activeShape?.rect
        _ = appState.activeTextBox?.rect
        _ = appState.textFontFamily
        _ = appState.textFontSize
        _ = appState.textBold
        _ = appState.textItalic
        _ = appState.textUnderline
        _ = appState.textStrikethrough
        _ = appState.textOpaqueBackground

        if let docView = scrollView.documentView as? CanvasDocumentNSView {
            docView.syncWithState()
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        let appState: AppState

        init(appState: AppState) {
            self.appState = appState
        }

        @objc func boundsDidChange(_ notification: Notification) {
            guard let clipView = notification.object as? NSClipView else { return }
            let origin = clipView.bounds.origin
            if appState.scrollOffset != origin {
                appState.scrollOffset = origin
            }
        }
    }
}
