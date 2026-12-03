import Foundation
import UserNotifications
import WorkMotivatorCore

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()
    private static let managedPrefix = "wm.milestone."

    enum PermissionState: Equatable {
        case authorized
        case denied
        case notDetermined
        case unavailable

        var label: String {
            switch self {
            case .authorized: return "已授权"
            case .denied: return "已拒绝（请在系统设置中开启）"
            case .notDetermined: return "尚未授权"
            case .unavailable: return "需以 .app 运行才可启用通知"
            }
        }
    }

    private var isAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    private init() {}

    func permissionState() async -> PermissionState {
        guard isAppBundle else { return .unavailable }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .authorized
        case .denied:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .notDetermined
        }
    }

    func requestAuthorization() async -> Bool {
        guard isAppBundle else { return false }
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func reschedule(using settings: AppSettings) {
        guard isAppBundle else { return }
        let prefix = Self.managedPrefix
        Task { @MainActor [weak self] in
            let center = UNUserNotificationCenter.current()
            let existing = await center.pendingNotificationRequests()
            let ids = existing
                .map(\.identifier)
                .filter { $0.hasPrefix(prefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
            self?.scheduleUpcoming(settings: settings, center: center)
        }
    }

    private func scheduleUpcoming(settings: AppSettings, center: UNUserNotificationCenter) {
        let notif = settings.notifications
        guard notif.lunchStartEnabled || notif.beforeOffWorkEnabled || notif.offWorkEnabled || notif.paydayEnabled else {
            return
        }
        guard WorkCalculator.validateSchedule(settings).isValid else { return }

        let cal = WorkCalculator.gregorianCalendar()
        let now = Date()
        let startOfToday = cal.startOfDay(for: now)

        for offset in 0..<14 {
            guard let dayDate = cal.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
            let info = WorkCalculator.dayInfo(for: dayDate, settings: settings, calendar: cal)
            let key = WorkCalculator.dateKey(for: dayDate, calendar: cal)

            // Payday notification at 09:30
            if notif.paydayEnabled {
                let comps = cal.dateComponents([.year, .month, .day], from: dayDate)
                if let y = comps.year, let m = comps.month, let d = comps.day,
                   let target = WorkCalculator.paydayDate(year: y, month: m, settings: settings, calendar: cal),
                   cal.isDate(dayDate, inSameDayAs: target) {
                    scheduleNotification(
                        id: "\(Self.managedPrefix)payday.\(key)",
                        title: "发薪日快乐",
                        body: String(format: "%d月%d日是本月发薪日，辛苦赚来的底气到账啦！", m, d),
                        fireDate: dateAt(day: dayDate, minutes: 9 * 60 + 30, calendar: cal),
                        now: now,
                        center: center
                    )
                }
            }

            // Workday milestones (skip rest days and leaves)
            guard info.base == .work, info.leave == nil else { continue }

            if notif.lunchStartEnabled && settings.lunchEnabled {
                scheduleNotification(
                    id: "\(Self.managedPrefix)lunch.\(key)",
                    title: "午休时间到",
                    body: "暂时放下工作，好好吃顿午饭、小憩片刻吧。",
                    fireDate: dateAt(day: dayDate, minutes: settings.lunchStartMinutes, calendar: cal),
                    now: now,
                    center: center
                )
            }

            if notif.beforeOffWorkEnabled && settings.endMinutes - 15 > settings.startMinutes {
                scheduleNotification(
                    id: "\(Self.managedPrefix)preoff.\(key)",
                    title: "还有 15 分钟下班",
                    body: "收尾手头事务，准备准点开启下班生活！",
                    fireDate: dateAt(day: dayDate, minutes: settings.endMinutes - 15, calendar: cal),
                    now: now,
                    center: center
                )
            }

            if notif.offWorkEnabled {
                let daily = WorkCalculator.dailyWage(
                    year: cal.component(.year, from: dayDate),
                    month: cal.component(.month, from: dayDate),
                    settings: settings,
                    calendar: cal
                ).dailyWage
                scheduleNotification(
                    id: "\(Self.managedPrefix)off.\(key)",
                    title: "下班时间到",
                    body: "今日已满勤入账 ¥\(WorkCalculator.formatMoney(daily, decimals: 2))，祝你今晚愉快！",
                    fireDate: dateAt(day: dayDate, minutes: settings.endMinutes, calendar: cal),
                    now: now,
                    center: center
                )
            }
        }
    }

    private func dateAt(day: Date, minutes: Int, calendar: Calendar) -> Date? {
        let start = calendar.startOfDay(for: day)
        return calendar.date(byAdding: .minute, value: minutes, to: start)
    }

    private func scheduleNotification(
        id: String,
        title: String,
        body: String,
        fireDate: Date?,
        now: Date,
        center: UNUserNotificationCenter
    ) {
        guard let fireDate, fireDate > now.addingTimeInterval(3) else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        center.add(request)
    }

    func sendTestNotification() async -> Result<Void, Error> {
        guard isAppBundle else {
            return .failure(NSError(domain: "WorkMotivator", code: 1, userInfo: [NSLocalizedDescriptionKey: "需要以 .app 包运行才可发送系统通知"]))
        }
        let granted = await requestAuthorization()
        if !granted {
            return .failure(NSError(domain: "WorkMotivator", code: 2, userInfo: [NSLocalizedDescriptionKey: "未获得通知权限，请在系统设置中允许通知"]))
        }
        let content = UNMutableNotificationContent()
        content.title = "上班鼓励器 · 测试通知"
        content.body = "通知通道工作正常，午休与下班提醒将会准时送达。"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let req = UNNotificationRequest(identifier: "\(Self.managedPrefix)test.\(UUID().uuidString)", content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(req)
            return .success(())
        } catch {
            return .failure(error)
        }
    }
}
