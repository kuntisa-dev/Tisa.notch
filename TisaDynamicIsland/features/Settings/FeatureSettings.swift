//
//  FeatureSettings.swift
//  TisaDynamicIsland
//
//  Settings pages for clipboard history, downloads and the audio-reactive visualizer.
//

import AIUsageKit
import Defaults
import KeyboardShortcuts
import SwiftUI

struct ClipboardSettings: View {
    @Default(.enableClipboardHistory) private var enabled
    @Default(.clipboardHistoryLimit) private var limit
    @ObservedObject private var manager = ClipboardHistoryManager.shared

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .enableClipboardHistory) {
                    SettingsLabel("Keep clipboard history", "doc.on.clipboard.fill", SettingsPage.clipboard.colors)
                }
                Defaults.Toggle(key: .clipboardIncludeImages) {
                    SettingsSubLabel("Include images", "photo")
                }
                .disabled(!enabled)
                Stepper(value: $limit, in: 5...100, step: 5) {
                    HStack {
                        SettingsSubLabel("Items to keep", "number")
                        Spacer()
                        Text("\(limit)")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                .disabled(!enabled)
            } header: {
                SettingsHeading("History", "clock")
            } footer: {
                Text("History stays in memory only and is cleared when the app quits. Passwords copied from password managers that mark them as concealed are never saved.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }

            Section {
                KeyboardShortcuts.Recorder(for: .clipboardHistoryPanel) {
                    SettingsLabel("Open clipboard history:", "keyboard", SettingsTint.grey)
                }
                Button {
                    manager.clear()
                } label: {
                    Label("Clear history (\(manager.entries.count) items)", systemImage: "trash")
                }
                .disabled(manager.entries.isEmpty)
            } footer: {
                Text("Click an item in the notch to copy it again, then paste with ⌘V.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Clipboard")
    }
}

struct DownloadsSettings: View {
    @Default(.enableDownloadListener) private var enabled
    @Default(.selectedDownloadIndicatorStyle) private var indicatorStyle
    @Default(.selectedDownloadIconStyle) private var iconStyle

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .enableDownloadListener) {
                    SettingsLabel("Show download progress in the notch", "arrow.down.circle.fill", SettingsPage.downloads.colors)
                }
                Defaults.Toggle(key: .enableSafariDownloads) {
                    SettingsSubLabel("Include Safari downloads", "safari")
                }
                .disabled(!enabled)
                Picker(selection: $indicatorStyle) {
                    Text("Ring").tag(DownloadIndicatorStyle.progress)
                    Text("Percentage").tag(DownloadIndicatorStyle.percentage)
                } label: {
                    SettingsSubLabel("Progress style", "circle.dashed")
                }
                .disabled(!enabled)
                Picker(selection: $iconStyle) {
                    Text("Browser icon").tag(DownloadIconStyle.onlyAppIcon)
                    Text("Download arrow").tag(DownloadIconStyle.onlyIcon)
                    Text("Both").tag(DownloadIconStyle.iconAndAppIcon)
                } label: {
                    SettingsSubLabel("Icon", "app.badge")
                }
                .disabled(!enabled)
            } header: {
                SettingsHeading("Download indicator", "arrow.down.circle")
            } footer: {
                Text("Watches your Downloads folder for files Safari, Chrome-based browsers and Firefox are still writing. Safari reports the total size, so it shows exact progress; Chrome and Firefox show a spinner instead. Hover the notch indicator to see the file name and size.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Downloads")
    }
}

/// Section placed in Settings › Appearance.
struct RealAudioVisualizerSection: View {
    @Default(.realAudioVisualizer) private var realAudio
    @State private var hasPermission = SystemAudioAnalyzer.hasPermission

