import Foundation

public struct Vec3: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    public var length: Double { (x * x + y * y + z * z).squareRoot() }

    public func normalized() -> Vec3? {
        let n = length
        guard n > 1e-12 else { return nil }
        return Vec3(x / n, y / n, z / n)
    }

    public static func dot(_ a: Vec3, _ b: Vec3) -> Double {
        a.x * b.x + a.y * b.y + a.z * b.z
    }
}

public struct Pixel: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

enum Clamp {
    static func unit(_ value: Double) -> Double {
        min(1, max(-1, value))
    }
}
