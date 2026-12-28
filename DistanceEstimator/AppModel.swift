import Combine
import DistanceGeometry
import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var unit: LengthUnit = .metric
    @Published var heightText: String = ""
    @Published var topY: CGFloat = 0.28
    @Published var bottomY: CGFloat = 0.72
    @Published var zoom = ViewZoom.identity
    @Published var estimate = DistanceEstimate(status: .missingHeight, message: "Enter the object's real height.")
    @Published var sheet: Sheet?
    @Published var measurements: [MeasurementRecord] = []
    @Published var calibrations: [CalibrationRecord] = []
    @Published var log: [LogRecord] = []
    @Published var account: Account?
    @Published var syncMessage: String = ""
    @Published var updateMessage: String = ""

    let camera = CameraSession()
    let motion = MotionService()
    let store = LocalStore()
    let sync = SyncClient()
    let updater = AppUpdateClient()

    enum Sheet: String, Identifiable {
        case height, calibration, calculator, settings, history
        var id: String { rawValue }
    }

    var heightMeters: Double? {
        let trimmed = heightText.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(trimmed), value > 0 else { return nil }
        return Units.meters(from: value, unit: unit)
    }

    var activeIntrinsics: CameraIntrinsics {
        if let saved = calibrations.last(where: { $0.deleted != true }) {
            return saved.intrinsics
        }
        return camera.intrinsics
    }

    init() {
        load()
        camera.onFrame = { [weak self] in
            Task { @MainActor in self?.refreshEstimate() }
        }
        motion.start()
        camera.start()
    }

    func load() {
        let snapshot = store.load()
        unit = snapshot.unit
        heightText = snapshot.heightText
        measurements = snapshot.measurements
        calibrations = snapshot.calibrations
        log = snapshot.log
        account = snapshot.account
    }

    func persist() {
        store.save(
            StoreSnapshot(
                unit: unit,
                heightText: heightText,
                measurements: measurements,
                calibrations: calibrations,
                log: log,
                account: account
            )
        )
    }

    func setUnit(_ next: LengthUnit) {
        if let meters = heightMeters {
            unit = next
            let displayed = Units.display(meters, unit: next)
            heightText = String(format: next == .metric ? "%.2f" : "%.2f", displayed)
        } else {
            unit = next
        }
        persist()
        refreshEstimate()
        Task { await pushIfSignedIn() }
    }

    func cycleZoom(viewWidth: Double, viewHeight: Double) {
        let next: Double
        if zoom.scale < 1.5 {
            next = 2
        } else if zoom.scale < 3 {
            next = 4
        } else {
            next = 1
        }
        if next <= 1.001 {
            zoom = .identity
        } else {
            zoom = zoom.scaled(
                by: next / zoom.scale,
                aroundX: viewWidth / 2,
                aroundY: viewHeight / 2,
                viewWidth: viewWidth,
                viewHeight: viewHeight
            )
        }
        refreshEstimate()
    }

    func markerPixels() -> (top: Pixel, bottom: Pixel)? {
        let size = camera.viewSize
        let buffer = camera.bufferSize
        guard
            let top = PreviewMapping.markerPixel(
                contentYFraction: Double(topY),
                zoom: zoom,
                viewWidth: size.width,
                viewHeight: size.height,
                bufferWidth: buffer.width,
                bufferHeight: buffer.height
            ),
            let bottom = PreviewMapping.markerPixel(
                contentYFraction: Double(bottomY),
                zoom: zoom,
                viewWidth: size.width,
                viewHeight: size.height,
                bufferWidth: buffer.width,
                bufferHeight: buffer.height
            )
        else { return nil }
        return (top, bottom)
    }

    func refreshEstimate() {
        let size = camera.viewSize
        guard size.width > 1, size.height > 1 else { return }
        guard let marks = markerPixels() else { return }
        let top = marks.top
        let bottom = marks.bottom
        estimate = DistanceEstimator.estimate(
            heightMeters: heightMeters,
            top: top,
            bottom: bottom,
            intrinsics: activeIntrinsics,
            attitude: motion.attitude
        )
    }

    func saveMeasurement() {
        guard estimate.isPrecise, let distance = estimate.distanceMeters, let height = heightMeters else { return }
        let record = MeasurementRecord(
            id: UUID().uuidString,
            updatedAt: isoNow(),
            heightMeters: height,
            distanceMeters: distance,
            uncertaintyMeters: estimate.uncertaintyMeters ?? 0,
            unit: unit.rawValue,
            intrinsicsSource: activeIntrinsics.source.rawValue
        )
        measurements.insert(record, at: 0)
        appendLog("Saved a measurement of \(Units.formatDistance(distance, unit: unit)).")
        persist()
        Task { await pushIfSignedIn() }
    }

    func saveCalibration(knownDistanceMeters: Double) {
        let buffer = camera.bufferSize
        guard let height = heightMeters, let marks = markerPixels() else { return }
        let top = marks.top
        let bottom = marks.bottom
        let sample = CalibrationSample(
            knownHeightMeters: height,
            knownDistanceMeters: knownDistanceMeters,
            top: top,
            bottom: bottom,
            attitude: motion.attitude,
            width: buffer.width,
            height: buffer.height,
            cx: camera.intrinsics.isUsable ? camera.intrinsics.cx : buffer.width / 2,
            cy: camera.intrinsics.isUsable ? camera.intrinsics.cy : buffer.height / 2
        )
        guard let solved = CalibrationSolver.solve(sample) else {
            appendLog("Calibration failed. Check the taped distance and the markers.")
            persist()
            return
        }
        let record = CalibrationRecord(id: UUID().uuidString, updatedAt: isoNow(), intrinsics: solved)
        calibrations.append(record)
        appendLog("Saved a camera calibration with fy \(Int(solved.fy)).")
        persist()
        refreshEstimate()
        Task { await pushIfSignedIn() }
    }

    func appendLog(_ message: String) {
        log.insert(LogRecord(id: UUID().uuidString, updatedAt: isoNow(), message: message), at: 0)
        if log.count > 200 { log = Array(log.prefix(200)) }
    }

    func pushIfSignedIn() async {
        guard let token = account?.token else { return }
        do {
            try await sync.push(token: token, records: store.syncRecords(from: store.load()))
            syncMessage = "Synced."
        } catch {
            syncMessage = error.localizedDescription
            appendLog("Sync failed: \(error.localizedDescription)")
            persist()
        }
    }

    func pullIfSignedIn() async {
        guard let token = account?.token else { return }
        do {
            let remote = try await sync.pull(token: token)
            store.merge(remote)
            load()
            syncMessage = "Synced."
        } catch {
            syncMessage = error.localizedDescription
        }
    }
}

func isoNow() -> String {
    ISO8601DateFormatter().string(from: Date())
}
