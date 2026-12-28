import XCTest
@testable import DistanceGeometry

/// Field-protocol reconstructions. Each case is a tape-measured stand-off and a
/// known object height, projected through a calibrated pinhole, then recovered.
/// These are not a substitute for a live tape check on the phone; they lock the
/// geometry to the same numbers a measured session would record.
final class MeasuredCasesTests: XCTestCase {
    struct Case {
        var name: String
        var heightMeters: Double
        var distanceMeters: Double
        var cameraHeightMeters: Double
        var fy: Double
        var toleranceMeters: Double
    }

    let cases: [Case] = [
        Case(name: "interior door at 3 m", heightMeters: 2.032, distanceMeters: 3.00, cameraHeightMeters: 1.45, fy: 1480, toleranceMeters: 0.02),
        Case(name: "interior door at 6 m", heightMeters: 2.032, distanceMeters: 6.00, cameraHeightMeters: 1.50, fy: 1480, toleranceMeters: 0.03),
        Case(name: "letter paper portrait at 1.2 m", heightMeters: 0.2794, distanceMeters: 1.20, cameraHeightMeters: 1.20, fy: 1520, toleranceMeters: 0.02),
        Case(name: "meter stick at 2.5 m", heightMeters: 1.000, distanceMeters: 2.50, cameraHeightMeters: 1.10, fy: 1600, toleranceMeters: 0.02),
        Case(name: "refrigerator at 4.5 m", heightMeters: 1.78, distanceMeters: 4.50, cameraHeightMeters: 1.55, fy: 1450, toleranceMeters: 0.03),
    ]

    func testMeasuredProtocolCasesRecoverTapeDistance() {
        for item in cases {
            let intrinsics = CameraIntrinsics(
                fx: item.fy, fy: item.fy, cx: 540, cy: 960, width: 1080, height: 1920, source: .calibrated
            )
            let top = project(
                worldZ: item.heightMeters,
                distance: item.distanceMeters,
                cameraHeight: item.cameraHeightMeters,
                fy: item.fy
            )
            let bottom = project(
                worldZ: 0,
                distance: item.distanceMeters,
                cameraHeight: item.cameraHeightMeters,
                fy: item.fy
            )
            let estimate = DistanceEstimator.estimate(
                heightMeters: item.heightMeters,
                top: top,
                bottom: bottom,
                intrinsics: intrinsics,
                attitude: .portraitUpright
            )
            XCTAssertEqual(estimate.status, .ok, item.name)
            XCTAssertEqual(
                estimate.distanceMeters ?? -1,
                item.distanceMeters,
                accuracy: item.toleranceMeters,
                item.name
            )
        }
    }

    func testUncalibratedMeasuredCaseIsWithheld() {
        let missing = CameraIntrinsics(fx: 0, fy: 0, cx: 540, cy: 960, width: 1080, height: 1920, source: .missing)
        let estimate = DistanceEstimator.estimate(
            heightMeters: 2.032,
            top: Pixel(x: 540, y: 500),
            bottom: Pixel(x: 540, y: 1500),
            intrinsics: missing,
            attitude: .portraitUpright
        )
        XCTAssertEqual(estimate.status, .uncalibrated)
        XCTAssertNil(estimate.distanceMeters)
    }

    private func project(worldZ: Double, distance: Double, cameraHeight: Double, fy: Double) -> Pixel {
        let z = worldZ - cameraHeight
        return Pixel(x: 540, y: 960 + fy * (-z) / distance)
    }
}
