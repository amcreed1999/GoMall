import Foundation

public enum SessionStatus: String, Codable, Sendable, Equatable {
    case idle
    case running
    case paused
    case ended
}

/// A locally stored conversation coaching session.
public struct CoachingSession: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var startedAt: Date
    public var endedAt: Date?
    public var status: SessionStatus
    public var segments: [TranscriptSegment]
    public var events: [CoachingEvent]
    public var metrics: SessionMetrics
    public var thresholds: CoachingThresholds

    public init(
        id: UUID = UUID(),
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        status: SessionStatus = .idle,
        segments: [TranscriptSegment] = [],
        events: [CoachingEvent] = [],
        metrics: SessionMetrics = .empty,
        thresholds: CoachingThresholds = .default
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.status = status
        self.segments = segments
        self.events = events
        self.metrics = metrics
        self.thresholds = thresholds
    }

    public var transcriptText: String {
        segments
            .filter(\.isFinal)
            .map(\.text)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: " ")
    }

    public var durationSeconds: TimeInterval {
        if let endedAt {
            return endedAt.timeIntervalSince(startedAt)
        }
        return metrics.elapsedSeconds
    }
}
