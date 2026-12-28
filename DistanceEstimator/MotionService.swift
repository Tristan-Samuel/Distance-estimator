import CoreMotion
import DistanceGeometry
import Foundation

final class MotionService: ObservableObject {
    @Published var attitude = DeviceAttitude.portraitUpright
    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] motion, _ in
            guard let gravity = motion?.gravity else { return }
            self?.attitude = DeviceAttitude(gravityX: gravity.x, gravityY: gravity.y, gravityZ: gravity.z)
        }
    }
}
