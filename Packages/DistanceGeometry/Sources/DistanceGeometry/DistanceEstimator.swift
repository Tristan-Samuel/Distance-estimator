import Foundation

public enum EstimateStatus: String, Equatable, Sendable {
    case ok
    case uncalibrated
    case missingHeight
    case markersTooClose
    case geometryInvalid
}

public struct DistanceEstimate: Equatable, Sendable {
    public var status: EstimateStatus
    public var distanceMeters: Double?
    public var uncertaintyMeters: Double?
    public var thetaTopRadians: Double?
    public var thetaBottomRadians: Double?
    public var message: String

    public init(
        status: EstimateStatus,
        distanceMeters: Double? = nil,
        uncertaintyMeters: Double? = nil,
        thetaTopRadians: Double? = nil,
        thetaBottomRadians: Double? = nil,
        message: String
    ) {
        self.status = status
        self.distanceMeters = distanceMeters
        self.uncertaintyMeters = uncertaintyMeters
        self.thetaTopRadians = thetaTopRadians
        self.thetaBottomRadians = thetaBottomRadians
        self.message = message
    }

    public var isPrecise: Bool { status == .ok && distanceMeters != nil }
}

public enum DistanceEstimator {
    /// Rear camera: x right, y down, z forward → device: x right, y up, z toward the user.
    public static func cameraRay(pixel: Pixel, intrinsics: CameraIntrinsics) -> Vec3 {
        Vec3(
            (pixel.x - intrinsics.cx) / intrinsics.fx,
            (pixel.y - intrinsics.cy) / intrinsics.fy,
            1
        )
    }

    public static func cameraToDevice(_ ray: Vec3) -> Vec3 {
        Vec3(ray.x, -ray.y, -ray.z)
    }

    /// Elevation above the horizon. Positive is up.
    public static func elevationRadians(
        pixel: Pixel,
        intrinsics: CameraIntrinsics,
        attitude: DeviceAttitude
    ) -> Double? {
        guard intrinsics.isUsable else { return nil }
        let device = cameraToDevice(cameraRay(pixel: pixel, intrinsics: intrinsics))
        guard let direction = device.normalized() else { return nil }
        let up = Vec3(-attitude.gravityX, -attitude.gravityY, -attitude.gravityZ)
        guard let upUnit = up.normalized() else { return nil }
        return asin(Clamp.unit(Vec3.dot(direction, upUnit)))
    }

    /// Distance to an upright object: `D = H / (tan θ_top − tan θ_bottom)`.
    public static func distanceMeters(heightMeters: Double, thetaTop: Double, thetaBottom: Double) -> Double? {
        let delta = tan(thetaTop) - tan(thetaBottom)
        guard heightMeters > 0, delta.isFinite, abs(delta) > 1e-6 else { return nil }
        let distance = heightMeters / delta
        guard distance.isFinite, distance > 0 else { return nil }
        return distance
    }

