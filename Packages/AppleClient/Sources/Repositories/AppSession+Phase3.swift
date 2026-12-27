import Algorithms
import Domain
import Foundation
import UIKit
import Wire

extension AppSession {
    public func refreshDailyChallenges() async {
        guard FeatureFlags.learningEnabled else { return }
        do {
            let delivery = try await authorizedClient().send(Endpoints.dailyChallenges(date: home?.businessDate), idempotencyKey: nil)
            if case .finished(let list) = delivery {
                challengeList = list
                if let current = ChallengePolicy.currentItem(in: list) {
                    await loadChallenge(id: current.id)
                }
            }
        } catch {
            banner = "今日挑战暂时读不到，可以稍后再试"
        }
    }

    public func loadChallenge(id: String) async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.dailyChallenge(id: id), idempotencyKey: nil)
            if case .finished(let detail) = delivery {
                currentChallenge = detail
                if let variantId = detail.variantId {
                    variantQuestion = MathVariantDTO(id: variantId, question: detail.question, unit: detail.unit, optional: false)
                }
            }
        } catch {
            if let item = challengeList?.items.first(where: { $0.id == id }) {
                currentChallenge = DailyChallengeDetailDTO(
                    id: item.id,
                    index: item.index,
                    total: item.total,
                    mistakeId: item.mistakeId,
                    variantId: item.variantId,
                    knowledgeTags: item.knowledgeTags,
                    question: item.question,
                    status: item.status,
                    mastery: item.mastery,
                    correctStreak: item.correctStreak,
                    existingAnswer: nil,
                    hintUsed: nil,
                    unit: nil
                )
            }
        }
    }

    public func submitChallengeAnswer(_ answer: String) async {
        guard let challenge = currentChallenge, let variantId = challenge.variantId ?? variantQuestion?.id else {
            banner = "这道挑战还没准备好"
            return
        }
        let body = VariantAttemptRequest(
            answer: answer,
            hintUsed: challengeHint != nil,
            challengeId: challenge.id,
            submittedAt: ISO8601Stamp.shanghaiNow()
        )
        let key = UUID().uuidString
        do {
            enqueueJSON(method: "POST", path: "/math/variants/\(variantId)/attempts", payload: try JSONBody.encode(body), key: key)
            let delivery = try await authorizedClient().send(try Endpoints.variantAttempt(id: variantId, body: body), idempotencyKey: key)
            if case .finished(let response) = delivery {
                challengeFeedback = response.feedback ?? response.attempt.verdict
                challengeDegraded = false
                await refreshDailyChallenges()
                await refreshMistakes()
                await refreshHome()
            }
        } catch {
            challengeFeedback = "这次判题没有完成，答案还留着"
        }
    }

    public func requestChallengeHint() async {
        guard let variantId = currentChallenge?.variantId ?? variantQuestion?.id else { return }
        do {
            let delivery = try await authorizedClient().send(Endpoints.variantHint(id: variantId), idempotencyKey: UUID().uuidString)
            if case .finished(let hint) = delivery {
                challengeHint = hint.hint
            }
        } catch {
            challengeHint = "先看看题目在问什么，再试着列一步。"
        }
    }

    public func refreshMistakes(filter: WrongBookFilter? = nil) async {
        guard FeatureFlags.learningEnabled else { return }
        if let filter { wrongBookFilter = filter }
        let today = home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        let from = wrongBookFilter == .all ? nil : BusinessCalendar.addingDays(-30, to: today).iso
        do {
            let delivery = try await authorizedClient().send(
                Endpoints.mistakes(
                    mastery: WrongBookPolicy.defaultMasteryQuery(for: wrongBookFilter),
                    from: from,
                    to: today.iso
                ),
                idempotencyKey: nil
            )
            if case .finished(let page) = delivery {
                let query = WrongBookQuery(
                    filter: wrongBookFilter,
                    subject: wrongBookSubject,
                    last30DaysOnly: wrongBookFilter != .all,
                    today: today
                )
                mistakes = WrongBookPolicy.visibleItems(page.items, query: query)
            }
        } catch {
            // 错题本失败不阻断练习
        }
    }

    public func loadMistakeDetail(id: String) async {
        mistakeImageData = nil
        do {
            let delivery = try await authorizedClient().send(Endpoints.mistake(id: id), idempotencyKey: nil)
            if case .finished(let detail) = delivery {
                mistakeDetail = detail
                if let mediaId = detail.imageMediaId {
                    mistakeImageData = try? await playbackService.downloadPlayback(mediaId: mediaId, deviceToken: currentBinding?.deviceToken)
                }
            }
        } catch {
            banner = "这道错题暂时打不开"
        }
    }

    public func practiceMistake(id: String) async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.practiceMistake(id: id), idempotencyKey: UUID().uuidString)
            switch delivery {
            case .finished(let response):
                if response.ai?.isDegraded == true {
                    banner = ProductCopy.aiBusy
                }
                if let variant = response.variant {
                    variantQuestion = variant
                    navigate(.mathPractice(variantId: variant.id, challengeId: nil))
                }
            case .accepted:
                banner = ProductCopy.waitABit
            }
        } catch {
            banner = ProductCopy.aiBusy
        }
    }

    public func refreshEnglishPhrases(excluding: [String] = []) async {
        guard FeatureFlags.learningEnabled else { return }
        do {
            let delivery = try await authorizedClient().send(Endpoints.englishPhrases(limit: 5, exclude: excluding), idempotencyKey: nil)
            if case .finished(let page) = delivery {
                englishPhrases = page.items
            }
        } catch {
            if englishPhrases.isEmpty {
                englishPhrases = [
                    EnglishPhraseDTO(id: "local-1", text: "I usually get up at seven.", meaning: "我通常七点起床。"),
                    EnglishPhraseDTO(id: "local-2", text: "There are eight books on the desk.", meaning: "桌上有八本书。"),
                    EnglishPhraseDTO(id: "local-3", text: "My favourite season is autumn.", meaning: "我最喜欢的季节是秋天。"),
                    EnglishPhraseDTO(id: "local-4", text: "We often play games after school.", meaning: "我们放学后经常玩游戏。")
                ]
            }
        }
    }

    public func startEnglishSession(source: String, phraseId: String? = nil, text: String? = nil, recognitionId: String? = nil) async {
        guard FeatureFlags.learningEnabled else { return }
        let body = CreateEnglishSessionRequest(source: source, recognitionId: recognitionId, phraseId: phraseId, text: text)
        do {
            let delivery = try await authorizedClient().send(try Endpoints.createEnglishSession(body), idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                englishSession = response
                englishTargetIndex = 0
                englishAttemptCount = 0
                resetEnglishAttempt()
                navigate(.englishPractice(sessionId: response.session.id))
            }
        } catch {
            banner = "这句暂时练不了，可以换一句或手动输入"
        }
    }

    public func speakCurrentEnglish(slow: Bool) {
        englishSlow = slow
        guard let text = currentEnglishTarget?.text else { return }
        speech.stop()
        audio.stopPlayback()
        try? audio.beginTTS()
        speech.onSpeakRange = { [weak self] range in
            Task { @MainActor in
                self?.englishSpokenOffset = range.location
            }
        }
        speech.onSpeakFinished = { [weak self] in
            Task { @MainActor in
                self?.audio.finishTTS()
            }
        }
        speech.speakEnglish(text, accent: englishSession?.session.accent ?? "en-US", slow: slow)
    }

    public func startEnglishRecording() async {
        permissionGuide = nil
        speech.stop()
        audio.stopPlayback()
        audio.finishTTS()
        let micOK = await audio.requestMicPermission()
        guard micOK else {
            permissionGuide = "没有麦克风权限，可以先听示范。"
            return
        }
        do {
            _ = try audio.startAACRecording(maxDuration: 30)
            isRecordingEnglish = true
        } catch {
            banner = "现在录不了，可以先听示范"
        }
    }

    public func stopEnglishRecording() {
        audio.stopRecording()
        isRecordingEnglish = false
        if let url = audio.lastRecordingURL, let data = try? Data(contentsOf: url) {
            englishRecordingPath = try? files.save(data: data, name: "english-\(UUID().uuidString).m4a")
        }
    }

    public func playEnglishRecording() {
        guard let path = englishRecordingPath else { return }
        speech.stop()
        try? audio.playLocal(url: files.url(relativePath: path))
    }

    public func evaluateEnglishAttempt() async {
        guard let path = englishRecordingPath, let target = currentEnglishTarget else { return }
        let locale = englishSession?.session.accent ?? "en-US"
        let onDevice = recognizer.isOnDeviceAvailable(locale: locale)
        var recognized = RecognizedSpeech(text: "", samples: [], averageConfidence: nil)
        if onDevice, await recognizer.requestAuthorization() {
            recognized = (try? await recognizer.recognizeDetailed(url: files.url(relativePath: path), locale: locale))
                ?? RecognizedSpeech(text: "", samples: [], averageConfidence: nil)
        }
        englishRecognizedText = recognized.text
        let duration = max(audio.playbackProgress(mediaId: nil).duration, 1)
        let signal = SignalSummary(
            durationSec: duration,
            voicedRatio: recognized.text.isEmpty ? 0.05 : 0.8,
            peakToAverage: 3,
            noiseFloor: 0.1,
            decoded: true
        )
        let alignment = WordAligner(calibrated: recognized.averageConfidence != nil).align(
            target: target.text,
            samples: recognized.samples,
            signal: signal
        )
        englishAlignment = alignment
        englishScore = EnglishScorePolicy.present(
            alignment: alignment,
            onDeviceAvailable: onDevice,
            recognizedText: recognized.text
        )
        englishAttemptCount += 1
        await submitEnglishAttempt(target: target, recognized: recognized, alignment: alignment)
    }

    public func submitEnglishAttempt(target: EnglishTargetDTO, recognized: RecognizedSpeech, alignment: AlignmentResult) async {
        guard let sessionId = englishSession?.session.id, let path = englishRecordingPath else { return }
        var mediaId = ""
        do {
            let data = try files.load(relativePath: path)
            let upload = Endpoints.uploadMedia(
                purpose: MediaPurpose.englishAttemptRecording.rawValue,
                file: data,
                filename: "attempt.m4a",
                mimeType: "audio/mp4"
            )
            let uploaded = try await authorizedClient().send(upload, idempotencyKey: UUID().uuidString)
            if case .finished(let dto) = uploaded {
                mediaId = dto.mediaId
            }
        } catch {
            let uploadId = UUID().uuidString
            enqueueMedia(id: uploadId, path: "/media/uploads", relativePath: path)
            banner = ProductCopy.waitingSync
        }
        let pairs = alignment.pairs.map {
            AlignmentPairDTO(target: $0.target, recognized: $0.recognized, confidence: $0.confidence)
        }
        let body = EnglishAttemptRequest(
            targetId: target.id,
            recordingMediaId: mediaId,
            durationMs: 3000,
            recognizedText: recognized.text,
            alignment: pairs,
            wordConfidencesTrusted: alignment.wordConfidencesTrusted,
            accuracy: englishScore.showsNumericScore ? englishScore.accuracy : nil
        )
        let key = UUID().uuidString
        do {
            enqueueJSON(
                method: "POST",
                path: "/english/sessions/\(sessionId)/attempts",
                payload: try JSONBody.encode(body),
                key: key
            )
            let delivery = try await authorizedClient().send(
                try Endpoints.englishAttempt(sessionId: sessionId, body: body),
                idempotencyKey: key
            )
            if case .finished(let response) = delivery {
                englishFeedback = response.attempt.feedback ?? englishScore.encouragement
                if response.ai?.isDegraded == true {
                    banner = ProductCopy.aiBusy
                }
                if response.countsTowardPlan {
                    await refreshHome()
                }
            }
        } catch {
            englishFeedback = englishScore.encouragement
            banner = ProductCopy.waitingSync
        }
    }

    public var currentEnglishTarget: EnglishTargetDTO? {
        guard let targets = englishSession?.targets, targets.indices.contains(englishTargetIndex) else { return nil }
        return targets.sorted { $0.order < $1.order }[englishTargetIndex]
    }

    public func resetEnglishAttempt() {
        englishRecordingPath = nil
        englishRecognizedText = ""
        englishAlignment = nil
        englishScore = EnglishScorePresentation(showsNumericScore: false, accuracy: nil, encouragement: "", wordTones: [])
        englishFeedback = nil
        englishSpokenOffset = 0
    }

    public func confirmTimeAnomaly(_ choice: TimeAnomalyChoice) async {
        timeAnomalyState = TimeAnomalyPolicy.reduce(state: timeAnomalyState, event: .expireIfNeeded(now: Date()), now: Date())
        guard timeAnomalyState.phase != .expired, let prompt = timeAnomalyState.prompt, let original = pendingActivityRequest else {
            banner = TimeAnomalyPolicy.expiredMessage
            overlay = nil
            return
        }
        timeAnomalyState = TimeAnomalyPolicy.reduce(state: timeAnomalyState, event: .choose(choice), now: Date())
        guard let retry = TimeAnomalyPolicy.retryRequest(original: original, prompt: prompt, choice: choice, now: Date()) else {
            timeAnomalyState = TimeAnomalyPolicy.reduce(state: timeAnomalyState, event: .expireIfNeeded(now: Date()), now: Date())
            banner = TimeAnomalyPolicy.expiredMessage
            return
        }
        let key = UUID().uuidString
        do {
            let delivery = try await authorizedClient().send(try Endpoints.createActivityRecord(retry), idempotencyKey: key)
            if case .finished(let response) = delivery {
                timeAnomalyState = TimeAnomalyPolicy.reduce(state: timeAnomalyState, event: .retrySucceeded, now: Date())
                overlay = nil
                await applySuccessfulRecord(response, metricType: "minutes")
            }
        } catch {
            timeAnomalyState = TimeAnomalyPolicy.reduce(state: timeAnomalyState, event: .retryFailedKeepPrompt, now: Date())
            banner = "这次还没有保存成功，请再确认一次"
        }
    }

    public func cancelTimeAnomaly() {
        timeAnomalyState = TimeAnomalyPolicy.reduce(state: timeAnomalyState, event: .cancel, now: Date())
        overlay = nil
    }

    public func requireParentGate() -> Bool {
        if ParentGatePolicy.isTokenValid(token: parentToken, expiresAt: parentTokenExpiresAt, now: Date()) {
            return true
        }
        overlay = .parentVerification
        return false
    }

    public func saveFamilySettings(nickname: String, dadAvatarId: String?, dadPhotoIds: [String]?, clips: [String: [String]]?) async {
        guard requireParentGate(), let token = parentToken, let version = bootstrap?.family.settingsVersion else { return }
        guard ParentGatePolicy.nicknameAllowed(nickname) else {
            banner = "昵称需要 1 到 12 个字"
            return
        }
        do {
            let endpoint = try Endpoints.patchFamilySettings(
                PatchFamilySettingsRequest(
                    version: version,
                    nickname: nickname,
                    dadAvatarId: dadAvatarId,
                    dadPhotoIds: dadPhotoIds,
                    encouragementClipIdsByScene: clips
                ),
                parentToken: token
            )
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            if case .finished(let dto) = delivery {
                bootstrap = dto
                self.nickname = dto.child.nickname
                familyStore.saveNickname(dto.child.nickname)
                let previousMediaId = dadAvatarMediaId
                let nextMediaId = FamilyAssetPolicy.avatarMediaId(dto.dadAvatar)
                persistDadAvatarMediaId(nextMediaId)
                dadAvatarMediaId = nextMediaId
                persistBusinessDate(dto.serverBusinessDate)
                if ClientPerformancePolicy.shouldReplaceAvatar(
                    previousMediaId: previousMediaId,
                    nextMediaId: nextMediaId,
                    hasImage: dadAvatarImage != nil
                ) {
                    await loadDadAvatarImage()
                }
                scheduleCelebrationPhotoPrefetch()
                await refreshHome()
            }
        } catch {
            banner = "家庭配置没有保存成功"
        }
    }

    public func refreshReminders() async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.getReminders(), idempotencyKey: nil)
            if case .finished(let dto) = delivery {
                reminderSettings = dto
            }
        } catch {
            reminderSettings = ReminderSettingsDTO(
                enabled: true,
                firstTime: "18:30",
                secondEnabled: false,
                secondTime: "20:00",
                timezone: "Asia/Shanghai",
                version: 1
            )
        }
    }

    public func saveReminders(_ settings: ReminderSettingsDTO) async {
        do {
            let delivery = try await authorizedClient().send(try Endpoints.putReminders(settings), idempotencyKey: UUID().uuidString)
            if case .finished(let dto) = delivery {
                reminderSettings = dto
            }
        } catch {
            banner = "提醒设置没有保存成功"
        }
    }

    public func refreshStorageOverview() {
        let occupancy = files.occupancy()
        let pending = PendingOutboxPolicy.pendingCount((try? outboxStore.loadAll()) ?? [])
        storageOverview = LocalStorageOverview(
            mediaBytes: occupancy.bytes,
            audioFileCount: occupancy.audio,
            imageFileCount: occupancy.image,
            pendingOutboxCount: pending,
            snapshotCount: home == nil ? 0 : 1
        )
        pendingOutboxCount = pending
    }

    public func clearLocalMediaCache() {
        files.clearMediaCache()
        refreshStorageOverview()
        banner = "本地音频和图片缓存已清理，云端记录还在"
    }

    public func clearPendingOutbox() {
        try? outboxStore.deleteAll()
        refreshStorageOverview()
        banner = "待同步队列已清空，已经同步到云端的记录不受影响"
    }

    public func unbindDevice() async {
        guard requireParentGate() else { return }
        generation += 1
        try? processorClear()
        await revokeLocal()
        nickname = ""
        familyStore.saveNickname("")
    }

    private func processorClear() throws {
        try outboxStore.deleteAll()
    }

    public func loadDeviceInfoFallback() {
        currentBinding = try? tokenStore.load()
    }
}
