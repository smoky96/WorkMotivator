import Foundation
import UserNotifications
import WorkMotivatorCore

@MainActor
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()
    private static let deliveredPrefix = "wm.live."
    private static let firedKeysDefaultsKey = "wm.firedMilestoneKeys"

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

    private var firedKeys: Set<String>
    private var isConfigured = false

    private override init() {
        let saved = UserDefaults.standard.stringArray(forKey: Self.firedKeysDefaultsKey) ?? []
        self.firedKeys = Set(saved)
        super.init()
        pruneOldFiredKeys(relativeTo: Date())
    }

    func configureOnLaunch() {
        guard isAppBundle else { return }
        let center = UNUserNotificationCenter.current()
        if !isConfigured {
            center.delegate = self
            isConfigured = true
        }
        // Clear any legacy 14-day pre-scheduled requests from earlier builds
        center.removeAllPendingNotificationRequests()
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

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
        configureOnLaunch()
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func onSettingsChanged(_ settings: AppSettings, now: Date = Date()) {
        guard isAppBundle else { return }
        configureOnLaunch()
        resetFutureFiredKeysIfNeeded(for: settings, now: now)
    }

    func evaluateAndDeliverIfNeeded(at now: Date, settings: AppSettings) {
        guard isAppBundle else { return }
        pruneOldFiredKeys(relativeTo: now)

        let events = MilestoneEvaluator.dueEvents(at: now, settings: settings, firedKeys: firedKeys)
        guard !events.isEmpty else { return }

        // Mark as fired before async permission check so fast ticks never double-fire
        for event in events {
            firedKeys.insert(event.key)
        }
        persistFiredKeys()

        Task { @MainActor in
            let state = await permissionState()
            guard state == .authorized else { return }
            let center = UNUserNotificationCenter.current()
            for event in events {
                let content = UNMutableNotificationContent()
                content.title = event.title
                content.body = event.body
                content.sound = .default
                let request = UNNotificationRequest(
                    identifier: "\(Self.deliveredPrefix)\(event.key)",
                    content: content,
                    trigger: nil
                )
                try? await center.add(request)
            }
        }
    }

    func sendTestNotification() async -> Result<Void, Error> {
        guard isAppBundle else {
            return .failure(NSError(domain: "WorkMotivator", code: 1, userInfo: [NSLocalizedDescriptionKey: "需要以 .app 包运行才可发送系统通知"]))
        }
        configureOnLaunch()
        let granted = await requestAuthorization()
        if !granted {
            return .failure(NSError(domain: "WorkMotivator", code: 2, userInfo: [NSLocalizedDescriptionKey: "未获得通知权限，请在系统设置中允许通知"]))
        }
        let content = UNMutableNotificationContent()
        content.title = "上班鼓励器 · 测试通知"
        content.body = "通知通道工作正常，午休与下班提醒将会准时送达。"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let req = UNNotificationRequest(identifier: "\(Self.deliveredPrefix)test.\(UUID().uuidString)", content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(req)
            return .success(())
        } catch {
            return .failure(error)
        }
    }

    // MARK: - Fired Key Persistence

    private func resetFutureFiredKeysIfNeeded(for settings: AppSettings, now: Date) {
        let futureKeys = MilestoneEvaluator.todayFutureMilestoneKeys(at: now, settings: settings)
        var changed = false
        for key in futureKeys where firedKeys.contains(key) {
            firedKeys.remove(key)
            changed = true
        }
        if changed {
            persistFiredKeys()
        }
    }

    private func pruneOldFiredKeys(relativeTo now: Date) {
        let cal = WorkCalculator.gregorianCalendar()
        guard let cutoff = cal.date(byAdding: .day, value: -7, to: cal.startOfDay(for: now)) else { return }
        let cutoffKey = WorkCalculator.dateKey(for: cutoff, calendar: cal)
        let filtered = firedKeys.filter { entry in
            let datePart = String(entry.prefix(10))
            return datePart >= cutoffKey
        }
        if filtered.count != firedKeys.count {
            firedKeys = filtered
            persistFiredKeys()
        }
    }

    private func persistFiredKeys() {
        UserDefaults.standard.set(Array(firedKeys), forKey: Self.firedKeysDefaultsKey)
    }
}
