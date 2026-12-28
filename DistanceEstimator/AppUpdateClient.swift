import Foundation

struct UpdateStatus: Equatable {
    var action: String
    var reason: String
    var at: String
}

final class AppUpdateClient {
    static let hosts = ["http://tristan-pi.local:8766", "http://Tristan-Pi.local:8766"]
    private let unreachable = "The home server did not answer. Connect to the home Wi-Fi and try again."

    func askForUpdate() async -> (base: String, at: String, message: String) {
        var last = unreachable
        for base in Self.hosts {
            guard let url = URL(string: "\(base)/update") else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 4
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                    last = "The home server refused the update."
                    continue
                }
                let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                return (
                    base,
                    json?["at"] as? String ?? "",
                    "Installing. Keep the phone unlocked. Distance closes when the new version is ready."
                )
            } catch {
                continue
            }
        }
        return ("", "", last)
    }

    func readStatus(base: String) async -> UpdateStatus? {
        guard let url = URL(string: "\(base)/status") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 4
        guard
            let (data, response) = try? await URLSession.shared.data(for: request),
            (response as? HTTPURLResponse)?.statusCode == 200,
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let action = json["action"] as? String
        else { return nil }
        return UpdateStatus(
            action: action,
            reason: json["reason"] as? String ?? "",
            at: json["at"] as? String ?? ""
        )
    }

    func message(for status: UpdateStatus) -> String {
        if status.action == "installed" { return "Installed. Reopen Distance if it closed." }
        if status.action == "installing" {
            return "Installing. Keep the phone unlocked. Distance closes when the new version is ready."
        }
        if status.action == "failed" { return status.reason.isEmpty ? "The install failed." : status.reason }
        if status.action == "wait" { return status.reason.isEmpty ? "Waiting for the phone." : status.reason }
        if status.action == "requested" { return "The Pi has the request. Waiting for the install." }
        return status.reason
    }

    func statusIsCurrent(_ status: UpdateStatus, startedAt: String) -> Bool {
        startedAt.isEmpty || status.at >= startedAt
    }
}
