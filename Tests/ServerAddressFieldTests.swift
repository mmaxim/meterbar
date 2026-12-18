import AppKit
import Testing

@MainActor
struct ServerAddressFieldTests {
    @Test func pasteUsesTheSelectionAndButtonReplacesTheEntireURL() throws {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 28),
                              styleMask: .titled, backing: .buffered, defer: false)
        let field = ServerAddressField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        window.contentView?.addSubview(field)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        field.pasteboard = board
        field.stringValue = "https://old.example/info"
        #expect(window.makeFirstResponder(field))
        let editor = try #require(field.currentEditor() as? NSTextView)

        func command(_ key: String, code: UInt16) throws {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command,
                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code
            ))
            #expect(window.performKeyEquivalent(with: event))
        }

        board.setString("new.example", forType: .string)
        editor.setSelectedRange(NSRange(location: 8, length: 11))
        try command("v", code: 9)
        #expect(editor.string == "https://new.example/info")

        board.clearContents()
        board.setString("  https://example.com:8080/info\n", forType: .string)
        try command("a", code: 0)
        try command("v", code: 9)
        #expect(editor.string == "https://example.com:8080/info")

        board.clearContents()
        board.setString("https://button.example/info", forType: .string)
        field.pasteAddress()
        #expect(editor.string == "https://button.example/info")
        window.makeFirstResponder(nil)
        #expect(field.stringValue == "https://button.example/info")
    }
}
