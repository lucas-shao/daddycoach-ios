import Domain
import Foundation

enum DomainBridge {
    static func shouldRenderTranscript(available: Bool?, transcript: String?) -> Bool {
        TranscriptPolicy.shouldRenderTranscript(transcriptAvailable: available, transcript: transcript)
    }

    static func normalizedTranscript(_ transcript: String?) -> String? {
        TranscriptPolicy.normalizedTranscript(transcript)
    }
}
