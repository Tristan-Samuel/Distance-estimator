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
    @State private var pinchStart: ViewZoom?
    @State private var panStart: ViewZoom?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                CameraPreview(session: model.camera.session) { size in
                    model.camera.viewSize = size
                    model.refreshEstimate()
                }
                .scaleEffect(CGFloat(model.zoom.scale), anchor: .center)
                .offset(x: model.zoom.offsetX, y: model.zoom.offsetY)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()

                Color.clear
                    .contentShape(Rectangle())
                    .gesture(panGesture(in: geo.size))

                MarkerOverlay()

                VStack {
                    topBar(in: geo.size)
                    Spacer()
                        .allowsHitTesting(false)
                    readout
                    bottomBar
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .simultaneousGesture(magnifyGesture(in: geo.size))
            .onAppear { model.camera.viewSize = geo.size }
        }
        .background(Color.black)
        .statusBarHidden(true)
    }

    private func magnifyGesture(in size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                if pinchStart == nil { pinchStart = model.zoom }
                let start = pinchStart ?? .identity
                model.zoom = start.scaled(
                    by: Double(value.magnification),
                    aroundX: Double(value.startLocation.x),
                    aroundY: Double(value.startLocation.y),
                    viewWidth: size.width,
                    viewHeight: size.height
                )
                model.refreshEstimate()
            }
            .onEnded { _ in
                pinchStart = nil
            }
    }

    private func panGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard pinchStart == nil, model.zoom.scale > 1.01 else { return }
                if panStart == nil { panStart = model.zoom }
                let start = panStart ?? model.zoom
                model.zoom = ViewZoom(
                    scale: start.scale,
                    offsetX: start.offsetX + Double(value.translation.width),
                    offsetY: start.offsetY + Double(value.translation.height)
                ).clamped(viewWidth: size.width, viewHeight: size.height)
                model.refreshEstimate()
            }
            .onEnded { _ in
                panStart = nil
            }
    }

    private func topBar(in size: CGSize) -> some View {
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
            Button(model.zoom.label) {
                model.cycleZoom(viewWidth: size.width, viewHeight: size.height)
            }
            .font(.headline)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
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
        let displayed = model.zoom.viewPoint(
            contentX: size.width / 2,
            contentY: y.wrappedValue * size.height,
            viewWidth: size.width,
            viewHeight: size.height
        )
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
        .position(x: size.width / 2, y: displayed.y)
        .highPriorityGesture(
            DragGesture(coordinateSpace: .named("markers"))
                .onChanged { value in
                    let content = model.zoom.contentPoint(
                        viewX: value.location.x,
                        viewY: value.location.y,
                        viewWidth: size.width,
                        viewHeight: size.height
                    )
                    y.wrappedValue = min(1, max(0, content.y / size.height))
                    model.refreshEstimate()
                }
        )
    }
}
