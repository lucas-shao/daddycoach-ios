import SwiftUI

public enum DesignTokens {
    public enum ColorToken {
        public static let paper = Color("dcPaper", bundle: .module)
        public static let paperSoft = Color("dcPaperSoft", bundle: .module)
        public static let surface = Color("dcSurface", bundle: .module)
        public static let stroke = Color("dcStroke", bundle: .module)
        public static let ink = Color("dcInk", bundle: .module)
        public static let secondary = Color("dcSecondary", bundle: .module)
        public static let mustBlue = Color("dcMustBlue", bundle: .module)
        public static let mustFill = Color("dcMustFill", bundle: .module)
        public static let choice = Color("dcChoice", bundle: .module)
        public static let choiceStrong = Color("dcChoiceStrong", bundle: .module)
        public static let choiceFill = Color("dcChoiceFill", bundle: .module)
        public static let dad = Color("dcDad", bundle: .module)
        public static let honey = Color("dcHoney", bundle: .module)
        public static let noteFill = Color("dcNoteFill", bundle: .module)
        public static let amberInk = Color("dcAmberInk", bundle: .module)
        public static let amberFill = Color("dcAmberFill", bundle: .module)
        public static let greeting = Color("dcGreeting", bundle: .module)
        public static let bubbleInk = Color("dcBubbleInk", bundle: .module)
        public static let challenge = Color("dcChallenge", bundle: .module)
        public static let challengeFill = Color("dcChallengeFill", bundle: .module)
        public static let selectionPath = Color("dcSelectionPath", bundle: .module)
        public static let shadow = Color(red: 89 / 255, green: 66 / 255, blue: 27 / 255).opacity(0.04)
        public static let cream = Color("dcCream", bundle: .module)
        public static let rule = Color("dcRule", bundle: .module)
        public static let brand = Color("dcBrand", bundle: .module)
        public static let mintStroke = Color("dcMintStroke", bundle: .module)
        public static let skyInk = Color("dcSkyInk", bundle: .module)
        public static let goldRule = Color("dcGoldRule", bundle: .module)
        public static let scrim = Color("dcScrim", bundle: .module)
        public static let modalShadow = Color("dcModalShadow", bundle: .module)
        public static let control = Color("dcControl", bundle: .module)
        public static let confettiMint = Color("dcConfettiMint", bundle: .module)
        public static let confettiPurple = Color("dcConfettiPurple", bundle: .module)
        public static let confettiCoral = Color("dcConfettiCoral", bundle: .module)
        public static let confettiSun = Color("dcConfettiSun", bundle: .module)
        public static let progressGreen = Color(red: 54 / 255, green: 168 / 255, blue: 103 / 255)
        public static let editFill = Color(red: 245 / 255, green: 242 / 255, blue: 235 / 255)
        public static let extraDivider = Color(red: 237 / 255, green: 232 / 255, blue: 222 / 255)
        public static let extraStroke = Color(red: 245 / 255, green: 213 / 255, blue: 181 / 255)
        public static let reasonStroke = Color(red: 237 / 255, green: 228 / 255, blue: 214 / 255)
        public static let reasonInk = Color(red: 107 / 255, green: 90 / 255, blue: 72 / 255)
        public static let reasonIcon = Color(red: 194 / 255, green: 112 / 255, blue: 58 / 255)
        public static let messageInk = Color(red: 85 / 255, green: 58 / 255, blue: 43 / 255)
        public static let avatarStroke = Color(red: 244 / 255, green: 200 / 255, blue: 159 / 255)
        public static let messageStroke = Color(red: 247 / 255, green: 227 / 255, blue: 207 / 255)
        public static let shareFill = Color(red: 244 / 255, green: 247 / 255, blue: 251 / 255)
        public static let shareInk = Color(red: 61 / 255, green: 90 / 255, blue: 128 / 255)
        public static let extraTitle = Color(red: 122 / 255, green: 114 / 255, blue: 102 / 255)
        public static let extraHint = Color(red: 163 / 255, green: 154 / 255, blue: 140 / 255)
        public static let quoteFill = Color(red: 251 / 255, green: 249 / 255, blue: 245 / 255)
        public static let quoteInk = Color(red: 132 / 255, green: 100 / 255, blue: 58 / 255)
        public static let rowDivider = Color(red: 240 / 255, green: 237 / 255, blue: 231 / 255)
        public static let weekDot = Color(red: 243 / 255, green: 241 / 255, blue: 237 / 255)
    }

    public enum FontToken {
        public static let homeTitle = Font.system(size: 32, weight: .bold)
        public static let planTitle = Font.system(size: 28, weight: .bold)
        public static let cardTitle = Font.system(size: 24, weight: .bold)
        public static let body = Font.system(size: 20, weight: .regular)
        public static let caption = Font.system(size: 16, weight: .regular)
        public static let mathQuestion = Font.system(size: 25, weight: .bold)
        public static let englishLine = Font.system(size: 32, weight: .semibold)
        public static let pbTitle = Font.system(size: 36, weight: .bold)
        public static let pbNumber = Font.system(size: 62, weight: .bold)
        public static let mono = Font.system(size: 18, weight: .semibold).monospacedDigit()
    }

    public enum Space {
        public static let unit: CGFloat = 4
        public static let landscapeMargin: CGFloat = 44
        public static let columnGap: CGFloat = 24
        public static let cardPadding: CGFloat = 24
        public static let rowGap: CGFloat = 12
        public static let inline: CGFloat = 8
    }

    public enum Radius {
        public static let card: CGFloat = 24
        public static let control: CGFloat = 16
        public static let egg: CGFloat = 36
    }

    public enum Shadow {
        public static let radius: CGFloat = 14
        public static let y: CGFloat = 5
    }

    public enum Touch {
        public static let minimum: CGFloat = 48
        public static let primaryHeight: CGFloat = 56
        public static let notePlay: CGFloat = 56
        public static let micDiameter: CGFloat = 88
    }

    public enum Stroke {
        public static let hairline: CGFloat = 1
        public static let selection: CGFloat = 5
    }
}

public extension View {
    func dcCardShadow() -> some View {
        shadow(color: DesignTokens.ColorToken.shadow, radius: DesignTokens.Shadow.radius, x: 0, y: DesignTokens.Shadow.y)
    }

    func dcMinTouch() -> some View {
        frame(minWidth: DesignTokens.Touch.minimum, minHeight: DesignTokens.Touch.minimum)
            .contentShape(Rectangle())
    }
}
