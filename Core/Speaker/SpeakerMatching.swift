import Foundation

/// Thresholds for matching live speech against an enrolled voice profile.
///
/// `AudioFeaturePrint` is a general audio embedding, not a dedicated speaker
/// model, so uncertain scores stay unlabeled.
public enum SpeakerMatching: Sendable {
    public static let minimumDuration: TimeInterval = 0.7
    public static let userSimilarity: Float = 0.78
    public static let otherSimilarity: Float = 0.62

    public static func speaker(
        embedding: VoiceEmbedding?,
        profile: VoiceEmbedding,
        duration: TimeInterval
    ) -> Speaker {
        guard duration >= minimumDuration,
              let embedding,
              let similarity = embedding.cosineSimilarity(to: profile)
        else {
            return .unknown
        }

        if similarity >= userSimilarity {
            return .user
        }
        if similarity <= otherSimilarity {
            return .other
        }
        return .unknown
    }
}
