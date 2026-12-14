//
//  HUDSettings.swift
//  TisaDynamicIsland
//
//  Settings › HUDs: replacing the system HUD, a live preview, the look (style cards, where it
//  shows, its colours) and the sound output.
//

import Defaults
import SwiftUI

struct HUD: View {
    @EnvironmentObject var vm: TisaViewModel
    @Default(.inlineHUD) private var inlineHUD
    @Default(.enableGradient) private var enableGradient
    @Default(.optionKeyAction) private var optionKeyAction
    @Default(.hudHeadphones) private var headphones
    @Default(.hudSteps) private var steps
    @Default(.hudSeconds) private var seconds
    @Default(.hudLook) private var look
    @Default(.hudReplacement) private var hudReplacement
    @Default(.hudStyle) private var style
    @Default(.hudColors) private var colors
    @Default(.showOpenNotchHUD) private var showOpenNotchHUD
    @State private var accessibilityAuthorized = false

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    SettingsIcon(symbol: "speaker.wave.2.fill", colors: SettingsTint.blue, size: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Replace system HUD")
                            .font(.headline)
                        Text("Shows volume, display brightness and keyboard light in the notch instead of the standard macOS HUD.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 40)
                    Defaults.Toggle("", key: .hudReplacement)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.large)
                        .disabled(!accessibilityAuthorized)
                }
                if !accessibilityAuthorized {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Accessibility access is required to replace the system HUD.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button {
                            XPCHelperClient.shared.requestAccessibilityAuthorization()
                        } label: {
                            Label("Request Accessibility", systemImage: "lock.shield")
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(.top, 6)
                }
            }

