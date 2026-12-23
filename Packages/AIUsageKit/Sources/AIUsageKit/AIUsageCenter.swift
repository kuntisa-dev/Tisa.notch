//
//  AIUsageCenter.swift
//  AIUsageKit
//
//  The public face of the engine for Super Notch: it starts the providers (on a
//  first run it turns on the tools that are signed in on this Mac, instead of showing a
//  welcome window), exposes a small summary per provider for the notch, and hands out the
//  full dashboard view for the AI Usage window.
//

import AppKit
import Observation
import SwiftUI

/// One row for the notch: a limit window (session, weekly…), a spend figure or a status.
public struct AIUsageMeter: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    /// How much of the limit is used, 0…1. Nil for plain values such as spend.
    public let fraction: Double?
    public let valueText: String
    /// What's left of the limit: "16%", "$4.20" or "120 requests". Same as `valueText` for plain values.
    public let leftText: String
    public let resetsAt: Date?

    /// How much of the limit is left, 0…1: the other side of `fraction`.
    public var leftFraction: Double? { fraction.map { 1 - $0 } }
}

public struct AIUsageProvider: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let plan: String?
    public let meters: [AIUsageMeter]
    public let error: String?
    public let warning: String?
    public let isRefreshing: Bool
    public let refreshedAt: Date?

    /// The limit closest to running out, for compact displays.
    public var tightestMeter: AIUsageMeter? {
        meters.filter { $0.fraction != nil }.max { ($0.fraction ?? 0) < ($1.fraction ?? 0) }
    }
}

@MainActor
@Observable
public final class AIUsageCenter {
    public static let shared = AIUsageCenter()

    public private(set) var isReady = false
    private var container: AppContainer?
    private var starting = false
    @ObservationIgnored private var visibleViews: Set<UUID> = []
    private let updater = UpdaterController()

    private init() {}

    private var generation = 0

    public func stop() {
        generation += 1
        visibleViews.removeAll()
        container = nil
        isReady = false
        starting = false
    }

    public func start() {
        let request = generation
        guard !starting else { return }
        starting = true
        AppLog.bootstrap()
        let isFresh = SettingsMigrator.isFreshInstall()
        SettingsMigrator.migrate()
        Task {
            if !LoginShellEnvironment.shared.capturedSuccessfully {
                await Task.detached(priority: .userInitiated) {
                    _ = LoginShellEnvironment.shared.ensureCaptured()
                }.value
            }
            let container = await AppContainer(isFreshInstall: isFresh)
            if isFresh {
                // No welcome window inside the notch: turn on the tools signed in on this Mac.
                let detected = await FirstRunSeeder.detectLocalProviders(container.providers)
                container.enablement.seedEnabledProviders(detected)
                container.onboarding.dismissCustomizeHint()
                AppLog.info(.config, "first run inside Super Notch: enabled \(detected.sorted())")
            }
            guard self.generation == request else { return }
            container.setUsageVisible(!self.visibleViews.isEmpty)
            container.startRefreshing()
            self.container = container
            self.isReady = true
        }
    }

    public func setVisible(_ visible: Bool, viewID: UUID) {
        if visible {
            visibleViews.insert(viewID)
            start()
        } else {
            visibleViews.remove(viewID)
        }
        container?.setUsageVisible(!visibleViews.isEmpty)
    }

    public func refresh(providerID: String) async {
        await container?.dataStore.refreshOnUserRequest(providerID: providerID)
    }

    /// Enabled providers in the user's order, with what the notch shows for each.
    public var providers: [AIUsageProvider] {
        guard let container else { return [] }
        let ids = container.layout.orderedProviderIDs().filter { container.enablement.isEnabled($0) }
        return ids.compactMap { id in
            let snapshot = container.dataStore.snapshots[id]
            let name = snapshot?.displayName
                ?? container.registry.providers.first { $0.id == id }?.displayName
                ?? id
            let meters = (snapshot?.lines ?? []).enumerated().compactMap { index, line in
                Self.meter(for: line, id: "\(id).\(index)")
            }
            return AIUsageProvider(
                id: id,
                name: name,
                plan: snapshot?.plan,
                meters: meters,
                error: container.dataStore.providerErrors[id],
                warning: snapshot?.warning,
                isRefreshing: container.dataStore.refreshingProviderIDs.contains(id),
                refreshedAt: snapshot?.refreshedAt
            )
        }
    }

    /// Account-specific cards reuse the mark registered by their provider.
    public func icon(for providerID: String) -> some View {
        let source = container?.registry.provider(id: providerID)?.icon ?? .providerMark(providerID)
        return ProviderIcon(source: source, inset: 0.04)
    }

    /// The full dashboard (cards, customize, settings), for a window.
    public func dashboardView() -> AnyView {
        guard let container else {
            return AnyView(ProgressView().controlSize(.small).frame(width: 320, height: 200))
        }
        return AnyView(
            DashboardView()
                .reduceAnimationsWhenRequested()
                .environment(container)
                .environment(container.layout)
                .environment(container.dataStore)
                .environment(container.transparency)
                .environment(updater)
                .environment(\.resetClaims, container.resetClaims)
                .defaultAppStorage(.aiUsage)
        )
    }

    // MARK: - Summaries

    static func meter(for line: MetricLine, id: String) -> AIUsageMeter? {
        switch line {
        case let .progress(label, used, limit, format, resetsAt, _, _):
            guard used.isFinite, limit.isFinite, limit > 0 else {
                return AIUsageMeter(id: id, label: label, fraction: nil, valueText: "—", leftText: "—", resetsAt: resetsAt)
            }
            let fraction = min(1, max(0, used / limit))
            let remaining = max(0, limit - used)
            let text: String
            let left: String
            switch format {
            case .percent:
                text = "\(Int((fraction * 100).rounded()))%"
                left = "\(Int(((1 - fraction) * 100).rounded()))%"
            case .dollars:
                text = "\(money(used)) of \(money(limit))"
                left = money(remaining)
            case .count(let suffix):
                text = "\(used.formatted(.number.precision(.fractionLength(0)))) of \(limit.formatted(.number.precision(.fractionLength(0))))\(suffix.isEmpty ? "" : " \(suffix)")"
                left = "\(remaining.formatted(.number.precision(.fractionLength(0))))\(suffix.isEmpty ? "" : " \(suffix)")"
            }
            return AIUsageMeter(id: id, label: label, fraction: fraction, valueText: text, leftText: left, resetsAt: resetsAt)
        case let .values(label, values, _, _, _, _):
            let readings = values.filter { $0.number.isFinite }.map { value in
                (value.estimated ? "≈" : "") + MetricFormatter.string(for: value, style: .row)
            }
            guard !readings.isEmpty else { return nil }
            let text = readings.joined(separator: " · ")
            return AIUsageMeter(id: id, label: label, fraction: nil, valueText: text, leftText: text, resetsAt: nil)
        case let .text(label, value, _, _), let .badge(label, value, _, _):
            return AIUsageMeter(id: id, label: label, fraction: nil, valueText: value, leftText: value, resetsAt: nil)
        case .chart:
            return nil
        }
    }

    private static func money(_ value: Double) -> String {
        value.formatted(.currency(code: "USD").precision(.fractionLength(value >= 100 ? 0 : 2)))
    }
}
