#if os(iOS)
import Testing
import UIKit
@testable import Hashi

/// The iPhone and iPad keyboard: physical keys map onto the Mac's tested
/// `BoardKey`s, and the shortcuts the Mac's menu bar owns come to the board.
@Suite struct iPadKeyboardTests {
    private func key(_ usage: UIKeyboardHIDUsage, _ characters: String = "",
                     _ modifiers: UIKeyModifierFlags = []) -> BoardKey? {
        BoardKey.from(usage: usage, characters: characters, modifiers: modifiers)
    }

    @Test func arrowsAndActionKeysMatchTheMac() {
        #expect(key(.keyboardUpArrow) == .arrow(.up))
        #expect(key(.keyboardRightArrow) == .arrow(.right))
        #expect(key(.keyboardSpacebar, " ") == .pick)
        #expect(key(.keypadEnter, "\r") == .pick)
        #expect(key(.keyboardEscape) == .drop)
    }

    @Test func shortcutsTheMacMenuOwns() {
        #expect(key(.keyboardZ, "z", .command) == .undo)
        #expect(key(.keyboardZ, "z", [.command, .shift]) == nil)
        #expect(key(.keyboardH, "h", [.command, .shift]) == .hint)
        #expect(key(.keyboardH, "h", .command) == nil, "⌘H alone is not Hint")
        #expect(key(.keyboard1, "1", .command) == nil)
    }

    @Test func otherModifiersAndStrayKeysPassThrough() {
        #expect(key(.keyboardUpArrow, "", .control) == nil)
        #expect(key(.keyboardSpacebar, " ", .alternate) == nil)
        #expect(key(.keyboardQ, "q") == nil)
    }

    @Test func repeating() {
        // An arrow with an island picked up draws a bridge; nothing repeats.
        #expect(!BoardKey.arrow(.left).repeats)
    }
}
#endif
