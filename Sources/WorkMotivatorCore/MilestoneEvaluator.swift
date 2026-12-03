import Foundation

public struct MilestoneEvent: Equatable, Sendable {
    public let key: String
    public let title: String
    public let body: String

    public init(key: String, title: String, body: String) {
        self.key = key
        self.title = title
        self.body = body
    }
}

public enum MilestoneEvaluator {
    public static func dueEvents(
        at now: Date,
        settings: AppSettings,
        firedKeys: Set<String>,
        windowSeconds: TimeInterval = 120,
        calendar: Calendar = WorkCalculator.gregorianCalendar()
    ) -> [MilestoneEvent] {
        guard WorkCalculator.validateSchedule(settings).isValid else {
            return []
        }

        let notif = settings.notifications
        guard notif.lunchStartEnabled || notif.beforeOffWorkEnabled || notif.offWorkEnabled || notif.paydayEnabled else {
            return []
        }

        let comps = calendar.dateComponents([.year, .month, .day], from: now)
        guard let year = comps.year, let month = comps.month, let day = comps.day else {
            return []
        }

        let todayKey = WorkCalculator.dateKey(for: now, calendar: calendar)
        let startOfToday = calendar.startOfDay(for: now)
        let info = WorkCalculator.dayInfo(for: now, settings: settings, calendar: calendar)

        func isWithinWindow(targetMinutes: Int) -> Bool {
            guard let targetDate = calendar.date(byAdding: .minute, value: targetMinutes, to: startOfToday) else {
                return false
            }
            let delta = now.timeIntervalSince(targetDate)
            return delta >= 0 && delta < windowSeconds
        }

        var events: [MilestoneEvent] = []

        if notif.paydayEnabled,
           let paydayDate = WorkCalculator.paydayDate(year: year, month: month, settings: settings, calendar: calendar),
           calendar.isDate(now, inSameDayAs: paydayDate),
           isWithinWindow(targetMinutes: 9 * 60 + 30) {
            let key = "\(todayKey).payday"
            if !firedKeys.contains(key) {
                events.append(MilestoneEvent(
                    key: key,
                    title: "发薪日快乐",
                    body: String(format: "%d月%d日是本月发薪日，辛苦赚来的底气到账啦！", month, day)
                ))
            }
        }

        // Workday milestones only fire on active workdays (not rest days or leaves)
        if info.base == .work, info.leave == nil {
            if notif.lunchStartEnabled && settings.lunchEnabled,
               isWithinWindow(targetMinutes: settings.lunchStartMinutes) {
                let key = "\(todayKey).lunch"
                if !firedKeys.contains(key) {
                    events.append(MilestoneEvent(
                        key: key,
                        title: "午休时间到",
                        body: "暂时放下工作，好好吃顿午饭、小憩片刻吧。"
                    ))
                }
            }

            if notif.beforeOffWorkEnabled && settings.endMinutes - 15 > settings.startMinutes,
               isWithinWindow(targetMinutes: settings.endMinutes - 15) {
                let key = "\(todayKey).preoff"
                if !firedKeys.contains(key) {
                    events.append(MilestoneEvent(
                        key: key,
                        title: "还有 15 分钟下班",
                        body: "收尾手头事务，准备准点开启下班生活！"
                    ))
                }
            }

            if notif.offWorkEnabled,
               isWithinWindow(targetMinutes: settings.endMinutes) {
                let key = "\(todayKey).off"
                if !firedKeys.contains(key) {
                    let daily = WorkCalculator.dailyWage(year: year, month: month, settings: settings, calendar: calendar).dailyWage
                    events.append(MilestoneEvent(
                        key: key,
                        title: "下班时间到",
                        body: "今日已满勤入账 ¥\(WorkCalculator.formatMoney(daily, decimals: 2))，祝你今晚愉快！"
                    ))
                }
            }
        }

        return events
    }

    public static func todayFutureMilestoneKeys(
        at now: Date,
        settings: AppSettings,
        calendar: Calendar = WorkCalculator.gregorianCalendar()
    ) -> [String] {
        let todayKey = WorkCalculator.dateKey(for: now, calendar: calendar)
        let startOfToday = calendar.startOfDay(for: now)
        var keys: [String] = []

        func isFuture(minutes: Int) -> Bool {
            guard let target = calendar.date(byAdding: .minute, value: minutes, to: startOfToday) else { return false }
            return target > now
        }

        if isFuture(minutes: 9 * 60 + 30) {
            keys.append("\(todayKey).payday")
        }
        if isFuture(minutes: settings.lunchStartMinutes) {
            keys.append("\(todayKey).lunch")
        }
        if settings.endMinutes - 15 > settings.startMinutes, isFuture(minutes: settings.endMinutes - 15) {
            keys.append("\(todayKey).preoff")
        }
        if isFuture(minutes: settings.endMinutes) {
            keys.append("\(todayKey).off")
        }
        return keys
    }
}
