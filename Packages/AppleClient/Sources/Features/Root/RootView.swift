import Domain
import SwiftUI
import Wire

public struct RootView: View {
    @Bindable var session: AppSession

    public init(session: AppSession) {
        self.session = session
    }

    public var body: some View {
        Group {
            if session.isBound {
                NavigationStack(path: $session.path) {
                    HomeView(session: session)
                        .navigationDestination(for: AppRoute.self) { route in
                            destination(route)
                        }
                }
            } else {
                PairingView(session: session)
            }
        }
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .sheet(item: overlayBinding) { route in
            overlayView(route)
        }
        .task {
            if session.isBound {
                await session.refreshBootstrap()
                await session.refreshHome()
            }
        }
    }

    private var overlayBinding: Binding<OverlayRoute?> {
        Binding(
            get: { session.overlay },
            set: { session.overlay = $0 }
        )
    }

    @ViewBuilder
    private func destination(_ route: AppRoute) -> some View {
        switch route {
        case .pairing:
            PairingView(session: session)
        case .home:
            HomeView(session: session)
        case .weeklyPlan:
            WeeklyPlanView(session: session)
        case .activityTypeManage:
            PlaceholderPage(title: "我的项目", subtitle: "管理预置与自定义项目", route: route)
        case .growthCalendar:
            GrowthCalendarView(session: session)
        case .growthDailyDetail(let date):
            PlaceholderPage(title: "每日详情", subtitle: date, route: route)
        case .activityHistory:
            PlaceholderPage(title: "兴趣运动", subtitle: "最近 30 天记录", route: route)
        case .personalBest:
            PlaceholderPage(title: "个人最佳", subtitle: ProductCopy.firstPBEmpty, route: route)
        case .personalBestHistory:
            PlaceholderPage(title: "突破记录", subtitle: "只和自己比", route: route)
        case .wrongBook:
            PlaceholderPage(title: "数学错题本", subtitle: "掌握进度", route: route)
        case .wrongBookDetail:
            PlaceholderPage(title: "错题详情", subtitle: "已解锁内容", route: route)
        case .settings:
            SettingsView(session: session)
        case .recordPicker:
            RecordPickerView(session: session)
        case .recordActivity(_, _, let source):
            RecordActivityView(session: session, source: source)
        case .mathEntry:
            MathEntryView(session: session)
        case .mathTutor:
            MathTutorView(session: session)
        case .mathPractice:
            PlaceholderPage(title: "数学练习", subtitle: "统一判题", route: route)
        case .englishEntry:
            EnglishEntryView(session: session)
        case .englishPractice:
            PlaceholderPage(title: "英文跟读", subtitle: "听示范、录音、提交", route: route)
        case .capture(let subject):
            CapturePlaceholderView(session: session, subject: subject)
        case .dailyChallenge, .dailyChallengeItem:
            ChallengeView(session: session)
        case .incompleteReason:
            IncompleteReasonView(session: session)
        case .celebration, .checkInCelebration:
            CelebrationView(session: session)
        case .deviceCapabilityProbe:
            CapabilityProbeView(session: session)
        }
    }

    @ViewBuilder
    private func overlayView(_ route: OverlayRoute) -> some View {
        switch route {
        case .incompleteReason:
            IncompleteReasonView(session: session)
        case .celebration, .checkInCelebration:
            CelebrationView(session: session)
        case .mathSwitchConfirm:
            DCModal {
                VStack(spacing: 16) {
                    Text(ProductCopy.mathSwitchConfirm)
                        .font(DesignTokens.FontToken.cardTitle)
                    DCButton("换新题", action: { session.overlay = nil })
                    DCButton("留在这道题", kind: .secondary, action: { session.overlay = nil })
                }
            }
        case .parentVerification:
            ParentVerificationView(session: session)
        }
    }
}

extension OverlayRoute: Identifiable {
    public var id: String {
        switch self {
        case .incompleteReason: return "reason"
        case .celebration(let id): return "pb-\(id)"
        case .checkInCelebration: return "checkin"
        case .mathSwitchConfirm: return "switch"
        case .parentVerification: return "parent"
        }
    }
}
