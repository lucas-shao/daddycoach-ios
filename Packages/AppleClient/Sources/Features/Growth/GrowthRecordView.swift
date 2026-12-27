import Algorithms
import Domain
import SwiftUI
import Wire

public enum GrowthRecordSegment: String, Hashable {
    case calendar
    case personalBest
}

public struct GrowthRecordView: View {
    @Bindable var session: AppSession
    @State private var segment: GrowthRecordSegment
    private let initialDateISO: String?

    public init(session: AppSession, initialSegment: GrowthRecordSegment = .calendar, initialDateISO: String? = nil) {
        self.session = session
        self.initialDateISO = initialDateISO
        _segment = State(initialValue: initialSegment)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            topBar
            Group {
                if segment == .calendar {
                    GrowthCalendarView(session: session, initialDateISO: initialDateISO)
                } else {
                    PersonalBestView(session: session)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 40)
        .padding(.top, 8)
        .padding(.bottom, 20)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationBarHidden(true)
        .navigationBarBackButtonHidden(true)
        .task {
            await session.ensureActivityTypesAvailable()
            await session.prefetchPersonalBests()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("growth.page")
    }

    private var topBar: some View {
        HStack {
            Button {
                if !session.path.isEmpty {
                    session.path.removeLast()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(DesignTokens.ColorToken.ink)
                    .frame(width: 56, height: 56)
                    .background(DesignTokens.ColorToken.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DesignTokens.ColorToken.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("growth.back")
            .accessibilityLabel("返回")

            Spacer()
            segmentedControl
            Spacer()
            Color.clear.frame(width: 56, height: 56)
        }
        .frame(height: 84)
    }

    private var segmentedControl: some View {
        HStack(spacing: 0) {
            segmentButton(.calendar, title: "打卡日历", icon: "calendar")
            segmentButton(.personalBest, title: "个人最佳", icon: "trophy")
        }
        .padding(5)
        .background(Color(red: 239 / 255, green: 235 / 255, blue: 226 / 255))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color(red: 231 / 255, green: 225 / 255, blue: 213 / 255), lineWidth: 1)
        )
        .accessibilityIdentifier("growth.segment")
    }

    private func segmentButton(_ value: GrowthRecordSegment, title: String, icon: String) -> some View {
        let selected = segment == value
        return Button {
            segment = value
            session.growthPreferredSegment = value.rawValue
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(selected ? Color(red: 234 / 255, green: 88 / 255, blue: 12 / 255) : Color(red: 107 / 255, green: 114 / 255, blue: 128 / 255))
                Text(title)
                    .font(.system(size: 20, weight: selected ? .bold : .medium))
                    .foregroundStyle(selected ? Color(red: 38 / 255, green: 52 / 255, blue: 75 / 255) : Color(red: 107 / 255, green: 114 / 255, blue: 128 / 255))
            }
            .padding(.horizontal, 30)
            .frame(height: 50)
            .background(selected ? DesignTokens.ColorToken.surface : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: selected ? Color.black.opacity(0.06) : .clear, radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(value == .calendar ? "growth.segment.calendar" : "growth.segment.personalBest")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
