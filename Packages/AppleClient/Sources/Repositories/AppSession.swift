import Algorithms
import Domain
import Foundation
import Observation
import SwiftData
import UIKit
import Wire

final class TokenBox: @unchecked Sendable {
    var value: String?
}

@MainActor
@Observable
public final class AppSession {
    public var isBound = false
    public var nickname: String = ""
    public var dadAvatarMediaId: String?
    public var bootstrap: BootstrapDTO?
    public var home: HomeDTO?
    public var weeklyPlan: WeeklyPlanDTO?
    public var pairingError: String?
    public var isLoading = false
    public var banner: String?
    public var path: [AppRoute] = []
    public var overlay: OverlayRoute?
    public var pendingDeepLink: DeepLinkIntent?
    public var highlightPending = false
    public var explainedSuccessVisible = false
    public var explainedItemsLabel = ""
    public var explainedReasonId: String?
    public var explainedReasonVersion: Int?
    public var mathSwitchPrompt: String?
    public var parentToken: String?
    public var parentTokenExpiresAt: Date?
    public var playback = PlaybackProgress()
    public var activityTypes: [ActivityTypeDTO] = []
    public var optionalAssignment: DailyOptionalAssignmentDTO?
    public var lastSwapNote: String?
    public var celebration: ActivityRecordResponse?
    public var celebrationVoiceMediaId: String?
    public var pendingOutboxCount = 0
    public var conflictBanner: String?
    public var mathState = MathTutorState.empty
    public var mathResponse: MathSessionResponse?
    public var captureImage: UIImage?
    public var captureNormalizedPoints: [Point2D] = []
    public var captureFailure: String?
    public var cropPreview: UIImage?
    public var recognizedText: String = ""
    public var recognitionId: String?
    public var incompleteDraftTag: ReasonTag?
    public var incompleteDraftTranscript: String = ""
    public var incompleteVoicePath: String?
    public var incompleteVoiceDuration: Double = 0
    public var recordingLevels: [Float] = []
    public var isRecordingReason = false
    public var lastActivityHint: String?
    public var variantQuestion: MathVariantDTO?
    public var variantFeedback: String?
    public var mistakes: [MistakeItemDTO] = []
    public var permissionGuide: String?

    public let tokenStore: DeviceTokenStore
    public let familyStore: FamilyConfigStore
    public let files = MediaFileStore()
    public let audio = AudioCoordinator()
    public let speech = SystemSpeechLeader()
    public let recognizer = SystemOnDeviceRecognizer()
    public let notifications = LocalNotificationScheduler()
    public let camera = SystemCameraCapture()
    public let cropper = CoreSelectionCropper()
    public let cameraSession = CameraSessionController()
    public private(set) var playbackClient: MediaPlaybackService

    private let tokenBox = TokenBox()
    private var deviceToken: String? {
        didSet { tokenBox.value = deviceToken }
    }
    private let transport: HTTPTransport
    private var snapshotStore: SnapshotStore?
    private var outboxStore: OutboxStore
    private var processor: OutboxProcessor?
    private let monitor = NetworkRecoveryMonitor()
    private var sequence = 1
    private var progressTimer: Timer?
    private var generation = 1

