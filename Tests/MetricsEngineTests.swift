import Foundation
import Testing
@testable import ConversationCoachCore

@Suite("MetricsEngine")
struct MetricsEngineTests {
    @Test("Rolling WPM is words divided by speaking seconds times 60")
    func rollingWPMMath() {
        var engine = MetricsEngine()
        // 30 words over 10 seconds of speech → 180 WPM.
        engine.ingest(update(id: 1, words: 30, start: 0, end: 10))
        engine.advance(to: 10)

        let metrics = engine.snapshot()
        #expect(metrics.currentWPM != nil)
        #expect(abs((metrics.currentWPM ?? 0) - 180) < 0.001)
        #expect(abs(metrics.averageWPM - 180) < 0.001)
        #expect(metrics.totalWords == 30)
        #expect(abs(metrics.totalSpeakingSeconds - 10) < 0.001)
    }

    @Test("Pace is withheld until enough speech is present")
    func requiresSufficientSpeech() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 6, start: 0, end: 2))
        engine.advance(to: 2)

        #expect(engine.snapshot().currentWPM == nil)
    }

    @Test("Silence is excluded from the rolling WPM denominator")
    func silenceExclusion() {
        var engine = MetricsEngine()
        // 10s speech + 5s silence inside a 15s window. 30 words / 10s = 180 WPM,
        // not 30 / 15 * 60 = 120.
        engine.ingest(update(id: 1, words: 30, start: 0, end: 10))
        engine.advance(to: 15)

        let metrics = engine.snapshot()
        #expect(metrics.currentWPM != nil)
        #expect(abs((metrics.currentWPM ?? 0) - 180) < 0.001)
        #expect(abs(metrics.totalSpeakingSeconds - 10) < 0.001)
    }

    @Test("Provisional-to-final revisions replace word counts instead of adding them")
    func transcriptRevisionDeduplication() {
        var engine = MetricsEngine()
        let id = UUID()

        engine.ingest(
            TranscriptUpdate(
                segmentID: id,
                text: "one two three four five",
                startTime: 0,
                endTime: 4,
                isFinal: false
            )
        )
        #expect(engine.trackedWordCount == 5)

        engine.ingest(
            TranscriptUpdate(
                segmentID: id,
                text: "one two three four",
                startTime: 0,
                endTime: 4,
                isFinal: true
            )
        )

        #expect(engine.trackedWordCount == 4)
        engine.advance(to: 4)
        #expect(engine.snapshot().totalWords == 4)
        #expect(abs(engine.snapshot().averageWPM - 60) < 0.001)
    }

    @Test("A later revision can increase the word count without duplicating the segment")
    func revisionCanIncreaseWordCount() {
        var engine = MetricsEngine()
        let id = UUID()

        engine.ingest(
            TranscriptUpdate(
                segmentID: id,
                text: "hello there",
                startTime: 0,
                endTime: 3,
                isFinal: false
            )
        )
        engine.ingest(
            TranscriptUpdate(
                segmentID: id,
                text: "hello there friend",
                startTime: 0,
                endTime: 3,
                isFinal: true
            )
        )

        #expect(engine.trackedWordCount == 3)
    }

    @Test("A speaking turn resets after 2 seconds of silence")
    func turnTimerResetsAfterSilence() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 20, start: 0, end: 10))
        engine.advance(to: 10)
        #expect(abs(engine.snapshot().currentTurnDuration - 10) < 0.001)

        engine.advance(to: 11.5)
        #expect(abs(engine.snapshot().currentTurnDuration - 11.5) < 0.001)
        #expect(engine.snapshot().isSpeaking)

        engine.advance(to: 12)
        let afterReset = engine.snapshot()
        #expect(afterReset.currentTurnDuration == 0)
        #expect(afterReset.isSpeaking == false)
        #expect(abs(afterReset.longestTurnSeconds - 10) < 0.001)
    }

    @Test("Silence shorter than 2 seconds keeps the same speaking turn")
    func shortSilenceDoesNotResetTurn() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 10, start: 0, end: 5))
        engine.ingest(update(id: 2, words: 10, start: 6.5, end: 10))
        engine.advance(to: 10)

        let metrics = engine.snapshot()
        #expect(abs(metrics.currentTurnDuration - 10) < 0.001)
        #expect(abs(metrics.longestTurnSeconds - 10) < 0.001)
    }

    @Test("Peak WPM records the highest reported rolling pace")
    func peakWPM() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 15, start: 0, end: 10))
        engine.advance(to: 10)
        engine.ingest(update(id: 2, words: 40, start: 10, end: 20))
        engine.advance(to: 20)

        let metrics = engine.snapshot()
        #expect(metrics.peakWPM >= 180)
        #expect(metrics.peakWPM >= metrics.averageWPM)
    }

    @Test("Unattributed speech is labeled conversation-wide")
    func unattributedSpeechIsConversationWide() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 12, start: 0, end: 6, speaker: .unknown))
        engine.advance(to: 6)

        let metrics = engine.snapshot()
        #expect(metrics.isConversationWide)
        #expect(metrics.scopeLabel == "Conversation-wide")
    }

    @Test("Attributed user speech is not labeled conversation-wide")
    func attributedSpeechUsesSpeakerScope() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 12, start: 0, end: 6, speaker: .user))
        engine.advance(to: 6)

        let metrics = engine.snapshot()
        #expect(metrics.isConversationWide == false)
        #expect(metrics.scopeLabel == "You")
    }

    @Test("Other-speaker words are excluded once any speech is attributed")
    func otherSpeakerSpeechIsExcludedFromUserMetrics() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 30, start: 0, end: 10, speaker: .user))
        engine.ingest(update(id: 2, words: 30, start: 10, end: 20, speaker: .other))
        engine.advance(to: 20)

        let metrics = engine.snapshot()
        #expect(metrics.isConversationWide == false)
        #expect(metrics.totalWords == 30)
        #expect(abs(metrics.totalSpeakingSeconds - 10) < 0.001)
        #expect(abs(metrics.averageWPM - 180) < 0.001)
    }

    @Test("Other-speaker speech ends the user's turn even after a short gap")
    func otherSpeakerSpeechResetsUserTurn() {
        var engine = MetricsEngine()
        engine.ingest(update(id: 1, words: 20, start: 0, end: 8, speaker: .user))
        engine.ingest(update(id: 2, words: 6, start: 8.2, end: 9.4, speaker: .other))
        engine.advance(to: 9.4)

        let duringOther = engine.snapshot()
        #expect(duringOther.currentTurnDuration == 0)
        #expect(duringOther.isSpeaking == false)
        #expect(abs(duringOther.longestTurnSeconds - 8) < 0.001)

        engine.ingest(update(id: 3, words: 10, start: 9.6, end: 12, speaker: .user))
        engine.advance(to: 12)
        #expect(abs(engine.snapshot().currentTurnDuration - 2.4) < 0.001)
        #expect(abs(engine.snapshot().longestTurnSeconds - 8) < 0.001)
    }
}

private func update(
    id: Int,
    words: Int,
    start: TimeInterval,
    end: TimeInterval,
    speaker: Speaker = .unknown
) -> TranscriptUpdate {
    let text = (1...words).map { "w\($0)" }.joined(separator: " ")
    return TranscriptUpdate(
        segmentID: uuid(id),
        text: text,
        startTime: start,
        endTime: end,
        isFinal: true,
        speaker: speaker
    )
}

private func uuid(_ value: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", value))!
}
