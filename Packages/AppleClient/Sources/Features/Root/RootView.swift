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
                        .sessionToastOverlay(session)
                        .navigationDestination(for: AppRoute.self) { route in
                            destination(route)
                                .sessionToastOverlay(session)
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
        .fullScreenCover(item: shareCardBinding) { _ in
            ShareCardPreviewView(session: session)
        }
        .task {
            ShareCardFonts.registerIfPresent()
            if session.isBound {
                session.sanitizeNavigationForFeatureFlags()
                await session.refreshBootstrap()
                await session.loadDadAvatarImage()
                await session.refreshHome()
                await session.refreshTodayActivityRecords()
                session.refreshPlanCompletePrompt()
                await session.migrateAndDrainOutbox()
                if UITestLaunchPolicy.scenario() == UITestLaunchPolicy.settingsMute {
                    session.navigate(.settings)
                }
            }
        }
        .onChange(of: session.path) { _, _ in
            session.sanitizeNavigationForFeatureFlags()
        }
    }

    private var overlayBinding: Binding<OverlayRoute?> {
        Binding(
            get: { session.overlay },
            set: { session.overlay = $0 }
        )
    }

    private var shareCardBinding: Binding<ShareCardPresentation?> {
        Binding(
            get: { session.shareCardPresentation },
            set: { newValue in
                if newValue == nil {
                    session.dismissShareCard()
                } else {
                    session.shareCardPresentation = newValue
                }
            }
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
            ActivityTypeManageView(session: session)
        case .growthCalendar:
            GrowthRecordView(session: session, initialSegment: .calendar, initialDateISO: session.growthFocusDateISO)
        case .growthCalendarDate(let date):
            GrowthRecordView(session: session, initialSegment: .calendar, initialDateISO: date)
        case .growthDailyDetail(let date):
            GrowthRecordView(session: session, initialSegment: .calendar, initialDateISO: date)
        case .activityHistory:
            GrowthRecordView(session: session, initialSegment: .calendar, initialDateISO: session.growthFocusDateISO)
        case .personalBest:
            GrowthRecordView(session: session, initialSegment: .personalBest, initialDateISO: nil)
        case .personalBestHistory(let activityTypeId):
            PersonalBestHistoryView(session: session, activityTypeId: activityTypeId)
        case .wrongBook:
            guardedLearning { WrongBookView(session: session) }
        case .wrongBookDetail(let id):
            guardedLearning { WrongBookDetailView(session: session, mistakeId: id) }
        case .settings:
            SettingsView(session: session)
        case .pendingSync:
            PendingSyncView(session: session)
        case .recordPicker:
            RecordPickerView(session: session)
        case .recordActivity(let activityTypeId, let planItemId, let source):
            RecordActivityView(session: session, activityTypeId: activityTypeId, planItemId: planItemId, source: source)
        case .recordActivityEdit(let recordId):
            RecordActivityView(session: session, activityTypeId: "", planItemId: nil, source: .plan, editingRecordId: recordId)
        case .mathEntry:
            guardedLearning { MathEntryView(session: session) }
        case .mathTutor(let sessionId):
            guardedLearning { MathTutorView(session: session, sessionId: sessionId) }
        case .mathPractice(let variantId, let challengeId):
            guardedLearning { MathPracticeView(session: session, variantId: variantId, challengeId: challengeId) }
        case .englishEntry:
            guardedLearning { EnglishEntryView(session: session) }
        case .englishPractice(let sessionId):
            guardedLearning { EnglishPracticeView(session: session, sessionId: sessionId) }
        case .capture(let subject):
            guardedLearning { CaptureFlowView(session: session, subject: subject) }
        case .dailyChallenge, .dailyChallengeItem:
            guardedLearning { ChallengeView(session: session) }
        case .incompleteReason(let scope):
            IncompleteReasonView(session: session, scope: scope)
        case .celebration, .checkInCelebration:
            CelebrationView(session: session)
        case .deviceCapabilityProbe:
            CapabilityProbeView(session: session)
        }
    }

    @ViewBuilder
    private func guardedLearning<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if FeatureFlags.learningEnabled {
            content()
        } else {
            Color.clear.onAppear {
                session.path.removeAll()
            }
        }
    }

    @ViewBuilder
    private func overlayView(_ route: OverlayRoute) -> some View {
        switch route {
        case .incompleteReason(let scope):
            IncompleteReasonView(session: session, scope: scope)
        case .homeRecordEdit:
            Color.clear.onAppear { session.overlay = nil }
        case .celebration, .checkInCelebration:
            CelebrationView(session: session)
        case .mathSwitchConfirm:
            if FeatureFlags.learningEnabled {
                DCModal {
                    VStack(spacing: 16) {
                        Text(LearningCopy.mathSwitchConfirm)
                            .font(DesignTokens.FontToken.cardTitle)
                        DCButton("换新题", action: { session.confirmMathSwitch() })
                        DCButton("留在这道题", kind: .secondary, action: { session.cancelMathSwitch() })
                    }
                }
            } else {
                Color.clear.onAppear {
                    session.overlay = nil
                    session.path.removeAll()
                }
            }
        case .parentVerification:
            ParentVerificationView(session: session)
        case .timeAnomalyConfirm:
            TimeAnomalyConfirmView(session: session)
        }
    }
}

private struct SessionToastOverlay: ViewModifier {
    @Bindable var session: AppSession

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let toast = session.recordToast {
                Text(toast)
                    .font(DesignTokens.FontToken.body)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(DesignTokens.ColorToken.dad)
                    .clipShape(Capsule())
                    .padding(.top, 24)
                    .accessibilityIdentifier(toast == ProductCopy.weeklyPlanSaved ? "weeklyPlan.saved.toast" : "record.success.toast")
                    .accessibilityAddTraits(.isStaticText)
                    .allowsHitTesting(false)
                    .zIndex(1000)
            }
        }
    }
}

private extension View {
    func sessionToastOverlay(_ session: AppSession) -> some View {
        modifier(SessionToastOverlay(session: session))
    }
}

extension OverlayRoute: Identifiable {
    public var id: String {
        switch self {
        case .incompleteReason: return "reason"
        case .homeRecordEdit: return "home-edit"
        case .celebration(let id): return "pb-\(id)"
        case .checkInCelebration: return "checkin"
        case .mathSwitchConfirm: return "switch"
        case .parentVerification: return "parent"
        case .timeAnomalyConfirm: return "time-anomaly"
        }
    }
}
