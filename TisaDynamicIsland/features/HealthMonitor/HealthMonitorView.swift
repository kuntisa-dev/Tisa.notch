import SwiftUI

struct HealthMonitorView: View {
    @ObservedObject private var monitor = SystemUsageMonitor.shared

    var body: some View {
        let samples = monitor.samples
        let latest = monitor.latest
        let memory = latest?.memory
        HStack(spacing: 8) {
            metric("CPU", symbol: "cpu", tint: Ink.cool, values: samples.map(\.cpu),
                   detail: samples.count < 2 && latest?.cpu == nil ? "Measuring CPU load…" : "Across all CPU cores")
            metric("Memory", symbol: "memorychip", tint: Ink.good, values: samples.map { $0.memory?.fraction },
                   detail: memory == nil ? "Physical RAM" : SystemUsageFormat.memory(memory),
                   secondary: memory?.pressure.map { "Pressure: " + $0 })
            metric("GPU", symbol: "display", tint: Ink.reset, values: samples.map { $0.gpu?.fraction },
                   detail: gpuDetail(latest))
        }
        .padding(.top, 2)
        .watchesSystemUsage()
    }

    private func metric(_ title: String, symbol: String, tint: Color, values: [Double?],
                        detail: String, secondary: String? = nil) -> some View {
        let fraction = values.last ?? nil
        let reading = SystemUsageFormat.percent(fraction)
        return VStack(alignment: .leading, spacing: 3) {
            Label(title, systemImage: symbol)
                .font(.notch(.headline))
                .foregroundStyle(NotchInk.primary)
            Text(reading)
                .font(.notchNumber(26))
                .foregroundStyle(tint)
            UsageHistoryChart(values: values, tint: tint)
                .frame(maxHeight: 28)
                .accessibilityHidden(true)
            Text(detail)
                .font(.notch(.caption))
                .foregroundStyle(NotchInk.secondary)
                .lineLimit(2)
            if let secondary {
                Text(secondary)
                    .font(.notch(.caption))
                    .foregroundStyle(NotchInk.secondary)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .homeCard()
        .accessibilityElement(children: .combine)
    }

    private func gpuDetail(_ sample: SystemUsageSample?) -> String {
        guard let sample else { return "Sampling…" }
        guard let gpu = sample.gpu else { return "Usage unavailable on this GPU" }
        return gpu.reportingDevices > 1 ? "Busiest of \(gpu.reportingDevices) GPUs" : "Device utilization"
    }
}

extension View {
    /// Keeps the shared CPU, memory and GPU readings coming while this view is on screen.
    /// Settings views pass "settings", so a hidden Settings window doesn't count.
    func watchesSystemUsage(in place: String = "notch") -> some View {
        task(id: ProAccess.shared.isPro) {
            if ProAccess.shared.isPro { await SystemUsageMonitor.shared.watch(in: place) }
        }
    }
}

/// A reading's last minute as a line, on a fixed one-minute scale as samples arrive. Missing
/// readings leave a gap.
struct UsageHistoryChart: View {
    let values: [Double?]
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let count = SystemUsageMonitor.historyCount
            var path = Path()
            var connected = false
            for (index, value) in values.enumerated() {
                guard let value else { connected = false; continue }
                let x = CGFloat(count - values.count + index) / CGFloat(count - 1)
                let point = CGPoint(x: 1 + x * max(0, size.width - 2), y: 1 + (1 - value) * max(0, size.height - 2))
                if connected { path.addLine(to: point) } else {
                    path.move(to: point)
                    context.fill(Path(ellipseIn: CGRect(x: point.x - 1, y: point.y - 1, width: 2, height: 2)), with: .color(tint))
                }
                connected = true
            }
            context.stroke(path, with: .color(tint), lineWidth: 1.5)
        }
    }
}
