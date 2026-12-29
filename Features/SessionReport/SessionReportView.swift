import ConversationCoachCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct SessionReportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: CoachingSession
    @State private var copiedMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GoMallTheme.spaceXL) {
                header
                metricsBlock
                if session.metrics.isConversationWide {
                    Text(
                        "These figures describe the conversation as a whole because speech was not attributed to a single speaker."
                    )
                        .font(.footnote)
                        .goMallMuted()
                } else {
                    Text("These figures describe your speech. Other speakers are labeled in the transcript.")
                        .font(.footnote)
                        .goMallMuted()
                }
                eventsBlock
                transcriptBlock
                exportBlock
            }
            .padding(.horizontal, GoMallTheme.spaceL)
            .padding(.vertical, GoMallTheme.spaceM)
        }
        .goMallScreen()
        .navigationTitle("Session report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(GoMallTheme.canvas, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    private var header: some View {
        HStack(spacing: GoMallTheme.spaceM) {
            SpeechBubbleMark(size: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.title3.weight(.semibold))
                Text("A calm look back at this conversation.")
                    .font(.footnote)
                    .goMallMuted()
            }
        }
    }

    private var metricsBlock: some View {
        VStack(alignment: .leading, spacing: GoMallTheme.spaceS) {
            GoMallSectionLabel(title: "Metrics")
            metricRow("Scope", session.metrics.scopeLabel)
            GoMallHairline()
            metricRow("Average pace", wpm(session.metrics.averageWPM))
            GoMallHairline()
            metricRow("Peak pace", wpm(session.metrics.peakWPM))
            GoMallHairline()
            metricRow("Longest turn", "\(Int(session.metrics.longestTurnSeconds.rounded()))s")
        }
        .accessibilityElement(children: .contain)
    }

    private var eventsBlock: some View {
        VStack(alignment: .leading, spacing: GoMallTheme.spaceS) {
            GoMallSectionLabel(title: "Feedback events")
            if session.events.isEmpty {
                Text("No coaching events")
                    .font(.body)
                    .goMallMuted()
            } else {
                VStack(alignment: .leading, spacing: GoMallTheme.spaceM) {
                    ForEach(session.events) { event in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.type.title)
                                .font(.headline)
                            Text(event.message)
                                .font(.subheadline)
                            Text(formatDuration(event.timestamp))
                                .font(.caption)
                                .goMallMuted()
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private var transcriptBlock: some View {
        VStack(alignment: .leading, spacing: GoMallTheme.spaceS) {
            GoMallSectionLabel(title: "Transcript")
            Text(labeledTranscript)
                .font(.body)
                .textSelection(.enabled)
                .padding(GoMallTheme.spaceM)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(GoMallTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .accessibilityLabel("Session transcript")
        }
    }

    private var exportBlock: some View {
        VStack(alignment: .leading, spacing: GoMallTheme.spaceS) {
            GoMallSectionLabel(title: "Export")

            exportButton("Copy transcript") {
                copy(session.transcriptText, confirmation: "Transcript copied")
            }
            .accessibilityHint("Copies the transcript as plain text")

            exportButton("Copy Markdown") {
                copy(TranscriptExporter.export(session: session, format: .markdown), confirmation: "Markdown copied")
            }

            exportButton("Copy with AI coaching prompt") {
                copy(
                    TranscriptExporter.copyWithAICoachingPrompt(session: session),
                    confirmation: "Transcript and prompt copied"
                )
            }
            .accessibilityHint("Copies the AI coaching prompt followed by this transcript")

            ShareLink(
                item: TranscriptExporter.export(session: session, format: .plainText),
                subject: Text("GoMall transcript"),
                message: Text("Conversation transcript")
            ) {
                exportLabel("Share plain text")
            }
            .buttonStyle(GoMallPressStyle())

            ShareLink(
                item: TranscriptExporter.export(session: session, format: .markdown),
                subject: Text("GoMall transcript"),
                message: Text("Conversation transcript")
            ) {
                exportLabel("Share Markdown")
            }
            .buttonStyle(GoMallPressStyle())

            if let copiedMessage {
                Text(copiedMessage)
                    .font(.footnote)
                    .goMallMuted()
                    .transition(.opacity)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .animation(GoMallMotion.settle(reduceMotion: reduceMotion), value: copiedMessage)
    }

    private func metricRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.body)
            Spacer()
            Text(value)
                .font(.body.monospacedDigit())
                .foregroundStyle(GoMallTheme.inkMuted)
        }
        .padding(.vertical, 6)
    }

    private func exportButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            exportLabel(title)
        }
        .buttonStyle(GoMallPressStyle())
    }

    private func exportLabel(_ title: String) -> some View {
        Text(title)
            .font(.body.weight(.semibold))
            .foregroundStyle(GoMallTheme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
    }

    private func copy(_ text: String, confirmation: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #endif
        copiedMessage = confirmation
    }

    private func wpm(_ value: Double) -> String {
        "\(Int(value.rounded())) WPM"
    }

    private func formatDuration(_ time: TimeInterval) -> String {
        let total = max(0, Int(time.rounded(.down)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private var labeledTranscript: String {
        let finals = session.segments.filter(\.isFinal).filter {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if finals.isEmpty {
            return session.transcriptText.isEmpty ? "No transcript" : session.transcriptText
        }
        let attributed = finals.contains { $0.speaker.isAttributed }
        return finals.map { segment in
            attributed ? "\(segment.speaker.displayName): \(segment.text)" : segment.text
        }
        .joined(separator: "\n")
    }
}
