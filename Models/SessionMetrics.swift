import Foundation

/// Snapshot of speaking metrics for a session.
///
/// When ``isConversationWide`` is true, pace and turn figures describe the
/// conversation as a whole rather than a single speaker.
public struct SessionMetrics: Codable, Sendable, Equatable {
    public var currentWPM: Double?
    public var averageWPM: Double
    public var peakWPM: Double
    public var currentTurnDuration: TimeInterval
    public var longestTurnSeconds: TimeInterval
    public var totalSpeakingSeconds: TimeInterval
    public var totalWords: Int
    public var elapsedSeconds: TimeInterval
    public var isConversationWide: Bool
    public var isSpeaking: Bool

    public init(
        currentWPM: Double? = nil,
        averageWPM: Double = 0,
        peakWPM: Double = 0,
        currentTurnDuration: TimeInterval = 0,
        longestTurnSeconds: TimeInterval = 0,
        totalSpeakingSeconds: TimeInterval = 0,
        totalWords: Int = 0,
        elapsedSeconds: TimeInterval = 0,
        isConversationWide: Bool = true,
        isSpeaking: Bool = false
    ) {
        self.currentWPM = currentWPM
        self.averageWPM = averageWPM
        self.peakWPM = peakWPM
        self.currentTurnDuration = currentTurnDuration
        self.longestTurnSeconds = longestTurnSeconds
        self.totalSpeakingSeconds = totalSpeakingSeconds
        self.totalWords = totalWords
        self.elapsedSeconds = elapsedSeconds
        self.isConversationWide = isConversationWide
        self.isSpeaking = isSpeaking
    }

    public static let empty = SessionMetrics()

    /// User-facing label for the metric scope.
    public var scopeLabel: String {
        isConversationWide ? "Conversation-wide" : "You"
    }
}
