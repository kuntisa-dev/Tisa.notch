import AppKit
import Combine
import Defaults
import SwiftUI

@MainActor final class HUDEvents: ObservableObject {
    static let shared = HUDEvents()
    enum Notice {
        case caps(Bool), charging, headphones(AudioOutput)
    }
    @Published private(set) var notice: Notice?
    @Published private(set) var batterySummary: String?
    private var lookup: Task<Void, Never>?
    private var tokens: [Any] = []
    private var subscriptions = Set<AnyCancellable>()
    private var lastCaps = NSEvent.modifierFlags.contains(.capsLock)
    private var outputs: Set<UInt32>?

    func start() {
        guard subscriptions.isEmpty else { return }
        let flags: (NSEvent) -> Void = { [weak self] event in
            guard let self else { return }
            let on = event.modifierFlags.contains(.capsLock)
            guard on != lastCaps else { return }
            lastCaps = on
            if Defaults[.hudCaps] { show(.caps(on)) }
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { event in
            flags(event)
            return event
        }) { tokens.append(local) }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: flags) {
            tokens.append(global)
        }
        BatteryStatusViewModel.shared.$isPluggedIn.removeDuplicates().dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] plugged in
                if plugged && Defaults[.hudCharger] { self?.show(.charging) }
            }.store(in: &subscriptions)
        AudioOutputs.shared.$all.sink { [weak self] devices in
            guard let self else { return }
            let items = devices.filter { $0.bluetooth && $0.kind != .homePod }
            let ids = items.map(\.id)
            defer { outputs = Set(ids) }
            if let id = HUDEventRules.newlyConnected(previous: outputs, current: ids),
               let item = items.first(where: { $0.id == id }), Defaults[.hudHeadphones] {
                show(.headphones(item))
            }
        }.store(in: &subscriptions)
    }

    private func show(_ item: Notice) {
        lookup?.cancel()
        batterySummary = nil
        notice = item
        if case .headphones(let device) = item, Defaults[.hudHeadphoneBattery] {
            lookup = Task { [weak self] in
                guard let summary = await HUDBatteryLookup.read(device.name), !Task.isCancelled,
                      Defaults[.hudHeadphoneBattery], Defaults[.hudHeadphones],
                      AudioOutputs.shared.all.contains(where: { $0.id == device.id }),
                      TisaViewCoordinator.shared.sneakPeek.type == .notice else { return }
                self?.batterySummary = summary
                TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .notice, explicit: true)
            }
        }
        TisaViewCoordinator.shared.toggleSneakPeek(status: true, type: .notice, explicit: true)
    }
}

struct HUDEventRow: View {
    @ObservedObject private var events = HUDEvents.shared
    @ObservedObject private var battery = BatteryStatusViewModel.shared

    var body: some View {
        HStack(spacing: 7) {
            switch events.notice {
            case .caps(let on):
                Image(systemName: on ? "capslock.fill" : "capslock").foregroundStyle(on ? Color.green : .secondary)
                Text(on ? "Caps Lock on" : "Caps Lock off")
            case .charging:
                Image(systemName: "battery.100.bolt").foregroundStyle(.green)
                let percent = Int(battery.levelBattery)
                Text("\(percent)% · \(HUDEventRules.charge(minutes: battery.timeToFullCharge, percent: percent))")
            case .headphones(let device):
                Image(systemName: device.kind.symbol).foregroundStyle(Color.effectiveAccent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(device.name)
                    if let summary = events.batterySummary {
                        Text(summary).font(.notchNumber(10, weight: .medium))
                    }
                }
            case nil: EmptyView()
            }
        }
        .font(.notch(.caption).weight(.semibold))
        .lineLimit(1).minimumScaleFactor(0.75)
        .foregroundStyle(NotchInk.primary)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .modifier(HUDSurface(capsule: true))
        .accessibilityElement(children: .combine)
    }
}
