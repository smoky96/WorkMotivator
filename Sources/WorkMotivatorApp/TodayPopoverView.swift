import SwiftUI
import WorkMotivatorCore

struct TodayPopoverView: View {
    @Bindable var state: AppState
    let onOpenCalendar: () -> Void
    let onOpenSettings: () -> Void
    let onQuit: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private static let solarDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日 EEEE"
        return df
    }()

    private var snap: WorkSnapshot { state.snapshot }
    private var cfg: AppSettings { state.settings }
    private var pal: ThemePalette { cfg.accentTheme.palette(for: colorScheme) }
    private var style: StatusVisualStyle { snap.visualStyle(theme: cfg.accentTheme, colorScheme: colorScheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerBar
            heroSection

            if cfg.showCardProgress && isTimedWorkday && snap.totalSec > 0 {
                progressSection
            }

            if cfg.showCardMetrics {
                metricsGrid
            }

            if cfg.showCardDate || (cfg.showCardPayday && snap.paydayInDays != nil) || cfg.showCardCheer {
                footerSection
            }

            bottomActionStrip
        }
        .padding(16)
        .frame(width: 356, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
        .background(alignment: .top) {
            LinearGradient(
                colors: [style.glowColor, .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 150)
            .allowsHitTesting(false)
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 8) {
            // Status Pill
            HStack(spacing: 6) {
                if snap.status == .working {
                    ZStack {
                        Circle()
                            .fill(style.badgeFg.opacity(0.24))
                            .frame(width: 10, height: 10)
                        Circle()
                            .fill(style.badgeFg)
                            .frame(width: 6, height: 6)
                    }
                    .frame(width: 10, height: 10)
                } else {
                    Image(systemName: style.iconName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(style.badgeFg)
                }

                Text(style.badgeText)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(style.badgeFg)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(style.badgeBg, in: Capsule())

            if snap.isMakeupWork && isTimedWorkday {
                Text("调休补班")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(colorScheme == .dark ? Color.orange.opacity(0.95) : Color.orange.opacity(0.85))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Color.orange.opacity(colorScheme == .dark ? 0.16 : 0.10), in: Capsule())
            }

            Spacer()

            // Quick toolbar buttons
            HStack(spacing: 4) {
                ToolbarIconButton(
                    systemImage: cfg.menuBarMode.systemImage,
                    helpText: "切换菜单栏显示（当前：\(cfg.menuBarMode.displayName)）"
                ) {
                    state.cycleMenuBarMode()
                }

                ToolbarIconButton(
                    systemImage: "calendar",
                    helpText: "打开月历"
                ) {
                    onOpenCalendar()
                }

                ToolbarIconButton(
                    systemImage: "slider.horizontal.3",
                    helpText: "打开设置"
                ) {
                    onOpenSettings()
                }
            }
        }
    }

    // MARK: - Hero Section

    private var isTimedWorkday: Bool {
        switch snap.status {
        case .working, .lunch, .beforeWork, .afterWork:
            return true
        case .restDay, .paidLeave, .unpaidLeave:
            return false
        }
    }

    private var heroLabel: String {
        switch snap.status {
        case .working, .lunch:
            return "今日已赚"
        case .beforeWork:
            return "将于 \(WorkCalculator.formatMinutesTime(cfg.startMinutes)) 开始计薪"
        case .afterWork:
            return "今日搬砖圆满完成"
        case .paidLeave:
            return "带薪休假 · 今日已全额入账"
        case .unpaidLeave:
            return "今日为无薪休假"
        case .restDay:
            if let holiday = snap.holidayName {
                return "今日休息 · \(holiday)"
            }
            return "今日休息"
        }
    }

    private var secondaryCountdownText: String? {
        switch snap.status {
        case .working:
            return "距下班还有 \(WorkCalculator.formatDuration(snap.remainSec))"
        case .lunch:
            if let resume = snap.resumeInSec {
                let mins = max(1, Int(ceil(resume / 60.0)))
                return "午休充能中 · \(mins) 分钟后恢复计薪"
            }
            return nil
        case .beforeWork:
            return snap.totalSec > 0 ? "距离上班还有 \(WorkCalculator.formatDuration(snap.remainSec))" : nil
        case .afterWork:
            return "好好享受下班后的自由时光"
        case .paidLeave:
            return "安心休假，工资照发"
        case .unpaidLeave:
            return "今日不计入薪资，好好照顾自己"
        case .restDay:
            if let days = snap.nextWorkdayInDays {
                if days == 1 { return "明天恢复上班，今晚早点休息" }
                return "距离下次上班还有 \(days) 天"
            }
            return nil
        }
    }

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(heroLabel)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            if snap.status == .restDay || snap.status == .unpaidLeave {
                Text(snap.holidayName ?? (snap.status == .unpaidLeave ? "暂停计薪" : "放空充能中"))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .tracking(-0.4)
                    .foregroundStyle(.primary)
                    .frame(minHeight: 48, alignment: .leading)
            } else {
                let fixedTwo = (snap.status == .afterWork || snap.status == .paidLeave || snap.status == .beforeWork)
                let parts = WorkCalculator.formatMoneyParts(snap.earned, fixedTwo: fixedTwo)

                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("¥")
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 2)

                    Text(parts.head)
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .tracking(-0.8)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if !parts.tail.isEmpty {
                        Text(parts.tail)
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
                .frame(minHeight: 48, alignment: .leading)
            }

            if let secondary = secondaryCountdownText {
                Text(secondary)
                    .font(.system(size: 12.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.top, 2)
    }

    // MARK: - Progress Bar

    private var progressSection: some View {
        let worked = WorkCalculator.formatHoursMinutes(snap.workedSec)
        let total = WorkCalculator.formatHoursMinutes(snap.totalSec)
        let done = (snap.status == .afterWork)
        let scale = snap.progressFraction > 0 ? max(0.02, min(1.0, snap.progressFraction)) : 0.0

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("今日工时进度")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)

                Spacer()

                if done {
                    Label("已满勤 \(total)", systemImage: "checkmark.circle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(style.badgeFg)
                } else {
                    Text("\(snap.progressPercentInt)%")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(pal.accent)
                }
            }

            Capsule()
                .fill(AppChrome.subtleSurface(colorScheme))
                .frame(height: 7)
                .overlay(alignment: .leading) {
                    if scale > 0 {
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [pal.accent, pal.accentSecondary],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .scaleEffect(x: scale, y: 1, anchor: .leading)
                    }
                }
                .clipShape(Capsule())
                .overlay {
                    Capsule()
                        .stroke(AppChrome.hairlineBorder(colorScheme), lineWidth: 0.5)
                }

            if !done {
                HStack {
                    Text("已工作 \(worked)")
                    Spacer()
                    Text("共 \(total)")
                }
                .font(.system(size: 11, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - 2x2 Metrics Grid

    private var metricsGrid: some View {
        let showDailyAndHourly = (snap.status != .restDay && snap.status != .unpaidLeave)
        let monthPct = cfg.monthlySalary > 0 ? min(100, max(0, Int((snap.monthTotal / cfg.monthlySalary * 100).rounded()))) : 0

        let rateTitle: String
        let rateValue: String
        if snap.status == .working {
            rateTitle = "每秒赚"
            rateValue = "¥\(WorkCalculator.formatMoney(snap.ratePerSec, decimals: 4))/s"
        } else if snap.status == .lunch {
            rateTitle = "午休结束"
            rateValue = WorkCalculator.formatMinutesTime(cfg.lunchEndMinutes)
        } else {
            rateTitle = "本月薪资进度"
            rateValue = "\(monthPct)%"
        }

        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                MetricTile(title: rateTitle, value: rateValue, colorScheme: colorScheme)
                MetricTile(
                    title: "本月累计",
                    value: "¥\(WorkCalculator.formatMoney(snap.monthTotal, decimals: 2))",
                    colorScheme: colorScheme
                )
            }

            if showDailyAndHourly {
                HStack(spacing: 8) {
                    MetricTile(
                        title: "今日满勤可得",
                        value: "¥\(WorkCalculator.formatMoney(snap.dailyWage, decimals: 2))",
                        colorScheme: colorScheme
                    )
                    MetricTile(
                        title: "折合时薪",
                        value: "¥\(WorkCalculator.formatMoney(snap.hourlyWage, decimals: 2))/h",
                        colorScheme: colorScheme
                    )
                }
            }
        }
    }

    // MARK: - Editorial Footer

    private var solarDateText: String {
        Self.solarDateFormatter.string(from: snap.now)
    }

    private var footerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
                .opacity(0.4)

            if cfg.showCardDate || (cfg.showCardPayday && snap.paydayInDays != nil) {
                HStack(spacing: 6) {
                    if cfg.showCardDate {
                        Text(solarDateText)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)

                        if cfg.showLunar {
                            let lunar = LunarFormatter.fullLabel(for: snap.now)
                            if !lunar.isEmpty {
                                Text("·")
                                    .foregroundStyle(.quaternary)
                                Text(lunar)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }

                    Spacer()

                    if cfg.showCardPayday, let paydayDays = snap.paydayInDays {
                        Text(paydayDays == 0 ? "今天发薪日" : "\(paydayDays) 天后发薪")
                            .font(.system(size: 11, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(paydayDays == 0 ? pal.accent : .secondary)
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 3)
                            .background(
                                paydayDays == 0 ? pal.softFill : AppChrome.subtleSurface(colorScheme),
                                in: Capsule()
                            )
                    }
                }
            }

            if cfg.showCardCheer {
                Button {
                    state.nextCheer()
                } label: {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "quote.opening")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(pal.accent.opacity(0.8))
                            .padding(.top, 2)

                        Text(state.currentCheer)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(AppChrome.subtleSurface(colorScheme), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(AppChrome.hairlineBorder(colorScheme), lineWidth: 0.5)
                    )
                }
                .buttonStyle(.plain)
                .help("点击切换下一句鼓励语")
            }
        }
    }

    // MARK: - Bottom Action Strip

    private var bottomActionStrip: some View {
        HStack {
            Button {
                state.cycleMenuBarMode()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: cfg.menuBarMode.systemImage)
                        .font(.system(size: 10.5))
                    Text("顶栏: \(cfg.menuBarMode.shortLabel)")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(AppChrome.subtleSurface(colorScheme), in: Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Button("退出") {
                onQuit()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.tertiary)
        }
        .padding(.top, 2)
    }
}

private struct ToolbarIconButton: View {
    let systemImage: String
    let helpText: String
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isHovered ? .primary : .secondary)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isHovered ? AppChrome.subtleSurface(colorScheme) : .clear)
                )
        }
        .buttonStyle(.plain)
        .help(helpText)
        .onHover { isHovered = $0 }
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let colorScheme: ColorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.tertiary)

            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8.5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(AppChrome.elevatedCard(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(AppChrome.hairlineBorder(colorScheme), lineWidth: 0.5)
        )
    }
}
