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

    /// WatchConnectivity dictionary for this event. Built on the calling thread;
    /// only `Sendable` values are stored so the receiver can parse without racing.
    public var watchConnectivityPayload: [String: Any] {
        [
            "id": id.uuidString,
            "type": type.rawValue,
            "timestamp": timestamp,
            "message": message,
        ]
    }

    /// Parses a WatchConnectivity payload into a `Sendable` coaching event.
    /// Call this on the `nonisolated` delegate thread before hopping to an actor.
    public static func fromWatchConnectivityPayload(_ message: [String: Any]) -> CoachingEvent? {
        guard
            let idString = message["id"] as? String,
            let id = UUID(uuidString: idString),
            let typeRaw = message["type"] as? String,
            let type = CoachingEventType(rawValue: typeRaw),
            let timestamp = message["timestamp"] as? TimeInterval
        else {
            return nil
        }

        return CoachingEvent(
            id: id,
            type: type,
            timestamp: timestamp,
            message: message["message"] as? String
        )
    }
}
