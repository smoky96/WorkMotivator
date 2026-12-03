import Foundation

/// How daily wage is derived from monthly salary.
public enum WageCalculationMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case actualWorkdays
    case fixed2175

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .actualWorkdays: return "当月实际工作日"
        case .fixed2175: return "法定 21.75 天"
        }
    }

    public var descriptionText: String {
        switch self {
        case .actualWorkdays: return "月薪 ÷ 当月应出勤天数（含法定调休及日历标记）"
        case .fixed2175: return "月薪 ÷ 21.75 天（每月日薪固定不变）"
        }
    }
}

/// Content shown directly inside the macOS menu bar item.
public enum MenuBarDisplayMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case liveEarned
    case countdown
    case progressPercent
    case iconOnly

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .liveEarned: return "实时已赚金额"
        case .countdown: return "下班倒计时"
        case .progressPercent: return "今日进度"
        case .iconOnly: return "仅图标"
        }
    }

    public var shortLabel: String {
        switch self {
        case .liveEarned: return "金额"
        case .countdown: return "倒计时"
        case .progressPercent: return "进度%"
        case .iconOnly: return "纯图标"
        }
    }

    public var systemImage: String {
        switch self {
        case .liveEarned: return "yensign.circle"
        case .countdown: return "hourglass"
        case .progressPercent: return "chart.pie"
        case .iconOnly: return "eye.slash"
        }
    }

    public func next() -> MenuBarDisplayMode {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return .liveEarned }
        return all[(idx + 1) % all.count]
    }
}

/// Curated editorial color palettes for the macOS UI.
public enum AccentTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case jade
    case cobalt
    case amber
    case rose
    case graphite

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .jade: return "翡翠墨绿"
        case .cobalt: return "午夜青蓝"
        case .amber: return "暖金琥珀"
        case .rose: return "暮色玫瑰"
        case .graphite: return "极简石墨"
        }
    }
}

/// System appearance override.
public enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
}

/// User manual override for a specific calendar date (`YYYY-MM-DD`).
public enum DayMark: String, Codable, CaseIterable, Identifiable, Sendable {
    case work
    case rest
    case paidLeave
    case unpaidLeave

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .work: return "加班（工作日）"
        case .rest: return "休息"
        case .paidLeave: return "带薪假"
        case .unpaidLeave: return "无薪假"
        }
    }

    public var badgeText: String {
        switch self {
        case .work: return "班"
        case .rest: return "休"
        case .paidLeave: return "薪"
        case .unpaidLeave: return "假"
        }
    }
}

public enum DayBase: String, Equatable, Sendable {
    case work
    case rest
}

public enum LeaveType: String, Equatable, Sendable {
    case paid
    case unpaid
}

public enum DayReason: String, Equatable, Sendable {
    case override
    case makeup
    case holiday
    case weekend
    case weekday
}

public enum DaySource: String, Equatable, Sendable {
    case manual
    case builtin
    case statutory
    case rule
}

public struct DayInfo: Equatable, Sendable {
    public let base: DayBase
    public let leave: LeaveType?
    public let reason: DayReason
    public let tableMissing: Bool
    public let holidayName: String?
    public let source: DaySource

    public init(
        base: DayBase,
        leave: LeaveType?,
        reason: DayReason,
        tableMissing: Bool,
        holidayName: String?,
        source: DaySource
    ) {
        self.base = base
        self.leave = leave
        self.reason = reason
        self.tableMissing = tableMissing
        self.holidayName = holidayName
        self.source = source
    }
}

public enum WorkStatus: String, Equatable, Sendable {
    case working
    case lunch
    case beforeWork
    case afterWork
    case restDay
    case paidLeave
    case unpaidLeave

    public var badgeTitle: String {
        switch self {
        case .working: return "搬砖中"
        case .lunch: return "午休中"
        case .beforeWork: return "尚未开工"
        case .afterWork: return "已下班"
        case .restDay: return "休息日"
        case .paidLeave: return "带薪休假"
        case .unpaidLeave: return "无薪休假"
        }
    }
}

public struct WorkSnapshot: Equatable, Sendable {
    public let now: Date
    public let status: WorkStatus
    public let isMakeupWork: Bool
    public let earned: Double
    public let ratePerSec: Double
    public let workedSec: Double
    public let totalSec: Double
    public let remainSec: Double
    public let resumeInSec: Double?
    public let dailyWage: Double
    public let hourlyWage: Double
    public let monthTotal: Double
    public let monthWorkdays: Int
    public let paydayInDays: Int?
    public let holidayName: String?
    public let nextWorkdayInDays: Int?
    public let tableMissing: Bool
    public let scheduleValid: Bool

    public var isHoliday: Bool {
        status == .restDay && holidayName != nil
    }

    public var progressFraction: Double {
        guard totalSec > 0 else { return 0 }
        return min(1.0, max(0.0, workedSec / totalSec))
    }

    public var progressPercentInt: Int {
        Int((progressFraction * 100.0).rounded())
    }
}

