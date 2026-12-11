/// The one question every app in the family asks the same way: may the app
/// share anonymous usage counts and crash reports with its developer.
///
/// It is an ordinary `OnboardingStorage` record, so the answer given during
/// onboarding and the app's later setting (a menu item, a CLI flag) are the
/// same record: `true` shares, `false` does not, `nil` means the question was
/// never asked. Off is the default, an unanswered record counts as off.
///
/// The strings live here so no app retypes them.
public struct SharingConsent: Sendable {
    /// The setting's title, verbatim in every app: a menu item, a settings
    /// row, a CLI help line.
    public static let settingTitle = "Share usage data and crash reports"

    /// The onboarding page's title.
    public static let pageTitle = "Share usage data and crash reports?"

    /// The button that records `true`.
    public static let shareButtonTitle = "Share"

    /// The button that records `false`.
    public static let dontShareButtonTitle = "Don't Share"

    /// The onboarding page's explanation, with the app's display name filled in.
    public static func pageExplanation(appName: String) -> String {
        "\(appName) can send anonymous usage counts and crash reports to its developer. "
            + "Nothing identifies you or this Mac. You can change this at any time."
    }

    /// The conventional step ID: `<bundleID>.sharing`. Permanent, like every
    /// step ID, because the record is keyed by it.
    public static func stepID(bundleID: String) -> OnboardingStepID {
        OnboardingStepID("\(bundleID).sharing")
    }

    /// The step's flow configuration: not required (declining is a valid
    /// answer and leaves the flow satisfied), skippable (leaving it
    /// unanswered records `false`, the existing rule for a skippable step).
    public static func stepConfig(bundleID: String) -> OnboardingStepConfig {
        OnboardingStepConfig(id: stepID(bundleID: bundleID), isRequired: false, isSkippable: true)
    }

    public let stepID: OnboardingStepID
    private let storage: any OnboardingStorage

    /// - Parameter storage: the same storage the app's `OnboardingFlow` uses,
    ///   so the onboarding answer and this setting are one record.
    public init(bundleID: String, storage: any OnboardingStorage) {
        self.stepID = Self.stepID(bundleID: bundleID)
        self.storage = storage
    }

    /// True only when the record is `true`. Never asked and declined both read
    /// as off.
    public var isOn: Bool {
        storage.value(for: stepID) == true
    }

    /// True once the question has an answer, from onboarding, a swipe past it,
    /// or `setOn(_:)`.
    public var hasAnswered: Bool {
        storage.value(for: stepID) != nil
    }

    /// Records the app's later choice. Setting it either way counts as
    /// answered, so an unanswered step is not shown again.
    public func setOn(_ isOn: Bool) {
        storage.setValue(isOn, for: stepID)
    }
}
