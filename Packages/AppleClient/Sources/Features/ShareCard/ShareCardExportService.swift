import Algorithms
import LinkPresentation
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

/// 所有打卡图系统分享入口共用：`activityItems` 严格只有 1 个图片源。
enum ShareCardActivityItemFactory {
    static let previewTitle = "打卡图"

    static func activityItems(pngData: Data, title: String = previewTitle) -> [Any] {
        guard let item = ShareCardImageActivityItem(pngData: pngData, title: title) else {
            return []
        }
        return [item]
    }

    static func makeController(
        pngData: Data,
        title: String = previewTitle,
        onComplete: @escaping (Bool) -> Void
    ) -> UIActivityViewController {
        let items = activityItems(pngData: pngData, title: title)
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, error in
            onComplete(error == nil && completed && !items.isEmpty)
        }
        return controller
    }

    static func snapshot(
        items: [Any],
        resolvingWith controller: UIActivityViewController,
        activityType: UIActivity.ActivityType?
    ) -> ShareCardSharePayloadSnapshot {
        var uiImageCount = 0
        var fileURLCount = 0
        var otherImageCount = 0
        for item in items {
            classify(
                resolvedItem(item, controller: controller, activityType: activityType),
                uiImageCount: &uiImageCount,
                fileURLCount: &fileURLCount,
                otherImageCount: &otherImageCount
            )
        }
        return ShareCardSharePayloadSnapshot(
            activityItemCount: items.count,
            resolvedUIImageCount: uiImageCount,
            resolvedImageFileURLCount: fileURLCount,
            resolvedOtherImageItemCount: otherImageCount
        )
    }

    private static func resolvedItem(
        _ item: Any,
        controller: UIActivityViewController,
        activityType: UIActivity.ActivityType?
    ) -> Any {
        guard let source = item as? UIActivityItemSource else { return item }
        if let resolved = source.activityViewController(controller, itemForActivityType: activityType) {
            return resolved
        }
        return source.activityViewControllerPlaceholderItem(controller)
    }

    private static func classify(
        _ item: Any,
        uiImageCount: inout Int,
        fileURLCount: inout Int,
        otherImageCount: inout Int
    ) {
        if item is UIImage {
            uiImageCount += 1
            return
        }
        if let url = item as? URL, url.isFileURL {
            fileURLCount += 1
            return
        }
        if item is Data || item is NSItemProvider {
            otherImageCount += 1
        }
    }
}

final class ShareCardImageActivityItem: NSObject, UIActivityItemSource {
    let pngData: Data
    let image: UIImage
    let title: String

    init?(pngData: Data, title: String) {
        guard !pngData.isEmpty, let image = UIImage(data: pngData) else { return nil }
        self.pngData = pngData
        self.image = image
        self.title = title
        super.init()
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        image
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        itemForActivityType activityType: UIActivity.ActivityType?
    ) -> Any? {
        image
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        subjectForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        title
    }

    func activityViewController(
        _ activityViewController: UIActivityViewController,
        dataTypeIdentifierForActivityType activityType: UIActivity.ActivityType?
    ) -> String {
        UTType.png.identifier
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.imageProvider = NSItemProvider(object: image)
        metadata.iconProvider = NSItemProvider(object: image)
        return metadata
    }
}

struct ShareSheetView: UIViewControllerRepresentable {
    let data: Data
    var onComplete: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        ShareCardActivityItemFactory.makeController(pngData: data, onComplete: onComplete)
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
            let controller = ShareCardActivityItemFactory.makeController(pngData: data) { [weak self] success in
                self?.presented = nil
                self?.parent.isPresented = false
                self?.parent.onComplete(success)
            }
            controller.popoverPresentationController?.sourceView = view
            controller.popoverPresentationController?.sourceRect = view.bounds
            presented = controller
            view.window?.rootViewController?.present(controller, animated: true)
        }
    }
}
