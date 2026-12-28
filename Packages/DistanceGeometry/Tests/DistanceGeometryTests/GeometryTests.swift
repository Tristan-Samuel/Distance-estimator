import XCTest
@testable import DistanceGeometry

final class GeometryTests: XCTestCase {
    let intrinsics = CameraIntrinsics(
        fx: 1500, fy: 1500, cx: 540, cy: 960, width: 1080, height: 1920, source: .device
    )
    let attitude = DeviceAttitude.portraitUpright

    func testUprightFormulaMatchesDefinition() {
        let thetaTop = atan(1.6 / 4.0)
        let thetaBottom = atan(0.0 / 4.0)
        let distance = DistanceEstimator.distanceMeters(heightMeters: 1.6, thetaTop: thetaTop, thetaBottom: thetaBottom)
        XCTAssertEqual(distance ?? 0, 4.0, accuracy: 1e-9)
    }

    func testLevelCameraRoundTrip() {
        let height = 2.032
        let distance = 4.0
        let cameraHeight = 1.4
        let top = project(worldZ: height, distance: distance, cameraHeight: cameraHeight)
        let bottom = project(worldZ: 0, distance: distance, cameraHeight: cameraHeight)
        let estimate = DistanceEstimator.estimate(
            heightMeters: height,
            top: top,
            bottom: bottom,
            intrinsics: intrinsics,
            attitude: attitude
        )
        XCTAssertEqual(estimate.status, .ok)
        XCTAssertEqual(estimate.distanceMeters ?? 0, distance, accuracy: 1e-6)
        XCTAssertGreaterThan(estimate.uncertaintyMeters ?? 0, 0)
    }

    func testTiltedPhoneStillRecoversDistance() {
        // Pitch the phone up by 8 degrees. Gravity y stays negative, z picks up the tilt.
        let pitch = 8.0 * .pi / 180
        let tilted = DeviceAttitude(gravityX: 0, gravityY: -cos(pitch), gravityZ: sin(pitch))
        let height = 1.8
        let distance = 6.0
        let cameraHeight = 1.5
        let top = project(worldZ: height, distance: distance, cameraHeight: cameraHeight, pitch: pitch)
        let bottom = project(worldZ: 0, distance: distance, cameraHeight: cameraHeight, pitch: pitch)
        let estimate = DistanceEstimator.estimate(
            heightMeters: height,
            top: top,
            bottom: bottom,
            intrinsics: intrinsics,
            attitude: tilted
        )
        XCTAssertEqual(estimate.status, .ok)
        XCTAssertEqual(estimate.distanceMeters ?? 0, distance, accuracy: 1e-4)
    }

    func testMissingIntrinsicsAreNotPrecise() {
        let missing = CameraIntrinsics(fx: 0, fy: 0, cx: 0, cy: 0, width: 1080, height: 1920, source: .missing)
        let estimate = DistanceEstimator.estimate(
            heightMeters: 1.7,
            top: Pixel(x: 540, y: 400),
            bottom: Pixel(x: 540, y: 1400),
            intrinsics: missing,
            attitude: attitude
        )
        XCTAssertEqual(estimate.status, .uncalibrated)
        XCTAssertNil(estimate.distanceMeters)
        XCTAssertFalse(estimate.isPrecise)
    }

    func testSimilarTrianglesAndElevationAgreeWhenLevel() {
        let height = 1.0
        let distance = 5.0
        let top = project(worldZ: 1.5 + height / 2, distance: distance, cameraHeight: 1.5)
        let bottom = project(worldZ: 1.5 - height / 2, distance: distance, cameraHeight: 1.5)
        let imageHeight = abs(bottom.y - top.y)
        let similar = SimilarTriangles.distance(
            SimilarTrianglesInput(objectHeightMeters: height, imageHeight: imageHeight, focalLength: 1500)
        )
        XCTAssertEqual(similar?.distance ?? 0, distance, accuracy: 0.02)
        let fromAngles = SimilarTriangles.distanceFromElevations(
            heightMeters: height,
            topDegrees: atan((1.5 + height / 2 - 1.5) / distance) * 180 / .pi,
            bottomDegrees: atan((1.5 - height / 2 - 1.5) / distance) * 180 / .pi
        )
        XCTAssertEqual(fromAngles ?? 0, distance, accuracy: 1e-9)
    }