public struct ScheduleValidation: Equatable, Sendable {
    public let isValid: Bool
    public let errorMessage: String?

    public static let valid = ScheduleValidation(isValid: true, errorMessage: nil)
}

public struct NotificationSettings: Codable, Equatable, Sendable {
    public var lunchStartEnabled: Bool
    public var beforeOffWorkEnabled: Bool
    public var offWorkEnabled: Bool
    public var paydayEnabled: Bool

    public init(
        lunchStartEnabled: Bool = false,
        beforeOffWorkEnabled: Bool = true,
        offWorkEnabled: Bool = true,
        paydayEnabled: Bool = true
    ) {
        self.lunchStartEnabled = lunchStartEnabled
        self.beforeOffWorkEnabled = beforeOffWorkEnabled
        self.offWorkEnabled = offWorkEnabled
        self.paydayEnabled = paydayEnabled
    }
}

public enum PaydayRule: Equatable, Hashable, Codable, Sendable {
    case fixedDay(Int)
    case lastWorkday

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let day = try? container.decode(Int.self), (1...31).contains(day) {
            self = .fixedDay(day)
            return
        }
        if let token = try? container.decode(String.self), token == "lastWorkday" {
            self = .lastWorkday
            return
        }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid PaydayRule value")
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .fixedDay(let day):
            try container.encode(day)
        case .lastWorkday:
            try container.encode("lastWorkday")
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public static let defaultCheers: [String] = [
        "每一秒都在悄悄变成自由的底气",
        "稳住节奏，离下班又近了一小步",
        "今天也在认真把时间兑换成生活",
        "按时吃饭，准点下班，工作只是生活的一部分",
        "慢慢来，每一笔微小的进账都算数"
    ]

    /// Monthly salary in RMB (¥).
    public var monthlySalary: Double
    /// Wage calculation rule.
    public var wageMode: WageCalculationMode
    /// Minutes from 00:00 (e.g. 9:00 -> 540).
    public var startMinutes: Int
    /// Minutes from 00:00 (e.g. 18:00 -> 1080).
    public var endMinutes: Int
    /// Whether lunch break is excluded from working seconds.
    public var lunchEnabled: Bool
    public var lunchStartMinutes: Int
    public var lunchEndMinutes: Int
    /// Weekly workdays using Calendar weekday integers: 1 = Sunday, 2 = Monday ... 7 = Saturday.
    public var workWeekdays: Set<Int>
    /// Optional monthly payday rule (`fixedDay(1...31)` or `lastWorkday`).
    public var payday: PaydayRule?
    /// Per-day manual overrides (`YYYY-MM-DD` -> `DayMark`).
    public var dayMarks: [String: DayMark]
    /// Custom encouragement lines.
    public var cheers: [String]

    // Appearance & Display
    public var menuBarMode: MenuBarDisplayMode
    public var accentTheme: AccentTheme
    public var appearanceMode: AppearanceMode
    public var showLunar: Bool
    public var showCardProgress: Bool
    public var showCardMetrics: Bool
    public var showCardDate: Bool
    public var showCardPayday: Bool
    public var showCardCheer: Bool

    // Notifications
    public var notifications: NotificationSettings

    public init(
        monthlySalary: Double = 15000,
        wageMode: WageCalculationMode = .actualWorkdays,
        startMinutes: Int = 9 * 60,
        endMinutes: Int = 18 * 60,
        lunchEnabled: Bool = true,
        lunchStartMinutes: Int = 12 * 60,
        lunchEndMinutes: Int = 13 * 60 + 30,
        workWeekdays: Set<Int> = [2, 3, 4, 5, 6],
        payday: PaydayRule? = .fixedDay(10),
        dayMarks: [String: DayMark] = [:],
        cheers: [String] = AppSettings.defaultCheers,
        menuBarMode: MenuBarDisplayMode = .liveEarned,
        accentTheme: AccentTheme = .jade,
        appearanceMode: AppearanceMode = .system,
        showLunar: Bool = true,
        showCardProgress: Bool = true,
        showCardMetrics: Bool = true,
        showCardDate: Bool = true,
        showCardPayday: Bool = true,
        showCardCheer: Bool = true,
        notifications: NotificationSettings = NotificationSettings()
    ) {
        self.monthlySalary = monthlySalary
        self.wageMode = wageMode
        self.startMinutes = startMinutes
        self.endMinutes = endMinutes
        self.lunchEnabled = lunchEnabled
        self.lunchStartMinutes = lunchStartMinutes
        self.lunchEndMinutes = lunchEndMinutes
        self.workWeekdays = workWeekdays
        self.payday = payday
        self.dayMarks = dayMarks
        self.cheers = cheers
        self.menuBarMode = menuBarMode
        self.accentTheme = accentTheme
        self.appearanceMode = appearanceMode
        self.showLunar = showLunar
        self.showCardProgress = showCardProgress
        self.showCardMetrics = showCardMetrics
        self.showCardDate = showCardDate
        self.showCardPayday = showCardPayday
        self.showCardCheer = showCardCheer
        self.notifications = notifications
    }
}
