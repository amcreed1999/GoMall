import Foundation

/// Turns live metrics into coaching events with cooldown and stale-event expiry.
public struct CoachingEngine: Sendable, Equatable {
    public var thresholds: CoachingThresholds

    private var paceAboveSince: TimeInterval?
    private var lastFeedbackAt: TimeInterval?
    private var durationViolationArmed: Bool
    private var pendingEvents: [CoachingEvent]
    private var emittedEvents: [CoachingEvent]

    public init(thresholds: CoachingThresholds = .default) {
        self.thresholds = thresholds
        self.paceAboveSince = nil
        self.lastFeedbackAt = nil
        self.durationViolationArmed = true
        self.pendingEvents = []
        self.emittedEvents = []
    }

    public mutating func reset(thresholds: CoachingThresholds? = nil) {
        if let thresholds {
            self.thresholds = thresholds
        }
        paceAboveSince = nil
        lastFeedbackAt = nil
        durationViolationArmed = true
        pendingEvents = []
        emittedEvents = []
    }

    public var allEvents: [CoachingEvent] {
        emittedEvents
    }

    public var undeliveredEvents: [CoachingEvent] {
        pendingEvents.filter { !$0.expired && !$0.deliveredToWatch }
    }

    /// Evaluate the latest metrics snapshot and return newly created events.
    @discardableResult
    public mutating func evaluate(metrics: SessionMetrics, at time: TimeInterval) -> [CoachingEvent] {
        updatePaceHold(metrics: metrics, at: time)
        rearmDurationIfTurnReset(metrics: metrics)

        var created: [CoachingEvent] = []

        if durationViolationDue(metrics: metrics), canEmit(at: time) {
            let event = CoachingEvent(
                type: .durationViolation,
                timestamp: time,
                wordsPerMinute: metrics.currentWPM,
                turnDurationSeconds: metrics.currentTurnDuration
            )
            created.append(event)
            durationViolationArmed = false
            lastFeedbackAt = time
        } else if paceViolationDue(at: time), canEmit(at: time) {
            let event = CoachingEvent(
                type: .paceViolation,
                timestamp: time,
                wordsPerMinute: metrics.currentWPM,
                turnDurationSeconds: metrics.currentTurnDuration
            )
            created.append(event)
            paceAboveSince = time
            lastFeedbackAt = time
        }

        if !created.isEmpty {
            pendingEvents.append(contentsOf: created)
            emittedEvents.append(contentsOf: created)
        }

        return created
    }

    /// Drop Watch deliveries that waited longer than the expiry window.
    @discardableResult
    public mutating func expireStaleEvents(at time: TimeInterval) -> [CoachingEvent] {
        let maxAge = thresholds.staleEventExpirySeconds
        var expired: [CoachingEvent] = []

        pendingEvents = pendingEvents.map { event in
            var updated = event
            if !updated.deliveredToWatch && !updated.expired && (time - updated.timestamp) > maxAge {
                updated.expired = true
                expired.append(updated)
            }
            return updated
        }

        emittedEvents = emittedEvents.map { event in
            var updated = event
            if let match = expired.first(where: { $0.id == event.id }) {
                updated = match
            }
            return updated
        }

        pendingEvents.removeAll { $0.expired || $0.deliveredToWatch }
        return expired
    }

    /// Events that are still fresh enough to send to the Watch.
    public mutating func eventsReadyForWatchDelivery(at time: TimeInterval) -> [CoachingEvent] {
        expireStaleEvents(at: time)
        return pendingEvents.filter { event in
            !event.expired && !event.deliveredToWatch && (time - event.timestamp) <= thresholds.staleEventExpirySeconds
        }
    }

    public mutating func markDelivered(_ eventID: UUID) {
        pendingEvents.removeAll { $0.id == eventID }
        emittedEvents = emittedEvents.map { event in
            var updated = event
            if updated.id == eventID {
                updated.deliveredToWatch = true
            }
            return updated
        }
    }

    public func isInCooldown(at time: TimeInterval) -> Bool {
        guard let lastFeedbackAt else { return false }
        return (time - lastFeedbackAt) < thresholds.feedbackCooldownSeconds
    }

    // MARK: - Rules

    private mutating func updatePaceHold(metrics: SessionMetrics, at time: TimeInterval) {
        guard let wpm = metrics.currentWPM else {
            paceAboveSince = nil
            return
        }

        if wpm > thresholds.maxWordsPerMinute {
            if paceAboveSince == nil {
                paceAboveSince = time
            }
        } else {
            paceAboveSince = nil
        }
    }

    private func paceViolationDue(at time: TimeInterval) -> Bool {
        guard let paceAboveSince else { return false }
        return (time - paceAboveSince) >= thresholds.paceViolationSeconds
    }

    private func durationViolationDue(metrics: SessionMetrics) -> Bool {
        durationViolationArmed && metrics.currentTurnDuration >= thresholds.maxSpeakingDurationSeconds
    }

    private mutating func rearmDurationIfTurnReset(metrics: SessionMetrics) {
        if metrics.currentTurnDuration < thresholds.maxSpeakingDurationSeconds {
            durationViolationArmed = true
        }
    }

    private func canEmit(at time: TimeInterval) -> Bool {
        !isInCooldown(at: time)
    }
}
