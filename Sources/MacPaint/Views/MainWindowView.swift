import SwiftUI

struct MainWindowView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            RibbonView(appState: appState)

            ZStack(alignment: .topTrailing) {
                if appState.showRulers {
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(Color(white: 0.94))
                                .frame(width: 22, height: 18)
                                .overlay(Rectangle().stroke(Color(white: 0.78), lineWidth: 0.5))
                            HorizontalRulerView(
                                zoom: appState.zoom,
                                scrollX: appState.scrollOffset.x,
                                cursorX: appState.cursorPosition?.x
                            )
                        }
                        HStack(spacing: 0) {
                            VerticalRulerView(
                                zoom: appState.zoom,
                                scrollY: appState.scrollOffset.y,
                                cursorY: appState.cursorPosition?.y
                            )
                            CanvasWorkspaceView(appState: appState)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                } else {
                    CanvasWorkspaceView(appState: appState)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // Floating Thumbnail preview window when zoomed in > 100%
                if appState.showThumbnail && appState.zoom > 1.0 {
                    ThumbnailPreviewOverlay(appState: appState)
                        .padding(14)
                }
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
        .sheet(isPresented: $appState.showColorEditor) {
            EditColorsSheet(appState: appState)
        }
        .onOpenURL { url in
            appState.openDocument(url: url)
        }
    }
}
