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

public struct SettingsView: View {
    @Bindable var session: AppSession
    @State private var nicknameDraft = ""
    @State private var section = 0

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                settingsTab("本地提醒", 0)
                settingsTab("声音与播放", 1)
                settingsTab("权限状态", 2)
                settingsTab("家庭管理", 3)
                settingsTab("设备能力探测", 4)
            }
            .frame(width: 220)
            DCCard {
                switch section {
                case 0:
                    VStack(alignment: .leading, spacing: 12) {
                        Text("本地提醒").font(DesignTokens.FontToken.cardTitle)
                        Text("默认 18:30，第二次 20:00 默认关闭。锁屏只显示通用文案。")
                        DCButton("申请通知权限") {
                            Task { _ = await session.notifications.requestAuthorization() }
                        }
                    }
                case 1:
                    Text("留言、领读、录音共用音频互斥控制器，播放前走 POST /media/{id}/playback。")
                case 2:
                    VStack(alignment: .leading) {
                        Text("相机：首次拍照时申请")
                        Text("麦克风：首次录音时申请")
                        Text("语音识别：强制端侧，不转云端")
                    }
                case 3:
                    VStack(alignment: .leading, spacing: 12) {
                        Text("家庭管理").font(DesignTokens.FontToken.cardTitle)
                        Text("当前昵称：\(session.nickname.isEmpty ? "尚未读取" : session.nickname)")
                        TextField("新昵称", text: $nicknameDraft)
                            .textFieldStyle(.roundedBorder)
                        DCButton("家长验证后保存") {
                            Task {
                                if session.parentToken == nil {
                                    session.overlay = .parentVerification
                                } else {
                                    await session.saveNickname(nicknameDraft)
                                }
                            }
                        }
                    }
                default:
                    CapabilityProbeView(session: session)
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("设置")
        .onAppear { nicknameDraft = session.nickname }
    }

    private func settingsTab(_ title: String, _ index: Int) -> some View {
        Button(title) { section = index }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .padding(.horizontal, 12)
            .background(section == index ? DesignTokens.ColorToken.mustFill : DesignTokens.ColorToken.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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

public struct EnglishEntryView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("英文跟读").font(DesignTokens.FontToken.planTitle)
            DCButton("拍课本") { session.navigate(.capture(subject: .english)) }
            DCButton("从相册选", kind: .secondary) { session.navigate(.capture(subject: .english)) }
            DCButton("手输短句", kind: .secondary) { session.navigate(.englishPractice(sessionId: "manual")) }
            DCButton("听一句示范", kind: .dad) {
                session.speech.speakEnglish("I usually get up at seven.", accent: "en-US", slow: false)
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
    }
}

public struct ChallengeView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        PlaceholderPage(title: "今日挑战", subtitle: "自愿参加，可随时回来接着做", route: .dailyChallenge)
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
