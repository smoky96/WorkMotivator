import Foundation
import Observation
import WorkMotivatorCore

@MainActor
@Observable
final class AppState {
    private let store: SettingsStore
    private var timer: Timer?
    private var currentInterval: TimeInterval = 0

    var settings: AppSettings
    var snapshot: WorkSnapshot
    var isPopoverShown: Bool = false {
        didSet {
            if isPopoverShown != oldValue {
                refreshNow()
                adjustTimerCadence()
            }
        }
    }
    var cheerIndex: Int = 0

    init(store: SettingsStore = SettingsStore()) {
        self.store = store
        let loaded = store.load()
        self.settings = loaded
        self.snapshot = WorkCalculator.snapshot(at: Date(), settings: loaded)
        AppChrome.applyAppearance(loaded.appearanceMode)
        NotificationManager.shared.configureOnLaunch()
        adjustTimerCadence()
    }

    // MARK: - Live Tick

    func refreshNow() {
        let now = Date()
        snapshot = WorkCalculator.snapshot(at: now, settings: settings)
        NotificationManager.shared.evaluateAndDeliverIfNeeded(at: now, settings: settings)
        adjustTimerCadence()
    }

    private func desiredInterval() -> TimeInterval {
        if isPopoverShown && snapshot.status == .working {
            return 0.1
        }
        let notif = settings.notifications
        let anyNotifEnabled = notif.lunchStartEnabled || notif.beforeOffWorkEnabled || notif.offWorkEnabled || notif.paydayEnabled
        let idleInterval: TimeInterval = anyNotifEnabled ? 15.0 : 30.0

        switch settings.menuBarMode {
        case .liveEarned:
            return snapshot.status == .working ? 1.0 : idleInterval
        case .countdown:
            return (snapshot.status == .working || snapshot.status == .lunch || snapshot.status == .beforeWork) ? 1.0 : idleInterval
        case .progressPercent:
            return snapshot.status == .working ? 5.0 : idleInterval
        case .iconOnly:
            return isPopoverShown ? 1.0 : idleInterval
        }
    }

