import ConversationCoachCore
import SwiftUI

struct LiveSessionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let live = model.liveSession

        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                metricBlock(
                    title: "Elapsed",
                    value: formatDuration(live.elapsedSeconds),
                    accessibility: "Elapsed time \(formatDuration(live.elapsedSeconds))"
                )

                metricBlock(
                    title: "\(live.metrics.scopeLabel) pace",
                    value: live.metrics.currentWPM.map { "\(Int($0.rounded())) WPM" } ?? "Listening…",
                    accessibility: paceAccessibility(live.metrics)
                )

                metricBlock(
                    title: "Speaking turn",
                    value: formatDuration(live.metrics.currentTurnDuration),
                    accessibility: "Current speaking turn \(formatDuration(live.metrics.currentTurnDuration))"
                )

                Label(live.watchState.displayName, systemImage: watchSymbol(live.watchState))
                    .font(.body)
                    .accessibilityLabel("Watch connection")
                    .accessibilityValue(live.watchState.displayName)

                if live.metrics.isConversationWide {
                    Text("Pace and turn length are conversation-wide until a speaker is identified.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let error = live.lastErrorMessage {
                    Text(error)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .accessibilityLabel("Session error")
                        .accessibilityValue(error)
                }

                ScrollView {
                    Text(live.liveTranscript.isEmpty ? "Transcript will appear here." : live.liveTranscript)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel("Live transcript")
                        .accessibilityValue(live.liveTranscript.isEmpty ? "Empty" : live.liveTranscript)
                }

                Spacer(minLength: 0)

                HStack(spacing: 12) {
                    if live.session.status == .paused {
                        Button("Resume") {
                            Task { await live.resume() }
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityHint("Resumes listening")
                    } else {
                        Button("Pause") {
                            live.pause()
                        }
                        .buttonStyle(.bordered)
                        .accessibilityHint("Pauses listening")
                    }

                    Button("End", role: .destructive) {
                        Task { await model.endSession() }
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityHint("Ends the session and opens the report")
                }
                .controlSize(.large)
            }
            .padding()
            .navigationTitle("Live session")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func metricBlock(title: String, value: String, accessibility: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.largeTitle.monospacedDigit())
                .minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    private func paceAccessibility(_ metrics: SessionMetrics) -> String {
        if let wpm = metrics.currentWPM {
            return "\(metrics.scopeLabel) pace \(Int(wpm.rounded())) words per minute"
        }
        return "\(metrics.scopeLabel) pace not yet available"
    }

    private func watchSymbol(_ state: WatchConnectionState) -> String {
        switch state {
        case .reachable, .connected:
            return "applewatch"
        case .inactive, .unavailable:
            return "applewatch.slash"
        }
    }

    private func formatDuration(_ time: TimeInterval) -> String {
        let total = max(0, Int(time.rounded(.down)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
