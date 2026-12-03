import SwiftUI
import WorkMotivatorCore

struct CalendarWindowView: View {
    @Bindable var state: AppState

    @Environment(\.colorScheme) private var colorScheme
    @State private var displayYear: Int
    @State private var displayMonth: Int
    @State private var selectedDateKey: String?

    private let cal = WorkCalculator.gregorianCalendar()
    private let weekdayHeaders = ["一", "二", "三", "四", "五", "六", "日"]

    init(state: AppState) {
        self.state = state
        let nowComps = WorkCalculator.gregorianCalendar().dateComponents([.year, .month], from: Date())
        _displayYear = State(initialValue: nowComps.year ?? 2026)
        _displayMonth = State(initialValue: nowComps.month ?? 1)
    }

    private var pal: ThemePalette {
        state.settings.accentTheme.palette(for: colorScheme)
    }

    private var monthStats: (workdays: Int, dailyWage: Double) {
        WorkCalculator.dailyWage(year: displayYear, month: displayMonth, settings: state.settings, calendar: cal)
    }

    private var todayKey: String {
        WorkCalculator.dateKey(for: state.snapshot.now, calendar: cal)
    }

    var body: some View {
        VStack(spacing: 14) {
            topHeader
            monthGrid
            Spacer(minLength: 0)
            legendBar
        }
        .padding(18)
        .frame(minWidth: 660, maxWidth: .infinity, minHeight: 540, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Top Header

    private var topHeader: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.bordered)

                Text(String(format: "%d年 %d月", displayYear, displayMonth))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(width: 106, alignment: .center)

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.bordered)