    public static func estimate(
        heightMeters: Double?,
        top: Pixel,
        bottom: Pixel,
        intrinsics: CameraIntrinsics,
        attitude: DeviceAttitude,
        heightUncertaintyMeters: Double = 0.01,
        pixelUncertainty: Double = 2,
        focalUncertaintyFraction: Double = 0.01,
        gravityUncertainty: Double = 0.01
    ) -> DistanceEstimate {
        guard let heightMeters, heightMeters > 0 else {
            return DistanceEstimate(status: .missingHeight, message: "Enter the object's real height.")
        }
        guard intrinsics.isUsable else {
            return DistanceEstimate(
                status: .uncalibrated,
                message: "No calibrated focal length. Run calibration or wait for camera intrinsics."
            )
        }
        guard abs(top.y - bottom.y) >= 4 else {
            return DistanceEstimate(status: .markersTooClose, message: "Move the markers farther apart.")
        }
        guard
            let thetaA = elevationRadians(pixel: top, intrinsics: intrinsics, attitude: attitude),
            let thetaB = elevationRadians(pixel: bottom, intrinsics: intrinsics, attitude: attitude)
        else {
            return DistanceEstimate(status: .geometryInvalid, message: "Could not read the camera pose.")
        }
        let thetaTop = max(thetaA, thetaB)
        let thetaBottom = min(thetaA, thetaB)
        guard let distance = distanceMeters(heightMeters: heightMeters, thetaTop: thetaTop, thetaBottom: thetaBottom)
        else {
            return DistanceEstimate(status: .geometryInvalid, message: "Those marks do not span a usable angle.")
        }
        let uncertainty = uncertaintyMeters(
            heightMeters: heightMeters,
            top: top,
            bottom: bottom,
            intrinsics: intrinsics,
            attitude: attitude,
            distance: distance,
            heightUncertaintyMeters: heightUncertaintyMeters,
            pixelUncertainty: pixelUncertainty,
            focalUncertaintyFraction: focalUncertaintyFraction,
            gravityUncertainty: gravityUncertainty
        )
        return DistanceEstimate(
            status: .ok,
            distanceMeters: distance,
            uncertaintyMeters: uncertainty,
            thetaTopRadians: thetaTop,
            thetaBottomRadians: thetaBottom,
            message: "Live estimate"
        )
    }

    public static func uncertaintyMeters(
        heightMeters: Double,
        top: Pixel,
        bottom: Pixel,
        intrinsics: CameraIntrinsics,
        attitude: DeviceAttitude,
        distance: Double,
        heightUncertaintyMeters: Double,
        pixelUncertainty: Double,
        focalUncertaintyFraction: Double,
        gravityUncertainty: Double
    ) -> Double {
        func sample(_ mutate: (inout Pixel, inout Pixel, inout CameraIntrinsics, inout DeviceAttitude, inout Double) -> Void) -> Double? {
            var t = top
            var b = bottom
            var k = intrinsics
            var a = attitude
            var h = heightMeters
            mutate(&t, &b, &k, &a, &h)
            guard
                let thetaA = elevationRadians(pixel: t, intrinsics: k, attitude: a),
                let thetaB = elevationRadians(pixel: b, intrinsics: k, attitude: a)
            else { return nil }
            return distanceMeters(heightMeters: h, thetaTop: max(thetaA, thetaB), thetaBottom: min(thetaA, thetaB))
        }

        var variance = 0.0
        let heightHigh = sample { _, _, _, _, h in h += heightUncertaintyMeters }
        let heightLow = sample { _, _, _, _, h in h -= heightUncertaintyMeters }
        if let heightHigh, let heightLow {
            variance += pow((heightHigh - heightLow) / 2, 2)
        }
        if let up = sample({ t, b, _, _, _ in t.y -= pixelUncertainty; b.y += pixelUncertainty }),
           let down = sample({ t, b, _, _, _ in t.y += pixelUncertainty; b.y -= pixelUncertainty })
        {
            variance += pow((up - down) / 2, 2)
        }
        var fat = intrinsics
        fat.fx *= 1 + focalUncertaintyFraction
        fat.fy *= 1 + focalUncertaintyFraction
        var thin = intrinsics
        thin.fx *= 1 - focalUncertaintyFraction
        thin.fy *= 1 - focalUncertaintyFraction
        if let a = sample({ _, _, k, _, _ in k = fat }), let b = sample({ _, _, k, _, _ in k = thin }) {
            variance += pow((a - b) / 2, 2)
        }
        var tilted = attitude
        tilted.gravityY += gravityUncertainty
        var other = attitude
        other.gravityY -= gravityUncertainty
        if let a = sample({ _, _, _, att, _ in att = tilted }), let b = sample({ _, _, _, att, _ in att = other }) {
            variance += pow((a - b) / 2, 2)
        }
        let sigma = variance.squareRoot()
        return sigma.isFinite ? max(sigma, distance * 0.005) : distance * 0.05
    }
}
