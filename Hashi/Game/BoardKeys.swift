import SwiftUI
#if os(macOS)
import AppKit
#endif

/// What a key means on the board (Mac, iPhone and iPad). Built from key codes and characters,
/// so the mapping is testable without synthesising events.
nonisolated enum BoardKey: Equatable, Sendable {
    case arrow(Direction)
    /// Space or Return: pick up the island under the cursor, or put it down.
    case pick
    /// Escape: put the picked-up island down.
    case drop
    /// ⌘Z and ⇧⌘H on iPhone and iPad (the Mac's menu bar owns them there).
    case undo
    case hint
    /// Shift+arrow (1.3): mark the corridor from the picked-up island
    /// "no bridge here", or lift the mark.
    case mark(Direction)

    static func from(keyCode: UInt16, characters: String, hasModifier: Bool,
                     shift: Bool = false) -> BoardKey? {
        guard !hasModifier else { return nil }   // menu shortcuts pass through
        let arrow: (Direction) -> BoardKey = { shift ? .mark($0) : .arrow($0) }
        switch keyCode {
        case 126: return arrow(.up)
        case 125: return arrow(.down)
        case 123: return arrow(.left)
        case 124: return arrow(.right)
        case 49, 36, 76: return .pick            // space, return, keypad enter
        case 53: return .drop                    // escape
        default: return nil
        }
    }
}

extension HashiPuzzle {
    /// The island the cursor should move to from `island` toward `direction`:
    /// the one a corridor leads to when there is one (where a bridge could go),
    /// otherwise the nearest island in that half of the board, so the cursor
    /// can reach islands no corridor connects. Nil when there is none.
    nonisolated func neighbour(of island: Int, toward direction: Direction) -> Int? {
        if let edge = edge(from: island, direction: direction) {
            return edges[edge].other(island)
        }
        let origin = islands[island].position
        let candidates = islands.filter { other in
            let dr = other.position.row - origin.row, dc = other.position.col - origin.col
            switch direction {
            case .up: return dr < 0
            case .down: return dr > 0
            case .left: return dc < 0
            case .right: return dc > 0
            }
        }
        // Along the axis of travel counts once, sideways twice, so "right"
        // prefers what is roughly on the same row.
        return candidates.min { a, b in
            cost(a.position, from: origin, direction) < cost(b.position, from: origin, direction)
        }?.id
    }

    private nonisolated func cost(_ p: GridPosition, from o: GridPosition, _ d: Direction) -> Int {
        let dr = abs(p.row - o.row), dc = abs(p.col - o.col)
        switch d {
        case .up, .down: return dr + 2 * dc
        case .left, .right: return dc + 2 * dr
        }
    }
}

#if os(tvOS)
extension Direction {
    init(_ move: MoveCommandDirection) {
        switch move {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        default: self = .right
        }
    }
}
#endif

#if os(macOS)
private struct BoardKeyMonitor: ViewModifier {
    let handle: (BoardKey) -> Bool
    @State private var monitor: Any?
    /// The board's own window. The monitor sees every key in the app, so
    /// without this the paywall sheet's Esc put a held island down instead of
    /// closing the sheet, and a second window's arrows drove this board.
    @State private var window: NSWindow?

    func body(content: Content) -> some View {
        content
            .background(WindowReader(window: $window).frame(width: 0, height: 0))
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    guard let window, event.window === window, window.attachedSheet == nil,
                          !(window.firstResponder is NSTextView)
                    else { return event }
                    let flags = event.modifierFlags.intersection([.command, .control, .option])
                    guard let key = BoardKey.from(keyCode: event.keyCode,
                                                  characters: event.charactersIgnoringModifiers ?? "",
                                                  hasModifier: !flags.isEmpty,
                                                  shift: event.modifierFlags.contains(.shift))
                    else { return event }
                    return MainActor.assumeIsolated { handle(key) } ? nil : event
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }
    }
}
/// Reports the `NSWindow` a view sits in.
private struct WindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { window = view.window }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        if view.window !== window {
            DispatchQueue.main.async { window = view.window }
        }
    }
}
#endif

#if os(iOS)
import UIKit
import GameController

extension BoardKey {
    /// The Mac's virtual key code for a key on an iPad keyboard, so iPhone and
    /// iPad share the Mac's tested `from(keyCode:)` mapping.
    static func macKeyCode(for usage: UIKeyboardHIDUsage) -> UInt16? {
        switch usage {
        case .keyboardUpArrow: 126
        case .keyboardDownArrow: 125
        case .keyboardLeftArrow: 123
        case .keyboardRightArrow: 124
        case .keyboardSpacebar: 49
        case .keyboardReturnOrEnter: 36
        case .keypadEnter: 76
        case .keyboardDeleteOrBackspace: 51
        case .keyboardDeleteForward: 117
        case .keyboardEscape: 53
        default: nil
        }
    }

