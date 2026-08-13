import AppKit
import XCTest

@testable import CodexLinxDisplay

final class AppLifecycleTests: XCTestCase {
  func testSettingsAreShownForFirstLaunchAndVersionChanges() {
    XCTAssertTrue(
      LaunchVisibilityPolicy.shouldShowSettings(
        currentVersion: "0.3.1",
        lastPresentedVersion: nil
      ))
    XCTAssertTrue(
      LaunchVisibilityPolicy.shouldShowSettings(
        currentVersion: "0.3.1",
        lastPresentedVersion: "0.3.0"
      ))
    XCTAssertFalse(
      LaunchVisibilityPolicy.shouldShowSettings(
        currentVersion: "0.3.1",
        lastPresentedVersion: "0.3.1"
      ))
  }

  @MainActor
  func testStatusItemUsesAVisibleFixedWidthButton() {
    XCTAssertNotNil(NSImage(named: "MenuBarIcon"))

    let model = AppModel()
    let controller = StatusItemController(
      model: model,
      updater: FakeUpdater(),
      showSettings: {}
    )

    XCTAssertEqual(controller.statusItem.length, NSStatusItem.squareLength)
    XCTAssertTrue(controller.statusItem.isVisible)
    XCTAssertNotNil(controller.statusItem.button)
    XCTAssertNotNil(controller.statusItem.button?.image)
    XCTAssertEqual(controller.statusItem.button?.imagePosition, .imageOnly)
    XCTAssertEqual(controller.statusItem.button?.image?.size, NSSize(width: 18, height: 18))
    XCTAssertTrue(controller.statusItem.button?.image?.isTemplate ?? false)
  }
}

@MainActor
private final class FakeUpdater: UpdateChecking {
  let currentVersion = "0.3.1"

  func checkForUpdates() {}
}
