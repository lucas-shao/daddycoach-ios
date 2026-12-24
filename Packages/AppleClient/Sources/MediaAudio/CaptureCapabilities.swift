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
}

public struct CameraPreviewHost: UIViewRepresentable {
    public init() {}
    public func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        return view
    }
    public func updateUIView(_ uiView: UIView, context: Context) {}
}
