import Foundation

enum Format {
    static func percent(_ fraction: Double?) -> String {
        guard let fraction else { return "—" }
        return "\(Int((fraction * 100).rounded()))%"
    }

    static func memory(_ bytes: UInt64) -> String {
        // RAM is sold in powers of two. Use the same units as Activity Monitor.
        number(Double(bytes) / 1_073_741_824, digits: 1) + " GB"
    }

    static func disk(_ bytes: Int?, compact: Bool = false) -> String {
        guard let bytes else { return "—" }
        return scaled(Double(bytes), compact: compact)
    }

    static func freeSpace(_ space: DiskSpace) -> String {
        "\(disk(space.available)) (\(space.availablePercent)% free)"
    }

    static func rate(_ bytesPerSecond: Double?) -> String {
        guard let bytesPerSecond else { return "—" }
        return scaled(bytesPerSecond, compact: true) + "/s"
    }

    private static func scaled(_ bytes: Double, compact: Bool) -> String {
        let units = ["B", "KB", "MB", "GB", "TB", "PB", "EB"]
        var value = bytes
        var index = 0
        while value >= 999.5 && index < units.count - 1 {
            value /= 1_000
            index += 1
        }
        let digits = index == 0 || (compact && value >= 10) ? 0 : 1
        return number(value, digits: digits) + " " + units[index]
    }

    private static func number(_ value: Double, digits: Int) -> String {
        value.formatted(.number.grouping(.never).precision(.fractionLength(0...digits)))
    }
}

extension Reading {
    var summary: String {
        [
            "CPU \(Format.percent(cpu))",
            "Memory \(Format.percent(memory?.fraction))",
            "Download \(Format.rate(network?.download))",
            "Upload \(Format.rate(network?.upload))",
            "Disk \(disk.map(Format.freeSpace) ?? "—")"
        ].joined(separator: "  ·  ")
    }
}
