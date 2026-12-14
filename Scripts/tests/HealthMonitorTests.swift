//
//  HealthMonitorTests.swift
//  Tisa Dynamic Island
//
//  Runs the Health Monitor's logic tests: the shared monitor only samples while something
//  watches it, keeps a minute of history and starts fresh after a pause, and the numbers are
//  written the same way everywhere. Run with Scripts/test-health-monitor.sh.
//

import Foundation

nonisolated(unsafe) var failures = 0

func check(_ condition: Bool, _ name: String) {
    if !condition {
        failures += 1
        print("FAIL: \(name)")
    }
}

/// Counts samples and sessions for the fake samplers.
actor Counter {
    private(set) var value = 0
    func next() -> Int {
        value += 1
        return value
    }
}

func pause(_ milliseconds: Int) async {
    try? await Task.sleep(for: .milliseconds(milliseconds))
}

func sample(cpu: Double?) -> SystemUsageSample {
    SystemUsageSample(cpu: cpu, memory: nil, gpu: nil)
}

@main
struct HealthMonitorTests {
    @MainActor
    static func main() async {
        await samplesOnlyWhileWatched()
        await keepsWatchingUntilLastViewerLeaves()
        await historyKeepsLastThirty()
        await freshSessionAfterRestart()
        await switchingViewersKeepsHistory()
        await hiddenSettingsWindowDoesNotSample()
        formatting()
        if failures > 0 {
            print("\(failures) Health Monitor check(s) failed")
            exit(1)
        }
        print("Health Monitor tests passed")
    }

    /// A monitor whose samples count up from 1 (cpu = n / 1000).
    @MainActor
    static func countingMonitor(_ calls: Counter, interval: Duration = .milliseconds(20)) -> SystemUsageMonitor {
        SystemUsageMonitor(interval: interval) {
            { sample(cpu: Double(await calls.next()) / 1000) }
        }
    }

    @MainActor
    static func samplesOnlyWhileWatched() async {
        let calls = Counter()
        let monitor = countingMonitor(calls)
        await pause(100)
        check(await calls.value == 0, "no samples without a viewer")
        check(!monitor.isSampling, "not sampling without a viewer")

        let viewer = Task { await monitor.watch() }
        await pause(150)
        let seen = await calls.value
        check(seen >= 3, "samples while watched (got \(seen))")
        check(monitor.isSampling, "sampling while watched")
        // The newest sample may still be on its way to the main actor.
        check((seen - 1...seen).contains(monitor.samples.count), "every sample is kept (\(monitor.samples.count) of \(seen))")

        viewer.cancel()
        await pause(60)
        let stopped = await calls.value
        await pause(150)
        check(await calls.value == stopped, "no samples after the viewer leaves")
        check(!monitor.isSampling, "not sampling after the viewer leaves")
    }

    @MainActor
    static func keepsWatchingUntilLastViewerLeaves() async {
        let calls = Counter()
        let monitor = countingMonitor(calls)
        let first = Task { await monitor.watch() }
        let second = Task { await monitor.watch() }
        await pause(60)
        first.cancel()
        let before = await calls.value
        await pause(100)
        check(await calls.value > before, "still samples while one viewer remains")
        check(monitor.isSampling, "still sampling while one viewer remains")

        second.cancel()
        await pause(60)
        let stopped = await calls.value
        await pause(150)
        check(await calls.value == stopped, "stops when the last viewer leaves")
        check(!monitor.isSampling, "not sampling when the last viewer leaves")
    }

    @MainActor
    static func historyKeepsLastThirty() async {
        let calls = Counter()
        let monitor = countingMonitor(calls, interval: .milliseconds(5))
        let viewer = Task { await monitor.watch() }
        await pause(400)
        viewer.cancel()
        await pause(30)
        check(monitor.samples.count == SystemUsageMonitor.historyCount,
              "keeps \(SystemUsageMonitor.historyCount) samples (got \(monitor.samples.count))")
        let values = monitor.samples.compactMap(\.cpu)
        let inOrder = zip(values, values.dropFirst()).allSatisfy { abs($1 - $0 - 0.001) < 0.000_001 }
        check(values.count == monitor.samples.count && inOrder, "drops the oldest and keeps the order")
    }

    @MainActor
    static func freshSessionAfterRestart() async {
        let sessions = Counter()
        let monitor = SystemUsageMonitor(interval: .milliseconds(20)) {
            let session = Task { await sessions.next() }
            return { sample(cpu: Double(await session.value)) }
        }
        let first = Task { await monitor.watch() }
        await pause(80)
        first.cancel()
        await pause(60)
        let second = Task { await monitor.watch() }
        await pause(100)
        check(await sessions.value == 2, "a new session each time sampling starts (got \(await sessions.value))")
        check(!monitor.samples.isEmpty && monitor.samples.allSatisfy { $0.cpu == 2 },
              "history starts empty after a restart")
        second.cancel()
    }

    /// Clicking a Home tile swaps it for the tab: the chart keeps its minute.
    @MainActor
    static func switchingViewersKeepsHistory() async {
        let sessions = Counter()
        let monitor = SystemUsageMonitor(interval: .milliseconds(20)) {
            let session = Task { await sessions.next() }
            return { sample(cpu: Double(await session.value)) }
        }
        let tile = Task { await monitor.watch() }
        await pause(80)
        let before = monitor.samples.count
        tile.cancel()
        // SwiftUI may take the tile away a moment before the tab appears.
        await pause(2)
        let tab = Task { await monitor.watch() }
        await pause(10)
        check(await sessions.value == 1, "the tab carries on the tile's session (got \(await sessions.value))")
        check(monitor.samples.count >= before, "the tab keeps the tile's history (\(monitor.samples.count) of \(before))")
        tab.cancel()
    }

    /// A Settings window that's minimised, covered or on another Space doesn't count.
    @MainActor
    static func hiddenSettingsWindowDoesNotSample() async {
        let calls = Counter()
        let monitor = countingMonitor(calls)
        monitor.setVisible(false, place: "settings")
        let page = Task { await monitor.watch(in: "settings") }
        await pause(100)
        check(await calls.value == 0, "no samples while the Settings window is hidden")
        check(!monitor.isSampling, "not sampling while the Settings window is hidden")

        monitor.setVisible(true, place: "settings")
        await pause(100)
        check(await calls.value > 0, "samples once the Settings window shows")

        monitor.setVisible(false, place: "settings")
        await pause(60)
        let stopped = await calls.value
        await pause(150)
        check(await calls.value == stopped && !monitor.isSampling, "stops when the Settings window is hidden again")
        page.cancel()
    }

    static func formatting() {
        let english = Locale(identifier: "en_US")
        check(SystemUsageFormat.percent(0.234, locale: english) == "23%", "23%")
        check(SystemUsageFormat.percent(1, locale: english) == "100%", "100%")
        check(SystemUsageFormat.percent(nil, locale: english) == "—", "no reading is a dash")
        check(SystemUsageFormat.gib(12_025_908_428, locale: english) == "11.2", "11.2 GiB")
        check(SystemUsageFormat.gib(17_179_869_184, locale: english) == "16", "16 GiB")
        let memory = SystemUsageSample.Memory(used: 12_025_908_428, total: 17_179_869_184, pressure: "Normal")
        check(SystemUsageFormat.memory(memory, locale: english) == "11.2 of 16 GiB", "memory used of total")
        check(SystemUsageFormat.memory(nil, locale: english) == "—", "no memory reading is a dash")
    }
}
