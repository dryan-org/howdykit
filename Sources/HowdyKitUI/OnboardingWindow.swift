#if os(macOS)
import AppKit
import HowdyKit
import SwiftUI

/// Presents an onboarding flow in a window of its own, for an app with no
/// SwiftUI scene: an `NSApplication` agent with the `.accessory` activation
/// policy (a menu bar app, a launchd-started background app) that has no main
/// window to host `OnboardingFlowView`.
///
/// The window is titled with the app's name, a fixed size, centered on the
/// screen the pointer is on, and kept in front of other windows until it is
/// answered or closed. The window object keeps
/// itself alive while open, so the caller needs no reference. One window at a
/// time: presenting while one is open brings that one to the front and
/// returns it.
///
/// When the flow finishes, the window closes. When the user closes it first,
/// every step still unanswered is recorded the way a swipe past it is
/// (`flow.recordIfNeeded(leaving:)`, and the welcome counts as seen), so
/// nothing is asked again next launch. Either way `completion` runs once.
///
/// Call it only when `flow.needsOnboarding` is true; with nothing to show the
/// flow finishes at once and the window closes straight away.
@MainActor
public final class OnboardingWindow: NSObject, NSWindowDelegate {
    /// The content size used when the caller gives none.
    public nonisolated static let defaultContentSize = CGSize(width: 520, height: 560)

    private static var open: OnboardingWindow?

    private let flow: OnboardingFlow
    private let window: NSWindow
    private let completion: (Bool) -> Void
    private var didFinish = false

    /// Opens the window and returns it.
    ///
    /// - Parameter flow: the flow being shown, used to record unanswered
    ///   steps if the user closes the window early.
    /// - Parameter title: the window's title, normally the app's name.
    /// - Parameter contentSize: the window's fixed content size.
    /// - Parameter theme: applied with `.onboardingTheme(_:)` to the content;
    ///   `nil` leaves it to the content's own environment.
    /// - Parameter completion: runs once, after the window has closed, with
    ///   `true` when the flow finished and `false` when the user closed the
    ///   window first.
    /// - Parameter content: builds the flow's view, normally an
    ///   `OnboardingFlowView`. Pass the `finish` closure it is given as the
    ///   flow view's `onFinished`.
    @discardableResult
    public static func present<Content: View>(
        flow: OnboardingFlow,
        title: String,
        contentSize: CGSize = defaultContentSize,
        theme: OnboardingTheme? = nil,
        completion: @escaping (Bool) -> Void = { _ in },
        @ViewBuilder content: (_ finish: @escaping () -> Void) -> Content
    ) -> OnboardingWindow {
        if let existing = open {
            existing.bringToFront()
            return existing
        }
        let presented = OnboardingWindow(flow: flow, title: title, contentSize: contentSize, completion: completion)
        let root = content { [presented] in presented.finish() }
        // The window floats in front without its app being active, so it is rarely the key window. Controls in a
        // window that is not key draw dimmed, which left the main button nearly invisible; here they always draw
        // as they do in a key window.
        presented.install(
            AnyView(Themed(theme: theme) { root }.environment(\.controlActiveState, .key)), contentSize: contentSize)
        open = presented
        presented.bringToFront()
        return presented
    }

    private init(
        flow: OnboardingFlow,
        title: String,
        contentSize: CGSize,
        completion: @escaping (Bool) -> Void
    ) {
        self.flow = flow
        self.completion = completion
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = title
        // The window object owns its own lifetime through `open`, not AppKit's close-time release.
        window.isReleasedWhenClosed = false
        // Shown once and unanswered until the user acts, so it stays above other windows and follows them
        // across Spaces instead of being lost behind them.
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace]
        window.delegate = self
    }

    private func install(_ root: AnyView, contentSize: CGSize) {
        let controller = NSHostingController(rootView: root)
        // The window is a fixed size; the hosting view must not resize it to the content.
        controller.sizingOptions = []
        window.contentViewController = controller
        window.setContentSize(contentSize)
    }

    /// Closes the window as a finished flow. The flow view's `onFinished`.
    func finish() {
        didFinish = true
        window.close()
    }

    private func bringToFront() {
        place()
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        // A background agent is not the active app and macOS will not let it take over, so `activate()` alone
        // leaves the window behind whatever the user is working in. This puts it in front without activating.
        window.orderFrontRegardless()
    }

    /// Centers the window on the screen the pointer is on. `NSWindow.center()` uses the main screen, which an
    /// agent with no key window does not reliably have: the window came up at the left edge of a display.
    private func place() {
        let pointer = NSEvent.mouseLocation
        let screen =
            NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return }
        let size = window.frame.size
        window.setFrameOrigin(
            NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2))
    }

    public func windowWillClose(_ notification: Notification) {
        if !didFinish {
            abandon()
        }
        window.delegate = nil
        window.contentViewController = nil
        Self.open = nil
        completion(didFinish)
    }

    /// The user closed the window with the flow unfinished: record every
    /// unanswered page as leaving it would.
    private func abandon() {
        if let welcomeID = flow.welcomeID, flow.value(for: welcomeID) == nil {
            flow.record(true, for: welcomeID)
        }
        for step in flow.steps {
            flow.recordIfNeeded(leaving: step)
        }
    }
}

/// Applies the theme to the window's content only when one was given.
private struct Themed<Content: View>: View {
    let theme: OnboardingTheme?
    @ViewBuilder let content: () -> Content

    var body: some View {
        if let theme {
            content().onboardingTheme(theme)
        } else {
            content()
        }
    }
}
#endif
