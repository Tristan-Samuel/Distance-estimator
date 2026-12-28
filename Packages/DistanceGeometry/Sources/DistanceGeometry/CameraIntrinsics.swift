import Foundation

public enum IntrinsicsSource: String, Equatable, Sendable, Codable {
    /// Runtime `kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix` from AVFoundation.
    case device
    /// Solved in calibration mode from a known height and a taped distance.
    case calibrated
    /// No usable focal length. Estimates that need a camera must stay hidden.
    case missing
}

public struct CameraIntrinsics: Equatable, Sendable, Codable {
    public var fx: Double
    public var fy: Double
    public var cx: Double
    public var cy: Double
    public var width: Double
    public var height: Double
    public var source: IntrinsicsSource

    public init(
        fx: Double,
        fy: Double,
        cx: Double,
        cy: Double,
        width: Double,
        height: Double,
        source: IntrinsicsSource
    ) {
        self.fx = fx
        self.fy = fy
        self.cx = cx
        self.cy = cy
        self.width = width
        self.height = height
        self.source = source
    }

    public var isUsable: Bool {
        source != .missing && fx > 1 && fy > 1 && width > 1 && height > 1
    }

    /// Column-major 3×3 camera matrix from AVFoundation, scaled to the delivered buffer.
    public static func fromColumnMajor(
        _ matrix: [Double],
        width: Double,
        height: Double,
        referenceWidth: Double,
        referenceHeight: Double,
        source: IntrinsicsSource = .device
    ) -> CameraIntrinsics? {
        guard matrix.count >= 9, width > 1, height > 1, referenceWidth > 1, referenceHeight > 1 else {
            return nil
        }
        let sx = width / referenceWidth
        let sy = height / referenceHeight
        let fx = matrix[0] * sx
        let fy = matrix[4] * sy
        let cx = matrix[6] * sx
        let cy = matrix[7] * sy
        let intrinsics = CameraIntrinsics(
            fx: fx, fy: fy, cx: cx, cy: cy, width: width, height: height, source: source
        )
        return intrinsics.isUsable ? intrinsics : nil
    }
}

public struct DeviceAttitude: Equatable, Sendable {
    /// Core Motion gravity in the device frame, in g. Points toward the earth.
    public var gravityX: Double
    public var gravityY: Double
    public var gravityZ: Double

    public init(gravityX: Double, gravityY: Double, gravityZ: Double) {
        self.gravityX = gravityX
        self.gravityY = gravityY
        self.gravityZ = gravityZ
    }

    public static let portraitUpright = DeviceAttitude(gravityX: 0, gravityY: -1, gravityZ: 0)
}
