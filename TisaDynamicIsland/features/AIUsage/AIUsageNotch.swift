//
//  AIUsageNotch.swift
//  TisaDynamicIsland
//
//  AI Usage in the notch: how much of your Claude, Codex, Cursor… limits you've used.
//  The engine (Packages/AIUsageKit) reads the logins those tools already keep on this
//  Mac and asks each provider for usage. Nothing else leaves the Mac.
//

import AIUsageKit
import AppKit
import Defaults
import SwiftUI

@MainActor
final class AIUsageWindow: NSObject, NSWindowDelegate {
    static let shared = AIUsageWindow()

    private var window: NSWindow?
    private let visibilityID = UUID()

    func close() { window?.close() }

    func show() {
        guard ProAccess.shared.isPro else { return }
        AIUsageCenter.shared.start()
        NSApp.setActivationPolicy(.regular)
        let window = self.window ?? makeWindow()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "AI Usage"
        window.contentViewController = NSHostingController(rootView: AIUsageWindowContent())
        window.contentMinSize = NSSize(width: 340, height: 420)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("AIUsage")
        return window
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        AIUsageCenter.shared.setVisible(window.occlusionState.contains(.visible), viewID: visibilityID)
    }

    func windowWillClose(_ notification: Notification) {
        AIUsageCenter.shared.setVisible(false, viewID: visibilityID)
        if SettingsWindowController.shared.window?.isVisible != true {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

/// Swaps the spinner for the dashboard once the engine is ready.
private struct AIUsageWindowContent: View {
    private let center = AIUsageCenter.shared

    var body: some View {
        if center.isReady {
            center.dashboardView()
        } else {
            ProgressView("Looking for your AI tools…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

enum AIUsageStyle {
    /// Accent when there's room, amber past 75 %, red past 90 %.
    static func tint(_ fraction: Double?) -> Color {
        guard let fraction else { return Color.effectiveAccent }
        if fraction >= 0.9 { return HomeStyle.alert }
        if fraction >= 0.75 { return HomeStyle.warning }
        return Color.effectiveAccent
    }

    /// "2h 14m", "45m", "3d 4h": time left until a limit resets, short enough for a tile.
    static func resetShort(_ date: Date?, now: Date = .now) -> String? {
        guard let date, date > now else { return nil }
        let minutes = Int((date.timeIntervalSince(now) / 60).rounded(.up))
        let days = minutes / 1440, hours = minutes / 60 % 24, rest = minutes % 60
        if days > 0 { return hours > 0 ? "\(days)d \(hours)h" : "\(days)d" }
        if hours > 0 { return rest > 0 ? "\(hours)h \(rest)m" : "\(hours)h" }
        return "\(rest)m"
    }

    static func resetText(_ date: Date?) -> String? {
        guard let date, date > .now else { return nil }
        return "Resets " + date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
    }
}

/// Each visible tile or tab shares the same refresh loop, including across displays.
struct AIUsageVisibility: ViewModifier {
    @State private var viewID = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { AIUsageCenter.shared.setVisible(true, viewID: viewID) }
            .onDisappear { AIUsageCenter.shared.setVisible(false, viewID: viewID) }
    }
}

// MARK: - AI tab

struct AIUsageTabView: View {
    private let center = AIUsageCenter.shared

    var body: some View {
        Group {
            if !center.isReady {
                ProgressView("Looking for your AI tools…")
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .homeCard()
            } else if center.providers.isEmpty {
                emptyState
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(center.providers) { provider in
                            AIProviderCard(provider: provider)
                                .frame(width: 214)
                        }
                        openCard
                    }
                }
            }
        }
        .padding(.top, 2)
        .modifier(AIUsageVisibility())
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 22))
                .foregroundStyle(NotchInk.label)
            Text("No AI tools found on this Mac")
                .font(.notch(.headline, size: 13))
            Text("Sign in to Claude Code, Codex, Cursor or another supported tool, or turn providers on in AI Usage › Customize.")
                .font(.notch(.caption))
                .foregroundStyle(HomeStyle.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("Open AI Usage") { AIUsageWindow.shared.show() }
                .buttonStyle(HomePillButtonStyle(prominent: true))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .homeCard()
    }

    private var openCard: some View {
        Button {
            AIUsageWindow.shared.show()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: "arrow.up.forward.app")
                    .font(.system(size: 18, weight: .semibold))
                Text("Details,\nspend and settings")
                    .font(.notch(.caption))
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(NotchInk.secondary)
            .frame(width: 110)
            .frame(maxHeight: .infinity)
            .homeCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(GlassPressStyle())
    }
}

/// One provider: its mark, name and plan, then each limit as a bar.
private struct AIProviderCard: View {
    let provider: AIUsageProvider

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                AIProviderBadge(provider: provider, size: 16)
                Text(provider.name)
                    .font(.notch(.headline))
                    .lineLimit(1)
                    .ink(Ink.provider(provider.name))
                Spacer(minLength: 4)
                if let plan = provider.plan {
                    Text(plan)
                        .font(.notch(.caption))
                        .lineLimit(1)
                        .ink(HomeStyle.secondary, Ink.detail)
                }
            }
            HStack(spacing: 4) {
                if provider.isRefreshing {
                    ProgressView().controlSize(.mini)
                    Text("Checking…")
                } else if let issue = provider.error ?? provider.warning {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(HomeStyle.warning)
                    Group {
                        if provider.error != nil, let date = provider.refreshedAt {
                            Text("Last reading \(date, style: .relative) ago")
                        } else if provider.error != nil {
                            Text("Couldn’t update")
                        } else {
                            Text(issue)
                        }
                    }
                    .lineLimit(1)
                    .help(issue)
                } else if let date = provider.refreshedAt {
                    Text("Checked \(date, style: .relative) ago")
                } else {
                    Text("Awaiting first reading")
                }
                Spacer(minLength: 0)
                Button {
                    Task { await AIUsageCenter.shared.refresh(providerID: provider.id) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 20, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(provider.isRefreshing)
                .help("Refresh \(provider.name)")
                .accessibilityLabel("Refresh \(provider.name)")
            }
            .font(.notch(.caption))
            .foregroundStyle(NotchInk.secondary)

            if provider.meters.isEmpty {
                if let error = provider.error {
                    Text(error)
                        .font(.notch(.caption))
                        .foregroundStyle(HomeStyle.warning)
                        .lineLimit(3)
                }
                Spacer(minLength: 0)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 7) {
                        ForEach(provider.meters) { meter in
                            AIMeterRow(meter: meter)
                        }
                    }
                }
            }
        }
        .padding(10)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .homeCard()
    }
}

