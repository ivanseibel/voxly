import XCTest
@testable import VoxlyApp

/// A fixed Gregorian/UTC calendar and hand-built reference dates keep grouping and search
/// behavior independent of the machine's locale, timezone, and the real current time.
final class HistoryPresentationTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    private func entry(final: String = "final", raw: String = "raw", createdAt: Date) -> HistoryEntry {
        HistoryEntry(rawText: raw, finalText: final, mode: "Clean text", language: .automatic, createdAt: createdAt, insertion: .inserted)
    }

    // MARK: - filteredEntries

    func testFiltersByFinalTextCaseInsensitive() {
        let a = entry(final: "Hello World", raw: "irrelevant", createdAt: date(2026, 1, 1))
        let b = entry(final: "Goodbye", raw: "irrelevant", createdAt: date(2026, 1, 1))
        XCTAssertEqual(HistoryPresentation.filteredEntries([a, b], query: "hello"), [a])
    }

    func testFiltersByRawTextCaseInsensitive() {
        let a = entry(final: "unrelated", raw: "Contains Keyword Here", createdAt: date(2026, 1, 1))
        let b = entry(final: "unrelated", raw: "nothing", createdAt: date(2026, 1, 1))
        XCTAssertEqual(HistoryPresentation.filteredEntries([a, b], query: "KEYWORD"), [a])
    }

    func testEmptyQueryReturnsAllEntries() {
        let a = entry(createdAt: date(2026, 1, 1))
        let b = entry(createdAt: date(2026, 1, 2))
        XCTAssertEqual(HistoryPresentation.filteredEntries([a, b], query: ""), [a, b])
    }

    func testWhitespaceOnlyQueryReturnsAllEntries() {
        let a = entry(createdAt: date(2026, 1, 1))
        let b = entry(createdAt: date(2026, 1, 2))
        XCTAssertEqual(HistoryPresentation.filteredEntries([a, b], query: "   "), [a, b])
    }

    func testNoMatchesReturnsEmpty() {
        let a = entry(final: "alpha", raw: "beta", createdAt: date(2026, 1, 1))
        XCTAssertEqual(HistoryPresentation.filteredEntries([a], query: "zzz"), [])
    }

    // MARK: - groupedByDay

    func testEmptyGroupingProducesNoGroups() {
        XCTAssertTrue(HistoryPresentation.groupedByDay([], calendar: calendar).isEmpty)
    }

    func testNewestDayFirstRegardlessOfInputOrder() {
        let middle = entry(createdAt: date(2026, 1, 2))
        let newest = entry(createdAt: date(2026, 1, 5))
        let oldest = entry(createdAt: date(2026, 1, 1))
        let groups = HistoryPresentation.groupedByDay([middle, newest, oldest], calendar: calendar)
        XCTAssertEqual(groups.map(\.day), [date(2026, 1, 5, 0, 0, 0), date(2026, 1, 2, 0, 0, 0), date(2026, 1, 1, 0, 0, 0)])
    }

    func testNewestEntryFirstWithinGroupRegardlessOfInputOrder() {
        let earlier = entry(final: "first", createdAt: date(2026, 1, 1, 8))
        let later = entry(final: "second", createdAt: date(2026, 1, 1, 20))
        let groups = HistoryPresentation.groupedByDay([earlier, later], calendar: calendar)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].entries.map(\.finalText), ["second", "first"])
    }

    func testCalendarDayBoundarySplitsGroups() {
        let endOfDay = entry(final: "endOfDay", createdAt: date(2026, 1, 1, 23, 59, 59))
        let startOfNextDay = entry(final: "startOfNextDay", createdAt: date(2026, 1, 2, 0, 0, 1))
        let groups = HistoryPresentation.groupedByDay([endOfDay, startOfNextDay], calendar: calendar)
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(groups[0].entries.map(\.finalText), ["startOfNextDay"])
        XCTAssertEqual(groups[1].entries.map(\.finalText), ["endOfDay"])
    }

    // MARK: - dayHeaderTitle

    func testDayHeaderTitleIsTodayForSameCalendarDayAsNow() {
        let now = date(2026, 1, 5, 9)
        XCTAssertEqual(HistoryPresentation.dayHeaderTitle(for: date(2026, 1, 5, 23), now: now, calendar: calendar), "Today")
    }

    func testDayHeaderTitleIsYesterdayForPriorCalendarDay() {
        let now = date(2026, 1, 5, 9)
        XCTAssertEqual(HistoryPresentation.dayHeaderTitle(for: date(2026, 1, 4, 0, 0, 1), now: now, calendar: calendar), "Yesterday")
    }

    /// Deliberately avoids asserting an exact localized string, since that varies by locale/OS; only checks the fallback path is taken.
    func testDayHeaderTitleFallsBackToDateForOlderDays() {
        let now = date(2026, 1, 5, 9)
        let title = HistoryPresentation.dayHeaderTitle(for: date(2026, 1, 1), now: now, calendar: calendar)
        XCTAssertNotEqual(title, "Today")
        XCTAssertNotEqual(title, "Yesterday")
        XCTAssertFalse(title.isEmpty)
    }
}
