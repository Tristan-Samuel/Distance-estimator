import Foundation

public struct SimilarTrianglesInput: Equatable, Sendable {
    public var objectHeightMeters: Double
    public var imageHeight: Double
    public var focalLength: Double
    public var heightUncertaintyMeters: Double
    public var imageUncertainty: Double
    public var focalUncertainty: Double

    public init(
        objectHeightMeters: Double,
        imageHeight: Double,
        focalLength: Double,
        heightUncertaintyMeters: Double = 0,
        imageUncertainty: Double = 0,
        focalUncertainty: Double = 0
    ) {
        self.objectHeightMeters = objectHeightMeters
        self.imageHeight = imageHeight
        self.focalLength = focalLength
        self.heightUncertaintyMeters = heightUncertaintyMeters
        self.imageUncertainty = imageUncertainty
        self.focalUncertainty = focalUncertainty
    }
}

public struct SimilarTrianglesResult: Equatable, Sendable {
    public var distance: Double
    public var uncertainty: Double
}

public enum SimilarTriangles {
    /// `D = f × H / h`. `f` and `h` must use the same unit (pixels, millimetres, or points).
    public static func distance(_ input: SimilarTrianglesInput) -> SimilarTrianglesResult? {
        guard input.objectHeightMeters > 0, input.imageHeight > 0, input.focalLength > 0 else { return nil }
        let distance = input.focalLength * input.objectHeightMeters / input.imageHeight
        guard distance.isFinite, distance > 0 else { return nil }
        let dH = input.focalLength / input.imageHeight * input.heightUncertaintyMeters
        let dh = input.focalLength * input.objectHeightMeters / (input.imageHeight * input.imageHeight) * input.imageUncertainty
        let df = input.objectHeightMeters / input.imageHeight * input.focalUncertainty
        let uncertainty = (dH * dH + dh * dh + df * df).squareRoot()
        return SimilarTrianglesResult(distance: distance, uncertainty: uncertainty)
    }

    /// Same upright-object formula as the camera path, from two elevation angles in degrees.
    public static func distanceFromElevations(
        heightMeters: Double,
        topDegrees: Double,
        bottomDegrees: Double
    ) -> Double? {
        DistanceEstimator.distanceMeters(
            heightMeters: heightMeters,
            thetaTop: topDegrees * .pi / 180,
            thetaBottom: bottomDegrees * .pi / 180
        )
    }
}
