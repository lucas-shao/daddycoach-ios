import Algorithms
import AVFoundation
import Foundation
import PhotosUI
import SwiftUI
import UIKit

public enum CapturePermission: String, Sendable {
    case notDetermined, authorized, denied, unavailable
}

public protocol CameraCapturing: AnyObject {
    func currentPermission() -> CapturePermission
    func requestPermission() async -> CapturePermission
}

public protocol PhotoPicking: AnyObject {
    func loadImageData(from item: PhotosPickerItem) async throws -> Data
}

public protocol SelectionCropping: Sendable {
    func evaluate(displayPoints: [Point2D], photoRect: Rect2D) -> SelectionEvaluation
    func cropRect(normalizedPoints: [Point2D], imageWidth: Double, imageHeight: Double) -> Rect2D
}

public final class SystemCameraCapture: CameraCapturing {
    public init() {}

    public func currentPermission() -> CapturePermission {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .authorized
        case .denied, .restricted: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .unavailable
        }
    }

    public func requestPermission() async -> CapturePermission {
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        return granted ? .authorized : .denied
    }
}

public final class SystemPhotoPicker: PhotoPicking {
    public init() {}
    public func loadImageData(from item: PhotosPickerItem) async throws -> Data {
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw CaptureError.loadFailed
        }
        return data
    }
}

public struct CoreSelectionCropper: SelectionCropping {
    public init() {}
    public func evaluate(displayPoints: [Point2D], photoRect: Rect2D) -> SelectionEvaluation {
        SelectionPolicy.evaluate(displayPoints: displayPoints, photoRect: photoRect)
    }
    public func cropRect(normalizedPoints: [Point2D], imageWidth: Double, imageHeight: Double) -> Rect2D {
        SelectionPolicy.cropRect(normalizedPoints: normalizedPoints, imageWidth: imageWidth, imageHeight: imageHeight)
    }
}

public enum CaptureError: Error {
    case loadFailed
    case cameraUnavailable
}

public final class CameraSessionController: NSObject, AVCapturePhotoCaptureDelegate {
    public let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "dc.camera.session")
    private var continuation: CheckedContinuation<Data, Error>?

    public override init() {
        super.init()
    }

    public func configure() throws {
        session.beginConfiguration()
        session.sessionPreset = .photo
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                ?? AVCaptureDevice.default(for: .video)
        else {
            session.commitConfiguration()
            throw CaptureError.cameraUnavailable
        }
        let input = try AVCaptureDeviceInput(device: device)
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
    }

    public func start() {
        queue.async { [weak self] in
            guard let self, !self.session.isRunning else { return }
            self.session.startRunning()
        }
    }

    public func stop() {
        queue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
    }

    public func capturePhoto() async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let settings = AVCapturePhotoSettings()
            output.capturePhoto(with: settings, delegate: self)
        }
    }

    public func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error {
            continuation?.resume(throwing: error)
            continuation = nil
            return
        }
        guard let data = photo.fileDataRepresentation() else {
            continuation?.resume(throwing: CaptureError.loadFailed)
            continuation = nil
            return
        }
        continuation?.resume(returning: data)
        continuation = nil
    }
}

public struct CameraPreviewHost: UIViewRepresentable {
    public var session: AVCaptureSession?

    public init(session: AVCaptureSession? = nil) {
        self.session = session
    }

    public func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = session
        return view
    }

    public func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.previewLayer.session = session
        if let connection = uiView.previewLayer.connection, connection.isVideoOrientationSupported {
            connection.videoOrientation = currentOrientation()
        }
    }

    private func currentOrientation() -> AVCaptureVideoOrientation {
        switch UIDevice.current.orientation {
        case .landscapeLeft: return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .portrait
        }
    }

    public final class PreviewView: UIView {
        public override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        public var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
