import AppKit
import SwiftUI

@MainActor
final class WindowControllers {
    private let state: AppState
    private var calendarWindow: NSWindow?
    private var settingsWindow: NSWindow?

    init(state: AppState) {
        self.state = state
    }

    func showCalendar() {
        let window: NSWindow
        if let existing = calendarWindow {
            window = existing
        } else {
            let view = CalendarWindowView(state: state)
            let hosting = NSHostingController(rootView: view)
            let w = NSWindow(contentViewController: hosting)
            w.title = "月历与调休标记"
            w.setContentSize(NSSize(width: 680, height: 550))
            w.minSize = NSSize(width: 660, height: 540)
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.center()
            calendarWindow = w
            window = w
        }
        AppChrome.applyAppearance(state.settings.appearanceMode)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func showSettings() {
        let window: NSWindow
        if let existing = settingsWindow {
            window = existing
        } else {
            let view = SettingsWindowView(state: state)
            let hosting = NSHostingController(rootView: view)
            let w = NSWindow(contentViewController: hosting)
            w.title = "上班鼓励器 · 设置"
            w.setContentSize(NSSize(width: 540, height: 560))
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.titlebarAppearsTransparent = true
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
            window = w
        }
        AppChrome.applyAppearance(state.settings.appearanceMode)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}
