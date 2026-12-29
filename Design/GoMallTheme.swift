import SwiftUI

/// Brand colors, type, and spacing drawn from the GoMall app icon.
enum GoMallTheme {
    static let canvas = Color("Canvas")
    static let surface = Color("Surface")
    static let well = Color("Well")
    static let ink = Color("Ink")
    static let inkMuted = Color("InkMuted")
    static let apricot = Color("Apricot")
    static let apricotDeep = Color("ApricotDeep")
    static let hairline = Color("Hairline")
    static let danger = Color("Danger")
    static let onApricot = Color("OnApricot")

    static let spaceXS: CGFloat = 6
    static let spaceS: CGFloat = 10
    static let spaceM: CGFloat = 16
    static let spaceL: CGFloat = 24
    static let spaceXL: CGFloat = 32

    static let bubbleCorner: CGFloat = 28
}

extension View {
    /// Warm paper canvas that follows light and dark appearance.
    func goMallScreen() -> some View {
        self
            .fontDesign(.rounded)
            .foregroundStyle(GoMallTheme.ink)
            .tint(GoMallTheme.apricotDeep)
            .background(GoMallTheme.canvas.ignoresSafeArea())
    }

    func goMallMuted() -> some View {
        foregroundStyle(GoMallTheme.inkMuted)
    }
}
