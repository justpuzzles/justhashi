import XCTest

/// A hardware keyboard on iPhone and iPad, end to end: keys draw a bridge,
/// ⌘Z takes it back, ⇧⌘H asks for a hint. The mapping has unit tests; what
/// broke in Just Kakuro was delivery, which only a running app shows.
@MainActor
final class KeyboardUITests: XCTestCase {
    func testKeysDrawABridgeAndCommandZTakesItBack() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetState", "-HashiOpenGame"]
        app.launch()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 15))
        XCTAssertFalse(undo.isEnabled, "a fresh board has nothing to undo")

        // An arrow puts the cursor on an island, Space picks it up, and an
        // arrow draws a bridge from it. Not every direction has a neighbour,
        // so try them until one draws.
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(" ", modifierFlags: [])
        for arrow in [XCUIKeyboardKey.leftArrow, .downArrow, .rightArrow, .upArrow] where !undo.isEnabled {
            app.typeKey(arrow, modifierFlags: [])
        }
        XCTAssertTrue(undo.isEnabled, "the keys drew a bridge")

        app.typeKey("z", modifierFlags: .command)
        let undone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == false"), object: undo)
        XCTAssertEqual(XCTWaiter().wait(for: [undone], timeout: 3), .completed, "⌘Z took it back")

        XCTAssertFalse(app.buttons["Dismiss hint"].exists)
        app.typeKey("h", modifierFlags: [.command, .shift])
        XCTAssertTrue(app.buttons["Dismiss hint"].waitForExistence(timeout: 3), "⇧⌘H showed a hint")
    }
}
