import XCTest
@testable import MATOPE

@MainActor
final class FreeDayTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))!
    }

    /// A store whose first launch was 1 January 2027, 23:00 UTC.
    private func makeStore() throws -> (UserLibraryStore, () -> Void) {
        let suite = "matope.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.set(date(1, hour: 23), forKey: "matope.firstLaunch.v1")
        return (UserLibraryStore(defaults: defaults), { defaults.removePersistentDomain(forName: suite) })
    }

    func testFirstDayIsZero() throws {
        let (store, cleanUp) = try makeStore()
        defer { cleanUp() }
        XCTAssertEqual(store.freeDayIndex(now: date(1, hour: 23), calendar: calendar), 0)
    }

    func testCountsCalendarDaysNotHours() throws {
        let (store, cleanUp) = try makeStore()
        defer { cleanUp() }
        // One hour later, but a new calendar day.
        XCTAssertEqual(store.freeDayIndex(now: date(2, hour: 0), calendar: calendar), 1)
        XCTAssertEqual(store.freeDayIndex(now: date(4), calendar: calendar), 3)
    }

    func testClockSetBeforeFirstLaunchGivesZero() throws {
        let (store, cleanUp) = try makeStore()
        defer { cleanUp() }
        XCTAssertEqual(store.freeDayIndex(now: date(1, hour: 1).addingTimeInterval(-3 * 86_400), calendar: calendar), 0)
    }

    func testSettingTheClockBackLosesNothing() throws {
        let (store, cleanUp) = try makeStore()
        defer { cleanUp() }
        store.markFreeDayAnnounced(5)
        XCTAssertEqual(store.freeDayIndex(now: date(3), calendar: calendar), 5)
    }

    func testDailyVideoCountResetsOnANewDay() throws {
        let (store, cleanUp) = try makeStore()
        defer { cleanUp() }
        store.recordRewardedVideo(now: date(2, hour: 9), calendar: calendar)
        store.recordRewardedVideo(now: date(2, hour: 22), calendar: calendar)
        XCTAssertEqual(store.videosWatchedToday(now: date(2, hour: 23), calendar: calendar), 2)
        XCTAssertEqual(store.videosWatchedToday(now: date(3, hour: 0), calendar: calendar), 0)
        store.recordRewardedVideo(now: date(3, hour: 8), calendar: calendar)
        XCTAssertEqual(store.videosWatchedToday(now: date(3, hour: 9), calendar: calendar), 1)
        XCTAssertEqual(store.rewardedVideoCount, 3)
    }

    func testPriorityUnlocksAreKeptInOrderWithoutDuplicates() throws {
        let (store, cleanUp) = try makeStore()
        defer { cleanUp() }
        store.addPriorityUnlock("00150")
        store.addPriorityUnlock("00120")
        store.addPriorityUnlock("00150")
        XCTAssertEqual(store.priorityUnlockIDs, ["00150", "00120"])
    }
}
