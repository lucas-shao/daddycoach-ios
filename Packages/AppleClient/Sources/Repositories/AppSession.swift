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
    public var dadAvatarImage: UIImage?
    public var celebrationPhotoImage: UIImage?
    public var bootstrap: BootstrapDTO?
    public var home: HomeDTO?
    public var weeklyPlan: WeeklyPlanDTO?
    public var weeklyPlanCache: [String: WeeklyPlanDTO] = [:]
    public var pairingError: String?
    public var isLoading = false
    public var banner: String?
    public var path: [AppRoute] = []
    public var growthFocusDateISO: String?
    public var growthPreferredSegment: String = "calendar"
    public var growthCalendarVisibleMonth: YearMonth?
    public var growthCalendarSelectedDate: BusinessDate?
    public var cachedCheckInMonths: [String: CheckInMonthDTO] = [:]
    public var cachedCheckInDetails: [String: CheckInDetailDTO] = [:]
    public var cachedPersonalBests: [PersonalBestItemDTO]?
    public var cachedRecordMetrics: [String: RecordMetricsSnapshot] = [:]
    public var navigationInstanceId = UUID().uuidString
    public var pendingRecordOrigin: RecordNavigationPolicy.Origin?
    public var overlay: OverlayRoute?
    public var shareCardPresentation: ShareCardPresentation?
    public var shareCardReturnOverlay: OverlayRoute?
    public var suppressCelebrationAutoPlay = false
    public var planCompletePromptVisible = false
    public var planCompleteBackfillVisible = false
    public var localPendingActivityRecords: [ActivityRecordDTO] = []
    public var pendingDeepLink: DeepLinkIntent?
    public var highlightPending = false
    public var explainedSuccessVisible = false
    public var explainedItemsLabel = ""
    public var explainedReasonId: String?
    public var explainedReasonVersion: Int?
    public var explainedReasonDisplay = ""
    public var explainedReasonTranscript = ""
    public var explainedReasonTag: ReasonTag?
    public var explainedReasonHasVoice = false
    public var explainedReasonDurationSec: Double?
    public var explainedReasonContentDeleted = false
    public var weekCheckInDays: [CheckInMonthDayDTO] = []
    public var expandedHomeActivityIds: Set<String> = []
    public var homeEditOpenedOn: BusinessDate?
    public var mathSwitchPrompt: String?
    public var parentToken: String?
    public var parentTokenExpiresAt: Date?
    public var playback = PlaybackProgress()
    public var activityTypes: [ActivityTypeDTO] = []
    public var activityTypeCatalog: [ActivityTypeDTO] = []
    public var optionalAssignment: DailyOptionalAssignmentDTO?
    public var lastSwapNote: String?
    public var celebration: ActivityRecordResponse?
    public var celebrationVoiceMediaId: String?
    var lastCelebrationPhotoId: String?
    var lastVoiceClipIdByScene: [String: String] = [:]
    var dadImageCache: [String: UIImage] = [:]
    var imageLoadTasks: [String: Task<UIImage?, Never>] = [:]
    var imageDownloadHandler: ((String) async throws -> Data)?
    var refreshHomeRunning = false
    var refreshHomeNeedsRerun = false
    var refreshHomeWaiters: [CheckedContinuation<Void, Never>] = []
    var celebrationPrefetchTask: Task<Void, Never>?
    public var pendingOutboxCount = 0
    public var pendingOutboxRows: [PendingOutboxRow] = []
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
    public var todayActivityRecords: [ActivityRecordDTO] = []
    var cachedActivityRecordsByDate: [String: [ActivityRecordDTO]] = [:]
    var cachedBreakthroughEvents: [ShareCardBreakthroughSnapshot] = []
    var checkInDetailGenerations: [String: Int] = [:]
    var checkInDetailTasks: [String: Task<CheckInDetailDTO, Error>] = [:]
    var checkInDetailTaskTokens: [String: UUID] = [:]
    var checkInMonthTasks: [String: Task<CheckInMonthDTO, Error>] = [:]
    var checkInMonthTaskTokens: [String: UUID] = [:]
    var personalBestsTask: Task<[PersonalBestItemDTO], Error>?
    var recordMetricsTasks: [String: Task<RecordMetricsSnapshot, Error>] = [:]
    var activityTypesRefreshTask: Task<Void, Never>?
    public var isSavingActivity = false
    public var recordToast: String?
    public var variantQuestion: MathVariantDTO?
    public var variantFeedback: String?
    public var mistakes: [MistakeItemDTO] = []
    public var permissionGuide: String?
    public var timeAnomalyState = TimeAnomalyState.idle
    public var pendingActivityRequest: CreateActivityRecordRequest?
    public var challengeList: DailyChallengeListDTO?
    public var currentChallenge: DailyChallengeDetailDTO?
    public var challengeFeedback: String?
    public var challengeHint: String?
    public var challengeDegraded = false
    public var wrongBookFilter: WrongBookFilter = .review
    public var wrongBookSubject: String? = "math"
    public var mistakeDetail: MistakeDetailDTO?
    public var mistakeImageData: Data?
    public var englishPhrases: [EnglishPhraseDTO] = []
    public var englishSession: EnglishSessionResponse?
    public var englishTargetIndex = 0
    public var englishSlow = false
    public var englishSpokenOffset = 0
    public var englishRecordingPath: String?
    public var englishRecognizedText = ""
    public var englishAlignment: AlignmentResult?
    public var englishScore = EnglishScorePresentation(showsNumericScore: false, accuracy: nil, encouragement: "", wordTones: [])
    public var englishFeedback: String?
    public var englishAttemptCount = 0
    public var isRecordingEnglish = false
    public var reminderSettings: ReminderSettingsDTO?
    public var storageOverview = LocalStorageOverview(mediaBytes: 0, audioFileCount: 0, imageFileCount: 0, pendingOutboxCount: 0, snapshotCount: 0)
    public var currentBinding: DeviceBinding?
    public var dadVoiceStyle: String = "鼓励"
    public var captureSubject: CaptureSubject = .math
    public var lastRecognitionJobId: String?
    public var isMuted = false

    public let tokenStore: DeviceTokenStore
    public let familyStore: FamilyConfigStore
    public let autoPlayStore: UserDefaultsAutoPlayStore
    public let files: MediaFileStore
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
    var currentDeviceToken: String? { deviceToken }
    private let transport: HTTPTransport
    private var snapshotStore: SnapshotStore?
    private var incompleteReasonStore: IncompleteReasonStore = MemoryIncompleteReasonStore()
    var outboxStore: OutboxStore
    private var processor: OutboxProcessor?
    private let monitor = NetworkRecoveryMonitor()
    private var sequence = 1
    private var progressTimer: Timer?
    var generation = 1
    private var greetingAutoPlayInFlight = false

    public init(
        tokenStore: DeviceTokenStore = KeychainTokenStore(),
        familyStore: FamilyConfigStore = UserDefaultsFamilyStore(),
        autoPlayStore: UserDefaultsAutoPlayStore = UserDefaultsAutoPlayStore(),
        transport: HTTPTransport = URLSessionTransport(),
        container: ModelContainer? = nil,
        files: MediaFileStore = MediaFileStore()
    ) {
        self.tokenStore = tokenStore
        self.familyStore = familyStore
        self.autoPlayStore = autoPlayStore
        self.transport = transport
        self.files = files
        if let container {
            self.snapshotStore = SwiftDataSnapshotStore(container: container)
            self.outboxStore = BridgedOutboxStore(container: container)
            self.incompleteReasonStore = SwiftDataIncompleteReasonStore(container: container)
        } else {
            self.outboxStore = MemoryOutboxStore()
        }
        self.nickname = familyStore.loadNickname() ?? ""
        self.isMuted = autoPlayStore.loadMuted()
        self.playbackClient = MediaPlaybackService(client: DefaultAPIClient(transport: transport, tokenProvider: { nil }))
        restoreCachedActivityTypes()
        restoreCachedActivityRecords()
        restoreCachedBreakthroughEvents()
        restoreBinding()
        restorePersistedDadAvatar()
        rebuildClients()
        if container != nil {
            loadCachedHome()
            restoreTodayRecordsFromCache()
        }
        if isBound {
            Task { await loadDadAvatarImage() }
        }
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
        incompleteReasonStore = SwiftDataIncompleteReasonStore(container: container)
        rebuildClients()
        loadCachedHome()
        restoreIncompleteReasonVersion()
        restoreCachedActivityTypes()
        restoreCachedActivityRecords()
        restoreCachedBreakthroughEvents()
        restoreTodayRecordsFromCache()
        hydratePendingRecordsFromOutbox()
        refreshPendingOutbox()
        restorePersistedDadAvatar()
        if isBound {
            Task { await loadDadAvatarImage() }
        }
    }

    public func prepareColdStartPresentation() {
        restorePersistedDadAvatar()
        loadCachedHome()
        restoreTodayRecordsFromCache()
        hydratePendingRecordsFromOutbox()
        if isBound {
            Task { await loadDadAvatarImage() }
        }
    }

    public func restoreBinding() {
        if let binding = try? tokenStore.load() {
            deviceToken = binding.deviceToken
            currentBinding = binding
            isBound = true
            restoreIncompleteReasonVersion()
        } else {
            isBound = false
            currentBinding = nil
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
            currentBinding = binding
            isBound = true
            rebuildClients()
            restorePersistedDadAvatar()
            async let bootstrap: Void = refreshBootstrap()
            async let home: Void = refreshHome()
            _ = await (bootstrap, home)
            Task { await migrateAndDrainOutbox() }
        } catch {
            pairingError = PairingErrorPolicy.userMessage(for: error)
        }
    }

    public func refreshBootstrap() async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.bootstrap(), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                bootstrap = dto
                nickname = dto.child.nickname
                familyStore.saveNickname(dto.child.nickname)
                persistBusinessDate(dto.serverBusinessDate)
                let previousMediaId = dadAvatarMediaId
                let nextMediaId = FamilyAssetPolicy.avatarMediaId(dto.dadAvatar)
                persistDadAvatarMediaId(nextMediaId)
                dadAvatarMediaId = nextMediaId
                if ClientPerformancePolicy.shouldReplaceAvatar(
                    previousMediaId: previousMediaId,
                    nextMediaId: nextMediaId,
                    hasImage: dadAvatarImage != nil
                ) {
                    await loadDadAvatarImage()
                }
                scheduleCelebrationPhotoPrefetch()
            }
        } catch APIError.deviceRevoked {
            await revokeLocal()
        } catch {
            banner = "家庭配置暂时没刷新成功，先用上次保存的昵称"
        }
    }

    public func refreshHome() async {
        await refreshHome(forceRerun: false)
    }

    func refreshHome(forceRerun: Bool) async {
        if refreshHomeRunning {
            if forceRerun {
                refreshHomeNeedsRerun = true
            }
            await withCheckedContinuation { continuation in
                refreshHomeWaiters.append(continuation)
            }
            return
        }
        refreshHomeRunning = true
        repeat {
            refreshHomeNeedsRerun = false
            await performRefreshHome()
        } while refreshHomeNeedsRerun
        refreshHomeRunning = false
        let waiters = refreshHomeWaiters
        refreshHomeWaiters.removeAll()
        waiters.forEach { $0.resume() }
    }

    private func performRefreshHome() async {
        loadCachedHome()
        restoreTodayRecordsFromCache()
        let dateBeforeFetch = currentBusinessDate()
        do {
            async let homeDelivery = authorizedClient().send(Endpoints.home(date: nil), idempotencyKey: nil)
            async let types: Void = refreshActivityTypes()
            async let records: Void = refreshTodayActivityRecords()
            async let week: Void = refreshWeekCheckIns()
            let delivery = try await homeDelivery
            _ = await (types, records, week)
            if case .finished(let dto) = delivery {
                home = sanitizedHome(dto)
                persistHome(home ?? dto)
                persistBusinessDate(dto.businessDate)
                if banner == ProductCopy.stalePlanSnapshot {
                    banner = nil
                }
                persistIncompleteReasons(dto.incompleteReasons)
                applyIncompleteReasonEcho(from: home ?? dto)
                invalidateGrowthDayCaches(for: dto.businessDate)
                if dto.businessDate != dateBeforeFetch {
                    await refreshTodayActivityRecords()
                    await refreshWeekCheckIns()
                }
            }
            scheduleHomeBackgroundWork(playGreeting: true)
        } catch APIError.deviceRevoked {
            await revokeLocal()
        } catch {
            restoreTodayRecordsFromCache()
            hydratePendingRecordsFromOutbox()
            if home == nil {
                banner = ProductCopy.waitingSync
            } else {
                scheduleHomeBackgroundWork(playGreeting: true)
            }
        }
    }

    func scheduleHomeBackgroundWork(playGreeting: Bool) {
        Task { @MainActor in
            await migrateAndDrainOutbox()
        }
        if playGreeting {
            Task { @MainActor in
                await maybeAutoPlayDailyGreeting()
            }
        }
    }

    func currentBusinessDate() -> BusinessDate {
        let iso = ClientPerformancePolicy.resolvedBusinessDateISO(
            homeISO: home?.businessDate.iso,
            bootstrapISO: bootstrap?.serverBusinessDate.iso,
            persistedISO: familyStore.loadLastBusinessDateISO(),
            localISO: BusinessCalendar.businessDate(from: Date()).iso
        )
        return BusinessDate(iso: iso) ?? BusinessCalendar.businessDate(from: Date())
    }

    func persistBusinessDate(_ date: BusinessDate) {
        familyStore.saveLastBusinessDateISO(date.iso)
    }

    func persistDadAvatarMediaId(_ mediaId: String?) {
        familyStore.saveDadAvatarMediaId(ClientPerformancePolicy.persistedAvatarMediaId(mediaId))
    }

    func restorePersistedDadAvatar() {
        guard isBound else { return }
        if dadAvatarMediaId == nil {
            dadAvatarMediaId = ClientPerformancePolicy.persistedAvatarMediaId(familyStore.loadDadAvatarMediaId())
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
                let sanitized = sanitizedWeeklyPlan(dto)
                weeklyPlanCache[start.iso] = sanitized
                weeklyPlan = sanitized
            }
        } catch {
            banner = "周计划暂时读不到，草稿还在"
        }
    }

    public func invalidateWeeklyPlanCache() {
        weeklyPlan = nil
        weeklyPlanCache.removeAll()
    }

    public func refreshCachedWeeklyPlans() async {
        await refreshWeeklyPlan(nextWeek: false)
        await refreshWeeklyPlan(nextWeek: true)
    }

    public func ensureActivityTypesAvailable() async {
        let catalogIsEmpty = activityTypeCatalog.isEmpty && activityTypes.isEmpty
        if ClientPerformancePolicy.shouldAwaitActivityTypeRefresh(catalogIsEmpty: catalogIsEmpty) {
            await refreshActivityTypes()
            return
        }
        if activityTypesRefreshTask == nil {
            activityTypesRefreshTask = Task { @MainActor in
                await self.refreshActivityTypes()
                self.activityTypesRefreshTask = nil
            }
        }
    }

    public func refreshActivityTypes() async {
        do {
            // 真实后端 GET /activity-types 只返回启用项，不依赖 includeInactive。
            let delivery = try await authorizedClient().send(Endpoints.activityTypes(), idempotencyKey: nil)
            if case .finished(let page) = delivery {
                applyFetchedActivityTypes(page.items)
            }
        } catch {
            restoreCachedActivityTypes()
            if activityTypes.isEmpty {
                let presets = presetActivityTypes()
                activityTypes = presets
                activityTypeCatalog = presets
            } else {
                let merged = ActivityVisibilityPolicy.visibleTypes(
                    ActivityTypeIdentity.fallbackPresets(
                        cachedCatalog: activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
                    )
                )
                activityTypeCatalog = merged
                activityTypes = merged.filter(\.isActive)
            }
        }
    }

    public func refreshOptionalAssignment() async {
        // 兼容旧接口，新端不再拉取或展示选择池。
    }

    public func playDadNote() async {
        guard let note = home?.dadNote else { return }
        await playDadNote(note)
    }

    public func playDadNote(_ note: DadNoteDTO) async {
        guard let mediaId = note.audioMediaId else { return }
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
            try await playMediaWithCacheRecovery(mediaId: mediaId)
            playback = PlaybackProgress(current: 0, duration: note.durationSec ?? 0, isPlaying: true, mediaId: mediaId)
            startProgressTimer(mediaId: mediaId)
            _ = try? await authorizedClient().send(Endpoints.markDadNoteRead(id: note.id), idempotencyKey: UUID().uuidString)
            _ = try? await authorizedClient().send(Endpoints.markDadNotePlayed(id: note.id), idempotencyKey: UUID().uuidString)
        } catch {
            banner = "留言暂时播不了，可以先看文字"
        }
    }

    /// 主动点播庆祝语音。静音时仍可播放，不写入当天自动播放记录。
    public func playCelebrationVoice() async {
        let mediaId = await resolveCelebrationPlaybackMediaId()
        guard let mediaId else { return }
        do {
            try await playMediaWithCacheRecovery(mediaId: mediaId)
            playback = PlaybackProgress(current: 0, duration: 5, isPlaying: true, mediaId: mediaId)
            startProgressTimer(mediaId: mediaId)
        } catch {
            // 缺素材、请求失败或播放失败时跳过语音，不打断庆祝。
        }
    }

    /// 庆祝页自动播放。静音或同一事件已播过时跳过；打卡计入普通次数，PB 按 eventId 去重且不计入普通 3 次。
    @discardableResult
    public func autoPlayCelebrationVoice() async -> Bool {
        let date = (home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())).iso
        let state = AutoPlayPolicy.normalized(autoPlayStore.load(), today: date)
        let environment = currentAutoPlayEnvironment()
        let kind: AutoPlayKind
        let eventId: String
        switch overlay {
        case .checkInCelebration:
            guard AutoPlayPolicy.shouldAutoPlayCheckin(
                businessDate: date,
                state: state,
                environment: environment
            ) else { return false }
            kind = .checkin
            eventId = AutoPlayPolicy.checkinEventId(businessDate: date)
        case .celebration(let celebrationEventId):
            let resolvedId = celebration?.celebration?.eventId ?? celebrationEventId
            guard AutoPlayPolicy.shouldAutoPlayPersonalBest(
                eventId: resolvedId,
                businessDate: date,
                state: state,
                environment: environment
            ) else { return false }
            kind = .personalBest
            eventId = AutoPlayPolicy.personalBestEventId(resolvedId)
        default:
            return false
        }

        autoPlayStore.save(
            AutoPlayPolicy.recordingAutoPlay(
                state,
                kind: kind,
                eventId: eventId,
                businessDate: date
            )
        )
        await playCelebrationVoice()
        return playback.isPlaying
    }

    public func setMuted(_ muted: Bool) {
        isMuted = muted
        autoPlayStore.saveMuted(muted)
        if muted {
            audio.stopPlayback()
            playback.isPlaying = false
            stopProgressTimer()
        }
    }

    func currentAutoPlayEnvironment() -> AutoPlayEnvironment {
        AutoPlayEnvironment(
            isMuted: isMuted,
            isRecording: audio.occupancy == .recording || isRecordingReason || isRecordingEnglish,
            isEnglishLeadPlaying: audio.occupancy == .tts,
            isAudioInterrupted: audio.isInterrupted,
            isAudioChannelBusy: audio.occupancy != .idle
        )
    }

    /// 当天首次进入且没有有效留言时，自动播放 `daily_greeting` 一次。失败静默跳过。
    public func maybeAutoPlayDailyGreeting() async {
        guard let home else { return }
        let date = home.businessDate.iso
        var state = AutoPlayPolicy.normalized(autoPlayStore.load(), today: date)
        guard AutoPlayPolicy.shouldAutoPlayDailyGreeting(
            businessDate: date,
            dadNote: home.dadNote,
            state: state,
            environment: currentAutoPlayEnvironment()
        ) else { return }
        guard !greetingAutoPlayInFlight else { return }
        greetingAutoPlayInFlight = true
        defer { greetingAutoPlayInFlight = false }

        let mediaId = await resolveSceneVoiceMediaId(scene: DadVoiceScene.dailyGreeting.rawValue)
        state = AutoPlayPolicy.normalized(autoPlayStore.load(), today: date)
        guard AutoPlayPolicy.shouldAutoPlayDailyGreeting(
            businessDate: date,
            dadNote: self.home?.dadNote,
            state: state,
            environment: currentAutoPlayEnvironment()
        ) else { return }

        autoPlayStore.save(
            AutoPlayPolicy.recordingAutoPlay(
                state,
                kind: .dailyGreeting,
                eventId: AutoPlayPolicy.greetingEventId(businessDate: date),
                businessDate: date
            )
        )
        guard let mediaId else { return }
        do {
            try await playMediaWithCacheRecovery(mediaId: mediaId)
            playback = PlaybackProgress(current: 0, duration: 5, isPlaying: true, mediaId: mediaId)
            startProgressTimer(mediaId: mediaId)
        } catch {
            // 没有素材、请求失败或播放失败时静默跳过。
        }
    }

    public func swapOptional() async {
        // 选择池已停用，保留空实现以免旧入口误触发换项。
    }

    public func startOptionalIfNeeded(planItemId: String?) async {
        _ = planItemId
    }

    public func submitActivityRecord(
        activityTypeId: String,
        value: Int?,
        planItemId: String?,
        metricType: String
    ) async {
        guard !isSavingActivity else { return }
        if let message = ActivityRecordPolicy.validate(metricType: metricType, value: value) {
            banner = message
            return
        }
        isSavingActivity = true
        pendingRecordOrigin = RecordNavigationPolicy.Origin(path: path, navigationId: navigationInstanceId)
        defer { isSavingActivity = false }
        if ActivityTypeIdentity.resolvedServerId(raw: activityTypeId, catalog: currentActivityCatalog()) == nil {
            await refreshActivityTypes()
        }
        guard let body = ActivityRecordSubmitPolicy.resolvedRequest(
            activityTypeId: activityTypeId,
            value: value,
            completedAt: ISO8601Stamp.shanghaiNow(),
            offline: false,
            outlierConfirmToken: nil,
            planItemId: planItemId,
            catalog: currentActivityCatalog()
        ) else {
            banner = ProductCopy.missingActivityTypeId
            lastActivityHint = ProductCopy.missingActivityTypeId
            return
        }
        let key = UUID().uuidString
        pendingActivityRequest = body
        do {
            let payload = try JSONBody.encode(body)
            enqueueJSON(method: "POST", path: "/activity-records", payload: payload, key: key)
            lastActivityHint = ProductCopy.waitingSync
            let endpoint = try Endpoints.createActivityRecord(body)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: key)
            if case .finished(let response) = delivery {
                acknowledgeOutbox(idempotencyKey: key)
                await applySuccessfulRecord(response, metricType: metricType)
            }
        } catch APIError.timeAnomalyConfirmRequired(let payload, let message, _) {
            lastActivityHint = nil
            presentTimeAnomaly(payload: payload, message: message, body: body, key: key)
        } catch APIError.unauthenticated {
            banner = PendingOutboxPolicy.unauthenticatedHint
            lastActivityHint = ProductCopy.waitingSync
            await migrateAndDrainOutbox()
        } catch APIError.http(let status, let code, let message, let payload, _) {
            conflictBanner = OutboxScheduler.presentation(status: status, code: code).detail
            banner = conflictBanner
            lastActivityHint = nil
            if OutboxScheduler.classify(status: status, code: code, requiresConfirm: payload?.requiresConfirm) != .retryable {
                markOutboxFailure(idempotencyKey: key, status: status, code: code)
            }
            if code == "OUTLIER_CONFIRM_REQUIRED", let token = payload?.confirmToken {
                await resubmitOutlier(body: body, token: token)
            }
            if code == "TIME_ANOMALY_CONFIRM_REQUIRED", let payload {
                presentTimeAnomaly(payload: payload, message: message, body: body, key: key)
            }
        } catch {
            lastActivityHint = ProductCopy.offlinePB
            banner = ProductCopy.offlinePB
            rememberOfflineShareRecord(body, key: key)
            await migrateAndDrainOutbox()
        }
    }

    public var incompletePlanItemStates: [IncompletePlanItemState] {
        let items = (home?.plan.resolvedItems ?? []).map {
            IncompletePlanItemState(
                planItemId: $0.planItemId,
                name: $0.name,
                status: $0.status,
                explained: $0.explained
            )
        }
        return IncompleteReasonPolicy.applyingReasonCoverage(
            items: items,
            reasons: home?.incompleteReasons ?? []
        )
    }

    public var remainingIncompleteCount: Int {
        IncompleteReasonPolicy.remainingItems(incompletePlanItemStates).count
    }

    public var shouldShowIncompleteReasonEntry: Bool {
        IncompleteReasonPolicy.shouldShowHomeEntry(
            planState: home?.plan.state,
            items: incompletePlanItemStates,
            reasons: home?.incompleteReasons ?? []
        )
    }

    public var canSubmitIncompleteReasonNow: Bool {
        IncompleteReasonPolicy.canSubmitExplanation(
            remainingCount: remainingIncompleteCount,
            isUpdatingExisting: explainedSuccessVisible || explainedReasonId != nil
        )
    }

    public func startReasonRecording() async {
        permissionGuide = nil
        guard canSubmitIncompleteReasonNow else {
            banner = IncompleteReasonPolicy.nothingToExplainCopy
            return
        }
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
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let date = home?.businessDate ?? today
        guard IncompleteReasonPolicy.canMutateToday(reasonDate: date, today: today) else {
            banner = HomeV6Policy.dateRolledCopy
            overlay = nil
            clearReasonDraft()
            await refreshHome()
            return
        }
        let unfinished = IncompleteReasonPolicy.remainingItems(incompletePlanItemStates)
        let explainedOpen = incompletePlanItemStates.filter {
            $0.status != PlanItemStatus.completed.rawValue && $0.explained
        }
        let ids: [String]
        let targetType = "all_remaining"
        if unfinished.isEmpty, canSubmitIncompleteReasonNow {
            ids = explainedOpen.map(\.planItemId)
        } else {
            ids = (unfinished + explainedOpen).map(\.planItemId)
        }
        _ = scope
        let tagValue = tag?.rawValue ?? incompleteDraftTag?.rawValue
        let transcript = IncompleteReasonPolicy.clippedTranscript(incompleteDraftTranscript)
        guard canSubmitIncompleteReasonNow, !ids.isEmpty else {
            banner = IncompleteReasonPolicy.nothingToExplainCopy
            return
        }
        guard IncompleteReasonPolicy.canSubmit(
            voiceMediaId: nil,
            localVoicePath: incompleteVoicePath,
            reasonTag: tagValue,
            transcript: transcript
        ) else {
            banner = "写一句、选一个原因，或说一句，再告诉爸爸"
            return
        }
        if IncompleteReasonPolicy.transcriptExceedsLimit(incompleteDraftTranscript) {
            banner = "最多写 60 个字"
            return
        }

        var voiceMediaId: String?
        if let path = incompleteVoicePath {
            do {
                let data = try files.load(relativePath: path)
                let upload = Endpoints.uploadIncompleteVoice(file: data)
                let delivery = try await authorizedClient().send(upload, idempotencyKey: UUID().uuidString)
                if case .finished(let dto) = delivery {
                    voiceMediaId = dto.mediaId
                }
            } catch {
                if explainedReasonId != nil {
                    banner = IncompleteReasonPolicy.saveFailedCopy
                    return
                }
                let uploadId = UUID().uuidString
                enqueueMedia(id: uploadId, path: "/incomplete-reasons/voices", relativePath: path)
                banner = ProductCopy.waitingSync
            }
        }

        let mutation = IncompleteReasonPolicy.mutationKind(existingActiveId: explainedReasonId)
        let body = CreateIncompleteReasonRequest(
            businessDate: date,
            targetType: targetType,
            targetItemIds: ids,
            voiceMediaId: voiceMediaId,
            transcript: transcript.isEmpty ? nil : transcript,
            reasonTag: tagValue,
            planVersion: home?.checkIn.version ?? weeklyPlan?.version ?? 0,
            assignmentVersion: nil,
            overwriteConfirmed: mutation != .create,
            version: mutation == .create ? nil : explainedReasonVersion
        )
        do {
            let key = UUID().uuidString
            let delivery: Delivery<IncompleteReasonResponse>
            switch mutation {
            case .create:
                let endpoint = try Endpoints.createIncompleteReason(body)
                enqueueJSON(method: "POST", path: "/incomplete-reasons", payload: try JSONBody.encode(body), key: key)
                delivery = try await authorizedClient().send(endpoint, idempotencyKey: key)
            case .patch(let id):
                let endpoint = try Endpoints.patchIncompleteReason(id: id, body: body)
                delivery = try await authorizedClient().send(endpoint, idempotencyKey: key)
            }
            if case .finished(let response) = delivery {
                overlay = nil
                explainedSuccessVisible = true
                explainedReasonId = response.reason.id
                explainedReasonVersion = response.reason.version
                try? incompleteReasonStore.clear()
                try? incompleteReasonStore.save(
                    id: response.reason.id,
                    version: response.reason.version,
                    targetItemIds: response.reason.targetItemIds,
                    status: response.reason.status
                )
                let names = incompletePlanItemStates.filter { ids.contains($0.planItemId) }.map(\.name)
                explainedItemsLabel = (names.isEmpty ? "已说明原因" : names.joined(separator: "、") + " · 已说明原因")
                explainedReasonTranscript = transcript
                explainedReasonTag = tag ?? incompleteDraftTag
                explainedReasonDisplay = IncompleteReasonPolicy.submittedBannerCopy(
                    HomeIncompleteReasonDTO(
                        id: response.reason.id,
                        targetItemIds: response.reason.targetItemIds,
                        status: response.reason.status,
                        version: response.reason.version,
                        transcript: transcript.isEmpty ? nil : transcript,
                        reasonTag: tagValue,
                        hasVoice: voiceMediaId != nil,
                        durationSec: incompleteVoiceDuration > 0 ? incompleteVoiceDuration : nil
                    )
                )
                banner = IncompleteReasonPolicy.successCopy(serverMessage: response.successMessage)
                applyLocalIncompleteReasonCoverage(
                    reason: response.reason,
                    transcript: transcript.isEmpty ? nil : transcript,
                    reasonTag: tagValue,
                    hasVoice: voiceMediaId != nil
                )
                clearReasonDraft()
                invalidateGrowthDayCaches(for: date)
                await refreshHome()
            }
        } catch {
            banner = mutation == .create ? IncompleteReasonPolicy.createFailedCopy : IncompleteReasonPolicy.saveFailedCopy
        }
    }

    public func withdrawIncompleteReason() async {
        restoreIncompleteReasonVersion()
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let date = home?.businessDate ?? today
        guard IncompleteReasonPolicy.canMutateToday(reasonDate: date, today: today) else {
            banner = HomeV6Policy.dateRolledCopy
            await refreshHome()
            return
        }
        guard let id = explainedReasonId, let version = explainedReasonVersion else {
            explainedSuccessVisible = false
            return
        }
        do {
            _ = try await authorizedClient().send(Endpoints.deleteIncompleteReason(id: id, version: version), idempotencyKey: UUID().uuidString)
            explainedSuccessVisible = false
            explainedReasonId = nil
            explainedReasonVersion = nil
            explainedReasonDisplay = ""
            explainedReasonTranscript = ""
            explainedReasonTag = nil
            explainedReasonHasVoice = false
            explainedReasonDurationSec = nil
            explainedReasonContentDeleted = false
            try? incompleteReasonStore.clear()
            clearLocalIncompleteReasonCoverage()
            invalidateGrowthDayCaches(for: date)
            await refreshHome()
        } catch {
            banner = "撤回没有成功，请稍后再试"
        }
    }

    public var canEditIncompleteReason: Bool {
        let today = home?.businessDate ?? bootstrap?.serverBusinessDate ?? BusinessCalendar.businessDate(from: Date())
        let date = home?.businessDate ?? today
        return !explainedReasonContentDeleted
            && IncompleteReasonPolicy.canMutateToday(reasonDate: date, today: today)
    }

    public var canWithdrawIncompleteReason: Bool {
        canEditIncompleteReason && explainedReasonId != nil
    }

    public func prepareIncompleteReasonDraftForEdit() {
        guard !explainedReasonContentDeleted else {
            incompleteDraftTranscript = ""
            incompleteDraftTag = nil
            return
        }
        incompleteDraftTranscript = explainedReasonTranscript
        incompleteDraftTag = explainedReasonTag
    }

    public func confirmParent(passphrase: String) async -> Bool {
        do {
            let endpoint = try Endpoints.parentVerification(ParentVerificationRequest(passphrase: passphrase))
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                parentToken = response.parentVerificationToken
                parentTokenExpiresAt = PlaybackCachePolicy.parseExpiresAt(response.expiresAt)
                    ?? Date().addingTimeInterval(ParentGatePolicy.tokenTTL)
                return true
            }
        } catch {
            banner = "家长验证没有通过"
        }
        return false
    }

    public func saveNickname(_ value: String) async {
        guard requireParentGate(), let token = parentToken, let version = bootstrap?.family.settingsVersion else {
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
        let resolved = LearningRouteGuard.resolved(route)
        if resolved == .home {
            path.removeAll()
            return
        }
        path.append(resolved)
    }

    public func openGrowthCalendar(date: BusinessDate? = nil) {
        growthFocusDateISO = date?.iso
        growthPreferredSegment = "calendar"
        if let date {
            navigate(.growthCalendarDate(date: date.iso))
        } else {
            navigate(.growthCalendar)
        }
    }

    public func openGrowthPersonalBest() {
        growthFocusDateISO = nil
        growthPreferredSegment = "personalBest"
        navigate(.personalBest)
    }

    public func sanitizeNavigationForFeatureFlags() {
        let sanitized = LearningRouteGuard.sanitizedPath(path)
        if sanitized != path {
            path = sanitized
        }
        if let overlay, LearningRouteGuard.isLearningOverlay(overlay), !FeatureFlags.learningEnabled {
            self.overlay = nil
        }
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
        await migrateAndDrainOutbox()
    }

    public func migrateAndDrainOutbox() async {
        await processor?.migrateStuckItems(catalog: currentActivityCatalog())
        await processor?.drain()
        refreshPendingOutbox()
        if let conflict = await processor?.lastConflict {
            conflictBanner = "\(conflict.title)：\(conflict.detail)"
            banner = conflictBanner
            if conflict.code == "TIME_ANOMALY_CONFIRM_REQUIRED" {
                restoreTimeAnomalyFromOutbox()
            }
        }
    }

    public func refreshPendingOutbox() {
        let records = (try? outboxStore.loadAll()) ?? []
        pendingOutboxCount = PendingOutboxPolicy.pendingCount(records)
        pendingOutboxRows = PendingOutboxPolicy.rows(from: records, catalog: currentActivityCatalog())
        storageOverview = LocalStorageOverview(
            mediaBytes: storageOverview.mediaBytes,
            audioFileCount: storageOverview.audioFileCount,
            imageFileCount: storageOverview.imageFileCount,
            pendingOutboxCount: pendingOutboxCount,
            snapshotCount: storageOverview.snapshotCount
        )
    }

    public func discardPendingOutboxItem(id: String) {
        guard var record = ((try? outboxStore.loadAll()) ?? []).first(where: { $0.id == id }) else { return }
        record = PendingOutboxPolicy.discard(record)
        try? outboxStore.upsert(record)
        refreshPendingOutbox()
    }

    func restoreTimeAnomalyFromOutbox() {
        let records = (try? outboxStore.loadAll()) ?? []
        guard let record = records.first(where: { $0.lastErrorCode == "TIME_ANOMALY_CONFIRM_REQUIRED" }),
              let payload = record.payloadJSON,
              let body = try? JSONDecoder().decode(CreateActivityRecordRequest.self, from: payload)
        else { return }
        pendingActivityRequest = body
        if timeAnomalyState.phase != .awaitingConfirm {
            overlay = .timeAnomalyConfirm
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
        let next = OutboxProcessor(store: outboxStore, client: client, files: files)
        processor = next
        Task {
            await next.setTimeAnomalyHandler { [weak self] payload, message in
                Task { @MainActor in
                    guard let self else { return }
                    if self.pendingActivityRequest == nil {
                        self.restoreTimeAnomalyFromOutbox()
                    }
                    guard let body = self.pendingActivityRequest else { return }
                    self.presentTimeAnomaly(payload: payload, message: message, body: body, key: UUID().uuidString)
                }
            }
        }
        playbackClient = MediaPlaybackService(client: client)
    }

    private func persistHome(_ dto: HomeDTO) {
        guard let data = try? JSONEncoder().encode(dto) else { return }
        try? snapshotStore?.saveHomeJSON(data, date: dto.businessDate)
    }

    func loadCachedHome() {
        let date = currentBusinessDate()
        guard home == nil, let data = try? snapshotStore?.loadHomeJSON(date: date) else { return }
        home = try? JSONDecoder().decode(HomeDTO.self, from: data)
        if let dto = home {
            if dto.plan.isLegacyPayload {
                banner = ProductCopy.stalePlanSnapshot
            }
            home = sanitizedHome(dto)
            persistBusinessDate(dto.businessDate)
            persistIncompleteReasons(dto.incompleteReasons)
            applyIncompleteReasonEcho(from: home ?? dto)
        }
    }

    func persistIncompleteReasons(_ reasons: [HomeIncompleteReasonDTO]) {
        for reason in reasons where reason.status == "active" {
            try? incompleteReasonStore.save(
                id: reason.id,
                version: reason.version,
                targetItemIds: reason.targetItemIds,
                status: reason.status
            )
        }
    }

    func restoreIncompleteReasonVersion() {
        guard let stored = try? incompleteReasonStore.loadActive() else { return }
        explainedReasonId = stored.id
        explainedReasonVersion = stored.version
        if stored.status == "active" {
            explainedSuccessVisible = true
        }
    }

    func presentTimeAnomaly(payload: APIErrorPayload, message: String, body: CreateActivityRecordRequest, key: String) {
        pendingActivityRequest = body
        guard let prompt = TimeAnomalyPolicy.prompt(
            from: payload,
            message: message,
            activityTypeId: body.activityTypeId,
            value: body.value,
            originalCompletedAt: body.completedAt,
            originalIdempotencyKey: key,
            now: Date()
        ) else {
            banner = TimeAnomalyPolicy.defaultMessage
            return
        }
        timeAnomalyState = TimeAnomalyPolicy.reduce(state: .idle, event: .receivedConfirmRequired(prompt), now: Date())
        overlay = .timeAnomalyConfirm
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

    private func explainedLabel(from dto: HomeDTO) -> String {
        let ids = Set(dto.incompleteReasons.flatMap(\.targetItemIds))
        let names = dto.plan.resolvedItems.filter { ids.contains($0.planItemId) }.map(\.name)
        return names.isEmpty ? "已说明原因" : names.joined(separator: "、") + " · 已说明原因"
    }

    func applyLocalIncompleteReasonCoverage(
        reason: IncompleteReasonDTO,
        transcript: String?,
        reasonTag: String?,
        hasVoice: Bool
    ) {
        guard var dto = home else { return }
        let coveredIds = Set(reason.targetItemIds)
        let coversAllRemaining = reason.targetType == IncompleteTargetType.allRemaining.rawValue
        func mark(_ items: [HomePlanItemDTO]) -> [HomePlanItemDTO] {
            items.map { item in
                var next = item
                if item.status != PlanItemStatus.completed.rawValue,
                   coversAllRemaining || coveredIds.contains(item.planItemId) {
                    next.explained = true
                }
                return next
            }
        }
        dto.plan.items = dto.plan.items.map(mark)
        dto.plan.mandatory = mark(dto.plan.mandatory)
        dto.plan.optional = mark(dto.plan.optional)
        dto.incompleteReasons = [
            HomeIncompleteReasonDTO(
                id: reason.id,
                targetItemIds: reason.targetItemIds,
                status: reason.status,
                version: reason.version,
                transcript: transcript,
                reasonTag: reasonTag,
                hasVoice: hasVoice,
                durationSec: incompleteVoiceDuration > 0 ? incompleteVoiceDuration : nil,
                targetType: reason.targetType
            )
        ]
        home = dto
        applyIncompleteReasonEcho(from: dto)
    }

    func clearLocalIncompleteReasonCoverage() {
        guard var dto = home else { return }
        func unmark(_ items: [HomePlanItemDTO]) -> [HomePlanItemDTO] {
            items.map { item in
                var next = item
                if item.status != PlanItemStatus.completed.rawValue {
                    next.explained = false
                }
                return next
            }
        }
        dto.plan.items = dto.plan.items.map(unmark)
        dto.plan.mandatory = unmark(dto.plan.mandatory)
        dto.plan.optional = unmark(dto.plan.optional)
        dto.incompleteReasons = dto.incompleteReasons.map { reason in
            var next = reason
            next.status = "withdrawn"
            return next
        }
        home = dto
    }

    func applyIncompleteReasonEcho(from dto: HomeDTO) {
        let active = dto.incompleteReasons.filter { $0.status == "active" }.map(\.sanitizedForDisplay)
        guard let reason = active.first else {
            if dto.plan.resolvedItems.contains(where: { $0.explained && $0.status != "completed" }) {
                explainedSuccessVisible = true
            } else {
                explainedSuccessVisible = false
                explainedReasonDisplay = ""
            }
            return
        }
        explainedSuccessVisible = true
        explainedReasonId = reason.id
        explainedReasonVersion = reason.version
        explainedReasonContentDeleted = reason.isContentDeleted
        explainedReasonTranscript = reason.isContentDeleted ? "" : (reason.transcript ?? "")
        explainedReasonTag = reason.isContentDeleted ? nil : reason.reasonTag.flatMap(ReasonTag.init(rawValue:))
        explainedReasonHasVoice = reason.isContentDeleted ? false : (reason.hasVoice ?? false)
        explainedReasonDurationSec = reason.isContentDeleted ? nil : reason.durationSec
        explainedReasonDisplay = IncompleteReasonPolicy.submittedBannerCopy(reason)
        explainedItemsLabel = explainedLabel(from: dto)
        try? incompleteReasonStore.save(
            id: reason.id,
            version: reason.version,
            targetItemIds: reason.targetItemIds,
            status: reason.status
        )
    }

    public func clearReasonDraftForNewEntry() {
        clearReasonDraft()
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
                await applySuccessfulRecord(response, metricType: "minutes")
            }
        } catch {
            banner = "成绩还需要再确认一次"
        }
    }

    func sanitizedHome(_ dto: HomeDTO) -> HomeDTO {
        var next = dto
        let visible = ActivityVisibilityPolicy.visibleHomeItems(dto.plan.resolvedItems)
        next.plan.items = visible
        next.plan.mandatory = visible
        next.plan.optional = []
        next.incompleteReasons = dto.incompleteReasons.map(\.sanitizedForDisplay)
        if !FeatureFlags.learningEnabled {
            next.challenge = nil
            next.resume = nil
            next.mathSummary = nil
            next.englishSummary = nil
            next.challengeSummary = nil
        }
        return next
    }

    func sanitizedCheckInDetail(_ dto: CheckInDetailDTO) -> CheckInDetailDTO {
        var next = dto
        let catalog = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
        let visible = ActivityVisibilityPolicy.visibleCheckInItems(dto.resolvedItems, catalog: catalog)
        next.items = visible
        next.mandatory = visible
        next.optional = []
        return next
    }

    func sanitizedWeeklyPlan(_ dto: WeeklyPlanDTO) -> WeeklyPlanDTO {
        var next = dto
        next.days = dto.days.map { day in
            var copy = day
            copy.items = ActivityVisibilityPolicy.visibleWeeklyItems(day.items)
            return copy
        }
        return next
    }

    public func refreshTodayActivityRecords() async {
        let today = currentBusinessDate()
        restoreTodayRecordsFromCache()
        hydratePendingRecordsFromOutbox()
        do {
            let records = try await loadActivityRecords(activityTypeId: nil, from: today.iso, to: today.iso)
            persistFetchedActivityRecords(records, replacing: today)
            let visible = ActivityVisibilityPolicy.visibleRecords(records, catalog: activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog)
            localPendingActivityRecords.removeAll { pending in
                visible.contains(where: { ActivityRecordCachePolicy.covers($0, pending: pending) })
            }
            todayActivityRecords = ActivityRecordCachePolicy.mergedDailyRecords(
                cached: visible,
                fetched: visible,
                pending: pendingShareRecords(for: today),
                businessDate: today
            )
        } catch {
            restoreTodayRecordsFromCache()
            hydratePendingRecordsFromOutbox()
        }
    }

    func persistFetchedActivityRecords(_ records: [ActivityRecordDTO], replacing date: BusinessDate) {
        cachedActivityRecordsByDate = ActivityRecordCachePolicy.replacingDay(
            cache: cachedActivityRecordsByDate,
            businessDate: date,
            records: records
        )
        persistCachedActivityRecords()
    }

    func persistActivityRecordMutation(_ record: ActivityRecordDTO) {
        cachedActivityRecordsByDate = ActivityRecordCachePolicy.upserting(cache: cachedActivityRecordsByDate, record: record)
        persistCachedActivityRecords()
        if record.businessDate == (home?.businessDate ?? record.businessDate) {
            todayActivityRecords = RecordPresentationPolicy.upserting(todayActivityRecords, record: record)
        }
        invalidateGrowthDayCaches(for: record.businessDate)
        cachedRecordMetrics.removeValue(forKey: record.activityTypeId)
    }

    func invalidateGrowthDayCaches(for date: BusinessDate) {
        cachedCheckInDetails.removeValue(forKey: date.iso)
        let monthISO = YearMonth(year: date.year, month: date.month).iso
        cachedCheckInMonths.removeValue(forKey: monthISO)
        checkInDetailGenerations[date.iso, default: 0] += 1
        checkInDetailTasks.removeValue(forKey: date.iso)
        checkInDetailTaskTokens.removeValue(forKey: date.iso)
        checkInMonthTasks.removeValue(forKey: monthISO)
        checkInMonthTaskTokens.removeValue(forKey: monthISO)
    }

    func upsertCachedPersonalBest(_ item: PersonalBestItemDTO) {
        var items = cachedPersonalBests ?? []
        if let index = items.firstIndex(where: { $0.activityTypeId == item.activityTypeId }) {
            items[index] = item
        } else {
            items.append(item)
        }
        cachedPersonalBests = items
    }

    func refreshPersonalBestsQuietly() async {
        _ = try? await loadPersonalBests()
    }

    func persistActivityRecordDeletion(id: String, businessDate: BusinessDate?) {
        cachedActivityRecordsByDate = ActivityRecordCachePolicy.removing(
            cache: cachedActivityRecordsByDate,
            recordId: id,
            businessDate: businessDate
        )
        persistCachedActivityRecords()
        todayActivityRecords.removeAll { $0.id == id }
        localPendingActivityRecords.removeAll { $0.id == id }
        if let businessDate {
            invalidateGrowthDayCaches(for: businessDate)
        }
        cachedRecordMetrics.removeAll()
    }

    func restoreTodayRecordsFromCache() {
        let today = currentBusinessDate()
        let cached = cachedActivityRecordsByDate[today.iso] ?? []
        todayActivityRecords = ActivityRecordCachePolicy.mergedDailyRecords(
            cached: cached,
            fetched: nil,
            pending: pendingShareRecords(for: today),
            businessDate: today
        )
    }

    func pendingShareRecords(for date: BusinessDate) -> [ActivityRecordDTO] {
        let outbox = ActivityRecordCachePolicy.pendingRecords(
            from: (try? outboxStore.loadAll()) ?? [],
            catalog: currentActivityCatalog(),
            businessDate: date
        )
        return RecordPresentationPolicy.deduplicated(localPendingActivityRecords.filter { $0.businessDate == date } + outbox)
    }

    func hydratePendingRecordsFromOutbox() {
        let today = currentBusinessDate()
        let pending = ActivityRecordCachePolicy.pendingRecords(
            from: (try? outboxStore.loadAll()) ?? [],
            catalog: currentActivityCatalog(),
            businessDate: today
        )
        for record in pending where !localPendingActivityRecords.contains(where: { $0.id == record.id }) {
            if todayActivityRecords.contains(where: { ActivityRecordCachePolicy.covers($0, pending: record) }) {
                continue
            }
            localPendingActivityRecords.append(record)
        }
    }

    func restoreCachedActivityRecords() {
        guard let data = UserDefaults.standard.data(forKey: "dc.activityRecordsByDate"),
              let decoded = try? JSONDecoder().decode([String: [ActivityRecordDTO]].self, from: data)
        else { return }
        cachedActivityRecordsByDate = decoded
    }

    func persistCachedActivityRecords() {
        guard let data = try? JSONEncoder().encode(cachedActivityRecordsByDate) else { return }
        UserDefaults.standard.set(data, forKey: "dc.activityRecordsByDate")
    }

    func restoreCachedBreakthroughEvents() {
        guard let data = UserDefaults.standard.data(forKey: "dc.shareCardBreakthroughs"),
              let decoded = try? JSONDecoder().decode([ShareCardBreakthroughSnapshot].self, from: data)
        else { return }
        cachedBreakthroughEvents = decoded
    }

    func persistCachedBreakthroughEvents() {
        guard let data = try? JSONEncoder().encode(cachedBreakthroughEvents) else { return }
        UserDefaults.standard.set(data, forKey: "dc.shareCardBreakthroughs")
    }

    func rememberBreakthrough(_ snapshot: ShareCardBreakthroughSnapshot) {
        cachedBreakthroughEvents.removeAll { existing in
            if let recordId = snapshot.recordId, let existingId = existing.recordId, recordId == existingId {
                return true
            }
            return existing.activityTypeId == snapshot.activityTypeId && existing.newValue == snapshot.newValue && existing.delta == snapshot.delta
        }
        cachedBreakthroughEvents.append(snapshot)
        persistCachedBreakthroughEvents()
    }

    public func loadActivityRecords(activityTypeId: String?, from: String?, to: String?) async throws -> [ActivityRecordDTO] {
        var items: [ActivityRecordDTO] = []
        var cursor: String?
        var pages = 0
        repeat {
            let delivery = try await authorizedClient().send(
                Endpoints.activityRecords(
                    activityTypeId: activityTypeId,
                    from: from,
                    to: to,
                    limit: ActivityHistoryPolicy.pageLimit,
                    cursor: cursor
                ),
                idempotencyKey: nil
            )
            guard case .finished(let page) = delivery else { break }
            items.append(contentsOf: page.items)
            cursor = page.nextCursor
            pages += 1
        } while cursor != nil && pages < ActivityHistoryPolicy.maxPages
        let sorted = ActivityHistoryPolicy.sorted(RecordPresentationPolicy.deduplicated(items))
        if activityTypeId == nil {
            persistFetchedActivityRecordsByDay(sorted, from: from, to: to)
        }
        return sorted
    }

    func persistFetchedActivityRecordsByDay(_ records: [ActivityRecordDTO], from: String?, to: String?) {
        let grouped = Dictionary(grouping: records, by: { $0.businessDate.iso })
        if let from, let to, from == to, let date = BusinessDate(iso: from) {
            persistFetchedActivityRecords(grouped[from] ?? [], replacing: date)
            return
        }
        for (iso, dayRecords) in grouped {
            guard let date = BusinessDate(iso: iso) else { continue }
            persistFetchedActivityRecords(dayRecords, replacing: date)
        }
    }

    public func derivedRecordMetrics(activityTypeId: String) -> RecordMetricsSnapshot? {
        let type = ActivityTypeIdentity.catalogEntry(matching: activityTypeId, in: activityTypeCatalog + activityTypes)
        let resolvedId = type?.id ?? activityTypeId
        let localRecords = localRecordsForMetrics(activityTypeId: resolvedId)
        let latest = RecordPresentationPolicy.latestRecord(localRecords, activityTypeId: resolvedId)
        let best = cachedPersonalBests.flatMap {
            RecordPresentationPolicy.matchingPersonalBest($0, activityTypeId: resolvedId)
        }
        if latest == nil && best == nil && cachedRecordMetrics[resolvedId] == nil {
            return cachedRecordMetrics[activityTypeId]
        }
        return RecordMetricsSnapshot(
            lastCaption: RecordPresentationPolicy.lastRecordCaption(
                record: latest,
                metricType: latest?.metricType ?? type?.metricType ?? ActivityMetricDisplayPolicy.inferredMetricType(unit: latest?.unit ?? type?.unit)
            ),
            bestCaption: RecordPresentationPolicy.personalBestCaption(best: best, pbEnabled: type?.pbEnabled ?? true)
        )
    }

    public func cachedOrDerivedRecordMetrics(activityTypeId: String) -> RecordMetricsSnapshot? {
        cachedRecordMetrics[activityTypeId] ?? derivedRecordMetrics(activityTypeId: activityTypeId)
    }

    public func loadRecordMetrics(activityTypeId: String) async throws -> RecordMetricsSnapshot {
        if let existing = recordMetricsTasks[activityTypeId] {
            return try await existing.value
        }
        let task = Task { @MainActor in
            try await self.fetchRecordMetrics(activityTypeId: activityTypeId)
        }
        recordMetricsTasks[activityTypeId] = task
        defer { recordMetricsTasks[activityTypeId] = nil }
        let snapshot = try await task.value
        cachedRecordMetrics[activityTypeId] = snapshot
        return snapshot
    }

    private func fetchRecordMetrics(activityTypeId: String) async throws -> RecordMetricsSnapshot {
        let type = ActivityTypeIdentity.catalogEntry(matching: activityTypeId, in: activityTypeCatalog + activityTypes)
        let resolvedId = type?.id ?? activityTypeId
        async let recordsTask = loadActivityRecords(activityTypeId: resolvedId, from: nil, to: nil)
        let records: [ActivityRecordDTO]
        var best: PersonalBestItemDTO?
        if type?.pbEnabled != false {
            async let bestsTask = loadPersonalBests()
            records = try await recordsTask
            let bests = try await bestsTask
            best = RecordPresentationPolicy.matchingPersonalBest(bests, activityTypeId: resolvedId)
        } else {
            records = try await recordsTask
        }
        let latest = RecordPresentationPolicy.latestRecord(records, activityTypeId: resolvedId)
        return RecordMetricsSnapshot(
            lastCaption: RecordPresentationPolicy.lastRecordCaption(
                record: latest,
                metricType: latest?.metricType ?? type?.metricType ?? ActivityMetricDisplayPolicy.inferredMetricType(unit: latest?.unit ?? type?.unit)
            ),
            bestCaption: RecordPresentationPolicy.personalBestCaption(best: best, pbEnabled: type?.pbEnabled ?? true)
        )
    }

    func applyRecordMetricsFromSave(_ response: ActivityRecordResponse) {
        let type = ActivityTypeIdentity.catalogEntry(
            matching: response.record.activityTypeId,
            in: activityTypeCatalog + activityTypes
        )
        let typeId = response.record.activityTypeId
        var bestItem = cachedPersonalBests.flatMap {
            RecordPresentationPolicy.matchingPersonalBest($0, activityTypeId: typeId)
        }
        if let personalBest = response.personalBest {
            bestItem = PersonalBestItemDTO(
                activityTypeId: typeId,
                name: response.record.name ?? type?.name ?? bestItem?.name ?? "",
                unit: personalBest.unit ?? response.record.unit ?? bestItem?.unit,
                bestValue: personalBest.bestValue ?? response.record.value,
                achievedAt: personalBest.achievedAt ?? response.record.completedAt,
                recordId: personalBest.recordId ?? response.record.id,
                recentEvents: bestItem?.recentEvents,
                metricType: response.record.metricType ?? type?.metricType ?? bestItem?.metricType
            )
            upsertCachedPersonalBest(bestItem!)
        }
        let snapshot = RecordMetricsSnapshot(
            lastCaption: RecordPresentationPolicy.lastRecordCaption(
                record: response.record,
                metricType: response.record.metricType ?? type?.metricType ?? ActivityMetricDisplayPolicy.inferredMetricType(unit: response.record.unit ?? type?.unit)
            ),
            bestCaption: RecordPresentationPolicy.personalBestCaption(best: bestItem, pbEnabled: type?.pbEnabled ?? true)
        )
        cachedRecordMetrics[typeId] = snapshot
    }

    func localRecordsForMetrics(activityTypeId: String) -> [ActivityRecordDTO] {
        var records = todayActivityRecords + localPendingActivityRecords
        records.append(contentsOf: cachedActivityRecordsByDate.values.flatMap { $0 })
        return RecordPresentationPolicy.deduplicated(records).filter { $0.activityTypeId == activityTypeId }
    }

    public func prepareRecordActivityLoad(isEditing: Bool, editingRecordId: String?) async {
        await ensureActivityTypesAvailable()
        let missingLocally = editingRecordId.map { homeRecord(id: $0) == nil } ?? false
        if ClientPerformancePolicy.shouldRefreshTodayRecordsForRecordPage(
            isEditing: isEditing,
            editingRecordMissingLocally: missingLocally
        ) {
            await refreshTodayActivityRecords()
        }
    }

    func applySuccessfulRecord(_ response: ActivityRecordResponse, metricType: String) async {
        lastActivityHint = nil
        celebration = response
        celebrationVoiceMediaId = response.celebration?.voiceClip?.mediaId
        retainCelebrationPhotoFromCache()
        todayActivityRecords = RecordPresentationPolicy.upserting(todayActivityRecords, record: response.record)
        persistActivityRecordMutation(response.record)
        applyLocalHomeAfterRecord(response)
        applyRecordMetricsFromSave(response)
        invalidateGrowthDayCaches(for: response.record.businessDate)
        Task { await self.refreshPersonalBestsQuietly() }
        if let event = response.breakthroughEvent,
           let snapshot = ShareCardPolicy.breakthroughSnapshot(
            from: event,
            recordId: response.record.id,
            activityTypeId: response.record.activityTypeId,
            unit: response.record.unit ?? event.unit
           ) {
            rememberBreakthrough(snapshot)
        }
        refreshPlanCompletePrompt()
        let name = response.record.name
            ?? activityTypes.first(where: { $0.id == response.record.activityTypeId })?.name
            ?? "这项"
        if RecordPresentationPolicy.shouldCelebrate(pbOutcome: response.pbOutcome) {
            overlay = .celebration(eventId: response.celebration?.eventId ?? response.record.id)
        } else if response.celebration?.alsoCheckedIn == true {
            overlay = .checkInCelebration
        } else {
            recordToast = RecordPresentationPolicy.successToast(
                name: name,
                value: response.record.value,
                unit: response.record.unit,
                metricType: metricType
            )
            if let origin = pendingRecordOrigin,
               RecordNavigationPolicy.shouldPopAfterRecord(
                currentPath: path,
                currentNavigationId: navigationInstanceId,
                origin: origin
               ) {
                path.removeLast()
            }
            pendingRecordOrigin = nil
        }
        schedulePostRecordReconciliation()
        if overlay == nil, let toast = recordToast {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if self.recordToast == toast {
                    self.recordToast = nil
                }
            }
        }
    }

    func applyLocalHomeAfterRecord(_ response: ActivityRecordResponse) {
        guard var dto = home else { return }
        if let checkIn = response.checkIn {
            dto.checkIn.status = checkIn.status
            dto.checkIn.plannedCount = checkIn.plannedCount ?? dto.checkIn.plannedCount
            dto.checkIn.completedCount = checkIn.completedCount ?? dto.checkIn.completedCount
            dto.checkIn.checkedInAt = checkIn.checkedInAt ?? dto.checkIn.checkedInAt
            dto.checkIn.streakDays = checkIn.streakDays ?? dto.checkIn.streakDays
            dto.checkIn.version = checkIn.version ?? dto.checkIn.version
        }
        func mark(_ items: [HomePlanItemDTO]) -> [HomePlanItemDTO] {
            items.map { item in
                var next = item
                if let affected = response.affectedTasks?.first(where: { $0.planItemId == item.planItemId }) {
                    next.status = affected.status
                } else if item.activityTypeId == response.record.activityTypeId {
                    next.status = PlanItemStatus.completed.rawValue
                }
                return next
            }
        }
        if let items = dto.plan.items {
            dto.plan.items = mark(items)
        }
        dto.plan.mandatory = mark(dto.plan.mandatory)
        dto.plan.optional = mark(dto.plan.optional)
        home = sanitizedHome(dto)
        persistHome(home ?? dto)
    }

    func schedulePostRecordReconciliation() {
        let plan = weeklyPlan
        Task { @MainActor in
            async let homeRefresh: Void = refreshHome(forceRerun: true)
            async let records: Void = refreshTodayActivityRecords()
            if let plan {
                let today = currentBusinessDate()
                let nextWeekStart = BusinessCalendar.addingDays(7, to: BusinessCalendar.weekStart(containing: today))
                async let weekly: Void = refreshWeeklyPlan(nextWeek: plan.weekStart == nextWeekStart)
                _ = await (homeRefresh, records, weekly)
            } else {
                _ = await (homeRefresh, records)
            }
            refreshPlanCompletePrompt()
        }
    }

    func showRecordToast(_ text: String, durationNanoseconds: UInt64 = 2_000_000_000) async {
        recordToast = text
        try? await Task.sleep(nanoseconds: durationNanoseconds)
        if recordToast == text {
            recordToast = nil
        }
    }

    public func showWeeklyPlanSavedToast() async {
        await showRecordToast(
            ProductCopy.weeklyPlanSaved,
            durationNanoseconds: RecordNavigationPolicy.weeklyPlanSavedToastNanoseconds
        )
    }

    public func copyWeeklyPlanPreview(weekStart: BusinessDate) async -> CopyPreviewDTO? {
        do {
            let delivery = try await authorizedClient().send(
                try Endpoints.copyPreview(weekStart: weekStart, mode: "last_week"),
                idempotencyKey: UUID().uuidString
            )
            if case .finished(let preview) = delivery {
                return preview
            }
        } catch {
            banner = "上周安排暂时复制不了，请稍后再试"
        }
        return nil
    }

    public func saveWeeklyPlan(weekStart: BusinessDate, version: Int, days: [PutWeeklyPlanDay]) async -> String? {
        do {
            let body = PutWeeklyPlanRequest(version: version, copiedFromWeekStart: nil, days: days)
            let delivery = try await authorizedClient().send(
                try Endpoints.putWeeklyPlan(weekStart: weekStart, body: body),
                idempotencyKey: UUID().uuidString
            )
            if case .finished(let dto) = delivery {
                let sanitized = sanitizedWeeklyPlan(dto)
                weeklyPlanCache[weekStart.iso] = sanitized
                weeklyPlan = sanitized
                return nil
            }
            return "这次没有保存成功，请稍后再试"
        } catch {
            if WeeklyPlanSubmitPolicy.isUnprocessable(error) {
                await refreshActivityTypes()
                return RecordPresentationPolicy.reselectAfterInvalidPlan
            }
            return "周计划没有保存成功，草稿还在"
        }
    }

    private func presetActivityTypes() -> [ActivityTypeDTO] {
        ActivityTypeIdentity.fallbackPresets(cachedCatalog: loadCachedActivityTypeCatalog())
    }

    private func currentActivityCatalog() -> [ActivityTypeDTO] {
        let live = activityTypeCatalog.isEmpty ? activityTypes : activityTypeCatalog
        if live.contains(where: { ActivityTypeIdentity.isServerAssignedId($0.id) }) {
            return live
        }
        let cached = loadCachedActivityTypeCatalog()
        return cached.isEmpty ? live : cached
    }

    private func restoreCachedActivityTypes() {
        let cached = ActivityVisibilityPolicy.visibleTypes(
            ActivityTypeIdentity.fallbackPresets(cachedCatalog: loadCachedActivityTypeCatalog())
        )
        guard cached.contains(where: { ActivityTypeIdentity.isServerAssignedId($0.id) }) else { return }
        if activityTypeCatalog.isEmpty {
            activityTypeCatalog = cached
        }
        if activityTypes.isEmpty {
            activityTypes = cached.filter(\.isActive)
        }
    }

    /// `bootstrap` 若带回目录、或 `GET /activity-types` 刷新时，都按同一规则合并：服务端未返回的旧缓存条目强制停用。
    func applyFetchedActivityTypes(_ remote: [ActivityTypeDTO]) {
        let visible = ActivityVisibilityPolicy.visibleTypes(remote)
        let retained = ActivityTypeIdentity.retainingKnownMetadata(
            fetched: visible,
            previous: activityTypeCatalog.isEmpty ? loadCachedActivityTypeCatalog() : activityTypeCatalog
        )
        activityTypeCatalog = retained
        activityTypes = retained.filter(\.isActive)
        persistActivityTypeCatalog(retained)
    }

    private func persistActivityTypeCatalog(_ types: [ActivityTypeDTO]) {
        guard let data = try? JSONEncoder().encode(types) else { return }
        UserDefaults.standard.set(data, forKey: "dc.activityTypeCatalog")
    }

    private func loadCachedActivityTypeCatalog() -> [ActivityTypeDTO] {
        guard let data = UserDefaults.standard.data(forKey: "dc.activityTypeCatalog") else { return [] }
        return (try? JSONDecoder().decode([ActivityTypeDTO].self, from: data)) ?? []
    }

    private func acknowledgeOutbox(idempotencyKey: String) {
        guard var record = ((try? outboxStore.loadAll()) ?? []).first(where: { $0.idempotencyKey == idempotencyKey }) else { return }
        record.state = OutboxState.acknowledged.rawValue
        try? outboxStore.upsert(record)
        refreshPendingOutbox()
    }

    private func markOutboxFailure(idempotencyKey: String, status: Int, code: String) {
        guard var record = ((try? outboxStore.loadAll()) ?? []).first(where: { $0.idempotencyKey == idempotencyKey }),
              var item = OutboxRecordMapping.item(from: record)
        else { return }
        if item.state == .queued {
            item = OutboxStateMachine.reduce(item: item, event: .beginSend, now: Date())
        }
        let classified = OutboxScheduler.classify(status: status, code: code, requiresConfirm: nil)
        switch classified {
        case .unauthenticated:
            item = OutboxStateMachine.reduce(item: item, event: .authenticationRequired, now: Date())
        case .retryable:
            item = OutboxStateMachine.reduce(item: item, event: .retryableHTTP, now: Date(), jitter: 0.2)
        default:
            item = OutboxStateMachine.reduce(item: item, event: .conflictOrValidation(code: code), now: Date())
        }
        record = OutboxRecordMapping.record(from: item)
        try? outboxStore.upsert(record)
        refreshPendingOutbox()
    }

    func revokeLocal() async {
        generation += 1
        try? tokenStore.clear()
        try? outboxStore.deleteAll()
        try? incompleteReasonStore.clear()
        deviceToken = nil
        currentBinding = nil
        isBound = false
        home = nil
        bootstrap = nil
        dadAvatarMediaId = nil
        dadAvatarImage = nil
        celebrationPhotoImage = nil
        dadImageCache.removeAll()
        imageLoadTasks.values.forEach { $0.cancel() }
        imageLoadTasks.removeAll()
        persistDadAvatarMediaId(nil)
        familyStore.saveLastBusinessDateISO(nil)
        celebrationPrefetchTask?.cancel()
        celebrationPrefetchTask = nil
        activityTypesRefreshTask?.cancel()
        activityTypesRefreshTask = nil
        checkInDetailTasks.values.forEach { $0.cancel() }
        checkInDetailTasks.removeAll()
        checkInDetailTaskTokens.removeAll()
        checkInMonthTasks.values.forEach { $0.cancel() }
        checkInMonthTasks.removeAll()
        checkInMonthTaskTokens.removeAll()
        personalBestsTask?.cancel()
        personalBestsTask = nil
        recordMetricsTasks.values.forEach { $0.cancel() }
        recordMetricsTasks.removeAll()
        cachedCheckInMonths.removeAll()
        cachedCheckInDetails.removeAll()
        cachedPersonalBests = nil
        cachedRecordMetrics.removeAll()
        growthCalendarVisibleMonth = nil
        growthCalendarSelectedDate = nil
        path.removeAll()
        overlay = nil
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