                Button("今天") {
                    let comps = cal.dateComponents([.year, .month], from: Date())
                    displayYear = comps.year ?? displayYear
                    displayMonth = comps.month ?? displayMonth
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Spacer()

            HStack(spacing: 8) {
                StatPill(label: "应出勤", value: "\(monthStats.workdays) 天", accent: pal.accent, colorScheme: colorScheme)
                StatPill(label: "日薪", value: "¥\(WorkCalculator.formatMoney(monthStats.dailyWage, decimals: 2))", accent: pal.accent, colorScheme: colorScheme)
                StatPill(
                    label: "口径",
                    value: state.settings.wageMode == .actualWorkdays ? "实际工作日" : "21.75天",
                    accent: pal.accent,
                    colorScheme: colorScheme
                )
            }
        }
        .frame(height: 30)
    }

    // MARK: - Month Grid

    private var monthGrid: some View {
        let cells = buildCells()

        return VStack(spacing: 6) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { idx, title in
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(idx >= 5 ? .tertiary : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 2)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(cells) { cell in
                    if let date = cell.date {
                        CalendarDayCell(
                            date: date,
                            key: cell.key,
                            isToday: cell.key == todayKey,
                            info: WorkCalculator.dayInfo(for: date, settings: state.settings, calendar: cal),
                            mark: state.settings.dayMarks[cell.key],
                            showLunar: state.settings.showLunar,
                            palette: pal,
                            isSelected: selectedDateKey == cell.key,
                            colorScheme: colorScheme
                        ) {
                            selectedDateKey = cell.key
                        }
                        .popover(
                            isPresented: Binding(
                                get: { selectedDateKey == cell.key },
                                set: { if !$0 && selectedDateKey == cell.key { selectedDateKey = nil } }
                            ),
                            arrowEdge: .bottom
                        ) {
                            DayMarkMenuView(
                                date: date,
                                dateKey: cell.key,
                                currentMark: state.settings.dayMarks[cell.key],
                                info: WorkCalculator.dayInfo(for: date, settings: state.settings, calendar: cal),
                                onSelect: { newMark in
                                    state.setDayMark(newMark, for: cell.key)
                                    selectedDateKey = nil
                                }
                            )
                        }
                    } else {
                        Color.clear
                            .frame(height: 58)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppChrome.subtleSurface(colorScheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppChrome.hairlineBorder(colorScheme), lineWidth: 0.5)
        )
    }

    // MARK: - Legend

    private var legendBar: some View {
        HStack(spacing: 14) {
            LegendItem(dotColor: pal.accent, text: "工作日")
            LegendItem(dotColor: .secondary.opacity(0.6), text: "休息日")
            LegendItem(dotColor: .teal, text: "法定假日")
            LegendItem(dotColor: .orange, text: "调休补班")
            LegendItem(dotColor: .blue, text: "带薪假")
            LegendItem(dotColor: .pink, text: "无薪假")
            Spacer()
            Text("点击任意日期可标记加班或休假")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: - Helpers

    private func shiftMonth(by delta: Int) {
        guard let current = cal.date(from: DateComponents(year: displayYear, month: displayMonth, day: 1)),
              let next = cal.date(byAdding: .month, value: delta, to: current) else { return }
        let comps = cal.dateComponents([.year, .month], from: next)
        displayYear = comps.year ?? displayYear
        displayMonth = comps.month ?? displayMonth
        selectedDateKey = nil
    }

    private struct CellSlot: Identifiable {
        let id: String
        let date: Date?
        let key: String
    }

    private func buildCells() -> [CellSlot] {
        guard let firstDay = cal.date(from: DateComponents(year: displayYear, month: displayMonth, day: 1)),
              let dayRange = cal.range(of: .day, in: .month, for: firstDay) else {
            return []
        }
        // Calendar weekday: 1=Sun, 2=Mon..7=Sat -> convert to Mon=0..Sun=6
        let firstWeekday = cal.component(.weekday, from: firstDay)
        let leadingEmpty = (firstWeekday + 5) % 7

        var slots: [CellSlot] = []
        for idx in 0..<leadingEmpty {
            slots.append(CellSlot(id: "empty-pre-\(idx)", date: nil, key: ""))
        }
        for day in dayRange {
            if let date = cal.date(from: DateComponents(year: displayYear, month: displayMonth, day: day)) {
                let key = WorkCalculator.dateKey(for: date, calendar: cal)
                slots.append(CellSlot(id: key, date: date, key: key))
            }
        }
        while slots.count < 42 {
            slots.append(CellSlot(id: "empty-post-\(slots.count)", date: nil, key: ""))
        }
        return slots
    }
}

private struct CalendarDayCell: View {
    let date: Date
    let key: String
    let isToday: Bool
    let info: DayInfo
    let mark: DayMark?
    let showLunar: Bool
    let palette: ThemePalette
    let isSelected: Bool
    let colorScheme: ColorScheme
    let onTap: () -> Void

    @State private var hovered = false

    private var dayNumber: Int {
        WorkCalculator.gregorianCalendar().component(.day, from: date)
    }

    private var subtitle: String {
        if let holiday = info.holidayName, info.reason == .holiday || info.reason == .makeup {
            return holiday
        }
        return showLunar ? LunarFormatter.shortLabel(for: date) : ""
    }

    private var subtitleStyle: AnyShapeStyle {
        if info.reason == .holiday { return AnyShapeStyle(.teal) }
        if info.reason == .makeup { return AnyShapeStyle(.orange) }
        return AnyShapeStyle(.tertiary)
    }

    private var badgeInfo: (text: String, fg: Color, bg: Color)? {
        if let mark {
            switch mark {
            case .work:
                return ("班", palette.accent, palette.softFill)
            case .rest:
                return ("休", .secondary, AppChrome.subtleSurface(colorScheme))
            case .paidLeave:
                return ("薪", .blue, Color.blue.opacity(0.14))
            case .unpaidLeave:
                return ("假", .pink, Color.pink.opacity(0.14))
            }
        }
        if info.reason == .makeup {
            return ("补", .orange, Color.orange.opacity(0.15))
        }
        if info.reason == .holiday {
            return ("休", .teal, Color.teal.opacity(0.15))
        }
        return nil
    }

    private var cellBackground: Color {
        if info.leave == .unpaid {
            return Color.pink.opacity(colorScheme == .dark ? 0.14 : 0.08)
        }
        if info.leave == .paid {
            return Color.blue.opacity(colorScheme == .dark ? 0.14 : 0.07)
        }
        if info.reason == .holiday {
            return Color.teal.opacity(colorScheme == .dark ? 0.14 : 0.07)
        }
        if info.base == .rest {
            return AppChrome.subtleSurface(colorScheme)
        }
        return AppChrome.elevatedCard(colorScheme)
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text("\(dayNumber)")
                        .font(.system(size: 14, weight: isToday ? .bold : .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isToday ? palette.accent : (info.base == .rest ? .secondary : .primary))

                    Spacer()

                    if let badge = badgeInfo {
                        Text(badge.text)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(badge.fg)
                            .padding(.horizontal, 4.5)
                            .padding(.vertical, 1.5)
                            .background(badge.bg, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                }

                Spacer(minLength: 0)

                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 10, weight: info.holidayName != nil ? .semibold : .regular))
                        .foregroundStyle(subtitleStyle)
                        .lineLimit(1)
                }
            }
            .padding(7)
            .frame(height: 58)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(cellBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(
                        isToday || isSelected ? palette.accent : (hovered ? Color.primary.opacity(0.22) : AppChrome.hairlineBorder(colorScheme)),
                        lineWidth: (isToday || isSelected) ? 1.5 : 0.5
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

private struct DayMarkMenuView: View {
    let date: Date
    let dateKey: String
    let currentMark: DayMark?
    let info: DayInfo
    let onSelect: (DayMark?) -> Void

    private var headerTitle: String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "M月d日 EEEE"
        return df.string(from: date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(headerTitle)
                    .font(.system(size: 12.5, weight: .semibold))
                let lunar = LunarFormatter.fullLabel(for: date)
                if !lunar.isEmpty {
                    Text(lunar + (info.holidayName.map { " · \($0)" } ?? ""))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 2)

            Divider()

            markButton(title: "按默认日历规则", icon: "arrow.uturn.backward", mark: nil)

            ForEach(DayMark.allCases) { mark in
                markButton(title: mark.displayName, icon: iconForMark(mark), mark: mark)
            }
        }
        .padding(10)
        .frame(width: 200)
    }

    private func iconForMark(_ mark: DayMark) -> String {
        switch mark {
        case .work: return "briefcase.fill"
        case .rest: return "moon.stars.fill"
        case .paidLeave: return "sun.max.fill"
        case .unpaidLeave: return "minus.circle"
        }
    }

    private func markButton(title: String, icon: String, mark: DayMark?) -> some View {
        let selected = (currentMark == mark)
        return Button {
            onSelect(mark)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11.5))
                    .frame(width: 16)
                Text(title)
                    .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
            .background(selected ? Color.accentColor.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }
}

private struct StatPill: View {
    let label: String
    let value: String
    let accent: Color
    let colorScheme: ColorScheme

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(AppChrome.subtleSurface(colorScheme), in: Capsule())
        .overlay(
            Capsule().stroke(AppChrome.hairlineBorder(colorScheme), lineWidth: 0.5)
        )
    }
}

private struct LegendItem: View {
    let dotColor: Color
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}
