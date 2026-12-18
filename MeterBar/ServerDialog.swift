import AppKit

@MainActor
enum ServerDialog {
    static func configure(onSave: () -> Void) {
        let alert = NSAlert()
        alert.messageText = "Staticflare IP server"
        alert.informativeText = "Enter the URL of your Staticflare /info endpoint."

        let field = ServerAddressField()
        field.placeholderString = "https://example.com/info"
        field.stringValue = IPAddressLookup.endpoint?.absoluteString ?? ""
        field.setAccessibilityLabel("Server URL")
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.widthAnchor.constraint(equalToConstant: 300).isActive = true
        let paste = NSButton(title: "Paste", target: field, action: #selector(ServerAddressField.pasteAddress))
        let row = NSStackView(views: [field, paste])
        row.alignment = .centerY
        row.spacing = 8
        row.setFrameSize(row.fittingSize)

        alert.accessoryView = row
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        while alert.runModal() == .alertFirstButtonReturn {
            if let url = IPAddressLookup.serverURL(field.stringValue) {
                UserDefaults.standard.set(url.absoluteString, forKey: "StaticflareIPURL")
                onSave()
                return
            }
            alert.informativeText = "Enter a full HTTP or HTTPS URL without a username or password."
        }
    }
}
