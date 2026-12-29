import ConversationCoachCore
import Foundation

public enum SpeechRecognitionError: Error, Sendable, Equatable {
    case unavailable
    case localeUnsupported
    case assetInstallationFailed
    case audioFormatUnavailable
    case notRunning
}

/// On-device speech recognition for a live session.
public protocol SpeechRecognizing: AnyObject, Sendable {
    var updates: AsyncStream<TranscriptUpdate> { get }
    func prepare() async throws
    func start() async throws
    func appendAudioBuffer(_ buffer: Any, time: TimeInterval) async
    func stop() async
    /// Analyzer-timeline PCM for speaker matching. `nil` when the slice is unavailable.
    func recentPCM(from start: TimeInterval, to end: TimeInterval) -> Any?
}
