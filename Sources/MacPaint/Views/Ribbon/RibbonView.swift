import SwiftUI

struct RibbonView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            quickAccessAndTabRow
            ribbonBody
        }
        .foregroundColor(Win10Theme.primaryText)
    }

    // MARK: - Top Tab Strip + Quick Access

    private var quickAccessAndTabRow: some View {
        HStack(spacing: 0) {
            // File menu button (classic Windows 10 Paint blue tab)
            Menu {
                Button("New") { appState.newDocument() }
                Button("Open...") { appState.openDocument() }
                Divider()
                Button("Save") { appState.saveDocument() }
                Menu("Save as") {
                    Button("PNG picture") { appState.saveDocumentAs(format: .png) }
                    Button("JPEG picture") { appState.saveDocumentAs(format: .jpeg) }
                    Button("BMP picture") { appState.saveDocumentAs(format: .bmp) }
                    Button("GIF picture") { appState.saveDocumentAs(format: .gif) }
                    Button("TIFF picture") { appState.saveDocumentAs(format: .tiff) }
                }
            } label: {
                Text("File")
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(.white)
                    .frame(width: 56, height: 24)
                    .background(Win10Theme.fileTabBlue)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            // Ribbon Tabs
            ForEach(RibbonTab.allCases, id: \.self) { tab in
                let active = appState.selectedTab == tab
                Button {
                    appState.selectedTab = tab
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 11.5))
                        .foregroundColor(Win10Theme.primaryText)
                        .padding(.horizontal, 14)
                        .frame(height: 24)
                        .background(active ? Win10Theme.ribbonBackground : Color.clear)
                        .overlay(alignment: .top) {
                            if active {
                                Rectangle().fill(Win10Theme.ribbonBorder).frame(height: 1)
                            }
                        }
                        .overlay(alignment: .leading) {
                            if active {
                                Rectangle().fill(Win10Theme.ribbonBorder).frame(width: 1)
                            }
                        }
                        .overlay(alignment: .trailing) {
                            if active {
                                Rectangle().fill(Win10Theme.ribbonBorder).frame(width: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
            }

            Spacer()

            // Quick Access Toolbar (Save, Undo, Redo) on the right of the tab strip
            HStack(spacing: 4) {
                quickAccessButton(systemImage: "square.and.arrow.down", help: "Save (Cmd+S)", enabled: true) {
                    appState.saveDocument()
                }
                quickAccessButton(systemImage: "arrow.uturn.backward", help: "Undo (Cmd+Z)", enabled: appState.canUndo) {
                    appState.undo()
                }
                quickAccessButton(systemImage: "arrow.uturn.forward", help: "Redo (Cmd+Shift+Z)", enabled: appState.canRedo) {
                    appState.redo()
                }
            }
            .padding(.trailing, 10)
        }
        .frame(height: 24)
        .background(Win10Theme.tabStripBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Win10Theme.ribbonBorder)
                .frame(height: 1)
        }
    }

    private func quickAccessButton(systemImage: String, help: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11))
                .foregroundColor(enabled ? Win10Theme.primaryText : Color.gray.opacity(0.45))
                .frame(width: 22, height: 20)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(help)
    }

    // MARK: - Ribbon Body

    private var ribbonBody: some View {
        HStack(spacing: 0) {
            switch appState.selectedTab {
            case .home:
                homeTabContent
            case .view:
                viewTabContent
            }
            Spacer(minLength: 0)
        }
        .frame(height: 92)
        .background(Win10Theme.ribbonBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Win10Theme.ribbonBorder)
                .frame(height: 1)
        }
    }

    // MARK: - Home Tab

    @ViewBuilder
    private var homeTabContent: some View {
        // 1. Clipboard section (Paste, Cut, Copy)
        RibbonSection(title: "Clipboard") {
            HStack(spacing: 4) {
                VStack(spacing: 0) {
                    RibbonSelectableButton(isSelected: false, helpText: "Paste (Cmd+V)") {
                        appState.pasteFromClipboard()
                    } content: {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 20))
                            .foregroundColor(Color(red: 180/255, green: 130/255, blue: 55/255))
                            .frame(width: 44, height: 38)
                    }

                    Menu {
                        Button("Paste") { appState.pasteFromClipboard() }
                        Button("Paste from...") { appState.pasteFromFile() }
                    } label: {
                        HStack(spacing: 2) {
                            Text("Paste")
                                .font(.system(size: 10))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7))
                        }
                        .frame(width: 44, height: 22)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }

                VStack(alignment: .leading, spacing: 4) {
                    compactActionButton(
                        symbol: "scissors",
                        title: "Cut",
                        enabled: appState.hasActiveSelection,
                        help: "Cut selection (Cmd+X)"
                    ) {
                        appState.cutSelection()
                    }
                    compactActionButton(
                        symbol: "doc.on.doc",
                        title: "Copy",
                        enabled: appState.hasActiveSelection,
                        help: "Copy selection (Cmd+C)"
                    ) {
                        appState.copySelection()
                    }
                }
            }
            .padding(.top, 2)
        }

        // 2. Image section (Select, Crop, Resize, Rotate)
        RibbonSection(title: "Image") {
            HStack(spacing: 4) {
                VStack(spacing: 0) {
                    RibbonSelectableButton(
                        isSelected: appState.selectedTool == .select,
                        helpText: "Select"
                    ) {
                        appState.selectedTool = .select
                    } content: {
                        Image(systemName: appState.selectionMode == .rectangular ? "rectangle.dashed" : "lasso")
                            .font(.system(size: 20))
                            .frame(width: 46, height: 38)
                    }

                    Menu {
                        Section("Selection shapes") {
                            Button {
                                appState.selectionMode = .rectangular
                                appState.selectedTool = .select
                            } label: {
                                Label("Rectangular selection", systemImage: appState.selectionMode == .rectangular ? "checkmark" : "rectangle.dashed")
                            }
                            Button {
                                appState.selectionMode = .freeForm
                                appState.selectedTool = .select
                            } label: {
                                Label("Free-form selection", systemImage: appState.selectionMode == .freeForm ? "checkmark" : "lasso")
                            }
                        }
                        Divider()
                        Section("Selection options") {
                            Button("Select all") { appState.selectAll() }
                            Button("Invert selection") { appState.invertSelection() }
                            Button("Delete") { appState.deleteSelection() }
                                .disabled(!appState.hasActiveSelection)
                            Divider()
                            Button {
                                appState.transparentSelection.toggle()
                            } label: {
                                HStack {
                                    Text("Transparent selection")
                                    if appState.transparentSelection {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Text("Select")
                                .font(.system(size: 10))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7))
                        }
                        .frame(width: 46, height: 22)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }

                VStack(alignment: .leading, spacing: 2) {
                    compactActionButton(
                        symbol: "crop",
                        title: "Crop",
                        enabled: appState.hasActiveSelection,
                        help: "Crop image to selection (Cmd+Shift+X)"
                    ) {
                        appState.cropToSelection()
                    }
                    compactActionButton(
                        symbol: "arrow.up.left.and.down.right.magnifyingglass",
                        title: "Resize",
                        enabled: true,
                        help: "Resize and skew (Cmd+W)"
                    ) {
                        appState.showResizeSkewSheet = true
                    }

                    Menu {
                        Button("Rotate right 90°") { appState.applyRotate(.rotateRight90) }
                        Button("Rotate left 90°") { appState.applyRotate(.rotateLeft90) }
                        Button("Rotate 180°") { appState.applyRotate(.rotate180) }
                        Divider()
                        Button("Flip vertical") { appState.applyRotate(.flipVertical) }
                        Button("Flip horizontal") { appState.applyRotate(.flipHorizontal) }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "rotate.right")
                                .font(.system(size: 11))
                                .frame(width: 14)
                            Text("Rotate")
                                .font(.system(size: 10.5))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7))
                        }
                        .padding(.horizontal, 4)
                        .frame(height: 19)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
            }
            .padding(.top, 2)
        }

        // 3. Tools section (2 rows x 3 cols)
        RibbonSection(title: "Tools") {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    toolButton(.pencil, symbol: "pencil", tooltip: "Pencil")
                    toolButton(.fill, symbol: "drop.fill", tooltip: "Fill with color")
                    toolButton(.text, symbol: "character", tooltip: "Text (coming in Phase 4)")
                }
                HStack(spacing: 4) {
                    toolButton(.eraser, symbol: "eraser.fill", tooltip: "Eraser")
                    toolButton(.colorPicker, symbol: "eyedropper", tooltip: "Color picker")
                    toolButton(.magnifier, symbol: "magnifyingglass", tooltip: "Magnifier")
                }
            }
            .padding(.top, 4)
        }

        // Brushes section
        RibbonSection(title: "Brushes") {
            RibbonSelectableButton(
                isSelected: appState.selectedTool == .brush,
                helpText: "Brushes"
            ) {
                appState.selectedTool = .brush
            } content: {
                VStack(spacing: 4) {
                    Image(systemName: "paintbrush.pointed.fill")
                        .font(.system(size: 22))
                        .foregroundColor(Color(red: 45/255, green: 95/255, blue: 155/255))
                    Text("Brushes")
                        .font(.system(size: 10.5))
                }
                .frame(width: 52, height: 64)
            }
            .padding(.top, 2)
        }

        // Size section
        RibbonSection(title: "Size") {
            Menu {
                ForEach(StrokeSize.allCases, id: \.self) { size in
                    Button {
                        appState.strokeSize = size
                    } label: {
                        HStack {
                            Text(size.label)
                            if appState.strokeSize == size {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                VStack(spacing: 4) {
                    VStack(spacing: 4) {
                        Capsule().fill(Color.black).frame(width: 28, height: 1)
                        Capsule().fill(Color.black).frame(width: 28, height: 2.5)
                        Capsule().fill(Color.black).frame(width: 28, height: 4)
                        Capsule().fill(Color.black).frame(width: 28, height: 6)
                    }
                    .frame(height: 36)
                    Text("Size")
                        .font(.system(size: 10.5))
                }
                .frame(width: 48, height: 64)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .padding(.top, 2)
            .help("Select the width for the selected tool")
        }

        // Colors section
        RibbonSection(title: "Colors") {
            HStack(spacing: 6) {
                colorSlotButton(
                    title: "Color\n1",
                    color: appState.color1,
                    isActive: appState.activeColorSlot == .color1,
                    help: "Color 1 (foreground / left-click)"
                ) {
                    appState.activeColorSlot = .color1
                }

                colorSlotButton(
                    title: "Color\n2",
                    color: appState.color2,
                    isActive: appState.activeColorSlot == .color2,
                    help: "Color 2 (background / right-click)"
                ) {
                    appState.activeColorSlot = .color2
                }

                // 3 rows x 10 columns swatch grid
                VStack(spacing: 2) {
                    swatchRow(Array(RGBAColor.win10Defaults[0..<10]))
                    swatchRow(Array(RGBAColor.win10Defaults[10..<20]))
                    customSwatchRow
                }
                .padding(.horizontal, 2)

                // Edit colors button
                Button {
                    let current = appState.activeColorSlot == .color1 ? appState.color1 : appState.color2
                    appState.editingColor = current.swiftUIColor
                    appState.showColorEditor = true
                } label: {
                    VStack(spacing: 3) {
                        ZStack {
                            Circle()
                                .fill(
                                    AngularGradient(
                                        gradient: Gradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red]),
                                        center: .center
                                    )
                                )
                                .frame(width: 26, height: 26)
                                .overlay(Circle().stroke(Color.gray.opacity(0.6), lineWidth: 1))
                        }
                        Text("Edit\ncolors")
                            .font(.system(size: 10))
                            .multilineTextAlignment(.center)
                            .lineSpacing(-1)
                    }
                    .frame(width: 44, height: 64)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $appState.showColorEditor, arrowEdge: .bottom) {
                    VStack(spacing: 12) {
                        Text("Edit Colors")
                            .font(.headline)
                        ColorPicker("Pick a custom color:", selection: $appState.editingColor, supportsOpacity: false)
                        HStack {
                            Button("Cancel") { appState.showColorEditor = false }
                            Button("Add to Custom Colors") {
                                let ns = NSColor(appState.editingColor)
                                appState.addCustomColor(RGBAColor(nsColor: ns))
                                appState.showColorEditor = false
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(14)
                    .frame(width: 260)
                }
            }
            .padding(.top, 2)
        }
    }

    private func compactActionButton(symbol: String, title: String, enabled: Bool, help: String, action: @escaping () -> Void) -> some View {
        RibbonSelectableButton(isSelected: false, helpText: help, action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 11))
                    .frame(width: 14)
                Text(title)
                    .font(.system(size: 10.5))
            }
            .foregroundColor(enabled ? Win10Theme.primaryText : Color.gray.opacity(0.5))
            .padding(.horizontal, 4)
            .frame(height: 19, alignment: .leading)
        }
        .disabled(!enabled)
    }

    private func toolButton(_ tool: ToolType, symbol: String, tooltip: String) -> some View {
        RibbonSelectableButton(isSelected: appState.selectedTool == tool, helpText: tooltip) {
            appState.selectedTool = tool
        } content: {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .frame(width: 24, height: 24)
        }
    }

    private func colorSlotButton(title: String, color: RGBAColor, isActive: Bool, help: String, action: @escaping () -> Void) -> some View {
        RibbonSelectableButton(isSelected: isActive, helpText: help, action: action) {
            VStack(spacing: 3) {
                Rectangle()
                    .fill(color.swiftUIColor)
                    .frame(width: 28, height: 28)
                    .overlay(Rectangle().stroke(Color.white, lineWidth: 1.5).padding(1))
                    .overlay(Rectangle().stroke(Color.gray.opacity(0.8), lineWidth: 1))
                Text(title)
                    .font(.system(size: 10))
                    .multilineTextAlignment(.center)
                    .lineSpacing(-1)
            }
            .frame(width: 42, height: 64)
        }
    }

    private func swatchRow(_ colors: [RGBAColor]) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                Button {
                    appState.selectPaletteColor(color)
                } label: {
                    Rectangle()
                        .fill(color.swiftUIColor)
                        .frame(width: 18, height: 18)
                        .overlay(Rectangle().stroke(Color.white, lineWidth: 1).padding(1))
                        .overlay(Rectangle().stroke(Color(white: 0.62), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var customSwatchRow: some View {
        HStack(spacing: 2) {
            ForEach(0..<10, id: \.self) { idx in
                let maybeColor = appState.customColors[idx]
                Button {
                    if let c = maybeColor {
                        appState.selectPaletteColor(c)
                    }
                } label: {
                    Rectangle()
                        .fill(maybeColor?.swiftUIColor ?? Color(white: 0.96))
                        .frame(width: 18, height: 18)
                        .overlay(Rectangle().stroke(Color(white: 0.72), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - View Tab

    @ViewBuilder
    private var viewTabContent: some View {
        RibbonSection(title: "Zoom") {
            HStack(spacing: 4) {
                viewLargeButton(symbol: "plus.magnifyingglass", title: "Zoom\nin") {
                    appState.zoomIn()
                }
                viewLargeButton(symbol: "minus.magnifyingglass", title: "Zoom\nout") {
                    appState.zoomOut()
                }
                viewLargeButton(symbol: "1.magnifyingglass", title: "100%") {
                    appState.resetZoom()
                }
            }
            .padding(.top, 2)
        }

        RibbonSection(title: "Show or hide") {
            VStack(alignment: .leading, spacing: 5) {
                Toggle("Rulers", isOn: $appState.showRulers)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .disabled(true)
                    .help("Coming in Phase 5")
                Toggle("Gridlines", isOn: $appState.showGridlines)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                    .help("Show pixel grid when zoomed in >= 200%")
                Toggle("Status bar", isOn: $appState.showStatusBar)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
            }
            .padding(.top, 2)
            .padding(.horizontal, 4)
        }
    }

    private func viewLargeButton(symbol: String, title: String, action: @escaping () -> Void) -> some View {
        RibbonSelectableButton(isSelected: false, helpText: title.replacingOccurrences(of: "\n", with: " "), action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 20))
                Text(title)
                    .font(.system(size: 10))
                    .multilineTextAlignment(.center)
                    .lineSpacing(-1)
            }
            .frame(width: 48, height: 64)
        }
    }
}
