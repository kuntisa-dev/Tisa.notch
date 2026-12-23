//
//  DecorationScene.swift
//  TisaDynamicIsland
//
//  What the seasonal decorations share across every notch while the app runs: the gifts under
//  the tree and the candy by the pumpkin, when the last visit and flight came, and whether
//  things may move at all. Each notch window runs its own visit, flight and farewell, so one
//  display's notch never moves another's visitor.
//

import AppKit
import Combine
import Defaults
import SwiftUI

extension DecorationMode: Defaults.Serializable {}

/// Keep the menu, Settings and every overlay subscribed to the same switches.
@propertyWrapper
struct DecorationModes: DynamicProperty {
    @Default(.christmasMode) private var christmas
    @Default(.halloweenMode) private var halloween
    @Default(.khmerNewYearMode) private var khmerNewYear
    @Default(.avengersMode) private var avengers

    @Default(.starterDecoration) private var starter

    var wrappedValue: SeasonModes {
        if !ProAccess.shared.isPro { return DecorationPreview.shared.modes(selection: starter) }
        return SeasonModes(christmas: christmas, halloween: halloween, khmerNewYear: khmerNewYear, avengers: avengers)
    }
}

extension SeasonModes {
    func store() {
        guard ProAccess.shared.isPro else { return }
        Defaults[.christmasMode] = christmas
        Defaults[.halloweenMode] = halloween
        Defaults[.khmerNewYearMode] = khmerNewYear
        Defaults[.avengersMode] = avengers
    }
}

@MainActor
final class DecorationScene: ObservableObject {
    static let shared = DecorationScene()

    /// Gifts (Christmas) and candy (Halloween), counted apart. Reset on relaunch.
    @Published private(set) var treats: [Season: TreatPile] = [:]
    /// False with Reduce Motion or Low Power Mode: everything draws still, anything moving
    /// leaves, and nothing new starts. Updates the moment either setting changes.
    @Published private(set) var motionAllowed = DecorationScene.currentMotionAllowed
    /// A header portrait calling its hero down to use its power. Every open notch's rim
    /// answers, as if that power's button there had been clicked.
    let heroCalls = PassthroughSubject<RimPower, Never>()
    private var heroTurn = 0

    private var lastVisit: Date?
    private var lastFlight: Date?
    private var observers: [AnyCancellable] = []

    private init() {
        observers = [
            NSWorkspace.shared.notificationCenter
                .publisher(for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification)
                .sink { _ in Task { @MainActor in DecorationScene.shared.refreshMotion() } },
            // Posted on a background queue.
            NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
                .receive(on: DispatchQueue.main)
                .sink { _ in Task { @MainActor in DecorationScene.shared.refreshMotion() } },
        ]
    }

    private static var currentMotionAllowed: Bool {
        !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    private func refreshMotion() {
        let allowed = Self.currentMotionAllowed
        if allowed != motionAllowed { motionAllowed = allowed }
    }

    /// Whether a visitor may come now; if so, the two-minute wait starts. Called when it's
    /// about to appear, so a glance at the notch that closes first doesn't use up a visit.
    /// Clicking the tree or the pumpkin skips the wait.
    func claimVisit(ignoringCooldown: Bool = false) -> Bool {
        let now = Date()
        guard motionAllowed,
              ignoringCooldown || DecorationTiming.isDue(last: lastVisit, now: now, cooldown: DecorationTiming.visitCooldown)
        else { return false }
        lastVisit = now
        return true
    }

    /// The hero whose turn it is to come out alone, in the picker's order, carried across opens.
    func nextHero() -> RimPower {
        defer { heroTurn += 1 }
        return RimPower.allCases[heroTurn % RimPower.allCases.count]
    }

    /// Whether the sleigh or the witch may fly now; if so, the five-minute wait starts.
    func claimFlight() -> Bool {
        let now = Date()
        guard motionAllowed, DecorationTiming.isDue(last: lastFlight, now: now, cooldown: DecorationTiming.flightCooldown)
        else { return false }
        lastFlight = now
        return true
    }

    func treats(for season: Season) -> TreatPile {
        treats[season] ?? TreatPile()
    }

    func addTreat(for season: Season) {
        var pile = treats(for: season)
        pile.add(at: Date())
        treats[season] = pile
    }
}

/// SwiftUI schedules active decorations together on the window's animation clock.
extension TimelineSchedule where Self == AnimationTimelineSchedule {
    // Slowly drifting particles and light changes need fewer redraws than a moving
    // character. Keep visits, departures, flights and interactive animations native.
    static func decorationBeat(paused: Bool = false, ambient: Bool = false) -> Self {
        .animation(minimumInterval: ambient ? 1.0 / 30 : nil, paused: paused)
    }
}
