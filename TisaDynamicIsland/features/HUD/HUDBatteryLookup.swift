import Foundation

/// Opt-in, only on connection. System Information's Bluetooth report keys are
/// undocumented. Keep no device inventory and omit missing or ambiguous readings.
enum HUDBatteryLookup {
    static func read(_ name: String) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
                process.arguments = ["SPBluetoothDataType", "-json", "-timeout", "3"]
                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = FileHandle.nullDevice
                do {
                    try process.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    continuation.resume(returning: process.terminationStatus == 0 ? HUDBluetoothBattery.summary(data, named: name) : nil)
                } catch { continuation.resume(returning: nil) }
            }
        }
    }
}
