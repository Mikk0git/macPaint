import SwiftUI

enum ImageUnits: String, CaseIterable {
    case inches = "Inches"
    case centimeters = "Centimeters"
    case pixels = "Pixels"
}

@MainActor
final class PropertiesModel: ObservableObject {
    @Published var units: ImageUnits = .pixels
    @Published var widthText: String
    @Published var heightText: String
    @Published var blackAndWhite: Bool
    let dpi: Double = 96.0

    init(width: Int, height: Int, blackAndWhite: Bool) {
        self.widthText = "\(width)"
        self.heightText = "\(height)"
        self.blackAndWhite = blackAndWhite
    }

    func switchUnits(to newUnits: ImageUnits) {
        guard newUnits != units else { return }
        let (pxW, pxH) = pixelDimensions()
        units = newUnits
        switch newUnits {
        case .pixels:
            widthText = "\(pxW)"
            heightText = "\(pxH)"
        case .inches:
            widthText = String(format: "%.2f", Double(pxW) / dpi)
            heightText = String(format: "%.2f", Double(pxH) / dpi)
        case .centimeters:
            widthText = String(format: "%.2f", Double(pxW) / dpi * 2.54)
            heightText = String(format: "%.2f", Double(pxH) / dpi * 2.54)
        }
    }

    func pixelDimensions() -> (Int, Int) {
        let wVal = Double(widthText) ?? 1152
        let hVal = Double(heightText) ?? 648
        switch units {
        case .pixels:
            return (max(1, min(8192, Int(round(wVal)))), max(1, min(8192, Int(round(hVal)))))
        case .inches:
            return (max(1, min(8192, Int(round(wVal * dpi)))), max(1, min(8192, Int(round(hVal * dpi)))))
        case .centimeters:
            return (max(1, min(8192, Int(round(wVal / 2.54 * dpi)))), max(1, min(8192, Int(round(hVal / 2.54 * dpi)))))
        }
    }

    func resetToDefault() {
        units = .pixels
        widthText = "1152"
        heightText = "648"
    }
}

struct PropertiesSheet: View {
    @Bindable var appState: AppState
    @StateObject private var model: PropertiesModel

    init(appState: AppState) {
        self.appState = appState
        _model = StateObject(wrappedValue: PropertiesModel(
            width: appState.canvasWidth,
            height: appState.canvasHeight,
            blackAndWhite: appState.isBlackAndWhite
        ))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Image Properties")
                .font(.system(size: 13, weight: .semibold))

            GroupBox(label: Text("File Attributes").font(.system(size: 11.5, weight: .medium))) {
                VStack(alignment: .leading, spacing: 4) {
                    attributeRow("Last saved:", value: lastSavedString)
                    attributeRow("Size on disk:", value: fileSizeString)
                    attributeRow("Resolution:", value: "96 DPI")
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox(label: Text("Units").font(.system(size: 11.5, weight: .medium))) {
                Picker("", selection: Binding(
                    get: { model.units },
                    set: { model.switchUnits(to: $0) }
                )) {
                    ForEach(ImageUnits.allCases, id: \.self) { u in
                        Text(u.rawValue).tag(u)
                    }
                }
                .pickerStyle(.radioGroup)
                .horizontalRadioGroupLayout()
                .labelsHidden()
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox(label: Text("Colors").font(.system(size: 11.5, weight: .medium))) {
                Picker("", selection: $model.blackAndWhite) {
                    Text("Color").tag(false)
                    Text("Black and white").tag(true)
                }
                .pickerStyle(.radioGroup)
                .horizontalRadioGroupLayout()
                .labelsHidden()
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 12) {
                Text("Width:")
                    .font(.system(size: 11.5))
                TextField("", text: $model.widthText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 72)

                Text("Height:")
                    .font(.system(size: 11.5))
                TextField("", text: $model.heightText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 72)

                Spacer()
                Button("Default") {
                    model.resetToDefault()
                }
            }

            HStack {
                Spacer()
                Button("OK") {
                    let (w, h) = model.pixelDimensions()
                    appState.resizeCanvas(width: w, height: h)
                    if model.blackAndWhite && !appState.isBlackAndWhite {
                        appState.convertToBlackAndWhite()
                    } else if !model.blackAndWhite {
                        appState.isBlackAndWhite = false
                    }
                    appState.showPropertiesSheet = false
                }
                .keyboardShortcut(.defaultAction)
                .frame(width: 74)

                Button("Cancel") {
                    appState.showPropertiesSheet = false
                }
                .keyboardShortcut(.cancelAction)
                .frame(width: 74)
            }
        }
        .padding(16)
        .frame(width: 360)
        .preferredColorScheme(.light)
    }

    private func attributeRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .frame(width: 90, alignment: .leading)
            Text(value)
                .font(.system(size: 11))
        }
    }

    private var lastSavedString: String {
        guard let url = appState.currentFileURL,
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let date = attrs[.modificationDate] as? Date else {
            return "Not available"
        }
        return DateFormatter.localizedString(from: date, dateStyle: .short, timeStyle: .short)
    }

    private var fileSizeString: String {
        guard let url = appState.currentFileURL,
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else {
            return "Not available"
        }
        return ByteCountFormatter.string(fromByteCount: size.int64Value, countStyle: .file)
    }
}
