import AppKit

enum DisplayMode: String, CaseIterable {
    case all = "All readings"
    case system = "CPU and memory"
    case network = "Network"
    case disk = "Free disk space"
    case icon = "Icon only"
}

/// Template images let macOS choose the foreground color for the current menu bar.
@MainActor
enum StatusImage {
    static func make(for reading: Reading, mode: DisplayMode) -> NSImage {
        if mode == .icon, let icon = NSImage(systemSymbolName: "chart.bar.fill", accessibilityDescription: "MeterBar") {
            return icon
        }

        let diskWidth: CGFloat = 54
        let width: CGFloat = switch mode {
        case .all: 144 + diskWidth
        case .system: 56
        case .network: 70
        case .disk, .icon: diskWidth
        }
        let image = NSImage(size: NSSize(width: width, height: 22), flipped: true) { _ in
            func draw(_ text: String, x: CGFloat, row: Int, width: CGFloat,
                      label: Bool = false, align: NSTextAlignment = .right) {
                let font = label
                    ? NSFont.systemFont(ofSize: 9, weight: .bold)
                    : NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
                let style = NSMutableParagraphStyle()
                style.alignment = align
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: font, .foregroundColor: NSColor.black, .paragraphStyle: style
                ]
                let height = (text as NSString).size(withAttributes: attributes).height
                let y = CGFloat(row * 11) + (11 - height) / 2
                (text as NSString).draw(in: NSRect(x: x, y: y, width: width, height: height), withAttributes: attributes)
            }

            if mode == .all || mode == .system {
                draw("CPU", x: 0, row: 0, width: 24, label: true, align: .left)
                draw("MEM", x: 0, row: 1, width: 24, label: true, align: .left)
                draw(Format.percent(reading.cpu), x: 24, row: 0, width: 32)
                draw(Format.percent(reading.memory?.fraction), x: 24, row: 1, width: 32)
            }
            if mode == .all {
                NSColor.black.withAlphaComponent(0.3).setFill()
                for x in [60.5, 139.5] {
                    NSRect(x: x, y: 3, width: 1, height: 16).fill()
                }
            }
            if mode == .all || mode == .network {
                let x: CGFloat = mode == .all ? 65 : 0
                draw("↓", x: x, row: 0, width: 11, align: .left)
                draw("↑", x: x, row: 1, width: 11, align: .left)
                draw(Format.rate(reading.network?.download), x: x + 11, row: 0, width: 59)
                draw(Format.rate(reading.network?.upload), x: x + 11, row: 1, width: 59)
            }
            if mode == .all || mode == .disk || mode == .icon {
                let x: CGFloat = mode == .all ? 144 : 0
                let free = reading.disk.map { "\($0.availablePercent)% FREE" } ?? "FREE"
                draw(free, x: x, row: 0, width: diskWidth, label: true, align: .center)
                draw(Format.disk(reading.disk?.available, compact: true), x: x, row: 1, width: diskWidth, align: .center)
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
