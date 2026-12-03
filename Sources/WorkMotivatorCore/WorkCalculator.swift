import Foundation

public enum WorkCalculator {
    public static func gregorianCalendar(timeZone: TimeZone = .current) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.locale = Locale(identifier: "zh_CN")
        cal.firstWeekday = 2 // Monday
        return cal
    }

    public static func dateKey(for date: Date, calendar: Calendar = gregorianCalendar()) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            comps.year ?? 1970,
            comps.month ?? 1,
            comps.day ?? 1
        )
    }

    public static func validateSchedule(_ settings: AppSettings) -> ScheduleValidation {
        if !settings.monthlySalary.isFinite || settings.monthlySalary <= 0 {
            return ScheduleValidation(isValid: false, errorMessage: "月薪需大于 0")
        }
        if settings.workWeekdays.isEmpty {
            return ScheduleValidation(isValid: false, errorMessage: "请至少选择一天每周工作日")
        }
        if settings.endMinutes <= settings.startMinutes {
            return ScheduleValidation(isValid: false, errorMessage: "下班时间必须晚于上班时间")
        }
        if settings.lunchEnabled {
            if settings.lunchStartMinutes < settings.startMinutes || settings.lunchEndMinutes > settings.endMinutes {
                return ScheduleValidation(isValid: false, errorMessage: "午休时间须在上下班时间范围内")
            }
            if settings.lunchEndMinutes <= settings.lunchStartMinutes {
                return ScheduleValidation(isValid: false, errorMessage: "午休结束时间须晚于开始时间")
            }
        }
        return .valid
    }

    public static func dayInfo(
        for date: Date,
        settings: AppSettings,
        calendar: Calendar = gregorianCalendar()
    ) -> DayInfo {
        let comps = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        let weekday = comps.weekday ?? 2
        let key = String(format: "%04d-%02d-%02d", year, month, day)

        let table = CNHolidayCatalog.tables[year]
        let tableMissing = (table == nil)
        let fixedName = table == nil ? CNHolidayCatalog.fallbackHolidayName(year: year, month: month, day: day, key: key) : nil
        let holidayName = table.flatMap { $0.off[key] ?? $0.makeup[key] } ?? fixedName

        let mark = settings.dayMarks[key]
        let inTable = table.map { $0.off[key] != nil || $0.makeup[key] != nil } ?? false
        let source: DaySource = mark != nil ? .manual : (inTable ? .builtin : (fixedName != nil ? .statutory : .rule))

        if let mark {
            switch mark {
            case .work:
                return DayInfo(base: .work, leave: nil, reason: .override, tableMissing: tableMissing, holidayName: holidayName, source: source)
            case .rest:
                return DayInfo(base: .rest, leave: nil, reason: .override, tableMissing: tableMissing, holidayName: holidayName, source: source)
            case .paidLeave:
                return DayInfo(base: .work, leave: .paid, reason: .override, tableMissing: tableMissing, holidayName: holidayName, source: source)
            case .unpaidLeave:
                return DayInfo(base: .work, leave: .unpaid, reason: .override, tableMissing: tableMissing, holidayName: holidayName, source: source)
            }
        }

        if let table {
            if table.makeup[key] != nil {
                return DayInfo(base: .work, leave: nil, reason: .makeup, tableMissing: false, holidayName: holidayName, source: source)
            }
            if table.off[key] != nil {
                return DayInfo(base: .rest, leave: nil, reason: .holiday, tableMissing: false, holidayName: holidayName, source: source)
            }
        }

        if fixedName != nil {
            return DayInfo(base: .rest, leave: nil, reason: .holiday, tableMissing: tableMissing, holidayName: holidayName, source: source)
        }

        if !settings.workWeekdays.contains(weekday) {
            return DayInfo(base: .rest, leave: nil, reason: .weekend, tableMissing: tableMissing, holidayName: holidayName, source: source)
        }

        return DayInfo(base: .work, leave: nil, reason: .weekday, tableMissing: tableMissing, holidayName: holidayName, source: source)
    }

    public static func workdaysInMonth(
        year: Int,
        month: Int,
        settings: AppSettings,
        calendar: Calendar = gregorianCalendar()
    ) -> Int {
        guard let monthStart = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: monthStart) else {
            return 0
        }
        var count = 0
        for day in range {
            if let date = calendar.date(from: DateComponents(year: year, month: month, day: day)),
               dayInfo(for: date, settings: settings, calendar: calendar).base == .work {
                count += 1
            }
        }
        return count
    }

    public static func dailyWage(
        year: Int,
        month: Int,
        settings: AppSettings,
        calendar: Calendar = gregorianCalendar()
    ) -> (workdays: Int, dailyWage: Double) {
        let workdays = workdaysInMonth(year: year, month: month, settings: settings, calendar: calendar)
        guard settings.monthlySalary.isFinite, settings.monthlySalary > 0 else {
            return (workdays, 0)
        }
        switch settings.wageMode {
        case .actualWorkdays:
            let daily = workdays > 0 ? settings.monthlySalary / Double(workdays) : 0
            return (workdays, daily)
        case .fixed2175:
            return (workdays, settings.monthlySalary / 21.75)
        }
    }

    public static func nextWorkdayInDays(
        from date: Date,
        settings: AppSettings,
        calendar: Calendar = gregorianCalendar()
    ) -> Int? {
        let startOfDay = calendar.startOfDay(for: date)
        for offset in 1...366 {
            guard let candidate = calendar.date(byAdding: .day, value: offset, to: startOfDay) else { continue }
            if dayInfo(for: candidate, settings: settings, calendar: calendar).base == .work {
                return offset
            }
        }
        return nil
    }

    public static func paydayDate(
        year: Int,
        month: Int,
        settings: AppSettings,
        calendar: Calendar = gregorianCalendar()
    ) -> Date? {
        guard let rule = settings.payday,
              let first = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let daysInMonth = calendar.range(of: .day, in: .month, for: first)?.count else {
            return nil
        }

        switch rule {
        case .fixedDay(let day):
            guard (1...31).contains(day) else { return nil }
            let clamped = min(day, daysInMonth)
            return calendar.date(from: DateComponents(year: year, month: month, day: clamped))
        case .lastWorkday:
            for d in stride(from: daysInMonth, through: 1, by: -1) {
                if let candidate = calendar.date(from: DateComponents(year: year, month: month, day: d)),
                   dayInfo(for: candidate, settings: settings, calendar: calendar).base == .work {
                    return candidate
                }
            }
            return nil
        }
    }

    public static func paydayInDays(
        from date: Date,
        settings: AppSettings,
        calendar: Calendar = gregorianCalendar()
    ) -> Int? {
        guard settings.payday != nil else { return nil }
        let today = calendar.startOfDay(for: date)
        let comps = calendar.dateComponents([.year, .month], from: today)
        guard let year = comps.year, let month = comps.month else { return nil }

        if let thisMonthTarget = paydayDate(year: year, month: month, settings: settings, calendar: calendar) {
            let diff = calendar.dateComponents([.day], from: today, to: thisMonthTarget).day ?? 0
            if diff >= 0 {
                return diff
            }
        }

        guard let monthStart = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else {
            return nil
        }
        for offset in 1...12 {
            guard let nextMonthBase = calendar.date(byAdding: .month, value: offset, to: monthStart) else { continue }
            let nc = calendar.dateComponents([.year, .month], from: nextMonthBase)
            guard let ny = nc.year, let nm = nc.month,
                  let nextTarget = paydayDate(year: ny, month: nm, settings: settings, calendar: calendar) else {
                continue
            }
            if let diff = calendar.dateComponents([.day], from: today, to: nextTarget).day, diff >= 0 {
                return diff
            }
        }
        return nil
    }

    private static func overlap(_ a1: Double, _ a2: Double, _ b1: Double, _ b2: Double) -> Double {
        max(0, min(a2, b2) - max(a1, b1))
    }

    public static func snapshot(
        at now: Date,
        settings: AppSettings,
        calendar: Calendar = gregorianCalendar()
    ) -> WorkSnapshot {
        let info = dayInfo(for: now, settings: settings, calendar: calendar)
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: now)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1

        let s = Double(settings.startMinutes) * 60.0
        let e = Double(settings.endMinutes) * 60.0
        let scheduleOk = e > s

        var ls = Double(settings.lunchStartMinutes) * 60.0
        var le = Double(settings.lunchEndMinutes) * 60.0
        let lunchOk = settings.lunchEnabled && scheduleOk && ls < le
        if !lunchOk {
            ls = 0
            le = 0
        }

        let lunchSec = lunchOk ? overlap(ls, le, s, e) : 0
        let totalSec = scheduleOk ? max(0, e - s - lunchSec) : 0
        let (workdays, dailyWage) = dailyWage(year: year, month: month, settings: settings, calendar: calendar)
        let hourlyWage = totalSec > 0 ? dailyWage / (totalSec / 3600.0) : 0
        let perSec = totalSec > 0 ? dailyWage / totalSec : 0

        let sod = Double(comps.hour ?? 0) * 3600.0
            + Double(comps.minute ?? 0) * 60.0
            + Double(comps.second ?? 0)
            + Double(comps.nanosecond ?? 0) / 1_000_000_000.0

        let status: WorkStatus
        var earned = 0.0
        var ratePerSec = 0.0
        var workedSec = 0.0
        var remainSec = 0.0
        var resumeInSec: Double?
        var nextDays: Int?

        if info.base == .rest {
            status = .restDay
            nextDays = nextWorkdayInDays(from: now, settings: settings, calendar: calendar)
        } else if info.leave == .paid {
            status = .paidLeave
            workedSec = totalSec
            earned = dailyWage
        } else if info.leave == .unpaid {
            status = .unpaidLeave
        } else if !scheduleOk {
            status = .beforeWork
        } else if sod < s {
            status = .beforeWork
            remainSec = s - sod
        } else if sod >= e {
            status = .afterWork
            workedSec = totalSec
            earned = dailyWage
        } else {
            let inLunch = lunchOk && sod >= ls && sod < le
            status = inLunch ? .lunch : .working
            workedSec = max(0, sod - s - overlap(ls, le, s, sod))
            earned = perSec * workedSec
            ratePerSec = inLunch ? 0 : perSec
            remainSec = max(0, e - sod)
            if inLunch {
                resumeInSec = max(0, le - sod)
            }
        }

        var pastEarned = 0.0
        if dailyWage > 0 && day > 1 {
            for d in 1..<day {
                if let pastDate = calendar.date(from: DateComponents(year: year, month: month, day: d)) {
                    let di = dayInfo(for: pastDate, settings: settings, calendar: calendar)
                    if di.base == .work && di.leave != .unpaid {
                        pastEarned += dailyWage
                    }
                }
            }
        }

        return WorkSnapshot(
            now: now,
            status: status,
            isMakeupWork: info.base == .work && info.reason == .makeup,
            earned: earned,
            ratePerSec: ratePerSec,
            workedSec: workedSec,
            totalSec: totalSec,
            remainSec: remainSec,
            resumeInSec: resumeInSec,
            dailyWage: dailyWage,
            hourlyWage: hourlyWage,
            monthTotal: pastEarned + earned,
            monthWorkdays: workdays,
            paydayInDays: paydayInDays(from: now, settings: settings, calendar: calendar),
            holidayName: info.holidayName,
            nextWorkdayInDays: nextDays,
            tableMissing: info.tableMissing,
            scheduleValid: validateSchedule(settings).isValid
        )
    }

    // MARK: - Formatting Helpers

    private static let formatter2: NumberFormatter = {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.locale = Locale(identifier: "zh_CN")
        nf.minimumFractionDigits = 2
        nf.maximumFractionDigits = 2
        return nf
    }()

    private static let formatter4: NumberFormatter = {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.locale = Locale(identifier: "zh_CN")
        nf.minimumFractionDigits = 4
        nf.maximumFractionDigits = 4
        return nf
    }()

    public static func formatMoney(_ value: Double, decimals: Int = 2) -> String {
        let safe = value.isFinite ? max(0, value) : 0
        if decimals == 4 {
            return formatter4.string(from: NSNumber(value: safe)) ?? String(format: "%.4f", safe)
        }
        return formatter2.string(from: NSNumber(value: safe)) ?? String(format: "%.2f", safe)
    }

    /// Splits a 4-decimal formatted currency string into main `head` (`128.45`) and micro-cents `tail` (`67`).
    public static func formatMoneyParts(_ value: Double, fixedTwo: Bool) -> (head: String, tail: String) {
        if fixedTwo {
            return (formatMoney(value, decimals: 2), "")
        }
        let full = formatMoney(value, decimals: 4)
        if full.count >= 2 {
            let splitIndex = full.index(full.endIndex, offsetBy: -2)
            return (String(full[..<splitIndex]), String(full[splitIndex...]))
        }
        return (full, "")
    }

    public static func formatDuration(_ seconds: Double) -> String {
        let total = max(0, Int(ceil(seconds)))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return "\(h)小时\(m)分"
        }
        if m > 0 {
            return "\(m)分\(s)秒"
        }
        return "\(s)秒"
    }

    public static func formatCompactTimer(_ seconds: Double) -> String {
        let total = max(0, Int(ceil(seconds)))
        let h = total / 3600
        let m = (total % 3600) / 60
        if h > 0 {
            return String(format: "%d:%02d", h, m)
        }
        return "\(max(1, m))m"
    }

    public static func formatHoursMinutes(_ seconds: Double) -> String {
        let totalMinutes = max(0, Int(floor(seconds / 60.0)))
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if m == 0 {
            return "\(h)小时"
        }
        return "\(h)小时\(m)分"
    }

    public static func formatMinutesTime(_ minutes: Int) -> String {
        let clamped = max(0, min(23 * 60 + 59, minutes))
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }
}
