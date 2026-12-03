import Foundation

/// Formats Gregorian dates into Chinese Lunar month/day labels using Foundation's Chinese calendar.
public enum LunarFormatter {
    private static let chineseMonths = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "腊月"
    ]

    private static let chineseDays = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
    ]

    public static var chineseCalendar: Calendar {
        var cal = Calendar(identifier: .chinese)
        cal.locale = Locale(identifier: "zh_CN")
        return cal
    }

    public static func components(for date: Date, timeZone: TimeZone = .current) -> (month: Int, day: Int, isLeap: Bool)? {
        var cal = chineseCalendar
        cal.timeZone = timeZone
        let comps = cal.dateComponents([.month, .day], from: date)
        guard let month = comps.month, let day = comps.day,
              (1...12).contains(month), (1...30).contains(day) else {
            return nil
        }
        return (month, day, comps.isLeapMonth ?? false)
    }

    /// Short cell subtitle: returns month name on day 1 (e.g., "冬月"), otherwise day name (e.g., "廿四").
    public static func shortLabel(for date: Date, timeZone: TimeZone = .current) -> String {
        guard let c = components(for: date, timeZone: timeZone) else { return "" }
        if c.day == 1 {
            let prefix = c.isLeap ? "闰" : ""
            return prefix + chineseMonths[c.month - 1]
        }
        return chineseDays[c.day - 1]
    }

    /// Full lunar label: e.g., "农历十月廿四".
    public static func fullLabel(for date: Date, timeZone: TimeZone = .current) -> String {
        guard let c = components(for: date, timeZone: timeZone) else { return "" }
        let prefix = c.isLeap ? "闰" : ""
        return "农历\(prefix)\(chineseMonths[c.month - 1])\(chineseDays[c.day - 1])"
    }
}
