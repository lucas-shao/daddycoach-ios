import CoreText
import SwiftUI
import UIKit

enum ShareCardFonts {
    static let boldName = "NotoSansCJKsc-Bold"
    static let regularName = "NotoSansCJKsc-Regular"

    static var usesBundledNoto: Bool {
        UIFont(name: boldName, size: 16) != nil && UIFont(name: regularName, size: 16) != nil
    }

    static func registerIfPresent() {
        let candidates = [
            "NotoSansCJKsc-Bold.otf",
            "NotoSansCJKsc-Regular.otf",
            "NotoSansCJKsc-Bold.ttf",
            "NotoSansCJKsc-Regular.ttf"
        ]
        for name in candidates {
            guard let url = Bundle.module.url(forResource: name, withExtension: nil)
                    ?? Bundle.main.url(forResource: name, withExtension: nil)
            else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func bold(_ size: CGFloat) -> Font {
        if UIFont(name: boldName, size: size) != nil {
            return Font.custom(boldName, size: size).monospacedDigit()
        }
        return Font.system(size: size, weight: .bold).monospacedDigit()
    }

    static func regular(_ size: CGFloat) -> Font {
        if UIFont(name: regularName, size: size) != nil {
            return Font.custom(regularName, size: size).monospacedDigit()
        }
        return Font.system(size: size, weight: .regular).monospacedDigit()
    }
}