    var body: some View {
        Section {
            Toggle(isOn: $realAudio) {
                SettingsLabel("Bars react to the music", "waveform.path", SettingsTint.rose)
            }
                .onChange(of: realAudio) { _, isOn in
                    if isOn && !SystemAudioAnalyzer.hasPermission {
                        SystemAudioAnalyzer.requestPermission()
                    }
                    hasPermission = SystemAudioAnalyzer.hasPermission
                }

            if realAudio && !hasPermission {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.yellow)
                    Text("Needs Screen & System Audio Recording permission. After allowing it, restart Tisa Dynamic Island.")
                        .font(.caption)
                    Spacer()
                    Button {
                        SystemAudioAnalyzer.openPrivacySettings()
                    } label: {
                        Label("Open Settings", systemImage: "gear")
                    }
                }
            }
        } header: {
            SettingsHeading("Music visualizer", "waveform")
        } footer: {
            Text("Off: the bars animate on their own. On: they follow the actual sound. macOS shows its recording indicator while the visualizer is listening.")
                .foregroundStyle(.secondary)
                .font(.caption)
        }
        .onAppear { hasPermission = SystemAudioAnalyzer.hasPermission }
    }
}

struct PhotoBoothSettings: View {
    @Default(.enablePhotoBooth) private var enabled
    @Default(.photoBoothCountdown) private var countdown
    @Default(.boothPhotoCount) private var boothPhotoCount
    @Default(.boothCountdown) private var boothCountdown

