//
//  TisaDynamicIslandApp.swift
//  TisaDynamicIslandApp
//
//

import AIUsageKit
import AVFoundation
import Combine
import Defaults
import KeyboardShortcuts
import Sparkle
import SwiftUI

@main
struct TisaDynamicIslandApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Default(.menubarIcon) var showMenuBarIcon

    var body: some Scene {
        MenuBarExtra("Super Notch", systemImage: "sparkle", isInserted: $showMenuBarIcon) {
            appMenu
        }
    }

    @ViewBuilder private var appMenu: some View {
        Button("Settings") {
            DispatchQueue.main.async {
                SettingsWindowController.shared.showWindow()
            }
        }
        .keyboardShortcut(KeyEquivalent(","), modifiers: .command)
        if ProAccess.shared.isPro {
            Button("Khmer Photo Booth") { DispatchQueue.main.async { KhmerStampPanelController.shared.show() } }
            Button("AI Usage") { DispatchQueue.main.async { AIUsageWindow.shared.show() } }
            Button("Health Monitor") { DispatchQueue.main.async { appDelegate.openNotchUnderMouse(tab: .healthMonitor) } }
            Button("Super Notch Fan Studio") { DispatchQueue.main.async { FanStudio.shared.showWindow() } }
        } else {
            Button("Unlock Super Notch Pro…") { SettingsWindowController.shared.showPro() }
        }
        if let updaterController = appDelegate.updaterController {
            CheckForUpdatesView(updater: updaterController.updater)
        }
        Divider()
        Button("Restart Super Notch") {
            ApplicationRelauncher.restart()
        }
        Button("Quit", role: .destructive) {
            NSApplication.shared.terminate(self)
        }
        .keyboardShortcut(KeyEquivalent("Q"), modifiers: .command)
    }
}

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    @Published private(set) var updaterController: SPUStandardUpdaterController?
    /// Runs before anything else reads a setting: the app used to be sandboxed.
    private let migratedSettings: Void = SandboxMigration.run()
    /// Then moves folders named after the app's old name (Tisa Dynamic Island).
    private let renamedFolders: Void = RenameMigration.run()
    private let framePacing = WindowFramePacing()
    var statusItem: NSStatusItem?
    var windows: [String: NSWindow] = [:] // UUID -> NSWindow
    var viewModels: [String: TisaViewModel] = [:] // UUID -> TisaViewModel
    var window: NSWindow?
    private lazy var vm = TisaViewModel()
    private lazy var coordinator = TisaViewCoordinator.shared
    var whatsNewWindow: NSWindow?
    var timer: Timer?
    var closeNotchTask: Task<Void, Never>?
    private var previousScreens: [NSScreen]?
    private var onboardingWindowController: NSWindowController?
    private var screenLockedObserver: Any?
    private var screenUnlockedObserver: Any?
    private var isScreenLocked: Bool = false
    private var windowScreenDidChangeObserver: Any?
    private var dragDetectors: [String: DragDetector] = [:] // UUID -> DragDetector

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    /// Fan Studio hands the fans back to macOS before the app quits.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard ProAccess.shared.isPro || MainActor.assumeIsolated({ FanStudio.shared.isShuttingDown }) else { return .terminateNow }
        MainActor.assumeIsolated {
            FanStudio.shared.stop {
                // Never reply before .terminateLater has been returned.
                DispatchQueue.main.async { NSApp.reply(toApplicationShouldTerminate: true) }
            }
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        framePacing.stop()
        NotificationCenter.default.removeObserver(self)
        if let observer = screenLockedObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
            screenLockedObserver = nil
        }
        if let observer = screenUnlockedObserver {
            DistributedNotificationCenter.default().removeObserver(observer)
            screenUnlockedObserver = nil
        }
        MusicManager.shared.destroy()
        cleanupDragDetectors()
        cleanupWindows()
        XPCHelperClient.shared.stopMonitoringAccessibilityAuthorization()
    }

    @MainActor
    func onScreenLocked(_ notification: Notification) {
        isScreenLocked = true
        if !Defaults[.showOnLockScreen] {
            cleanupWindows()
        } else {
            enableSkyLightOnAllWindows()
        }
    }

    @MainActor
    func onScreenUnlocked(_ notification: Notification) {
        isScreenLocked = false
        if !Defaults[.showOnLockScreen] {
            adjustWindowPosition(changeAlpha: true)
        } else {
            disableSkyLightOnAllWindows()
        }
    }
    
    @MainActor
    private func enableSkyLightOnAllWindows() {
        if Defaults[.showOnAllDisplays] {
            windows.values.forEach { window in
                if let skyWindow = window as? TisaDynamicIslandSkyLightWindow {
                    skyWindow.enableSkyLight()
                }
            }
        } else {
            if let skyWindow = window as? TisaDynamicIslandSkyLightWindow {
                skyWindow.enableSkyLight()
            }
        }
    }
    
    @MainActor
    private func disableSkyLightOnAllWindows() {
        // Delay disabling SkyLight to avoid flicker during unlock transition
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            await MainActor.run {
                if Defaults[.showOnAllDisplays] {
                    self.windows.values.forEach { window in
                        if let skyWindow = window as? TisaDynamicIslandSkyLightWindow {
                            skyWindow.disableSkyLight()
                        }
                    }
                } else {
                    if let skyWindow = self.window as? TisaDynamicIslandSkyLightWindow {
                        skyWindow.disableSkyLight()
                    }
                }
            }
        }
    }

    private func cleanupWindows(shouldInvert: Bool = false) {
        let shouldCleanupMulti = shouldInvert ? !Defaults[.showOnAllDisplays] : Defaults[.showOnAllDisplays]
        
        if shouldCleanupMulti {
            windows.values.forEach { window in
                window.close()
                NotchSpaceManager.shared.notchSpace.windows.remove(window)
            }
            windows.removeAll()
            viewModels.removeAll()
        } else if let window = window {
            window.close()
            NotchSpaceManager.shared.notchSpace.windows.remove(window)
            if let obs = windowScreenDidChangeObserver {
                NotificationCenter.default.removeObserver(obs)
                windowScreenDidChangeObserver = nil
            }
            self.window = nil
        }
    }

    private func cleanupDragDetectors() {
        dragDetectors.values.forEach { detector in
            detector.stopMonitoring()
        }
        dragDetectors.removeAll()
    }

    private func setupDragDetectors() {
        cleanupDragDetectors()

        guard Defaults[.expandedDragDetection] else { return }

        if Defaults[.showOnAllDisplays] {
            for screen in NSScreen.screens {
                setupDragDetectorForScreen(screen)
            }
        } else {
            let preferredScreen: NSScreen? = window?.screen
                ?? NSScreen.screen(withUUID: coordinator.selectedScreenUUID)
                ?? NSScreen.main

            if let screen = preferredScreen {
                setupDragDetectorForScreen(screen)
            }
        }
    }

    private func setupDragDetectorForScreen(_ screen: NSScreen) {
        guard let uuid = screen.displayUUID else { return }
        
        let screenFrame = screen.frame
        let notchHeight = openNotchSize.height
        let notchWidth = openNotchSize.width
        
        // Create notch region at the top-center of the screen where an open notch would occupy
        let notchRegion = CGRect(
            x: screenFrame.midX - notchWidth / 2,
            y: screenFrame.maxY - notchHeight,
            width: notchWidth,
            height: notchHeight
        )
        
        let detector = DragDetector(notchRegion: notchRegion)
        
        detector.onDragEntersNotchRegion = { [weak self] in
            Task { @MainActor in
                self?.handleDragEntersNotchRegion(onScreen: screen)
            }
        }
        
        dragDetectors[uuid] = detector
        detector.startMonitoring()
    }

    private func handleDragEntersNotchRegion(onScreen screen: NSScreen) {
        guard Defaults[.tisaShelf] else { return }
        guard let uuid = screen.displayUUID else { return }
        
        if Defaults[.showOnAllDisplays], let viewModel = viewModels[uuid] {
            viewModel.open()
            coordinator.currentView = .shelf
        } else if !Defaults[.showOnAllDisplays], let windowScreen = window?.screen, screen == windowScreen {
            vm.open()
            coordinator.currentView = .shelf
        }
    }

    private func createTisaDynamicIslandWindow(for screen: NSScreen, with viewModel: TisaViewModel) -> NSWindow {
        let rect = NSRect(x: 0, y: 0, width: windowSize.width, height: windowSize.height)
        let styleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel, .utilityWindow, .hudWindow]
        
        let window = TisaDynamicIslandSkyLightWindow(contentRect: rect, styleMask: styleMask, backing: .buffered, defer: false)
        
        // Enable SkyLight only when screen is locked
        if isScreenLocked {
            window.enableSkyLight()
        } else {
            window.disableSkyLight()
        }

        window.contentView = NSHostingView(
            rootView: ContentView()
                .environmentObject(viewModel)
        )

        window.orderFrontRegardless()
        NotchSpaceManager.shared.notchSpace.windows.insert(window)

        // Observe when the window's screen changes so we can update drag detectors
        windowScreenDidChangeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeScreenNotification,
            object: window,
            queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.setupDragDetectors()
                }
        }
        return window
    }

    @MainActor
    private func positionWindow(_ window: NSWindow, on screen: NSScreen, changeAlpha: Bool = false) {
        if changeAlpha {
            window.alphaValue = 0
        }

        let screenFrame = screen.frame
        window.setFrameOrigin(
            NSPoint(
                x: screenFrame.origin.x + (screenFrame.width / 2) - window.frame.width / 2,
                y: screenFrame.origin.y + screenFrame.height - window.frame.height
            ))
        window.alphaValue = 1
    }

    /// Only one copy may own the notch. The newest launch wins (so Run in Xcode replaces
    /// the installed app); the others quit normally, which also hands their fans back to macOS.
    private func quitOtherCopies() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let me = ProcessInfo.processInfo.processIdentifier
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        where app.processIdentifier != me {
            app.terminate()
        }
        // A copy that was force-quit leaves its music helper (a perl script) running with no owner.
        let cleanup = Process()
        cleanup.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        cleanup.arguments = ["-P", "1", "-f", "Super Notch.app/Contents/Resources/mediaremote-adapter.pl"]
        try? cleanup.run()
    }

    private var proServicesStarted = false

    @objc private func didActivatePro(_ notification: Notification) {
        startProServices()
    }

    @objc private func didDeactivatePro(_ notification: Notification) {
        guard proServicesStarted else { return }
        proServicesStarted = false
        ClipboardHistoryManager.shared.stop()
        DownloadMonitor.shared.stop()
        RecentAppsManager.shared.stop()
        RoutineReminders.shared.stop()
        MusicManager.shared.refreshLyrics()
        AIUsageWindow.shared.close()
        AIUsageCenter.shared.stop()
        KhmerStampPanelController.shared.close()
        FanStudio.shared.pauseForFreeMode()
    }

    @objc private func updateDevicePresence(_ notification: Notification) {
        DevicePresence.shared.start()
    }

    @objc private func checkLicenseOnWake(_ notification: Notification) {
        Task { @MainActor in await ProAccess.shared.check() }
    }

    private func startProServices() {
        guard ProAccess.shared.isPro, !proServicesStarted else { return }
        proServicesStarted = true
        DecorationPreview.shared.stop()
        HomeBox.migrateToGridIfNeeded()
        FanStudio.shared.start()
        if Defaults[.notchTabs].contains(.aiUsage) || Defaults[.homeBoxes].contains(where: { $0.members.contains(.aiUsage) }) {
            AIUsageCenter.shared.start()
        }
        DayNoteStore.shared.syncAlerts()
        NotificationRouter.shared.install()
        RoutineStore.shared.syncBackups()
        RoutineReminders.shared.start()
        ClipboardHistoryManager.shared.start()
        DownloadMonitor.shared.start()
        RecentAppsManager.shared.start()
        MusicManager.shared.refreshLyrics()
    }

    private func configureUpdater() {
        guard let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              let url = URL(string: feed), url.scheme == "https", url.host != nil,
              let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              Data(base64Encoded: key)?.count == 32 else { return }
        let controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        updaterController = controller
        SettingsWindowController.shared.setUpdaterController(controller)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureUpdater()
        quitOtherCopies()
        _ = QuickShareService.shared
        framePacing.start()
        HUDEvents.shared.start()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(checkLicenseOnWake(_:)),
                                                           name: NSWorkspace.didWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(didDeactivatePro(_:)),
                                               name: ProAccess.deactivated, object: nil)
        ProAccess.shared.startMonitoring()
        DevicePresence.shared.start()
        NotificationCenter.default.addObserver(self, selector: #selector(updateDevicePresence(_:)),
                                               name: ProAccess.receiptChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(didActivatePro(_:)),
                                               name: ProAccess.activated, object: nil)
        startProServices()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenConfigurationDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            forName: Notification.Name.selectedScreenChanged, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                self?.adjustWindowPosition(changeAlpha: true)
                self?.setupDragDetectors()
            }
        }

        NotificationCenter.default.addObserver(
            forName: Notification.Name.notchHeightChanged, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                self?.adjustWindowPosition()
                self?.setupDragDetectors()
            }
        }

        NotificationCenter.default.addObserver(
            forName: Notification.Name.automaticallySwitchDisplayChanged, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, let window = self.window else { return }
                window.alphaValue = self.coordinator.selectedScreenUUID == self.coordinator.preferredScreenUUID ? 1 : 0
            }
        }

        NotificationCenter.default.addObserver(
            forName: Notification.Name.showOnAllDisplaysChanged, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                self.cleanupWindows(shouldInvert: true)
                self.adjustWindowPosition(changeAlpha: true)
                self.setupDragDetectors()
            }
        }

        // Standard / Large notch: the window is sized when it's made, so make it again.
        NotificationCenter.default.addObserver(
            forName: Notification.Name.notchSizeChanged, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                self.cleanupWindows()
                self.adjustWindowPosition(changeAlpha: true)
                self.setupDragDetectors()
            }
        }

        NotificationCenter.default.addObserver(
            forName: Notification.Name.expandedDragDetectionChanged, object: nil, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                self?.setupDragDetectors()
            }
        }

        // Use closure-based observers for DistributedNotificationCenter and keep tokens for removal
        screenLockedObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(rawValue: "com.apple.screenIsLocked"),
            object: nil, queue: .main) { [weak self] notification in
                Task { @MainActor in
                    self?.onScreenLocked(notification)
                }
        }

        screenUnlockedObserver = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(rawValue: "com.apple.screenIsUnlocked"),
            object: nil, queue: .main) { [weak self] notification in
                Task { @MainActor in
                    self?.onScreenUnlocked(notification)
                }
        }

        KeyboardShortcuts.onKeyDown(for: .toggleSneakPeek) { [weak self] in
            guard let self = self else { return }
            if Defaults[.sneakPeekStyles] == .inline {
                let newStatus = !self.coordinator.expandingView.show
                self.coordinator.toggleExpandingView(status: newStatus, type: .music)
            } else {
                self.coordinator.toggleSneakPeek(
                    status: !self.coordinator.sneakPeek.show,
                    type: .music,
                    duration: 3.0
                )
            }
        }

        KeyboardShortcuts.onKeyDown(for: .toggleMicrophone) { [weak self] in
            Task { @MainActor in
                guard let self = self else { return }
                if let muted = MicrophoneManager.shared.toggle() {
                    self.coordinator.toggleSneakPeek(
                        status: true,
                        type: .mic,
                        value: muted ? 0 : 1
                    )
                } else {
                    NSSound.beep()
                }
            }
        }

        KeyboardShortcuts.onKeyDown(for: .clipboardHistoryPanel) { [weak self] in
            Task { @MainActor in
                self?.toggleNotchTab(.clipboard, enabled: !ProAccess.shared.isPro || Defaults[.enableClipboardHistory])
            }
        }

        KeyboardShortcuts.onKeyDown(for: .openPhotoBooth) { [weak self] in
            Task { @MainActor in
                self?.togglePhotoBooth(in: .photo)
            }
        }

        KeyboardShortcuts.onKeyDown(for: .openPhotoBoothMode) { [weak self] in
            Task { @MainActor in
                self?.togglePhotoBooth(in: .booth)
            }
        }

        KeyboardShortcuts.onKeyDown(for: .toggleNotchOpen) { [weak self] in
            Task { [weak self] in
                guard let self = self else { return }

                let mouseLocation = NSEvent.mouseLocation

                var viewModel = self.vm

                if Defaults[.showOnAllDisplays] {
                    for screen in NSScreen.screens {
                        if screen.frame.contains(mouseLocation) {
                            if let uuid = screen.displayUUID, let screenViewModel = self.viewModels[uuid] {
                                viewModel = screenViewModel
                                break
                            }
                        }
                    }
                }

                self.closeNotchTask?.cancel()
                self.closeNotchTask = nil

                switch viewModel.notchState {
                case .closed:
                    await MainActor.run {
                        viewModel.open()
                    }

                    let task = Task { [weak viewModel] in
                        do {
                            try await Task.sleep(for: .seconds(3))
                            await MainActor.run {
                                viewModel?.close()
                            }
                        } catch { }
                    }
                    self.closeNotchTask = task
                case .open:
                    await MainActor.run {
                        viewModel.close()
                    }
                }
            }
        }

        if !Defaults[.showOnAllDisplays] {
            let viewModel = self.vm
            let window = createTisaDynamicIslandWindow(
                for: NSScreen.main ?? NSScreen.screens.first!, with: viewModel)
            self.window = window
            adjustWindowPosition(changeAlpha: true)
        } else {
            adjustWindowPosition(changeAlpha: true)
        }

        setupDragDetectors()

        if coordinator.firstLaunch {
            DispatchQueue.main.async {
                self.showOnboardingWindow()
            }
            playWelcomeSound()
        } else if MusicManager.shared.isNowPlayingDeprecated
            && Defaults[.mediaController] == .nowPlaying
        {
            DispatchQueue.main.async {
                self.showOnboardingWindow(step: .musicPermission)
            }
        }

        previousScreens = NSScreen.screens
    }

    /// ⌃⌥P and ⌃⌥K: open the Photo Booth tab in Photo or Photo Booth mode. Pressing the same
    /// shortcut again closes it; pressing the other one switches the mode.
    @MainActor
    func togglePhotoBooth(in mode: PhotoBoothMode) {
        guard ProAccess.shared.isPro else { return toggleNotchTab(.photoBooth, enabled: true) }
        guard Defaults[.enablePhotoBooth] else {
            // Without the tab, the Khmer Photo Booth still has its own window.
            if mode == .booth {
                KhmerStampPanelController.shared.toggle()
            } else {
                NSSound.beep()
            }
            return
        }
        let switchingMode = Defaults[.photoBoothMode] != mode
        Defaults[.photoBoothMode] = mode
        toggleNotchTab(.photoBooth, enabled: true, closeAfter: .seconds(30), closeIfShowing: !switchingMode)
    }

    /// Opens the notch on the screen under the mouse and leaves it open; `tab` switches to that tab first.
    @MainActor
    @discardableResult
    func openNotchUnderMouse(tab: NotchViews? = nil) -> TisaViewModel {
        var viewModel = vm
        if Defaults[.showOnAllDisplays] {
            let mouseLocation = NSEvent.mouseLocation
            if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) }),
               let uuid = screen.displayUUID, let screenViewModel = viewModels[uuid] {
                viewModel = screenViewModel
            }
        }
        closeNotchTask?.cancel()
        closeNotchTask = nil
        if let tab { coordinator.currentView = tab }
        guard viewModel.notchState != .open else { return viewModel }
        withAnimation(.interactiveSpring(response: 0.38, dampingFraction: 0.8, blendDuration: 0)) {
            viewModel.open()
        }
        return viewModel
    }

    /// Opens the notch on `tab` on the screen under the mouse, or closes it if that tab is already showing.
    @MainActor
    func toggleNotchTab(_ tab: NotchViews, enabled: Bool, closeAfter: Duration = .seconds(6), closeIfShowing: Bool = true) {
        guard enabled else {
            NSSound.beep()
            return
        }

        var viewModel = vm
        if Defaults[.showOnAllDisplays] {
            let mouseLocation = NSEvent.mouseLocation
            if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) }),
               let uuid = screen.displayUUID, let screenViewModel = viewModels[uuid] {
                viewModel = screenViewModel
            }
        }

        closeNotchTask?.cancel()
        closeNotchTask = nil

        if closeIfShowing && viewModel.notchState == .open && coordinator.currentView == tab {
            viewModel.close()
            return
        }

        coordinator.currentView = tab
        withAnimation(.interactiveSpring(response: 0.38, dampingFraction: 0.8, blendDuration: 0)) {
            viewModel.open()
        }


        // Opened from the keyboard, the pointer may never enter the notch, so close it
        // after a while unless the pointer is over it. (A photo countdown also holds it open.)
        closeNotchTask = Task { @MainActor [weak viewModel] in
            try? await Task.sleep(for: closeAfter)
            while !Task.isCancelled, let vm = viewModel, vm.notchState == .open, vm.isMouseHovering() {
                try? await Task.sleep(for: .seconds(1))
            }
            guard !Task.isCancelled, let vm = viewModel, vm.notchState == .open else { return }
            if TisaViewCoordinator.shared.currentView == tab {
                vm.close()
            }
        }
    }

    func playWelcomeSound() {
        let audioPlayer = AudioPlayer()
        audioPlayer.play(fileName: "startup", fileExtension: "m4a")
    }

    func deviceHasNotch() -> Bool {
        if #available(macOS 12.0, *) {
            for screen in NSScreen.screens {
                if screen.safeAreaInsets.top > 0 {
                    return true
                }
            }
        }
        return false
    }

    @objc func screenConfigurationDidChange() {
        let currentScreens = NSScreen.screens

        let screensChanged =
            currentScreens.count != previousScreens?.count
            || Set(currentScreens.compactMap { $0.displayUUID })
                != Set(previousScreens?.compactMap { $0.displayUUID } ?? [])
            || Set(currentScreens.map { $0.frame }) != Set(previousScreens?.map { $0.frame } ?? [])

        previousScreens = currentScreens

        if screensChanged {
            DispatchQueue.main.async { [weak self] in
                self?.cleanupWindows()
                self?.adjustWindowPosition()
                self?.setupDragDetectors()
            }
        }
    }

    @objc func adjustWindowPosition(changeAlpha: Bool = false) {
        if Defaults[.showOnAllDisplays] {
            let currentScreenUUIDs = Set(NSScreen.screens.compactMap { $0.displayUUID })

            // Remove windows for screens that no longer exist
            for uuid in windows.keys where !currentScreenUUIDs.contains(uuid) {
                if let window = windows[uuid] {
                    window.close()
                    NotchSpaceManager.shared.notchSpace.windows.remove(window)
                    windows.removeValue(forKey: uuid)
                    viewModels.removeValue(forKey: uuid)
                }
            }

            // Create or update windows for all screens
            for screen in NSScreen.screens {
                guard let uuid = screen.displayUUID else { continue }
                
                if windows[uuid] == nil {
                    let viewModel = TisaViewModel(screenUUID: uuid)
                    let window = createTisaDynamicIslandWindow(for: screen, with: viewModel)

                    windows[uuid] = window
                    viewModels[uuid] = viewModel
                }

                if let window = windows[uuid], let viewModel = viewModels[uuid] {
                    positionWindow(window, on: screen, changeAlpha: changeAlpha)

                    if viewModel.notchState == .closed {
                        viewModel.close()
                    }
                }
            }
        } else {
            let selectedScreen: NSScreen

            if let preferredScreen = NSScreen.screen(withUUID: coordinator.preferredScreenUUID ?? "") {
                coordinator.selectedScreenUUID = coordinator.preferredScreenUUID ?? ""
                selectedScreen = preferredScreen
            } else if Defaults[.automaticallySwitchDisplay], let mainScreen = NSScreen.main,
                      let mainUUID = mainScreen.displayUUID {
                coordinator.selectedScreenUUID = mainUUID
                selectedScreen = mainScreen
            } else {
                if let window = window {
                    window.alphaValue = 0
                }
                return
            }

            vm.screenUUID = selectedScreen.displayUUID
            vm.notchSize = getClosedNotchSize(screenUUID: selectedScreen.displayUUID)

            if window == nil {
                window = createTisaDynamicIslandWindow(for: selectedScreen, with: vm)
            }

            if let window = window {
                positionWindow(window, on: selectedScreen, changeAlpha: changeAlpha)

                if vm.notchState == .closed {
                    vm.close()
                }
            }
        }
    }

    @objc func togglePopover(_ sender: Any?) {
        if window?.isVisible == true {
            window?.orderOut(nil)
        } else {
            window?.orderFrontRegardless()
        }
    }

    @objc func showMenu() {
        statusItem?.menu?.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }

    @objc func quitAction() {
        NSApplication.shared.terminate(self)
    }

    private func showOnboardingWindow(step: OnboardingStep = .welcome) {
        if onboardingWindowController == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 400, height: 600),
                styleMask: [.titled, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.center()
            window.title = "Onboarding"
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.contentView = NSHostingView(
                rootView: OnboardingView(
                    step: step,
                    onFinish: {
                        window.orderOut(nil)
//                        NSApp.setActivationPolicy(.accessory)
                        window.close()
                        NSApp.deactivate()
                    },
                    onOpenSettings: {
                        window.close()
                        SettingsWindowController.shared.showWindow()
                    }
                ))
            window.isRestorable = false
            window.identifier = NSUserInterfaceItemIdentifier("OnboardingWindow")

            onboardingWindowController = NSWindowController(window: window)
        }

//        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        onboardingWindowController?.window?.makeKeyAndOrderFront(nil)
        onboardingWindowController?.window?.orderFrontRegardless()
    }
}

extension Notification.Name {
    static let selectedScreenChanged = Notification.Name("SelectedScreenChanged")
    static let notchHeightChanged = Notification.Name("NotchHeightChanged")
    static let showOnAllDisplaysChanged = Notification.Name("showOnAllDisplaysChanged")
    static let notchSizeChanged = Notification.Name("notchSizeChanged")
    static let automaticallySwitchDisplayChanged = Notification.Name("automaticallySwitchDisplayChanged")
    static let expandedDragDetectionChanged = Notification.Name("expandedDragDetectionChanged")
}

extension CGRect: @retroactive Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(origin.x)
        hasher.combine(origin.y)
        hasher.combine(size.width)
        hasher.combine(size.height)
    }

    public static func == (lhs: CGRect, rhs: CGRect) -> Bool {
        return lhs.origin == rhs.origin && lhs.size == rhs.size
    }
}
