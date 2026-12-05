import XCTest

final class ShopOrientationTests: XCTestCase {
  @MainActor
  func testOrderSurvivesTabletRotation() throws {
    let app = XCUIApplication()
    XCUIDevice.shared.orientation = .landscapeLeft
    app.launch()

    XCTAssertGreaterThan(app.frame.width, app.frame.height)

    let order = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Can I have")).firstMatch
    XCTAssertTrue(order.waitForExistence(timeout: 5))
    let sentence = order.label
    capture("iPad 横屏")

    XCUIDevice.shared.orientation = .portrait
    let portrait = NSPredicate { _, _ in app.frame.height > app.frame.width }
    expectation(for: portrait, evaluatedWith: app)
    waitForExpectations(timeout: 8)
    XCTAssertEqual(order.label, sentence)
    XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "点按重听订单")).firstMatch.exists)
    capture("iPad 竖屏")
  }

  @MainActor
  private func capture(_ name: String) {
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
