import SwiftUI
import AppKit

/// Classic Windows 10 MS Paint "Edit Colors" dialog:
/// 48 Basic colors, 16 Custom colors, interactive Hue/Sat spectrum + Luminance bar, and live RGB/HSL fields.
@MainActor
final class EditColorsModel: ObservableObject {
    @Published var hue: Double = 0.55       // 0...1
    @Published var saturation: Double = 0.8 // 0...1
    @Published var luminance: Double = 0.5  // 0...1

    @Published var redText: String = "0"
    @Published var greenText: String = "0"
    @Published var blueText: String = "0"

    private var isSyncing = false

    static let basicColors: [RGBAColor] = [
        // Row 1
        RGBAColor(hex: 0xFF8080), RGBAColor(hex: 0xFFFF80), RGBAColor(hex: 0x80FF80), RGBAColor(hex: 0x00FF80),
        RGBAColor(hex: 0x80FFFF), RGBAColor(hex: 0x0080FF), RGBAColor(hex: 0xFF80C0), RGBAColor(hex: 0xFF80FF),
        // Row 2
        RGBAColor(hex: 0xFF0000), RGBAColor(hex: 0xFFFF00), RGBAColor(hex: 0x80FF00), RGBAColor(hex: 0x00FF40),
        RGBAColor(hex: 0x00FFFF), RGBAColor(hex: 0x0080C0), RGBAColor(hex: 0x8080C0), RGBAColor(hex: 0xFF00FF),
        // Row 3
        RGBAColor(hex: 0x804040), RGBAColor(hex: 0xFF8040), RGBAColor(hex: 0x00FF00), RGBAColor(hex: 0x008080),
        RGBAColor(hex: 0x004080), RGBAColor(hex: 0x8080FF), RGBAColor(hex: 0x800040), RGBAColor(hex: 0xFF0080),
        // Row 4
        RGBAColor(hex: 0x800000), RGBAColor(hex: 0xFF8000), RGBAColor(hex: 0x008000), RGBAColor(hex: 0x008040),
        RGBAColor(hex: 0x0000FF), RGBAColor(hex: 0x0000A0), RGBAColor(hex: 0x800080), RGBAColor(hex: 0x8000FF),
        // Row 5
        RGBAColor(hex: 0x400000), RGBAColor(hex: 0x804000), RGBAColor(hex: 0x004000), RGBAColor(hex: 0x004040),
        RGBAColor(hex: 0x000080), RGBAColor(hex: 0x000040), RGBAColor(hex: 0x400040), RGBAColor(hex: 0x400080),
        // Row 6
        RGBAColor(hex: 0x000000), RGBAColor(hex: 0x808000), RGBAColor(hex: 0x808040), RGBAColor(hex: 0x808080),
        RGBAColor(hex: 0x408080), RGBAColor(hex: 0xC0C0C0), RGBAColor(hex: 0x400040), RGBAColor(hex: 0xFFFFFF),
    ]

    init(initialColor: RGBAColor) {
        setFromRGBA(initialColor)
    }

    var currentRGBA: RGBAColor {
        Self.hslToRGBA(h: hue, s: saturation, l: luminance)
    }

    func setFromRGBA(_ c: RGBAColor) {
        isSyncing = true
        let (h, s, l) = Self.rgbaToHSL(c)
        hue = h
        saturation = s
        luminance = l
        redText = "\(c.r)"
        greenText = "\(c.g)"
        blueText = "\(c.b)"
        isSyncing = false
    }

    func syncRGBFromHSL() {
        guard !isSyncing else { return }
        isSyncing = true
        let c = currentRGBA
        redText = "\(c.r)"
        greenText = "\(c.g)"
        blueText = "\(c.b)"
        isSyncing = false
    }

    func syncHSLFromRGBText() {
        guard !isSyncing else { return }
        let r = UInt8(max(0, min(255, Int(redText) ?? 0)))
        let g = UInt8(max(0, min(255, Int(greenText) ?? 0)))
        let b = UInt8(max(0, min(255, Int(blueText) ?? 0)))
        isSyncing = true
        let (h, s, l) = Self.rgbaToHSL(RGBAColor(r: r, g: g, b: b))
        hue = h
        saturation = s
        luminance = l
        isSyncing = false
    }

    static func hslToRGBA(h: Double, s: Double, l: Double) -> RGBAColor {
        let c = (1.0 - abs(2.0 * l - 1.0)) * s
        let hp = (h * 6.0).truncatingRemainder(dividingBy: 6.0)
        let x = c * (1.0 - abs(hp.truncatingRemainder(dividingBy: 2.0) - 1.0))
        let m = l - c / 2.0
        let (r1, g1, b1): (Double, Double, Double)
        switch hp {
        case 0..<1: (r1, g1, b1) = (c, x, 0)
        case 1..<2: (r1, g1, b1) = (x, c, 0)
        case 2..<3: (r1, g1, b1) = (0, c, x)
        case 3..<4: (r1, g1, b1) = (0, x, c)
        case 4..<5: (r1, g1, b1) = (x, 0, c)
        default:    (r1, g1, b1) = (c, 0, x)
        }
        return RGBAColor(
            r: UInt8(max(0, min(255, Int(round((r1 + m) * 255))))),
            g: UInt8(max(0, min(255, Int(round((g1 + m) * 255))))),
            b: UInt8(max(0, min(255, Int(round((b1 + m) * 255)))))
        )
    }

