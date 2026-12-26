import Algorithms
import Domain
import SwiftUI

struct ShareCardCanvasView: View {
    let model: ShareCardModel

    var body: some View {
        ZStack {
            background
            frameBorder
            VStack(spacing: 0) {
                header
                    .padding(.top, 28)
                title
                    .padding(.top, 8)
                content
                Spacer(minLength: 0)
                streakOrFallback
                encouragement
                    .padding(.top, 8)
                brand
                    .padding(.top, 8)
                    .padding(.bottom, 18)
            }
            .padding(.horizontal, 24)
        }
        .frame(width: 360, height: 480)
        .clipped()
    }

    private var background: some View {
        Group {
            if model.kind == .singlePB {
                RadialGradient(
                    colors: [DesignTokens.ColorToken.amberFill, DesignTokens.ColorToken.noteFill, DesignTokens.ColorToken.paper],
                    center: UnitPoint(x: 0.5, y: 0.36),
                    startRadius: 10,
                    endRadius: 420
                )
            } else {
                RadialGradient(
                    colors: [DesignTokens.ColorToken.cream, DesignTokens.ColorToken.paper.opacity(0.72), DesignTokens.ColorToken.paper],
                    center: UnitPoint(x: 0.5, y: 0.33),
                    startRadius: 8,
                    endRadius: 380
                )
            }
        }
    }

    private var frameBorder: some View {
        let rule = model.kind == .singlePB ? DesignTokens.ColorToken.goldRule : DesignTokens.ColorToken.rule
        return RoundedRectangle(cornerRadius: 20, style: .continuous)
            .stroke(rule, lineWidth: 1)
            .padding(12)
            .overlay(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .stroke(Color.white.opacity(0.5), lineWidth: 3)
                    .padding(15)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(rule, lineWidth: 0.7)
                    .padding(18.5)
            )
    }

    private var header: some View {
        HStack(spacing: 6) {
            Rectangle().fill(model.kind == .singlePB ? DesignTokens.ColorToken.goldRule : DesignTokens.ColorToken.rule)
                .frame(width: 36, height: 1)
            ShareSunBadge().frame(width: 26, height: 26)
            Text(model.dateLabel)
                .font(ShareCardFonts.regular(14))
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            Rectangle().fill(model.kind == .singlePB ? DesignTokens.ColorToken.goldRule : DesignTokens.ColorToken.rule)
                .frame(width: 36, height: 1)
        }
        .frame(height: 26)
    }

    private var title: some View {
        Text(model.title)
            .font(ShareCardFonts.bold(model.kind == .dailySummary ? 30 : 26))
            .foregroundStyle(DesignTokens.ColorToken.ink)
            .padding(.leading, model.title.hasSuffix("！") ? 8 : 0)
            .frame(height: 36)
    }

    @ViewBuilder
    private var content: some View {
        switch model.kind {
        case .singleNormal, .singlePB:
            singleBody
        case .dailySummary:
            summaryBody
        }
    }

    private var singleBody: some View {
        VStack(spacing: 8) {
            ShareHeroArt(illustration: model.heroIllustration ?? .star)
                .frame(width: model.kind == .singlePB ? 197 : 240, height: model.kind == .singlePB ? 82 : 100)
                .padding(.top, 4)
            HStack(spacing: 8) {
                Text(model.primaryName ?? "")
                    .font(ShareCardFonts.bold(nameSize))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                if model.kind == .singleNormal, model.primaryScore?.isCompletionOnly != true {
                    ShareCheckBadge(size: 26)
                }
            }
            .frame(minHeight: 45)
            scoreBlock
            if model.kind == .singlePB {
                pbRow
            }
        }
    }

    private var nameSize: CGFloat {
        (model.primaryName ?? "").count > 6 ? 28 : 36
    }

