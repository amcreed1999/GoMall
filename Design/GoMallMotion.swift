import SwiftUI

/// Motion helpers that keep feedback when Reduce Motion is on.
enum GoMallMotion {
    /// Confident arrival without bounce.
    static func arrive(reduceMotion: Bool, duration: Double = 0.28) -> Animation {
        if reduceMotion {
            return .easeOut(duration: 0.16)
        }
        return .timingCurve(0.16, 1, 0.3, 1, duration: duration)
    }

    static func settle(reduceMotion: Bool, duration: Double = 0.2) -> Animation {
        if reduceMotion {
            return .easeOut(duration: 0.12)
        }
        return .timingCurve(0.16, 1, 0.3, 1, duration: duration)
    }

    static func press(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.1) : .timingCurve(0.16, 1, 0.3, 1, duration: 0.14)
    }
}

/// Soft press acknowledgment. Spatial scale is skipped when Reduce Motion is on.
struct GoMallPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.98 : 1))
            .animation(GoMallMotion.press(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
