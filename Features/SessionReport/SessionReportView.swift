import ConversationCoachCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct SessionReportView: View {
    @Environment(\.dismiss) private var dismiss
    let session: CoachingSession
    @State private var copiedMessage: String?

    var body: some View {
        List {
            Section("Metrics") {
                LabeledContent("Scope", value: session.metrics.scopeLabel)
                LabeledContent("Average pace", value: wpm(session.metrics.averageWPM))
                LabeledContent("Peak pace", value: wpm(session.metrics.peakWPM))
                LabeledContent("Longest turn", value: "\(Int(session.metrics.longestTurnSeconds.rounded()))s")
            }
            .accessibilityElement(children: .contain)

            if session.metrics.isConversationWide {
                Section {
                    Text("These figures describe the conversation as a whole because speech was not attributed to a single speaker.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Feedback events") {
                if session.events.isEmpty {
                    Text("No coaching events")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(session.events) { event in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.type.title)
                                .font(.headline)
                            Text(event.message)
                                .font(.subheadline)
                            Text(formatDuration(event.timestamp))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }

            Section("Transcript") {
                Text(session.transcriptText.isEmpty ? "No transcript" : session.transcriptText)
                    .font(.body)
                    .textSelection(.enabled)
                    .accessibilityLabel("Session transcript")
            }

            Section("Export") {
                Button("Copy transcript") {
                    copy(session.transcriptText, confirmation: "Transcript copied")
                }
                .accessibilityHint("Copies the transcript as plain text")

                Button("Copy Markdown") {
                    copy(TranscriptExporter.export(session: session, format: .markdown), confirmation: "Markdown copied")
                }

                Button("Copy with AI coaching prompt") {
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
                    Text("Share plain text")
                }

                ShareLink(
                    item: TranscriptExporter.export(session: session, format: .markdown),
                    subject: Text("GoMall transcript"),
                    message: Text("Conversation transcript")
                ) {
                    Text("Share Markdown")
                }

                if let copiedMessage {
                    Text(copiedMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
        }
        .navigationTitle("Session report")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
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
}
