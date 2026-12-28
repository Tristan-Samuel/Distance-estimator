import DistanceGeometry
import SwiftUI

struct HeightSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField(model.unit == .metric ? "Height in meters" : "Height in feet", text: $model.heightText)
                    .keyboardType(.decimalPad)
                Text("Use a known upright height: a door, a person, a marked pole.")
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Object height")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        model.persist()
                        model.refreshEstimate()
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct CalibrationSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var distanceText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Known setup") {
                    Text("Stand at a taped distance from an upright object of known height. Keep the markers on its top and bottom, then save.")
                    TextField(model.unit == .metric ? "Taped distance (m)" : "Taped distance (ft)", text: $distanceText)
                        .keyboardType(.decimalPad)
                }
                Section("Current camera") {
                    LabeledContent("Source", value: model.camera.intrinsics.source.rawValue)
                    if model.camera.intrinsics.isUsable {
                        LabeledContent("fy", value: String(format: "%.0f px", model.camera.intrinsics.fy))
                    } else {
                        Text("This device has not delivered an intrinsic matrix yet.")
                    }
                }
            }
            .navigationTitle("Calibration")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let raw = Double(distanceText.replacingOccurrences(of: ",", with: ".")) ?? 0
                        model.saveCalibration(knownDistanceMeters: Units.meters(from: raw, unit: model.unit))
                        dismiss()
                    }
                    .disabled((Double(distanceText.replacingOccurrences(of: ",", with: ".")) ?? 0) <= 0 || model.heightMeters == nil)
                }
            }
        }
    }
}

struct CalculatorSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var height = ""
    @State private var imageHeight = ""
    @State private var focal = ""
    @State private var topAngle = ""
    @State private var bottomAngle = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Similar triangles") {
                    Text("D = f × H / h. Focal length and image height must use the same unit.")
                    TextField("Object height", text: $height).keyboardType(.decimalPad)
                    TextField("Image height", text: $imageHeight).keyboardType(.decimalPad)
                    TextField("Focal length", text: $focal).keyboardType(.decimalPad)
                    if let result = similarResult {
                        Text("\(Units.formatDistance(result.distance, unit: model.unit))  \(Units.formatUncertainty(result.uncertainty, unit: model.unit))")
                    }
                }
                Section("Elevation angles") {
                    Text("D = H / (tan θ top − tan θ bottom)")
                    TextField("Top angle (°)", text: $topAngle).keyboardType(.numbersAndPunctuation)
                    TextField("Bottom angle (°)", text: $bottomAngle).keyboardType(.numbersAndPunctuation)
                    if let distance = elevationDistance {
                        Text(Units.formatDistance(distance, unit: model.unit))
                    }
                }
            }
            .navigationTitle("Calculator")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var similarResult: SimilarTrianglesResult? {
        guard
            let h = Double(height),
            let image = Double(imageHeight),
            let f = Double(focal)
        else { return nil }
        let meters = Units.meters(from: h, unit: model.unit)
        guard let result = SimilarTriangles.distance(
            SimilarTrianglesInput(objectHeightMeters: meters, imageHeight: image, focalLength: f)
        ) else { return nil }
        return result
    }

    private var elevationDistance: Double? {
        guard
            let h = Double(height),
            let top = Double(topAngle),
            let bottom = Double(bottomAngle)
        else { return nil }
        return SimilarTriangles.distanceFromElevations(
            heightMeters: Units.meters(from: h, unit: model.unit),
            topDegrees: top,
            bottomDegrees: bottom
        )
    }
}

struct SettingsSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    if let account = model.account {
                        Text(account.email)
                        Button("Sync now") {
                            Task {
                                await model.pushIfSignedIn()
                                await model.pullIfSignedIn()
                            }
                        }
                        Button("Sign out", role: .destructive) {
                            model.account = nil
                            model.persist()
                        }
                    } else {
                        Button("Sign in with tssamuel.com") {
                            Task {
                                do {
                                    model.account = try await model.sync.signIn()
                                    model.persist()
                                    await model.pushIfSignedIn()
                                    await model.pullIfSignedIn()
                                } catch {
                                    model.syncMessage = error.localizedDescription
                                }
                            }
                        }
                    }
                    if !model.syncMessage.isEmpty {
                        Text(model.syncMessage).foregroundStyle(.secondary)
                    }
                }
                Section("Units") {
                    Picker("Units", selection: Binding(
                        get: { model.unit },
                        set: { model.setUnit($0) }
                    )) {
                        Text("Metric").tag(LengthUnit.metric)
                        Text("Imperial").tag(LengthUnit.imperial)
                    }
                    .pickerStyle(.segmented)
                }
                Section("History") {
                    Button("Saved measurements") { model.sheet = .history }
                }
                Section("Update") {
                    Button("Update now") {
                        Task { await runUpdate() }
                    }
                    if !model.updateMessage.isEmpty {
                        Text(model.updateMessage).foregroundStyle(.secondary)
                    }
                    Text("If iOS asks to find devices on the local network, allow it, then tap Update now again.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Limits") {
                    Text("Estimates assume an upright object, a calibrated or device-reported focal length, and a still pose. They are not a substitute for a tape measure.")
                    Text("See LIMITATIONS.md in the project for the full list.")
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func runUpdate() async {
        let started = await model.updater.askForUpdate()
        model.updateMessage = started.message
        guard !started.base.isEmpty else { return }
        for _ in 0..<40 {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if let status = await model.updater.readStatus(base: started.base),
               model.updater.statusIsCurrent(status, startedAt: started.at)
            {
                model.updateMessage = model.updater.message(for: status)
                if status.action == "installed" || status.action == "failed" { break }
            }
        }
    }
}

struct HistorySheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(model.measurements) { item in
                VStack(alignment: .leading) {
                    Text(Units.formatDistance(item.distanceMeters, unit: model.unit))
                    Text("\(Units.formatUncertainty(item.uncertaintyMeters, unit: model.unit)) · \(item.intrinsicsSource)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Measurements")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