    private func adjustTimerCadence() {
        let target = desiredInterval()
        guard abs(target - currentInterval) > 0.01 || timer == nil else { return }
        currentInterval = target
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: target, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshNow()
            }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    // MARK: - Mutations & Persistence

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var copy = settings
        mutate(&copy)
        settings = copy
        saveAndSync()
    }

    func cycleMenuBarMode() {
        updateSettings { $0.menuBarMode = $0.menuBarMode.next() }
    }

    func setDayMark(_ mark: DayMark?, for dateKey: String) {
        updateSettings { cfg in
            if let mark {
                cfg.dayMarks[dateKey] = mark
            } else {
                cfg.dayMarks.removeValue(forKey: dateKey)
            }
        }
    }

    func nextCheer() {
        let list = validCheers
        guard list.count > 1 else { return }
        cheerIndex = (cheerIndex + 1) % list.count
    }

    var validCheers: [String] {
        let trimmed = settings.cheers.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return trimmed.isEmpty ? AppSettings.defaultCheers : trimmed
    }

    var currentCheer: String {
        let list = validCheers
        return list[cheerIndex % list.count]
    }

    private func saveAndSync() {
        try? store.save(settings)
        AppChrome.applyAppearance(settings.appearanceMode)
        NotificationManager.shared.onSettingsChanged(settings)
        refreshNow()
    }

    // MARK: - Menu Bar Presentation

    var menuBarBadgeSpec: MenuBarBadgeSpec {
        switch settings.menuBarMode {
        case .progressPercent:
            switch snapshot.status {
            case .working, .lunch, .beforeWork:
                return MenuBarBadgeSpec(
                    text: "\(snapshot.progressPercentInt)",
                    progress: snapshot.progressFraction,
                    isCompactCircle: true
                )
            case .afterWork, .paidLeave:
                return MenuBarBadgeSpec(text: "✓", progress: 1.0, isCompactCircle: true)
            case .restDay:
                return MenuBarBadgeSpec(text: "休", progress: 0.0, isCompactCircle: true)
            case .unpaidLeave:
                return MenuBarBadgeSpec(text: "假", progress: 0.0, isCompactCircle: true)
            }

        case .countdown:
            switch snapshot.status {
            case .working:
                return MenuBarBadgeSpec(
                    text: WorkCalculator.formatCompactTimer(snapshot.remainSec),
                    progress: snapshot.progressFraction,
                    isCompactCircle: false
                )
            case .lunch:
                if let resume = snapshot.resumeInSec {
                    return MenuBarBadgeSpec(
                        text: WorkCalculator.formatCompactTimer(resume),
                        progress: snapshot.progressFraction,
                        isCompactCircle: false
                    )
                }
                return MenuBarBadgeSpec(text: "休", progress: snapshot.progressFraction, isCompactCircle: true)
            case .beforeWork:
                return MenuBarBadgeSpec(
                    text: WorkCalculator.formatCompactTimer(snapshot.remainSec),
                    progress: 0.0,
                    isCompactCircle: false
                )
            case .afterWork:
                return MenuBarBadgeSpec(text: "✓", progress: 1.0, isCompactCircle: true)
            case .restDay:
                return MenuBarBadgeSpec(text: "休", progress: 0.0, isCompactCircle: true)
            case .paidLeave:
                return MenuBarBadgeSpec(text: "薪", progress: 1.0, isCompactCircle: true)
            case .unpaidLeave:
                return MenuBarBadgeSpec(text: "假", progress: 0.0, isCompactCircle: true)
            }

        case .liveEarned:
            switch snapshot.status {
            case .working, .lunch:
                return MenuBarBadgeSpec(
                    text: "¥\(WorkCalculator.formatMoney(snapshot.earned, decimals: 2))",
                    progress: snapshot.progressFraction,
                    isCompactCircle: false
                )
            case .beforeWork:
                return MenuBarBadgeSpec(text: "¥0.00", progress: 0.0, isCompactCircle: false)
            case .afterWork, .paidLeave:
                return MenuBarBadgeSpec(
                    text: "¥\(WorkCalculator.formatMoney(snapshot.earned, decimals: 2))",
                    progress: 1.0,
                    isCompactCircle: false
                )
            case .restDay:
                return MenuBarBadgeSpec(text: "休", progress: 0.0, isCompactCircle: true)
            case .unpaidLeave:
                return MenuBarBadgeSpec(text: "假", progress: 0.0, isCompactCircle: true)
            }

        case .iconOnly:
            switch snapshot.status {
            case .working, .lunch:
                return MenuBarBadgeSpec(text: nil, progress: snapshot.progressFraction, isCompactCircle: true)
            case .afterWork, .paidLeave:
                return MenuBarBadgeSpec(text: nil, progress: 1.0, isCompactCircle: true)
            case .beforeWork, .restDay, .unpaidLeave:
                return MenuBarBadgeSpec(text: nil, progress: 0.0, isCompactCircle: true)
            }
        }
    }

    var menuBarSymbolName: String {
        switch snapshot.status {
        case .working: return "sparkles"
        case .lunch: return "cup.and.saucer.fill"
        case .beforeWork: return "sunrise.fill"
        case .afterWork: return "checkmark.circle.fill"
        case .restDay: return snapshot.isHoliday ? "flag.fill" : "moon.stars.fill"
        case .paidLeave: return "sun.max.fill"
        case .unpaidLeave: return "minus.circle"
        }
    }

    var menuBarTitle: String? {
        switch settings.menuBarMode {
        case .iconOnly:
            return nil
        case .liveEarned:
            switch snapshot.status {
            case .working, .lunch, .afterWork, .paidLeave:
                return "¥\(WorkCalculator.formatMoney(snapshot.earned, decimals: 2))"
            case .beforeWork:
                return "¥0.00"
            case .restDay:
                return snapshot.holidayName ?? "休"
            case .unpaidLeave:
                return "无薪假"
            }
        case .countdown:
            switch snapshot.status {
            case .working:
                return "下班 \(WorkCalculator.formatCompactTimer(snapshot.remainSec))"
            case .lunch:
                if let resume = snapshot.resumeInSec {
                    return "复工 \(WorkCalculator.formatCompactTimer(resume))"
                }
                return "午休"
            case .beforeWork:
                return "开工 \(WorkCalculator.formatCompactTimer(snapshot.remainSec))"
            case .afterWork:
                return "已下班"
            case .restDay:
                return snapshot.holidayName ?? "休息中"
            case .paidLeave:
                return "带薪假"
            case .unpaidLeave:
                return "无薪假"
            }
        case .progressPercent:
            switch snapshot.status {
            case .working, .lunch, .beforeWork, .afterWork:
                return "\(snapshot.progressPercentInt)%"
            case .restDay:
                return snapshot.holidayName ?? "休"
            case .paidLeave:
                return "100%"
            case .unpaidLeave:
                return "假"
            }
        }
    }
}
