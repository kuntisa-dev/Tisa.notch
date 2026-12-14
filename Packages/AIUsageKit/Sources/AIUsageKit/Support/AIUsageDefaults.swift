import Foundation

/// Settings keys and stored schemas from builds before the engine's keys were renamed to `aiusage.`.
let legacyKeyPrefix = "openusage."

extension UserDefaults {
    /// The engine keeps its settings in its own suite, apart from Tisa Dynamic Island's settings,
    /// because several keys ("appearance", "density", "logLevel"…) are generic enough to collide.
    static let aiUsageSuiteName = "com.kuntisa.tisadynamicisland.aiusage"

    nonisolated(unsafe) static let aiUsage: UserDefaults = {
        let defaults = UserDefaults(suiteName: aiUsageSuiteName) ?? .standard
        migrateLegacyKeys(in: defaults)
        return defaults
    }()

    /// Moves settings saved under the old key prefix to `aiusage.` once, before any store reads them.
    /// A key that already exists under the new name is left alone.
    static func migrateLegacyKeys(in defaults: UserDefaults) {
        for (key, value) in defaults.dictionaryRepresentation() where key.hasPrefix(legacyKeyPrefix) {
            let newKey = "aiusage." + key.dropFirst(legacyKeyPrefix.count)
            if defaults.object(forKey: newKey) == nil {
                defaults.set(value, forKey: newKey)
            }
            defaults.removeObject(forKey: key)
        }
    }
}
