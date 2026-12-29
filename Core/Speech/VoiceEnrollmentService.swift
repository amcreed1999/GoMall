import AVFoundation
import ConversationCoachCore
import Foundation

enum VoiceEnrollmentError: Error, LocalizedError, Sendable {
    case microphonePermissionDenied
    case captureFailed
    case tooShort
    case embeddingFailed

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone access is required to enroll your voice."
        case .captureFailed:
            return "Could not record enrollment audio."
        case .tooShort:
            return "Enrollment needs about 8 seconds of speech."
        case .embeddingFailed:
            return "Could not build a voice profile from that recording."
        }
    }
}

/// Records a short enrollment clip, stores only the embedding, then discards audio.
@MainActor
final class VoiceEnrollmentService {
    static let enrollmentSeconds: TimeInterval = 8

    private let audio: LiveAudioCaptureService
    private let store: VoiceProfileStore

    init(
        audio: LiveAudioCaptureService = LiveAudioCaptureService(),
        store: VoiceProfileStore = .shared
    ) {
        self.audio = audio
        self.store = store
    }

    func enroll() async throws {
        let collector = EnrollmentAudioSink()
        audio.sink = collector

        do {
            try await audio.start()
        } catch AudioCaptureError.microphonePermissionDenied {
            audio.sink = nil
            throw VoiceEnrollmentError.microphonePermissionDenied
        } catch {
            audio.sink = nil
            throw VoiceEnrollmentError.captureFailed
        }

        try await Task.sleep(for: .seconds(Self.enrollmentSeconds))
        audio.stop()
        audio.sink = nil

        let buffers = collector.snapshot()
        let duration = buffers.reduce(0.0) { partial, buffer in
            partial + (Double(buffer.frameLength) / max(buffer.format.sampleRate, 1))
        }
        guard duration >= Self.enrollmentSeconds * 0.75 else {
            throw VoiceEnrollmentError.tooShort
        }

        do {
            let embedding = try await AudioFeatureEmbedding.embedding(
                from: UncheckedPCMBuffers(buffers: buffers)
            )
            try store.save(embedding)
        } catch {
            throw VoiceEnrollmentError.embeddingFailed
        }
    }
}

private final class EnrollmentAudioSink: AudioBufferSink, @unchecked Sendable {
    private let lock = NSLock()
    private var buffers: [AVAudioPCMBuffer] = []

    func receiveAudioBuffer(_ buffer: Any, time: TimeInterval) {
        _ = time
        guard let pcm = buffer as? AVAudioPCMBuffer, let copy = PCMBufferCopy.clone(pcm) else { return }
        lock.withLock {
            buffers.append(copy)
        }
    }

    func snapshot() -> [AVAudioPCMBuffer] {
        lock.withLock { buffers }
    }
}