    var body: some View {
        Form {
            Section {
                Defaults.Toggle(key: .enablePhotoBooth) {
                    SettingsLabel("Show Photo Booth tab", "camera.fill", SettingsPage.photoBooth.colors)
                }
                Picker(selection: $countdown) {
                    Text("Off").tag(0)
                    Text("3 seconds").tag(3)
                    Text("5 seconds").tag(5)
                    Text("10 seconds").tag(10)
                } label: {
                    SettingsSubLabel("Countdown", "timer")
                }
                .disabled(!enabled)
                Defaults.Toggle(key: .photoBoothFlash) {
                    SettingsSubLabel("Flash when taking a photo", "bolt.fill")
                }
                .disabled(!enabled)
                Defaults.Toggle(key: .photoBoothAddToShelf) {
                    SettingsSubLabel("Add new photos to the Shelf", "tray.and.arrow.down")
                }
                .disabled(!enabled)
            } header: {
                SettingsHeading("Photo Booth", "camera")
            } footer: {
                Text("Photos are saved as JPEG in Pictures › Tisa Dynamic Island Photos. The camera only runs while the Photo Booth tab is open.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }

            Section {
                KeyboardShortcuts.Recorder(for: .openPhotoBooth) {
                    SettingsLabel("Open Photo Booth:", "keyboard", SettingsTint.grey)
                }
                Button {
                    let folder = PhotoBoothCamera.shared.photosFolder
                    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(folder)
                } label: {
                    Label("Open Photos Folder", systemImage: "folder")
                }
            }

            Section {
                KeyboardShortcuts.Recorder(for: .openPhotoBoothMode) {
                    SettingsLabel("Open Photo Booth mode:", "keyboard", SettingsTint.grey)
                }
                Picker(selection: $boothPhotoCount) {
                    Text("3 photos").tag(3)
                    Text("4 photos").tag(4)
                } label: {
                    SettingsLabel("Number of photos", "photo.stack.fill", SettingsTint.gold)
                }
                Picker(selection: $boothCountdown) {
                    Text("3 seconds").tag(3)
                    Text("5 seconds").tag(5)
                    Text("8 seconds").tag(8)
                } label: {
                    SettingsLabel("Countdown before each photo", "timer", SettingsTint.orange)
                }
                Button {
                    KhmerStampPanelController.shared.show()
                } label: {
                    Label("Open Khmer Photo Booth Window", systemImage: "macwindow")
                }
            } header: {
                SettingsHeading("Photo Booth mode", "photo.on.rectangle.angled")
            } footer: {
                Text("In the Photo Booth tab, switch the preview to Photo Booth, pick a format (Khmer Stamp, Strip, Grid, Polaroid, Film, Minimal, Story 9:16, Square 1:1, Sticker, Comic, Receipt, Ronaldo Legacy, BTS ARMY Scrapbook, Web Hero City Night), a background, a filter and a backdrop (Off, Blur, or a scene that matches the frame, to hide your room) while a live sample shows you in that style, then press Take photos. It takes 3 or 4 photos with a countdown, fills the picture in as you go, and saves it as a PNG in Pictures › Tisa Dynamic Island Photos. The shortcut opens the tab straight in Photo Booth mode. The Khmer Photo Booth window is still in the menu bar.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Photo Booth")
    }
}

struct HomeSettings: View {
    @Default(.largeNotch) private var largeNotch
    @Default(.tisaHome) private var tisaHome
    @Default(.hiddenRecentApps) private var hiddenApps
    @Default(.homeBoxes) private var homeBoxes

    @Default(.notchTabs) private var notchTabs

    /// "6 tiles, 1 stack" for the Home section.
    private var homeSummary: String {
        let stacks = homeBoxes.filter(\.isStack).count
        let tiles = "\(homeBoxes.count) tile\(homeBoxes.count == 1 ? "" : "s")"
        return stacks == 0 ? tiles : "\(tiles), \(stacks) stack\(stacks == 1 ? "" : "s")"
    }

    private func tabBinding(_ tab: NotchTab) -> Binding<Bool> {
        Binding(get: { tab.isShown }, set: { tab.setShown($0) })
    }

    /// A tab's row takes its feature's colour from the sidebar.
    private func tint(_ tab: NotchTab) -> [Color] {
        switch tab {
        case .apps: return SettingsTint.blue
        case .calendar: return SettingsPage.khmerCalendar.colors
        case .shelf: return SettingsPage.shelf.colors
        case .clipboard: return SettingsPage.clipboard.colors
        case .downloads: return SettingsPage.downloads.colors
        case .aiUsage: return SettingsPage.aiUsage.colors
        case .healthMonitor: return SettingsPage.healthMonitor.colors
        case .fans: return SettingsPage.fans.colors
        case .photoBooth: return SettingsPage.photoBooth.colors
        }
    }

    var body: some View {
        Form {
            Section {
                Picker(selection: $largeNotch) {
                    Text("Standard (640 × 190)").tag(false)
                    Text("Large (720 × 220)").tag(true)
                } label: {
                    SettingsLabel("Notch size", "arrow.up.left.and.arrow.down.right", SettingsTint.sky)
                }
                .onChange(of: largeNotch) {
                    HomeBox.resizeStockLayout()
                    NotificationCenter.default.post(name: .notchSizeChanged, object: nil)
                }
                Defaults.Toggle(key: .tisaHome) {
                    SettingsLabel("New Home with boxes you can edit", "square.grid.2x2.fill", SettingsPage.home.colors)
                }
            } header: {
                SettingsHeading("Notch", "macbook")
            } footer: {
                Text("The open notch's size. Large gives Home and every tab more room. Turn off the new Home to go back to the classic music player and calendar.")
            }

            Section {
                ForEach(NotchTab.allCases) { tab in
                    Toggle(isOn: tabBinding(tab)) {
                        SettingsLabel(tab.title, tab.icon, tint(tab))
                    }
                    .disabled(!tab.canToggle)
                }
            } header: {
                SettingsHeading("Tabs (\(NotchTab.visible.count + 1) of \(NotchTab.maxVisible + 1), Home included)", "rectangle.split.3x1")
            } footer: {
                Text("Only \(NotchTab.maxVisible + 1) tabs fit next to the camera. To change the order, right-click the tab bar in the notch and drag the tabs. Shelf, Clipboard and Photo Booth also need their feature turned on in their own settings page.")
            }

            Section {
                LabeledContent {
                    Text(homeSummary)
                        .foregroundStyle(.secondary)
                } label: {
                    SettingsLabel("On Home", "square.grid.2x2.fill", SettingsPage.home.colors)
                }
                Button {
                    Defaults[.homeBoxes] = HomeBox.layout(largeNotch: largeNotch)
                    Defaults[.homeQuickTiles] = [.mic, .mirror]
                } label: {
                    Label("Reset Home layout", systemImage: "arrow.counterclockwise")
                }
                .disabled(!tisaHome)
                Button {
                    RecentAppsManager.shared.showHiddenApps()
                } label: {
                    Label(hiddenApps.isEmpty ? "No hidden apps" : "Show \(hiddenApps.count) hidden apps again", systemImage: "eye")
                }
                .disabled(hiddenApps.isEmpty)
            } header: {
                SettingsHeading("Home and Recent apps", "house")
            } footer: {
                Text("To change Home, open the notch and press the pencil next to Settings, hold a tile, or right-click it. Tiles come in Small 1×1, Wide 2×1, Portrait 1×2, Medium 2×2, Large 3×2 and Extra large 4×2: drag the corner of a tile to resize it, drag a tile to move it, and press + to add a widget. When Home is full, Add to Stack puts more widgets in one tile; swipe sideways on a stack to switch. Recent apps learns from the apps you switch to; the list stays on this Mac.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Home & Tabs")
    }
}

struct FansSettings: View {
    @ObservedObject private var fans = FanStudio.shared.environment

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    Text(fans.temperatureText(fans.cpuTemperature))
                        .monospacedDigit()
                        .foregroundStyle(FanHeat.color(fans.cpuTemperature))
                } label: {
                    SettingsLabel("CPU", "cpu.fill", SettingsTint.orange)
                }
                if fans.gpuTemperature != nil {
                    LabeledContent {
                        Text(fans.temperatureText(fans.gpuTemperature))
                            .monospacedDigit()
                            .foregroundStyle(FanHeat.color(fans.gpuTemperature))
                    } label: {
                        SettingsLabel("GPU", "memorychip.fill", SettingsTint.violet)
                    }
                }
                if let rpm = fans.fastestFanRPM {
                    LabeledContent {
                        Text(verbatim: "\(Int(rpm.rounded())) rpm")
                            .foregroundStyle(.secondary)
                    } label: {
                        SettingsLabel("Fastest fan", "fan.fill", SettingsPage.fans.colors)
                    }
                }
            } header: {
                SettingsHeading("Right now", "thermometer.medium")
            } footer: {
                Text("0 rpm is normal: Apple silicon Macs stop their fans while they're cool.")
            }

            Section {
                LabeledContent {
                    Text(fans.canControlFans ? "Ready" : "Not set up")
                        .foregroundStyle(fans.canControlFans ? Color.secondary : HomeStyle.warning)
                } label: {
                    SettingsLabel("Fan control", "fan.fill", SettingsPage.fans.colors)
                }
                if fans.canControlFans {
                    Picker(selection: Binding(
                        get: { fans.quickMode ?? .automatic },
                        set: { mode in Task { await fans.apply(mode) } }
                    )) {
                        ForEach(FanEnvironment.QuickMode.allCases, id: \.self) { mode in
                            Label(mode.title, systemImage: mode.symbol).tag(mode)
                        }
                    } label: {
                        SettingsSubLabel("Mode", "speedometer")
                    }
                    .pickerStyle(.segmented)
                } else {
                    Button {
                        FanStudio.shared.showWindow(.settings)
                    } label: {
                        Label("Set up fan control…", systemImage: "wrench.and.screwdriver")
                    }
                }
                Button {
                    FanStudio.shared.showWindow()
                } label: {
                    Label("Open Tisa Fan Studio", systemImage: "macwindow")
                }
            } header: {
                SettingsHeading("Control", "slider.horizontal.3")
            } footer: {
                Text("Full Blast runs every fan at full speed; Automatic hands them back to macOS. Changing fan speed needs a one-time admin setup in Fan Studio, and again after the app is rebuilt. Fan Studio also has fan curves, profiles and every sensor. The Fans tab and the Fans tile on Home have the same two buttons.")
            }
        }
    }
}

struct AIUsageSettings: View {
    private let center = AIUsageCenter.shared

    var body: some View {
        Form {
            Section {
                if center.providers.isEmpty {
                    Text(center.isReady ? "No AI tools found on this Mac yet." : "Loading…")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(center.providers) { provider in
                        LabeledContent {
                            if let meter = provider.mainMeter {
                                Text(meter.fraction == nil ? meter.leftText : "\(meter.leftText) left")
                                    .monospacedDigit()
                                    .foregroundStyle(AIUsageStyle.tint(meter.fraction))
                            } else {
                                Text(provider.error == nil ? "—" : "Can't read")
                                    .foregroundStyle(.secondary)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                // The tool's own logo on a dark square, in line with the other rows' icons.
                                center.icon(for: provider.id)
                                    .frame(width: 14, height: 14)
                                    .settingsTile([Color(white: 0.30), Color(white: 0.18)], size: 22)
                                Text(provider.name)
                            }
                        }
                    }
                }
                Button {
                    AIUsageWindow.shared.show()
                } label: {
                    Label("Open AI Usage", systemImage: "sparkles")
                }
            } header: {
                SettingsHeading("Your AI tools", "sparkles")
            } footer: {
                Text("What's left of each tool's 5-hour limit (or the one closest to running out). Open AI Usage to add or hide tools, change the order and see every limit. It reads the logins those tools already keep on this Mac and asks each provider for your usage; nothing else is sent anywhere.")
            }
        }
        .onAppear { center.start() }
    }
}

struct HealthMonitorSettings: View {
    @ObservedObject private var monitor = SystemUsageMonitor.shared
    /// Refreshes the tab switch when the tab bar changes.
    @Default(.notchTabs) private var notchTabs

    var body: some View {
        let latest = monitor.latest
        Form {
            Section {
                reading("CPU", "cpu", SettingsTint.sky, SystemUsageFormat.percent(latest?.cpu), tint: Ink.cool)
                reading("Memory", "memorychip", SettingsTint.green, memoryText(latest?.memory), tint: Ink.good)
                reading("GPU", "display", SettingsTint.violet, gpuText(latest), tint: Ink.reset)
            } header: {
                SettingsHeading("Right now", "waveform.path.ecg")
            } footer: {
                Text("Updated every 2 seconds while you're looking at it. Memory is what apps, the system and compressed memory use, like Memory Used in Activity Monitor.")
            }

            Section {
                Toggle(isOn: Binding(get: { NotchTab.healthMonitor.isShown },
                                     set: { NotchTab.healthMonitor.setShown($0) })) {
                    SettingsLabel("Show Health Monitor tab", "waveform.path.ecg", SettingsPage.healthMonitor.colors)
                }
                .disabled(!NotchTab.healthMonitor.canToggle)
                Button {
                    (NSApp.delegate as? AppDelegate)?.openNotchUnderMouse(tab: .healthMonitor)
                } label: {
                    Label("Open Health Monitor", systemImage: "macwindow")
                }
            } header: {
                SettingsHeading("Tab", "rectangle.split.3x1")
            } footer: {
                Text("To move the tab, right-click the tab bar in the notch and drag it. To put Health Monitor on Home, press the pencil on Home, then +.")
            }
        }
        .watchesSystemUsage(in: "settings")
    }

    private func reading(_ title: LocalizedStringKey, _ symbol: String, _ colors: [Color], _ value: String, tint: Color) -> some View {
        LabeledContent {
            Text(value)
                .monospacedDigit()
                .foregroundStyle(tint)
        } label: {
            SettingsLabel(title, symbol, colors)
        }
    }

    private func memoryText(_ memory: SystemUsageSample.Memory?) -> String {
        let used = SystemUsageFormat.memory(memory)
        guard let pressure = memory?.pressure else { return used }
        return "\(used) · \(pressure)"
    }

    /// A dash before the first reading; some GPUs never report how busy they are.
    private func gpuText(_ sample: SystemUsageSample?) -> String {
        guard let sample else { return "—" }
        return sample.gpu == nil ? "Not available" : SystemUsageFormat.percent(sample.gpu?.fraction)
    }
}
