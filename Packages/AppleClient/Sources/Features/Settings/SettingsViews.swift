import Algorithms
import Domain
import SwiftUI
import Wire

public struct SettingsView: View {
    @Bindable var session: AppSession
    @State private var section = 0
    @State private var nicknameDraft = ""
    @State private var firstTime = "18:30"
    @State private var secondTime = "20:00"
    @State private var remindersEnabled = true
    @State private var secondEnabled = false
    @State private var confirmMedia = false
    @State private var confirmOutbox = false
    @State private var confirmUnbind = false
    @State private var muteOn = false

    public init(session: AppSession) { self.session = session }

    public var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                settingsTab("本地提醒", "bell", 0)
                settingsTab("声音与播放", "speaker.wave.2", 1)
                    .accessibilityIdentifier("settings.sound.tab")
                settingsTab("权限状态", "checkmark.shield", 2)
                settingsTab("家庭管理", "lock", 3)
            }
            .frame(width: 220)
            DCCard {
                switch section {
                case 0: reminderPane
                case 1: soundPane
                case 2: permissionPane
                default: familyPane
                }
            }
        }
        .padding(DesignTokens.Space.landscapeMargin)
        .background(DesignTokens.ColorToken.paper.ignoresSafeArea())
        .navigationTitle("设置")
        .task {
            await session.refreshReminders()
            session.refreshStorageOverview()
            session.loadDeviceInfoFallback()
            nicknameDraft = session.nickname
            muteOn = session.isMuted
            if let settings = session.reminderSettings {
                remindersEnabled = settings.enabled
                firstTime = settings.firstTime
                secondEnabled = settings.secondEnabled
                secondTime = settings.secondTime
            }
        }
        .alert("清理本地缓存？", isPresented: $confirmMedia) {
            Button("取消", role: .cancel) {}
            Button("清理", role: .destructive) { session.clearLocalMediaCache() }
        } message: {
            Text(PrivacyCleanupPolicy.mediaConfirm)
        }
        .alert("清理待同步队列？", isPresented: $confirmOutbox) {
            Button("取消", role: .cancel) {}
            Button("清理", role: .destructive) { session.clearPendingOutbox() }
        } message: {
            Text(PrivacyCleanupPolicy.outboxConfirm)
        }
        .alert("解绑这台 iPad？", isPresented: $confirmUnbind) {
            Button("取消", role: .cancel) {}
            Button("解绑", role: .destructive) {
                Task { await session.unbindDevice() }
            }
        } message: {
            Text(PrivacyCleanupPolicy.unbindConfirm)
        }
    }

    private var reminderPane: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("本地提醒").font(DesignTokens.FontToken.cardTitle)
            Toggle(isOn: $remindersEnabled) {
                VStack(alignment: .leading) {
                    Text("每天提醒我")
                    Text("到时间轻轻提醒一下，已经打卡就不提醒")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
            }
            HStack {
                Text("第一次提醒")
                Spacer()
                TextField("18:30", text: $firstTime)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
            }
            Toggle(isOn: $secondEnabled) {
                VStack(alignment: .leading) {
                    Text("第二次提醒")
                    Text("可选，要比第一次提醒晚")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
            }
            HStack {
                Text("通知权限")
                Spacer()
                Text("已允许").foregroundStyle(DesignTokens.ColorToken.choiceStrong)
            }
            DCDegradedBanner("提醒示例：\(ProductCopy.reminderLockScreen) 休息日和还没安排的日子不会提醒。")
            DCButton("保存提醒") {
                Task {
                    await session.saveReminders(
                        ReminderSettingsDTO(
                            enabled: remindersEnabled,
                            firstTime: firstTime,
                            secondEnabled: secondEnabled,
                            secondTime: secondTime,
                            timezone: "Asia/Shanghai",
                            version: session.reminderSettings?.version ?? 1
                        )
                    )
                    _ = await session.notifications.requestAuthorization()
                }
            }
        }
    }

    private var soundPane: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("声音与播放").font(DesignTokens.FontToken.cardTitle)
            // 独立 Switch + 本地状态：避免自定义 Binding 与整行点击叠在一起导致 XCUITest 读到 value 0，
            // 也避免一次点击被行手势和开关各切一次。
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("静音")
                    Text("打开后不自动播放问候、打卡和破纪录语音。留言仍可主动点播。")
                        .font(DesignTokens.FontToken.caption)
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
                Spacer(minLength: 12)
                Toggle("静音", isOn: $muteOn)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .accessibilityIdentifier(MutePlaybackPolicy.accessibilityIdentifier)
                    .accessibilityLabel("静音")
            }
            .onChange(of: muteOn) { _, value in
                session.setMuted(value)
            }
            .onAppear {
                muteOn = session.isMuted
            }
            Text("领读、录音、回放和爸爸语音共用同一套音频互斥，同一时间只占用一种。")
            Text("播放云端音频前会先申请短时播放地址。")
                .foregroundStyle(DesignTokens.ColorToken.secondary)
        }
    }

    private var permissionPane: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("权限状态").font(DesignTokens.FontToken.cardTitle)
            if CameraPermissionPolicy.showsCameraPermissionUI() {
                Text("相机：首次拍照时申请")
            }
            Text("麦克风：首次录音时申请")
            Text("语音识别：强制端侧，不转云端")
            Text("通知：锁屏只显示通用文案")
        }
    }

    private var familyPane: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("家庭管理").font(DesignTokens.FontToken.cardTitle)
            if !ParentGatePolicy.isTokenValid(token: session.parentToken, expiresAt: session.parentTokenExpiresAt, now: Date()) {
                DCDegradedBanner("修改昵称、头像、爸爸语音、配对和隐私清理前，需要爸爸先完成家长验证。")
                DCButton("请爸爸验证") { session.overlay = .parentVerification }
            } else {
                familyEditor
                pairingPane
                privacyPane
            }
        }
    }

    private var familyEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("当前昵称：\(session.nickname.isEmpty ? "尚未读取" : session.nickname)")
            TextField("新昵称", text: $nicknameDraft)
                .textFieldStyle(.roundedBorder)
            Text("爸爸头像：\(session.dadAvatarMediaId == nil ? "尚未配置，首页使用家庭默认头像" : "已配置")")
            Text("爸爸语音风格")
            Picker("爸爸语音风格", selection: $session.dadVoiceStyle) {
                Text("鼓励").tag("鼓励")
                Text("轻松").tag("轻松")
                Text("认真").tag("认真")
            }
            .pickerStyle(.segmented)
            DCButton("保存家庭配置") {
                Task {
                    await session.saveFamilySettings(
                        nickname: nicknameDraft,
                        dadAvatarId: session.bootstrap?.dadAvatar?.id,
                        dadPhotoIds: session.bootstrap?.dadPhotos.map(\.id),
                        clips: session.bootstrap?.encouragementClipsByScene
                    )
                }
            }
        }
    }

    private var pairingPane: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("配对管理").font(DesignTokens.FontToken.cardTitle)
            Text("设备编号：\(session.currentBinding?.deviceBindingId ?? "未读取")")
            Text("安装标识：\(session.currentBinding?.deviceId ?? "未读取")")
            Text("完整解绑也可由爸爸在手机日报里撤销设备。")
                .font(DesignTokens.FontToken.caption)
                .foregroundStyle(DesignTokens.ColorToken.secondary)
            DCButton("重新配对 / 解绑", kind: .secondary) {
                if session.requireParentGate() {
                    confirmUnbind = true
                }
            }
        }
    }

    private var privacyPane: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("隐私与数据清理").font(DesignTokens.FontToken.cardTitle)
            Text("本地媒体占用：\(session.storageOverview.mediaLabel)")
            Text("音频 \(session.storageOverview.audioFileCount) 个 · 图片 \(session.storageOverview.imageFileCount) 个")
            Text("待同步 \(session.storageOverview.pendingOutboxCount) 条")
            DCButton("查看待同步记录", kind: .secondary) {
                session.navigate(.pendingSync)
            }
            DCButton("清理本地音频和图片缓存", kind: .secondary) {
                if session.requireParentGate() { confirmMedia = true }
            }
            DCButton("清理待同步队列", kind: .secondary) {
                if session.requireParentGate() { confirmOutbox = true }
            }
        }
    }

    private func settingsTab(_ title: String, _ icon: String, _ index: Int) -> some View {
        Button {
            if index == 3, !session.requireParentGate() { return }
            section = index
        } label: {
            HStack {
                Image(systemName: icon)
                Text(title)
                Spacer()
                if index == 3 {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .padding(.horizontal, 12)
            .background(section == index ? DesignTokens.ColorToken.surface : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

public struct TimeAnomalyConfirmView: View {
    @Bindable var session: AppSession
    public init(session: AppSession) { self.session = session }

    public var body: some View {
        DCModal {
            VStack(alignment: .leading, spacing: 16) {
                Text("请确认这条记录的时间")
                    .font(DesignTokens.FontToken.cardTitle)
                Text(session.timeAnomalyState.prompt?.message ?? TimeAnomalyPolicy.defaultMessage)
                if let prompt = session.timeAnomalyState.prompt {
                    Text(TimeAnomalyPolicy.reasonLabel(prompt.reason))
                        .foregroundStyle(DesignTokens.ColorToken.secondary)
                    Text("记录时间：\(prompt.clientCompletedAt ?? prompt.originalCompletedAt)")
                        .font(DesignTokens.FontToken.caption)
                    if let server = prompt.serverNow {
                        Text("服务器时间：\(server)")
                            .font(DesignTokens.FontToken.caption)
                    }
                }
                DCButton(TimeAnomalyPolicy.keepTitle) {
                    Task { await session.confirmTimeAnomaly(.keepRecordedTime) }
                }
                DCButton(TimeAnomalyPolicy.serverTitle, kind: .secondary) {
                    Task { await session.confirmTimeAnomaly(.useServerTime) }
                }
                DCButton("先不保存", kind: .secondary) {
                    session.cancelTimeAnomaly()
                }
            }
        }
    }
}
