import Domain
import SwiftUI
import Wire

enum ActivityIcon {
    static func systemName(code: String, iconKey: String) -> String {
        switch iconKey {
        case "piano", "pianokeys": return "pianokeys"
        case "dance": return "figure.dance"
        case "rope": return "figure.jumprope"
        case "soccer", "juggling": return "soccerball"
        case "english_daily": return "textformat.abc"
        case "reading": return "book.closed"
        case "brush": return "paintbrush.pointed"
        case "book": return "book"
        case "star": return "star"
        case "music": return "music.note"
        case "pencil": return "pencil"
        case "leaf": return "leaf"
        case "heart": return "heart"
        case "flag": return "flag"
        case "paint": return "paintpalette"
        case "run": return "figure.run"
        case "swim": return "figure.pool.swim"
        case "bike": return "bicycle"
        default:
            switch code {
            case "piano": return "pianokeys"
            case "dance": return "figure.dance"
            case "rope": return "figure.jumprope"
            case "juggling": return "soccerball"
            case "english_daily": return "textformat.abc"
            case "reading": return "book.closed"
            case "math", "english":
                return FeatureFlags.learningEnabled ? (code == "math" ? "function" : "textformat.abc") : "star"
            default: return "star"
            }
        }
    }
}

struct GrowthLoadError: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            DCEmptyState(title: "暂时读不到", detail: message)
            DCButton("再试一次", action: retry)
                .frame(width: 180)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
