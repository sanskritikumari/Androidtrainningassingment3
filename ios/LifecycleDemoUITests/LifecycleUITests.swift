import XCTest

/// Drives the app through every lifecycle scenario on the iOS Simulator.
/// Step markers (with timestamps) and screenshots go to $SCREENSHOT_DIR
/// (CI passes TEST_RUNNER_SCREENSHOT_DIR). CI then merges the markers with the app's
/// own trace (Documents/lifecycle_trace.txt) into one ordered timeline.
final class LifecycleUITests: XCTestCase {

    private let app = XCUIApplication()
    private let formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private var outDir: URL? {
        ProcessInfo.processInfo.environment["SCREENSHOT_DIR"].map { URL(fileURLWithPath: $0) }
    }

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    private func step(_ text: String) {
        let line = "\(formatter.string(from: Date()))|STEP|UITest|\(text)|\n"
        guard let dir = outDir, let data = line.data(using: .utf8) else { return }
        let url = dir.appendingPathComponent("steps.txt")
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile(); handle.write(data); try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = outDir {
            try? screenshot.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
        }
    }

    private func pause(_ seconds: Double = 1.5) { usleep(UInt32(seconds * 1_000_000)) }

    func testLifecycleScenarios() {
        step("1. Cold launch")
        app.launchArguments = ["-resetTrace"]
        app.launch()
        XCTAssertTrue(app.buttons["Push Screen B"].waitForExistence(timeout: 15))
        pause()
        shot("01_launch")

        step("2. Push ScreenB onto the navigation stack (visit 1)")
        app.buttons["Push Screen B"].tap()
        XCTAssertTrue(app.navigationBars["Screen B"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["visitLabel"].label.hasPrefix("Visit #1"))
        let field = app.textFields["draftField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Hello lifecycle\n")
        pause(2.5)                       // let the stopwatch tick
        shot("02_screen_b")

        step("3. Pop back to ScreenA (draft is saved in viewWillDisappear)")
        app.navigationBars["Screen B"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Push Screen B"].waitForExistence(timeout: 10))
        pause()

        step("3b. Push ScreenB again (draft restored in viewDidLoad, visit 2)")
        app.buttons["Push Screen B"].tap()
        XCTAssertTrue(app.navigationBars["Screen B"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["draftField"].value as? String, "Hello lifecycle")
        XCTAssertTrue(app.staticTexts["visitLabel"].label.hasPrefix("Visit #2"))
        pause()
        shot("02b_screen_b_restored")

        step("3c. Pop back to ScreenA")
        app.navigationBars["Screen B"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Push Screen B"].waitForExistence(timeout: 10))
        pause()

        step("4. Present a page sheet")
        app.buttons["Present Sheet"].tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 10))
        pause()
        shot("03_sheet")

        step("5. Dismiss the page sheet")
        app.buttons["Close"].tap()
        pause()

        step("6. Present full screen")
        app.buttons["Present Full Screen"].tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 10))
        pause()
        shot("04_full_screen")

        step("7. Dismiss full screen")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Push Screen B"].waitForExistence(timeout: 10))
        pause()

        step("8. Rotate to landscape")
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(2.5)
        shot("05_landscape")

        step("9. Rotate back to portrait")
        XCUIDevice.shared.orientation = .portrait
        pause(2.5)

        step("10. Home button: app goes to the background")
        XCUIDevice.shared.press(.home)
        pause(3)

        step("11. App returns to the foreground")
        app.activate()
        XCTAssertTrue(app.buttons["Push Screen B"].waitForExistence(timeout: 15))
        pause(2)
        shot("06_after_foreground")

        step("12. App is terminated (killed, as the system does)")
        app.terminate()
        pause()

        step("13. Relaunch after the kill (data saved in sceneDidEnterBackground survived)")
        app.launchArguments = []          // keep the trace file: append to it
        app.launch()
        XCTAssertTrue(app.buttons["Push Screen B"].waitForExistence(timeout: 15))
        app.buttons["Push Screen B"].tap()
        XCTAssertTrue(app.navigationBars["Screen B"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["draftField"].value as? String, "Hello lifecycle")
        XCTAssertTrue(app.staticTexts["visitLabel"].label.hasPrefix("Visit #3"))
        pause()
        shot("07_after_relaunch")

        step("14. End")
        app.terminate()
    }
}
