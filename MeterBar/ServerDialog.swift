import AppKit

@MainActor
final class ServerDialog: NSObject, NSTextFieldDelegate {
    private let field = ServerAddressField()
    private let testButton = NSButton(title: "Test", target: nil, action: nil)
    private let result = NSTextField(wrappingLabelWithString: "")
    private var request: Task<Void, Never>?

    static func configure(onSave: @escaping @MainActor () -> Void) {
        // Let the SwiftUI menu action return before entering the modal run loop.
        // Otherwise it can block the main queue that delivers the test result.
        RunLoop.main.perform(inModes: [.default]) {
            MainActor.assumeIsolated {
                let dialog = ServerDialog()
                guard let url = dialog.run() else { return }
                UserDefaults.standard.set(url.absoluteString, forKey: "StaticflareIPURL")
                onSave()
            }
        }
    }

    private func run() -> URL? {
        defer { request?.cancel() }
        let alert = NSAlert()
        alert.messageText = "Staticflare IP server"
        alert.informativeText = "Enter the URL of your Staticflare /info endpoint."

        field.placeholderString = "https://example.com/info"
        field.stringValue = IPAddressLookup.endpoint?.absoluteString ?? ""
        field.setAccessibilityLabel("Server URL")
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.delegate = self
        field.widthAnchor.constraint(equalToConstant: 300).isActive = true
        let paste = NSButton(title: "Paste", target: field, action: #selector(ServerAddressField.pasteAddress))
        let addressRow = NSStackView(views: [field, paste])

        testButton.target = self
        testButton.action = #selector(testServer)
        result.font = .systemFont(ofSize: 12)
        result.isSelectable = true
        result.maximumNumberOfLines = 2
        result.widthAnchor.constraint(equalToConstant: 300).isActive = true
        result.heightAnchor.constraint(equalToConstant: 32).isActive = true
        resetTest()
        let testRow = NSStackView(views: [result, testButton])
        let rows = NSStackView(views: [addressRow, testRow])
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 8
        testButton.widthAnchor.constraint(equalTo: paste.widthAnchor).isActive = true
        rows.setFrameSize(rows.fittingSize)

        alert.accessoryView = rows
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        while alert.runModal() == .alertFirstButtonReturn {
            if let url = IPAddressLookup.serverURL(field.stringValue) { return url }
            show("Enter a full HTTP or HTTPS URL without a username or password.", color: .systemRed)
        }
        return nil
    }

    func controlTextDidChange(_ notification: Notification) {
        resetTest()
    }

    private func resetTest() {
        request?.cancel()
        request = nil
        testButton.isEnabled = true
        show("Check the returned IP before saving.", color: .secondaryLabelColor)
    }

    private func show(_ message: String, color: NSColor) {
        result.stringValue = message
        result.textColor = color
    }

    @objc private func testServer() {
        guard let url = IPAddressLookup.serverURL(field.currentEditor()?.string ?? field.stringValue) else {
            show("Enter a full HTTP or HTTPS URL without a username or password.", color: .systemRed)
            return
        }
        testButton.isEnabled = false
        show("Testing…", color: .secondaryLabelColor)
        request = Task { [weak self] in
            let message: String
            let color: NSColor
            do {
                let address = try await IPAddressLookup.remoteAddress(from: url)
                message = "Remote IP  \(address)"
                color = .labelColor
            } catch URLError.appTransportSecurityRequiresSecureConnection {
                message = "macOS blocked plain HTTP for this host. Try HTTPS."
                color = .systemRed
            } catch {
                message = error.localizedDescription
                color = .systemRed
            }
            guard !Task.isCancelled else { return }
            self?.show(message, color: color)
            self?.testButton.isEnabled = true
        }
    }
}
