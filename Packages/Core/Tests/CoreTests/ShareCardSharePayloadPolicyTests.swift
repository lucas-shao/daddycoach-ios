import Algorithms
import XCTest

final class ShareCardSharePayloadPolicyTests: XCTestCase {
    func testCanonicalPayloadRequiresExactlyOneImageItem() {
        let canonicalImage = ShareCardSharePayloadSnapshot(
            activityItemCount: 1,
            resolvedUIImageCount: 1,
            resolvedImageFileURLCount: 0
        )
        XCTAssertEqual(ShareCardSharePayloadPolicy.canonicalActivityItemCount, 1)
        XCTAssertTrue(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(canonicalImage))

        let canonicalFile = ShareCardSharePayloadSnapshot(
            activityItemCount: 1,
            resolvedUIImageCount: 0,
            resolvedImageFileURLCount: 1
        )
        XCTAssertTrue(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(canonicalFile))
    }

    func testMixingUIImageAndFileURLOrDuplicateItemsIsRejected() {
        let mixed = ShareCardSharePayloadSnapshot(
            activityItemCount: 1,
            resolvedUIImageCount: 1,
            resolvedImageFileURLCount: 1
        )
        XCTAssertFalse(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(mixed))

        let twoItems = ShareCardSharePayloadSnapshot(
            activityItemCount: 2,
            resolvedUIImageCount: 2,
            resolvedImageFileURLCount: 0
        )
        XCTAssertFalse(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(twoItems))

        XCTAssertTrue(
            ShareCardSharePayloadPolicy.duplicatesImageShareItems(
                activityItemCount: 2,
                uiImageItemCount: 1,
                imageFileURLItemCount: 0,
                itemProviderCount: 1
            ),
            "UIImage + NSItemProvider is the WeChat duplicate-image payload"
        )
        XCTAssertTrue(
            ShareCardSharePayloadPolicy.duplicatesImageShareItems(
                activityItemCount: 2,
                uiImageItemCount: 1,
                imageFileURLItemCount: 1,
                itemProviderCount: 0
            )
        )
        XCTAssertFalse(
            ShareCardSharePayloadPolicy.duplicatesImageShareItems(
                activityItemCount: 1,
                uiImageItemCount: 0,
                imageFileURLItemCount: 0,
                itemProviderCount: 0
            )
        )
        XCTAssertFalse(
            ShareCardSharePayloadPolicy.duplicatesImageShareItems(
                activityItemCount: 1,
                uiImageItemCount: 1,
                imageFileURLItemCount: 0,
                itemProviderCount: 0
            )
        )
    }

    func testEmptyOrProviderOnlyPayloadsAreNotCanonical() {
        let empty = ShareCardSharePayloadSnapshot(
            activityItemCount: 0,
            resolvedUIImageCount: 0,
            resolvedImageFileURLCount: 0
        )
        XCTAssertFalse(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(empty))

        let providerOnly = ShareCardSharePayloadSnapshot(
            activityItemCount: 1,
            resolvedUIImageCount: 0,
            resolvedImageFileURLCount: 0,
            resolvedOtherImageItemCount: 1
        )
        XCTAssertTrue(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(providerOnly))

        let twoProviders = ShareCardSharePayloadSnapshot(
            activityItemCount: 1,
            resolvedUIImageCount: 0,
            resolvedImageFileURLCount: 0,
            resolvedOtherImageItemCount: 2
        )
        XCTAssertFalse(ShareCardSharePayloadPolicy.isCanonicalSingleImagePayload(twoProviders))
    }
}
