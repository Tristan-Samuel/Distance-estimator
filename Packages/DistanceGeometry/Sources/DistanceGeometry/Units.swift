import Foundation

public enum LengthUnit: String, Equatable, Sendable, Codable, CaseIterable {
    case metric
    case imperial

    public var heightSuffix: String { self == .metric ? "m" : "ft" }
    public var distanceSuffix: String { self == .metric ? "m" : "ft" }
}

public enum Units {
    public static let metersPerFoot = 0.3048

    public static func meters(from value: Double, unit: LengthUnit) -> Double {
        unit == .metric ? value : value * metersPerFoot
    }

    public static func display(_ meters: Double, unit: LengthUnit) -> Double {
        unit == .metric ? meters : meters / metersPerFoot
    }

    public static func formatDistance(_ meters: Double, unit: LengthUnit) -> String {
        let value = display(meters, unit: unit)
        if unit == .metric {
            if value >= 10 { return String(format: "%.1f m", value) }
            return String(format: "%.2f m", value)
        }
        if value >= 30 { return String(format: "%.1f ft", value) }
        return String(format: "%.2f ft", value)
    }

    public static func formatUncertainty(_ meters: Double, unit: LengthUnit) -> String {
        let value = display(meters, unit: unit)
        if unit == .metric {
            return String(format: "±%.2f m", value)
        }
        return String(format: "±%.2f ft", value)
    }
}
