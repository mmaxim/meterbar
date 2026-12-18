import Darwin
import Foundation

/// Keep system calls and the previous interval's counters off the main actor.
actor SystemSampler {
    private let host = mach_host_self()

    deinit { mach_port_deallocate(mach_task_self_, host) }

    private var previousCPU: CPUTicks?
    private var previousNetwork: NetworkCounters?
    private var previousTime: ContinuousClock.Instant?
    private var disk: DiskSpace?
    private var nextDiskCheck = ContinuousClock.now

    func sample() -> Reading {
        let now = ContinuousClock.now
        let ticks = cpu()
        let counters = Self.network()
        var result = Reading()
        if let previousTime {
            let elapsed = previousTime.duration(to: now)
            // Re-establish both baselines after sleep or a long sampling gap.
            if elapsed > .zero && elapsed < .seconds(5) {
                if let previousCPU {
                    result.cpu = ticks?.utilization(since: previousCPU)
                }
                if let previousNetwork, let counters {
                    let parts = elapsed.components
                    let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
                    result.network = TransferRate(previous: previousNetwork, current: counters, seconds: seconds)
                }
            }
        }
        previousTime = now
        previousCPU = ticks
        previousNetwork = counters
        if now >= nextDiskCheck {
            disk = Self.diskSpace()
            nextDiskCheck = now.advanced(by: .seconds(15))
        }
        result.disk = disk
        result.memory = memory()
        return result
    }

    private func cpu() -> CPUTicks? {
        var info = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { buffer in
                host_statistics(host, HOST_CPU_LOAD_INFO, buffer, &count)
            }
        }
        guard status == KERN_SUCCESS else { return nil }
        let ticks = info.cpu_ticks
        return CPUTicks(user: ticks.0, system: ticks.1, idle: ticks.2, nice: ticks.3)
    }

    private func memory() -> MemoryUsage? {
        var info = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { buffer in
                host_statistics64(host, HOST_VM_INFO64, buffer, &count)
            }
        }
        guard status == KERN_SUCCESS else { return nil }
        return MemoryUsage(
            anonymous: UInt64(info.internal_page_count), purgeable: UInt64(info.purgeable_count),
            wired: UInt64(info.wire_count), compressed: UInt64(info.compressor_page_count),
            pageSize: UInt64(getpagesize()), total: ProcessInfo.processInfo.physicalMemory
        )
    }

    private static func diskSpace() -> DiskSpace? {
        let root = URL(fileURLWithPath: "/", isDirectory: true)
        guard let values = try? root.resourceValues(forKeys: [.volumeAvailableCapacityKey, .volumeTotalCapacityKey]),
              let available = values.volumeAvailableCapacity, let total = values.volumeTotalCapacity
        else { return nil }
        return DiskSpace(available: available, total: total)
    }

    /// NET_RT_IFLIST2 exposes 64-bit counters even on very busy interfaces.
    private static func network() -> NetworkCounters? {
        var mib = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        let count = u_int(mib.count)
        var length = 0
        guard sysctl(&mib, count, nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var data = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, count, &data, &length, nil, 0) == 0 else { return nil }

        return data.withUnsafeBytes { bytes in
            var counters: NetworkCounters = [:]
            var offset = 0
            // All routing messages start with a UInt16 length, version and type.
            while offset + 4 <= length {
                let size = Int(bytes.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                guard size >= 4, offset + size <= length else { return nil }
                defer { offset += size }
                guard bytes[offset + 3] == RTM_IFINFO2, size >= MemoryLayout<if_msghdr2>.size else { continue }
                let header = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                guard header.ifm_flags & IFF_UP != 0, header.ifm_data.ifi_type == IFT_ETHER else { continue }
                // Count Wi-Fi and wired en* devices once, excluding bridges, VPNs and peer-to-peer links.
                var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                guard if_indextoname(UInt32(header.ifm_index), &name) != nil,
                      strncmp(&name, "en", 2) == 0 else { continue }
                counters[header.ifm_index] = InterfaceBytes(
                    received: header.ifm_data.ifi_ibytes, sent: header.ifm_data.ifi_obytes
                )
            }
            return counters
        }
    }
}
