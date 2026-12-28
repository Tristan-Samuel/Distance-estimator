import Foundation

public struct CalibrationSample: Equatable, Sendable {
    public var knownHeightMeters: Double
    public var knownDistanceMeters: Double
    public var top: Pixel
    public var bottom: Pixel
    public var attitude: DeviceAttitude
    public var width: Double
    public var height: Double
    public var cx: Double
    public var cy: Double

    public init(
        knownHeightMeters: Double,
        knownDistanceMeters: Double,
        top: Pixel,
        bottom: Pixel,
        attitude: DeviceAttitude,
        width: Double,
        height: Double,
        cx: Double,
        cy: Double
    ) {
        self.knownHeightMeters = knownHeightMeters
        self.knownDistanceMeters = knownDistanceMeters
        self.top = top
        self.bottom = bottom
        self.attitude = attitude
        self.width = width
        self.height = height
        self.cx = cx
        self.cy = cy
    }
}

public enum CalibrationSolver {
    /// Search a shared focal length that recovers the taped distance.
    public static func solve(_ sample: CalibrationSample) -> CameraIntrinsics? {
        guard
            sample.knownHeightMeters > 0,
            sample.knownDistanceMeters > 0,
            sample.width > 1,
            sample.height > 1
        else { return nil }

        var low = 200.0
        var high = 8000.0
        var best: (focal: Double, error: Double)?

        for _ in 0..<48 {
            let mid = (low + high) / 2
            let error = signedError(focal: mid, sample: sample)
            guard let error else { return nil }
            if best == nil || abs(error) < abs(best!.error) {
                best = (mid, error)
            }
            // A longer focal length shrinks the angular span, which increases estimated distance.
            if error < 0 {
                low = mid
            } else {
                high = mid
            }
        }

        guard let best, abs(best.error) / sample.knownDistanceMeters < 0.02 else { return nil }
        return CameraIntrinsics(
            fx: best.focal,
            fy: best.focal,
            cx: sample.cx,
            cy: sample.cy,
            width: sample.width,
            height: sample.height,
            source: .calibrated
        )
    }

    private static func signedError(focal: Double, sample: CalibrationSample) -> Double? {
        let intrinsics = CameraIntrinsics(
            fx: focal,
            fy: focal,
            cx: sample.cx,
            cy: sample.cy,
            width: sample.width,
            height: sample.height,
            source: .calibrated
        )
        let estimate = DistanceEstimator.estimate(
            heightMeters: sample.knownHeightMeters,
            top: sample.top,
            bottom: sample.bottom,
            intrinsics: intrinsics,
            attitude: sample.attitude
        )
        guard let distance = estimate.distanceMeters else { return nil }
        return distance - sample.knownDistanceMeters
    }
}
