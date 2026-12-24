import Algorithms
import XCTest

final class WordAlignerTests: XCTestCase {
    private let voiced = SignalSummary(durationSec: 3, voicedRatio: 0.8, peakToAverage: 3, noiseFloor: 0.1, decoded: true)

    func testTokenizerKeepsContractionsAndRepeats() {
        XCTAssertEqual(Tokenizer.tokenize("I usually get up at seven."), ["i", "usually", "get", "up", "at", "seven"])
        XCTAssertEqual(Tokenizer.tokenize("I'm I'm"), ["i'm", "i'm"])
        XCTAssertEqual(Tokenizer.tokenize("I’m"), ["i'm"])
    }

    func testMatchSubstituteDeleteInsert() {
        let aligner = WordAligner(calibrated: true)
        let samples = [
            WordSample(text: "I", start: 0, duration: 0.2, confidence: 0.9),
            WordSample(text: "usual", start: 0.2, duration: 0.3, confidence: 0.8),
            WordSample(text: "get", start: 0.5, duration: 0.2, confidence: 0.9),
            WordSample(text: "up", start: 0.7, duration: 0.2, confidence: 0.9),
            WordSample(text: "seven", start: 0.9, duration: 0.2, confidence: 0.9)
        ]
        let result = aligner.align(target: "I usually get up at seven", samples: samples, signal: voiced)
        XCTAssertEqual(result.validity, .valid)
        XCTAssertEqual(result.targetCount, 6)
        XCTAssertEqual(result.matchedCount, 4)
        XCTAssertEqual(result.accuracy, 67)
        XCTAssertTrue(result.wordConfidencesTrusted)
        XCTAssertTrue(result.pairs.contains(where: { $0.target == "usually" && $0.recognized == "usual" && $0.match == false }))
        XCTAssertTrue(result.pairs.contains(where: { $0.target == "at" && $0.recognized == nil }))
    }

    func testFiveOfSixRoundsTo83WhenTrusted() {
        let aligner = WordAligner(calibrated: true)
        let words = ["I", "usually", "get", "up", "at", "seven"]
        var samples: [WordSample] = []
        for (index, word) in words.enumerated() {
            let spoken = index == 1 ? "usual" : word
            samples.append(WordSample(text: spoken, start: Double(index) * 0.2, duration: 0.2, confidence: 0.91))
        }
        let result = aligner.align(target: "I usually get up at seven", samples: samples, signal: voiced)
        XCTAssertEqual(result.matchedCount, 5)
        XCTAssertEqual(result.accuracy, 83)
    }

    func testUncalibratedHidesScore() {
        let aligner = WordAligner(calibrated: false)
        let samples = [WordSample(text: "hello", start: 0, duration: 0.4, confidence: 0.9)]
        let result = aligner.align(target: "hello", samples: samples, signal: voiced)
        XCTAssertEqual(result.validity, .valid)
        XCTAssertNil(result.accuracy)
        XCTAssertFalse(result.wordConfidencesTrusted)
    }

    func testMissingConfidenceHidesScoreEvenIfCalibrated() {
        let aligner = WordAligner(calibrated: true)
        let samples = [WordSample(text: "hello", start: 0, duration: 0.4, confidence: nil)]
        let result = aligner.align(target: "hello", samples: samples, signal: voiced)
        XCTAssertNil(result.accuracy)
        XCTAssertFalse(result.wordConfidencesTrusted)
    }

    func testSilentTooShortAndEmptyTarget() {
        let aligner = WordAligner(calibrated: true)
        let silent = SignalSummary(durationSec: 2, voicedRatio: 0.01, peakToAverage: 3, noiseFloor: 0.1, decoded: true)
        XCTAssertEqual(aligner.align(target: "hello", samples: [], signal: silent).validity, .silent)

        let short = SignalSummary(durationSec: 0.2, voicedRatio: 0.9, peakToAverage: 3, noiseFloor: 0.1, decoded: true)
        XCTAssertEqual(aligner.align(target: "hello", samples: [], signal: short).validity, .tooShort)

        XCTAssertEqual(aligner.align(target: "   ", samples: [], signal: voiced).validity, .mismatch)
    }

    func testMultiWordSegmentDoesNotCopyConfidence() {
        let aligner = WordAligner(calibrated: true)
        let samples = [WordSample(text: "get up", start: 0, duration: 0.5, confidence: 0.99)]
        let result = aligner.align(target: "get up", samples: samples, signal: voiced)
        XCTAssertEqual(result.matchedCount, 2)
        XCTAssertNil(result.accuracy)
        XCTAssertTrue(result.pairs.allSatisfy { $0.confidence == nil })
    }
}
