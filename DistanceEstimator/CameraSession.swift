import AVFoundation
import DistanceGeometry
import Foundation
import UIKit

final class CameraSession: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published var intrinsics = CameraIntrinsics(
        fx: 0, fy: 0, cx: 0, cy: 0, width: 0, height: 0, source: .missing
    )
    @Published var bufferSize = CGSize(width: 1080, height: 1920)
    @Published var viewSize = CGSize(width: 390, height: 844)
    @Published var authorization: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @Published var errorMessage: String?

    let session = AVCaptureSession()
    var onFrame: (() -> Void)?

    private let sessionQueue = DispatchQueue(label: "distance.camera")
    private let videoOutput = AVCaptureVideoDataOutput()
    private var configured = false

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.authorization = granted ? .authorized : .denied
                    if granted { self?.configureAndRun() }
                }
            }
        default:
            authorization = AVCaptureDevice.authorizationStatus(for: .video)
            errorMessage = "Camera access is off. Enable it in Settings."
        }
    }

    private func configureAndRun() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if !self.configured {
                self.configure()
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    private func configure() {
        session.beginConfiguration()
        session.sessionPreset = .hd1920x1080
        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else {
            DispatchQueue.main.async { self.errorMessage = "The rear camera is not available." }
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput.setSampleBufferDelegate(self, queue: sessionQueue)
        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
        }
        if let connection = videoOutput.connection(with: .video) {
            if connection.isVideoOrientationSupported {
                connection.videoOrientation = .portrait
            }
            if connection.isVideoStabilizationSupported {
                connection.preferredVideoStabilizationMode = .off
            }
            if connection.isCameraIntrinsicMatrixDeliverySupported {
                connection.isCameraIntrinsicMatrixDeliveryEnabled = true
            }
        }
        session.commitConfiguration()
        configured = true
        DispatchQueue.main.async { self.authorization = .authorized }
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let width = Double(CVPixelBufferGetWidth(pixelBuffer))
        let height = Double(CVPixelBufferGetHeight(pixelBuffer))
        var next = CameraIntrinsics(fx: 0, fy: 0, cx: 0, cy: 0, width: width, height: height, source: .missing)
        if let attachment = CMGetAttachment(
            sampleBuffer,
            key: kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix,
            attachmentModeOut: nil
        ) {
            var matrix = matrix_identity_float3x3
            let data = (attachment as? Data) ?? ((attachment as? NSData) as Data?)
            if let data, data.count >= MemoryLayout<matrix_float3x3>.size {
                _ = data.withUnsafeBytes { raw in
                    memcpy(&matrix, raw.baseAddress, MemoryLayout<matrix_float3x3>.size)
                }
                let values = [
                    Double(matrix.columns.0.x), Double(matrix.columns.0.y), Double(matrix.columns.0.z),
                    Double(matrix.columns.1.x), Double(matrix.columns.1.y), Double(matrix.columns.1.z),
                    Double(matrix.columns.2.x), Double(matrix.columns.2.y), Double(matrix.columns.2.z),
                ]
                // Intrinsics are delivered for the active format, not a guessed field of view.
                let format = (session.inputs.first as? AVCaptureDeviceInput)?.device.activeFormat
                let dims = format.map { CMVideoFormatDescriptionGetDimensions($0.formatDescription) }
                var referenceWidth = Double(dims?.width ?? Int32(width))
                var referenceHeight = Double(dims?.height ?? Int32(height))
                if (width > height) != (referenceWidth > referenceHeight) {
                    swap(&referenceWidth, &referenceHeight)
                }
                if let parsed = CameraIntrinsics.fromColumnMajor(
                    values,
                    width: width,
                    height: height,
                    referenceWidth: referenceWidth,
                    referenceHeight: referenceHeight,
                    source: .device
                ) {
                    next = parsed
                }
            }
        }
        DispatchQueue.main.async {
            self.bufferSize = CGSize(width: width, height: height)
            self.intrinsics = next
            self.onFrame?()
        }
    }
}
