import Foundation
import Testing
@testable import ConversationCoachCore

@Suite("CoachingEngine")
struct CoachingEngineTests {
    @Test("Pace violation fires only after 5 seconds above 170 WPM")
    func paceViolationAfterHold() {
        var engine = CoachingEngine()
        let fast = metrics(wpm: 190, turn: 8)

        #expect(engine.evaluate(metrics: fast, at: 0).isEmpty)
        #expect(engine.evaluate(metrics: fast, at: 4.9).isEmpty)

        let events = engine.evaluate(metrics: fast, at: 5)
        #expect(events.count == 1)
        #expect(events.first?.type == .paceViolation)
    }

    @Test("Pace hold resets when WPM drops back to the threshold")
    func paceHoldResetsWhenPaceDrops() {
        var engine = CoachingEngine()
        #expect(engine.evaluate(metrics: metrics(wpm: 190, turn: 4), at: 0).isEmpty)
        #expect(engine.evaluate(metrics: metrics(wpm: 160, turn: 6), at: 3).isEmpty)
        #expect(engine.evaluate(metrics: metrics(wpm: 190, turn: 8), at: 4).isEmpty)
        #expect(engine.evaluate(metrics: metrics(wpm: 190, turn: 12), at: 8.9).isEmpty)

        let events = engine.evaluate(metrics: metrics(wpm: 190, turn: 13), at: 9)
        #expect(events.first?.type == .paceViolation)
    }

    @Test("Duration violation fires after 60 seconds of continuous speech")
    func durationViolationAfterSixtySeconds() {
        var engine = CoachingEngine()
        #expect(engine.evaluate(metrics: metrics(wpm: 140, turn: 59.9), at: 59.9).isEmpty)

        let events = engine.evaluate(metrics: metrics(wpm: 140, turn: 60), at: 60)
        #expect(events.count == 1)
        #expect(events.first?.type == .durationViolation)
    }

    @Test("Cooldown suppresses additional feedback for 30 seconds")
    func cooldownSuppression() {
        var engine = CoachingEngine()
        let fast = metrics(wpm: 200, turn: 10)

        _ = engine.evaluate(metrics: fast, at: 0)
        let first = engine.evaluate(metrics: fast, at: 5)
        #expect(first.count == 1)

        let duringCooldown = engine.evaluate(metrics: metrics(wpm: 200, turn: 60), at: 20)
        #expect(duringCooldown.isEmpty)
        #expect(engine.isInCooldown(at: 20))

        let afterCooldown = engine.evaluate(metrics: metrics(wpm: 140, turn: 61), at: 35)
        #expect(afterCooldown.count == 1)
        #expect(afterCooldown.first?.type == .durationViolation)
        #expect(engine.isInCooldown(at: 35))
    }

    @Test("Stale Watch events expire and are not delivered")
    func staleEventExpiry() {
        var engine = CoachingEngine()
        let fast = metrics(wpm: 200, turn: 10)
        _ = engine.evaluate(metrics: fast, at: 0)
        let created = engine.evaluate(metrics: fast, at: 5)
        #expect(created.count == 1)

        let fresh = engine.eventsReadyForWatchDelivery(at: 6.5)
        #expect(fresh.count == 1)

        var staleEngine = engine
        let expired = staleEngine.expireStaleEvents(at: 7.1)
        #expect(expired.count == 1)
        #expect(expired.first?.expired == true)
        #expect(staleEngine.eventsReadyForWatchDelivery(at: 7.1).isEmpty)
        #expect(staleEngine.allEvents.first?.expired == true)
    }

    @Test("Delivered events are not expired later")
    func deliveredEventsAreKept() {
        var engine = CoachingEngine()
        let fast = metrics(wpm: 200, turn: 10)
        _ = engine.evaluate(metrics: fast, at: 0)
        let created = engine.evaluate(metrics: fast, at: 5)
        let eventID = created[0].id

        engine.markDelivered(eventID)
        let expired = engine.expireStaleEvents(at: 20)
        #expect(expired.isEmpty)
        #expect(engine.allEvents.first?.deliveredToWatch == true)
        #expect(engine.allEvents.first?.expired == false)
    }

    @Test("Custom thresholds change pace and duration rules")
    func customThresholds() {
        var thresholds = CoachingThresholds.default
        thresholds.maxWordsPerMinute = 150
        thresholds.paceViolationSeconds = 2
        thresholds.maxSpeakingDurationSeconds = 20
        var engine = CoachingEngine(thresholds: thresholds)

        #expect(engine.evaluate(metrics: metrics(wpm: 155, turn: 3), at: 0).isEmpty)
        let pace = engine.evaluate(metrics: metrics(wpm: 155, turn: 5), at: 2)
        #expect(pace.first?.type == .paceViolation)

        var durationEngine = CoachingEngine(thresholds: thresholds)
        let duration = durationEngine.evaluate(metrics: metrics(wpm: 120, turn: 20), at: 20)
        #expect(duration.first?.type == .durationViolation)
    }
}

private func metrics(wpm: Double?, turn: TimeInterval) -> SessionMetrics {
    SessionMetrics(
        currentWPM: wpm,
        averageWPM: wpm ?? 0,
        peakWPM: wpm ?? 0,
        currentTurnDuration: turn,
        longestTurnSeconds: turn,
        totalSpeakingSeconds: turn,
        totalWords: 20,
        elapsedSeconds: turn,
        isConversationWide: true,
        isSpeaking: turn > 0
    )
}
