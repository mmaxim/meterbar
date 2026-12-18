import SwiftUI

struct Dashboard: View {
    @Bindable var monitor: Monitor
    private var reading: Reading { monitor.latest }

    var body: some View {
        VStack(spacing: 16) {
            header
            HStack(spacing: 12) {
                gauge("CPU", symbol: "cpu", color: .blue,
                      value: Format.percent(reading.cpu),
                      detail: "\(ProcessInfo.processInfo.processorCount) logical cores",
                      samples: monitor.history.map(\.cpu))
                gauge("Memory", symbol: "memorychip", color: .purple,
                      value: Format.percent(reading.memory?.fraction),
                      detail: reading.memory.map { "\(Format.memory($0.used)) of \(Format.memory($0.total))" } ?? "Unavailable",
                      samples: monitor.history.map { $0.memory?.fraction })
            }

            VStack(spacing: 10) {
                traffic("Download", symbol: "arrow.down", color: .teal, key: \.download)
                traffic("Upload", symbol: "arrow.up", color: .orange, key: \.upload)
            }
            Divider()
            storage
            Divider()
            footer
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(width: 348)
        .monospacedDigit()
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.blue)
            Text("MeterBar").font(.system(size: 16, weight: .semibold))
            Spacer()
            Text("Last 60s").font(.callout).foregroundStyle(.secondary)
            Menu {
                Picker("Show in menu bar", selection: $monitor.mode) {
                    ForEach(DisplayMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: "slider.horizontal.3")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Choose menu bar readings")
            .accessibilityLabel("Choose menu bar readings")
        }
    }

    private func gauge(_ title: String, symbol: String, color: Color,
                       value: String, detail: String, samples: [Double?]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).foregroundStyle(color)
            }
            .font(.system(size: 13, weight: .medium))
            Text(value).font(.system(size: 26, weight: .semibold, design: .rounded))
            Text(detail).font(.caption).foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.85)
            Sparkline(samples: samples, ceiling: 1, color: color)
                .frame(height: 36)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func traffic(_ title: String, symbol: String, color: Color,
                         key: KeyPath<TransferRate, Double>) -> some View {
        let samples = monitor.history.map { $0.network?[keyPath: key] }
        let peak = max(1_000, samples.compactMap { $0 }.max() ?? 0)
        return HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 24, height: 24)
                .background(color.opacity(0.13), in: Circle())
            Text(title).frame(width: 70, alignment: .leading)
            Sparkline(samples: samples, ceiling: peak, color: color)
                .frame(height: 24)
            Text(Format.rate(reading.network?[keyPath: key]))
                .fontWeight(.medium)
                .frame(width: 90, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private var storage: some View {
        VStack(spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "internaldrive").foregroundStyle(.secondary)
                Text("Startup disk")
                Spacer()
                if let disk = reading.disk {
                    Text("\(Format.disk(disk.available)) free").fontWeight(.semibold)
                } else {
                    Text("Unavailable").foregroundStyle(.secondary)
                }
            }
            if let disk = reading.disk {
                GeometryReader { geometry in
                    Capsule().fill(.primary.opacity(0.1))
                        .overlay(alignment: .leading) {
                            Capsule().fill(.blue)
                                .frame(width: geometry.size.width * disk.usedFraction)
                        }
                }
                .frame(height: 6)
                HStack {
                    Text("\(Format.percent(disk.usedFraction)) used")
                    Spacer()
                    Text("\(Format.disk(disk.total)) total")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        HStack {
            Button {
                if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") {
                    NSWorkspace.shared.open(app)
                }
            } label: {
                Label("Activity Monitor", systemImage: "arrow.up.forward.app")
            }
            Spacer()
            Button("Quit MeterBar") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.link)
        .font(.callout)
    }
}
