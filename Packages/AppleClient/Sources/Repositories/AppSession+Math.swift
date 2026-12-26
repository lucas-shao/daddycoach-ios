import Algorithms
import Domain
import Foundation
import UIKit
import Wire

extension AppSession {
    public func prepareCameraIfNeeded() async -> Bool {
        guard FeatureFlags.learningEnabled else { return false }
        permissionGuide = nil
        switch camera.currentPermission() {
        case .authorized:
            return startCameraSession()
        case .notDetermined:
            let result = await camera.requestPermission()
            if result == .authorized { return startCameraSession() }
            permissionGuide = "没有相机权限。可以去系统设置打开，或改从相册选、手动输入题目。"
            return false
        case .denied, .unavailable:
            permissionGuide = "没有相机权限。可以去系统设置打开，或改从相册选、手动输入题目。"
            return false
        }
    }

    public func startCameraSession() -> Bool {
        do {
            if cameraSession.session.inputs.isEmpty {
                try cameraSession.configure()
            }
            cameraSession.start()
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .startCapture)
            return true
        } catch {
            permissionGuide = "这台设备暂时打不开相机，可以改从相册选或手动输入。"
            return false
        }
    }

    public func capturePhoto() async {
        do {
            let data = try await cameraSession.capturePhoto()
            applyCapturedImage(data)
        } catch {
            banner = "这次没拍上，可以再试一次或从相册选"
        }
    }

    public func applyCapturedImage(_ data: Data) {
        guard let image = UIImage(data: data) else {
            banner = "这张图读不出来，请换一张"
            return
        }
        captureImage = ImageCropper.normalizedUp(image)
        captureNormalizedPoints = []
        captureFailure = nil
        cropPreview = nil
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .imageReady)
        cameraSession.stop()
    }

    public func updateLasso(displayPoints: [Point2D], viewSize: CGSize) {
        guard let image = captureImage, let cg = image.cgImage else { return }
        let width = Double(cg.width)
        let height = Double(cg.height)
        captureNormalizedPoints = displayPoints.map {
            ImageGeometry.displayToNormalized(
                point: $0,
                imageWidth: width,
                imageHeight: height,
                viewWidth: Double(viewSize.width),
                viewHeight: Double(viewSize.height)
            )
        }
        let photo = ImageGeometry.photoRectInView(
            imageWidth: width,
            imageHeight: height,
            viewWidth: Double(viewSize.width),
            viewHeight: Double(viewSize.height)
        )
        let evaluation = SelectionPolicy.evaluate(displayPoints: displayPoints, photoRect: photo)
        captureFailure = evaluation.isValid ? nil : evaluation.failure?.message
    }

    public func clearLasso() {
        captureNormalizedPoints = []
        captureFailure = nil
        cropPreview = nil
    }

    public func confirmLasso() {
        guard let image = captureImage else { return }
        guard captureFailure == nil, captureNormalizedPoints.count >= 3 else {
            banner = captureFailure ?? "先把不会的地方圈起来"
            return
        }
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .selectionAccepted)
        guard let data = ImageCropper.cropJPEG(image: image, normalizedPoints: captureNormalizedPoints) else {
            banner = "裁图没有成功，请再圈一次"
            return
        }
        cropPreview = UIImage(data: data)
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .cropReady)
        Task { await uploadCropAndRecognize(data) }
    }

    public func uploadCropAndRecognize(_ jpeg: Data) async {
        guard FeatureFlags.learningEnabled else { return }
        do {
            let upload = Endpoints.uploadMedia(
                purpose: MediaPurpose.recognitionCrop.rawValue,
                file: jpeg,
                filename: "crop.jpg",
                mimeType: "image/jpeg"
            )
            let uploaded = try await authorizedClient().send(upload, idempotencyKey: UUID().uuidString)
            guard case .finished(let media) = uploaded else {
                mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.aiBusy))
                return
            }
            let meta = RecognitionMeta(
                subject: captureSubject == .english ? "english" : "math",
                regions: [RecognitionRegionMeta(order: 1, mediaId: media.mediaId, normalizedPath: captureNormalizedPoints.map { [$0.x, $0.y] })],
                retryOfJobId: lastRecognitionJobId
            )
            let endpoint = try Endpoints.createRecognition(meta)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            switch delivery {
            case .accepted(let ticket):
                lastRecognitionJobId = ticket.jobId
                mathState = MathTutorStateMachine.reduce(
                    state: mathState,
                    event: .recognitionQueued(recognitionId: ticket.recognitionId ?? ticket.jobId, jobId: ticket.jobId)
                )
                await pollRecognition(jobId: ticket.jobId, recognitionId: ticket.recognitionId)
            case .finished(let accepted):
                lastRecognitionJobId = accepted.jobId
                recognitionId = accepted.recognitionId
                await pollRecognition(jobId: accepted.jobId, recognitionId: accepted.recognitionId)
            }
        } catch {
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.aiBusy))
            banner = "识别暂时不可用，可以手动输入题目"
        }
    }

    public func pollRecognition(jobId: String, recognitionId: String?) async {
        for delay in [1.0, 2.0, 4.0, 4.0, 4.0] {
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            do {
                let delivery = try await authorizedClient().send(Endpoints.job(id: jobId), idempotencyKey: nil)
                guard case .finished(let job) = delivery else { continue }
                if job.status == "succeeded" {
                    var id = recognitionId ?? jobId
                    if case .recognitionOCR(let result) = job.typedResult {
                        id = result.recognitionId
                    }
                    self.recognitionId = id
                    let rec = try await authorizedClient().send(Endpoints.recognition(id: id), idempotencyKey: nil)
                    if case .finished(let dto) = rec {
                        if dto.ai?.isDegraded == true {
                            mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.aiBusy))
                        }
                        recognizedText = dto.regions.sorted { $0.order < $1.order }.map(\.text).joined(separator: "\n")
                        mathState = MathTutorStateMachine.reduce(state: mathState, event: .recognitionReady(text: recognizedText))
                    }
                    return
                }
                if job.status == "failed" || job.status == "timeout" || job.degraded {
                    mathState = MathTutorStateMachine.reduce(
                        state: mathState,
                        event: .jobFailedDegraded(message: job.fallback?.message ?? ProductCopy.aiBusy)
                    )
                    return
                }
            } catch {
                continue
            }
        }
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.waitTooLong))
    }

    public func confirmRecognizedQuestion() async {
        let text = recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            banner = "先确认题目文字"
            return
        }
        if let recognitionId {
            let subject = captureSubject == .english ? "english" : "math"
            let body = ConfirmRecognitionRequest(subject: subject, orderedText: text, edited: true)
            _ = try? await authorizedClient().send(try Endpoints.confirmRecognition(id: recognitionId, body: body), idempotencyKey: UUID().uuidString)
        }
        if captureSubject == .english {
            await startEnglishSession(source: recognitionId == nil ? "manual" : "recognition", text: text, recognitionId: recognitionId)
            return
        }
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .confirmQuestion)
        await createMathSession(questionText: recognitionId == nil ? text : nil, recognitionId: recognitionId, switchConfirmed: mathState.pendingReplaceSessionId != nil)
    }

    public func createMathSession(questionText: String?, recognitionId: String?, switchConfirmed: Bool) async {
        guard FeatureFlags.learningEnabled else { return }
        let body = CreateMathSessionRequest(
            recognitionId: recognitionId,
            questionText: recognitionId == nil ? questionText : nil,
            replacesSessionId: mathState.pendingReplaceSessionId,
            switchConfirmed: switchConfirmed ? true : nil
        )
        do {
            let endpoint = try Endpoints.createMathSession(body)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            switch delivery {
            case .finished(let response):
                applyMathResponse(response)
                if mathState.pendingReplaceSessionId != nil {
                    mathState = MathTutorStateMachine.reduce(state: mathState, event: .switchCompletedKeepingOldInProgress)
                }
                navigate(.mathTutor(sessionId: response.session.id))
            case .accepted(let ticket):
                mathState.jobId = ticket.jobId
                banner = ProductCopy.waitABit
                await pollMathJob(jobId: ticket.jobId)
            }
        } catch APIError.mathSwitchRequiresConfirm {
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .serverRequiresSwitchConfirm)
            overlay = .mathSwitchConfirm
        } catch {
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.aiBusy))
        }
    }

    public func resumeMathSession() async {
        guard FeatureFlags.learningEnabled else { return }
        let date = home?.businessDate ?? BusinessCalendar.businessDate(from: Date())
        do {
            if let id = home?.resume?.mathSessionId {
                await loadMathSession(id: id)
                return
            }
            let delivery = try await authorizedClient().send(Endpoints.inProgressMathSessions(date: date), idempotencyKey: nil)
            if case .finished(let page) = delivery, let first = page.items.first {
                await loadMathSession(id: first.id)
            } else {
                banner = "今天还没有进行中的题目"
            }
        } catch {
            banner = "上次的题目暂时读不到"
        }
    }

    public func loadMathSession(id: String) async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.mathSession(id: id), idempotencyKey: nil)
            if case .finished(let response) = delivery {
                applyMathResponse(response)
                navigate(.mathTutor(sessionId: id))
            }
        } catch {
            banner = "这道题暂时打不开"
        }
    }

    public func submitMathTurn(action: MathTurnAction, text: String?, optionId: String?, source: MathTurnSource) async {
        guard let sessionId = mathState.sessionId else { return }
        let body = MathTurnRequest(
            version: mathState.version,
            action: action.rawValue,
            text: text,
            optionId: optionId,
            source: source.rawValue
        )
        do {
            let endpoint = try Endpoints.mathTurn(sessionId: sessionId, body: body)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            switch delivery {
            case .finished(let response):
                applyMathResponse(response)
            case .accepted(let ticket):
                banner = ProductCopy.waitABit
                await pollMathJob(jobId: ticket.jobId)
            }
        } catch {
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.aiBusy))
        }
    }

    public func pollMathJob(jobId: String) async {
        for delay in [1.0, 2.0, 4.0, 4.0] {
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            do {
                let delivery = try await authorizedClient().send(Endpoints.job(id: jobId), idempotencyKey: nil)
                guard case .finished(let job) = delivery else { continue }
                if job.status == "succeeded" {
                    if case .mathGuide(let result) = job.typedResult {
                        await loadMathSession(id: result.sessionId)
                        return
                    }
                    if let sessionId = mathState.sessionId {
                        await loadMathSession(id: sessionId)
                        return
                    }
                }
                if job.status == "failed" || job.status == "timeout" || job.degraded {
                    mathState = MathTutorStateMachine.reduce(
                        state: mathState,
                        event: .jobFailedDegraded(message: job.fallback?.message ?? ProductCopy.aiBusy)
                    )
                    return
                }
            } catch {
                continue
            }
        }
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.waitTooLong))
    }

    public func startVoiceAsk() async {
        permissionGuide = nil
        let speechOK = await recognizer.requestAuthorization()
        let micOK = await audio.requestMicPermission()
        guard speechOK, micOK else {
            permissionGuide = "语音问问需要麦克风和语音识别权限。也可以直接打字提问。"
            return
        }
        guard recognizer.isOnDeviceAvailable(locale: "zh-CN") else {
            permissionGuide = "这台 iPad 暂时不能做端侧识别，请改用文字提问。原声不会上传。"
            return
        }
        speech.stop()
        audio.stopPlayback()
        do {
            try audio.beginRecording()
            try recognizer.startLive(locale: "zh-CN") { [weak self] text in
                Task { @MainActor in
                    self?.mathState.voiceDraft = text
                }
            }
        } catch {
            permissionGuide = "端侧识别没有启动，请改用文字提问。"
        }
    }

    public func stopVoiceAsk() {
        let text = recognizer.stopLive()
        audio.stopRecording()
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .voiceDraftReady(text))
    }

    public func confirmVoiceAskAndSend() async {
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .confirmVoiceAsk)
        guard let request = VoiceAskPolicy.confirmedTurn(version: mathState.version, draft: mathState.draftText) else { return }
        await submitMathTurn(action: .ask, text: request.text, optionId: nil, source: .voiceOnDevice)
    }

    public func requestMathSwitch() {
        if mathState.needsSwitchConfirm {
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .requestSwitch)
            overlay = .mathSwitchConfirm
        } else {
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .requestSwitch)
            navigate(.capture(subject: .math))
        }
    }

    public func confirmMathSwitch() {
        overlay = nil
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .confirmSwitch)
        navigate(.capture(subject: .math))
    }

    public func cancelMathSwitch() {
        overlay = nil
        mathState = MathTutorStateMachine.reduce(state: mathState, event: .cancelSwitch)
    }

    public func loadVariants() async {
        guard let sessionId = mathState.sessionId else { return }
        do {
            let delivery = try await authorizedClient().send(Endpoints.mathVariants(sessionId: sessionId), idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                let items = response.items.map {
                    MathTutorVariant(id: $0.id, question: $0.question, unit: $0.unit, optional: $0.optional ?? false)
                }
                mathState = MathTutorStateMachine.reduce(state: mathState, event: .variantsLoaded(items, aiStatus: response.ai?.status))
                if let first = response.items.first {
                    variantQuestion = first
                    navigate(.mathPractice(variantId: first.id, challengeId: nil))
                }
            }
        } catch {
            mathState = MathTutorStateMachine.reduce(state: mathState, event: .markDegraded(reason: ProductCopy.aiBusy))
        }
    }

    public func startDailyPractice() async {
        do {
            let delivery = try await authorizedClient().send(Endpoints.dailyPractice(), idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                variantQuestion = response.variant
                navigate(.mathPractice(variantId: response.variant.id, challengeId: nil))
            }
        } catch {
            banner = ProductCopy.aiBusy
        }
    }

    public func submitVariant(answer: String, hintUsed: Bool, challengeId: String?) async {
        guard let id = variantQuestion?.id else { return }
        let body = VariantAttemptRequest(
            answer: answer,
            hintUsed: hintUsed,
            challengeId: challengeId,
            submittedAt: ISO8601Stamp.shanghaiNow()
        )
        do {
            let endpoint = try Endpoints.variantAttempt(id: id, body: body)
            let delivery = try await authorizedClient().send(endpoint, idempotencyKey: UUID().uuidString)
            if case .finished(let response) = delivery {
                variantFeedback = response.feedback ?? response.attempt.verdict
                mathState = MathTutorStateMachine.reduce(
                    state: mathState,
                    event: .variantFeedback(variantFeedback ?? "", aiStatus: nil)
                )
                await refreshMistakes()
                await refreshHome()
            }
        } catch {
            banner = "这次判题没有完成，答案还留着"
        }
    }

    public func applyMathResponse(_ response: MathSessionResponse) {
        mathResponse = response
        mathState = MathTutorStateMachine.reduce(
            state: mathState,
            event: .sessionLoaded(
                sessionId: response.session.id,
                status: response.session.status,
                stage: response.session.stage,
                version: response.session.version,
                questionText: response.session.questionText ?? recognizedText,
                turnQuestion: response.turn?.question ?? "",
                options: (response.turn?.options ?? []).map { MathTutorOption(id: $0.id, text: $0.text) },
                allowedActions: response.turn?.allowedActions ?? [],
                hintLevel: response.turn?.hintLevel ?? response.session.hintLevel ?? 0,
                hasAnswered: (response.session.validAttempts ?? 0) > 0,
                aiStatus: response.ai?.status
            )
        )
        if response.turn?.stage == MathStage.variants.rawValue || response.session.stage == MathStage.variants.rawValue {
            Task { await loadVariants() }
        }
    }
}
