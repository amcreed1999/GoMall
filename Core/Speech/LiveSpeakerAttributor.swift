import AVFoundation
import ConversationCoachCore
import Foundation

/// Labels transcript updates by matching analyzer audio to the enrolled profile.
@MainActor
final class LiveSpeakerAttributor {
    private let speech: SpeechRecognizing
    private let store: VoiceProfileStore
    private var profile: VoiceEmbedding?
    private var labels: [UUID: Speaker] = [:]
    private var lastCheckedEnd: [UUID: TimeInterval] = [:]

    init(speech: SpeechRecognizing, store: VoiceProfileStore = .shared) {
        self.speech = speech
        self.store = store
    }

    var isEnabled: Bool { profile != nil }

    func reset() {
        labels = [:]
        lastCheckedEnd = [:]
        profile = store.load()
    }

    func cachedSpeaker(for id: UUID) -> Speaker {
        labels[id] ?? .unknown
    }

    func speaker(for update: TranscriptUpdate) async -> Speaker {
        guard let profile else { return .unknown }
        let id = update.segmentID
        let cached = labels[id] ?? .unknown

        if !update.isFinal {
            if cached != .unknown { return cached }
            if let checked = lastCheckedEnd[id], update.endTime - checked < 1 { return cached }
        }

        let duration = update.duration
        guard duration >= SpeakerMatching.minimumDuration else { return cached }

        // A few seconds of the latest audio is enough and bounds extraction cost.
        let start = max(update.startTime, update.endTime - 4)
        let sliceEnd = update.endTime
        let speech = speech
        let embedding = await Task.detached(priority: .utility) { () -> VoiceEmbedding? in
            guard let pcm = speech.recentPCM(from: start, to: sliceEnd) as? AVAudioPCMBuffer else { return nil }
            return try? await AudioFeatureEmbedding.embedding(from: [pcm])
        }.value
        guard !Task.isCancelled else { return cached }

        lastCheckedEnd[id] = update.endTime
        guard let embedding else { return cached }
        let speaker = SpeakerMatching.speaker(embedding: embedding, profile: profile, duration: duration)
        labels[id] = speaker
        return speaker
    }
}
