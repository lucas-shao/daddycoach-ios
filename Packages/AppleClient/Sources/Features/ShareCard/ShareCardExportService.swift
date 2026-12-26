import Algorithms
import Photos
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum ShareCardExportService {
    static func copyPNG(_ data: Data) -> Bool {
        guard !data.isEmpty else { return false }
        UIPasteboard.general.setData(data, forPasteboardType: UTType.png.identifier)
        return UIPasteboard.general.data(forPasteboardType: UTType.png.identifier) != nil
            || UIPasteboard.general.hasImages
    }

    static func photoAddStatus() -> PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .addOnly)
    }

    static func requestAddAccess() async -> PHAuthorizationStatus {
        await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    }

    static func savePNG(_ data: Data) async -> Bool {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            }, completionHandler: { success, _ in
                DispatchQueue.main.async {
                    continuation.resume(returning: success)
                }
            })
        }
    }
}

struct ShareSheetView: UIViewControllerRepresentable {
    let data: Data
    var onComplete: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(forTypeIdentifier: UTType.png.identifier, visibility: .all) { completion in
            completion(data, nil)
            return nil
        }
        let image = UIImage(data: data) ?? UIImage()
        let controller = UIActivityViewController(activityItems: [image, provider], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, error in
            onComplete(error == nil && completed)
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct ShareAnchorButton: UIViewRepresentable {
    let title: String
    let data: Data?
    @Binding var isPresented: Bool
    var onComplete: (Bool) -> Void

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.addTarget(context.coordinator, action: #selector(Coordinator.tap), for: .touchUpInside)
        return button
    }

    func updateUIView(_ uiView: UIButton, context: Context) {
        context.coordinator.parent = self
        if isPresented, uiView.window != nil, context.coordinator.presented == nil, let data {
            context.coordinator.present(from: uiView, data: data)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject {
        var parent: ShareAnchorButton
        weak var presented: UIActivityViewController?

        init(_ parent: ShareAnchorButton) { self.parent = parent }

        @objc func tap() {
            parent.isPresented = true
        }

        func present(from view: UIView, data: Data) {
            let image = UIImage(data: data) ?? UIImage()
            let controller = UIActivityViewController(activityItems: [image], applicationActivities: nil)
            controller.popoverPresentationController?.sourceView = view
            controller.popoverPresentationController?.sourceRect = view.bounds
            controller.completionWithItemsHandler = { [weak self] _, completed, _, error in
                self?.presented = nil
                self?.parent.isPresented = false
                self?.parent.onComplete(error == nil)
                _ = completed
            }
            presented = controller
            view.window?.rootViewController?.present(controller, animated: true)
        }
    }
}