    public init(
        tokenStore: DeviceTokenStore = KeychainTokenStore(),
        familyStore: FamilyConfigStore = UserDefaultsFamilyStore(),
        transport: HTTPTransport = URLSessionTransport(),
        container: ModelContainer? = nil
    ) {
        self.tokenStore = tokenStore
        self.familyStore = familyStore
        self.transport = transport
        if let container {
            self.snapshotStore = SwiftDataSnapshotStore(container: container)
            self.outboxStore = BridgedOutboxStore(container: container)
        } else {
            self.outboxStore = MemoryOutboxStore()
        }
        self.nickname = familyStore.loadNickname() ?? ""
        self.playbackClient = MediaPlaybackService(client: DefaultAPIClient(transport: transport, tokenProvider: { nil }))
        restoreBinding()
        rebuildClients()
        notifications.onDeepLink = { [weak self] intent in
            Task { @MainActor in
                self?.handleDeepLink(intent)
            }
        }
        audio.onPlaybackFinished = { [weak self] in
            Task { @MainActor in
                self?.playback.isPlaying = false
            }
        }
        audio.onMeter = { [weak self] power, time in
            Task { @MainActor in
                guard let self else { return }
                self.incompleteVoiceDuration = time
                let normalized = max(0, min(1, (power + 50) / 50))
                self.recordingLevels.append(normalized)
                if self.recordingLevels.count > 32 {
                    self.recordingLevels.removeFirst(self.recordingLevels.count - 32)
                }
            }
        }
        audio.onRecordingFinished = { [weak self] in
            Task { @MainActor in
                self?.isRecordingReason = false
            }
        }
        monitor.onAvailable = { [weak self] in
            Task { @MainActor in
                await self?.drainOutbox()
            }
        }
        monitor.start()
    }

    public var playbackService: MediaPlaybackService { playbackClient }

    public func attach(container: ModelContainer) {
        snapshotStore = SwiftDataSnapshotStore(container: container)
        outboxStore = BridgedOutboxStore(container: container)
        rebuildClients()
        loadCachedHome()
    }

    public func restoreBinding() {
        if let binding = try? tokenStore.load() {
            deviceToken = binding.deviceToken
            isBound = true
        } else {
            isBound = false
        }
    }

    public func bind(pairingCode: String) async {
        pairingError = nil
        isLoading = true
        defer { isLoading = false }
        let deviceId = installationId()
        do {
            let endpoint = try Endpoints.bind(
                BindDeviceRequest(pairingCode: pairingCode, deviceId: deviceId, deviceName: "iPad")
            )
            let client = DefaultAPIClient(transport: transport, tokenProvider: { nil })
            let delivery = try await client.send(endpoint, idempotencyKey: UUID().uuidString)
            guard case .finished(let response) = delivery else {
                pairingError = "配对还在处理，请稍后再试"
                return
            }
            let binding = DeviceBinding(
                deviceToken: response.deviceToken,
                deviceBindingId: response.deviceBindingId,
                familyId: response.familyId,
                childId: response.childId,
                deviceId: deviceId
            )
            try tokenStore.save(binding)
            deviceToken = response.deviceToken
            isBound = true
            rebuildClients()
            await refreshBootstrap()
            await refreshHome()
        } catch APIError.unauthenticated {
            pairingError = "配对码无效或已过期，请向爸爸要一个新的"
        } catch {
            pairingError = "现在连不上，配对码还留着，请检查网络后再试"
        }
    }

