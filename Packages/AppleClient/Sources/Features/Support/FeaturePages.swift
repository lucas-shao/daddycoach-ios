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

public struct RecordPickerView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("记一下").font(DesignTokens.FontToken.planTitle)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(["钢琴", "舞蹈", "跳绳", "颠球"], id: \.self) { name in
                    Button(name) {
                        session.navigate(.recordActivity(activityTypeId: name, planItemId: nil, source: .extra))
                    }
                    .frame(maxWidth: .infinity, minHeight: 88)
                    .background(DesignTokens.ColorToken.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            DCButton("＋ 我的项目", kind: .secondary) { session.navigate(.activityTypeManage) }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
    }
}

public struct RecordActivityView: View {
    @Bindable var session: AppSession
    let source: RecordSource
    @State private var value = 10
    public init(session: AppSession, source: RecordSource) {
        self.session = session
        self.source = source
    }
    public var body: some View {
        VStack(spacing: 16) {
            Text("记一下").font(DesignTokens.FontToken.planTitle)
            Text("\(value)").font(DesignTokens.FontToken.pbNumber)
            HStack {
                ForEach([5, 10, 15, 20, 30], id: \.self) { item in
                    Button("\(item)") { value = item }.dcMinTouch()
                }
            }
            DCButton("记好啦") {
                session.banner = ProductCopy.offlinePB
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
    }
}

public struct MathEntryView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("数学教练").font(DesignTokens.FontToken.cardTitle)
                    DCButton("拍一道题") { session.navigate(.capture(subject: .math)) }
                    DCButton("从相册选", kind: .secondary) { session.navigate(.capture(subject: .math)) }
                    DCButton("手动输入题目", kind: .secondary) { session.navigate(.mathTutor(sessionId: "manual")) }
                }
            }
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    DCButton("继续上次") { session.navigate(.mathTutor(sessionId: session.home?.resume?.mathSessionId ?? "resume")) }
                    DCButton("今日练一题", kind: .secondary) { session.navigate(.mathPractice(variantId: "daily", challengeId: nil)) }
                    DCButton("今日挑战", kind: .secondary) { session.navigate(.dailyChallenge) }
                    DCButton("数学错题本", kind: .secondary) { session.navigate(.wrongBook) }
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("数学入口")
    }
}

public struct MathTutorView: View {
    @Bindable var session: AppSession
    @State private var askText = ""
    @State private var confirmedAsk = ""
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("把不会的地方圈起来").font(DesignTokens.FontToken.cardTitle)
                    Text("辅导进行到第 2 步后换题会先确认，原题保持 IN_PROGRESS。")
                    DCButton("认一认 / 换题", kind: .secondary) {
                        session.overlay = .mathSwitchConfirm
                    }
                }
            }
            DCCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("试一试").font(DesignTokens.FontToken.cardTitle)
                    TextField("写下你的想法，或先语音问问", text: $askText)
                        .textFieldStyle(.roundedBorder)
                    DCButton("语音问问") {
                        Task { await voiceAsk() }
                    }
                    if !confirmedAsk.isEmpty {
                        Text("将提交：\(confirmedAsk)")
                        DCButton("确认后按文本提交") {
                            Task { await submitAsk() }
                        }
                    }
                    DCDegradedBanner(ProductCopy.aiBusy)
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("数学辅导")
    }

    private func voiceAsk() async {
        session.banner = "语音问问只在端侧识别，确认后按文本提交，不上传原声"
        confirmedAsk = askText
    }

    private func submitAsk() async {
        let body = MathTurnRequest.voiceAsk(version: 1, confirmedText: confirmedAsk)
        do {
            let endpoint = try Endpoints.mathTurn(sessionId: "current", body: body)
            _ = try await session.authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
        } catch {
            session.banner = ProductCopy.aiBusy
        }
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

public struct CapturePlaceholderView: View {
    @Bindable var session: AppSession
    let subject: CaptureSubject
    public init(session: AppSession, subject: CaptureSubject) {
        self.session = session
        self.subject = subject
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(subject == .math ? "拍照圈题 · 数学" : "拍照圈题 · 英文")
                .font(DesignTokens.FontToken.planTitle)
            CameraPreviewHost().frame(height: 360).clipShape(RoundedRectangle(cornerRadius: 24))
            Text("圈选阈值在纯 Swift Core 中校验：长度、闭合、面积、是否落在照片内。")
            DCButton("申请相机权限") {
                Task { _ = await session.camera.requestPermission() }
            }
            DCButton("确认识别", kind: .secondary) {
                if subject == .math {
                    session.navigate(.mathTutor(sessionId: "new"))
                } else {
                    session.navigate(.englishPractice(sessionId: "new"))
                }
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

public struct IncompleteReasonView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("今天完不成？告诉爸爸").font(DesignTokens.FontToken.cardTitle)
            Text("首页默认说明剩余全部。可录音，也可选标签。")
            HStack {
                ForEach([ReasonTag.lateClass, .lotsOfHomework, .tired], id: \.self) { tag in
                    Button(tag.label) {
                        Task { await session.submitIncompleteReason(tag: tag) }
                    }
                    .dcMinTouch()
                    .padding(.horizontal, 12)
                    .background(DesignTokens.ColorToken.amberFill)
                    .clipShape(Capsule())
                }
            }
            DCButton("关闭", kind: .secondary) { session.overlay = nil }
        }
        .padding(28)
    }
}

public struct CelebrationView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }
    public var body: some View {
        DCModal {
            VStack(spacing: 16) {
                Circle()
                    .fill(DesignTokens.ColorToken.noteFill)
                    .frame(width: 192, height: 192)
                    .overlay(Image(systemName: "person.crop.circle.fill").font(.system(size: 96)).foregroundStyle(DesignTokens.ColorToken.dad))
                Text("你刷新自己的记录啦！").font(DesignTokens.FontToken.pbTitle)
                Text("成绩以服务器确认为准").font(DesignTokens.FontToken.body)
                DCButton("好开心", kind: .dad) { session.overlay = nil }
                Button("查看我的记录") {
                    session.overlay = nil
                    session.navigate(.personalBest)
                }
            }
        }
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
