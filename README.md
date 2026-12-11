# HowdyKit

Shared onboarding for a family of apps: one storage layer every
platform target uses the same way, and themeable step views for the platforms
that run a real multi-step flow.

## Storage layer

Foundation and Observation only, no SwiftUI, no platform-specific UI dependency. A watch
target that only needs "is setup done" can depend on just this.

- **`OnboardingStepID`**: identifies one step across app versions. Reverse-DNS
  by convention (`com.example.app.reqs.health`) so records never collide
  across apps, and a step added later is just a new, unrecognized ID.
  Required-ness is not part of the ID, it lives on `OnboardingStepConfig`
  instead, so flipping a step between required and optional later never
  orphans existing records.
- **`OnboardingStorage`**: reads/writes one step's tri-state record, `nil`
  (never recorded), `true` (granted/completed/acknowledged), or `false`
  (declined/skipped). `nil` is the whole mechanism behind adding a step a
  year later: a returning user has real records for every step that existed
  when they onboarded, and `nil` for the new one.
- **`UserDefaultsOnboardingStorage`**: the default implementation, one suite,
  one key per step (prefixed, so one suite can hold more than one app's or
  flow's records). Shares naturally with same-device extensions/widgets via
  an App Group suite. Does **not** reach a paired Watch on its own, that's a
  separate device with its own sandbox; bridge it with
  `NSUbiquitousKeyValueStore` or `WatchConnectivity` instead, not App Groups.
- **`OnboardingFlow`**: ties a step list to storage.
  - `welcomeID` / `needsWelcome`: an optional welcome ID the flow tracks but
    does not page (it isn't one of `steps`). `needsWelcome` is true while that
    ID is unrecorded, and always false for a flow created without `welcome:`.
    `reset()` clears it along with the steps.
  - `needsOnboarding`: true while the welcome or any step is unrecorded. The entire watchOS
    surface is this one property, no view, no step model needed there.
  - `nextStepNeeded`: the first unrecorded step, in declaration order.
  - `allRequiredSatisfied`: every required step answered `true` specifically,
    not just answered, declining a required step doesn't satisfy it.
  - `recordIfNeeded(leaving:)`: call with the step's `OnboardingStepConfig`
    when its view is being left (its own button, or a swipe past it in a
    paged container) and may still be unanswered. Writing nothing on a
    swipe-past would make the step look never-seen and show it again later;
    this backfills the step's default exactly once, reading
    `step.isSkippable`: `false` for a skippable step (leaving it unanswered
    is the same as tapping Skip), `true` for a non-skippable,
    acknowledge-only step (there's only one way to leave it). Never
    overwrites a real answer.
  - `reconcile(isSatisfied:)`: records `true` for every unanswered step the
    closure reports as already satisfied outside the flow (a permission the OS
    already granted). Leaves answered steps alone and only notifies
    observers when it records something.
- **`OnboardingStepConfig`**: a step's `id` plus two independent flags.
  `isRequired`: the flow isn't satisfied until the step is recorded `true`.
  `isSkippable` (default `true`): the step can be left unanswered, which
  counts as declining. So swiping past a required permission step records
  `false` and `allRequiredSatisfied` stays `false`; it never counts as
  granted. A non-skippable step is acknowledge-only (an info screen) and
  is normally not required.
- **`SharingConsent`**: the one question every app asks the same way, "Share
  usage data and crash reports", as an ordinary `OnboardingStorage` record: `true`
  shares, `false` does not, `nil` means never asked. The onboarding answer and the app's
  later setting are the same record, so there is nothing to sync. Built from the app's
  bundle ID and the same storage as its `OnboardingFlow`.
  - `SharingConsent.stepID(bundleID:)`: the conventional ID, `<bundleID>.sharing`.
    `SharingConsent.stepConfig(bundleID:)` is its config: not required, skippable
    (leaving it unanswered records `false`).
  - `isOn`: true only when the record is `true`. `hasAnswered`: the record is not
    `nil`. `setOn(_:)`: for the app's menu toggle or CLI; setting it either way counts
    as answered.
  - The strings are public constants, so no app retypes them:
    `settingTitle` (`Share usage data and crash reports`, for the menu item or
    settings row), `pageTitle`, `pageExplanation(appName:)`, `shareButtonTitle`
    (`Share`) and `dontShareButtonTitle` (`Don't Share`).

## View layer (`HowdyKitUI`, a separate product)

Separate from `HowdyKit` so a watchOS target depending only on the storage
layer never compiles SwiftUI it doesn't use.

- **`OnboardingTheme`**: primary color (text) and accent color (header icon, buttons, Skip, page dot; defaults to primary), optional card background (`AnyShapeStyle`, any
  material or color; nil means no card), fonts, and a custom background view, all defaulted to
  plain system styling. Also `footerActionSpacing` (gap between the primary and
  secondary footer action, default 24 pt) and `primaryButtonTextColor` (`nil`
  picks white or near-black from the accent's OKLab perceptual lightness, set it to override:
  fills at or below a lightness of 0.80 take white, lighter ones the exposed `OnboardingTheme.nearBlack`;
  `oklabLightness(of:in:)` returns the measure, and `relativeLuminance(of:in:)` remains as a helper only).
  Provided through the environment with
  `.onboardingTheme(_:)` at the root. A brand (custom font, custom
  background) and a plain look are the same view with different themes,
  not different views.
- **Layout rules**: the footer and page dots are fixed below the pager and
  never scroll. Each page's header and content scroll inside the slot above
  them and are clipped to it, so nothing is drawn under the dots or footer at
  any Dynamic Type size. The secondary action is at least 44 pt tall, and all
  text uses semantic styles (the header icon scales with `ScaledMetric`).
- **`OnboardingHeader`**: icon (optional), title, headline (optional). The
  title and headline are balanced (even lines, no one-word last line).
- **`.balancedText()`**: the same balancing for any `Text`, for a step's own
  paragraph: `Text(message).multilineTextAlignment(.center).balancedText()`.
  `lineBreakStrategy = .pushOut` does not fix a one-word last line; this
  does, by laying the text out at the narrowest width that keeps its line
  count.
- **`OnboardingAction`**: a title and a handler, not a state machine.
  A permission step's primary button changes label as its state changes (Allow
  Location → Open Settings → Next); that's the app's own logic recomputing
  which `OnboardingAction` to pass on each render, the view itself just
  renders whatever it's given right now.
- **`OnboardingStepView`**: header + arbitrary `@ViewBuilder` content +
  primary/optional-secondary actions, themed, drawn inside a rounded card when the theme sets `cardBackground`. Renders one step. Inside a flow
  it publishes its actions to `OnboardingFlowView`'s shared footer; on its own
  it draws the footer itself.
- **`OnboardingWelcomeView`**: the first-run screen. No header/content split
  forced on it (a hero layout usually wants more room than that), no skip,
  a single action that records `true` for the flow's `welcomeID` itself.
  Still themed and still the same `OnboardingFlow` API as every other step,
  just its own config so the layout can be as custom as a brand intro or as plain as a
  one-line "Welcome" needs. Publishes its action to the flow's shared
  footer the same way a step does.
- **`OnboardingFlowView`**: shows the welcome first when the flow still needs
  it, then sequences the steps a flow still needs into a paged container.
  The pager is a paging `ScrollView` with the kit's own page dots, and one footer under it for
  whichever page is showing.
  Recording the welcome moves it on to the steps on its own, so an app
  doesn't branch on `needsWelcome` itself. An app hands it per-step content (keyed by
  `OnboardingStepConfig`) and an `advance` closure to call once that step's
  own action has recorded an answer; the container handles paging,
  swipe-past backfill (`flow.recordIfNeeded(leaving: step)`, driven by
  `step.isSkippable`; swiping past a required step is allowed and records
  `false`), and calls `onFinished` once
  the last step advances and `onPageShown` with the step ID each time a page is shown (for analytics). Pass `isAlreadySatisfied:` (for example, "is the
  OS permission already granted") and steps it accepts are recorded `true`
  through `flow.reconcile` before paging, and again when the app becomes
  active, so they never get a page. This is the turnkey piece: every app gets
  the same flow mechanics, not just the same per-step look.
- **`OnboardingSharingConsentView`**: the consent page for `SharingConsent`, built from
  `OnboardingStepView` and the strings above. Share records `true`, Don't Share records
  `false`, and both then call `advance`. Takes the flow, the step's ID, the app's display
  name and an optional header icon (an SF Symbol name, `nil` for none). Add it to an
  `OnboardingFlowView` like any other step, with `SharingConsent.stepConfig(bundleID:)`
  in the flow's `steps`.
- **`OnboardingWindow`** (macOS only, compiled out elsewhere): shows an onboarding flow
  in a window of its own, for an app with no SwiftUI scene, such as an `.accessory`
  menu bar or launchd-started background app. A titled, fixed-size window, centered, with
  the app activated and the window in front. It keeps itself alive while open, and there
  is one at a time (presenting again brings the open one to the front). When the flow
  finishes it closes. If the user closes it first, every step still unanswered is
  recorded as a swipe past it would (`flow.recordIfNeeded(leaving:)`, the welcome counts
  as seen). Either way `completion` runs once, with `true` if the flow finished. Call it
  only when `flow.needsOnboarding` is true. `@MainActor`, so it is called from
  `@MainActor` AppKit code; the `finish` closure its `content` receives goes to the
  flow view's `onFinished`.

  ```swift
  import AppKit
  import HowdyKit
  import HowdyKitUI
  import SwiftUI

  @MainActor
  final class AppDelegate: NSObject, NSApplicationDelegate {
      static let bundleID = "com.example.app"
      let tipsID = OnboardingStepID("\(Self.bundleID).info.tips")
      let sharing: SharingConsent
      let flow: OnboardingFlow

      override init() {
          let storage = UserDefaultsOnboardingStorage(keyPrefix: "app.")
          sharing = SharingConsent(bundleID: Self.bundleID, storage: storage)
          flow = OnboardingFlow(
              steps: [
                  OnboardingStepConfig(id: tipsID, isRequired: false, isSkippable: false),
                  SharingConsent.stepConfig(bundleID: Self.bundleID),
              ],
              storage: storage
          )
          super.init()
      }

      func applicationDidFinishLaunching(_ notification: Notification) {
          NSApplication.shared.setActivationPolicy(.accessory)
          guard flow.needsOnboarding else { return }
          let flow = self.flow
          let tipsID = self.tipsID
          let sharingID = sharing.stepID
          OnboardingWindow.present(
              flow: flow,
              title: "Example",
              completion: { finished in /* start the app's work */ }
          ) { finish in
              OnboardingFlowView(flow: flow, onFinished: finish) { step, advance in
                  switch step.id {
                  case tipsID:
                      TipsStep(flow: flow, stepID: step.id, advance: advance)
                  case sharingID:
                      OnboardingSharingConsentView(
                          flow: flow, stepID: step.id, appName: "Example", advance: advance)
                  default:
                      EmptyView()
                  }
              }
          }
      }
  }
  ```

  Later, the app's own toggle reads and writes the same record:
  `sharing.isOn`, `sharing.setOn(true)`, titled `SharingConsent.settingTitle`.

All three are genuinely turnkey. An app can still build its own container
instead (a branching `NavigationStack`, a tvOS focus-driven push flow) when
`OnboardingFlowView`'s linear paging doesn't fit, but that's an escape hatch,
not the expected path.

## License

[Hippocratic License 3.0](LICENSE.md).
