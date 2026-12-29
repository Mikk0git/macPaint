import SwiftUI

enum ResizeUnit: String, CaseIterable {
    case percentage = "Percentage"
    case pixels = "Pixels"
}

@MainActor
final class ResizeSkewModel: ObservableObject {
    let originalWidth: Int
    let originalHeight: Int

    @Published var unit: ResizeUnit = .percentage
    @Published var horizontalText: String = "100"
    @Published var verticalText: String = "100"
    @Published var maintainAspectRatio: Bool = true
    @Published var skewHorizontalText: String = "0"
    @Published var skewVerticalText: String = "0"

    private var isUpdating = false

    init(width: Int, height: Int) {
        self.originalWidth = max(1, width)
        self.originalHeight = max(1, height)
    }

    func switchUnit(to newUnit: ResizeUnit) {
        guard newUnit != unit else { return }
        let (targetW, targetH) = computedTargetSize()
        unit = newUnit
        isUpdating = true
        switch newUnit {
        case .percentage:
            let pctW = max(1, Int(round(Double(targetW) / Double(originalWidth) * 100.0)))
            let pctH = max(1, Int(round(Double(targetH) / Double(originalHeight) * 100.0)))
            horizontalText = "\(pctW)"
            verticalText = "\(pctH)"
        case .pixels:
            horizontalText = "\(targetW)"
            verticalText = "\(targetH)"
        }
        isUpdating = false
    }

    func onHorizontalChanged(_ newValue: String) {
        guard !isUpdating, maintainAspectRatio, let hVal = Double(newValue), hVal > 0 else { return }
        isUpdating = true
        switch unit {
        case .percentage:
            verticalText = "\(Int(round(hVal)))"
        case .pixels:
            let ratio = Double(originalHeight) / Double(originalWidth)
            verticalText = "\(max(1, Int(round(hVal * ratio))))"
        }
        isUpdating = false
    }

    func onVerticalChanged(_ newValue: String) {
        guard !isUpdating, maintainAspectRatio, let vVal = Double(newValue), vVal > 0 else { return }
        isUpdating = true
        switch unit {
        case .percentage:
            horizontalText = "\(Int(round(vVal)))"
        case .pixels:
            let ratio = Double(originalWidth) / Double(originalHeight)
            horizontalText = "\(max(1, Int(round(vVal * ratio))))"
        }
        isUpdating = false
    }

    func computedTargetSize() -> (Int, Int) {
        let hNum = Double(horizontalText) ?? (unit == .percentage ? 100 : Double(originalWidth))
        let vNum = Double(verticalText) ?? (unit == .percentage ? 100 : Double(originalHeight))
        switch unit {
        case .percentage:
            let w = max(1, min(8192, Int(round(Double(originalWidth) * hNum / 100.0))))
            let h = max(1, min(8192, Int(round(Double(originalHeight) * vNum / 100.0))))
            return (w, h)
        case .pixels:
            let w = max(1, min(8192, Int(round(hNum))))
            let h = max(1, min(8192, Int(round(vNum))))
            return (w, h)
        }
    }

    var skewHorizontalDegrees: Double {
        max(-89, min(89, Double(skewHorizontalText) ?? 0))
    }

    var skewVerticalDegrees: Double {
        max(-89, min(89, Double(skewVerticalText) ?? 0))
    }
}

struct ResizeSkewSheet: View {
    @Bindable var appState: AppState
    @StateObject private var model: ResizeSkewModel

    init(appState: AppState) {
        self.appState = appState
        let w = appState.floatingSelection?.intRect.w ?? appState.canvasWidth
        let h = appState.floatingSelection?.intRect.h ?? appState.canvasHeight
        _model = StateObject(wrappedValue: ResizeSkewModel(width: w, height: h))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Resize and Skew")
                .font(.system(size: 13, weight: .semibold))

            // Resize group
            GroupBox(label: Text("Resize").font(.system(size: 11.5, weight: .medium))) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 16) {
                        Text("By:")
                            .font(.system(size: 11.5))
                        Picker("", selection: Binding(
                            get: { model.unit },
                            set: { model.switchUnit(to: $0) }
                        )) {
                            Text("Percentage").tag(ResizeUnit.percentage)
                            Text("Pixels").tag(ResizeUnit.pixels)
                        }
                        .pickerStyle(.radioGroup)
                        .horizontalRadioGroupLayout()
                        .labelsHidden()
                    }

                    HStack(spacing: 12) {
                        Text("Horizontal:")
                            .font(.system(size: 11.5))
                            .frame(width: 72, alignment: .leading)
                        TextField("", text: $model.horizontalText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                            .onChange(of: model.horizontalText) { _, val in
                                model.onHorizontalChanged(val)
                            }
                    }

                    HStack(spacing: 12) {
                        Text("Vertical:")
                            .font(.system(size: 11.5))
                            .frame(width: 72, alignment: .leading)
                        TextField("", text: $model.verticalText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                            .onChange(of: model.verticalText) { _, val in
                                model.onVerticalChanged(val)
                            }
                    }

                    Toggle("Maintain aspect ratio", isOn: $model.maintainAspectRatio)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 11.5))
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Skew group
            GroupBox(label: Text("Skew (Degrees)").font(.system(size: 11.5, weight: .medium))) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Text("Horizontal:")
                            .font(.system(size: 11.5))
                            .frame(width: 72, alignment: .leading)
                        TextField("", text: $model.skewHorizontalText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                    }

                    HStack(spacing: 12) {
                        Text("Vertical:")
                            .font(.system(size: 11.5))
                            .frame(width: 72, alignment: .leading)
                        TextField("", text: $model.skewVerticalText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack {
                Spacer()
                Button("OK") {
                    let (newW, newH) = model.computedTargetSize()
                    appState.applyResizeAndSkew(
                        newWidth: newW,
                        newHeight: newH,
                        skewHorizontal: model.skewHorizontalDegrees,
                        skewVertical: model.skewVerticalDegrees
                    )
                    appState.showResizeSkewSheet = false
                }
                .keyboardShortcut(.defaultAction)
                .frame(width: 74)

                Button("Cancel") {
                    appState.showResizeSkewSheet = false
                }
                .keyboardShortcut(.cancelAction)
                .frame(width: 74)
            }
        }
        .padding(16)
        .frame(width: 310)
        .preferredColorScheme(.light)
    }
}
