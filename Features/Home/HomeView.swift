import ConversationCoachCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GoMallTheme.spaceXL) {
                header
                startBlock
                paceNote
                recentSessions
            }
            .padding(.horizontal, GoMallTheme.spaceL)
            .padding(.top, GoMallTheme.spaceM)
            .padding(.bottom, GoMallTheme.spaceXL)
        }
        .goMallScreen()
        .navigationTitle("Home")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(GoMallTheme.canvas, for: .navigationBar)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: GoMallTheme.spaceM) {
            SpeechBubbleMark(size: 64)

            VStack(alignment: .leading, spacing: GoMallTheme.spaceXS) {
                Text("GoMall")
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)

                Text("A quiet companion for this conversation.")
                    .font(.subheadline)
                    .goMallMuted()
            }
        }
    }

    private var startBlock: some View {
        VStack(alignment: .leading, spacing: GoMallTheme.spaceM) {
            Text("Conversation Coach listens on this iPhone and nudges you when pace or turn length runs high. Processing stays on device.")
                .font(.body)
                .goMallMuted()
                .fixedSize(horizontal: false, vertical: true)

            GoMallPrimaryButton(
                title: "Start session",
                accessibilityHintText: "Starts a local conversation coaching session"
            ) {
                Task { await model.startSession() }
            }
        }
    }

    private var paceNote: some View {
        VStack(alignment: .leading, spacing: GoMallTheme.spaceS) {
            GoMallSectionLabel(title: "Average pace")

            HStack(alignment: .firstTextBaseline) {
                Text(model.hasVoiceProfile ? "Your average pace" : "Conversation-wide average")
                    .font(.body)
                Spacer(minLength: GoMallTheme.spaceS)
                Text(paceText(model.averagePace))
                    .font(.title2.monospacedDigit())
                    .contentTransition(reduceMotion ? .opacity : .numericText())
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(model.hasVoiceProfile ? "Your average pace" : "Conversation-wide average pace")
            .accessibilityValue(paceText(model.averagePace))

            Text(
                model.hasVoiceProfile
                    ? "After enrollment, pace and turns describe your speech. Other speakers stay labeled in the transcript."
                    : "Unattributed speech is reported as conversation-wide. Enroll your voice in Settings to coach your pace and turns."
            )
            .font(.footnote)
            .goMallMuted()
        }
        .animation(GoMallMotion.settle(reduceMotion: reduceMotion), value: model.averagePace)
    }

    private var recentSessions: some View {
        VStack(alignment: .leading, spacing: GoMallTheme.spaceS) {
            GoMallSectionLabel(title: "Recent sessions")

            if model.recentSessions.isEmpty {
                Text("No sessions yet")
                    .font(.body)
                    .goMallMuted()
                    .padding(.vertical, GoMallTheme.spaceS)
                    .accessibilityLabel("No recent sessions")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(model.recentSessions.enumerated()), id: \.element.id) { index, session in
                        Button {
                            model.selectedSession = session
                        } label: {
                            SessionRow(session: session)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(GoMallPressStyle())

                        if index < model.recentSessions.count - 1 {
                            GoMallHairline()
                        }
                    }
                }
            }
        }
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
                .foregroundStyle(GoMallTheme.ink)
            Text(
                "\(session.metrics.scopeLabel) · \(Int(session.metrics.averageWPM.rounded())) WPM · longest turn \(Int(session.metrics.longestTurnSeconds.rounded()))s"
            )
                .font(.subheadline)
                .foregroundStyle(GoMallTheme.inkMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Session on \(session.startedAt.formatted(date: .abbreviated, time: .shortened))")
        .accessibilityValue("\(session.metrics.scopeLabel), average \(Int(session.metrics.averageWPM.rounded())) words per minute")
    }
}
