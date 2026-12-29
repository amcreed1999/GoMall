import SwiftUI

@main
struct ConversationCoachWatchApp: App {
    @State private var model = WatchSessionModel()

    var body: some Scene {
        WindowGroup {
            WatchHomeView()
                .environment(model)
                .tint(GoMallTheme.apricot)
        }
    }
}
