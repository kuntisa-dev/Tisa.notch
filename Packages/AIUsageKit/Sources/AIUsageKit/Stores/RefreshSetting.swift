import Foundation

/// The refresh loop and cache use the shorter interval while an AI Usage view is visible.
enum RefreshSetting {
    static let visibleInterval: TimeInterval = 60
    static let defaultMinutes = 5
    static let interval = TimeInterval(defaultMinutes * 60)
}
