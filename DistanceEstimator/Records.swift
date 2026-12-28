import DistanceGeometry
import Foundation

struct MeasurementRecord: Codable, Identifiable, Equatable {
    var id: String
    var updatedAt: String
    var heightMeters: Double
    var distanceMeters: Double
    var uncertaintyMeters: Double
    var unit: String
    var intrinsicsSource: String
    var deleted: Bool? = false
}

struct CalibrationRecord: Codable, Identifiable, Equatable {
    var id: String
    var updatedAt: String
    var fx: Double
    var fy: Double
    var cx: Double
    var cy: Double
    var width: Double
    var height: Double
    var source: String
    var deleted: Bool? = false

    init(id: String, updatedAt: String, intrinsics: CameraIntrinsics) {
        self.id = id
        self.updatedAt = updatedAt
        self.fx = intrinsics.fx
        self.fy = intrinsics.fy
        self.cx = intrinsics.cx
        self.cy = intrinsics.cy
        self.width = intrinsics.width
        self.height = intrinsics.height
        self.source = intrinsics.source.rawValue
    }

    var intrinsics: CameraIntrinsics {
        CameraIntrinsics(
            fx: fx, fy: fy, cx: cx, cy: cy, width: width, height: height,
            source: IntrinsicsSource(rawValue: source) ?? .calibrated
        )
    }
}

struct LogRecord: Codable, Identifiable, Equatable {
    var id: String
    var updatedAt: String
    var message: String
    var deleted: Bool? = false
}

struct SettingsRecord: Codable, Equatable {
    var id: String
    var updatedAt: String
    var unit: String
    var heightText: String
}

struct Account: Codable, Equatable {
    var token: String
    var email: String
    var name: String
}

struct StoreSnapshot: Codable {
    var unit: LengthUnit
    var heightText: String
    var measurements: [MeasurementRecord]
    var calibrations: [CalibrationRecord]
    var log: [LogRecord]
    var account: Account?
}
