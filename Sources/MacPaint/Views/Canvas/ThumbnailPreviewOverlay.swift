import SwiftUI
import AppKit

/// Floating Thumbnail preview window (View -> Display -> Thumbnail) shown when zoomed in > 100%.
struct ThumbnailPreviewOverlay: View {
    @Bindable var appState: AppState

    var body: some View {
        // Observe canvasRevision so thumbnail refreshes live while drawing
        let _ = appState.canvasRevision
        let cgImage = appState.canvas.makeCGImage()

        VStack(spacing: 0) {
            // Classic mini window titlebar
            HStack {
                Text("Thumbnail")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Win10Theme.primaryText)
                Spacer()
                Button {
                    appState.showThumbnail = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(Color(white: 0.94))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Win10Theme.ribbonBorder).frame(height: 1)
            }

            // Preview image
            ZStack {
                Color(red: 207/255, green: 216/255, blue: 230/255)
                if let img = cgImage {
                    Image(nsImage: NSImage(cgImage: img, size: NSSize(width: img.width, height: img.height)))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .background(Color.white)
                        .border(Color.gray.opacity(0.6), width: 0.5)
                        .padding(6)
                }
            }
            .frame(width: 210, height: 145)
        }
        .background(Color.white)
        .overlay(Rectangle().stroke(Color(white: 0.55), lineWidth: 1))
        .shadow(color: .black.opacity(0.22), radius: 6, x: 0, y: 2)
    }
}
