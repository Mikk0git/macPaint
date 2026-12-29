import SwiftUI

/// Authentic Windows 10 MS Paint UI color constants and reusable button styles.
enum Win10Theme {
    static let tabStripBackground = Color(red: 1.0, green: 1.0, blue: 1.0)
    static let ribbonBackground = Color(red: 245/255, green: 246/255, blue: 247/255)
    static let ribbonBorder = Color(red: 218/255, green: 219/255, blue: 220/255)
    static let sectionDivider = Color(red: 226/255, green: 227/255, blue: 228/255)
    static let sectionLabel = Color(red: 102/255, green: 102/255, blue: 102/255)
    static let fileTabBlue = Color(red: 25/255, green: 121/255, blue: 202/255)
    static let selectedFill = Color(red: 205/255, green: 230/255, blue: 247/255)
    static let selectedBorder = Color(red: 42/255, green: 141/255, blue: 212/255)
    static let hoverFill = Color(red: 229/255, green: 243/255, blue: 251/255)
    static let hoverBorder = Color(red: 112/255, green: 192/255, blue: 231/255)
    static let statusBarBackground = Color(red: 240/255, green: 240/255, blue: 240/255)
    static let primaryText = Color(red: 30/255, green: 30/255, blue: 30/255)
}

struct RibbonSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                content()
                    .frame(maxHeight: .infinity)
                Text(title)
                    .font(.system(size: 10))
                    .foregroundColor(Win10Theme.sectionLabel)
                    .padding(.bottom, 3)
            }
            .padding(.horizontal, 8)

            Rectangle()
                .fill(Win10Theme.sectionDivider)
                .frame(width: 1)
                .padding(.vertical, 5)
        }
    }
}

final class HoverModel: ObservableObject {
    @Published var isHovered = false
}

struct RibbonSelectableButton<Content: View>: View {
    let isSelected: Bool
    let helpText: String
    let action: () -> Void
    @ViewBuilder let content: () -> Content

    @StateObject private var hoverModel = HoverModel()

    var body: some View {
        Button(action: action) {
            content()
                .background(backgroundColor)
                .overlay(
                    Rectangle()
                        .stroke(borderColor, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoverModel.isHovered = hovering
        }
        .help(helpText)
    }

    private var backgroundColor: Color {
        if isSelected { return Win10Theme.selectedFill }
        if hoverModel.isHovered { return Win10Theme.hoverFill }
        return .clear
    }

    private var borderColor: Color {
        if isSelected { return Win10Theme.selectedBorder }
        if hoverModel.isHovered { return Win10Theme.hoverBorder }
        return .clear
    }
}
