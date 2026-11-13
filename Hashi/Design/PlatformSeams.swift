import SwiftUI

/// Sizes that differ because the screen is a different distance from the eye:
/// iPhone and iPad, the Mac, Apple TV and Vision Pro.
nonisolated enum Metrics {
    #if os(tvOS)
    static let glyph: CGFloat = 26
    static let column: CGFloat = 1100
    static let cellCap: CGFloat = 120
    static let selectionRing: CGFloat = 6
    static let wordmark: [CGFloat] = [120, 96, 76]
    /// A segmented picker keeps its own width. Stretched across the 1100pt
    /// column each segment would be 300pt wide.
    static let stretchesSegments = false
    #else
    /// Small symbols: chevrons, close crosses, list badges.
    static let glyph: CGFloat = 13
    /// Reading column for iPad/large layouts.
    static let column: CGFloat = 560
    /// Board cell pitch ceiling.
    static let cellCap: CGFloat = 88
    /// Selected-island ring width.
    static let selectionRing: CGFloat = 2
    /// Wordmark candidates, largest first, for the `ViewThatFits` lockup.
    static let wordmark: [CGFloat] = [44, 38, 32]
    /// A segmented picker fills its column, so both end where Play does.
    static let stretchesSegments = true
    #endif

    #if os(tvOS)
    /// Fixed type sizes (numbers, badges, seals) grow by this on a
    /// television, which has no Dynamic Type to grow them; read from the
    /// sofa, a phone's 15pt clock is a smudge.
    static let typeScale: CGFloat = 1.75
    #else
    static let typeScale: CGFloat = 1
    #endif

    /// A fixed size, grown on a television.
    static func scaled(_ size: CGFloat) -> CGFloat { size * typeScale }

    /// The cursor island grows a little: from across the room a dashed ring
    /// alone does not find the eye.
    #if os(tvOS)
    static let liftsCursor = true
    #else
    static let liftsCursor = false
    #endif

    #if os(tvOS)
    static let isTelevision = true
    /// Before `typeScale` (`numberFont` applies it): about 35pt on screen.
    static let headerNumber: CGFloat = 20
    static let largeHeader = true
    #elseif os(visionOS)
    static let isTelevision = false
    /// A window read at a distance: the game header runs a size up, and
    /// heavier, as visionOS type does.
    static let headerNumber: CGFloat = 24
    static let largeHeader = true
    #else
    static let isTelevision = false
    static let headerNumber: CGFloat = 17
    static let largeHeader = false
    #endif

    /// Minimum comfortable island hit target. Vision Pro's is Apple's 60pt
    /// for look-and-pinch, and it is the same 60pt the island's hover frame
    /// draws: a highlight wider than the hit test lit islands a pinch missed.
    #if os(visionOS)
    static let islandHitTarget: CGFloat = 60
    #else
    static let islandHitTarget: CGFloat = 40
    #endif

    /// How wide the board may grow. A phone board fills its width; an iPad has
    /// far more room than the reading column, and a 560pt board marooned in a
    /// 1024pt screen reads as a phone app someone stretched.
    static func boardWidth(regularWidth: Bool) -> CGFloat {
        #if os(tvOS)
        // A television is regular width too, but 760pt of 1920 left the
        // board under half the screen with islands too small for the sofa.
        return 980
        #else
        return regularWidth ? 760 : column
        #endif
    }

    /// Cell pitch ceiling. Without a bigger cap on iPad, a 3×3 lesson board
    /// would stay phone-sized in the middle of a large screen.
    static func cellCap(regularWidth: Bool) -> CGFloat {
        #if os(tvOS)
        // A lesson's 3×3 board on a television, capped at 130, is a few
        // coins in the middle of the screen. The height decides instead.
        return 240
        #else
        return regularWidth ? 130 : cellCap
        #endif
    }
}

/// The app's button style everywhere.
///
/// On iOS this is effectively `.plain`: a custom style already replaces the
/// system chrome. The focus-aware brightness treatment is inherited from
/// Kakuro's tvOS build (where focus is the only cursor there is) and also
/// serves hardware-keyboard focus on iPad.
struct HashiButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        FocusAware(configuration: configuration)
    }

    private struct FocusAware: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .brightness(isFocused ? 0.18 : 0)
                .shadow(color: .black.opacity(isFocused ? 0.55 : 0),
                        radius: isFocused ? 20 : 0, y: isFocused ? 8 : 0)
                .opacity(configuration.isPressed ? 0.75 : 1)
                .animation(Motion.selection, value: isFocused)
                #if os(visionOS)
                // Every interactive element gets the gaze highlight, and only
                // those; a custom style otherwise has none at all.
                .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: 12, style: .continuous))
                .hoverEffect(.highlight)
                #endif
        }
    }
}

extension ButtonStyle where Self == HashiButtonStyle {
    static var hashi: HashiButtonStyle { HashiButtonStyle() }
}

