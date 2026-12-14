//
//  HealthMonitorBox.swift
//  TisaDynamicIsland
//
//  Health Monitor on Home. Medium and Large tiles show CPU, RAM and GPU with their last
//  minute as lines, like the tab; the Small, Wide and Portrait versions are in
//  HomeCompactWidgets.swift and HomePortraitWidgets.swift. Click a tile to open the tab.
//

import SwiftUI

/// The three readings a Health Monitor tile shows, in the tab's colours.
enum HealthMetric: CaseIterable {
    case cpu
    case memory
    case gpu

    var title: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return "RAM"
        case .gpu: return "GPU"
        }
    }

    var symbol: String {
        switch self {
        case .cpu: return "cpu"
        case .memory: return "memorychip"
        case .gpu: return "display"
        }
    }

    var tint: Color {
        switch self {
        case .cpu: return Ink.cool
        case .memory: return Ink.good
        case .gpu: return Ink.reset
        }
    }

    func fraction(_ sample: SystemUsageSample?) -> Double? {
        switch self {
        case .cpu: return sample?.cpu
        case .memory: return sample?.memory?.fraction
        case .gpu: return sample?.gpu?.fraction
        }
    }
}

extension SystemUsageMonitor {
    /// macOS says memory is running out: the tiles glow like the Fans tile does when it's hot.
    var isUnderPressure: Bool { latest?.memory?.pressure == "Critical" }

    /// "Memory warning" while memory is tight, else nothing.
    var pressureNote: String? {
        guard let pressure = latest?.memory?.pressure, pressure != "Normal" else { return nil }
        return "Memory \(pressure.lowercased())"
    }
}

struct HealthMonitorBox: View {
    let size: HomeBoxSize
    @ObservedObject private var monitor = SystemUsageMonitor.shared
    @ObservedObject private var coordinator = TisaViewCoordinator.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HomeLabel(title: "Health Monitor", trailing: monitor.pressureNote)
            HStack(alignment: .top, spacing: 8) {
                ForEach(HealthMetric.allCases, id: \.self) { metric in
                    column(metric)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .homeCard(highlight: monitor.isUnderPressure ? HomeStyle.alert : nil)
        .contentShape(Rectangle())
        .onTapGesture { coordinator.currentView = .healthMonitor }
        .watchesSystemUsage()
    }

    private func column(_ metric: HealthMetric) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(metric.title, systemImage: metric.symbol)
                .font(.notch(.label))
                .lineLimit(1)
                .ink(NotchInk.label, NotchInk.label)
            Text(SystemUsageFormat.percent(metric.fraction(monitor.latest)))
                .font(.notchNumber(size == .large ? 22 : 18))
                .monospacedDigit()
                .foregroundStyle(metric.tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .ink(metric.tint)
            UsageHistoryChart(values: monitor.samples.map { metric.fraction($0) }, tint: metric.tint)
                .frame(maxHeight: .infinity)
                .accessibilityHidden(true)
            if size == .large, metric == .memory, let memory = monitor.latest?.memory {
                Text(SystemUsageFormat.memory(memory))
                    .font(.notch(.caption))
                    .monospacedDigit()
                    .lineLimit(1)
                    .ink(HomeStyle.secondary, Ink.detail)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// A reading as a thin bar that fills up, for the Portrait tile.
struct HealthBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.1))
                Capsule().fill(tint)
                    .frame(width: geometry.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 4)
    }
}
