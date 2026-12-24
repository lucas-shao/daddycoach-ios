import Domain
import Algorithms
import Wire
import XCTest

final class PolicyTests: XCTestCase {
    func testTranscriptHiddenWhenMissingNullEmptyOrWhitespace() {
        XCTAssertFalse(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: true, transcript: nil))
        XCTAssertFalse(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: true, transcript: ""))
        XCTAssertFalse(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: true, transcript: "  \n\t"))
        XCTAssertFalse(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: false, transcript: "爸爸说加油"))
        XCTAssertFalse(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: nil, transcript: "爸爸说加油"))
        XCTAssertTrue(TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: true, transcript: "  加油  "))
    }

    func testIncompleteSuccessFallback() {
        XCTAssertEqual(ProductCopy.resolvedSuccessMessage(nil), ProductCopy.incompleteReasonSuccess)
        XCTAssertEqual(ProductCopy.resolvedSuccessMessage("  "), ProductCopy.incompleteReasonSuccess)
        XCTAssertEqual(ProductCopy.resolvedSuccessMessage("服务器文案"), "服务器文案")
        XCTAssertEqual(ProductCopy.incompleteReasonSuccess, "谢谢你告诉爸爸，今天辛苦啦，先休息一下吧")
    }

    func testAIDegradedOnlyByStatus() {
        XCTAssertTrue(AIDegradation.isDegraded(status: "degraded"))
        XCTAssertFalse(AIDegradation.isDegraded(status: "ok"))
        XCTAssertFalse(AIDegradation.isDegraded(status: nil))
        let dto = AIStatusDTO(status: "degraded", reason: "AI_TIMEOUT", retryable: true)
        XCTAssertTrue(dto.isDegraded)
    }

    func testMathSwitchConfirmFromStepTwo() {
        XCTAssertFalse(MathSwitchPolicy.requiresConfirm(status: "IN_PROGRESS", stage: "think", hasAnswered: false))
        XCTAssertTrue(MathSwitchPolicy.requiresConfirm(status: "IN_PROGRESS", stage: "try", hasAnswered: true))
        XCTAssertTrue(MathSwitchPolicy.requiresConfirm(status: "IN_PROGRESS", stage: "explain", hasAnswered: true))
        XCTAssertFalse(MathSwitchPolicy.requiresConfirm(status: "COMPLETED", stage: "try", hasAnswered: true))
    }

    func testVoiceAskTurnDoesNotCarryAudio() throws {
        let request = MathTurnRequest.voiceAsk(version: 2, confirmedText: "可以先算总数吗")
        XCTAssertEqual(request.action, "ask")
        XCTAssertEqual(request.source, "voice_on_device")
        XCTAssertEqual(request.text, "可以先算总数吗")
        XCTAssertNil(request.optionId)
        let data = try JSONBody.encode(request)
        let json = String(data: data, encoding: .utf8) ?? ""
        XCTAssertFalse(json.contains("audio"))
        XCTAssertTrue(json.contains("voice_on_device"))
    }

    func testHomeEntriesHaveDestinations() {
        XCTAssertEqual(HomeEntry.allCases.count, 14)
        for entry in HomeEntry.allCases {
            _ = entry.destination
        }
        XCTAssertEqual(HomeEntry.growthBottom.destination, .growthCalendar)
        XCTAssertEqual(HomeEntry.mathBottom.destination, .mathEntry)
        XCTAssertEqual(HomeEntry.englishBottom.destination, .englishEntry)
    }
}
