import Foundation

/// Who produced a transcript segment.
///
/// SpeechAnalyzer does not attribute speakers. Live segments stay ``unknown``
/// until an enrolled voice profile matches the audio. Metrics derived from
/// unattributed speech are conversation-wide rather than personal.
public enum Speaker: String, Codable, Sendable, Equatable, CaseIterable {
    case user
    case other
    case unknown

    public var isAttributed: Bool {
        self != .unknown
    }

    public var displayName: String {
        switch self {
        case .user:
            return "You"
        case .other:
            return "Other speaker"
        case .unknown:
            return "Conversation"
        }
    }
}