    public func refreshBootstrap() async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.bootstrap(), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                bootstrap = dto
                nickname = dto.child.nickname
                familyStore.saveNickname(dto.child.nickname)
                dadAvatarMediaId = dto.dadAvatar?.mediaId
            }
        } catch APIError.deviceRevoked {
            await revokeLocal()
        } catch {
            banner = "家庭配置暂时没刷新成功，先用上次保存的昵称"
        }
    }

    public func refreshHome() async {
        loadCachedHome()
        do {
            let delivery = try await authorizedClient().send(Endpoints.home(date: nil), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                home = dto
                persistHome(dto)
                if dto.incompleteReasons.contains(where: { $0.status == "active" }) {
                    explainedSuccessVisible = true
                    explainedItemsLabel = explainedLabel(from: dto)
                    explainedReasonId = dto.incompleteReasons.first?.id
                }
            }
            await refreshOptionalAssignment()
            await refreshActivityTypes()
            await drainOutbox()
        } catch APIError.deviceRevoked {
            await revokeLocal()
        } catch {
            if home == nil {
                banner = ProductCopy.waitingSync
            }
        }
    }

    public func refreshWeeklyPlan(nextWeek: Bool) async {
        let today = bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let start = nextWeek
            ? BusinessCalendar.addingDays(7, to: BusinessCalendar.weekStart(containing: today))
            : BusinessCalendar.weekStart(containing: today)
        do {
            let delivery = try await authorizedClient().send(Endpoints.weeklyPlan(weekStart: start), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                weeklyPlan = dto
            }
        } catch {
            banner = "周计划暂时读不到，草稿还在"
        }
    }

    public func refreshActivityTypes() async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.activityTypes(), idempotencyKey: nil)
            if case .finished(let page) = delivery {
                activityTypes = page.items.filter(\.isActive)
            }
        } catch {
            if activityTypes.isEmpty {
                activityTypes = presetActivityTypes()
            }
        }
    }

    public func refreshOptionalAssignment() async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.dailyOptional(date: home?.businessDate), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                optionalAssignment = dto
            }
        } catch {
            // 离线保留首页摘要
        }
    }

    public func playDadNote() async {
        guard let note = home?.dadNote, let mediaId = note.audioMediaId else { return }
        if playback.mediaId == mediaId, playback.isPlaying {
            audio.pausePlayback()
            playback.isPlaying = false
            stopProgressTimer()
            return
        }
        if playback.mediaId == mediaId, !playback.isPlaying, audio.playbackProgress(mediaId: mediaId).duration > 0 {
            try? audio.beginPlayback()
            audio.resumePlayback()
            playback.isPlaying = true
            startProgressTimer(mediaId: mediaId)
            return
        }
        speech.stop()
        audio.stopPlayback()
        do {
            let data: Data
            if let cached = files.cachedPlaybackURL(mediaId: mediaId) {
                data = try Data(contentsOf: cached)
            } else {
                data = try await playbackService.downloadPlayback(mediaId: mediaId, deviceToken: deviceToken)
                _ = try? files.cachePlayback(mediaId: mediaId, data: data)
            }
            try audio.playData(data)
            playback = PlaybackProgress(current: 0, duration: note.durationSec ?? 0, isPlaying: true, mediaId: mediaId)
            startProgressTimer(mediaId: mediaId)
            _ = try? await authorizedClient().send(Endpoints.markDadNoteRead(id: note.id), idempotencyKey: UUID().uuidString)
            _ = try? await authorizedClient().send(Endpoints.markDadNotePlayed(id: note.id), idempotencyKey: UUID().uuidString)
        } catch {
            banner = "留言暂时播不了，可以先看文字"
        }
    }

    public func playCelebrationVoice() async {
        guard let mediaId = celebrationVoiceMediaId ?? celebration?.celebration?.voiceClip?.mediaId else { return }
        do {
            let data = try await playbackService.downloadPlayback(mediaId: mediaId, deviceToken: deviceToken)
            try audio.playData(data)
            playback = PlaybackProgress(current: 0, duration: 5, isPlaying: true, mediaId: mediaId)
            startProgressTimer(mediaId: mediaId)
        } catch {
            banner = "爸爸的鼓励暂时播不了，先看看成绩吧"
        }
    }

    public func swapOptional() async {
        guard let assignment = optionalAssignment ?? homeAssignmentFallback() else {
            banner = ProductCopy.offlineOptional
            return
        }
        guard let item = assignment.assignedItems.first else { return }
        let snapshot = OptionalSwapSnapshot(
            assignmentId: assignment.id,
            planItemId: item.planItemId,
            name: item.name,
            started: item.started,
            completed: item.completed,
            explained: item.explained,
            canSwap: assignment.canSwap,
            swapUsed: assignment.swapUsed,
            swapRemaining: assignment.swapRemaining,
            locked: assignment.locked,
            version: assignment.version
        )
        guard OptionalSwapPolicy.canSwap(snapshot) else {
            banner = assignment.swapUsed ? ProductCopy.swapUsed : "这项现在不能换"
            return
        }
        let previousHome = home
        let previousAssignment = optionalAssignment
        do {
            let body = AssignmentActionRequest(planItemId: item.planItemId, version: assignment.version)
            let endpoint = try Endpoints.swapOptional(id: assignment.id, body: body)
            let key = UUID().uuidString
            enqueueJSON(method: "POST", path: "/daily-optional-assignments/\(assignment.id)/swap", payload: try JSONBody.encode(body), key: key)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: key)
            if case .finished(let dto) = delivery {
                optionalAssignment = dto
                if let from = previousAssignment?.assignedItems.first?.name, let to = dto.assignedItems.first?.name {
                    lastSwapNote = "刚才把\(from)换成了\(to)"
                }
                await refreshHome()
            }
        } catch {
            home = previousHome
            optionalAssignment = previousAssignment
            banner = "换一换没有成功，机会还在"
        }
    }

    public func startOptionalIfNeeded(planItemId: String?) async {
        guard let assignment = optionalAssignment, let planItemId else { return }
        do {
            let body = AssignmentActionRequest(planItemId: planItemId, version: assignment.version)
            let endpoint = try Endpoints.startOptional(id: assignment.id, body: body)
            _ = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
        } catch {
            // 开始失败不阻断记录
        }
    }

    public func submitActivityRecord(
        activityTypeId: String,
        value: Int?,
        planItemId: String?,
        metricType: String
    ) async {
        if let message = ActivityRecordPolicy.validate(metricType: metricType, value: value) {
            banner = message
            return
        }
        let body = CreateActivityRecordRequest(
            activityTypeId: activityTypeId,
            value: value,
            completedAt: ISO8601Stamp.shanghaiNow(),
            offline: false,
            outlierConfirmToken: nil,
            planItemId: planItemId
        )
        let key = UUID().uuidString
        do {
            let payload = try JSONBody.encode(body)
            enqueueJSON(method: "POST", path: "/activity-records", payload: payload, key: key)
            lastActivityHint = ProductCopy.waitingSync
            let endpoint = try Endpoints.createActivityRecord(body)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: key)
            if case .finished(let response) = delivery {
                lastActivityHint = nil
                celebration = response
                celebrationVoiceMediaId = response.celebration?.voiceClip?.mediaId
                if ActivityRecordPolicy.shouldCelebrate(pbOutcome: response.pbOutcome) {
                    overlay = .celebration(eventId: response.celebration?.eventId ?? response.record.id)
                } else if response.celebration?.alsoCheckedIn == true {
                    overlay = .checkInCelebration
                }
                await refreshHome()
                path.removeAll()
            }
        } catch APIError.http(let status, let code, _, let payload, _) {
            conflictBanner = OutboxScheduler.presentation(status: status, code: code).detail
            banner = conflictBanner
            if code == "OUTLIER_CONFIRM_REQUIRED", let token = payload?.confirmToken {
                await resubmitOutlier(body: body, token: token)
            }
        } catch {
            lastActivityHint = ProductCopy.offlinePB
            banner = ProductCopy.offlinePB
            await drainOutbox()
        }
    }

    public func startReasonRecording() async {
        permissionGuide = nil
        if audio.micPermissionDenied() {
            permissionGuide = "没有麦克风权限，可以选一个原因，或请爸爸在系统设置里打开麦克风。"
            return
        }
        let granted = await audio.requestMicPermission()
        guard granted else {
            permissionGuide = "没有麦克风权限，可以选一个原因告诉爸爸。"
            return
        }
        speech.stop()
        audio.stopPlayback()
        do {
            recordingLevels = []
            incompleteVoiceDuration = 0
            _ = try audio.startAACRecording(maxDuration: IncompleteReasonPolicy.maxDurationSec)
            isRecordingReason = true
        } catch {
            banner = "现在录不了，可以改选一个原因"
        }
    }

    public func stopReasonRecording() {
        audio.stopRecording()
        isRecordingReason = false
        if let url = audio.lastRecordingURL, let data = try? Data(contentsOf: url) {
            let name = "reason-\(UUID().uuidString).m4a"
            incompleteVoicePath = try? files.save(data: data, name: name)
        }
    }

    public func playReasonPreview() {
        guard let path = incompleteVoicePath else { return }
        try? audio.playLocal(url: files.url(relativePath: path))
    }

    public func transcribeReason() async {
        guard let path = incompleteVoicePath else { return }
        let allowed = await recognizer.requestAuthorization()
        guard allowed, recognizer.isOnDeviceAvailable(locale: "zh-CN") else {
            banner = "端侧识别暂时不可用，可以直接发送原声或选标签"
            return
        }
        do {
            incompleteDraftTranscript = try await recognizer.recognizeFile(url: files.url(relativePath: path), locale: "zh-CN")
        } catch {
            banner = "这次没听清，可以重录或直接发送原声"
        }
    }

    public func submitIncompleteReason(tag: ReasonTag?, scope: IncompleteScope) async {
        let date = home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        let unfinished = ((home?.plan.mandatory ?? []) + (home?.plan.optional ?? []))
            .filter { $0.status != "completed" && !$0.explained }
        let ids: [String]
        let targetType: String
        switch scope {
        case .allRemaining:
            ids = unfinished.map(\.planItemId)
            targetType = "all_remaining"
        case .single(let planItemId):
            ids = [planItemId]
            targetType = "single"
        }
        let tagValue = tag?.rawValue ?? incompleteDraftTag?.rawValue
        guard IncompleteReasonPolicy.canSubmit(
            voiceMediaId: nil,
            localVoicePath: incompleteVoicePath,
            reasonTag: tagValue,
            transcript: incompleteDraftTranscript
        ) else {
            banner = "说一句，或选一个原因，再告诉爸爸"
            return
        }

        var voiceMediaId: String?
        if let path = incompleteVoicePath, tagValue == nil {
            do {
                let data = try files.load(relativePath: path)
                let upload = Endpoints.uploadIncompleteVoice(file: data)
                let delivery = try await authorizedClient().send(upload, idempotencyKey: UUID().uuidString)
                if case .finished(let dto) = delivery {
                    voiceMediaId = dto.mediaId
                }
            } catch {
                let uploadId = UUID().uuidString
                enqueueMedia(id: uploadId, path: "/incomplete-reasons/voices", relativePath: path)
                banner = ProductCopy.waitingSync
            }
        }

        let body = CreateIncompleteReasonRequest(
            businessDate: date,
            targetType: targetType,
            targetItemIds: ids,
            voiceMediaId: voiceMediaId,
            transcript: incompleteDraftTranscript.isEmpty ? nil : incompleteDraftTranscript,
            reasonTag: tagValue,
            planVersion: home?.checkIn.version ?? weeklyPlan?.version ?? 0,
            assignmentVersion: home?.optionalAssignment?.version ?? optionalAssignment?.version,
            overwriteConfirmed: false
        )
        do {
            let endpoint = try Endpoints.createIncompleteReason(body)
            let key = UUID().uuidString
            enqueueJSON(method: "POST", path: "/incomplete-reasons", payload: try JSONBody.encode(body), key: key)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: key)
            if case .finished(let response) = delivery {
                overlay = nil
                explainedSuccessVisible = true
                explainedReasonId = response.reason.id
                explainedReasonVersion = response.reason.version
                explainedItemsLabel = unfinished.filter { ids.contains($0.planItemId) }.map(\.name).joined(separator: "、") + " · 已说明原因"
                banner = IncompleteReasonPolicy.successCopy(serverMessage: response.successMessage)
                clearReasonDraft()
                await refreshHome()
            }
        } catch {
            banner = "说明还没发出去，草稿还在"
        }
    }

    public func withdrawIncompleteReason() async {
        guard let id = explainedReasonId, let version = explainedReasonVersion else {
            explainedSuccessVisible = false
            return
        }
        do {
            _ = try await authorizedClient().send(Endpoints.deleteIncompleteReason(id: id, version: version), idempotencyKey: UUID().uuidString)
            explainedSuccessVisible = false
            explainedReasonId = nil
            await refreshHome()
        } catch {
            banner = "撤回没有成功，请稍后再试"
        }
    }

    public func confirmParent(passphrase: String) async -> Bool {
        do {
            let endpoint = try Endpoints.parentVerification(ParentVerificationRequest(passphrase: passphrase))
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                parentToken = response.parentVerificationToken
                return true
            }
        } catch {
            banner = "家长验证没有通过"
        }
        return false
    }

    public func saveNickname(_ value: String) async {
        guard let token = parentToken, let version = bootstrap?.family.settingsVersion else {
            overlay = .parentVerification
            return
        }
        do {
            let endpoint = try Endpoints.patchFamilySettings(
                PatchFamilySettingsRequest(version: version, nickname: value),
                parentToken: token
            )
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            if case .finished(let dto) = delivery {
                bootstrap = dto
                nickname = dto.child.nickname
                familyStore.saveNickname(dto.child.nickname)
            }
        } catch {
            banner = "昵称没有保存成功"
        }
    }

    public func navigate(_ route: AppRoute) {
        if route == .home {
            path.removeAll()
            return
        }
        path.append(route)
    }

    public func handleDeepLink(_ intent: DeepLinkIntent) {
        pendingDeepLink = intent
        if audio.occupancy == .recording {
            banner = "正在录音，先保护当前内容"
            return
        }
        path.removeAll()
        highlightPending = true
        Task { await refreshHome() }
    }

    public func authorizedClient() -> APIClient {
        let box = tokenBox
        return DefaultAPIClient(transport: transport, tokenProvider: { box.value })
    }

    public func drainOutbox() async {
        await processor?.drain()
        pendingOutboxCount = (processor.flatMap { _ in try? outboxStore.loadAll() } ?? []).filter { $0.state != "acknowledged" }.count
        if let conflict = await processor?.lastConflict {
            conflictBanner = "\(conflict.title)：\(conflict.detail)"
            banner = conflictBanner
        }
    }

    func enqueueJSON(method: String, path: String, payload: Data, key: String, dependsOn: String? = nil) {
        let item = OutboxItem(
            generation: generation,
            sequence: sequence,
            method: method,
            path: path,
            payloadJSON: payload,
            idempotencyKey: key,
            dependsOn: dependsOn,
            originalTime: Date(),
            state: .queued
        )
        sequence += 1
        try? processorEnqueue(item)
    }

    func enqueueMedia(id: String, path: String, relativePath: String) {
        let item = OutboxItem(
            id: id,
            generation: generation,
            sequence: sequence,
            method: "POST",
            path: path,
            mediaRelativePath: relativePath,
            originalTime: Date(),
            state: .queued
        )
        sequence += 1
        try? processorEnqueue(item)
    }

    private func processorEnqueue(_ item: OutboxItem) throws {
        try outboxStore.upsert(
            OutboxRecord(
                id: item.id,
                generation: item.generation,
                sequence: item.sequence,
                method: item.method,
                path: item.path,
                payloadJSON: item.payloadJSON,
                mediaRelativePath: item.mediaRelativePath,
                idempotencyKey: item.idempotencyKey,
                dependsOn: item.dependsOn,
                originalTime: item.originalTime,
                attemptCount: item.attemptCount,
                nextRetryAt: item.nextRetryAt,
                state: item.state.rawValue,
                jobId: item.jobId,
                lastErrorCode: item.lastErrorCode,
                uploadedMediaId: item.uploadedMediaId
            )
        )
    }

    private func rebuildClients() {
        let client = authorizedClient()
        processor = OutboxProcessor(store: outboxStore, client: client, files: files)
        playbackClient = MediaPlaybackService(client: client)
    }

    private func persistHome(_ dto: HomeDTO) {
        guard let data = try? JSONEncoder().encode(dto) else { return }
        try? snapshotStore?.saveHomeJSON(data, date: dto.businessDate)
    }

    private func loadCachedHome() {
        let date = bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        guard home == nil, let data = try? snapshotStore?.loadHomeJSON(date: date) else { return }
        home = try? JSONDecoder().decode(HomeDTO.self, from: data)
    }

    private func startProgressTimer(mediaId: String) {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.playback = self.audio.playbackProgress(mediaId: mediaId)
            }
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func homeAssignmentFallback() -> DailyOptionalAssignmentDTO? {
        guard let summary = home?.optionalAssignment, let item = home?.plan.optional.first else { return nil }
        return DailyOptionalAssignmentDTO(
            id: summary.id,
            businessDate: home?.businessDate ?? BusinessCalendar.businessDate(from: Date()),
            assignedItems: [
                OptionalAssignedItemDTO(
                    planItemId: item.planItemId,
                    activityTypeId: item.activityTypeId,
                    name: item.name,
                    started: summary.startedItemIds.contains(item.planItemId),
                    completed: item.status == "completed",
                    explained: item.explained
                )
            ],
            swapRemaining: summary.swapRemaining,
            swapUsed: summary.swapUsed,
            canSwap: !summary.swapUsed && !summary.locked,
            noCandidateReason: nil,
            locked: summary.locked,
            version: summary.version,
            replacementHistory: summary.replacementHistory
        )
    }

    private func explainedLabel(from dto: HomeDTO) -> String {
        let ids = Set(dto.incompleteReasons.flatMap(\.targetItemIds))
        let names = (dto.plan.mandatory + dto.plan.optional).filter { ids.contains($0.planItemId) }.map(\.name)
        return names.isEmpty ? "已说明原因" : names.joined(separator: "、") + " · 已说明原因"
    }

    private func clearReasonDraft() {
        if let path = incompleteVoicePath { files.delete(relativePath: path) }
        incompleteVoicePath = nil
        incompleteDraftTag = nil
        incompleteDraftTranscript = ""
        incompleteVoiceDuration = 0
        recordingLevels = []
    }

    private func resubmitOutlier(body: CreateActivityRecordRequest, token: String) async {
        var next = body
        next.outlierConfirmToken = token
        do {
            let endpoint = try Endpoints.createActivityRecord(next)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                celebration = response
                if ActivityRecordPolicy.shouldCelebrate(pbOutcome: response.pbOutcome) {
                    overlay = .celebration(eventId: response.celebration?.eventId ?? response.record.id)
                }
                await refreshHome()
            }
        } catch {
            banner = "成绩还需要再确认一次"
        }
    }

    private func presetActivityTypes() -> [ActivityTypeDTO] {
        [
            ActivityTypeDTO(id: "piano", code: "piano", name: "钢琴", category: "interest", iconKey: "piano", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "dance", code: "dance", name: "舞蹈", category: "interest", iconKey: "dance", metricType: "minutes", unit: "分钟", pbEnabled: true, softLimit: 120, hardLimit: 1440, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "rope", code: "rope", name: "跳绳", category: "sport", iconKey: "rope", metricType: "count", unit: "个", pbEnabled: true, softLimit: 1000, hardLimit: 99999, isPreset: true, isActive: true, version: 1),
            ActivityTypeDTO(id: "juggling", code: "juggling", name: "颠球", category: "sport", iconKey: "soccer", metricType: "count", unit: "个", pbEnabled: true, softLimit: 500, hardLimit: 99999, isPreset: true, isActive: true, version: 1)
        ]
    }

    private func revokeLocal() async {
        generation += 1
        try? tokenStore.clear()
        deviceToken = nil
        isBound = false
        home = nil
        bootstrap = nil
        path.removeAll()
        await playbackService.clear()
    }

    private func installationId() -> String {
        let key = "dc.install.id"
        if let existing = UserDefaults.standard.string(forKey: key) { return existing }
        let value = UUID().uuidString
        UserDefaults.standard.set(value, forKey: key)
        return value
    }
}
