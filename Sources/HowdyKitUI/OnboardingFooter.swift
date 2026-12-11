import SwiftUI

/// The button area every screen shares, rendered once by
/// `OnboardingFlowView` below the pages. Its height never changes: both
/// slots always take their space, and `actions == nil` (a page whose actions
/// haven't arrived yet) hides the buttons rather than removing them, so the
/// main button and the Skip line sit at the same spot on every screen and
/// nothing above the footer moves between pages.
struct OnboardingFooter: View {
    let actions: OnboardingActions?

    @Environment(\.onboardingTheme) private var theme
    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// False while the page holds its buttons back (`OnboardingActions.isRevealed`) or has none yet.
    private var isShown: Bool { actions?.isRevealed ?? false }

    private var primary: OnboardingAction {
        actions?.primary ?? OnboardingAction(title: "", handler: {})
    }

    private var secondary: OnboardingAction? {
        actions?.secondary
    }

    var body: some View {
        VStack(spacing: theme.footerActionSpacing) {
            Group {
                if primary.isProminent {
                    #if os(macOS)
                    primaryButton.buttonStyle(FilledButtonStyle(fill: theme.accentColor))
                    #else
                    primaryButton.buttonStyle(.borderedProminent)
                    #endif
                } else {
                    primaryButton.buttonStyle(.bordered)
                }
            }
            .controlSize(.large)
            .opacity(isShown ? 1 : 0)
            .disabled(!isShown)
            // No insertion/removal animation when prominence flips between
            // pages: an outgoing and incoming button overlapping for a frame
            // makes the footer momentarily taller.
            .transition(.identity)

            // One stable button, hidden rather than swapped for a placeholder,
            // for the same reason: a `Button`/`Color.clear` swap inside an
            // animated page change briefly stacks both.
            Button(secondary?.title ?? "", action: secondary?.handler ?? {})
                .buttonStyle(.plain)
                .font(.subheadline)
                .foregroundStyle(theme.accentColor.opacity(0.85))
                .opacity(secondary == nil || !isShown ? 0 : 1)
                .disabled(secondary == nil || !isShown)
                .accessibilityHidden(secondary == nil || !isShown)
                .frame(minHeight: OnboardingTheme.minimumActionHeight)
                .contentShape(Rectangle())
        }
        // `.borderedProminent`/`.bordered` otherwise fall back to the
        // system accent color, not the theme.
        .tint(theme.accentColor)
        // The only animation in the footer: a page revealing its buttons. The flow strips every other one.
        .animation(reduceMotion ? nil : .easeIn(duration: 0.6), value: isShown)
        .padding(.horizontal, 28)
        .padding(.top, 8)
        // The page control no longer overlaps this: the footer sits below
        // the TabView, so the dots are above it.
        .padding(.bottom, 12)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }

    private var primaryButton: some View {
        Button(action: primary.handler) {
            Text(primary.title)
                .foregroundStyle(primary.isProminent ? theme.primaryButtonTextColor(in: environment) : theme.accentColor)
                .frame(maxWidth: .infinity)
        }
    }
}

#if os(macOS)
/// The main button on macOS, drawn by hand. The system's prominent style dims to gray whenever its window is not
/// the key window, and an onboarding window shown by a background agent rarely is: the button all but vanished.
/// This fill is the theme's accent in every window state.
private struct FilledButtonStyle: ButtonStyle {
    let fill: Color

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .padding(.vertical, 7)
            .padding(.horizontal, 16)
            .background(Capsule().fill(fill.opacity(configuration.isPressed ? 0.75 : 1)))
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Capsule())
    }
}
#endif
