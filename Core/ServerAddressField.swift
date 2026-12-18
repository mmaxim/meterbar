import AppKit

/// A menu bar agent has no Edit menu to forward the usual editing shortcuts.
final class ServerAddressField: NSTextField {
    var pasteboard: NSPasteboard = .general

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown, let editor = currentEditor() as? NSTextView else {
            return super.performKeyEquivalent(with: event)
        }

        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        switch (modifiers, event.charactersIgnoringModifiers?.lowercased()) {
        case (.command, "v"): paste(into: editor, replacing: editor.selectedRange())
        case (.command, "a"): editor.selectAll(nil)
        case (.command, "c"): editor.copy(nil)
        case (.command, "x"): editor.cut(nil)
        case (.command, "z"): editor.undoManager?.undo()
        case ([.command, .shift], "z"): editor.undoManager?.redo()
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    @objc func pasteAddress() {
        window?.makeFirstResponder(self)
        guard let editor = currentEditor() as? NSTextView else { return }
        paste(into: editor, replacing: NSRange(location: 0, length: editor.string.utf16.count))
    }

    private func paste(into editor: NSTextView, replacing range: NSRange) {
        guard let text = pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            NSSound.beep()
            return
        }
        editor.insertText(text, replacementRange: range)
    }
}
