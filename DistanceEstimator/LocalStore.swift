import DistanceGeometry
import Foundation

final class LocalStore {
    private let url: URL

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Distance", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("store.json")
    }

    func load() -> StoreSnapshot {
        guard let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(StoreSnapshot.self, from: data)
        else {
            return StoreSnapshot(
                unit: .metric, heightText: "", measurements: [], calibrations: [], log: [], account: nil
            )
        }
        return snapshot
    }

    func save(_ snapshot: StoreSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }
    }

    func syncRecords(from snapshot: StoreSnapshot) -> [[String: Any]] {
        var records: [[String: Any]] = []
        for item in snapshot.measurements {
            records.append(encode(table: "measurements", id: item.id, value: item))
        }
        for item in snapshot.calibrations {
            records.append(encode(table: "calibrations", id: item.id, value: item))
        }
        for item in snapshot.log {
            records.append(encode(table: "eventLog", id: item.id, value: item))
        }
        let settings = SettingsRecord(
            id: "app",
            updatedAt: isoNow(),
            unit: snapshot.unit.rawValue,
            heightText: snapshot.heightText
        )
        records.append(encode(table: "appSettings", id: "app", value: settings))
        return records
    }

    func merge(_ remote: [[String: Any]]) {
        var snapshot = load()
        for record in remote {
            guard let table = record["table"] as? String, let id = record["id"] as? String else { continue }
            let deleted = record["deleted"] as? Bool ?? false
            let data = record["data"] as? [String: Any]
            switch table {
            case "measurements":
                snapshot.measurements.removeAll { $0.id == id }
                if !deleted, let data, let item = decode(MeasurementRecord.self, data) {
                    snapshot.measurements.append(item)
                }
            case "calibrations":
                snapshot.calibrations.removeAll { $0.id == id }
                if !deleted, let data, let item = decode(CalibrationRecord.self, data) {
                    snapshot.calibrations.append(item)
                }
            case "eventLog":
                snapshot.log.removeAll { $0.id == id }
                if !deleted, let data, let item = decode(LogRecord.self, data) {
                    snapshot.log.append(item)
                }
            case "appSettings":
                if !deleted, let data, let item = decode(SettingsRecord.self, data) {
                    snapshot.unit = LengthUnit(rawValue: item.unit) ?? snapshot.unit
                    snapshot.heightText = item.heightText
                }
            default:
                break
            }
        }
        snapshot.measurements.sort { $0.updatedAt > $1.updatedAt }
        save(snapshot)
    }

    private func encode<T: Encodable>(table: String, id: String, value: T) -> [String: Any] {
        let data = (try? JSONEncoder().encode(value)).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
        return ["table": table, "id": id, "data": data]
    }

    private func decode<T: Decodable>(_ type: T.Type, _ data: [String: Any]) -> T? {
        guard let raw = try? JSONSerialization.data(withJSONObject: data) else { return nil }
        return try? JSONDecoder().decode(type, from: raw)
    }
}
