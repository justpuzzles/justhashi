import SwiftUI

@main
struct HashiApp: App {
    @State private var progress: ProgressStore
    @State private var cache = PuzzleCache()
    @State private var mastery: MasteryTracker
    @State private var entitlements: EntitlementStore
    @State private var paywall = PaywallPresenter()
    #if os(macOS)
    /// The Settings window's own presenter, so its Unlock button opens the
    /// paywall on that window rather than on the board's (or on none, when
    /// the main window is closed).
    @State private var settingsPaywall = PaywallPresenter()
    #endif
    /// Today's day key for every screen, kept current across midnight.
    @State private var clock = TodayClock()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if DEBUG
        // UI tests and accessibility audits start from a fresh install.
        // DEBUG only, string included.
        if ProcessInfo.processInfo.arguments.contains("-uiTestResetState"),
           let domain = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
        #endif
        ReviewPrompt.registerLaunch()
        let store = ProgressStore()
        _progress = State(initialValue: store)
        _mastery = State(initialValue: MasteryTracker(store: store))
        _entitlements = State(initialValue: Self.makeEntitlementStore())
    }

    /// Real StoreKit, except when capturing App Store screenshots of the paid
    /// tier, which cannot be reached in a simulator without a live purchase.
    ///
    /// Wrapped in `#if DEBUG` deliberately: a launch argument that grants the
    /// unlock must not exist in the binary that ships. `ReleaseBuildTests`
    /// checks the flag is read from inside the guard.
    private static func makeEntitlementStore() -> EntitlementStore {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(Self.screenshotUnlockFlag) {
            return EntitlementStore(source: PreviewEntitlementSource(owned: true))
        }
        #endif
        return EntitlementStore()
    }

    /// Outside the `#if` on purpose — the test has to be able to name it.
    static let screenshotUnlockFlag = "-HashiScreenshotUnlock"

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(progress)
                .environment(cache)
                .environment(mastery)
                .environment(entitlements)
                .environment(paywall)
                .environment(clock)
                .onAppear {
                    Haptics.enabled = progress.settings.hapticsEnabled
                }
                #if os(macOS)
                // Below this a large board and its header stop fitting.
                .frame(minWidth: 720, minHeight: 600)
                #endif
        }
        #if os(macOS)
        // Board-shaped on a desk, not AppKit's short default window.
        .defaultSize(width: 1100, height: 820)
        .commands { GameCommands() }
        #elseif os(visionOS)
        // Wide beats tall in a headset: turning the head left and right is
        // easier than up and down. Room for the board beside its chrome.
        .defaultSize(width: 1180, height: 860)
        #endif
        // No day-change notification reaches a suspended app, so a phone
        // unlocked the next morning would still be on yesterday.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { clock.refresh() }
        }

        #if os(macOS)
        // ⌘, opens Settings in the Mac's own window. The same stores as the
        // game's window, so a toggle here reaches the board at once.
        Settings {
            SettingsView()
                .environment(progress)
                .environment(entitlements)
                .environment(settingsPaywall)
                .paywallSheet(settingsPaywall)
                .tint(Theme.bridge)
                .frame(width: 480, height: 560)
        }
        #endif
    }
}
