import Foundation

public enum TranscriptExportFormat: String, Sendable, Equatable, CaseIterable {
    case plainText
    case markdown
}

/// Local transcript export, including the exact AI coaching prompt from the spec.
public enum TranscriptExporter: Sendable {
    public static let aiCoachingPrompt =
        "Analyse this conversation. Identify opportunities to communicate more concisely, listen more effectively, ask better questions and avoid unnecessary repetition. Provide specific examples and actionable feedback."

    public static func export(
        session: CoachingSession,
        format: TranscriptExportFormat
    ) -> String {
        switch format {
        case .plainText:
            return plainText(session: session)
        case .markdown:
            return markdown(session: session)
        }
    }

    public static func copyWithAICoachingPrompt(session: CoachingSession) -> String {
        """
        \(aiCoachingPrompt)

        \(plainText(session: session))
        """
    }

    public static func plainText(session: CoachingSession) -> String {
        var lines: [String] = [
            "GoMall session",
            "Started: \(isoString(session.startedAt))",
        ]

        if let endedAt = session.endedAt {
            lines.append("Ended: \(isoString(endedAt))")
        }

        lines.append(contentsOf: metricLines(session.metrics, markdown: false))
        lines.append("")
        lines.append("Transcript")
        lines.append(transcriptBody(session: session, markdown: false))

        if !session.events.isEmpty {
            lines.append("")
            lines.append("Feedback events")
            for event in session.events {
                lines.append("- \(formatTimestamp(event.timestamp)) \(event.type.title): \(event.message)")
            }
        }

        return lines.joined(separator: "\n")
    }

    public static func markdown(session: CoachingSession) -> String {
        var lines: [String] = [
            "# GoMall session",
            "",
            "- Started: \(isoString(session.startedAt))",
        ]

        if let endedAt = session.endedAt {
            lines.append("- Ended: \(isoString(endedAt))")
        }

        lines.append(contentsOf: metricLines(session.metrics, markdown: true))
        lines.append("")
        lines.append("## Transcript")
        lines.append("")
        lines.append(transcriptBody(session: session, markdown: true))

        if !session.events.isEmpty {
            lines.append("")
            lines.append("## Feedback events")
            lines.append("")
            for event in session.events {
                lines.append("- **\(formatTimestamp(event.timestamp)) \(event.type.title):** \(event.message)")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func metricLines(_ metrics: SessionMetrics, markdown: Bool) -> [String] {
        let scope = metrics.scopeLabel
        let average = String(format: "%.0f", metrics.averageWPM)
        let peak = String(format: "%.0f", metrics.peakWPM)
        let longest = String(format: "%.0f", metrics.longestTurnSeconds)

        if markdown {
            return [
                "- Scope: \(scope)",
                "- Average pace: \(average) WPM",
                "- Peak pace: \(peak) WPM",
                "- Longest speaking turn: \(longest)s",
            ]
        }

        return [
            "Scope: \(scope)",
            "Average pace: \(average) WPM",
            "Peak pace: \(peak) WPM",
            "Longest speaking turn: \(longest)s",
        ]
    }

    private static func transcriptBody(session: CoachingSession, markdown: Bool) -> String {
        let finals = session.segments.filter(\.isFinal)
        if finals.isEmpty {
            return session.transcriptText.isEmpty ? "(No transcript)" : session.transcriptText
        }

        return finals.map { segment in
            let stamp = formatTimestamp(segment.startTime)
            if markdown {
                return "- `\(stamp)` \(segment.speaker.displayName): \(segment.text)"
            }
            return "[\(stamp)] \(segment.speaker.displayName): \(segment.text)"
        }
        .joined(separator: "\n")
    }

    private static func formatTimestamp(_ time: TimeInterval) -> String {
        let total = max(0, Int(time.rounded(.down)))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    private static func isoString(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }
}
