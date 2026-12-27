import Domain
import Foundation

public enum JSONBody {
    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
}

public enum Endpoints {
    public static func bind(_ body: BindDeviceRequest) throws -> Endpoint<BindDeviceResponse> {
        Endpoint(method: HTTPMethod.post, path: "/devices/bind", body: try JSONBody.encode(body), requiresAuth: false)
    }

    public static func bootstrap() -> Endpoint<BootstrapDTO> {
        Endpoint(method: HTTPMethod.get, path: "/family/bootstrap")
    }

    public static func parentVerification(_ body: ParentVerificationRequest) throws -> Endpoint<ParentVerificationResponse> {
        Endpoint(method: HTTPMethod.post, path: "/family/parent-verification", body: try JSONBody.encode(body))
    }

    public static func patchFamilySettings(_ body: PatchFamilySettingsRequest, parentToken: String) throws -> Endpoint<BootstrapDTO> {
        Endpoint(
            method: HTTPMethod.patch,
            path: "/family/settings",
            body: try JSONBody.encode(body),
            parentVerificationToken: parentToken
        )
    }

    public static func getReminders() -> Endpoint<ReminderSettingsDTO> {
        Endpoint(method: HTTPMethod.get, path: "/settings/reminders")
    }

    public static func putReminders(_ body: ReminderSettingsDTO) throws -> Endpoint<ReminderSettingsDTO> {
        Endpoint(method: HTTPMethod.put, path: "/settings/reminders", body: try JSONBody.encode(body))
    }

    public static func home(date: BusinessDate?) -> Endpoint<HomeDTO> {
        var query: [String: String] = [:]
        if let date { query["date"] = date.iso }
        return Endpoint(method: HTTPMethod.get, path: "/home", query: query)
    }

    public static func greetingsToday() -> Endpoint<GreetingsTodayDTO> {
        Endpoint(method: HTTPMethod.get, path: "/greetings/today")
    }

    public static func weeklyPlan(weekStart: BusinessDate) -> Endpoint<WeeklyPlanDTO> {
        Endpoint(method: HTTPMethod.get, path: "/weekly-plans/\(weekStart.iso)")
    }

    public static func putWeeklyPlan(weekStart: BusinessDate, body: PutWeeklyPlanRequest) throws -> Endpoint<WeeklyPlanDTO> {
        Endpoint(method: HTTPMethod.put, path: "/weekly-plans/\(weekStart.iso)", body: try JSONBody.encode(body))
    }

    public static func copyPreview(weekStart: BusinessDate, mode: String) throws -> Endpoint<CopyPreviewDTO> {
        Endpoint(
            method: HTTPMethod.post,
            path: "/weekly-plans/\(weekStart.iso)/copy-preview",
            body: try JSONBody.encode(CopyPreviewRequest(mode: mode))
        )
    }

    public static func activityTypes(includeInactive: Bool = false) -> Endpoint<PageDTO<ActivityTypeDTO>> {
        var query: [String: String] = [:]
        if includeInactive { query["includeInactive"] = "true" }
        return Endpoint(method: HTTPMethod.get, path: "/activity-types", query: query)
    }

    public static func createActivityType(_ body: CreateActivityTypeRequest) throws -> Endpoint<ActivityTypeDTO> {
        Endpoint(method: HTTPMethod.post, path: "/activity-types", body: try JSONBody.encode(body))
    }

    public static func patchActivityType(id: String, body: PatchActivityTypeRequest) throws -> Endpoint<ActivityTypeDTO> {
        Endpoint(method: HTTPMethod.patch, path: "/activity-types/\(id)", body: try JSONBody.encode(body))
    }

    public static func deleteActivityType(id: String, version: Int) -> Endpoint<ActivityTypeDTO> {
        Endpoint(method: HTTPMethod.delete, path: "/activity-types/\(id)", query: ["version": String(version)])
    }

    public static func checkIns(month: YearMonth) -> Endpoint<CheckInMonthDTO> {
        Endpoint(method: HTTPMethod.get, path: "/check-ins", query: ["month": month.iso])
    }

    public static func checkIn(date: BusinessDate) -> Endpoint<CheckInDetailDTO> {
        Endpoint(method: HTTPMethod.get, path: "/check-ins/\(date.iso)")
    }

