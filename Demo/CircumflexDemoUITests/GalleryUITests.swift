import XCTest

/// Opens the finished pages, and those with moving text, and checks that they're all there.
@MainActor
final class GalleryUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws { XCUIDevice.shared.orientation = .portrait }

    func testStillWater() { check("koi", item: "carp") }
    func testTheWhale() { check("whale", item: "whale") }
    func testTheTwentySeventhLetter() { check("ampersand", item: "ampersand") }
    func testWhatTheWoodRemembers() { check("violin", item: "violin") }
    func testArch() { check("arch", item: "shoe") }
    func testWeChooseToGoToTheMoon() { check("moon", item: "moon") }
    func testDownTheRabbitHole() { check("alice", item: "watch") }
    func testTheParisCourant() { check("courant", item: "balloon") }
    func testTheSpectacles() { check("room", item: "glasses") }
    func testTheTelegram() { check("changes", item: "cable") }
    func testHowDoILoveThee() { check("scaling", item: "heart") }
    func testTheOwlAndThePussyCat() { check("words", item: "read") }

    /// The carp swims by itself, and stops when it's taken hold of.
    func testTheCarpSwimsUntilItIsTouched() {
        app.launchArguments = ["-page", "koi"]
        app.launch()
        let carp = item("carp")
        XCTAssertTrue(carp.waitForExistence(timeout: 20))
        let start = carp.frame
        let hasSwum = NSPredicate { _, _ in
            MainActor.assumeIsolated { hypot(carp.frame.midX - start.midX, carp.frame.midY - start.midY) > 40 }
        }
        let swims = expectation(for: hasSwum, evaluatedWith: nil)
        wait(for: [swims], timeout: 15)

        app.buttons["Pause"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5))
        let place = carp.frame
        carp.tap()
        XCTAssertEqual(carp.frame, place, "It swam on")
    }

    /// The page has everything on it, and there's room for all of its text.
    private func check(_ page: String, item id: String) {
        app.launchArguments = ["-page", page, "-animations", "NO"]
        app.launch()
        XCTAssertTrue(item(id).waitForExistence(timeout: 20), "There's no \(id) on the page")
        let overset = app.descendants(matching: .any).matching(NSPredicate(format: "value == %@", "Some of the text doesn't fit"))
        XCTAssertEqual(overset.count, 0, "Some of the text has no room")

        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = page
        picture.lifetime = .keepAlways
        add(picture)
    }

    private func item(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
}
