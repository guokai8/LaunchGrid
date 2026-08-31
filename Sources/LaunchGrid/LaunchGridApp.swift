import AppKit
import SwiftUI

@MainActor
private var retainedAppDelegate: LaunchGridApplicationDelegate?

@main
enum LaunchGridMain {
    @MainActor
    static func main() {
        let application = NSApplication.shared
        let delegate = LaunchGridApplicationDelegate()
        retainedAppDelegate = delegate
        application.delegate = delegate
        application.run()
    }
}

@MainActor
final class LaunchGridApplicationDelegate: NSObject, NSApplicationDelegate {
    private let viewModel = LaunchGridViewModel()
    private lazy var launcherWindowController = LauncherWindowController(viewModel: viewModel)
    private var settingsWindowController: SettingsWindowController?
    private var statusItem: NSStatusItem?
    private var globalDismissMonitor: Any?
    private var transientShowGraceDeadline = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        Diagnostics.runIfNeeded()
        installMainMenu()
        installNotifications()
        installExternalDismissMonitors()

        viewModel.systemIntegrationDidChange = { [weak self] in
            self?.updateSystemIntegration()
        }
        viewModel.hotKeysDidChange = { [weak self] in
            self?.updateHotKeys()
        }
        viewModel.gestureSettingsDidChange = { [weak self] in
            self?.updateGestureMonitor()
        }

        GlobalHotKeyManager.shared.toggleHandler = { [weak self] in
            self?.toggleLauncher()
        }
        TrackpadGestureMonitor.shared.openHandler = { [weak self] in
            self?.showLauncher()
        }
        TrackpadGestureMonitor.shared.closeHandler = { [weak self] in
            self?.hideLauncher()
        }
        HotCornerMonitor.shared.openHandler = { [weak self] in
            self?.showLauncher()
        }
        HotCornerMonitor.shared.closeHandler = { [weak self] in
            self?.hideAllTransientWindows()
        }
        HotCornerMonitor.shared.prefersCloseAction = { [weak self] in
            self?.launcherWindowController.isVisible == true || self?.settingsWindowController?.isVisible == true
        }
        updateHotKeys()
        updateGestureMonitor()

        updateSystemIntegration()
        showLauncher()

