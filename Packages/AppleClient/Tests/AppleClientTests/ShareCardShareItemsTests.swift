import Algorithms
import UIKit
import XCTest
@testable import AppleClient

final class ShareCardShareItemsTests: XCTestCase {
    @MainActor
    func testFactorySharesExactlyOneImageItemWithoutFileURLOrProvider() throws {
        let items = ShareCardActivityItemFactory.activityItems(pngData: try samplePNG())
        XCTAssertEqual(items.count, ShareCardSharePayloadPolicy.canonicalActivityItemCount)
        XCTAssertEqual(items.count, 1)
        XCTAssertFalse(items.contains { $0 is URL })
        XCTAssertFalse(items.contains { $0 is NSItemProvider })
        XCTAssertFalse(items.contains { $0 is UIImage })
        XCTAssertTrue(items.first is ShareCardImageActivityItem)

        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        for activityType in probedActivityTypes {
            let snapshot = ShareCardActivityItemFactory.snapshot(
                items: items,
                resolvingWith: controller,
                activityType: activityType
            )
            XCTAssertEqual(snapshot.activityItemCount, 1, String(describing: activityType))
            XCTAssertEqual(snapshot.resolvedUIImageCount, 1, String(describing: activityType))
            XCTAssertEqual(snapshot.resolvedImageFileURLCount, 0, String(describing: activityType))
            XCTAssertEqual(snapshot.resolvedOtherImageItemCount, 0, String(describing: activityType))
            XCTAssertTrue(
                ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(snapshot),
                String(describing: activityType)
            )
            XCTAssertFalse(
                ShareCardSharePayloadPolicy.duplicatesImageShareItems(
                    activityItemCount: snapshot.activityItemCount,
                    uiImageItemCount: snapshot.resolvedUIImageCount,
                    imageFileURLItemCount: snapshot.resolvedImageFileURLCount,
                    itemProviderCount: snapshot.resolvedOtherImageItemCount
                ),
                String(describing: activityType)
            )
        }
    }

    @MainActor
    func testShareSheetAndAnchorEntriesUseTheSameSingleItemFactory() throws {
        let png = try samplePNG()
        let controller = ShareCardActivityItemFactory.makeController(pngData: png) { _ in }
        let items = ShareCardActivityItemFactory.activityItems(pngData: png)
        XCTAssertEqual(items.count, 1)

        let wechat = UIActivity.ActivityType(rawValue: "com.tencent.xin.sharetimeline")
        let snapshot = ShareCardActivityItemFactory.snapshot(
            items: items,
            resolvingWith: controller,
            activityType: wechat
        )
        XCTAssertEqual(snapshot.activityItemCount, 1)
        XCTAssertEqual(snapshot.resolvedUIImageCount, 1)
        XCTAssertEqual(snapshot.resolvedImageFileURLCount, 0)
        XCTAssertTrue(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(snapshot))

        let source = try String(contentsOf: exportServiceSourceURL(), encoding: .utf8)
        XCTAssertTrue(source.contains("struct ShareSheetView"))
        XCTAssertTrue(source.contains("struct ShareAnchorButton"))
        XCTAssertFalse(source.contains("activityItems: [image, provider]"))
        XCTAssertFalse(source.contains("activityItems: [image]"))
        XCTAssertFalse(source.contains("NSItemProvider()"))
        XCTAssertEqual(source.components(separatedBy: "ShareCardActivityItemFactory.makeController").count - 1, 2)
        XCTAssertEqual(source.components(separatedBy: "UIActivityViewController(activityItems:").count - 1, 1)
        XCTAssertTrue(source.contains("activityItems: items"))
    }

    @MainActor
    func testInvalidPNGProducesNoShareItems() {
        XCTAssertTrue(ShareCardActivityItemFactory.activityItems(pngData: Data()).isEmpty)
        XCTAssertTrue(ShareCardActivityItemFactory.activityItems(pngData: Data([0x00, 0x01, 0x02])).isEmpty)
    }

    @MainActor
    func testLinkMetadataKeepsAClearPreviewImage() throws {
        let png = try samplePNG()
        let item = try XCTUnwrap(ShareCardImageActivityItem(pngData: png, title: "打卡图"))
        let controller = UIActivityViewController(
            activityItems: ShareCardActivityItemFactory.activityItems(pngData: png),
            applicationActivities: nil
        )
        let metadata = try XCTUnwrap(item.activityViewControllerLinkMetadata(controller))
        XCTAssertEqual(metadata.title, "打卡图")
        XCTAssertNotNil(metadata.imageProvider)
        XCTAssertTrue(item.activityViewControllerPlaceholderItem(controller) is UIImage)
        let resolved = try XCTUnwrap(
            item.activityViewController(controller, itemForActivityType: .saveToCameraRoll) as? UIImage
        )
        let cgImage = try XCTUnwrap(resolved.cgImage)
        XCTAssertGreaterThan(cgImage.width, 0)
        XCTAssertGreaterThan(cgImage.height, 0)
        XCTAssertEqual(item.activityViewController(controller, dataTypeIdentifierForActivityType: nil), "public.png")
    }

    private var probedActivityTypes: [UIActivity.ActivityType?] {
        [
            nil,
            .saveToCameraRoll,
            .airDrop,
            .copyToPasteboard,
            .message,
            .mail,
            UIActivity.ActivityType(rawValue: "com.tencent.xin.sharetimeline"),
            UIActivity.ActivityType(rawValue: "com.apple.mobilenotes.SharingExtension")
        ]
    }

    private func samplePNG() throws -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        let image = renderer.image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return try XCTUnwrap(image.pngData())
    }

    private func exportServiceSourceURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Features/ShareCard/ShareCardExportService.swift")
    }
}
