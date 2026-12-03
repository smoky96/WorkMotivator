import XCTest
@testable import WorkMotivatorCore

final class WorkMotivatorCoreTests: XCTestCase {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        c.locale = Locale(identifier: "zh_CN")
        c.firstWeekday = 2
        return c
    }

    private func makeDate(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10, _ min: Int = 0, _ s: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
    }

    func test2026HolidaysAndMakeupWorkdays() {
        let settings = AppSettings()

        // 2026-02-14 is Saturday, makeup workday for Spring Festival
        let feb14 = WorkCalculator.dayInfo(for: makeDate(2026, 2, 14), settings: settings, calendar: cal)
        XCTAssertEqual(feb14.base, .work)
        XCTAssertEqual(feb14.reason, .makeup)
        XCTAssertEqual(feb14.holidayName, "春节")

        // 2026-02-15 is Spring Festival holiday off
        let feb15 = WorkCalculator.dayInfo(for: makeDate(2026, 2, 15), settings: settings, calendar: cal)
        XCTAssertEqual(feb15.base, .rest)
        XCTAssertEqual(feb15.reason, .holiday)
        XCTAssertEqual(feb15.holidayName, "春节")

        // 2026-10-01 is National Day off
        let oct1 = WorkCalculator.dayInfo(for: makeDate(2026, 10, 1), settings: settings, calendar: cal)
        XCTAssertEqual(oct1.base, .rest)
        XCTAssertEqual(oct1.holidayName, "国庆")

        // 2026-10-10 is Saturday makeup workday
        let oct10 = WorkCalculator.dayInfo(for: makeDate(2026, 10, 10), settings: settings, calendar: cal)
        XCTAssertEqual(oct10.base, .work)
        XCTAssertEqual(oct10.reason, .makeup)
    }

    func test2028FallbackHolidays() {
        let settings = AppSettings()

        let jan1 = WorkCalculator.dayInfo(for: makeDate(2028, 1, 1), settings: settings, calendar: cal)
        XCTAssertEqual(jan1.base, .rest)
        XCTAssertEqual(jan1.holidayName, "元旦")
        XCTAssertTrue(jan1.tableMissing)

        let spring = WorkCalculator.dayInfo(for: makeDate(2028, 1, 26), settings: settings, calendar: cal)
        XCTAssertEqual(spring.base, .rest)
        XCTAssertEqual(spring.holidayName, "春节")
    }

    func testDayMarksOverrideHolidaysAndWeekends() {
        var settings = AppSettings()
        settings.dayMarks["2026-10-01"] = .work
        settings.dayMarks["2026-12-03"] = .paidLeave
        settings.dayMarks["2026-12-04"] = .unpaidLeave

        let oct1 = WorkCalculator.dayInfo(for: makeDate(2026, 10, 1), settings: settings, calendar: cal)
        XCTAssertEqual(oct1.base, .work)
        XCTAssertEqual(oct1.reason, .override)

        let paid = WorkCalculator.snapshot(at: makeDate(2026, 12, 3, 14, 0), settings: settings, calendar: cal)
        XCTAssertEqual(paid.status, .paidLeave)
        XCTAssertEqual(paid.earned, paid.dailyWage, accuracy: 0.0001)

        let unpaid = WorkCalculator.snapshot(at: makeDate(2026, 12, 4, 14, 0), settings: settings, calendar: cal)
        XCTAssertEqual(unpaid.status, .unpaidLeave)
        XCTAssertEqual(unpaid.earned, 0, accuracy: 0.0001)
    }

    func testWageModesActualVsFixed2175() {
        var actualSettings = AppSettings(monthlySalary: 21750, wageMode: .actualWorkdays)
        let actual = WorkCalculator.dailyWage(year: 2026, month: 12, settings: actualSettings, calendar: cal)
        // Dec 2026 has 31 days: Dec 1 is Tue. Weekends: 5,6, 12,13, 19,20, 26,27 (8 days) -> 23 workdays
        XCTAssertEqual(actual.workdays, 23)
        XCTAssertEqual(actual.dailyWage, 21750.0 / 23.0, accuracy: 0.001)

        actualSettings.wageMode = .fixed2175
        let fixed = WorkCalculator.dailyWage(year: 2026, month: 12, settings: actualSettings, calendar: cal)
        XCTAssertEqual(fixed.workdays, 23)
        XCTAssertEqual(fixed.dailyWage, 1000.0, accuracy: 0.001)
    }

    func testWorkdayTimelineAndLunchSubtraction() {
        let settings = AppSettings(
            monthlySalary: 10000,
            wageMode: .fixed2175,
            startMinutes: 9 * 60,       // 09:00
            endMinutes: 18 * 60,        // 18:00
            lunchEnabled: true,
            lunchStartMinutes: 12 * 60, // 12:00
            lunchEndMinutes: 13 * 60    // 13:00 -> 8h total = 28800s
        )
        let daily = 10000.0 / 21.75

        // 08:30 -> beforeWork
        let before = WorkCalculator.snapshot(at: makeDate(2026, 12, 3, 8, 30), settings: settings, calendar: cal)
        XCTAssertEqual(before.status, .beforeWork)
        XCTAssertEqual(before.earned, 0, accuracy: 0.0001)
        XCTAssertEqual(before.remainSec, 1800, accuracy: 0.5)

        // 11:00 -> working (2h of 8h = 25%)
        let morning = WorkCalculator.snapshot(at: makeDate(2026, 12, 3, 11, 0), settings: settings, calendar: cal)
        XCTAssertEqual(morning.status, .working)
        XCTAssertEqual(morning.workedSec, 7200, accuracy: 0.5)
        XCTAssertEqual(morning.totalSec, 28800, accuracy: 0.5)
        XCTAssertEqual(morning.earned, daily * 0.25, accuracy: 0.01)
        XCTAssertGreaterThan(morning.ratePerSec, 0)

        // 12:30 -> lunch (worked 3h of 8h, ratePerSec == 0, resume in 30m)
        let lunch = WorkCalculator.snapshot(at: makeDate(2026, 12, 3, 12, 30), settings: settings, calendar: cal)
        XCTAssertEqual(lunch.status, .lunch)
        XCTAssertEqual(lunch.workedSec, 10800, accuracy: 0.5)
        XCTAssertEqual(lunch.ratePerSec, 0, accuracy: 0.0001)
        XCTAssertEqual(lunch.resumeInSec ?? -1, 1800, accuracy: 0.5)
        XCTAssertEqual(lunch.earned, daily * (3.0 / 8.0), accuracy: 0.01)

        // 18:30 -> afterWork
        let after = WorkCalculator.snapshot(at: makeDate(2026, 12, 3, 18, 30), settings: settings, calendar: cal)
        XCTAssertEqual(after.status, .afterWork)
        XCTAssertEqual(after.earned, daily, accuracy: 0.001)
        XCTAssertEqual(after.progressPercentInt, 100)
    }

    func testMonthCumulativeExcludesUnpaidLeave() {
        var settings = AppSettings(monthlySalary: 21750, wageMode: .fixed2175)
        // Dec 1 (Tue), Dec 2 (Wed unpaid), Dec 3 (Thu after work)
        settings.dayMarks["2026-12-02"] = .unpaidLeave
        let snap = WorkCalculator.snapshot(at: makeDate(2026, 12, 3, 19, 0), settings: settings, calendar: cal)
        // Dec 1 (1000) + Dec 2 (0 unpaid) + Dec 3 (1000) = 2000
        XCTAssertEqual(snap.monthTotal, 2000.0, accuracy: 0.01)
    }

    func testCustomWeeklyWorkdays() {
        var settings = AppSettings()
        // Single-rest (Mon-Sat working)
        settings.workWeekdays = [2, 3, 4, 5, 6, 7]
        // 2026-12-05 is Saturday
        let sat = WorkCalculator.dayInfo(for: makeDate(2026, 12, 5), settings: settings, calendar: cal)
        XCTAssertEqual(sat.base, .work)
        // 2026-12-06 is Sunday
        let sun = WorkCalculator.dayInfo(for: makeDate(2026, 12, 6), settings: settings, calendar: cal)
        XCTAssertEqual(sun.base, .rest)
    }

    func testPaydayCountdownAcrossMonthAndShortFeb() {
        var settings = AppSettings()
        // On Feb 29, 2024 with payday = 31 -> clamps to Feb 29 -> 0 days
        settings.payday = .fixedDay(31)
        let leapDay = WorkCalculator.paydayInDays(from: makeDate(2024, 2, 29), settings: settings, calendar: cal)
        XCTAssertEqual(leapDay, 0)

        // On Feb 28, 2026 with payday = 15 -> next payday is Mar 15 -> 15 days
        settings.payday = .fixedDay(15)
        let nextMonth = WorkCalculator.paydayInDays(from: makeDate(2026, 2, 28), settings: settings, calendar: cal)
        XCTAssertEqual(nextMonth, 15)
    }

    func testPaydayLastWorkday() {
        var settings = AppSettings()
        settings.payday = .lastWorkday

        // May 2026: May 31 is Sun, May 30 is Sat -> last workday is May 29 (Fri)
        let mayLast = WorkCalculator.paydayDate(year: 2026, month: 5, settings: settings, calendar: cal)
        XCTAssertEqual(mayLast.map { WorkCalculator.dateKey(for: $0, calendar: cal) }, "2026-05-29")

        // On May 29 -> 0 days
        XCTAssertEqual(WorkCalculator.paydayInDays(from: makeDate(2026, 5, 29), settings: settings, calendar: cal), 0)

        // On May 30 (Sat, after May's last workday) -> June 2026 last workday is Jun 30 (Tue) -> 31 days
        XCTAssertEqual(WorkCalculator.paydayInDays(from: makeDate(2026, 5, 30), settings: settings, calendar: cal), 31)

        // Respect manual override: marking May 29 as rest shifts last workday to May 28
        settings.dayMarks["2026-05-29"] = .rest
        let overridden = WorkCalculator.paydayDate(year: 2026, month: 5, settings: settings, calendar: cal)
        XCTAssertEqual(overridden.map { WorkCalculator.dateKey(for: $0, calendar: cal) }, "2026-05-28")
    }

    func testPaydayRuleCodableBackwardsCompatibility() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        // Legacy integer payday
        let legacyJSON = """
        {
          "monthlySalary": 15000,
          "wageMode": "actualWorkdays",
          "startMinutes": 540,
          "endMinutes": 1080,
          "lunchEnabled": true,
          "lunchStartMinutes": 720,
          "lunchEndMinutes": 810,
          "workWeekdays": [2, 3, 4, 5, 6],
          "payday": 15,
          "dayMarks": {},
          "cheers": ["加油"],
          "menuBarMode": "liveEarned",
          "accentTheme": "jade",
          "appearanceMode": "system",
          "showLunar": true,
          "showCardProgress": true,
          "showCardMetrics": true,
          "showCardDate": true,
          "showCardPayday": true,
          "showCardCheer": true,
          "notifications": {
            "lunchStartEnabled": false,
            "beforeOffWorkEnabled": true,
            "offWorkEnabled": true,
            "paydayEnabled": true
          }
        }
        """.data(using: .utf8)!
        let decodedLegacy = try decoder.decode(AppSettings.self, from: legacyJSON)
        XCTAssertEqual(decodedLegacy.payday, .fixedDay(15))

        // Null payday
        let nullJSON = String(data: legacyJSON, encoding: .utf8)!
            .replacingOccurrences(of: "\"payday\": 15", with: "\"payday\": null")
            .data(using: .utf8)!
        let decodedNull = try decoder.decode(AppSettings.self, from: nullJSON)
        XCTAssertNil(decodedNull.payday)

        // LastWorkday round-trip
        var lastSettings = AppSettings()
        lastSettings.payday = .lastWorkday
        let encoded = try encoder.encode(lastSettings)
        let decodedLast = try decoder.decode(AppSettings.self, from: encoded)
        XCTAssertEqual(decodedLast.payday, .lastWorkday)
    }

    func testLunarFormatterAndMoneyParts() {
        let lunar = LunarFormatter.fullLabel(for: makeDate(2026, 12, 3), timeZone: cal.timeZone)
        XCTAssertTrue(lunar.hasPrefix("农历"))

        let partsLive = WorkCalculator.formatMoneyParts(128.4567, fixedTwo: false)
        XCTAssertEqual(partsLive.head, "128.45")
        XCTAssertEqual(partsLive.tail, "67")

        let partsFixed = WorkCalculator.formatMoneyParts(128.4567, fixedTwo: true)
        XCTAssertEqual(partsFixed.head, "128.46")
        XCTAssertEqual(partsFixed.tail, "")
    }

    func testSettingsStoreRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let fileURL = tempDir.appendingPathComponent("settings.json")
        let store = SettingsStore(fileURL: fileURL)

        var settings = AppSettings()
        settings.monthlySalary = 28500
        settings.wageMode = .fixed2175
        settings.accentTheme = .cobalt
        settings.menuBarMode = .countdown
        settings.dayMarks["2026-12-03"] = .paidLeave

        try store.save(settings)
        let loaded = store.load()
        XCTAssertEqual(loaded, settings)
    }

    func testMilestoneEvaluatorAccuracy() {
        var settings = AppSettings(
            monthlySalary: 50000,
            wageMode: .actualWorkdays,
            startMinutes: 11 * 60,     // 11:00
            endMinutes: 21 * 60,       // 21:00
            lunchEnabled: true,
            lunchStartMinutes: 12 * 60,
            lunchEndMinutes: 14 * 60,
            payday: .lastWorkday
        )
        settings.notifications = NotificationSettings(
            lunchStartEnabled: true,
            beforeOffWorkEnabled: true,
            offWorkEnabled: true,
            paydayEnabled: true
        )

        // At 18:00:00 (user's old off-work time) -> MUST NOT fire anything!
        let at18 = MilestoneEvaluator.dueEvents(at: makeDate(2026, 12, 3, 18, 0, 0), settings: settings, firedKeys: [], calendar: cal)
        XCTAssertTrue(at18.isEmpty)

        // At 20:45:05 -> fires .preoff only
        let at2045 = MilestoneEvaluator.dueEvents(at: makeDate(2026, 12, 3, 20, 45, 5), settings: settings, firedKeys: [], calendar: cal)
        XCTAssertEqual(at2045.map(\.key), ["2026-12-03.preoff"])

        // At 21:00:05 -> fires .off with live daily wage (50000 / 23 = 2173.91)
        let at2100 = MilestoneEvaluator.dueEvents(at: makeDate(2026, 12, 3, 21, 0, 5), settings: settings, firedKeys: [], calendar: cal)
        XCTAssertEqual(at2100.map(\.key), ["2026-12-03.off"])
        XCTAssertTrue(at2100.first?.body.contains("¥2,173.91") == true)

        // Already fired -> must not re-fire
        let refire = MilestoneEvaluator.dueEvents(
            at: makeDate(2026, 12, 3, 21, 0, 20),
            settings: settings,
            firedKeys: ["2026-12-03.off"],
            calendar: cal
        )
        XCTAssertTrue(refire.isEmpty)

        // Outside 2-minute window (21:05:00) -> must not fire retroactively
        let late = MilestoneEvaluator.dueEvents(at: makeDate(2026, 12, 3, 21, 5, 0), settings: settings, firedKeys: [], calendar: cal)
        XCTAssertTrue(late.isEmpty)

        // On rest day (Sat 2026-12-05) -> must not fire workday milestones
        let weekend = MilestoneEvaluator.dueEvents(at: makeDate(2026, 12, 5, 21, 0, 5), settings: settings, firedKeys: [], calendar: cal)
        XCTAssertTrue(weekend.isEmpty)

        // On payday (2026-12-31 with .lastWorkday) at 09:30:10 -> fires .payday
        let payday = MilestoneEvaluator.dueEvents(at: makeDate(2026, 12, 31, 9, 30, 10), settings: settings, firedKeys: [], calendar: cal)
        XCTAssertEqual(payday.map(\.key), ["2026-12-31.payday"])
    }
}
