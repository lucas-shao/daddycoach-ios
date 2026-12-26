import Algorithms
import Domain
import UIKit
import XCTest
@testable import AppleClient

final class ShareCardRendererTests: XCTestCase {
    @MainActor
    func testExportedShareCardPNGsAreOpaqueSRGBAndUnderOneMegabyte() throws {
        let cards: [(String, ShareCardModel)] = [
            ("SC-01", sample(kind: .singleNormal, title: "今天，我做到了！", illustration: .englishDaily, name: "英语", value: "20", unit: "分钟")),
            ("SC-01-reading", sample(kind: .singleNormal, title: "今天，我做到了！", illustration: .reading, name: "阅读", value: "30", unit: "分钟")),
            ("SC-02", sample(kind: .singlePB, title: "我又突破自己啦！", illustration: .englishDaily, name: "英语", value: "35", unit: "分钟", delta: "比上次最佳多 15 分钟")),
            ("SC-03", summaryModel())
        ]
        for (label, model) in cards {
            let data = try XCTUnwrap(ShareCardRenderer.pngData(for: model), label)
            print("SHARE_CARD_PNG \(label) \(data.count) bytes")
            XCTAssertLessThanOrEqual(data.count, 1_048_576, "\(label) PNG is \(data.count) bytes")
            let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("share-\(label).png")
            try data.write(to: url)
            XCTAssertEqual(Array(data.prefix(8)), [137, 80, 78, 71, 13, 10, 26, 10], label)
            let image = try XCTUnwrap(UIImage(data: data)?.cgImage, label)
            XCTAssertEqual(image.width, 1080, label)
            XCTAssertEqual(image.height, 1440, label)
            XCTAssertEqual(image.bitsPerComponent, 8, label)
            XCTAssertTrue(image.alphaInfo == .none || image.alphaInfo == .noneSkipLast || image.alphaInfo == .noneSkipFirst, label)
        }
    }

    private func sample(
        kind: ShareCardKind,
        title: String,
        illustration: ShareCardIllustration,
        name: String,
        value: String,
        unit: String,
        delta: String? = nil
    ) -> ShareCardModel {
        ShareCardModel(
            kind: kind,
            dateLabel: "2026.12.26 · 星期六",
            title: title,
            heroIllustration: illustration,
            primaryName: name,
            primaryScore: ShareCardScore(valueText: value, unitText: unit),
            streakCaption: "已连续打卡 2 天",
            encouragement: kind == .singlePB ? "又一次，超越了自己！" : "每一次坚持，都值得开心！",
            showsPBBadge: kind == .singlePB,
            pbDeltaCaption: delta,
            accessibilitySummary: "\(name) \(value) \(unit)"
        )
    }

    private func summaryModel() -> ShareCardModel {
        ShareCardModel(
            kind: .dailySummary,
            dateLabel: "2026.12.26 · 星期六",
            title: "今日打卡",
            items: [
                ShareCardItem(name: "英语", illustration: .englishDaily, score: ShareCardScore(valueText: "20", unitText: "分钟"), isBreakthrough: false),
                ShareCardItem(name: "阅读", illustration: .reading, score: ShareCardScore(valueText: "30", unitText: "分钟"), isBreakthrough: false)
            ],
            summaryLayout: .twoToThree(count: 2),
            progressCaption: "今天的小计划",
            progressValue: "2/2",
            streakCaption: "已连续打卡 2 天",
            encouragement: "今天也有好好坚持呀！",
            accessibilitySummary: "今日打卡"
        )
    }
}
