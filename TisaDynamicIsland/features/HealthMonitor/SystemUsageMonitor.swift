//
//  SystemUsageMonitor.swift
//  TisaDynamicIsland
//
//  One reader of CPU, memory and GPU use for everything that shows it: the Health Monitor
//  tab, its Home tiles, its Settings page and the Overview. It samples every 2 seconds only
//  while at least one of them is on screen, and keeps the last minute for the charts.
//

import Combine
import Foundation

@MainActor
final class SystemUsageMonitor: ObservableObject {
    static let shared = SystemUsageMonitor()
    /// One minute at one sample every 2 seconds.
    static let historyCount = 30

    @Published private(set) var samples: [SystemUsageSample] = []
    var latest: SystemUsageSample? { samples.last }
    private(set) var isSampling = false

    private let interval: Duration
    /// How long sampling carries on after the last viewer leaves.
    private let stopDelay: Duration
    private let makeSession: () -> @Sendable () async -> SystemUsageSample
    /// Viewers by where they are: "notch", or "settings" for the Settings window.
    private var viewers: [String: Int] = [:]
    /// Places whose views are alive but can't be seen, like a minimised Settings window.
    private var hiddenPlaces: Set<String> = []
    private var loop: Task<Void, Never>?
    private var stopping: Task<Void, Never>?

    /// `makeSession` is called each time sampling starts; the closure it returns takes one sample.
    init(interval: Duration = .seconds(2),
         makeSession: @escaping () -> @Sendable () async -> SystemUsageSample = SystemUsageMonitor.liveSession) {
        self.interval = interval
        self.stopDelay = interval * 1.5
        self.makeSession = makeSession
    }

    /// A new sampler, so each session measures CPU load from its own baseline.
    nonisolated static func liveSession() -> @Sendable () async -> SystemUsageSample {
        let sampler = SystemUsageSampler()
        return { await sampler.sample() }
    }

    /// Counts as a viewer in `place` until the calling task is cancelled, then returns.
    func watch(in place: String = "notch") async {
        viewers[place, default: 0] += 1
        update()
        defer {
            viewers[place, default: 0] -= 1
            update()
        }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3600))
        }
    }

    /// Whether views in `place` can be seen; hidden ones don't keep the readings coming.
    func setVisible(_ visible: Bool, place: String) {
        if visible { hiddenPlaces.remove(place) } else { hiddenPlaces.insert(place) }
        update()
    }

    private var isWatched: Bool {
        viewers.contains { $0.value > 0 && !hiddenPlaces.contains($0.key) }
    }

    /// Starts sampling for the first viewer. After the last one leaves it waits a moment before
    /// stopping: SwiftUI may take a view away just before the next one appears (a Home tile
    /// before the tab it opens), and the chart should keep its minute.
    private func update() {
        if isWatched {
            stopping?.cancel()
            stopping = nil
            if loop == nil { start() }
        } else if loop != nil, stopping == nil {
            let delay = stopDelay
            stopping = Task {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
                stop()
            }
        }
    }

    private func start() {
        // A fresh start: the chart never joins a reading from before the pause.
        samples = []
        isSampling = true
        let take = makeSession()
        let interval = interval
        loop = Task {
            while !Task.isCancelled {
                let sample = await take()
                guard !Task.isCancelled else { return }
                record(sample)
                try? await Task.sleep(for: interval)
            }
        }
    }

    private func stop() {
        loop?.cancel()
        loop = nil
        stopping = nil
        isSampling = false
    }

    private func record(_ sample: SystemUsageSample) {
        if samples.count >= Self.historyCount {
            samples.removeFirst(samples.count - Self.historyCount + 1)
        }
        samples.append(sample)
    }
}

/// How the readings are written on the tab, the tiles and in Settings.
enum SystemUsageFormat {
    /// "23%", or a dash before there's a reading.
    static func percent(_ fraction: Double?, locale: Locale = .current) -> String {
        guard let fraction else { return "—" }
        return fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// Gibibytes with at most one decimal: "11.2", "16".
    static func gib(_ bytes: UInt64, locale: Locale = .current) -> String {
        (Double(bytes) / 1_073_741_824).formatted(.number.precision(.fractionLength(0...1)).locale(locale))
    }

    /// "11.2 of 16 GiB", or a dash before there's a reading.
    static func memory(_ memory: SystemUsageSample.Memory?, locale: Locale = .current) -> String {
        guard let memory else { return "—" }
        return "\(gib(memory.used, locale: locale)) of \(gib(memory.total, locale: locale)) GiB"
    }
}
