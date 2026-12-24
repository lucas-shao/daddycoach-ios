import Domain
import Foundation
import Observation
import Wire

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
    public var mathSwitchPrompt: String?
    public var parentToken: String?
    public var parentTokenExpiresAt: Date?

    public let tokenStore: DeviceTokenStore
    public let familyStore: FamilyConfigStore
    public let api: APIClient
    public let playback: MediaPlaybackService
    public let audio = AudioCoordinator()
    public let speech = SystemSpeechLeader()
    public let recognizer = SystemOnDeviceRecognizer()
    public let notifications = LocalNotificationScheduler()
    public let camera = SystemCameraCapture()
    public let cropper = CoreSelectionCropper()

    private var deviceToken: String?

    public init(
        tokenStore: DeviceTokenStore = KeychainTokenStore(),
        familyStore: FamilyConfigStore = UserDefaultsFamilyStore(),
        transport: HTTPTransport = URLSessionTransport()
    ) {
        self.tokenStore = tokenStore
        self.familyStore = familyStore
        let client = DefaultAPIClient(transport: transport, tokenProvider: { nil })
        self.api = client
        self.playback = MediaPlaybackService(client: client)
        self.nickname = familyStore.loadNickname() ?? ""
        restoreBinding()
        notifications.onDeepLink = { [weak self] intent in
            Task { @MainActor in
                self?.handleDeepLink(intent)
            }
        }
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
            let client = DefaultAPIClient(transport: URLSessionTransport(), tokenProvider: { nil })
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
            let client = authorizedClient()
            let delivery = try await client.send(Endpoints.bootstrap(), idempotencyKey: nil)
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
        do {
            let client = authorizedClient()
            let delivery = try await client.send(Endpoints.home(date: nil), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                home = dto
            }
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
            let client = authorizedClient()
            let delivery = try await client.send(Endpoints.weeklyPlan(weekStart: start), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                weeklyPlan = dto
            }
        } catch {
            banner = "周计划暂时读不到，草稿还在"
        }
    }

    public func playDadNote() async {
        guard let mediaId = home?.dadNote?.audioMediaId else { return }
        do {
            _ = try await playback.playback(mediaId: mediaId)
            if let id = home?.dadNote?.id {
                _ = try? await authorizedClient().send(Endpoints.markDadNotePlayed(id: id), idempotencyKey: UUID().uuidString)
            }
        } catch {
            banner = "留言暂时播不了，可以先看文字"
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

    public func submitIncompleteReason(tag: ReasonTag) async {
        let date = home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        let ids = ((home?.plan.mandatory ?? []) + (home?.plan.optional ?? []))
            .filter { $0.status != "completed" && !$0.explained }
            .map(\.planItemId)
        let body = CreateIncompleteReasonRequest(
            businessDate: date,
            targetType: "all_remaining",
            targetItemIds: ids,
            voiceMediaId: nil,
            transcript: nil,
            reasonTag: tag.rawValue,
            planVersion: home?.checkIn.version ?? 0,
            assignmentVersion: home?.optionalAssignment?.version,
            overwriteConfirmed: false
        )
        do {
            let endpoint = try Endpoints.createIncompleteReason(body)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                overlay = nil
                explainedSuccessVisible = true
                explainedItemsLabel = ids.isEmpty ? "已说明原因" : "已说明原因"
                banner = response.displayMessage
            }
        } catch {
            banner = "说明还没发出去，草稿还在"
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

    public func authorizedClient() -> APIClient {
        let token = deviceToken
        return DefaultAPIClient(transport: URLSessionTransport(), tokenProvider: { token })
    }

    private func revokeLocal() async {
        try? tokenStore.clear()
        deviceToken = nil
        isBound = false
        home = nil
        bootstrap = nil
        path.removeAll()
        await playback.clear()
    }

    private func installationId() -> String {
        let key = "dc.install.id"
        if let existing = UserDefaults.standard.string(forKey: key) { return existing }
        let value = UUID().uuidString
        UserDefaults.standard.set(value, forKey: key)
        return value
    }
}