        Task {
            await viewModel.refreshApps()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showLauncher()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationDidResignActive(_ notification: Notification) {
        guard Date() >= transientShowGraceDeadline else {
            return
        }
        hideAllTransientWindows()
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        for url in urls {
            viewModel.addCustomApp(url: url)
        }
        showLauncher()
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu(title: "LaunchGrid")
        menu.addItem(menuItem("Show LaunchGrid", action: #selector(toggleLauncherFromMenu(_:)), keyEquivalent: ""))
        menu.addItem(menuItem("Settings...", action: #selector(showSettingsWindow(_:)), keyEquivalent: ""))
        menu.addItem(menuItem("Refresh Apps", action: #selector(refreshAppsFromMenu(_:)), keyEquivalent: ""))

        let folderItems = viewModel.visibleItems.compactMap { item -> (LaunchFolder, [AppInfo])? in
            guard case .folder(let folder, let apps) = item else {
                return nil
            }
            return (folder, apps)
        }
        let appItems = viewModel.visibleItems.compactMap { item -> AppInfo? in
            guard case .app(let app) = item else {
                return nil
            }
            return app
        }

        if !folderItems.isEmpty || !appItems.isEmpty {
            menu.addItem(.separator())
        }

        for (folder, apps) in folderItems.prefix(8) {
            let item = NSMenuItem(title: folder.name, action: #selector(openDockFolder(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = folder.id

            let submenu = NSMenu(title: folder.name)
            let openFolder = NSMenuItem(title: "Open Folder", action: #selector(openDockFolder(_:)), keyEquivalent: "")
            openFolder.target = self
            openFolder.representedObject = folder.id
            submenu.addItem(openFolder)
            if !apps.isEmpty {
                submenu.addItem(.separator())
                for app in apps.prefix(16) {
                    submenu.addItem(dockAppMenuItem(app))
                }
            }
            item.submenu = submenu
            menu.addItem(item)
        }

        if !folderItems.isEmpty, !appItems.isEmpty {
            menu.addItem(.separator())
        }

        for app in appItems.prefix(24) {
            menu.addItem(dockAppMenuItem(app))
        }

        return menu
    }

    func applicationWillTerminate(_ notification: Notification) {
        var options = NSApp.presentationOptions
        options.remove(.autoHideDock)
        NSApp.presentationOptions = options

        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        if let globalDismissMonitor {
            NSEvent.removeMonitor(globalDismissMonitor)
        }
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func showSettingsNotification(_ notification: Notification) {
        showSettingsWindow(nil)
    }

    @objc private func hideLauncherNotification(_ notification: Notification) {
        hideLauncher()
    }

    @objc private func activeApplicationDidChange(_ notification: Notification) {
        guard let activatedApp = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              activatedApp.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            return
        }
        hideTransientWindowsAfterExternalInteraction()
    }

    @objc private func showSettingsWindow(_ sender: Any?) {
        protectTransientShow()
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        settingsController().show()
    }

    @objc private func refreshAppsFromMenu(_ sender: Any?) {
        Task {
            await viewModel.refreshApps()
        }
    }

    @objc private func clearSearchFromMenu(_ sender: Any?) {
        viewModel.searchText = ""
    }

    @objc private func openDockApp(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let app = viewModel.apps.first(where: { $0.id == id }) else {
            return
        }
        viewModel.launch(app)
    }

    @objc private func openDockFolder(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else {
            return
        }
        viewModel.openFolder(id)
        showLauncher()
    }

    @objc private func toggleLauncherFromMenu(_ sender: Any?) {
        toggleLauncher()
    }

    @objc private func hideLauncherFromMenu(_ sender: Any?) {
        hideAllTransientWindows()
    }

    @objc private func showLauncherFromStatusMenu(_ sender: Any?) {
        showLauncher()
    }

    @objc private func hideWindowsFromStatusMenu(_ sender: Any?) {
        hideAllTransientWindows()
    }

    private func installNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(showSettingsNotification(_:)),
            name: .launchGridShowSettings,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(hideLauncherNotification(_:)),
            name: .launchGridHideLauncher,
            object: nil
        )
    }

    private func installExternalDismissMonitors() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(activeApplicationDidChange(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )

        globalDismissMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                self?.hideTransientWindowsAfterExternalInteraction(at: NSEvent.mouseLocation)
            }
        }
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "LaunchGrid")

        appMenu.addItem(menuItem("Show LaunchGrid", action: #selector(toggleLauncherFromMenu(_:)), keyEquivalent: " "))
        appMenu.addItem(menuItem("Settings...", action: #selector(showSettingsWindow(_:)), keyEquivalent: ","))
        appMenu.addItem(.separator())
        appMenu.addItem(menuItem("Refresh Apps", action: #selector(refreshAppsFromMenu(_:)), keyEquivalent: "r"))
        appMenu.addItem(menuItem("Clear Search", action: #selector(clearSearchFromMenu(_:)), keyEquivalent: "\u{1b}"))
        appMenu.addItem(.separator())
        appMenu.addItem(menuItem("Hide LaunchGrid", action: #selector(hideLauncherFromMenu(_:)), keyEquivalent: "h"))
        appMenu.addItem(.separator())
        appMenu.addItem(quitMenuItem())

        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)
        NSApp.mainMenu = mainMenu
    }

    private func menuItem(_ title: String, action: Selector, keyEquivalent: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    private func quitMenuItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Quit LaunchGrid", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.target = NSApp
        return item
    }

    private func dockAppMenuItem(_ app: AppInfo) -> NSMenuItem {
        let item = NSMenuItem(title: app.displayName, action: #selector(openDockApp(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = app.id
        return item
    }

    private func updateSystemIntegration() {
        NSApp.setActivationPolicy(viewModel.showDockIcon ? .regular : .accessory)

        var options = NSApp.presentationOptions
        if viewModel.hideSystemDock {
            options.insert(.autoHideDock)
        } else {
            options.remove(.autoHideDock)
        }
        NSApp.presentationOptions = options

        launcherWindowController.applyDisplayMode(
            fullScreen: viewModel.launchesFullScreen,
            displayPolicy: viewModel.displayPolicy,
            pinnedDisplayID: viewModel.pinnedDisplayID,
            lastUsedDisplayID: viewModel.lastUsedDisplayID
        ) { [weak self] displayID in
            self?.viewModel.setLastUsedDisplayID(displayID)
        }
        updateStatusItem()
    }

    private func updateStatusItem() {
        guard viewModel.showMenuBarIcon else {
            if let statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
                self.statusItem = nil
            }
            return
        }

        let item: NSStatusItem
        if let existingItem = statusItem {
            item = existingItem
        } else {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            statusItem = item
        }

        if let button = item.button {
            let image = NSImage(
                systemSymbolName: "square.grid.3x3.fill",
                accessibilityDescription: "LaunchGrid"
            )
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageOnly
            button.toolTip = "LaunchGrid"
        }

        item.menu = makeStatusMenu()
    }

    private func makeStatusMenu() -> NSMenu {
        let menu = NSMenu(title: "LaunchGrid")
        menu.addItem(menuItem("Show LaunchGrid", action: #selector(showLauncherFromStatusMenu(_:)), keyEquivalent: ""))
        menu.addItem(menuItem("Settings...", action: #selector(showSettingsWindow(_:)), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(menuItem("Refresh Apps", action: #selector(refreshAppsFromMenu(_:)), keyEquivalent: ""))
        menu.addItem(menuItem("Hide Windows", action: #selector(hideWindowsFromStatusMenu(_:)), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(quitMenuItem())
        return menu
    }

    private func updateHotKeys() {
        GlobalHotKeyManager.shared.registerHotKeys(
            enableF4: viewModel.enableF4Shortcut,
            enableCommandOptionSpace: viewModel.enableCommandOptionSpaceShortcut
        )
    }

    private func updateGestureMonitor() {
        TrackpadGestureMonitor.shared.update(
            isEnabled: viewModel.enableTrackpadGesture,
            sensitivity: viewModel.trackpadGestureSensitivity
        )
    }

    private func showLauncher() {
        protectTransientShow()
        updateSystemIntegration()
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        launcherWindowController.show(
            displayPolicy: viewModel.displayPolicy,
            pinnedDisplayID: viewModel.pinnedDisplayID,
            lastUsedDisplayID: viewModel.lastUsedDisplayID
        ) { [weak self] displayID in
            self?.viewModel.setLastUsedDisplayID(displayID)
        }
    }

    private func hideLauncher() {
        launcherWindowController.hide()

        let hasVisibleWindow = NSApp.windows.contains { window in
            window.isVisible && window !== launcherWindowController.window
        }
        if !hasVisibleWindow {
            NSApp.hide(nil)
        }
    }

    private func toggleLauncher() {
        if launcherWindowController.isVisible {
            hideLauncher()
        } else {
            showLauncher()
        }
    }

    private func hideAllTransientWindows() {
        launcherWindowController.hide()
        settingsWindowController?.hide()
        settingsWindowController = nil
        viewModel.closeFolder()
        NSApp.hide(nil)
    }

    private func hideTransientWindowsAfterExternalInteraction(at point: NSPoint? = nil) {
        guard Date() >= transientShowGraceDeadline else {
            return
        }
        guard launcherWindowController.isVisible || settingsWindowController?.isVisible == true else {
            return
        }
        if let point, transientWindowFramesContain(point) {
            return
        }
        hideAllTransientWindows()
    }

    private func transientWindowFramesContain(_ point: NSPoint) -> Bool {
        let windows = [
            launcherWindowController.window,
            settingsWindowController?.window
        ]
        return windows.contains { window in
            guard let window, window.isVisible else {
                return false
            }
            return window.frame.contains(point)
        }
    }

    private func settingsController() -> SettingsWindowController {
        if let settingsWindowController {
            return settingsWindowController
        }

        let controller = SettingsWindowController(viewModel: viewModel)
        controller.didHide = { [weak self, weak controller] in
            guard let self, let controller, self.settingsWindowController === controller else {
                return
            }
            self.settingsWindowController = nil
        }
        settingsWindowController = controller
        return controller
    }

    private func protectTransientShow() {
        transientShowGraceDeadline = Date().addingTimeInterval(0.7)
    }
}

@MainActor
private final class LauncherPanelWindow: NSWindow {
    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        true
    }
}

@MainActor
final class LauncherWindowController: NSWindowController, NSWindowDelegate {
    private let defaultSize = NSSize(width: 1040, height: 700)
    private let minimumSize = NSSize(width: 920, height: 620)
    private let maximumSize = NSSize(width: 1180, height: 780)
    private var usesFullScreenFrame = false

    var isVisible: Bool {
        window?.isVisible == true
    }

    init(viewModel: LaunchGridViewModel) {
        let content = ContentView(viewModel: viewModel)
            .frame(minWidth: 920, idealWidth: 1040, maxWidth: 1180, minHeight: 620, idealHeight: 700, maxHeight: 780)
        let hostingView = NSHostingView(rootView: content)
        let initialFrame = NSRect(origin: .zero, size: defaultSize)
        let window = LauncherPanelWindow(
            contentRect: initialFrame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        window.contentView = hostingView
        window.title = "LaunchGrid"
        window.identifier = NSUserInterfaceItemIdentifier("LaunchGridLauncherWindow")
        window.minSize = minimumSize
        window.maxSize = maximumSize
        window.contentMinSize = minimumSize
        window.contentMaxSize = maximumSize
        window.isRestorable = false
        window.setFrameAutosaveName("")
        window.tabbingMode = .disallowed
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isMovableByWindowBackground = false
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .transient, .ignoresCycle]

        super.init(window: window)
        window.delegate = self
        center(on: screenContainingMouse() ?? NSScreen.main)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(
        displayPolicy: LauncherDisplayPolicy,
        pinnedDisplayID: UInt32?,
        lastUsedDisplayID: UInt32?,
        recordDisplay: (UInt32?) -> Void
    ) {
        guard let window else {
            return
        }

        let screen = targetScreen(
            policy: displayPolicy,
            pinnedDisplayID: pinnedDisplayID,
            lastUsedDisplayID: lastUsedDisplayID
        )

        if !usesFullScreenFrame {
            center(on: screen)
            window.setContentSize(defaultSize)
        } else if let screen {
            window.setFrame(screen.frame, display: true, animate: window.isVisible)
        }

        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.makeFirstResponder(window.contentView)
        recordDisplay(window.screen?.displayID ?? screen?.displayID)
    }

    func hide() {
        window?.orderOut(nil)
        NotificationCenter.default.post(name: .launchGridReduceMemoryFootprint, object: nil)
    }

    func applyDisplayMode(
        fullScreen: Bool,
        displayPolicy: LauncherDisplayPolicy,
        pinnedDisplayID: UInt32?,
        lastUsedDisplayID: UInt32?,
        recordDisplay: (UInt32?) -> Void
    ) {
        guard let window else {
            return
        }

        let screen = targetScreen(
            policy: displayPolicy,
            pinnedDisplayID: pinnedDisplayID,
            lastUsedDisplayID: lastUsedDisplayID
        )

        if fullScreen {
            usesFullScreenFrame = true
            window.minSize = .zero
            window.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            window.contentMinSize = .zero
            window.contentMaxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            if let screen {
                window.setFrame(screen.frame, display: true, animate: window.isVisible)
                recordDisplay(screen.displayID)
            }
            return
        }

        usesFullScreenFrame = false
        window.minSize = minimumSize
        window.maxSize = maximumSize
        window.contentMinSize = minimumSize
        window.contentMaxSize = maximumSize
        window.setContentSize(defaultSize)
        center(on: screen)
        recordDisplay(window.screen?.displayID ?? screen?.displayID)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    private func center(on screen: NSScreen?) {
        guard let window else {
            return
        }

        let visibleFrame = screen?.visibleFrame ?? NSScreen.main?.visibleFrame
        guard let visibleFrame else {
            window.setContentSize(defaultSize)
            return
        }

        let width = min(max(defaultSize.width, minimumSize.width), min(maximumSize.width, visibleFrame.width - 40))
        let height = min(max(defaultSize.height, minimumSize.height), min(maximumSize.height, visibleFrame.height - 40))
        let frame = NSRect(
            x: visibleFrame.midX - width / 2,
            y: visibleFrame.midY - height / 2,
            width: width,
            height: height
        )
        window.setFrame(frame, display: true)
    }

    private func screenContainingMouse() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouseLocation) }
    }

    private func targetScreen(
        policy: LauncherDisplayPolicy,
        pinnedDisplayID: UInt32?,
        lastUsedDisplayID: UInt32?
    ) -> NSScreen? {
        switch policy {
        case .followsMouse:
            return screenContainingMouse() ?? window?.screen ?? NSScreen.main
        case .activeScreen:
            return NSApp.keyWindow?.screen ?? NSApp.mainWindow?.screen ?? screenContainingMouse() ?? NSScreen.main
        case .lastUsedScreen:
            return screen(with: lastUsedDisplayID) ?? window?.screen ?? screenContainingMouse() ?? NSScreen.main
        case .pinnedDisplay:
            return screen(with: pinnedDisplayID) ?? screenContainingMouse() ?? NSScreen.main
        case .mainDisplay:
            return NSScreen.main ?? screenContainingMouse()
        }
    }

    private func screen(with displayID: UInt32?) -> NSScreen? {
        guard let displayID else {
            return nil
        }
        return NSScreen.screens.first { $0.displayID == displayID }
    }
}

@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let contentSize = NSSize(width: 780, height: 640)
    var didHide: (() -> Void)?

    var isVisible: Bool {
        window?.isVisible == true
    }

    init(viewModel: LaunchGridViewModel) {
        let content = SettingsView(viewModel: viewModel)
            .frame(width: contentSize.width, height: contentSize.height)
        let hostingView = NSHostingView(rootView: content)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )

        window.contentView = hostingView
        window.title = "LaunchGrid Settings"
        window.identifier = NSUserInterfaceItemIdentifier("LaunchGridSettingsWindow")
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.setFrameAutosaveName("")
        window.tabbingMode = .disallowed
        window.contentMinSize = contentSize
        window.contentMaxSize = contentSize
        window.level = .floating
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isMovableByWindowBackground = true
        window.animationBehavior = .utilityWindow

        super.init(window: window)
        window.delegate = self
        window.center()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        if window?.isMiniaturized == true {
            window?.deminiaturize(nil)
        }
        window?.setContentSize(contentSize)
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }

    func hide() {
        window?.orderOut(nil)
        didHide?()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        didHide?()
        return false
    }
}
