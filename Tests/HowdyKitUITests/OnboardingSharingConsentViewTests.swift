import Foundation
import HowdyKit
import Testing

@testable import HowdyKitUI

@MainActor
@Suite("OnboardingSharingConsentView")
struct OnboardingSharingConsentViewTests {
    private let bundleID = "com.example.app"

    private func makeFlow() -> OnboardingFlow {
        let defaults = UserDefaults(suiteName: "howdykit-tests-\(UUID().uuidString)")!
        return OnboardingFlow(
            steps: [SharingConsent.stepConfig(bundleID: bundleID)],
            storage: UserDefaultsOnboardingStorage(defaults: defaults)
        )
    }

    @Test func shareRecordsTrueThenAdvances() {
        let flow = makeFlow()
        let id = SharingConsent.stepID(bundleID: bundleID)
        var advanced = 0
        let actions = OnboardingSharingConsentView.actions(flow: flow, stepID: id) { advanced += 1 }
        #expect(flow.value(for: id) == nil)
        actions.primary.handler()
        #expect(flow.value(for: id) == true)
        #expect(advanced == 1)
    }

    @Test func dontShareRecordsFalseThenAdvances() {
        let flow = makeFlow()
        let id = SharingConsent.stepID(bundleID: bundleID)
        var advanced = 0
        let actions = OnboardingSharingConsentView.actions(flow: flow, stepID: id) { advanced += 1 }
        actions.secondary.handler()
        #expect(flow.value(for: id) == false)
        #expect(advanced == 1)
    }

    @Test func sharePrimaryIsProminentAndDontShareIsNot() {
        let flow = makeFlow()
        let id = SharingConsent.stepID(bundleID: bundleID)
        let actions = OnboardingSharingConsentView.actions(flow: flow, stepID: id) {}
        #expect(actions.primary.isProminent)
        #expect(!actions.secondary.isProminent)
    }
}
