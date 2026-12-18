import SwiftUI

struct AddressRow: View {
    let title: String
    let symbol: String
    let address: String?
    var checking = false
    var retry: (() -> Void)?
    @State private var copied = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
                .frame(width: 24)
            Text(title)
            Spacer(minLength: 0)
            if let address {
                Button {
                    let clipboard = NSPasteboard.general
                    clipboard.clearContents()
                    copied = clipboard.setString(address, forType: .string)
                } label: {
                    HStack(spacing: 6) {
                        Text(verbatim: address)
                            .font(.system(size: 12, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.caption)
                            .foregroundStyle(copied ? Color.green : Color.secondary)
                            .frame(width: 14)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(copied ? "Copied" : "Copy \(address)")
                .accessibilityLabel("Copy \(title), \(address)")
                .task(id: copied) {
                    guard copied else { return }
                    try? await Task.sleep(for: .seconds(1.5))
                    copied = false
                }
            } else if checking {
                Text("Checking…").foregroundStyle(.secondary)
            } else if let retry {
                if IPAddressLookup.endpoint == nil {
                    Button("Set server…") { configureServer(retry: retry) }
                        .buttonStyle(.link)
                } else {
                    Text("Unavailable").foregroundStyle(.secondary)
                    Button("Retry", action: retry).buttonStyle(.link)
                }
            } else {
                Text("Unavailable").foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .frame(height: 20)
    }

    private func configureServer(retry: () -> Void) {
        let alert = NSAlert()
        alert.messageText = "Staticflare IP server"
        alert.informativeText = "Enter the URL of your Staticflare /info endpoint."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = "https://example.com/info"
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        while alert.runModal() == .alertFirstButtonReturn {
            if let url = IPAddressLookup.serverURL(field.stringValue) {
                UserDefaults.standard.set(url.absoluteString, forKey: "StaticflareIPURL")
                retry()
                return
            }
            alert.informativeText = "Enter a full HTTP or HTTPS URL without a username or password."
        }
    }
}