    /// A key on iPhone or iPad. ⌘Z, ⇧⌘Z and ⇧⌘H are the board's here: the
    /// iPad has no Mac menu bar to pass them to.
    static func from(usage: UIKeyboardHIDUsage, characters: String,
                     modifiers: UIKeyModifierFlags) -> BoardKey? {
        if modifiers.contains(.command) {
            guard !modifiers.contains(.control), !modifiers.contains(.alternate) else { return nil }
            switch (characters.lowercased(), modifiers.contains(.shift)) {
            case ("z", false): return .undo
            case ("z", true): return nil
            case ("h", true): return .hint
            default: return nil
            }
        }
        let other = modifiers.contains(.control) || modifiers.contains(.alternate)
        return from(keyCode: macKeyCode(for: usage) ?? .max, characters: characters, hasModifier: other,
                    shift: modifiers.contains(.shift))
    }
}

/// Keeps a first responder in the window while an interactive board is on
/// screen, and hands it every key press.
///
/// The Mac reads keys from the window's event stream (`BoardKeyMonitor`).
/// iPadOS has none, and SwiftUI focus is no substitute: Just Kakuro's iPad
/// board used `.focusable()` + `.onKeyPress` and an attached keyboard did
/// nothing at all (2026-11). A first responder is not subject to focus.
private struct BoardKeyCatcher: UIViewRepresentable {
    let enabled: Bool
    let handle: (BoardKey) -> Bool

    func makeUIView(context: Context) -> BoardKeyCatcherView { BoardKeyCatcherView() }

    func updateUIView(_ view: BoardKeyCatcherView, context: Context) {
        view.enabled = enabled
        view.handle = handle
        // Every redraw is a chance to take the keys back.
        view.claim()
    }
}

final class BoardKeyCatcherView: UIView {
    var handle: ((BoardKey) -> Bool)?
    /// False on a board that is only being shown (a replay, a lesson that is
    /// talking): it must not take the keys from the one being played.
    var enabled = true {
        didSet { if !enabled, isFirstResponder { resignFirstResponder() } }
    }

    private var observers: [any NSObjectProtocol] = []
    private var repeating: Task<Void, Never>?
    private var repeatingKey: UIKeyboardHIDUsage?

    override var canBecomeFirstResponder: Bool { enabled }

    /// A sheet (paywall, settings, a new-board picker) is over the board,
    /// and its keys are not the board's.
    private var isCovered: Bool {
        window?.rootViewController?.presentedViewController != nil
    }

    func claim() {
        guard enabled, window != nil, !isFirstResponder, !isCovered else { return }
        becomeFirstResponder()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        stopRepeating()
        guard window != nil else { return }
        // Back in the app, the window turning key, a keyboard plugged in late.
        for name in [UIScene.didActivateNotification, UIWindow.didBecomeKeyNotification,
                     .GCKeyboardDidConnect] {
            observers.append(NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.claim() }
                })
        }
        Task { @MainActor [weak self] in self?.claim() }
    }

    override func resignFirstResponder() -> Bool {
        stopRepeating()
        return super.resignFirstResponder()
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var passed: Set<UIPress> = []
        for press in presses {
            guard enabled, !isCovered, let key = press.key,
                  let mapped = BoardKey.from(usage: key.keyCode,
                                             characters: key.charactersIgnoringModifiers,
                                             modifiers: key.modifierFlags),
                  handle?(mapped) == true else {
                passed.insert(press)
                continue
            }
            if mapped.repeats { startRepeating(mapped, code: key.keyCode) }
        }
        if !passed.isEmpty { super.pressesBegan(passed, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.key?.keyCode == repeatingKey }) { stopRepeating() }
        super.pressesEnded(presses, with: event)
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.key?.keyCode == repeatingKey }) { stopRepeating() }
        super.pressesCancelled(presses, with: event)
    }

    /// `pressesBegan` fires once per press; a held key repeats on this timer,
    /// at about the system's rate.
    private func startRepeating(_ key: BoardKey, code: UIKeyboardHIDUsage) {
        stopRepeating()
        repeatingKey = code
        repeating = Task { @MainActor [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
            while !Task.isCancelled {
                _ = self?.handle?(key)
                guard (try? await Task.sleep(for: .milliseconds(80))) != nil else { return }
            }
        }
    }

    private func stopRepeating() {
        repeating?.cancel()
        repeating = nil
        repeatingKey = nil
    }
}
#endif

extension View {
    /// Routes board keys to `handle` while the board is on screen: an
    /// `NSEvent` monitor on the Mac, a first responder on iPhone and iPad,
    /// nothing elsewhere (Apple TV's remote drives focus; Vision Pro has gaze).
    /// `enabled` matters on iOS only, where one board at a time may hold the
    /// keys; the Mac handler guards for itself.
    @ViewBuilder
    func boardKeys(enabled: Bool = true, _ handle: @escaping (BoardKey) -> Bool) -> some View {
        #if os(macOS)
        modifier(BoardKeyMonitor(handle: handle))
        #elseif os(iOS)
        background(BoardKeyCatcher(enabled: enabled, handle: handle)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true))
        #else
        self
        #endif
    }
}

extension BoardKey {
    /// Whether holding the key keeps firing on iPhone and iPad.
    var repeats: Bool {
        // An arrow with an island picked up draws a bridge; held, it would
        // draw, double and clear in a loop. Nothing repeats.
        false
    }
}
