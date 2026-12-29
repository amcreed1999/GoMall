import ConversationCoachCore
import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.sessions.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(model.sessions.enumerated()), id: \.element.id) { index, session in
                            Button {
                                model.selectedSession = session
                            } label: {
                                SessionRow(session: session)
                                    .padding(.vertical, 14)
                            }
                            .buttonStyle(GoMallPressStyle())

                            if index < model.sessions.count - 1 {
                                GoMallHairline()
                            }
                        }
                    }
                    .padding(.horizontal, GoMallTheme.spaceL)
                    .padding(.vertical, GoMallTheme.spaceM)
                }
            }
        }
        .goMallScreen()
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(GoMallTheme.canvas, for: .navigationBar)
    }

    private var emptyState: some View {
        VStack(spacing: GoMallTheme.spaceM) {
            SpeechBubbleMark(size: 88)
            Text("No sessions")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text("Start a session from Home to build a local history.")
                .font(.body)
                .goMallMuted()
                .multilineTextAlignment(.center)
        }
        .padding(GoMallTheme.spaceXL)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
