import SwiftUI
import AppKit
import WorkMotivatorCore

struct ThemePalette {
    let accent: Color
    let accentSecondary: Color
    let softFill: Color
    let atmosphericGlow: Color
    let swatchGradient: [Color]
}

extension AccentTheme {
    func palette(for colorScheme: ColorScheme) -> ThemePalette {
        let isDark = (colorScheme == .dark)
        switch self {
        case .jade:
            return ThemePalette(
                accent: isDark ? Color(red: 0.20, green: 0.83, blue: 0.60) : Color(red: 0.06, green: 0.46, blue: 0.36),
                accentSecondary: isDark ? Color(red: 0.18, green: 0.83, blue: 0.75) : Color(red: 0.05, green: 0.58, blue: 0.53),
                softFill: isDark ? Color(red: 0.06, green: 0.46, blue: 0.36).opacity(0.24) : Color(red: 0.06, green: 0.46, blue: 0.36).opacity(0.10),
                atmosphericGlow: isDark ? Color(red: 0.10, green: 0.65, blue: 0.48).opacity(0.20) : Color(red: 0.08, green: 0.60, blue: 0.45).opacity(0.12),
                swatchGradient: [Color(red: 0.06, green: 0.46, blue: 0.36), Color(red: 0.16, green: 0.70, blue: 0.55)]
            )
        case .cobalt:
            return ThemePalette(
                accent: isDark ? Color(red: 0.42, green: 0.66, blue: 0.99) : Color(red: 0.13, green: 0.34, blue: 0.76),
                accentSecondary: isDark ? Color(red: 0.49, green: 0.83, blue: 0.98) : Color(red: 0.15, green: 0.48, blue: 0.84),
                softFill: isDark ? Color(red: 0.23, green: 0.51, blue: 0.96).opacity(0.22) : Color(red: 0.13, green: 0.34, blue: 0.76).opacity(0.10),
                atmosphericGlow: isDark ? Color(red: 0.25, green: 0.55, blue: 0.96).opacity(0.20) : Color(red: 0.15, green: 0.40, blue: 0.82).opacity(0.12),
                swatchGradient: [Color(red: 0.13, green: 0.34, blue: 0.76), Color(red: 0.32, green: 0.58, blue: 0.96)]
            )
        case .amber:
            return ThemePalette(
                accent: isDark ? Color(red: 0.96, green: 0.72, blue: 0.25) : Color(red: 0.72, green: 0.36, blue: 0.06),
                accentSecondary: isDark ? Color(red: 0.98, green: 0.57, blue: 0.24) : Color(red: 0.82, green: 0.46, blue: 0.10),
                softFill: isDark ? Color(red: 0.96, green: 0.62, blue: 0.04).opacity(0.20) : Color(red: 0.72, green: 0.36, blue: 0.06).opacity(0.10),
                atmosphericGlow: isDark ? Color(red: 0.90, green: 0.55, blue: 0.12).opacity(0.18) : Color(red: 0.85, green: 0.50, blue: 0.10).opacity(0.11),
                swatchGradient: [Color(red: 0.72, green: 0.36, blue: 0.06), Color(red: 0.93, green: 0.62, blue: 0.16)]
            )
        case .rose:
            return ThemePalette(
                accent: isDark ? Color(red: 0.96, green: 0.49, blue: 0.62) : Color(red: 0.72, green: 0.14, blue: 0.35),
                accentSecondary: isDark ? Color(red: 0.95, green: 0.60, blue: 0.74) : Color(red: 0.82, green: 0.24, blue: 0.44),
                softFill: isDark ? Color(red: 0.88, green: 0.25, blue: 0.45).opacity(0.22) : Color(red: 0.72, green: 0.14, blue: 0.35).opacity(0.10),
                atmosphericGlow: isDark ? Color(red: 0.88, green: 0.25, blue: 0.45).opacity(0.18) : Color(red: 0.80, green: 0.20, blue: 0.40).opacity(0.11),
                swatchGradient: [Color(red: 0.72, green: 0.14, blue: 0.35), Color(red: 0.92, green: 0.38, blue: 0.55)]
            )
        case .graphite:
            return ThemePalette(
                accent: isDark ? Color(red: 0.82, green: 0.85, blue: 0.89) : Color(red: 0.22, green: 0.25, blue: 0.31),
                accentSecondary: isDark ? Color(red: 0.62, green: 0.66, blue: 0.72) : Color(red: 0.38, green: 0.42, blue: 0.49),
                softFill: isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.07),
                atmosphericGlow: isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05),
                swatchGradient: [Color(red: 0.22, green: 0.25, blue: 0.31), Color(red: 0.46, green: 0.50, blue: 0.57)]
            )
        }
    }
}

