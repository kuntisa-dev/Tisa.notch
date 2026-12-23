//
//  NotchTabs.swift
//  TisaDynamicIsland
//
//  Which tabs the notch shows, and in what order. Home is always first; the rest are
//  picked in Edit Tabs (right-click the tab bar). Only as many fit as there is
//  room for next to the camera: 7 in the Large notch, 6 in Standard.
//

import Defaults
import SwiftUI

enum NotchTab: String, CaseIterable, Identifiable, Codable, Defaults.Serializable {
    case apps
    case calendar
    case shelf
    case clipboard
    case downloads
    case aiUsage
    case healthMonitor
    case fans
    case photoBooth

    var id: String { rawValue }

    var title: String {
        switch self {
        case .apps: return "Apps"
        case .calendar: return "Calendar"
        case .shelf: return "Shelf"
        case .clipboard: return "Clipboard"
        case .downloads: return "Downloads"
        case .aiUsage: return "AI Usage"
        case .healthMonitor: return "Health Monitor"
        case .fans: return "Fans"
        case .photoBooth: return "Photo Booth"
        }
    }

    var icon: String {
        switch self {
        case .apps: return "square.grid.2x2.fill"
        case .calendar: return "calendar"
        case .shelf: return "tray.fill"
        case .clipboard: return "doc.on.clipboard.fill"
        case .downloads: return "arrow.down.circle.fill"
        case .aiUsage: return "sparkles"
        case .healthMonitor: return "waveform.path.ecg"
        case .fans: return "fan.fill"
        case .photoBooth: return "camera.fill"
        }
    }

    var view: NotchViews {
        switch self {
        case .apps: return .apps
        case .calendar: return .calendar
        case .shelf: return .shelf
        case .clipboard: return .clipboard
        case .downloads: return .downloads
        case .aiUsage: return .aiUsage
        case .healthMonitor: return .healthMonitor
        case .fans: return .fans
        case .photoBooth: return .photoBooth
        }
    }

    /// Shelf, Clipboard and Photo Booth can be turned off as features in Settings.
    var isAvailable: Bool {
        if !ProAccess.shared.isPro && view.needsPro { return true }
        switch self {
        case .shelf: return Defaults[.tisaShelf]
        case .clipboard: return Defaults[.enableClipboardHistory]
        case .photoBooth: return Defaults[.enablePhotoBooth]
        default: return true
        }
    }

    static func allowedView(_ requested: NotchViews) -> NotchViews {
        guard let tab = allCases.first(where: { $0.view == requested }) else { return requested }
        return tab.isAvailable ? requested : .home
    }

    var unavailableReason: String? {
        switch self {
        case .shelf where !isAvailable: return "Shelf is off in Settings"
        case .clipboard where !isAvailable: return "Clipboard history is off in Settings"
        case .photoBooth where !isAvailable: return "Photo Booth is off in Settings"
        default: return nil
        }
    }

    /// Tabs besides Home that fit next to the camera.
    static var maxVisible: Int { Defaults[.largeNotch] ? 6 : 5 }

    static let defaultOrder: [NotchTab] = [.apps, .shelf, .clipboard, .aiUsage, .fans, .photoBooth]

    /// The tabs the bar shows now, in order.
    static var visible: [NotchTab] {
        let order: [NotchTab] = ProAccess.shared.isPro ? Defaults[.notchTabs]
            : [.shelf, .calendar, .clipboard, .aiUsage, .photoBooth, .downloads]
        return Array(order.filter(\.isAvailable).prefix(maxVisible))
    }

    /// In the tab bar now, for the switches in Settings.
    var isShown: Bool { Defaults[.notchTabs].contains(self) && Self.visible.contains(self) }

    /// Its switch works: the feature is on, and it's shown or there's room for it.
    var canToggle: Bool { isAvailable && (isShown || Self.visible.count < Self.maxVisible) }

    /// Puts the tab at the end of the bar, or takes it out.
    func setShown(_ on: Bool) {
        var tabs = Defaults[.notchTabs]
        if on {
            let visible = Self.visible
            tabs = visible + [self] + tabs.filter { $0 != self && !visible.contains($0) }
        } else {
            tabs.removeAll { $0 == self }
        }
        Defaults[.notchTabs] = tabs
    }
}

@MainActor
final class TabBarEditor: ObservableObject {
    static let shared = TabBarEditor()

    @Published private(set) var isEditing = false

    private init() {}

    /// Editing holds the notch open, like Edit Home.
    func setEditing(_ editing: Bool) {
        guard !editing || ProAccess.shared.isPro, editing != isEditing else { return }
        if editing { HomeEditor.shared.setEditing(false) }
        isEditing = editing
        if editing {
            HomeHaptics.tap()
            SharingStateManager.shared.beginInteraction()
        } else {
            SharingStateManager.shared.endInteraction()
        }
    }
}
