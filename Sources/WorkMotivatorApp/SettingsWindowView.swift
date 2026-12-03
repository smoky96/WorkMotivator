import SwiftUI
import WorkMotivatorCore

struct SettingsWindowView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case schedule = "薪资排班"
        case appearance = "外观显示"
        case system = "提醒与系统"

        var id: String { rawValue }
    }

    @Bindable var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedTab: Tab = .schedule

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedTab) {
                ForEach(Tab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch selectedTab {
                    case .schedule:
                        ScheduleSettingsTab(state: state)
                    case .appearance:
                        AppearanceSettingsTab(state: state)
                    case .system:
                        SystemSettingsTab(state: state)
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 540, height: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - Tab 1: 薪资排班

private struct ScheduleSettingsTab: View {
    @Bindable var state: AppState
    @State private var salaryText: String = ""
    @State private var newCheerText: String = ""

    private let weekdayItems: [(weekday: Int, label: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")
    ]

    private var validation: ScheduleValidation {
        WorkCalculator.validateSchedule(state.settings)
    }

    private var currentMonthLastWorkdayLabel: String? {
        let cal = WorkCalculator.gregorianCalendar()
        let comps = cal.dateComponents([.year, .month], from: state.snapshot.now)
        guard let y = comps.year, let m = comps.month,
              let date = WorkCalculator.paydayDate(year: y, month: m, settings: state.settings, calendar: cal) else {
            return nil
        }
        let dc = cal.dateComponents([.month, .day], from: date)
        guard let dm = dc.month, let dd = dc.day else { return nil }
        return "\(dm)月\(dd)日"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !validation.isValid, let msg = validation.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(msg)
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            SettingsSectionCard(title: "薪资与发薪日") {
                HStack {
                    Text("税前月薪")
                        .frame(width: 90, alignment: .leading)
                    HStack(spacing: 4) {
                        Text("¥")
                            .foregroundStyle(.secondary)
                        TextField("15000", text: $salaryText)
                            .textFieldStyle(.roundedBorder)
                            .monospacedDigit()
                            .frame(width: 140)
                            .onChange(of: salaryText) { _, newValue in
                                let filtered = newValue.filter { $0.isNumber || $0 == "." }
                                if filtered != newValue { salaryText = filtered }
                                if let val = Double(filtered), val > 0 {
                                    state.updateSettings { $0.monthlySalary = val }
                                }
                            }
                    }
                    Spacer()
                }

                Divider().opacity(0.4)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("日薪口径")
                            .frame(width: 90, alignment: .leading)
                        Picker("", selection: Binding(
                            get: { state.settings.wageMode },
                            set: { mode in state.updateSettings { $0.wageMode = mode } }
                        )) {
                            ForEach(WageCalculationMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                    Text(state.settings.wageMode.descriptionText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 94)
                }

                Divider().opacity(0.4)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("每月发薪日")
                            .frame(width: 90, alignment: .leading)
                        Toggle("启用", isOn: Binding(
                            get: { state.settings.payday != nil },
                            set: { on in state.updateSettings { $0.payday = on ? ($0.payday ?? .fixedDay(10)) : nil } }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)

                        if let rule = state.settings.payday {
                            Picker("", selection: Binding(
                                get: { rule },
                                set: { newRule in state.updateSettings { $0.payday = newRule } }
                            )) {
                                Text("每月最后一个工作日").tag(PaydayRule.lastWorkday)
                                Divider()
                                ForEach(1...31, id: \.self) { d in
                                    Text("每月 \(d) 日").tag(PaydayRule.fixedDay(d))
                                }
                            }
                            .frame(width: 168)
                            .labelsHidden()
                        } else {
                            Text("不显示发薪日倒计时")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    if state.settings.payday == .lastWorkday, let resolved = currentMonthLastWorkdayLabel {
                        Text("本月预计发薪日：\(resolved)（自动结合节假日与排班）")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 94)
                    }
                }
            }

            SettingsSectionCard(title: "工作时段与排班") {
                HStack {
                    Text("上下班时间")
                        .frame(width: 90, alignment: .leading)
                    MinutesTimePicker(minutes: Binding(
                        get: { state.settings.startMinutes },
                        set: { val in state.updateSettings { $0.startMinutes = val } }
                    ))
                    Text("至")
                        .foregroundStyle(.secondary)
                    MinutesTimePicker(minutes: Binding(
                        get: { state.settings.endMinutes },
                        set: { val in state.updateSettings { $0.endMinutes = val } }
                    ))
                    Spacer()
                }

                Divider().opacity(0.4)

                HStack {
                    Text("午休扣除")
                        .frame(width: 90, alignment: .leading)
                    Toggle("", isOn: Binding(
                        get: { state.settings.lunchEnabled },
                        set: { on in state.updateSettings { $0.lunchEnabled = on } }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)

                    if state.settings.lunchEnabled {
                        MinutesTimePicker(minutes: Binding(
                            get: { state.settings.lunchStartMinutes },
                            set: { val in state.updateSettings { $0.lunchStartMinutes = val } }
                        ))
                        Text("至")
                            .foregroundStyle(.secondary)
                        MinutesTimePicker(minutes: Binding(
                            get: { state.settings.lunchEndMinutes },
                            set: { val in state.updateSettings { $0.lunchEndMinutes = val } }
                        ))
                    } else {
                        Text("不扣除午休时长")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                Divider().opacity(0.4)

                HStack(alignment: .center) {
                    Text("每周工作日")
                        .frame(width: 90, alignment: .leading)

                    HStack(spacing: 6) {
                        ForEach(weekdayItems, id: \.weekday) { item in
                            let isOn = state.settings.workWeekdays.contains(item.weekday)
                            Button {
                                state.updateSettings { cfg in
                                    if cfg.workWeekdays.contains(item.weekday) {
                                        if cfg.workWeekdays.count > 1 {
                                            cfg.workWeekdays.remove(item.weekday)
                                        }
                                    } else {
                                        cfg.workWeekdays.insert(item.weekday)
                                    }
                                }
                            } label: {
                                Text(item.label)
                                    .font(.system(size: 12, weight: isOn ? .semibold : .regular))
                                    .frame(width: 28, height: 26)
                                    .foregroundStyle(isOn ? Color.white : Color.primary)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(isOn ? Color.accentColor : Color.secondary.opacity(0.14))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Spacer()
                }
            }

            SettingsSectionCard(title: "自定义鼓励语") {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(state.settings.cheers.enumerated()), id: \.offset) { idx, line in
                        HStack(spacing: 8) {
                            Text(line)
                                .font(.system(size: 12))
                                .lineLimit(1)
                            Spacer()
                            if state.settings.cheers.count > 1 {
                                Button {
                                    state.updateSettings { cfg in
                                        if idx < cfg.cheers.count {
                                            cfg.cheers.remove(at: idx)
                                        }
                                    }
                                } label: {
                                    Image(systemName: "minus.circle")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    HStack(spacing: 8) {
                        TextField("新增一条鼓励语（最多 40 字）", text: $newCheerText)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit(addCheer)
                        Button("添加", action: addCheer)
                            .disabled(newCheerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    HStack {
                        Spacer()
                        Button("恢复默认文案") {
                            state.updateSettings { $0.cheers = AppSettings.defaultCheers }
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 11.5))
                    }
                }
            }
        }
        .onAppear {
            salaryText = String(format: "%.0f", state.settings.monthlySalary)
        }
    }

    private func addCheer() {
        let trimmed = String(newCheerText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !trimmed.isEmpty else { return }
        state.updateSettings { $0.cheers.append(trimmed) }
        newCheerText = ""
    }
}

// MARK: - Tab 2: 外观显示

private struct AppearanceSettingsTab: View {
    @Bindable var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsSectionCard(title: "菜单栏常驻模式") {
                Picker("顶栏显示", selection: Binding(
                    get: { state.settings.menuBarMode },
                    set: { mode in state.updateSettings { $0.menuBarMode = mode } }
                )) {
                    ForEach(MenuBarDisplayMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            SettingsSectionCard(title: "主题色系与深浅模式") {
                HStack(spacing: 10) {
                    ForEach(AccentTheme.allCases) { theme in
                        let pal = theme.palette(for: colorScheme)
                        let selected = state.settings.accentTheme == theme
                        Button {
                            state.updateSettings { $0.accentTheme = theme }
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: pal.swatchGradient,
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 28, height: 28)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(.white.opacity(0.9), lineWidth: selected ? 2 : 0)
                                    )
                                    .overlay(
                                        Circle()
                                            .stroke(selected ? pal.accent : .clear, lineWidth: 2)
                                            .padding(-3)
                                    )
                                Text(theme.displayName)
                                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? .primary : .secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider().opacity(0.4)

                HStack {
                    Text("外观模式")
                        .frame(width: 90, alignment: .leading)
                    Picker("", selection: Binding(
                        get: { state.settings.appearanceMode },
                        set: { mode in state.updateSettings { $0.appearanceMode = mode } }
                    )) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }

            SettingsSectionCard(title: "今日卡片显示模块") {
                ToggleRow(title: "工时进度条", isOn: Binding(
                    get: { state.settings.showCardProgress },
                    set: { v in state.updateSettings { $0.showCardProgress = v } }
                ))
                ToggleRow(title: "数据指标格（秒薪 / 本月累计 / 日薪 / 时薪）", isOn: Binding(
                    get: { state.settings.showCardMetrics },
                    set: { v in state.updateSettings { $0.showCardMetrics = v } }
                ))
                ToggleRow(title: "日期栏", isOn: Binding(
                    get: { state.settings.showCardDate },
                    set: { v in state.updateSettings { $0.showCardDate = v } }
                ))
                ToggleRow(title: "显示农历", isOn: Binding(
                    get: { state.settings.showLunar },
                    set: { v in state.updateSettings { $0.showLunar = v } }
                ))
                ToggleRow(title: "发薪日倒计时", isOn: Binding(
                    get: { state.settings.showCardPayday },
                    set: { v in state.updateSettings { $0.showCardPayday = v } }
                ))
                ToggleRow(title: "底部鼓励语", isOn: Binding(
                    get: { state.settings.showCardCheer },
                    set: { v in state.updateSettings { $0.showCardCheer = v } }
                ))
            }
        }
    }
}

// MARK: - Tab 3: 提醒与系统

private struct SystemSettingsTab: View {
    @Bindable var state: AppState
    @State private var loginStatus: LaunchAtLoginManager.LoginStatus = .disabled
    @State private var loginError: String?
    @State private var permissionState: NotificationManager.PermissionState = .notDetermined
    @State private var testFeedback: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsSectionCard(title: "系统启动") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("开机自启动")
                            .font(.system(size: 13, weight: .medium))
                        Text("当前状态：\(loginStatus.label)")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                        set: { enable in
                            let result = LaunchAtLoginManager.setEnabled(enable)
                            switch result {
                            case .success(let newStatus):
                                loginStatus = newStatus
                                loginError = nil
                            case .failure(let err):
                                loginError = err.localizedDescription
                                loginStatus = LaunchAtLoginManager.currentStatus()
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(loginStatus == .unavailable)
                }
                if let loginError {
                    Text(loginError)
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                }
            }

            SettingsSectionCard(title: "节点系统通知") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("通知权限状态：\(permissionState.label)")
                            .font(.system(size: 12, weight: .medium))
                        Text("仅在工作日及设置的时间节点触发提醒")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if permissionState == .notDetermined {
                        Button("授权通知") {
                            Task {
                                _ = await NotificationManager.shared.requestAuthorization()
                                permissionState = await NotificationManager.shared.permissionState()
                                NotificationManager.shared.reschedule(using: state.settings)
                            }
                        }
                        .controlSize(.small)
                    }
                }

                Divider().opacity(0.4)

                ToggleRow(title: "午休开始提醒", isOn: Binding(
                    get: { state.settings.notifications.lunchStartEnabled },
                    set: { v in state.updateSettings { $0.notifications.lunchStartEnabled = v } }
                ))
                ToggleRow(title: "下班前 15 分钟收尾提醒", isOn: Binding(
                    get: { state.settings.notifications.beforeOffWorkEnabled },
                    set: { v in state.updateSettings { $0.notifications.beforeOffWorkEnabled = v } }
                ))
                ToggleRow(title: "下班打卡通知（含当日满勤收入）", isOn: Binding(
                    get: { state.settings.notifications.offWorkEnabled },
                    set: { v in state.updateSettings { $0.notifications.offWorkEnabled = v } }
                ))
                ToggleRow(title: "发薪日早晨提醒（09:30）", isOn: Binding(
                    get: { state.settings.notifications.paydayEnabled },
                    set: { v in state.updateSettings { $0.notifications.paydayEnabled = v } }
                ))

                Divider().opacity(0.4)

                HStack {
                    Button("发送测试通知") {
                        Task {
                            let res = await NotificationManager.shared.sendTestNotification()
                            switch res {
                            case .success:
                                testFeedback = "已发送，1 秒后弹出"
                            case .failure(let err):
                                testFeedback = err.localizedDescription
                            }
                            permissionState = await NotificationManager.shared.permissionState()
                        }
                    }
                    .controlSize(.small)

                    if let testFeedback {
                        Text(testFeedback)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }

            SettingsSectionCard(title: "关于上班鼓励器") {
                HStack {
                    Text("版本 1.0.0 · 原生 SwiftUI 菜单栏插件")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("内置 2026–2027 法定节假日与调休表")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .task {
            loginStatus = LaunchAtLoginManager.currentStatus()
            permissionState = await NotificationManager.shared.permissionState()
        }
    }
}

// MARK: - Reusable Form Components

private struct SettingsSectionCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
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
}

private struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(title, isOn: $isOn)
            .toggleStyle(.switch)
            .font(.system(size: 12.5))
    }
}

private struct MinutesTimePicker: View {
    @Binding var minutes: Int

    private var dateBinding: Binding<Date> {
        Binding<Date>(
            get: {
                let cal = Calendar.current
                let start = cal.startOfDay(for: Date())
                return cal.date(byAdding: .minute, value: minutes, to: start) ?? start
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                let h = comps.hour ?? 9
                let m = comps.minute ?? 0
                minutes = h * 60 + m
            }
        )
    }

    var body: some View {
        DatePicker("", selection: dateBinding, displayedComponents: .hourAndMinute)
            .labelsHidden()
            .datePickerStyle(.field)
            .frame(width: 78)
    }
}