private struct AIMeterRow: View {
    let meter: AIUsageMeter

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(meter.label)
                    .font(.notch(.caption))
                    .lineLimit(1)
                    .ink(NotchInk.secondary, Ink.cool)
                Spacer(minLength: 4)
                Text(meter.fraction == nil ? meter.leftText : "\(meter.leftText) left")
                    .font(.notchNumber(11))
                    .monospacedDigit()
                    .lineLimit(1)
                    .ink(Ink.title)
                    .help(meter.valueText)
            }
            if let fraction = meter.fraction {
                AIUsageBar(used: fraction)
                if let date = meter.resetsAt {
                    TimelineView(.periodic(from: .now, by: 60)) { context in
                        if let countdown = AIUsageStyle.resetShort(date, now: context.date) {
                            Text("Resets in \(countdown)")
                        } else {
                            Text("Reset due · awaiting reading")
                        }
                    }
                    .font(.notch(.caption))
                    .ink(HomeStyle.tertiary, Ink.reset)
                }
            }
        }
    }
}

/// A dark backing keeps the provider's artwork visible over picture themes.
struct AIProviderBadge: View {
    let provider: AIUsageProvider
    var size: CGFloat = 12
    @Default(.notchTheme) private var theme

    var body: some View {
        AIUsageCenter.shared.icon(for: provider.id)
            .frame(width: size, height: size)
            .padding(theme.usesPicture ? 2 : 0)
            .background {
                if theme.usesPicture {
                    RoundedRectangle(cornerRadius: (size + 4) * 0.3, style: .continuous)
                        .fill(.black.opacity(0.8))
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Home box

struct AIUsageBox: View {
    let size: HomeBoxSize
    private let center = AIUsageCenter.shared
    @ObservedObject private var coordinator = TisaViewCoordinator.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HomeLabel(title: "AI Usage", trailing: "Left · resets in")
            if !center.isReady {
                Spacer(minLength: 0)
                ProgressView().controlSize(.small).frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else if center.providers.isEmpty {
                Spacer(minLength: 0)
                Text("No AI tools found")
                    .font(.notch(.body))
                    .foregroundStyle(HomeStyle.secondary)
                Spacer(minLength: 0)
            } else {
                // Refresh the "resets in" times every minute.
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    ViewThatFits(in: .vertical) {
                        providers(3, now: context.date)
                        providers(2, now: context.date)
                        providers(1, now: context.date)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .homeCard()
        .contentShape(Rectangle())
        .onTapGesture {
            coordinator.currentView = .aiUsage
        }
        .modifier(AIUsageVisibility())
    }

    private func providers(_ count: Int, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(center.providers.prefix(count)) { provider in
                section(provider, now: now)
            }
        }
    }

    /// The provider's name, then its 5-hour and weekly limits with when each resets.
    /// Providers without those show their tightest limit instead.
    private func section(_ provider: AIUsageProvider, now: Date) -> some View {
        let windows = [provider.sessionMeter.map { ("5-hour", $0) }, provider.weeklyMeter.map { ("Weekly", $0) }]
            .compactMap { $0 }
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                AIProviderBadge(provider: provider, size: 12)
                Text(provider.name)
                    .font(.notch(.headline, size: 12))
                    .lineLimit(1)
                    .ink(Ink.provider(provider.name))
                Spacer(minLength: 4)
                if windows.isEmpty, provider.tightestMeter == nil {
                    Text(provider.error == nil ? "—" : "!")
                        .font(.notchNumber(11))
                        .foregroundStyle(provider.error == nil ? .white : HomeStyle.warning)
                }
            }
            if windows.isEmpty, let meter = provider.tightestMeter {
                meterRow(meter.label, meter, now: now)
            } else {
                ForEach(windows, id: \.0) { name, meter in
                    meterRow(name, meter, now: now)
                }
            }
        }
    }

    private func meterRow(_ name: String, _ meter: AIUsageMeter, now: Date) -> some View {
        HStack(spacing: 6) {
            Text(name)
                .font(.notch(.caption))
                .lineLimit(1)
                .inkColor(HomeStyle.secondary, Ink.cool)
                .frame(width: 40, alignment: .leading)
                .ink(Ink.cool)
            AIUsageBar(used: meter.fraction ?? 0)
            Text(meter.leftText)
                .font(.notchNumber(11))
                .monospacedDigit()
                .lineLimit(1)
                .frame(minWidth: 30, alignment: .trailing)
                .ink(Ink.title)
            Label(AIUsageStyle.resetShort(meter.resetsAt, now: now) ?? "—", systemImage: "arrow.clockwise")
                .font(.notch(.caption))
                .monospacedDigit()
                .lineLimit(1)
                .inkColor(HomeStyle.secondary, Ink.reset)
                .frame(width: 58, alignment: .leading)
                .ink(Ink.reset)
                .help(AIUsageStyle.resetText(meter.resetsAt) ?? "No reset time")
        }
    }
}

/// A thin bar of what's left: full after a reset, emptying as you use it, and turning
/// amber then red as it runs low.
struct AIUsageBar: View {
    /// How much is used, 0…1.
    let used: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.1))
                Capsule().fill(AIUsageStyle.tint(used))
                    .frame(width: geometry.size.width * (1 - used))
            }
        }
        .frame(height: 4)
    }
}

extension AIUsageProvider {
    /// The five-hour window Claude and Codex call a session.
    var sessionMeter: AIUsageMeter? {
        meters.first { $0.fraction != nil && $0.label.localizedCaseInsensitiveContains("session") }
    }

    var weeklyMeter: AIUsageMeter? {
        meters.first { $0.fraction != nil && $0.label.localizedCaseInsensitiveContains("week") }
    }

    /// The one limit small tiles show: the 5-hour window, else whichever is closest to running out.
    var mainMeter: AIUsageMeter? { sessionMeter ?? tightestMeter }
}
