import Foundation

/// On-device user preferences. Raw audio retention stays off unless enabled.
public struct AppSettings: Codable, Sendable, Equatable {
    public var thresholds: CoachingThresholds
    public var watchFeedbackEnabled: Bool
    public var transcriptRetentionEnabled: Bool
    public var rawAudioRetentionEnabled: Bool

    public init(
        thresholds: CoachingThresholds = .default,
        watchFeedbackEnabled: Bool = true,
        transcriptRetentionEnabled: Bool = true,
        rawAudioRetentionEnabled: Bool = false
    ) {
        self.thresholds = thresholds
        self.watchFeedbackEnabled = watchFeedbackEnabled
        self.transcriptRetentionEnabled = transcriptRetentionEnabled
        self.rawAudioRetentionEnabled = rawAudioRetentionEnabled
    }

    public static let `default` = AppSettings()
}
