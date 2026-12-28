import DistanceGeometry
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        MeasureView()
            .sheet(item: $model.sheet) { sheet in
                switch sheet {
                case .height:
                    HeightSheet()
                case .calibration:
                    CalibrationSheet()
                case .calculator:
                    CalculatorSheet()
                case .settings:
                    SettingsSheet()
                case .history:
                    HistorySheet()
                }
            }
            .onAppear {
                model.camera.start()
                model.motion.start()
                Task { await model.pullIfSignedIn() }
            }
    }
}

struct MeasureView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        GeometryReader { geo in
            ZStack {
                CameraPreview(session: model.camera.session) { size in
                    model.camera.viewSize = size
                    model.refreshEstimate()
                }
                .ignoresSafeArea()

                MarkerOverlay()

                VStack {
                    topBar
                    Spacer()
                    readout
                    bottomBar
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .onAppear { model.camera.viewSize = geo.size }
        }
        .background(Color.black)
        .statusBarHidden(true)
    }

    private var topBar: some View {
        HStack {
            Button {
                model.sheet = .height
            } label: {
                Text(model.heightMeters == nil ? "Set height" : "\(model.heightText) \(model.unit.heightSuffix)")
                    .font(.headline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            Spacer()
            Button(model.unit == .metric ? "m" : "ft") {
                model.setUnit(model.unit == .metric ? .imperial : .metric)
            }
            .font(.headline)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
        }
        .padding(.top, 12)
        .foregroundStyle(.white)
    }

    private var readout: some View {
        VStack(spacing: 6) {
            if model.estimate.isPrecise, let distance = model.estimate.distanceMeters {
                Text(Units.formatDistance(distance, unit: model.unit))
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                if let uncertainty = model.estimate.uncertaintyMeters {
                    Text(Units.formatUncertainty(uncertainty, unit: model.unit))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }
                Text(sourceLabel)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
            } else {
                Text(model.estimate.message)
                    .font(.headline)
                    .multilineTextAlignment(.center)
            }
            if let error = model.camera.errorMessage {
                Text(error).font(.caption).foregroundStyle(.yellow)
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var sourceLabel: String {
        switch model.activeIntrinsics.source {
        case .device: return "Using camera intrinsics"
        case .calibrated: return "Using saved calibration"
        case .missing: return "Uncalibrated"
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            barButton("Calibrate") { model.sheet = .calibration }
            barButton("Save") { model.saveMeasurement() }
                .disabled(!model.estimate.isPrecise)
            barButton("Calc") { model.sheet = .calculator }
            barButton("More") { model.sheet = .settings }
        }
        .padding(.top, 10)
    }

    private func barButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .foregroundStyle(.white)
    }
}

struct MarkerOverlay: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        GeometryReader { geo in
            marker(y: $model.topY, label: "Top", size: geo.size)
            marker(y: $model.bottomY, label: "Bottom", size: geo.size)
        }
        .coordinateSpace(name: "markers")
        .allowsHitTesting(true)
    }

    private func marker(y: Binding<CGFloat>, label: String, size: CGSize) -> some View {
        let position = y.wrappedValue * size.height
        return ZStack {
            Rectangle()
                .fill(Color.yellow)
                .frame(height: 2)
            HStack {
                Text(label)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.yellow, in: Capsule())
                    .foregroundStyle(.black)
                Spacer()
                Circle()
                    .fill(Color.yellow)
                    .frame(width: 28, height: 28)
            }
            .padding(.horizontal, 16)
        }
        .frame(width: size.width, height: 44)
        .contentShape(Rectangle())
        .position(x: size.width / 2, y: position)
        .gesture(
            DragGesture(coordinateSpace: .named("markers"))
                .onChanged { value in
                    y.wrappedValue = min(0.96, max(0.04, value.location.y / size.height))
                    model.refreshEstimate()
                }
        )
    }
}
