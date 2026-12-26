import ConversationCoachCore
import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.sessions.isEmpty {
                ContentUnavailableView(
                    "No sessions",
                    systemImage: "text.bubble",
                    description: Text("Start a session from Home to build a local history.")
                )
            } else {
                ForEach(model.sessions) { session in
                    Button {
                        model.selectedSession = session
                    } label: {
                        SessionRow(session: session)
                    }
                }
            }
        }
        .navigationTitle("History")
    }
}