    @ViewBuilder
    private var scoreBlock: some View {
        if model.primaryScore?.isCompletionOnly == true {
            HStack(spacing: 8) {
                Text("已完成")
                    .font(ShareCardFonts.bold(52))
                    .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
                ShareCheckBadge(size: 40)
            }
            .frame(height: 110)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(model.primaryScore?.valueText ?? "")
                    .font(ShareCardFonts.bold(scoreSize))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text(model.primaryScore?.unitText ?? "")
                    .font(ShareCardFonts.bold(28))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
            }
            .frame(height: model.kind == .singlePB ? 92 : 110)
        }
    }

    private var scoreSize: CGFloat {
        let digits = model.primaryScore?.valueText?.count ?? 0
        if digits >= 5 { return 80 }
        if digits == 4 { return 90 }
        return 100
    }

    private var pbRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ShareMedalBadge().frame(width: 26, height: 29)
                Text("新纪录！")
                    .font(ShareCardFonts.bold(24))
                    .foregroundStyle(.white)
            }
            .padding(.leading, 8)
            .padding(.trailing, 6)
            .frame(height: 36)
            .background(DesignTokens.ColorToken.amberInk)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            if let delta = model.pbDeltaCaption {
                Text(delta)
                    .font(ShareCardFonts.bold(15))
                    .foregroundStyle(DesignTokens.ColorToken.amberInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(DesignTokens.ColorToken.amberFill)
                    .overlay(
                        Capsule().stroke(DesignTokens.ColorToken.goldRule, lineWidth: 1)
                    )
                    .clipShape(Capsule())
            }
        }
        .frame(height: 36)
    }

    private var summaryBody: some View {
        VStack(spacing: 8) {
            progressRow
                .padding(.top, 4)
            summaryList
        }
    }

    @ViewBuilder
    private var progressRow: some View {
        if let caption = model.progressCaption {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(caption)
                    .font(ShareCardFonts.bold(20))
                if let value = model.progressValue {
                    Text(value)
                        .font(ShareCardFonts.bold(36))
                }
            }
            .foregroundStyle(DesignTokens.ColorToken.mustBlue)
            .frame(height: 42)
        }
    }

    private var summaryList: some View {
        let layout = model.summaryLayout ?? .twoToThree(count: model.items.count)
        return VStack(spacing: rowSpacing(layout)) {
            ForEach(Array(model.items.enumerated()), id: \.offset) { _, item in
                summaryRow(item, layout: layout)
            }
            if let overflow = model.overflowCaption {
                Text(overflow)
                    .font(ShareCardFonts.bold(14))
                    .foregroundStyle(DesignTokens.ColorToken.secondary)
                    .frame(height: 20)
            }
        }
    }

    private func rowSpacing(_ layout: ShareCardSummaryLayout) -> CGFloat {
        switch layout {
        case .one: return 0
        case .twoToThree: return 8
        case .fourToSix, .sevenPlus: return 4
        }
    }

    private func summaryRow(_ item: ShareCardItem, layout: ShareCardSummaryLayout) -> some View {
        let compact: Bool = {
            switch layout {
            case .fourToSix, .sevenPlus: return true
            default: return false
            }
        }()
        let height: CGFloat = {
            switch layout {
            case .one: return 140
            case .twoToThree(let count): return count == 2 ? 83 : 62
            case .fourToSix(let count):
                switch count {
                case 4: return 48
                case 5: return 38
                default: return 32
                }
            case .sevenPlus: return 30
            }
        }()
        return Group {
            if case .one = layout {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        ShareItemIcon(illustration: item.illustration).frame(width: 38, height: 38)
                        Text(item.name).font(ShareCardFonts.bold(30)).lineLimit(1)
                        if item.isBreakthrough { miniBadge }
                    }
                    scoreLabel(item, compact: false, large: true)
                }
                .frame(maxWidth: .infinity)
            } else {
                HStack(spacing: compact ? 4 : 6) {
                    ShareItemIcon(illustration: item.illustration)
                        .frame(width: compact ? 26 : 38, height: compact ? 26 : 38)
                    Text(item.name)
                        .font(ShareCardFonts.bold(compact ? 22 : 25))
                        .lineLimit(1)
                    if item.isBreakthrough { miniBadge }
                    Spacer(minLength: 4)
                    scoreLabel(item, compact: compact, large: false)
                }
                .padding(.horizontal, compact ? 7 : 11)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(DesignTokens.ColorToken.surface)
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 10 : 16, style: .continuous)
                .stroke(DesignTokens.ColorToken.stroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: compact ? 10 : 16, style: .continuous))
    }

    private var miniBadge: some View {
        Text("新纪录")
            .font(ShareCardFonts.bold(12))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .frame(height: 22)
            .background(DesignTokens.ColorToken.amberInk)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    @ViewBuilder
    private func scoreLabel(_ item: ShareCardItem, compact: Bool, large: Bool) -> some View {
        if item.score.isCompletionOnly {
            HStack(spacing: 4) {
                Text("已完成")
                    .font(ShareCardFonts.bold(compact ? 22 : 22))
                    .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
                ShareCheckBadge(size: compact ? 18 : 22)
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let annotation = item.score.annotation {
                    Text(annotation)
                        .font(ShareCardFonts.bold(12))
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                Text(item.score.valueText ?? "")
                    .font(ShareCardFonts.bold(large ? 52 : (compact ? 30 : 36)))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                Text(item.score.unitText ?? "")
                    .font(ShareCardFonts.bold(compact ? 22 : 22))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
            }
        }
    }

    @ViewBuilder
    private var streakOrFallback: some View {
        if let streak = model.streakCaption {
            capsule(streak)
        } else if let fallback = model.planFallbackCaption, model.kind != .dailySummary {
            capsule(fallback)
        }
    }

    private func capsule(_ text: String) -> some View {
        HStack(spacing: 6) {
            ShareSproutBadge().frame(width: 18, height: 18)
            Text(text)
                .font(ShareCardFonts.bold(16))
                .foregroundStyle(DesignTokens.ColorToken.choiceStrong)
        }
        .padding(.horizontal, 14)
        .frame(height: 32)
        .background(DesignTokens.ColorToken.choiceFill)
        .overlay(Capsule().stroke(DesignTokens.ColorToken.mintStroke, lineWidth: 1))
        .clipShape(Capsule())
    }

    private var encouragement: some View {
        Text(model.encouragement)
            .font(ShareCardFonts.bold(16))
            .foregroundStyle(DesignTokens.ColorToken.ink)
            .padding(.leading, model.encouragement.hasSuffix("！") ? 8 : 0)
            .frame(height: 24)
    }

    private var brand: some View {
        HStack(spacing: 8) {
            Rectangle().fill(model.kind == .singlePB ? DesignTokens.ColorToken.goldRule : DesignTokens.ColorToken.rule)
                .frame(width: 36, height: 1)
            Text(model.brand)
                .font(ShareCardFonts.regular(10))
                .foregroundStyle(DesignTokens.ColorToken.brand)
            Rectangle().fill(model.kind == .singlePB ? DesignTokens.ColorToken.goldRule : DesignTokens.ColorToken.rule)
                .frame(width: 36, height: 1)
        }
        .frame(height: 16)
    }
}
