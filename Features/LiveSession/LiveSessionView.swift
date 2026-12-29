import ConversationCoachCore
import SwiftUI

struct LiveSessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let live = model.liveSession
        let paused = live.session.status == .paused
        let listening = live.session.status == .running

        NavigationStack {
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                VStack(alignment: .leading, spacing: GoMallTheme.spaceL) {
                    listeningStage(listening: listening, paused: paused)

                    metricBlock(
                        title: "Elapsed",
                        value: formatDuration(live.elapsedSeconds),
                        accessibility: "Elapsed time \(formatDuration(live.elapsedSeconds))"
                    )

                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: GoMallTheme.spaceL) {
                            paceMetric(live)
                            turnMetric(live)
                        }
                        VStack(alignment: .leading, spacing: GoMallTheme.spaceM) {
                            paceMetric(live)
                            turnMetric(live)
                        }
                    }

                    Label(live.watchState.displayName, systemImage: watchSymbol(live.watchState))
                        .font(.body)
                        .foregroundStyle(GoMallTheme.inkMuted)
                        .accessibilityLabel("Watch connection")
                        .accessibilityValue(live.watchState.displayName)

                    if live.metrics.isConversationWide {
                        Text(
                            model.hasVoiceProfile
                                ? "Pace and turn length stay conversation-wide until your speech is identified."
                                : "Pace and turn length are conversation-wide until a speaker is identified. Enroll your voice in Settings."
                        )
                        .font(.footnote)
                        .goMallMuted()
                    }

                    if let error = live.lastErrorMessage {
                        Text(error)
                            .font(.callout)
                            .foregroundStyle(GoMallTheme.danger)
                            .accessibilityLabel("Session error")
                            .accessibilityValue(error)
                    }

                    transcriptWell(live.liveTranscript)

                    Spacer(minLength: 0)

                    HStack(spacing: 12) {
                        if paused {
                            GoMallPrimaryButton(
                                title: "Resume",
                                accessibilityHintText: "Resumes listening"
                            ) {
                                Task { await live.resume() }
                            }
                        } else {
                            GoMallSecondaryButton(
                                title: "Pause",
                                accessibilityHintText: "Pauses listening"
                            ) {
                                live.pause()
                            }
                        }

                        GoMallSecondaryButton(
                            title: "End",
                            role: .destructive,
                            accessibilityHintText: "Ends the session and opens the report"
                        ) {
                            Task { await model.endSession() }
                        }
                    }
                }
                .padding(GoMallTheme.spaceL)
            }
            .goMallScreen()
            .navigationTitle("Live session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(GoMallTheme.canvas, for: .navigationBar)
            .animation(GoMallMotion.settle(reduceMotion: reduceMotion), value: live.session.status)
            .animation(GoMallMotion.settle(reduceMotion: reduceMotion), value: live.displayWPM)
        }
    }

    private func listeningStage(listening: Bool, paused: Bool) -> some View {
        HStack(spacing: GoMallTheme.spaceM) {
            SpeechBubbleMark(listening: listening, paused: paused, size: 84)

            VStack(alignment: .leading, spacing: 4) {
                Text(paused ? "Paused" : "Listening with you")
                    .font(.title3.weight(.semibold))
                Text(
                    paused
                        ? "The room is quiet until you resume."
                        : "Stay with the conversation. A nudge comes only if pace or a turn runs long."
                )
                .font(.footnote)
                .goMallMuted()
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(paused ? "Session paused" : "Listening")
    }

    private func transcriptWell(_ transcript: String) -> some View {
        ScrollView {
            Text(transcript.isEmpty ? "Transcript will appear here." : transcript)
                .font(.body)
                .foregroundStyle(transcript.isEmpty ? GoMallTheme.inkMuted : GoMallTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("Live transcript")
                .accessibilityValue(transcript.isEmpty ? "Empty" : transcript)
        }
        .padding(GoMallTheme.spaceM)
        .background(GoMallTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(GoMallTheme.hairline, lineWidth: 1)
        }
    }

    private func metricBlock(
        title: String,
        value: String,
        accessibility: String,
        emphasis: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .goMallMuted()
            Text(value)
                .font(.largeTitle.monospacedDigit())
                .foregroundStyle(emphasis ? GoMallTheme.apricotDeep : GoMallTheme.ink)
                .minimumScaleFactor(0.6)
                .contentTransition(reduceMotion ? .opacity : .numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    private func paceMetric(_ live: LiveSessionController) -> some View {
        metricBlock(
            title: "\(live.metrics.scopeLabel) pace",
            value: live.displayWPM.map { "\(Int($0.rounded())) WPM" } ?? "Listening…",
            accessibility: paceAccessibility(live),
            emphasis: paceIsHigh(live)
        )
    }

    private func turnMetric(_ live: LiveSessionController) -> some View {
        metricBlock(
            title: "Speaking turn",
            value: formatDuration(live.metrics.currentTurnDuration),
            accessibility: "Current speaking turn \(formatDuration(live.metrics.currentTurnDuration))",
            emphasis: turnIsLong(live)
        )
    }

    private func paceIsHigh(_ live: LiveSessionController) -> Bool {
        guard let wpm = live.displayWPM else { return false }
        return wpm > live.settings.thresholds.maxWordsPerMinute
    }

    private func turnIsLong(_ live: LiveSessionController) -> Bool {
        live.metrics.currentTurnDuration > live.settings.thresholds.maxSpeakingDurationSeconds
    }

    private func paceAccessibility(_ live: LiveSessionController) -> String {
        if let wpm = live.displayWPM {
            return "\(live.metrics.scopeLabel) pace \(Int(wpm.rounded())) words per minute"
        }
        return "\(live.metrics.scopeLabel) pace not yet available"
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
