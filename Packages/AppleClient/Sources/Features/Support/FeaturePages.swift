import Domain
import SwiftUI
import Wire

public struct PlaceholderPage: View {
    let title: String
    let subtitle: String
    let route: AppRoute

    public init(title: String, subtitle: String, route: AppRoute) {
        self.title = title
        self.subtitle = subtitle
        self.route = route
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(DesignTokens.FontToken.planTitle)
            Text(subtitle).font(DesignTokens.FontToken.body).foregroundStyle(DesignTokens.ColorToken.secondary)
            DCEmptyState(title: "这一页的完整流程会在后续阶段补齐", detail: "入口已经接通，可以返回继续使用其他功能")
            Spacer()
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle(title)
    }
}

public struct ParentVerificationView: View {
    @Bindable var session: AppSession
    @State private var passphrase = ""
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        VStack(spacing: 16) {
            Text("请爸爸输入家庭口令").font(DesignTokens.FontToken.cardTitle)
            SecureField("家庭口令", text: $passphrase)
                .textFieldStyle(.roundedBorder)
            DCButton("验证") {
                Task {
                    if await session.confirmParent(passphrase: passphrase) {
                        session.overlay = nil
                    }
                }
            }
        }
        .padding(32)
    }
}

public struct GrowthCalendarView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                nav("打卡日历", .growthCalendar)
                nav("兴趣运动", .activityHistory)
                nav("个人最佳", .personalBest)
                nav("数学错题本", .wrongBook)
            }
            .frame(width: 200)
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("成长记录 · 打卡日历").font(DesignTokens.FontToken.cardTitle)
                    Text("连续打卡 \(session.home?.checkIn.streakDays ?? 0) 天")
                    Text("点某一天查看详情。日历只显示说明状态，不展示原因原文。")
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    DCButton("查看这一天的详情") {
                        let date = session.home?.businessDate.iso ?? BusinessCalendar.businessDate(from: Date()).iso
                        session.navigate(.growthDailyDetail(date: date))
                    }
                    if let note = session.home?.dadNote {
                        DadNoteCard(
                            content: note.content,
                            hasAudio: note.hasAudio,
                            durationSec: note.durationSec,
                            unread: note.readAt == nil,
                            transcriptAvailable: note.transcriptAvailable,
                            transcript: note.transcript,
                            onPlay: { Task { await session.playDadNote() } }
                        )
                    }
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("成长记录")
    }

    private func nav(_ title: String, _ route: AppRoute) -> some View {
        Button(title) { session.navigate(route) }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .padding(.horizontal, 12)
            .background(DesignTokens.ColorToken.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

public struct CapabilityProbeView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("阶段 0 设备能力").font(DesignTokens.FontToken.cardTitle)
            Text("相机权限：\(session.camera.currentPermission().rawValue)")
            Text("端侧中文识别：\(session.recognizer.isOnDeviceAvailable(locale: "zh-CN") ? "可用" : "不可用")")
            Text("端侧英文识别：\(session.recognizer.isOnDeviceAvailable(locale: "en-US") ? "可用" : "不可用")")
            DCButton("探测通知") {
                Task { _ = await session.notifications.requestAuthorization() }
            }
        }
    }
}
