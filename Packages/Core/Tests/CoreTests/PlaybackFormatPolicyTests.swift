import Algorithms
import Foundation
import XCTest

final class PlaybackFormatPolicyTests: XCTestCase {
    func testWebMHeaderIsRejectedEvenWhenNamedM4A() {
        let webm = Data([0x1A, 0x45, 0xDF, 0xA3, 0x93, 0x42, 0x82, 0x88])
        XCTAssertTrue(PlaybackFormatPolicy.isWebM(webm))
        XCTAssertEqual(PlaybackFormatPolicy.sniff(webm), .webm)
        XCTAssertFalse(PlaybackFormatPolicy.isLikelyPlayableCache(webm))
        XCTAssertTrue(PlaybackFormatPolicy.shouldInvalidateCache(webm))
        XCTAssertEqual("play-01MAPT4AYSGR3RHCB6458ERMT6.m4a".hasSuffix(".m4a"), true)
    }

    func testM4AFtypHeaderIsAccepted() {
        var bytes: [UInt8] = [0x00, 0x00, 0x00, 0x18]
        bytes.append(contentsOf: Array("ftypM4A ".utf8))
        bytes.append(contentsOf: [0x00, 0x00, 0x00, 0x00])
        let m4a = Data(bytes)
        XCTAssertTrue(PlaybackFormatPolicy.isISOBMFF(m4a))
        XCTAssertEqual(PlaybackFormatPolicy.sniff(m4a), .isoBMFF)
        XCTAssertTrue(PlaybackFormatPolicy.isLikelyPlayableCache(m4a))
        XCTAssertFalse(PlaybackFormatPolicy.shouldInvalidateCache(m4a))
    }

    func testEmptyAndUnknownBytesAreInvalidCache() {
        XCTAssertTrue(PlaybackFormatPolicy.shouldInvalidateCache(Data()))
        XCTAssertTrue(PlaybackFormatPolicy.shouldInvalidateCache(Data("not-audio".utf8)))
        XCTAssertEqual(PlaybackFormatPolicy.sniff(Data([0x00, 0x01, 0x02])), .unknown)
    }

    func testAACADTSAndMP3ArePlayableCandidates() {
        let adts = Data([0xFF, 0xF1, 0x50, 0x80])
        XCTAssertEqual(PlaybackFormatPolicy.sniff(adts), .aacADTS)
        XCTAssertTrue(PlaybackFormatPolicy.isLikelyPlayableCache(adts))

        let id3 = Data([0x49, 0x44, 0x33, 0x03, 0x00])
        XCTAssertEqual(PlaybackFormatPolicy.sniff(id3), .mp3)
        XCTAssertTrue(PlaybackFormatPolicy.isLikelyPlayableCache(id3))
    }

    func testDecodeFailureOnCacheTriggersOneRedownload() {
        XCTAssertTrue(
            PlaybackFormatPolicy.shouldRedownloadAfterCacheMissOrFailure(
                usedCache: true,
                playbackSucceeded: false
            )
        )
        XCTAssertFalse(
            PlaybackFormatPolicy.shouldRedownloadAfterCacheMissOrFailure(
                usedCache: false,
                playbackSucceeded: false
            )
        )
        XCTAssertFalse(
            PlaybackFormatPolicy.shouldRedownloadAfterCacheMissOrFailure(
                usedCache: true,
                playbackSucceeded: true
            )
        )
    }
}
