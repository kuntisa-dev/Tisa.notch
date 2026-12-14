//
//  FanPacing.swift
//  TisaDynamicIsland
//
//  How often the fan loop reads the sensors, decided by what needs the readings. Reading
//  them is most of what the app costs while the notch is closed, so they are read only as
//  often as something needs them. Kept apart from the services so the rules can be
//  checked on their own.
//

import Foundation

enum FanPacing {
    /// Seconds between safety checks while the app holds fans at fixed speeds and nothing
    /// shows the readings. A fixed speed doesn't follow the temperature, so the thermal
    /// floor is the only reader then.
    static let fixedSpeedInterval: TimeInterval = 5

    /// Seconds between sensor reads, or nil to stop reading.
    ///
    /// - Parameters:
    ///   - tickInterval: The refresh interval chosen in Fan Studio's settings.
    ///   - isShown: The open notch, Settings or Fan Studio shows the readings.
    ///   - followsSensor: A fan follows a temperature curve.
    ///   - holdsFixedSpeed: A fan is held at a constant speed (Full Blast is one).
    ///   - safetyOverride: The thermal floor has the fans at maximum.
    ///   - seriousHeat: macOS reports a serious thermal state and the app acts on it.
    static func interval(
        tickInterval: TimeInterval,
        isShown: Bool,
        followsSensor: Bool,
        holdsFixedSpeed: Bool,
        safetyOverride: Bool,
        seriousHeat: Bool
    ) -> TimeInterval? {
        if isShown || followsSensor || safetyOverride || seriousHeat { return tickInterval }
        if holdsFixedSpeed { return max(tickInterval, fixedSpeedInterval) }
        // The fans are on Automatic: macOS cools the Mac itself.
        return nil
    }
}
