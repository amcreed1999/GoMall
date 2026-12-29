import ConversationCoachCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        Form {
            Section("Pace") {
                Stepper(
                    value: $model.settings.thresholds.maxWordsPerMinute,
                    in: 100...240,
                    step: 5
                ) {
                    LabeledContent("Maximum pace", value: "\(Int(model.settings.thresholds.maxWordsPerMinute)) WPM")
                }
                .accessibilityLabel("Maximum words per minute")
                .accessibilityValue("\(Int(model.settings.thresholds.maxWordsPerMinute))")
                .listRowBackground(GoMallTheme.surface)

                Stepper(
                    value: $model.settings.thresholds.paceViolationSeconds,
                    in: 2...15,
                    step: 1
                ) {
                    LabeledContent(
                        "Pace hold",
                        value: "\(Int(model.settings.thresholds.paceViolationSeconds))s"
                    )
                }
                .listRowBackground(GoMallTheme.surface)
            }

            Section("Turns") {
                Stepper(
                    value: $model.settings.thresholds.maxSpeakingDurationSeconds,
                    in: 15...180,
                    step: 5
                ) {
                    LabeledContent(
                        "Maximum turn",
                        value: "\(Int(model.settings.thresholds.maxSpeakingDurationSeconds))s"
                    )
                }
                .listRowBackground(GoMallTheme.surface)

                Stepper(
                    value: $model.settings.thresholds.silenceResetSeconds,
                    in: 1...5,
                    step: 0.5
                ) {
                    LabeledContent(
                        "Silence reset",
                        value: String(format: "%.1fs", model.settings.thresholds.silenceResetSeconds)
                    )
                }
                .listRowBackground(GoMallTheme.surface)
            }

            Section("Feedback") {
                Stepper(
                    value: $model.settings.thresholds.feedbackCooldownSeconds,
                    in: 10...120,
                    step: 5
                ) {
                    LabeledContent(
                        "Cooldown",
                        value: "\(Int(model.settings.thresholds.feedbackCooldownSeconds))s"
                    )
                }
                .listRowBackground(GoMallTheme.surface)

                Toggle("Watch feedback", isOn: $model.settings.watchFeedbackEnabled)
                    .accessibilityHint("When the Watch is unreachable, the iPhone plays a fallback haptic")
                    .listRowBackground(GoMallTheme.surface)
            }

            Section("Retention") {
                Toggle("Keep transcripts", isOn: $model.settings.transcriptRetentionEnabled)
                    .listRowBackground(GoMallTheme.surface)
                Toggle("Keep raw audio", isOn: $model.settings.rawAudioRetentionEnabled)
                    .listRowBackground(GoMallTheme.surface)
                Text("Raw audio retention is off by default. This MVP does not write microphone audio to disk.")
                    .font(.footnote)
                    .foregroundStyle(GoMallTheme.inkMuted)
                    .listRowBackground(GoMallTheme.surface)
            }
        }
        .fontDesign(.rounded)
        .scrollContentBackground(.hidden)
        .background(GoMallTheme.canvas.ignoresSafeArea())
        .tint(GoMallTheme.apricotDeep)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(GoMallTheme.canvas, for: .navigationBar)
        .onChange(of: model.settings) {
            Task { await model.saveSettings() }
        }
    }
}
