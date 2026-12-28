import XCTest

@testable import WidgetLogic

/// Which picture a home screen widget shows — the app's or the one it fetched — and how it
/// reads the app's settings (`WidgetChoice.swift`). `swift test` in `app/ios/HiwiskiWidgets`.
class WidgetChoiceTests: XCTestCase {
  // Named with its module: on the Mac the SDK has an old QuickDraw `Picture` of its own.
  private struct Fake: WidgetLogic.Picture, Equatable {
    var config: KindConfig
    var position: Int64
    var saved: Date
    var isPending = false
  }

  private let groceries = KindConfig(listId: "groceries")

  func testTheNewerPositionWins() {
    let app = Fake(config: groceries, position: 40, saved: Date(timeIntervalSince1970: 2_000))
    let server = Fake(config: groceries, position: 41, saved: Date(timeIntervalSince1970: 1_000))

    XCTAssertEqual(choose(groceries, app: app, server: server), server)
    XCTAssertEqual(choose(groceries, app: server, server: app), server)
  }

  func testTheAppsPictureWinsWhileAChangeWaitsToBeSent() {
    let app = Fake(config: groceries, position: 40, saved: Date(timeIntervalSince1970: 1_000), isPending: true)
    let server = Fake(config: groceries, position: 45, saved: Date(timeIntervalSince1970: 2_000))

    XCTAssertEqual(choose(groceries, app: app, server: server), app)
  }

  func testAtTheSamePositionTheLaterOneWins() {
    let app = Fake(config: groceries, position: 40, saved: Date(timeIntervalSince1970: 1_000))
    let server = Fake(config: groceries, position: 40, saved: Date(timeIntervalSince1970: 1_500))

    XCTAssertEqual(choose(groceries, app: app, server: server), server)
  }

  func testAPictureForOtherSettingsDoesNotCount() {
    let other = Fake(config: KindConfig(listId: "chores"), position: 40, saved: Date())

    XCTAssertNil(choose(groceries, app: other, server: nil))
  }

  func testTheSettingsReadWhatIsSetUpAndSkipTheRest() {
    let configs = parseConfigs(
      #"{"agenda":{"calendarIds":[],"days":3},"kanban":{"listId":"b","columnId":"c"},"weather":{"city":"Berlin"},"tasks":"broken"}"#
    )

    XCTAssertEqual(configs, [.agenda: KindConfig(days: 3), .kanban: KindConfig(listId: "b", columnId: "c")])
  }

  func testTheAppsTimestampsRead() {
    XCTAssertNotNil(parseInstant("2026-11-12T19:00:00.000Z"))
    XCTAssertNotNil(parseInstant("2026-11-12T19:00:00Z"))
  }

  // A tap on an event opened the calendar, where it had to be found again.
  func testATapOnAnEventOpensThatOccurrence() {
    XCTAssertEqual(
      eventLink(eventId: "33333333-3333-3333-3333-333333333333", start: "2026-12-28T22:00"),
      URL(string: "hiwiski://widget/calendar/event/33333333-3333-3333-3333-333333333333?at=2026-12-28T22:00"))
  }

  // After the phone's setting the widget showed "10:00 PM" beside the app's "22:00".
  func testTimesReadAsInTheApp() {
    let berlin = TimeZone(identifier: "Europe/Berlin")!
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = berlin
    let evening = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 22))!
    let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 7, minute: 5))!
    XCTAssertEqual(clock(evening, in: berlin), "22:00")
    XCTAssertEqual(clock(morning, in: berlin), "07:05")
  }
}
