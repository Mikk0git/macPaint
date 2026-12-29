import SwiftUI

struct MainWindowView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            RibbonView(appState: appState)
            CanvasWorkspaceView(appState: appState)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if appState.showStatusBar {
                StatusBarView(appState: appState)
            }
        }
        .preferredColorScheme(.light)
        .navigationTitle(appState.windowTitle)
        .sheet(isPresented: $appState.showResizeSkewSheet) {
            ResizeSkewSheet(appState: appState)
        }
    }
}
