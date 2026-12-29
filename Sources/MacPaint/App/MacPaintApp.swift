import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct MacPaintApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainWindowView(appState: appState)
                .frame(minWidth: 860, minHeight: 560)
        }
        .defaultSize(width: 1220, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New") { appState.newDocument() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Open...") { appState.openDocument() }
                    .keyboardShortcut("o", modifiers: .command)
                Divider()
                Button("Save") { appState.saveDocument() }
                    .keyboardShortcut("s", modifiers: .command)
                Button("Save As...") { appState.saveDocumentAs() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Divider()
                Button("Print...") { appState.printDocument() }
                    .keyboardShortcut("p", modifiers: .command)
                Button("Properties...") { appState.showPropertiesSheet = true }
                    .keyboardShortcut("e", modifiers: .command)
            }

            CommandGroup(replacing: .undoRedo) {
                Button("Undo") { appState.undo() }
                    .keyboardShortcut("z", modifiers: .command)
                    .disabled(!appState.canUndo)
                Button("Redo") { appState.redo() }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!appState.canRedo)
                Button("Redo (Cmd+Y)") { appState.redo() }
                    .keyboardShortcut("y", modifiers: .command)
                    .disabled(!appState.canRedo)
            }

            CommandGroup(replacing: .pasteboard) {
                Button("Cut") { appState.cutSelection() }
                    .keyboardShortcut("x", modifiers: .command)
                    .disabled(!appState.hasActiveSelection)
                Button("Copy") { appState.copySelection() }
                    .keyboardShortcut("c", modifiers: .command)
                    .disabled(!appState.hasActiveSelection)
                Button("Paste") { appState.pasteFromClipboard() }
                    .keyboardShortcut("v", modifiers: .command)
                Button("Paste From...") { appState.pasteFromFile() }
                Divider()
                Button("Select All") { appState.selectAll() }
                    .keyboardShortcut("a", modifiers: .command)
                Button("Delete") { appState.deleteSelection() }
                    .disabled(!appState.hasActiveSelection)
            }

            CommandMenu("Image") {
                Button("Crop") { appState.cropToSelection() }
                    .keyboardShortcut("x", modifiers: [.command, .shift])
                    .disabled(!appState.hasActiveSelection)
                Button("Resize and Skew...") { appState.showResizeSkewSheet = true }
                    .keyboardShortcut("w", modifiers: .command)
                Divider()
                Button("Rotate Right 90°") { appState.applyRotate(.rotateRight90) }
                Button("Rotate Left 90°") { appState.applyRotate(.rotateLeft90) }
                Button("Rotate 180°") { appState.applyRotate(.rotate180) }
                Button("Flip Vertical") { appState.applyRotate(.flipVertical) }
                Button("Flip Horizontal") { appState.applyRotate(.flipHorizontal) }
                Divider()
                Button("Invert Colors") { appState.invertColors() }
                    .keyboardShortcut("i", modifiers: [.command, .shift])
            }

            CommandMenu("View") {
                Button("Zoom In") { appState.zoomIn() }
                    .keyboardShortcut("+", modifiers: .command)
                Button("Zoom Out") { appState.zoomOut() }
                    .keyboardShortcut("-", modifiers: .command)
                Button("100%") { appState.resetZoom() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                Toggle("Rulers", isOn: Binding(
                    get: { appState.showRulers },
                    set: { appState.showRulers = $0 }
                ))
                    .keyboardShortcut("r", modifiers: .command)
                Toggle("Gridlines", isOn: Binding(
                    get: { appState.showGridlines },
                    set: { appState.showGridlines = $0 }
                ))
                    .keyboardShortcut("g", modifiers: .command)
                Toggle("Status Bar", isOn: Binding(
                    get: { appState.showStatusBar },
                    set: { appState.showStatusBar = $0 }
                ))
            }
        }
    }
}
