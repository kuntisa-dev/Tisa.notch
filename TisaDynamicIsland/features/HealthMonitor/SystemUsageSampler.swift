import Darwin
import Foundation
import IOKit

struct SystemUsageSample: Sendable {
    struct Memory: Sendable {
        let used: UInt64
        let total: UInt64
        let pressure: String?
        var fraction: Double { Double(used) / Double(total) }
    }

    struct GPU: Sendable {
        let fraction: Double
        let reportingDevices: Int
    }

    let cpu: Double?
    let memory: Memory?
    let gpu: GPU?
}

/// Each viewing session gets its own CPU baseline. All Mach and driver reads stay off the UI thread.
actor SystemUsageSampler {
    private var previousCPU: host_cpu_load_info_data_t?

    func sample() -> SystemUsageSample {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        return SystemUsageSample(cpu: cpuLoad(host), memory: memoryUsage(host), gpu: gpuLoad())
    }

    private func cpuLoad(_ host: host_t) -> Double? {
        var load = host_cpu_load_info_data_t()
        let words = MemoryLayout.size(ofValue: load) / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(words)
        let result = withUnsafeMutablePointer(to: &load) {
            $0.withMemoryRebound(to: integer_t.self, capacity: words) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { previousCPU = nil; return nil }
        defer { previousCPU = load }
        guard let prior = previousCPU else { return nil }
        // Mach order is user, system, idle, nice. Subtract each unsigned counter before widening.
        let (u, s, i, n) = load.cpu_ticks
        let (pu, ps, pi, pn) = prior.cpu_ticks
        let busy = UInt64(u &- pu) + UInt64(s &- ps) + UInt64(n &- pn)
        let total = busy + UInt64(i &- pi)
        return total > 0 ? Double(busy) / Double(total) : nil
    }

    private func memoryUsage(_ host: host_t) -> SystemUsageSample.Memory? {
        var vm = vm_statistics64_data_t()
        let words = MemoryLayout.size(ofValue: vm) / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(words)
        let result = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: words) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        var pageSize: vm_size_t = 0
        let total = ProcessInfo.processInfo.physicalMemory
        guard result == KERN_SUCCESS, host_page_size(host, &pageSize) == KERN_SUCCESS, total > 0 else { return nil }
        // Anonymous resident pages (less purgeable), wired pages, and the physical compressor footprint.
        let app = UInt64(vm.internal_page_count - min(vm.internal_page_count, vm.purgeable_count))
        let used = (app + UInt64(vm.wire_count) + UInt64(vm.compressor_page_count)) * UInt64(pageSize)
        var level: Int32 = 0
        var size = MemoryLayout.size(ofValue: level)
        var pressure: String?
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 {
            switch level {
            case 1: pressure = "Normal"
            case 2: pressure = "Warning"
            case 4: pressure = "Critical"
            default: break
            }
        }
        return .init(used: min(used, total), total: total, pressure: pressure)
    }

    private func gpuLoad() -> SystemUsageSample.GPU? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var readings: [Double] = []
        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            defer { IOObjectRelease(service) }
            guard let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] else { continue }
            let value = stats["Device Utilization %"] ?? stats["GPU Activity(%)"]
            if let percent = (value as? NSNumber)?.doubleValue, (0...100).contains(percent) {
                readings.append(percent / 100)
            }
        }
        guard let busiest = readings.max() else { return nil }
        return .init(fraction: busiest, reportingDevices: readings.count)
    }
}
