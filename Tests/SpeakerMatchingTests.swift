import Foundation
import Testing
@testable import ConversationCoachCore

@Suite("SpeakerMatching")
struct SpeakerMatchingTests {
    @Test("Identical embeddings match as the enrolled user")
    func identicalEmbeddingsMatchUser() {
        let profile = VoiceEmbedding(values: [1, 0, 0])
        let speaker = SpeakerMatching.speaker(
            embedding: profile,
            profile: profile,
            duration: 1.2
        )
        #expect(speaker == .user)
        #expect(profile.cosineSimilarity(to: profile) == 1)
    }

    @Test("Orthogonal embeddings match as another speaker")
    func dissimilarEmbeddingsMatchOther() {
        let speaker = SpeakerMatching.speaker(
            embedding: VoiceEmbedding(values: [0, 1, 0]),
            profile: VoiceEmbedding(values: [1, 0, 0]),
            duration: 1.2
        )
        #expect(speaker == .other)
    }

    @Test("Short or mid-similarity speech stays unlabeled")
    func uncertainSpeechStaysUnknown() {
        let profile = VoiceEmbedding(values: [1, 0, 0])
        #expect(
            SpeakerMatching.speaker(
                embedding: profile,
                profile: profile,
                duration: 0.3
            ) == .unknown
        )

        let uncertain = VoiceEmbedding(values: [0.7, 0.7, 0])
        #expect(
            SpeakerMatching.speaker(
                embedding: uncertain,
                profile: profile,
                duration: 1.2
            ) == .unknown
        )
    }

    @Test("Mean embedding averages enrolled windows")
    func meanEmbedding() {
        let mean = VoiceEmbedding.mean([
            VoiceEmbedding(values: [1, 0]),
            VoiceEmbedding(values: [0, 1]),
        ])
        #expect(mean == VoiceEmbedding(values: [0.5, 0.5]))
    }
}
