import AppKit
import Observation
import SwiftUI
import WorkMotivatorCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var popoverHostingController: NSHostingController<TodayPopoverView>!
    private var contextMenu: NSMenu!
    private var eventMonitor: Any?

    private var appState: AppState!
    private var windowControllers: WindowControllers!

    private var lastBadgeSpec: MenuBarBadgeSpec?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        appState = AppState()
        windowControllers = WindowControllers(state: appState)

        setupPopover()
        setupContextMenu()
        setupStatusItem()
        observeStateChanges()
        observePopoverLayoutChanges()
        observeSystemEvents()

        if CommandLine.arguments.contains("--open-popover") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.openPopover()
            }
        }
    }

    // MARK: - Setup

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
            button.attributedTitle = NSAttributedString(string: "")
        }
        refreshStatusItemAppearance()
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        let contentView = TodayPopoverView(
            state: appState,
            onOpenCalendar: { [weak self] in
                self?.closePopover()
                self?.windowControllers.showCalendar()
            },
            onOpenSettings: { [weak self] in
                self?.closePopover()
                self?.windowControllers.showSettings()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
        let hosting = NSHostingController(rootView: contentView)
        hosting.sizingOptions = [.preferredContentSize]
        popoverHostingController = hosting
        popover.contentViewController = hosting
        syncPopoverSize()
    }

    private func syncPopoverSize() {
        guard let hosting = popoverHostingController else { return }
        let measured = hosting.sizeThatFits(in: NSSize(width: 356, height: 2000))
        let targetHeight = max(240, ceil(measured.height))
        let targetSize = NSSize(width: 356, height: targetHeight)
        if abs(popover.contentSize.width - targetSize.width) > 1 ||
            abs(popover.contentSize.height - targetSize.height) > 1 {
            hosting.preferredContentSize = targetSize
            popover.contentSize = targetSize
        }
    }

    private func setupContextMenu() {
        contextMenu = NSMenu()
    }

    private func rebuildContextMenu() {
        contextMenu.removeAllItems()

        let modeHeader = NSMenuItem(title: "顶栏显示模式", action: nil, keyEquivalent: "")
        modeHeader.isEnabled = false
        contextMenu.addItem(modeHeader)

        for mode in MenuBarDisplayMode.allCases {
            let item = NSMenuItem(title: mode.displayName, action: #selector(selectMenuBarMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = (appState.settings.menuBarMode == mode) ? .on : .off
            contextMenu.addItem(item)
        }

        contextMenu.addItem(.separator())

        let calItem = NSMenuItem(title: "打开月历...", action: #selector(openCalendarFromMenu), keyEquivalent: "m")
        calItem.target = self
        contextMenu.addItem(calItem)

        let setItem = NSMenuItem(title: "打开设置...", action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        setItem.target = self
        contextMenu.addItem(setItem)

        contextMenu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出上班鼓励器", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        contextMenu.addItem(quitItem)
    }

    // MARK: - Observation

    private func observeStateChanges() {
        withObservationTracking {
            _ = appState.menuBarBadgeSpec
            _ = appState.settings.menuBarMode
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.refreshStatusItemAppearance()
                self?.observeStateChanges()
            }
        }
    }

    private func observePopoverLayoutChanges() {
        withObservationTracking {
            _ = appState.snapshot.status
            _ = appState.settings.showCardProgress
            _ = appState.settings.showCardMetrics
            _ = appState.settings.showCardDate
            _ = appState.settings.showCardPayday
            _ = appState.settings.showCardCheer
            _ = appState.settings.showLunar
            _ = appState.settings.payday
            _ = appState.cheerIndex
        } onChange: { [weak self] in
            Task { @MainActor in
                if self?.popover.isShown == true {
                    self?.syncPopoverSize()
                }
                self?.observePopoverLayoutChanges()
            }
        }
    }

    private func observeSystemEvents() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.appState.refreshNow()
                NotificationManager.shared.reschedule(using: self?.appState.settings ?? AppSettings())
            }
        }

        NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.appState.refreshNow()
                NotificationManager.shared.reschedule(using: self?.appState.settings ?? AppSettings())
            }
        }
    }

    private func refreshStatusItemAppearance() {
        guard let button = statusItem.button else { return }

        let spec = appState.menuBarBadgeSpec
        if spec != lastBadgeSpec {
            lastBadgeSpec = spec
            let img = MenuBarIconRenderer.render(spec)
            img.accessibilityDescription = "上班鼓励器"
            button.image = img
        }
    }

    // MARK: - Actions

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            closePopover()
            rebuildContextMenu()
            statusItem.menu = contextMenu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        if popover.isShown {
            closePopover()
        } else {
            openPopover()
        }
    }

    private func openPopover() {
        guard let button = statusItem.button else { return }
        AppChrome.applyAppearance(appState.settings.appearanceMode)
        appState.isPopoverShown = true
        syncPopoverSize()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)

        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                if self?.popover.isShown == true {
                    self?.closePopover()
                }
            }
        }
    }

    private func closePopover() {
        popover.performClose(nil)
        appState.isPopoverShown = false
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    func popoverDidClose(_ notification: Notification) {
        appState.isPopoverShown = false
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    @objc private func selectMenuBarMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = MenuBarDisplayMode(rawValue: raw) else { return }
        appState.updateSettings { $0.menuBarMode = mode }
    }

    @objc private func openCalendarFromMenu() {
        windowControllers.showCalendar()
    }

    @objc private func openSettingsFromMenu() {
        windowControllers.showSettings()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