    func testCalibrationRecoversFocalLength() {
        let sample = CalibrationSample(
            knownHeightMeters: 2.0,
            knownDistanceMeters: 5.0,
            top: project(worldZ: 2.0, distance: 5.0, cameraHeight: 1.4),
            bottom: project(worldZ: 0.0, distance: 5.0, cameraHeight: 1.4),
            attitude: attitude,
            width: 1080,
            height: 1920,
            cx: 540,
            cy: 960
        )
        let solved = CalibrationSolver.solve(sample)
        XCTAssertEqual(solved?.fy ?? 0, 1500, accuracy: 8)
        XCTAssertEqual(solved?.source, .calibrated)
    }

    func testUnitsRoundTrip() {
        XCTAssertEqual(Units.meters(from: 6, unit: .imperial), 1.8288, accuracy: 1e-9)
        XCTAssertEqual(Units.display(1.8288, unit: .imperial), 6, accuracy: 1e-9)
        XCTAssertTrue(Units.formatDistance(4, unit: .metric).contains("m"))
        XCTAssertTrue(Units.formatDistance(4, unit: .imperial).contains("ft"))
    }

    func testViewZoomKeepsMarkerOnTheFullFrame() {
        let viewWidth = 390.0
        let viewHeight = 844.0
        let fraction = 0.28
        let full = PreviewMapping.markerPixel(
            contentYFraction: fraction,
            zoom: .identity,
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            bufferWidth: 1080,
            bufferHeight: 1920
        )
        let zoomed = ViewZoom.identity.scaled(
            by: 3,
            aroundX: 200,
            aroundY: 300,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let magnified = PreviewMapping.markerPixel(
            contentYFraction: fraction,
            zoom: zoomed,
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            bufferWidth: 1080,
            bufferHeight: 1920
        )
        XCTAssertEqual(magnified?.y ?? -1, full?.y ?? 0, accuracy: 1e-6)
        let panned = ViewZoom(scale: 3, offsetX: 80, offsetY: -40)
            .clamped(viewWidth: viewWidth, viewHeight: viewHeight)
        let shifted = PreviewMapping.markerPixel(
            contentYFraction: fraction,
            zoom: panned,
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            bufferWidth: 1080,
            bufferHeight: 1920
        )
        XCTAssertEqual(shifted?.y ?? -1, full?.y ?? 0, accuracy: 1e-6)
        XCTAssertNotEqual(shifted?.x ?? 0, full?.x ?? 0, accuracy: 0.5)
    }

    func testViewZoomHoldsThePointUnderTheFingers() {
        let viewWidth = 390.0
        let viewHeight = 844.0
        let start = ViewZoom(scale: 2, offsetX: 30, offsetY: -20)
            .clamped(viewWidth: viewWidth, viewHeight: viewHeight)
        let aroundX = 140.0
        let aroundY = 260.0
        let before = start.contentPoint(
            viewX: aroundX,
            viewY: aroundY,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let next = start.scaled(
            by: 1.8,
            aroundX: aroundX,
            aroundY: aroundY,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        let after = next.contentPoint(
            viewX: aroundX,
            viewY: aroundY,
            viewWidth: viewWidth,
            viewHeight: viewHeight
        )
        XCTAssertEqual(after.x, before.x, accuracy: 1e-6)
        XCTAssertEqual(after.y, before.y, accuracy: 1e-6)
        XCTAssertGreaterThan(next.scale, start.scale)
    }

    func testPreviewMappingCenter() {
        let pixel = PreviewMapping.bufferPixel(
            viewX: 195, viewY: 422, viewWidth: 390, viewHeight: 844,
            bufferWidth: 1080, bufferHeight: 1920
        )
        XCTAssertEqual(pixel?.x ?? 0, 540, accuracy: 1)
        XCTAssertEqual(pixel?.y ?? 0, 960, accuracy: 1)
    }

    /// Pinhole projection for a rear camera. Pitch is positive when the phone looks up.
    private func project(worldZ: Double, distance: Double, cameraHeight: Double, pitch: Double = 0) -> Pixel {
        let x = 0.0
        let y = distance
        let z = worldZ - cameraHeight
        // Camera looks along +Y when pitch is 0. Positive pitch rotates the look vector toward +Z.
        let yCamForward = y * cos(pitch) + z * sin(pitch)
        let zCamUp = -y * sin(pitch) + z * cos(pitch)
        let xCam = x
        let yCamDown = -zCamUp
        return Pixel(
            x: intrinsics.cx + intrinsics.fx * xCam / yCamForward,
            y: intrinsics.cy + intrinsics.fy * yCamDown / yCamForward
        )
    }
}
