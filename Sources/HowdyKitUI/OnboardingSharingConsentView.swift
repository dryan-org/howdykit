import HowdyKit
import SwiftUI

/// The shared "Share usage data and crash reports?" page, so every app asks
/// it the same way. An `OnboardingStepView` with the strings from
/// `SharingConsent`: Share records `true`, Don't Share records `false`, and
/// both then call `advance`.
///
/// Add it to an `OnboardingFlowView` like any other step, with a config from
/// `SharingConsent.stepConfig(bundleID:)` in the flow's `steps`:
///
///     case sharingID: OnboardingSharingConsentView(
///         flow: flow, stepID: step.id, appName: "Formation", advance: advance)
public struct OnboardingSharingConsentView: View {
    private let flow: OnboardingFlow
    private let stepID: OnboardingStepID
    private let appName: String
    private let icon: String?
    private let advance: () -> Void

    /// - Parameter appName: the app's display name, used in the explanation.
    /// - Parameter icon: an SF Symbol name for the header, or `nil` for none.
    public init(
        flow: OnboardingFlow,
        stepID: OnboardingStepID,
        appName: String,
        icon: String? = "chart.bar.xaxis",
        advance: @escaping () -> Void
    ) {
        self.flow = flow
        self.stepID = stepID
        self.appName = appName
        self.icon = icon
        self.advance = advance
    }

    public var body: some View {
        let actions = Self.actions(flow: flow, stepID: stepID, advance: advance)
        return OnboardingStepView(
            header: OnboardingHeader(icon: icon, title: LocalizedStringKey(SharingConsent.pageTitle)),
            primaryAction: actions.primary,
            secondaryAction: actions.secondary
        ) {
            Text(SharingConsent.pageExplanation(appName: appName))
                .multilineTextAlignment(.center)
                .balancedText()
        }
    }

    /// The two buttons: Share (prominent) records `true`, Don't Share records
    /// `false`, each then advances. Apart from `body` so tests can fire them.
    static func actions(
        flow: OnboardingFlow,
        stepID: OnboardingStepID,
        advance: @escaping () -> Void
    ) -> (primary: OnboardingAction, secondary: OnboardingAction) {
        (
            primary: OnboardingAction(title: LocalizedStringKey(SharingConsent.shareButtonTitle)) {
                flow.record(true, for: stepID)
                advance()
            },
            secondary: OnboardingAction(title: LocalizedStringKey(SharingConsent.dontShareButtonTitle), isProminent: false) {
                flow.record(false, for: stepID)
                advance()
            }
        )
    }
}
