import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        TabView {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("Home", systemImage: "house")
            }

            NavigationStack {
                HistoryView()
            }
            .tabItem {
                Label("History", systemImage: "clock")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape")
            }
        }
        .fontDesign(.rounded)
        .tint(GoMallTheme.apricotDeep)
        .toolbarBackground(GoMallTheme.canvas, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .task {
            await model.load()
        }
        .fullScreenCover(isPresented: $model.isShowingLiveSession) {
            LiveSessionView()
        }
        .sheet(item: $model.selectedSession) { session in
            NavigationStack {
                SessionReportView(session: session)
            }
        }
    }
}
