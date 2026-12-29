import SwiftUI

struct MainWindowView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            RibbonView(appState: appState)

            if appState.showRulers {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(Color(white: 0.94))
                            .frame(width: 22, height: 18)
                            .overlay(Rectangle().stroke(Color(white: 0.78), lineWidth: 0.5))
                        HorizontalRulerView(zoom: appState.zoom, cursorX: appState.cursorPosition?.x)
                    }
                    HStack(spacing: 0) {
                        VerticalRulerView(zoom: appState.zoom, cursorY: appState.cursorPosition?.y)
                        CanvasWorkspaceView(appState: appState)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            } else {
                CanvasWorkspaceView(appState: appState)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if appState.showStatusBar {
                StatusBarView(appState: appState)
            }
        }
        .preferredColorScheme(.light)
        .navigationTitle(appState.windowTitle)
        .sheet(isPresented: $appState.showResizeSkewSheet) {
            ResizeSkewSheet(appState: appState)
        }
        .sheet(isPresented: $appState.showPropertiesSheet) {
            PropertiesSheet(appState: appState)
        }
    }
}
