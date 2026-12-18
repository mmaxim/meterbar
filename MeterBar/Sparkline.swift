import SwiftUI

struct Sparkline: View {
    let samples: [Double?]
    let ceiling: Double
    let color: Color

    var body: some View {
        Canvas { context, size in
            let step = (size.width - 6) / CGFloat(Monitor.capacity - 1)
            let baseline = size.height - 3
            var line = Path()
            var area = Path()
            var end: CGPoint?

            for (index, sample) in samples.enumerated() {
                guard let sample else {
                    end = nil
                    continue
                }
                let x = size.width - 3 - CGFloat(samples.count - index - 1) * step
                let y = baseline - (baseline - 3) * min(max(sample / ceiling, 0), 1)
                let point = CGPoint(x: x, y: y)
                if let previous = end {
                    line.addLine(to: point)
                    area.move(to: CGPoint(x: previous.x, y: baseline))
                    area.addLine(to: previous)
                    area.addLine(to: point)
                    area.addLine(to: CGPoint(x: x, y: baseline))
                    area.closeSubpath()
                } else {
                    line.move(to: point)
                }
                end = point
            }
            context.fill(area, with: .linearGradient(
                Gradient(colors: [color.opacity(0.28), color.opacity(0.03)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: baseline)
            ))
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            if let end {
                context.fill(Path(ellipseIn: CGRect(x: end.x - 2.5, y: end.y - 2.5, width: 5, height: 5)),
                             with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}
