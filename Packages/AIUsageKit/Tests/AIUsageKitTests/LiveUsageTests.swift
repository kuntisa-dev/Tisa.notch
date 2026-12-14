import Foundation
import Testing
@testable import AIUsageKit

@MainActor
struct LiveUsageTests {
    @Test func visibleCacheExpiresEarlierWithoutDiscardingTheLastReading() {
        let domain = "tisa-live-tests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var now = start
        let cache = ProviderSnapshotCache(userDefaults: defaults, now: { now })
        let card = ProviderSnapshot(providerID: "example", displayName: "Example", lines: [], refreshedAt: start)
        cache.store(card)
        now = start.addingTimeInterval(59)
        #expect(cache.snapshot(providerID: card.providerID, maxAge: RefreshSetting.visibleInterval) != nil)
        now = start.addingTimeInterval(60)
        #expect(cache.snapshot(providerID: card.providerID, maxAge: RefreshSetting.visibleInterval) == nil)
        #expect(cache.snapshot(providerID: card.providerID) == card)
        now = start.addingTimeInterval(300)
        #expect(cache.snapshot(providerID: card.providerID) == nil)
        #expect(cache.loadSnapshots(providerIDs: [card.providerID])[card.providerID] == card)
    }

    @Test func foregroundRefreshRetriesWithoutReplacingLastGoodUsageOnFailure() async {
        let domain = "tisa-live-tests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        var now = Date(timeIntervalSince1970: 1_700_000_000)
        let runtime = TestProvider()
        let reading = ProviderSnapshot(providerID: runtime.provider.id, displayName: "Example", lines: [],
                                       refreshedAt: now)
        runtime.next = reading
        let cache = ProviderSnapshotCache(userDefaults: defaults, now: { now })
        let store = WidgetDataStore(registry: WidgetRegistry(providers: [runtime.provider], descriptors: []),
                                    providers: [runtime], cache: cache, defaults: defaults, now: { now })
        let id = runtime.provider.id
        await store.refresh(providerID: id)
        now.addTimeInterval(61)
        await store.refresh(providerID: id)
        #expect(runtime.calls == 1)

        store.refreshInterval = RefreshSetting.visibleInterval
        runtime.next = .error(provider: runtime.provider, message: "Unavailable")
        await store.refresh(providerID: id)
        await store.refresh(providerID: id)
        #expect(runtime.calls == 2)
        #expect(store.providerErrors[id] == "Unavailable")
        #expect(store.snapshots[id] == reading)

        now.addTimeInterval(61)
        var recovered = reading
        recovered.refreshedAt = now
        runtime.next = recovered
        await store.refresh(providerID: id)
        #expect(runtime.calls == 3)
        #expect(store.providerErrors[id] == nil)
        #expect(store.snapshots[id] == recovered)
    }

    @Test func providerReadingDistinguishesMissingAndExhaustedLimits() {
        let missing = AIUsageCenter.meter(for: .progress(label: "Session", used: 0, limit: 0, format: .percent), id: "session")
        #expect(missing?.fraction == nil)
        #expect(missing?.leftText == "—")
        let spent = AIUsageCenter.meter(for: .progress(label: "Session", used: 100, limit: 100, format: .percent), id: "session")
        #expect(spent?.fraction == 1)
        #expect(spent?.leftText == "0%")
    }

    @Test func estimatedCostAndMeasuredTokenCountKeepTheirUnits() {
        let row = MetricLine.values(label: "Today", values: [
            MetricValue(number: 1.25, kind: .dollars, estimated: true),
            MetricValue(number: 87, kind: .count, label: "tokens")
        ])
        let meter = AIUsageCenter.meter(for: row, id: "today")
        #expect(meter?.valueText == "≈$1.25 · 87 tokens")
    }
}

@MainActor
private final class TestProvider: ProviderRuntime {
    let provider = Provider(id: "example", displayName: "Example", icon: .providerMark("example"))
    let widgetDescriptors: [WidgetDescriptor] = []
    var next = ProviderSnapshot(providerID: "example", displayName: "Example", lines: [])
    var calls = 0

    func refresh() async -> ProviderSnapshot {
        calls += 1
        return next
    }

    func hasLocalCredentials() async -> Bool { false }
}
