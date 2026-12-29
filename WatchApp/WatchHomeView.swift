import SwiftUI

struct WatchHomeView: View {
    @Environment(WatchSessionModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 8) {
            SpeechBubbleMark(size: 44)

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
                    .padding(.horizontal, 6)
                    .padding(.vertical, 6)
                    .background(GoMallTheme.apricot.opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                    .accessibilityLabel("Latest coaching cue")
                    .accessibilityValue(event.message)
            } else {
                Text("Haptics arrive here during a session.")
                    .font(.footnote)
                    .foregroundStyle(GoMallTheme.inkMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .fontDesign(.rounded)
        .foregroundStyle(GoMallTheme.ink)
        .containerBackground(GoMallTheme.canvas, for: .navigation)
        .animation(GoMallMotion.arrive(reduceMotion: reduceMotion), value: model.lastEvent?.id)
    }
}
