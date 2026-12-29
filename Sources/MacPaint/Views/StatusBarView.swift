import SwiftUI

struct StatusBarView: View {
    @Bindable var appState: AppState

    var body: some View {
        HStack(spacing: 0) {
            // Cursor coordinates
            HStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
                if let pos = appState.cursorPosition {
                    Text("\(pos.x), \(pos.y)px")
                        .font(.system(size: 11).monospacedDigit())
                } else {
                    Text("")
                        .font(.system(size: 11))
                }
            }
            .frame(width: 140, alignment: .leading)
            .padding(.leading, 8)

            statusDivider

            // Selection / resize drag dimensions
            HStack(spacing: 5) {
                Image(systemName: "rectangle.dashed")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                if let drag = appState.activeDragSize {
                    Text("\(drag.w) × \(drag.h)px")
                        .font(.system(size: 11).monospacedDigit())
                }
            }
            .frame(width: 140, alignment: .leading)
            .padding(.leading, 8)

            statusDivider

            // Canvas size
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
                Text("\(appState.canvasWidth) × \(appState.canvasHeight)px")
                    .font(.system(size: 11).monospacedDigit())
            }
            .frame(width: 150, alignment: .leading)
            .padding(.leading, 8)

            Spacer()

            // Zoom controls
            HStack(spacing: 6) {
                Text("\(appState.zoomPercentage)%")
                    .font(.system(size: 11).monospacedDigit())
                    .frame(width: 38, alignment: .trailing)

                Button {
                    appState.zoomOut()
                } label: {
                    Image(systemName: "minus.circle")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Zoom out")

                Slider(value: zoomSliderBinding, in: 0...Double(AppState.zoomLevels.count - 1), step: 1)
                    .frame(width: 100)
                    .controlSize(.mini)

                Button {
                    appState.zoomIn()
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Zoom in")
            }
            .padding(.trailing, 10)
        }
        .frame(height: 24)
        .background(Win10Theme.statusBarBackground)
        .foregroundColor(Win10Theme.primaryText)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Win10Theme.ribbonBorder)
                .frame(height: 1)
        }
    }

    private var statusDivider: some View {
        Rectangle()
            .fill(Win10Theme.sectionDivider)
            .frame(width: 1, height: 14)
    }

    private var zoomSliderBinding: Binding<Double> {
        Binding(
            get: {
                let idx = AppState.zoomLevels.enumerated().min(by: {
                    abs($0.element - appState.zoom) < abs($1.element - appState.zoom)
                })?.offset ?? 3
                return Double(idx)
            },
            set: { newValue in
                let idx = max(0, min(AppState.zoomLevels.count - 1, Int(round(newValue))))
                appState.zoom = AppState.zoomLevels[idx]
            }
        )
    }
}
