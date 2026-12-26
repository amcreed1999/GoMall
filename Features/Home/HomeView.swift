import ConversationCoachCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("GoMall")
                        .font(.largeTitle.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)

                    Text("Conversation Coach listens on this iPhone and nudges you when pace or turn length runs high. Processing stays on device.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        Task { await model.startSession() }
                    } label: {
                        Text("Start session")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityHint("Starts a local conversation coaching session")
                }
                .padding(.vertical, 8)
            }

            Section("Average pace") {
                LabeledContent("Conversation-wide average") {
                    Text(paceText(model.averagePace))
                        .font(.title2.monospacedDigit())
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Conversation-wide average pace")
                .accessibilityValue(paceText(model.averagePace))

                Text("Unattributed speech is reported as conversation-wide, not as a personal score.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Recent sessions") {
                if model.recentSessions.isEmpty {
                    Text("No sessions yet")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("No recent sessions")
                } else {
                    ForEach(model.recentSessions) { session in
                        Button {
                            model.selectedSession = session
                        } label: {
                            SessionRow(session: session)
                        }
                    }
                }
            }
        }
        .navigationTitle("Home")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func paceText(_ wpm: Double) -> String {
        wpm > 0 ? "\(Int(wpm.rounded())) WPM" : "—"
    }
}

struct SessionRow: View {
    let session: CoachingSession

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.headline)
            Text("\(session.metrics.scopeLabel) · \(Int(session.metrics.averageWPM.rounded())) WPM · longest turn \(Int(session.metrics.longestTurnSeconds.rounded()))s")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Session on \(session.startedAt.formatted(date: .abbreviated, time: .shortened))")
        .accessibilityValue("\(session.metrics.scopeLabel), average \(Int(session.metrics.averageWPM.rounded())) words per minute")
    }
}
