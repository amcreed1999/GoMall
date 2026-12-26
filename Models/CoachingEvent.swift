import Foundation

public enum CoachingEventType: String, Codable, Sendable, Equatable, CaseIterable {
    case paceViolation
    case durationViolation

    public var title: String {
        switch self {
        case .paceViolation:
            return "Pace"
        case .durationViolation:
            return "Turn length"
        }
    }

    public var defaultMessage: String {
        switch self {
        case .paceViolation:
            return "Speaking pace stayed above the configured limit."
        case .durationViolation:
            return "This speaking turn ran longer than the configured limit."
        }
    }
}

public struct CoachingEvent: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var type: CoachingEventType
    public var timestamp: TimeInterval
    public var message: String
    public var wordsPerMinute: Double?
    public var turnDurationSeconds: TimeInterval?
    public var deliveredToWatch: Bool
    public var expired: Bool

    public init(
        id: UUID = UUID(),
        type: CoachingEventType,
        timestamp: TimeInterval,
        message: String? = nil,
        wordsPerMinute: Double? = nil,
        turnDurationSeconds: TimeInterval? = nil,
        deliveredToWatch: Bool = false,
        expired: Bool = false
    ) {
        self.id = id
        self.type = type
        self.timestamp = timestamp
        self.message = message ?? type.defaultMessage
        self.wordsPerMinute = wordsPerMinute
        self.turnDurationSeconds = turnDurationSeconds
        self.deliveredToWatch = deliveredToWatch
        self.expired = expired
    }
}
