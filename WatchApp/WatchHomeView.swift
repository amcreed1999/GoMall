import SwiftUI

struct WatchHomeView: View {
    @Environment(WatchSessionModel.self) private var model

    var body: some View {
        VStack(spacing: 8) {
            Text("GoMall")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            Text(model.statusText)
                .font(.body)
                .multilineTextAlignment(.center)
                .accessibilityLabel("Watch status")
                .accessibilityValue(model.statusText)

            if let event = model.lastEvent {
                Text(event.message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .accessibilityLabel("Latest coaching cue")
                    .accessibilityValue(event.message)
            } else {
                Text("Haptics arrive here during a session.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
    }
}