    public static func createActivityRecord(_ body: CreateActivityRecordRequest) throws -> Endpoint<ActivityRecordResponse> {
        Endpoint(method: HTTPMethod.post, path: "/activity-records", body: try JSONBody.encode(body))
    }

    public static func activityRecords(activityTypeId: String?, from: String?, to: String?, limit: Int = 20, cursor: String?) -> Endpoint<PageDTO<ActivityRecordDTO>> {
        var query = ["limit": String(limit)]
        if let activityTypeId { query["activityTypeId"] = activityTypeId }
        if let from { query["from"] = from }
        if let to { query["to"] = to }
        if let cursor { query["cursor"] = cursor }
        return Endpoint(method: HTTPMethod.get, path: "/activity-records", query: query)
    }

    public static func patchActivityRecord(id: String, body: PatchActivityRecordRequest) throws -> Endpoint<ActivityRecordResponse> {
        Endpoint(method: HTTPMethod.patch, path: "/activity-records/\(id)", body: try JSONBody.encode(body))
    }

    public static func deleteActivityRecord(id: String, version: Int) -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.delete, path: "/activity-records/\(id)", query: ["version": String(version)])
    }

    public static func personalBests() -> Endpoint<PageDTO<PersonalBestItemDTO>> {
        Endpoint(method: HTTPMethod.get, path: "/personal-bests")
    }

    public static func personalBestEvents(typeId: String) -> Endpoint<PersonalBestEventsDTO> {
        Endpoint(method: HTTPMethod.get, path: "/personal-bests/\(typeId)/events")
    }

    public static func celebrationReceipt(eventId: String, body: CelebrationReceiptRequest) throws -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.post, path: "/celebrations/\(eventId)/receipt", body: try JSONBody.encode(body))
    }

    public static func dailyOptional(date: BusinessDate?) -> Endpoint<DailyOptionalAssignmentDTO> {
        var query: [String: String] = [:]
        if let date { query["date"] = date.iso }
        return Endpoint(method: HTTPMethod.get, path: "/daily-optional-assignments", query: query)
    }

    public static func startOptional(id: String, body: AssignmentActionRequest) throws -> Endpoint<DailyOptionalAssignmentDTO> {
        Endpoint(method: HTTPMethod.post, path: "/daily-optional-assignments/\(id)/start", body: try JSONBody.encode(body))
    }

    public static func swapOptional(id: String, body: AssignmentActionRequest) throws -> Endpoint<DailyOptionalAssignmentDTO> {
        Endpoint(method: HTTPMethod.post, path: "/daily-optional-assignments/\(id)/swap", body: try JSONBody.encode(body))
    }

    public static func dailyChallenges(date: BusinessDate?) -> Endpoint<DailyChallengeListDTO> {
        var query: [String: String] = [:]
        if let date { query["date"] = date.iso }
        return Endpoint(method: HTTPMethod.get, path: "/daily-challenges", query: query)
    }

    public static func dailyChallenge(id: String) -> Endpoint<DailyChallengeDetailDTO> {
        Endpoint(method: HTTPMethod.get, path: "/daily-challenges/\(id)")
    }

    public static func mistakes(mastery: String?, from: String?, to: String?) -> Endpoint<PageDTO<MistakeItemDTO>> {
        var query: [String: String] = [:]
        if let mastery { query["mastery"] = mastery }
        if let from { query["from"] = from }
        if let to { query["to"] = to }
        return Endpoint(method: HTTPMethod.get, path: "/mistakes", query: query)
    }

    public static func mistake(id: String) -> Endpoint<MistakeDetailDTO> {
        Endpoint(method: HTTPMethod.get, path: "/mistakes/\(id)")
    }

    public static func practiceMistake(id: String) -> Endpoint<MistakePracticeResponse> {
        Endpoint(method: HTTPMethod.post, path: "/mistakes/\(id)/practice", body: Data("{}".utf8), preferAsync: true)
    }

    public static func recognition(id: String) -> Endpoint<RecognitionDTO> {
        Endpoint(method: HTTPMethod.get, path: "/recognitions/\(id)")
    }

    public static func confirmRecognition(id: String, body: ConfirmRecognitionRequest) throws -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.post, path: "/recognitions/\(id)/confirm", body: try JSONBody.encode(body))
    }

    public static func createMathSession(_ body: CreateMathSessionRequest) throws -> Endpoint<MathSessionResponse> {
        Endpoint(method: HTTPMethod.post, path: "/math/sessions", body: try JSONBody.encode(body), preferAsync: true)
    }

    public static func mathSession(id: String) -> Endpoint<MathSessionResponse> {
        Endpoint(method: HTTPMethod.get, path: "/math/sessions/\(id)")
    }

    public static func inProgressMathSessions(date: BusinessDate) -> Endpoint<PageDTO<MathSessionDTO>> {
        Endpoint(method: HTTPMethod.get, path: "/math/sessions", query: ["status": "IN_PROGRESS", "date": date.iso])
    }

    public static func mathTurn(sessionId: String, body: MathTurnRequest) throws -> Endpoint<MathSessionResponse> {
        Endpoint(method: HTTPMethod.post, path: "/math/sessions/\(sessionId)/turns", body: try JSONBody.encode(body), preferAsync: true)
    }

    public static func unlockMath(sessionId: String, body: UnlockMathRequest) throws -> Endpoint<UnlockMathResponse> {
        Endpoint(method: HTTPMethod.post, path: "/math/sessions/\(sessionId)/unlock", body: try JSONBody.encode(body))
    }

    public static func mathVariants(sessionId: String) -> Endpoint<MathVariantsResponse> {
        Endpoint(method: HTTPMethod.post, path: "/math/sessions/\(sessionId)/variants", body: Data("{}".utf8), preferAsync: true)
    }

    public static func dailyPractice() -> Endpoint<DailyPracticeResponse> {
        Endpoint(method: HTTPMethod.post, path: "/math/daily-practice", body: Data("{}".utf8), preferAsync: true)
    }

    public static func variantAttempt(id: String, body: VariantAttemptRequest) throws -> Endpoint<VariantAttemptResponse> {
        Endpoint(method: HTTPMethod.post, path: "/math/variants/\(id)/attempts", body: try JSONBody.encode(body))
    }

    public static func variantHint(id: String) -> Endpoint<HintResponse> {
        Endpoint(method: HTTPMethod.post, path: "/math/variants/\(id)/hint", body: Data("{}".utf8))
    }

    public static func englishPhrases(limit: Int = 5, exclude: [String]) -> Endpoint<PageDTO<EnglishPhraseDTO>> {
        var query = ["limit": String(limit)]
        if !exclude.isEmpty { query["exclude"] = exclude.joined(separator: ",") }
        return Endpoint(method: HTTPMethod.get, path: "/english/phrases", query: query)
    }

    public static func createEnglishSession(_ body: CreateEnglishSessionRequest) throws -> Endpoint<EnglishSessionResponse> {
        Endpoint(method: HTTPMethod.post, path: "/english/sessions", body: try JSONBody.encode(body))
    }

    public static func englishSession(id: String) -> Endpoint<EnglishSessionResponse> {
        Endpoint(method: HTTPMethod.get, path: "/english/sessions/\(id)")
    }

    public static func englishAttempt(sessionId: String, body: EnglishAttemptRequest) throws -> Endpoint<EnglishAttemptResponse> {
        Endpoint(method: HTTPMethod.post, path: "/english/sessions/\(sessionId)/attempts", body: try JSONBody.encode(body), preferAsync: true)
    }

    public static func deleteEnglishRecording(attemptId: String) -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.delete, path: "/english/attempts/\(attemptId)/recording")
    }

    public static func createIncompleteReason(_ body: CreateIncompleteReasonRequest) throws -> Endpoint<IncompleteReasonResponse> {
        Endpoint(method: HTTPMethod.post, path: "/incomplete-reasons", body: try JSONBody.encode(body))
    }

    public static func patchIncompleteReason(id: String, body: CreateIncompleteReasonRequest) throws -> Endpoint<IncompleteReasonResponse> {
        Endpoint(method: HTTPMethod.patch, path: "/incomplete-reasons/\(id)", body: try JSONBody.encode(body))
    }

    public static func devices() -> Endpoint<PageDTO<DeviceBindingInfoDTO>> {
        Endpoint(method: HTTPMethod.get, path: "/devices")
    }

    public static func deleteIncompleteReason(id: String, version: Int) -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.delete, path: "/incomplete-reasons/\(id)", query: ["version": String(version)])
    }

    public static func dadNote(date: BusinessDate) -> Endpoint<DadNoteEnvelopeDTO> {
        Endpoint(method: HTTPMethod.get, path: "/dad-notes/\(date.iso)")
    }

    public static func markDadNoteRead(id: String) -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.post, path: "/dad-notes/\(id)/read", body: Data("{}".utf8))
    }

    public static func markDadNotePlayed(id: String) -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.post, path: "/dad-notes/\(id)/played", body: Data("{}".utf8))
    }

    public static func dadPhotoAssets() -> Endpoint<DadPhotoAssetsDTO> {
        Endpoint(method: HTTPMethod.get, path: "/dad-photo-assets")
    }

    public static func dadVoiceClips(scene: String?) -> Endpoint<DadVoiceClipsDTO> {
        var query: [String: String] = [:]
        if let scene { query["scene"] = scene }
        return Endpoint(method: HTTPMethod.get, path: "/dad-voice-clips", query: query)
    }

    public static func deleteMedia(id: String) -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.delete, path: "/media/\(id)")
    }

    public static func uploadMedia(purpose: String, file: Data, filename: String, mimeType: String) -> Endpoint<MediaUploadDTO> {
        let form = MultipartForm(
            fields: [("purpose", purpose)],
            files: [("file", filename, mimeType, file)]
        )
        return Endpoint(
            method: HTTPMethod.post,
            path: "/media/uploads",
            body: form.encode(),
            contentType: form.contentType
        )
    }

    public static func uploadIncompleteVoice(file: Data, filename: String = "reason.m4a") -> Endpoint<IncompleteVoiceDTO> {
        let form = MultipartForm(
            files: [("file", filename, "audio/mp4", file)]
        )
        return Endpoint(
            method: HTTPMethod.post,
            path: "/incomplete-reasons/voices",
            body: form.encode(),
            contentType: form.contentType
        )
    }

    /// 主推：先 POST /media/uploads 拿到 mediaId，再以 application/json 提交。
    public static func createRecognition(_ body: RecognitionMeta) throws -> Endpoint<RecognitionAcceptedDTO> {
        Endpoint(
            method: HTTPMethod.post,
            path: "/recognitions",
            body: try JSONBody.encode(body),
            preferAsync: true,
            contentType: "application/json"
        )
    }

    /// 兼容：multipart/form-data，字段 meta 放同结构 JSON；区域未带 mediaId 时可附 crop1…crop5。
    public static func createRecognitionMultipart(metaJSON: Data, crops: [(name: String, filename: String, data: Data)] = []) -> Endpoint<RecognitionAcceptedDTO> {
        let form = MultipartForm(
            fields: [("meta", String(data: metaJSON, encoding: .utf8) ?? "{}")],
            files: crops.map { ($0.name, $0.filename, "image/jpeg", $0.data) }
        )
        return Endpoint(
            method: HTTPMethod.post,
            path: "/recognitions",
            body: form.encode(),
            preferAsync: true,
            contentType: form.contentType
        )
    }

    /// 旧调用点兼容：默认走 JSON 主推路径。
    public static func createRecognition(metaJSON: Data) throws -> Endpoint<RecognitionAcceptedDTO> {
        let meta = try JSONDecoder().decode(RecognitionMeta.self, from: metaJSON)
        return try createRecognition(meta)
    }

    /// 硬契约 3：播放必须先 POST /media/{id}/playback。
    public static func mediaPlayback(id: String) -> Endpoint<MediaPlaybackDTO> {
        Endpoint(method: HTTPMethod.post, path: "/media/\(id)/playback", body: Data("{}".utf8))
    }

    public static func mediaContent(id: String, ticket: String) -> Endpoint<EmptyData> {
        Endpoint(method: HTTPMethod.get, path: "/media/\(id)/content", query: ["ticket": ticket])
    }

    public static func job(id: String) -> Endpoint<JobDTO> {
        Endpoint(method: HTTPMethod.get, path: "/jobs/\(id)")
    }

    public static func health() -> Endpoint<HealthDTO> {
        Endpoint(method: HTTPMethod.get, path: "/health", requiresAuth: false)
    }
}
