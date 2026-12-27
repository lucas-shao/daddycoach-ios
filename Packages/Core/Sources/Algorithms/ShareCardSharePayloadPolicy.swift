import Foundation

/// 系统分享面板图片载荷快照：只描述数量与类型，不依赖 UIKit。
public struct ShareCardSharePayloadSnapshot: Equatable, Sendable {
    public var activityItemCount: Int
    public var resolvedUIImageCount: Int
    public var resolvedImageFileURLCount: Int
    public var resolvedOtherImageItemCount: Int

    public init(
        activityItemCount: Int,
        resolvedUIImageCount: Int,
        resolvedImageFileURLCount: Int,
        resolvedOtherImageItemCount: Int = 0
    ) {
        self.activityItemCount = activityItemCount
        self.resolvedUIImageCount = resolvedUIImageCount
        self.resolvedImageFileURLCount = resolvedImageFileURLCount
        self.resolvedOtherImageItemCount = resolvedOtherImageItemCount
    }

    public var resolvedImageLikeCount: Int {
        resolvedUIImageCount + resolvedImageFileURLCount + resolvedOtherImageItemCount
    }
}

/// 打卡图分享必须只交给系统分享面板 1 个图片项。
/// 同时放入 `UIImage` 与文件 URL / `NSItemProvider` 时，微信 Share Extension 会收到两张相同图片。
public enum ShareCardSharePayloadPolicy {
    public static let canonicalActivityItemCount = 1

    public static func isCanonicalSingleImagePayload(_ snapshot: ShareCardSharePayloadSnapshot) -> Bool {
        guard snapshot.activityItemCount == canonicalActivityItemCount else { return false }
        guard snapshot.resolvedImageLikeCount == 1 else { return false }
        if snapshot.resolvedUIImageCount > 0 && snapshot.resolvedImageFileURLCount > 0 {
            return false
        }
        if snapshot.resolvedUIImageCount > 1 || snapshot.resolvedImageFileURLCount > 1 {
            return false
        }
        return true
    }

    public static func duplicatesImageShareItems(
        activityItemCount: Int,
        uiImageItemCount: Int,
        imageFileURLItemCount: Int,
        itemProviderCount: Int
    ) -> Bool {
        if activityItemCount != canonicalActivityItemCount { return true }
        if uiImageItemCount > 1 || imageFileURLItemCount > 1 || itemProviderCount > 1 { return true }
        if uiImageItemCount > 0 && imageFileURLItemCount > 0 { return true }
        if uiImageItemCount > 0 && itemProviderCount > 0 { return true }
        if imageFileURLItemCount > 0 && itemProviderCount > 0 { return true }
        return false
    }
}
