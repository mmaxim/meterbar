import Foundation
import Testing

struct MetricsTests {
    @Test func cpuUsesBusyShareOfAllTickDeltas() {
        let before = CPUTicks(user: 80, system: 120, idle: 50, nice: 0)
        let after = CPUTicks(user: 95, system: 129, idle: 125, nice: 1)
        #expect(after.utilization(since: before) == 0.25)
        #expect(before.utilization(since: before) == nil)
    }

    @Test func cpuTickCountersWrapIndividually() {
        let before = CPUTicks(user: UInt32.max - 1, system: 20, idle: 400, nice: 8)
        let after = CPUTicks(user: 1, system: 21, idle: 404, nice: 8)
        #expect(after.utilization(since: before) == 0.5)
    }

    @Test func memoryExcludesPurgeablePagesAndAddsCompressedStorage() throws {
        let usage = try #require(MemoryUsage(anonymous: 40, purgeable: 10, wired: 10,
                                           compressed: 10, pageSize: 16_384, total: 1_638_400))
        #expect(usage.fraction == 0.5)
        #expect(usage.used == 819_200)
    }

    @Test func memoryIsBoundedWhenCountersDisagree() {
        let low = MemoryUsage(anonymous: 1, purgeable: 2, wired: 3, compressed: 0, pageSize: 4096, total: 40960)
        #expect(low?.fraction == 0.3)
        let high = MemoryUsage(anonymous: 9, purgeable: 0, wired: 3, compressed: 0, pageSize: 4096, total: 40960)
        #expect(high?.fraction == 1)
    }

    @Test func trafficUsesElapsedTimeAndBothDirectionsOnMultipleInterfaces() throws {
        let start: NetworkCounters = [1: .init(received: 8_500_000_000, sent: 10), 2: .init(received: 50, sent: 80)]
        let end: NetworkCounters = [1: .init(received: 8_500_000_500, sent: 12), 2: .init(received: 150, sent: 108)]
        let rate = try #require(TransferRate(previous: start, current: end, seconds: 1.5))
        #expect(rate.download == 400)
        #expect(rate.upload == 20)
    }

    @Test func trafficIgnoresResetDisconnectedAndNewInterfaces() throws {
        let start: NetworkCounters = [1: .init(received: 100, sent: 80), 2: .init(received: 1500, sent: 700)]
        let end: NetworkCounters = [1: .init(received: 2, sent: 90), 3: .init(received: 2200, sent: 500)]
        let rate = try #require(TransferRate(previous: start, current: end, seconds: 2))
        #expect(rate.download == 0)
        #expect(rate.upload == 5)
        #expect(TransferRate(previous: start, current: end, seconds: 0) == nil)
    }

    @Test func startupDiskReportsAvailableBytesAndUsedFraction() {
        #expect(DiskSpace(available: 250, total: 1000)?.usedFraction == 0.75)
        #expect(DiskSpace(available: 1000, total: 500) == nil)
        #expect(DiskSpace(available: -1, total: 1000) == nil)
        #expect(DiskSpace(available: 0, total: 0) == nil)
    }

    @Test func diskShowsAvailableSpaceAndComplementaryPercentages() throws {
        let disk = try #require(DiskSpace(available: 580_000_000_000, total: 2_000_000_000_000))
        #expect(Format.freeSpace(disk) == "580 GB (29% free)")
        #expect(disk.usedPercent == 71)
        #expect(Reading(disk: disk).summary.contains("29% free"))
        let halfStep = try #require(DiskSpace(available: 1, total: 8))
        #expect(halfStep.availablePercent + halfStep.usedPercent == 100)
        #expect(DiskSpace(available: 0, total: 100)?.availablePercent == 0)
        #expect(DiskSpace(available: 100, total: 100)?.availablePercent == 100)
    }

    @Test func formatsRatesCapacityAndMissingReadings() {
        #expect(Format.rate(0) == "0 B/s")
        #expect(Format.rate(999.8) == "1 KB/s")
        #expect(Format.rate(39_200_000) == "39 MB/s")
        #expect(Format.rate(nil) == "—")
        #expect(Format.disk(1_000_000_000_000) == "1 TB")
        #expect(Format.memory(16 * 1_073_741_824) == "16 GB")
        #expect(Format.percent(0.999) == "100%")
        #expect(Format.percent(nil) == "—")
    }

    @Test func liveSamplerEstablishesAnIntervalBeforeShowingRates() async throws {
        let sampler = SystemSampler()
        let first = await sampler.sample()
        #expect(first.cpu == nil)
        #expect(first.network == nil)
        #expect(first.disk != nil)
        #expect(first.memory?.total == ProcessInfo.processInfo.physicalMemory)

        try await Task.sleep(for: .milliseconds(300))
        let second = await sampler.sample()
        let cpu = try #require(second.cpu)
        #expect((0...1).contains(cpu))
        let rate = try #require(second.network)
        #expect(rate.upload >= 0 && rate.download >= 0)
    }
}
