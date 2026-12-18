import AppKit
import SwiftUI

@MainActor @Observable
final class Monitor {
    static let capacity = 60
    private(set) var history: [Reading] = []
    var latest: Reading { history.last ?? Reading() }

    var mode: DisplayMode = DisplayMode(rawValue: UserDefaults.standard.string(forKey: "displayMode") ?? "") ?? .all {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "displayMode")
            onChange?()
        }
    }

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private var lookup: Task<Void, Never>?
    private(set) var localIP: String?
    private(set) var remoteIP: String?
    private(set) var checkingIP = false

    func refreshAddresses() {
        clearAddresses()
        localIP = IPAddressLookup.localAddress()
        guard let endpoint = IPAddressLookup.endpoint else { return }
        checkingIP = true
        lookup = Task {
            let result = try? await IPAddressLookup.remoteAddress(from: endpoint)
            guard !Task.isCancelled else { return }
            remoteIP = result
            checkingIP = false
        }
    }

    func clearAddresses() {
        lookup?.cancel()
        lookup = nil
        checkingIP = false
        localIP = nil
        remoteIP = nil
    }

    func record(_ reading: Reading) {
        if history.count == Self.capacity { history.removeFirst() }
        history.append(reading)
        onChange?()
    }

    func clearHistory() {
        history.removeAll(keepingCapacity: true)
    }
}

@main @MainActor
final class MeterBar: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let monitor = Monitor()
    private let sampler = SystemSampler()
    private let popover = NSPopover()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var updates: Task<Void, Never>?

    static func main() {
        let app = NSApplication.shared
        let delegate = MeterBar()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        status.button?.target = self
        status.button?.action = #selector(togglePopover)
        popover.behavior = .transient
        popover.delegate = self
        popover.contentViewController = NSHostingController(rootView: Dashboard(monitor: monitor))
        monitor.onChange = { [weak self] in self?.refreshStatus() }
        refreshStatus()

        updates = Task { [sampler, monitor] in
            var last = ContinuousClock.now
            while !Task.isCancelled {
                let reading = await sampler.sample()
                let now = ContinuousClock.now
                if now - last >= .seconds(5) { monitor.clearHistory() }
                last = now
                monitor.record(reading)
                try? await Task.sleep(for: .seconds(1), tolerance: .milliseconds(80))
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        updates?.cancel()
    }

    func popoverWillShow(_ notification: Notification) {
        monitor.refreshAddresses()
    }

    func popoverDidClose(_ notification: Notification) {
        monitor.clearAddresses()
    }

    private func refreshStatus() {
        guard let button = status.button else { return }
        let reading = monitor.latest
        button.image = StatusImage.make(for: reading, mode: monitor.mode)
        let summary = reading.summary
        button.toolTip = summary
        button.setAccessibilityLabel("MeterBar")
        button.setAccessibilityValue(summary)
    }

    @objc private func togglePopover() {
        guard let button = status.button, let view = popover.contentViewController?.view else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            // AppKit positions the popover before the hosting view finishes its first layout.
            // Measure it now so growing from the default size can't push the header offscreen.
            popover.contentSize = view.fittingSize
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            view.window?.makeKey()
        }
    }
}
