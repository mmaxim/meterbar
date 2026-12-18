import SwiftUI

struct AddressRow: View {
    let title: String
    let symbol: String
    let address: String?
    var checking = false
    var retry: (@MainActor () -> Void)?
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
                    Button("Set server…") { ServerDialog.configure(onSave: retry) }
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
}