struct StatusVisualStyle {
    let badgeText: String
    let badgeFg: Color
    let badgeBg: Color
    let glowColor: Color
    let iconName: String
}

extension WorkSnapshot {
    func visualStyle(theme: AccentTheme, colorScheme: ColorScheme) -> StatusVisualStyle {
        let isDark = (colorScheme == .dark)
        let pal = theme.palette(for: colorScheme)

        if isHoliday {
            let fg = isDark ? Color(red: 0.36, green: 0.90, blue: 0.82) : Color(red: 0.06, green: 0.47, blue: 0.44)
            let bg = isDark ? Color(red: 0.08, green: 0.55, blue: 0.50).opacity(0.24) : Color(red: 0.06, green: 0.47, blue: 0.44).opacity(0.11)
            return StatusVisualStyle(badgeText: "法定假日", badgeFg: fg, badgeBg: bg, glowColor: fg.opacity(isDark ? 0.16 : 0.11), iconName: "flag.fill")
        }

        switch status {
        case .working:
            return StatusVisualStyle(
                badgeText: status.badgeTitle,
                badgeFg: pal.accent,
                badgeBg: pal.softFill,
                glowColor: pal.atmosphericGlow,
                iconName: "circle.fill"
            )
        case .lunch:
            let fg = isDark ? Color(red: 0.96, green: 0.75, blue: 0.36) : Color(red: 0.66, green: 0.40, blue: 0.07)
            let bg = isDark ? Color(red: 0.85, green: 0.58, blue: 0.12).opacity(0.22) : Color(red: 0.72, green: 0.45, blue: 0.08).opacity(0.11)
            return StatusVisualStyle(badgeText: status.badgeTitle, badgeFg: fg, badgeBg: bg, glowColor: fg.opacity(isDark ? 0.14 : 0.10), iconName: "cup.and.saucer.fill")
        case .beforeWork:
            let fg = isDark ? Color(red: 0.66, green: 0.72, blue: 0.82) : Color(red: 0.32, green: 0.38, blue: 0.48)
            let bg = isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.06)
            return StatusVisualStyle(badgeText: status.badgeTitle, badgeFg: fg, badgeBg: bg, glowColor: pal.atmosphericGlow.opacity(0.6), iconName: "sunrise.fill")
        case .afterWork:
            let fg = isDark ? Color(red: 0.32, green: 0.86, blue: 0.72) : Color(red: 0.06, green: 0.48, blue: 0.42)
            let bg = isDark ? Color(red: 0.08, green: 0.56, blue: 0.48).opacity(0.24) : Color(red: 0.06, green: 0.48, blue: 0.42).opacity(0.11)
            return StatusVisualStyle(badgeText: status.badgeTitle, badgeFg: fg, badgeBg: bg, glowColor: fg.opacity(isDark ? 0.16 : 0.10), iconName: "checkmark.seal.fill")
        case .restDay:
            let fg = isDark ? Color(red: 0.70, green: 0.74, blue: 0.82) : Color(red: 0.35, green: 0.39, blue: 0.46)
            let bg = isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.06)
            return StatusVisualStyle(badgeText: status.badgeTitle, badgeFg: fg, badgeBg: bg, glowColor: fg.opacity(0.07), iconName: "moon.stars.fill")
        case .paidLeave:
            let fg = isDark ? Color(red: 0.58, green: 0.74, blue: 0.98) : Color(red: 0.17, green: 0.37, blue: 0.74)
            let bg = isDark ? Color(red: 0.25, green: 0.48, blue: 0.88).opacity(0.22) : Color(red: 0.17, green: 0.37, blue: 0.74).opacity(0.10)
            return StatusVisualStyle(badgeText: status.badgeTitle, badgeFg: fg, badgeBg: bg, glowColor: fg.opacity(isDark ? 0.15 : 0.10), iconName: "sun.max.fill")
        case .unpaidLeave:
            let fg = isDark ? Color(red: 0.96, green: 0.52, blue: 0.56) : Color(red: 0.72, green: 0.14, blue: 0.24)
            let bg = isDark ? Color(red: 0.88, green: 0.22, blue: 0.32).opacity(0.22) : Color(red: 0.72, green: 0.14, blue: 0.24).opacity(0.10)
            return StatusVisualStyle(badgeText: status.badgeTitle, badgeFg: fg, badgeBg: bg, glowColor: fg.opacity(isDark ? 0.14 : 0.08), iconName: "minus.circle.fill")
        }
    }
}

enum AppChrome {
    static func hairlineBorder(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.07)
    }

    static func subtleSurface(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03)
    }

    static func elevatedCard(_ colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.065) : Color.white.opacity(0.75)
    }

    static func applyAppearance(_ mode: AppearanceMode) {
        switch mode {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}
