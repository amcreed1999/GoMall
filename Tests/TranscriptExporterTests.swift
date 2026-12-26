import Foundation
import Testing
@testable import ConversationCoachCore

@Suite("TranscriptExporter")
struct TranscriptExporterTests {
    @Test("AI coaching prompt matches the specification exactly")
    func aiPromptText() {
        #expect(
            TranscriptExporter.aiCoachingPrompt
                == "Analyse this conversation. Identify opportunities to communicate more concisely, listen more effectively, ask better questions and avoid unnecessary repetition. Provide specific examples and actionable feedback."
        )
    }

    @Test("Copy with AI prompt prefixes the transcript")
    func copyWithPrompt() {
        let session = sampleSession()
        let payload = TranscriptExporter.copyWithAICoachingPrompt(session: session)
        #expect(payload.hasPrefix(TranscriptExporter.aiCoachingPrompt))
        #expect(payload.contains("Hello there"))
        #expect(payload.contains("Conversation-wide"))
    }

    @Test("Markdown export includes metrics and transcript")
    func markdownExport() {
        let markdown = TranscriptExporter.export(session: sampleSession(), format: .markdown)
        #expect(markdown.contains("# GoMall session"))
        #expect(markdown.contains("Average pace"))
        #expect(markdown.contains("Hello there"))
    }

    @Test("Default settings keep raw audio retention off")
    func rawAudioRetentionOffByDefault() {
        #expect(AppSettings.default.rawAudioRetentionEnabled == false)
        #expect(CoachingThresholds.default.maxWordsPerMinute == 170)
        #expect(CoachingThresholds.default.maxSpeakingDurationSeconds == 60)
        #expect(CoachingThresholds.default.feedbackCooldownSeconds == 30)
        #expect(CoachingThresholds.default.paceWindowSeconds == 15)
        #expect(CoachingThresholds.default.paceViolationSeconds == 5)
        #expect(CoachingThresholds.default.silenceResetSeconds == 2)
    }
}

private func sampleSession() -> CoachingSession {
    CoachingSession(
        startedAt: Date(timeIntervalSince1970: 0),
        endedAt: Date(timeIntervalSince1970: 30),
        status: .ended,
        segments: [
            TranscriptSegment(
                text: "Hello there",
                startTime: 0,
                endTime: 2,
                speaker: .unknown,
                isFinal: true
            ),
        ],
        events: [
            CoachingEvent(type: .paceViolation, timestamp: 12),
        ],
        metrics: SessionMetrics(
            averageWPM: 150,
            peakWPM: 180,
            longestTurnSeconds: 18,
            isConversationWide: true
        )
    )
}