            Section {
                Defaults.Toggle(key: .hudScroll) {
                    SettingsLabel("Scroll the notch to adjust", "scroll", SettingsTint.blue)
                }
                .accessibilityLabel("Scroll the notch to adjust")
                .help("Scroll for volume, Option for brightness or Control for keyboard light")
                Text("Scroll over the closed notch for volume. Hold ⌥ for display brightness or ⌃ for keyboard light. With scrolling on, click to open the notch. Turn scrolling off to use swipe-down opening.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }

            Section {
                Defaults.Toggle(key: .hudCaps) { SettingsLabel("Caps Lock", "capslock.fill", SettingsTint.blue) }
                    .accessibilityLabel("Caps Lock alerts").help("Show Caps Lock changes when keyboard events are available")
                Defaults.Toggle(key: .hudCharger) { SettingsLabel("Charger connected", "battery.100.bolt", SettingsTint.gold) }
                    .accessibilityLabel("Charger alerts").help("Show charge and time to full when available")
                Defaults.Toggle(key: .hudHeadphones) { SettingsLabel("Bluetooth headphones", "headphones", SettingsTint.sky) }
                    .accessibilityLabel("Headphone alerts").help("Show newly connected Bluetooth audio outputs")
                Defaults.Toggle(key: .hudHeadphoneBattery) {
                    SettingsSubLabel("Look up headphone batteries", "battery.75")
                }
                .disabled(!headphones)
                .accessibilityLabel("Look up headphone batteries")
                .help("Ask System Information once on connection. Some devices omit bud or case levels.")
            } header: { SettingsHeading("Events", "bell.fill") }

            HUDLimitSettings()
            Section {
                HStack {
                    SettingsLabel("Stay on screen", "timer", SettingsTint.sky)
                    Spacer()
                    Slider(value: $seconds, in: 1...4, step: 0.1)
                        .frame(maxWidth: 180)
                        .accessibilityLabel("Stay on screen in seconds")
                        .help("Choose the HUD duration after the last change")
                    Text("\(seconds, specifier: "%.1f") s").font(.notchNumber(12)).frame(width: 44)
                }
                Picker(selection: $steps) {
                    ForEach(HUDTiming.choices, id: \.self) { Text("\($0)").tag($0) }
                } label: { SettingsLabel("Step size", "slider.horizontal.3", SettingsTint.blue) }
                .pickerStyle(.segmented)
                .accessibilityLabel("Steps from minimum to maximum")
                .help("Choose 16, 32 or 64 steps. Option and Shift together use quarter steps.")
            } header: { SettingsHeading("Timing & steps", "timer") }

            HUDPresetSettings()
            Section {
                HUDPreview()
            } header: {
                SettingsHeading("Preview", "eye.fill")
            }

            Section {
                Picker(selection: $look) {
                    Text("Plain").tag(HUDLookChoice.plain)
                    Text("Theme").tag(HUDLookChoice.theme)
                } label: { SettingsLabel("HUD look", "paintpalette.fill", SettingsTint.blue) }
                .pickerStyle(.segmented)
                .accessibilityLabel("HUD look")
                .help("Use plain black or match the current notch theme")
                HUDStyleCards()
                Picker(selection: $inlineHUD) {
                    Text("Below the notch").tag(false)
                    Text("Beside the camera").tag(true)
                } label: {
                    SettingsLabel("Position", "rectangle.topthird.inset.filled", SettingsTint.sky)
                }
                .disabled(style == .hero)
                .help("Hero always drops below the notch. Other styles remember your position.")
                Picker(selection: $colors) {
                    ForEach(HUDColors.allCases, id: \.self) { Text($0.title).tag($0) }
                } label: {
                    SettingsLabel("Colour", "paintpalette.fill", SettingsTint.violet,
                                  detail: colors == .byType ? "Volume in the accent colour, brightness warm yellow, keyboard light ice blue." : nil)
                }
                if style == .bar {
                    Picker(selection: $enableGradient) {
                        Text("Solid").tag(false)
                        Text("Fading").tag(true)
                    } label: {
                        SettingsSubLabel("Fill", "chart.bar.fill")
                    }
                }
                if !style.showsNumber {
                    Defaults.Toggle(key: .systemEventIndicatorShadow) {
                        SettingsLabel("Glow", "sparkles", SettingsTint.gold)
                    }
                    Defaults.Toggle(key: .showClosedNotchHUDPercentage) {
                        SettingsLabel("Show percentage", "percent", SettingsTint.green)
                    }
                }
            } header: {
                SettingsHeading("Look", "paintbrush.fill")
            }

            Section {
                Defaults.Toggle(key: .hudShowsOutput) {
                    SettingsLabel("Show sound output", "airpods.pro", SettingsTint.blue,
                                  detail: "AirPods, headphones or a display take the speaker's place. In the open notch, click it to switch outputs.")
                }
                HStack {
                    SettingsSubLabel("Playing through", "speaker.wave.2")
                    Spacer()
                    AudioOutputMenu()
                }
            } header: {
                SettingsHeading("Volume", "speaker.wave.2.fill")
            }

            Section {
                Defaults.Toggle(key: .showOpenNotchHUD) {
                    SettingsLabel("Show HUD in open notch", "macwindow", SettingsTint.sky)
                }
                Defaults.Toggle(key: .showOpenNotchHUDPercentage) {
                    SettingsSubLabel("Show percentage", "percent")
                }
                .disabled(!showOpenNotchHUD)
            } header: {
                SettingsHeading("Open Notch", "macbook", badge: "Beta")
            }

            Section {
                Picker(selection: $optionKeyAction) {
                    ForEach(OptionKeyAction.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                } label: {
                    SettingsLabel("Option key behaviour", "option", SettingsTint.grey)
                }
            } header: {
                SettingsHeading("Keys", "keyboard")
            }
            .disabled(!hudReplacement)
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("HUDs")
        .task {
            accessibilityAuthorized = await XPCHelperClient.shared.isAccessibilityAuthorized()
        }
        .onAppear {
            XPCHelperClient.shared.startMonitoringAccessibilityAuthorization()
        }
        .onDisappear {
            XPCHelperClient.shared.stopMonitoringAccessibilityAuthorization()
        }
        .onReceive(NotificationCenter.default.publisher(for: .accessibilityAuthorizationChanged)) { notification in
            if let granted = notification.userInfo?["granted"] as? Bool {
                accessibilityAuthorized = granted
            }
        }
    }
}

/// A pretend notch showing the HUD as set: below the notch or beside the camera, in the chosen
/// style and colours, stepping up and down like key presses. Drag its level to try it; the
/// Mac's own volume and brightness don't change.
private struct HUDPreview: View {
    @Default(.inlineHUD) private var inline
    @Default(.hudStyle) private var style
    @Default(.showClosedNotchHUDPercentage) private var showsPercentage
    @Default(.hudShowsOutput) private var showsOutput
    @ObservedObject private var outputs = AudioOutputs.shared
    @State private var type: SneakContentType = .volume
    @State private var value: CGFloat = 0.5
    @ObservedObject private var scene = DecorationScene.shared
    @State private var draggedAt = Date.distantPast

    var body: some View {
        VStack(spacing: 14) {
            Group {
                if style == .hero {
                    HUDHeroCard(type: type, value: $value, preview: true) { _ in draggedAt = Date() }
                        .padding(.horizontal, 10).padding(.bottom, 10).padding(.top, 24)
                        .background(Color.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22))
                        .frame(maxHeight: .infinity, alignment: .top)
                } else if style.usesInline(inline) { beside } else { below }
            }
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .frame(maxWidth: .infinity)
            .frame(height: style == .hero ? 124 : 96)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(LinearGradient(colors: [Color(white: 0.2), Color(white: 0.09)], startPoint: .top, endPoint: .bottom))
            )
            Picker("Preview", selection: $type) {
                Text("Volume").tag(SneakContentType.volume)
                Text("Brightness").tag(SneakContentType.brightness)
                Text("Keyboard light").tag(SneakContentType.backlight)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 320)
            .accessibilityLabel("HUD preview type").help("Preview a level without changing your Mac")
        }
        .padding(.vertical, 4)
        .task(id: scene.motionAllowed) { if scene.motionAllowed { await stepLikeKeyPresses() } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("HUD preview")
    }

    private var showsNumber: Bool { showsPercentage || style.showsNumber }

    private var level: some View {
        DraggableProgressBar(value: $value, type: type, onChange: { _ in draggedAt = Date() })
    }

    private var below: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(spacing: 14) {
                HUDIcon(type: type, value: value)
                    .frame(width: 20, height: 15)
                level
                if showsNumber {
                    HUDNumber(type: type, value: value, color: .white)
                        .frame(width: 42, alignment: .trailing)
                }
            }
            .imageScale(.large)
            .padding(6).modifier(HUDSurface())
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .frame(width: 290, height: 72)
        .background(Color.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 20, bottomTrailingRadius: 20))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var beside: some View {
        HStack(spacing: 0) {
            HStack(spacing: 5) {
                HUDIcon(type: type, value: value)
                    .frame(width: 20, height: 15, alignment: .leading)
                Text(name)
                    .font(.notch(.caption).weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: 96, alignment: .leading).padding(.vertical, 5).modifier(HUDSurface())
            Color.black.frame(width: 120)
            HStack(spacing: 6) {
                level
                if showsNumber {
                    HUDNumber(type: type, value: value)
                }
            }
            .frame(width: 96).padding(.vertical, 5).modifier(HUDSurface())
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(Color.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var name: String {
        switch type {
        case .volume:
            if showsOutput, let kind = outputs.current?.kind, kind.replacesSpeakerIcon { return kind.title }
            return "Volume"
        case .brightness: return "Brightness"
        default: return "Backlight"
        }
    }

    /// One step every half second, up to near full and back down, pausing after a drag.
    private func stepLikeKeyPresses() async {
        var rising = true
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(480))
            guard !Task.isCancelled else { return }
            guard Date().timeIntervalSince(draggedAt) > 2.5 else { continue }
            if value >= 0.93 { rising = false } else if value <= 0.13 { rising = true }
            let next = (value * 16 + (rising ? 1 : -1)).rounded() / 16
            withAnimation(.smooth(duration: 0.25)) { value = max(0, min(1, next)) }
        }
    }
}

/// The available styles, each showing a sample level.
private struct HUDStyleCards: View {
    @Default(.hudStyle) private var style
    @Default(.hudColors) private var colors

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            ForEach(HUDStyle.allCases, id: \.self) { option in
                let selected = option == style
                Button {
                    withAnimation(.smooth) { style = option }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 7) {
                            Image(systemName: "speaker.wave.2.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                            HUDLevelView(value: 0.625, type: .volume, style: option)
                            if option.showsNumber {
                                HUDNumber(type: .volume, value: 0.625, size: 10, style: option)
                            }
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(Color.black, in: RoundedRectangle(cornerRadius: 8))
                        Text(option.title)
                            .font(.system(size: 12, weight: .semibold))
                        Text(option.note)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(9)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(.white.opacity(selected ? 0.09 : 0.025), in: RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(selected ? Color.effectiveAccent : .white.opacity(0.1), lineWidth: selected ? 1.5 : 1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(option.title) style")
                .help(option.note)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
