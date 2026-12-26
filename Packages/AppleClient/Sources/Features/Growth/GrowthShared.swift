import Domain
import SwiftUI
import Wire

struct GrowthSidebar: View {
    @Bindable var session: AppSession
    var selected: AppRoute

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            nav("打卡日历", "calendar", .growthCalendar)
            nav("兴趣运动", "clock", .activityHistory)
            nav("个人最佳", "trophy", .personalBest)
            if FeatureFlags.learningEnabled {
                nav("学习记录", "book", .wrongBook)
            }
        }
        .frame(width: 200)
    }

    private func nav(_ title: String, _ icon: String, _ route: AppRoute) -> some View {
        Button {
            if session.path.last != route {
                session.navigate(route)
            }
        } label: {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, 12)
                .background(selected == route ? DesignTokens.ColorToken.surface : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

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
