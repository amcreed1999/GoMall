import SwiftUI

struct GoMallPrimaryButton: View {
    let title: String
    var fillsWidth: Bool = true
    var accessibilityHintText: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(GoMallTheme.onApricot)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .padding(.horizontal, GoMallTheme.spaceL)
                .padding(.vertical, 14)
                .background(GoMallTheme.apricot, in: Capsule())
        }
        .buttonStyle(GoMallPressStyle())
        .frame(minHeight: 44)
        .modifier(OptionalAccessibilityHint(text: accessibilityHintText))
    }
}

struct GoMallSecondaryButton: View {
    let title: String
    var role: ButtonRole?
    var accessibilityHintText: String?
    let action: () -> Void

    var body: some View {
        Button(role: role, action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(role == .destructive ? GoMallTheme.danger : GoMallTheme.ink)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, GoMallTheme.spaceL)
                .padding(.vertical, 14)
                .background(GoMallTheme.well, in: Capsule())
        }
        .buttonStyle(GoMallPressStyle())
        .frame(minHeight: 44)
        .modifier(OptionalAccessibilityHint(text: accessibilityHintText))
    }
}

private struct OptionalAccessibilityHint: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        if let text {
            content.accessibilityHint(text)
        } else {
            content
        }
    }
}

struct GoMallSectionLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(GoMallTheme.inkMuted)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

struct GoMallHairline: View {
    var body: some View {
        Rectangle()
            .fill(GoMallTheme.hairline)
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
