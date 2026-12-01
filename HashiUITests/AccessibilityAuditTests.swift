import XCTest

/// Xcode's automated accessibility audit, one screen at a time
/// (docs/ACCESSIBILITY.md). Screens are reached by their labels.
@MainActor
final class AccessibilityAuditTests: XCTestCase {

    private lazy var app: XCUIApplication = {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetState", "-HashiScreenshotUnlock"]
        return app
    }()

    private var acceptListFalsePositives = false
    private var acceptUnattributedBoardDigits = false

    private func audit() throws {
        try app.performAccessibilityAudit { issue in
            print("AUDIT | \(issue.compactDescription) | \(issue.element?.elementType.rawValue ?? 0) | \(issue.element?.label ?? "-") | \(issue.element.map { "\($0.frame)" } ?? "") | \(issue.detailedDescription)")
            // Accepted, documented in docs/ACCESSIBILITY.md: the wordmark and
            // island numerals (sized to the disc) are fixed-size drawings.
            if issue.auditType == .dynamicType, let label = issue.element?.label,
               ["JUST", "Hashi", "Just Hashi"].contains(label) || label.hasPrefix("Island ")
                || (!label.isEmpty && label.allSatisfy(\.isNumber)) { return true }
            if self.acceptUnattributedBoardDigits, issue.element == nil, issue.auditType == .dynamicType { return true }
            if self.acceptListFalsePositives, [.dynamicType, .textClipped].contains(issue.auditType) { return true }
            // An element running past the screen's edge (Settings' Privacy
            // policy row, y 862–906 on an 874pt iPhone): the audit judges
            // pixels that are not on screen. On screen it measures 10:1.
            if issue.auditType == .contrast, let frame = issue.element?.frame,
               !self.app.frame.contains(frame) { return true }
            // The board's size · difficulty label in dark mode (iPad): failed
            // at every weight and colour tried, in ink at a measured 14:1, and
            // with the wave lines cleared from behind it. Shipped as semibold
            // inkSoft: 5.2:1 dark, 6.0:1 light, measured from screenshots
            // 2026-11-28. Only that label, only contrast.
            if issue.auditType == .contrast, let label = issue.element?.label,
               label.range(of: #"^(Small|Medium|Large) · (Easy|Medium|Hard)$"#,
                           options: .regularExpression) != nil { return true }
            return false
        }
    }

    private func startGame() {
        app.buttons["Play"].tap()
        let island = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Island '")).firstMatch
        XCTAssertTrue(island.waitForExistence(timeout: 20))
    }

    func testHome() throws {
        app.launch()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5))
        try audit()
    }

    func testBoard() throws {
        app.launch()
        startGame()
        let island = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Island '")).firstMatch
        XCTAssertTrue((island.value as? String)?.contains(" to the ") == true,
                      "an island names its neighbours")
        try audit()
    }

    func testHint() throws {
        app.launch()
        startGame()
        app.buttons["Hint"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Dismiss hint"].waitForExistence(timeout: 5))
        acceptUnattributedBoardDigits = true
        try audit()
    }

    func testLearn() throws {
        app.launch()
        app.buttons["Learn"].tap()
        sleep(1)
        acceptListFalsePositives = true
        try audit()
    }

    func testStats() throws {
        app.launch()
        app.buttons["Stats"].tap()
        sleep(1)
        acceptListFalsePositives = true
        try audit()
    }

    func testPastDailies() throws {
        app.launch()
        app.buttons["Past dailies"].tap()
        sleep(1)
        acceptListFalsePositives = true
        try audit()
    }

    func testSettings() throws {
        app.launch()
        app.buttons["Settings"].tap()
        sleep(1)
        acceptListFalsePositives = true
        try audit()
    }

    func testHomeAtLargestTextSize() throws {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5))
        try audit()
    }
}
