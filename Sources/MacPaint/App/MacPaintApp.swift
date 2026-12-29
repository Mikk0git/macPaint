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

            CommandMenu("View") {
                Button("Zoom In") { appState.zoomIn() }
                    .keyboardShortcut("+", modifiers: .command)
                Button("Zoom Out") { appState.zoomOut() }
                    .keyboardShortcut("-", modifiers: .command)
                Button("100%") { appState.resetZoom() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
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
