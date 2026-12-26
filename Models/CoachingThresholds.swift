import Foundation

/// Configurable coaching rules. Defaults match the MVP specification.
public struct CoachingThresholds: Codable, Sendable, Equatable {
    public var maxWordsPerMinute: Double
    public var maxSpeakingDurationSeconds: TimeInterval
    public var feedbackCooldownSeconds: TimeInterval
    public var paceWindowSeconds: TimeInterval
    public var paceViolationSeconds: TimeInterval
    public var silenceResetSeconds: TimeInterval
    public var minimumSpeechSecondsForPace: TimeInterval
    public var staleEventExpirySeconds: TimeInterval

    public init(
        maxWordsPerMinute: Double = 170,
        maxSpeakingDurationSeconds: TimeInterval = 60,
        feedbackCooldownSeconds: TimeInterval = 30,
        paceWindowSeconds: TimeInterval = 15,
        paceViolationSeconds: TimeInterval = 5,
        silenceResetSeconds: TimeInterval = 2,
        minimumSpeechSecondsForPace: TimeInterval = 3,
        staleEventExpirySeconds: TimeInterval = 2
    ) {
        self.maxWordsPerMinute = maxWordsPerMinute
        self.maxSpeakingDurationSeconds = maxSpeakingDurationSeconds
        self.feedbackCooldownSeconds = feedbackCooldownSeconds
        self.paceWindowSeconds = paceWindowSeconds
        self.paceViolationSeconds = paceViolationSeconds
        self.silenceResetSeconds = silenceResetSeconds
        self.minimumSpeechSecondsForPace = minimumSpeechSecondsForPace
        self.staleEventExpirySeconds = staleEventExpirySeconds
    }

    public static let `default` = CoachingThresholds()
}
