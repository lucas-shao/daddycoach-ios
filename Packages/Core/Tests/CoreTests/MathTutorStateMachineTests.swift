import Algorithms
import Domain
import Wire
import XCTest

final class MathTutorStateMachineTests: XCTestCase {
    func testStepIndexAndSwitchConfirmFromStepTwo() {
        XCTAssertEqual(MathTutorStateMachine.stepIndex(stage: "think"), 1)
        XCTAssertEqual(MathTutorStateMachine.stepIndex(stage: "try"), 2)
        var state = MathTutorState.empty
        state = MathTutorStateMachine.reduce(
            state: state,
            event: .sessionLoaded(
                sessionId: "s1",
                status: "IN_PROGRESS",
                stage: "think",
                version: 1,
                questionText: "题目",
                turnQuestion: "先看什么？",
                options: [MathTutorOption(id: "A", text: "总数")],
                allowedActions: ["answer", "ask"],
                hintLevel: 1,
                hasAnswered: false,
                aiStatus: "ok"
            )
        )
        XCTAssertEqual(state.phase, .tutoring)
        XCTAssertFalse(state.needsSwitchConfirm)
        state = MathTutorStateMachine.reduce(state: state, event: .requestSwitch)
        XCTAssertEqual(state.phase, .capturing)
        XCTAssertFalse(state.requiresSwitchConfirm)

        state.stage = "try"
        state.stepIndex = 2
        state.hasAnswered = true
        state.status = "IN_PROGRESS"
        state.phase = .tutoring
        state = MathTutorStateMachine.reduce(state: state, event: .requestSwitch)
        XCTAssertTrue(state.requiresSwitchConfirm)
        state = MathTutorStateMachine.reduce(state: state, event: .cancelSwitch)
        XCTAssertFalse(state.requiresSwitchConfirm)
        XCTAssertEqual(state.phase, .tutoring)
    }

    func testServer409RoutesToSameConfirmAndKeepsInProgress() {
        var state = MathTutorState.empty
        state.sessionId = "old"
        state.status = "IN_PROGRESS"
        state.stage = "try"
        state = MathTutorStateMachine.reduce(state: state, event: .serverRequiresSwitchConfirm)
        XCTAssertTrue(state.requiresSwitchConfirm)
        state = MathTutorStateMachine.reduce(state: state, event: .confirmSwitch)
        XCTAssertEqual(state.phase, .capturing)
        state = MathTutorStateMachine.reduce(state: state, event: .switchCompletedKeepingOldInProgress)
        XCTAssertFalse(state.requiresSwitchConfirm)
        XCTAssertEqual(state.status, "IN_PROGRESS")
    }

    func testDegradedNeverLeavesBlankPhase() {
        var state = MathTutorState.empty
        state = MathTutorStateMachine.reduce(
            state: state,
            event: .sessionLoaded(
                sessionId: "s2",
                status: "IN_PROGRESS",
                stage: "try",
                version: 2,
                questionText: "题目",
                turnQuestion: "下一步？",
                options: [],
                allowedActions: ["ask"],
                hintLevel: 1,
                hasAnswered: true,
                aiStatus: "degraded"
            )
        )
        XCTAssertEqual(state.phase, .degraded)
        XCTAssertEqual(state.degradedMessage, ProductCopy.aiBusy)
        XCTAssertTrue(state.isDegraded)
        state = MathTutorStateMachine.reduce(state: state, event: .retryFromDegraded)
        XCTAssertEqual(state.phase, .tutoring)
    }

    func testVoiceAskRequiresConfirmAndCarriesNoAudio() throws {
        var state = MathTutorState.empty
        state.version = 3
        state = MathTutorStateMachine.reduce(state: state, event: .voiceDraftReady("可以先算总数吗"))
        XCTAssertTrue(state.awaitingVoiceConfirm)
        XCTAssertNil(VoiceAskPolicy.confirmedTurn(version: 3, draft: "   "))
        state = MathTutorStateMachine.reduce(state: state, event: .confirmVoiceAsk)
        XCTAssertFalse(state.awaitingVoiceConfirm)
        let request = VoiceAskPolicy.confirmedTurn(version: 3, draft: state.draftText)
        XCTAssertEqual(request?.source, "voice_on_device")
        XCTAssertEqual(request?.action, "ask")
        let json = String(data: try JSONBody.encode(request!), encoding: .utf8) ?? ""
        XCTAssertFalse(VoiceAskPolicy.payloadContainsAudio(json))
    }

    func testVariantsAndPracticeFlow() {
        var state = MathTutorState.empty
        state = MathTutorStateMachine.reduce(
            state: state,
            event: .variantsLoaded(
                [MathTutorVariant(id: "v1", question: "变式", unit: "支", optional: false)],
                aiStatus: "ok"
            )
        )
        XCTAssertEqual(state.phase, .variants)
        state = MathTutorStateMachine.reduce(state: state, event: .openVariant("v1"))
        XCTAssertEqual(state.phase, .practicing)
        state = MathTutorStateMachine.reduce(state: state, event: .variantFeedback("这次你自己解决了！", aiStatus: "ok"))
        XCTAssertEqual(state.lastFeedback, "这次你自己解决了！")
        state = MathTutorStateMachine.reduce(state: state, event: .finish)
        XCTAssertEqual(state.phase, .done)
    }
}
