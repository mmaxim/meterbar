import Foundation

struct CPUTicks: Sendable {
    let user: UInt32
    let system: UInt32
    let idle: UInt32
    let nice: UInt32

    /// Mach counters wrap independently. Widen before adding deltas across states.
    func utilization(since last: Self) -> Double? {
        let busy = UInt64(user &- last.user) + UInt64(system &- last.system)
            + UInt64(nice &- last.nice)
        let total = busy + UInt64(idle &- last.idle)
        guard total > 0 else { return nil }
        return Double(busy) / Double(total)
    }
}

struct MemoryUsage: Sendable {
    let used: UInt64
    let total: UInt64
    var fraction: Double { Double(used) / Double(total) }

    init?(anonymous: UInt64, purgeable: UInt64, wired: UInt64, compressed: UInt64,
          pageSize: UInt64, total: UInt64) {
        guard total > 0, pageSize > 0 else { return nil }
        let appPages = anonymous - min(anonymous, purgeable)
        self.used = min((appPages + wired + compressed) * pageSize, total)
        self.total = total
    }
}

struct DiskSpace: Sendable {
    let available: Int
    let total: Int
    var availableFraction: Double { Double(available) / Double(total) }
    var usedFraction: Double { 1 - availableFraction }
    var availablePercent: Int { Int((availableFraction * 100).rounded()) }
    var usedPercent: Int { 100 - availablePercent }

    init?(available: Int, total: Int) {
        guard total > 0, (0...total).contains(available) else { return nil }
        self.available = available
        self.total = total
    }
}

struct InterfaceBytes: Sendable {
    let received: UInt64
    let sent: UInt64
}

typealias NetworkCounters = [UInt16: InterfaceBytes]

struct TransferRate: Sendable {
    let download: Double
    let upload: Double

    init?(previous: NetworkCounters, current: NetworkCounters, seconds: Double) {
        guard seconds > 0, seconds.isFinite else { return nil }
        var inbound = 0.0
        var outbound = 0.0
        for (index, now) in current {
            // Each interface needs its own baseline when it connects or resets.
            guard let last = previous[index] else { continue }
            if now.received >= last.received { inbound += Double(now.received - last.received) }
            if now.sent >= last.sent { outbound += Double(now.sent - last.sent) }
        }
        download = inbound / seconds
        upload = outbound / seconds
    }
}

struct Reading: Sendable {
    var cpu: Double?
    var memory: MemoryUsage?
    var network: TransferRate?
    var disk: DiskSpace?
}
