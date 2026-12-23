//
//  SettingsWindowController.swift
//  TisaDynamicIsland
//
//

import AppKit
import SwiftUI
import Defaults
import Sparkle

class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()
    @Observable final class Navigation {
        var page = SettingsPage.overview
        var query = ""
    }
    private let navigation = Navigation()

    func showPro() {
        showPage(.pro)
    }

    func showPage(_ page: SettingsPage) {
        navigation.query = ""
        navigation.page = page
        showWindow()
    }

    private var updaterController: SPUStandardUpdaterController?
    
    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        super.init(window: window)
        
        setupWindow()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func setUpdaterController(_ controller: SPUStandardUpdaterController) {
        self.updaterController = controller
        // Recreate the content view with the proper updater controller
        setupWindow()
    }
    
    private func setupWindow() {
        guard let window = window else { return }
        
        window.title = "Super Notch Settings"
        // Tisa's own look: no title bar, the sidebar and pages run to the top edge.
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.setContentSize(NSSize(width: 900, height: 640))
        window.contentMinSize = NSSize(width: 820, height: 560)
        
        // Make it behave like a regular app window with proper Spaces support
        window.collectionBehavior = [.managed, .participatesInCycle, .fullScreenAuxiliary]
        
        // Ensure proper window behavior
        window.hidesOnDeactivate = false
        window.isExcludedFromWindowsMenu = false
        
        // Configure window to be a standard document-style window
        window.isRestorable = true
        window.identifier = NSUserInterfaceItemIdentifier("TisaDynamicIslandSettingsWindow")

        // The views are built when the window opens (`showWindow`): built here at launch,
        // they redrew fan readings and AI usage in the hidden window until it was first closed.
        if hasContent || window.isVisible { installContent() }

        // Handle window closing
        window.delegate = self
    }

    /// Whether the window currently holds the settings views (they are dropped while it is closed).
    private var hasContent = false

    private func installContent() {
        let settingsView = SettingsView(updaterController: updaterController, navigation: navigation)
        window?.contentView = NSHostingView(rootView: settingsView)
        hasContent = true
    }

    /// A closed settings window would otherwise keep redrawing in the background
    /// (fan readings, AI usage); it is rebuilt when it opens again.
    private func dropContent() {
        guard hasContent, window?.isVisible != true else { return }
        window?.contentView = NSView()
        hasContent = false
        navigation.page = .overview
        navigation.query = ""
        MainActor.assumeIsolated {
            guard ProAccess.shared.isPro else { return }
            FanStudio.shared.environment.setWatching("settings", false)
            SystemUsageMonitor.shared.setVisible(false, place: "settings")
        }
    }

    /// Settings show temperatures and fan speeds, which keeps the sensors read every second,
    /// and CPU, memory and GPU use, which keeps those read every 2 seconds.
    /// That is only needed while some of the window can be seen: not while it is minimised,
    /// behind other windows, on another Space, hidden with the app or the screen is locked.
    private func updateWatching() {
        guard let window else { return }
        let seen = hasContent && window.isVisible && !window.isMiniaturized && window.occlusionState.contains(.visible)
        MainActor.assumeIsolated {
            guard ProAccess.shared.isPro else { return }
            FanStudio.shared.environment.setWatching("settings", seen)
            SystemUsageMonitor.shared.setVisible(seen, place: "settings")
        }
    }
    
    func showWindow() {
        // Set app to regular mode first
        NSApp.setActivationPolicy(.regular)
        if !hasContent { installContent() }
        MainActor.assumeIsolated {
            guard ProAccess.shared.isPro else { return }
            FanStudio.shared.environment.setWatching("settings", true)
            SystemUsageMonitor.shared.setVisible(true, place: "settings")
        }
        
        // If window is already visible, bring it to front properly
        if window?.isVisible == true {
            NSApp.activate(ignoringOtherApps: true)
            window?.orderFrontRegardless()
            window?.makeKeyAndOrderFront(nil)
            return
        }
        
        // Show the window with proper ordering
        window?.orderFrontRegardless()
        window?.makeKeyAndOrderFront(nil)
        window?.center()
        
        // Activate the app and ensure window gets focus
        NSApp.activate(ignoringOtherApps: true)
        
        // Force window to front after activation
        DispatchQueue.main.async { [weak self] in
            self?.window?.makeKeyAndOrderFront(nil)
        }
    }
    
    override func close() {
        super.close()
        relinquishFocus()
    }
    
    private func relinquishFocus() {
        window?.orderOut(nil)
        
        // Set app back to accessory mode immediately
        NSApp.setActivationPolicy(.accessory)
    }
}

extension SettingsWindowController: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        relinquishFocus()
        DispatchQueue.main.async { [weak self] in self?.dropContent() }
    }
    
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        return true
    }
    
    func windowDidBecomeKey(_ notification: Notification) {
        // Ensure app is in regular mode when window becomes key
        NSApp.setActivationPolicy(.regular)
        // In case the window was shown some other way than `showWindow`.
        if !hasContent {
            installContent()
            updateWatching()
        }
    }

    func windowDidResignKey(_ notification: Notification) {
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        updateWatching()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        updateWatching()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        updateWatching()
    }
}