/// How a screen wants its navigation title sized. macOS has no equivalent of
/// `navigationBarTitleDisplayMode`; the enum keeps the iOS intent readable.
enum NavigationTitleDisplay {
    case large
    case inline
}

extension View {
    /// A tooltip naming a keyboard shortcut. Only the Mac has those shortcuts
    /// (`GameCommands`); an iPad with a pointer would show them too.
    @ViewBuilder
    func macHelp(_ text: String) -> some View {
        #if os(macOS)
        help(text)
        #else
        self
        #endif
    }
}

extension View {
    @ViewBuilder
    func navigationTitleDisplay(_ display: NavigationTitleDisplay) -> some View {
        #if os(iOS)
        switch display {
        case .large: navigationBarTitleDisplayMode(.large)
        case .inline: navigationBarTitleDisplayMode(.inline)
        }
        #else
        self
        #endif
    }

    /// Sheets are half-height cards on iOS, free-floating resizable panels on
    /// macOS, full screen on tvOS.
    @ViewBuilder
    func mediumSheet(expandable: Bool = false) -> some View {
        #if os(iOS)
        presentationDetents(expandable ? [.medium, .large] : [.medium])
        #elseif os(tvOS)
        self
        #else
        frame(minWidth: 460, minHeight: 420)
        #endif
    }
}

/// An explicit way out of a sheet. iOS lets you drag a sheet away, but a
/// visible close affordance is kinder — and on macOS a SwiftUI sheet is modal
/// with no drag gesture at all (Kakuro's first Mac build shipped a paywall
/// with no exit).
struct SheetCloseButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        #if os(tvOS)
        button
        #else
        button.keyboardShortcut(.cancelAction)
        #endif
    }

    private var button: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: Metrics.glyph, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
                .padding(Metrics.glyph * 0.75)
                .background(Circle().fill(Theme.surface))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.hashi)
        .accessibilityLabel("Close")
    }
}

#if os(iOS)
/// Switches off the edge swipe-back for as long as it is on screen.
///
/// Drawing a bridge is a drag, and a drag that starts near the left edge is
/// indistinguishable from the system's interactive pop until it has already
/// begun. Losing your place mid-puzzle to a mis-started drag reads as the app
/// misbehaving, so on a board screen the Back button is the only way out.
///
/// **Restoring on disappear is the load-bearing half.** The recogniser belongs
/// to the `UINavigationController`, not to this screen, so leaving it disabled
/// would kill swipe-back everywhere else for the rest of the session.
struct SwipeBackDisabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        /// What the gesture was set to before this screen touched it, so the
        /// restore puts back the real previous value rather than assuming true.
        private var wasEnabled: Bool?

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            guard let gesture = navigationController?.interactivePopGestureRecognizer else { return }
            wasEnabled = gesture.isEnabled
            gesture.isEnabled = false
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let wasEnabled {
                navigationController?.interactivePopGestureRecognizer?.isEnabled = wasEnabled
            }
            wasEnabled = nil
        }
    }
}
#endif

extension View {
    /// Turns off the interactive pop gesture while this screen is showing.
    /// Use it on anything the player drags across.
    @ViewBuilder
    func swipeBackDisabled() -> some View {
        #if os(iOS)
        background(SwipeBackDisabler().frame(width: 0, height: 0).accessibilityHidden(true))
        #else
        self
        #endif
    }
}

/// The verb for pressing a control in instructions: nothing is tapped on a
/// television, and on a Mac you click.
nonisolated enum InputVerb {
    #if os(tvOS)
    static let press = "Press"
    #elseif os(macOS)
    static let press = "Click"
    #else
    static let press = "Tap"
    #endif
}

extension View {
    /// A button drawn as a bare icon (a banner's close cross). The Mac's
    /// default style would box it in a grey bezel; elsewhere the system's
    /// default already draws nothing behind it.
    @ViewBuilder
    func bareButton() -> some View {
        #if os(macOS)
        buttonStyle(.borderless)
        #else
        self
        #endif
    }

    /// A list row that only shows text. A television scrolls by moving
    /// focus, so on tvOS such a row takes focus, or anything below the first
    /// screen is out of reach. Elsewhere it is the row as it was.
    @ViewBuilder
    func readableRow() -> some View {
        #if os(tvOS)
        modifier(ReadableRow())
        #else
        self
        #endif
    }
}

#if os(tvOS)
/// A focusable text row that shows it has focus: a bare `focusable()` row
/// takes focus with no sign of it, and focus is the only cursor there is.
private struct ReadableRow: ViewModifier {
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focusable()
            .focused($focused)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.ink.opacity(focused ? 0.18 : 0))
                    .padding(-12)
            )
            .scaleEffect(focused ? 1.02 : 1)
            .animation(Motion.selection, value: focused)
    }
}
#endif

extension ToolbarItemPlacement {
    /// Trailing end of the navigation bar on iOS, the window toolbar's action
    /// area on macOS.
    static var primaryTrailing: ToolbarItemPlacement {
        #if os(iOS)
        .topBarTrailing
        #else
        .primaryAction
        #endif
    }
}
