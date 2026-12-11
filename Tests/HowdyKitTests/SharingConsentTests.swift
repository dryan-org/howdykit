import Foundation
import Testing
@testable import HowdyKit

@Suite("Sharing consent")
struct SharingConsentTests {
    private func makeStorage() -> UserDefaultsOnboardingStorage {
        let defaults = UserDefaults(suiteName: "howdykit-tests-\(UUID().uuidString)")!
        return UserDefaultsOnboardingStorage(defaults: defaults)
    }

    private let bundleID = "com.example.app"

    @Test("The step ID is the bundle ID with .sharing")
    func stepIDFromBundleID() {
        #expect(SharingConsent.stepID(bundleID: bundleID) == OnboardingStepID("com.example.app.sharing"))
        let consent = SharingConsent(bundleID: bundleID, storage: makeStorage())
        #expect(consent.stepID == SharingConsent.stepID(bundleID: bundleID))
    }

    @Test("The step is not required and is skippable")
    func stepConfigFlags() {
        let config = SharingConsent.stepConfig(bundleID: bundleID)
        #expect(config.id == SharingConsent.stepID(bundleID: bundleID))
        #expect(!config.isRequired)
        #expect(config.isSkippable)
    }

    @Test("Never asked reads as off and unanswered")
    func neverAsked() {
        let consent = SharingConsent(bundleID: bundleID, storage: makeStorage())
        #expect(!consent.isOn)
        #expect(!consent.hasAnswered)
    }

    @Test("A true record is on and answered")
    func recordedTrue() {
        let storage = makeStorage()
        storage.setValue(true, for: SharingConsent.stepID(bundleID: bundleID))
        let consent = SharingConsent(bundleID: bundleID, storage: storage)
        #expect(consent.isOn)
        #expect(consent.hasAnswered)
    }

    @Test("A false record is off but answered")
    func recordedFalse() {
        let storage = makeStorage()
        storage.setValue(false, for: SharingConsent.stepID(bundleID: bundleID))
        let consent = SharingConsent(bundleID: bundleID, storage: storage)
        #expect(!consent.isOn)
        #expect(consent.hasAnswered)
    }

    @Test("Setting it either way counts as answered and writes the step's record")
    func setterMarksAnswered() {
        let storage = makeStorage()
        let consent = SharingConsent(bundleID: bundleID, storage: storage)
        consent.setOn(false)
        #expect(!consent.isOn)
        #expect(consent.hasAnswered)
        #expect(storage.value(for: consent.stepID) == false)
        consent.setOn(true)
        #expect(consent.isOn)
        #expect(storage.value(for: consent.stepID) == true)
    }

    @Test("The onboarding answer and the later setting are the same record")
    func sharesRecordWithFlow() {
        let storage = makeStorage()
        let flow = OnboardingFlow(steps: [SharingConsent.stepConfig(bundleID: bundleID)], storage: storage)
        let consent = SharingConsent(bundleID: bundleID, storage: storage)
        flow.record(true, for: consent.stepID)
        #expect(consent.isOn)
        consent.setOn(false)
        #expect(flow.value(for: consent.stepID) == false)
        #expect(!flow.needsOnboarding)
    }

    @Test("Leaving the step unanswered records false")
    func leavingUnansweredRecordsFalse() {
        let storage = makeStorage()
        let step = SharingConsent.stepConfig(bundleID: bundleID)
        let flow = OnboardingFlow(steps: [step], storage: storage)
        flow.recordIfNeeded(leaving: step)
        let consent = SharingConsent(bundleID: bundleID, storage: storage)
        #expect(consent.hasAnswered)
        #expect(!consent.isOn)
        #expect(flow.allRequiredSatisfied)
    }

    @Test("The shared strings are exactly as specified")
    func strings() {
        #expect(SharingConsent.settingTitle == "Share usage data and crash reports")
        #expect(SharingConsent.pageTitle == "Share usage data and crash reports?")
        #expect(SharingConsent.shareButtonTitle == "Share")
        #expect(SharingConsent.dontShareButtonTitle == "Don't Share")
        #expect(
            SharingConsent.pageExplanation(appName: "Formation")
                == "Formation can send anonymous usage counts and crash reports to its developer. "
                + "Nothing identifies you or this Mac. You can change this at any time."
        )
    }
}