    static func rgbaToHSL(_ c: RGBAColor) -> (Double, Double, Double) {
        let r = Double(c.r) / 255.0
        let g = Double(c.g) / 255.0
        let b = Double(c.b) / 255.0
        let maxC = max(r, max(g, b))
        let minC = min(r, min(g, b))
        let l = (maxC + minC) / 2.0
        let d = maxC - minC
        if d < 0.0001 {
            return (0, 0, l)
        }
        let s = d / (1.0 - abs(2.0 * l - 1.0))
        var h: Double
        if maxC == r {
            h = ((g - b) / d).truncatingRemainder(dividingBy: 6.0)
        } else if maxC == g {
            h = (b - r) / d + 2.0
        } else {
            h = (r - g) / d + 4.0
        }
        h /= 6.0
        if h < 0 { h += 1.0 }
        return (h, min(1, max(0, s)), l)
    }
}

struct EditColorsSheet: View {
    @Bindable var appState: AppState
    @StateObject private var model: EditColorsModel

    init(appState: AppState) {
        self.appState = appState
        let initial = appState.activeColorSlot == .color1 ? appState.color1 : appState.color2
        _model = StateObject(wrappedValue: EditColorsModel(initialColor: initial))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Edit Colors")
                .font(.system(size: 13, weight: .semibold))

            HStack(alignment: .top, spacing: 14) {
                // Left column: 48 Basic colors + 10 Custom colors
                VStack(alignment: .leading, spacing: 8) {
                    Text("Basic colors:")
                        .font(.system(size: 11))

                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 4), count: 8), spacing: 4) {
                        ForEach(Array(EditColorsModel.basicColors.enumerated()), id: \.offset) { _, color in
                            Button {
                                model.setFromRGBA(color)
                            } label: {
                                Rectangle()
                                    .fill(color.swiftUIColor)
                                    .frame(width: 20, height: 16)
                                    .overlay(Rectangle().stroke(Color(white: 0.45), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("Custom colors:")
                        .font(.system(size: 11))
                        .padding(.top, 4)

                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 4), count: 5), spacing: 4) {
                        ForEach(0..<10, id: \.self) { idx in
                            let c = appState.customColors[idx]
                            Button {
                                if let c { model.setFromRGBA(c) }
                            } label: {
                                Rectangle()
                                    .fill(c?.swiftUIColor ?? .white)
                                    .frame(width: 20, height: 16)
                                    .overlay(Rectangle().stroke(Color(white: 0.55), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Right column: Hue/Sat spectrum + Luminance slider + RGB fields
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        // Hue/Saturation square
                        GeometryReader { geo in
                            ZStack {
                                LinearGradient(
                                    colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                                LinearGradient(
                                    colors: [.clear, Color(white: 0.5)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                // Crosshair indicator
                                Circle()
                                    .stroke(Color.black, lineWidth: 1.5)
                                    .background(Circle().stroke(Color.white, lineWidth: 1).padding(1))
                                    .frame(width: 10, height: 10)
                                    .position(
                                        x: model.hue * geo.size.width,
                                        y: (1.0 - model.saturation) * geo.size.height
                                    )
                            }
                            .border(Color.gray, width: 1)
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        model.hue = max(0, min(0.999, value.location.x / geo.size.width))
                                        model.saturation = max(0, min(1, 1.0 - value.location.y / geo.size.height))
                                        model.syncRGBFromHSL()
                                    }
                            )
                        }
                        .frame(width: 180, height: 150)

                        // Luminance vertical bar
                        GeometryReader { geo in
                            let midColor = EditColorsModel.hslToRGBA(h: model.hue, s: model.saturation, l: 0.5).swiftUIColor
                            ZStack {
                                LinearGradient(
                                    colors: [.white, midColor, .black],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                Rectangle()
                                    .stroke(Color.black, lineWidth: 1.5)
                                    .frame(width: geo.size.width + 4, height: 4)
                                    .position(x: geo.size.width / 2, y: (1.0 - model.luminance) * geo.size.height)
                            }
                            .border(Color.gray, width: 1)
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        model.luminance = max(0, min(1, 1.0 - value.location.y / geo.size.height))
                                        model.syncRGBFromHSL()
                                    }
                            )
                        }
                        .frame(width: 18, height: 150)
                    }

                    // Preview box + RGB/HSL numeric values
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 4) {
                            Rectangle()
                                .fill(model.currentRGBA.swiftUIColor)
                                .frame(width: 56, height: 42)
                                .border(Color.gray, width: 1)
                            Text("Color|Solid")
                                .font(.system(size: 10))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            rgbField("Red:", text: $model.redText)
                            rgbField("Green:", text: $model.greenText)
                            rgbField("Blue:", text: $model.blueText)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Hue: \(Int(round(model.hue * 239)))")
                                .font(.system(size: 10.5).monospacedDigit())
                            Text("Sat: \(Int(round(model.saturation * 240)))")
                                .font(.system(size: 10.5).monospacedDigit())
                            Text("Lum: \(Int(round(model.luminance * 240)))")
                                .font(.system(size: 10.5).monospacedDigit())
                        }
                        .foregroundColor(.secondary)
                    }

                    Button("Add to Custom Colors") {
                        appState.addCustomColor(model.currentRGBA)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            HStack {
                Spacer()
                Button("OK") {
                    appState.selectPaletteColor(model.currentRGBA)
                    appState.showColorEditor = false
                }
                .keyboardShortcut(.defaultAction)
                .frame(width: 74)

                Button("Cancel") {
                    appState.showColorEditor = false
                }
                .keyboardShortcut(.cancelAction)
                .frame(width: 74)
            }
        }
        .padding(14)
        .frame(width: 465)
        .preferredColorScheme(.light)
    }

    private func rgbField(_ label: String, text: Binding<String>) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10.5))
                .frame(width: 38, alignment: .trailing)
            TextField("", text: text)
                .textFieldStyle(.roundedBorder)
                .frame(width: 46)
                .controlSize(.small)
                .onChange(of: text.wrappedValue) { _, _ in
                    model.syncHSLFromRGBText()
                }
        }
    }
}
