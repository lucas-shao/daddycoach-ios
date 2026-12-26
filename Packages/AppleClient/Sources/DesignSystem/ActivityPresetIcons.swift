import SwiftUI

/// UED 64×64 英语 / 阅读图标。用矢量 Canvas 绘制，保证分享卡 ImageRenderer 在 3× 下清晰且不透明。
struct EnglishDailyPresetIcon: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 64
            context.scaleBy(x: scale, y: scale)

            var back = context
            back.translateBy(x: 27.5, y: 30.5)
            back.rotate(by: .degrees(-10))
            back.translateBy(x: -27.5, y: -30.5)
            back.fill(
                Path(roundedRect: CGRect(x: 6, y: 6, width: 43, height: 49), cornerRadius: 7),
                with: .color(Color(red: 48 / 255, green: 57 / 255, blue: 86 / 255))
            )

            var front = context
            front.translateBy(x: 37, y: 35)
            front.rotate(by: .degrees(6))
            front.translateBy(x: -37, y: -35)
            front.fill(
                Path(roundedRect: CGRect(x: 15, y: 10, width: 44, height: 49), cornerRadius: 7),
                with: .color(Color(red: 239 / 255, green: 246 / 255, blue: 255 / 255))
            )
            front.fill(
                Path(roundedRect: CGRect(x: 15, y: 13, width: 44, height: 47), cornerRadius: 7),
                with: .color(Color(red: 37 / 255, green: 99 / 255, blue: 235 / 255))
            )
            front.stroke(
                SVGPath.make("M26 49L35.5 25Q37 21.5 38.5 25L48 49M30 41H44"),
                with: .color(.white),
                style: StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round)
            )
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct ReadingPresetIcon: View {
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 64
            context.scaleBy(x: scale, y: scale)
            context.fill(
                SVGPath.make("M3 14Q3 10 7 8Q20 1 32 9Q44 1 57 8Q61 10 61 14V50Q61 54 57 53Q45 50 36 55Q32 58 28 55Q19 50 7 53Q3 54 3 50Z"),
                with: .color(Color(red: 21 / 255, green: 128 / 255, blue: 61 / 255))
            )
            context.fill(
                SVGPath.make("M7 16Q20 11 32 18Q44 11 57 16V46Q57 48 55 48Q42 46 32 52Q22 46 9 48Q7 48 7 46Z"),
                with: .color(Color(red: 236 / 255, green: 253 / 255, blue: 245 / 255))
            )
            context.fill(
                SVGPath.make("M9 12Q9 10 11 9Q22 5 32 13V50Q23 43 11 44Q9 44 9 42Z"),
                with: .color(Color(red: 250 / 255, green: 247 / 255, blue: 240 / 255))
            )
            context.fill(
                SVGPath.make("M32 13Q42 5 53 9Q55 10 55 12V42Q55 44 53 44Q41 43 32 50Z"),
                with: .color(.white)
            )
            context.fill(
                SVGPath.make("M30 11.6L32 13L34 11.6V48.6L32 50L30 48.6Z"),
                with: .color(Color(red: 21 / 255, green: 128 / 255, blue: 61 / 255))
            )
            context.fill(
                SVGPath.make("M40 34Q40 32 42 32H48Q50 32 50 34V58Q50 60 48.5 59L45 56L41.5 59Q40 60 40 58Z"),
                with: .color(Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255))
            )
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct ActivityGlyph: View {
    let code: String
    let iconKey: String
    var symbolSize: CGFloat = 28
    var symbolColor: Color = DesignTokens.ColorToken.dad

    var body: some View {
        let key = iconKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let resolved = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if key == "english_daily" || resolved == "english_daily" {
            EnglishDailyPresetIcon()
        } else if key == "reading" || resolved == "reading" {
            ReadingPresetIcon()
        } else {
            Image(systemName: ActivityIcon.systemName(code: code, iconKey: iconKey))
                .font(.system(size: symbolSize))
                .foregroundStyle(symbolColor)
        }
    }
}
