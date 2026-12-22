import Raylib

/// A clipboard shortcut a text field or text area answers while it has the keyboard: Command with
/// C, X, or V on macOS, and Control with them everywhere else.
enum ClipboardShortcut {
    case copy
    case cut
    case paste

    /// Applies the shortcut pressed this frame, if any, to a control's text.
    ///
    /// - Parameter edit: Applies the shortcut. It reads what `paste` pastes from the clipboard text
    ///   it's given, and for `copy` and `cut` replaces that text, or leaves it `nil` to keep the
    ///   clipboard as it was.
    @MainActor
    static func applyPressed(_ edit: (_ shortcut: ClipboardShortcut, _ clipboard: inout String?) -> Void) {
        guard let shortcut = pressed() else {
            return
        }
        var clipboard = shortcut == .paste ? GetClipboardText() : nil
        edit(shortcut, &clipboard)
        if shortcut != .paste, let clipboard {
            SetClipboardText(clipboard)
        }
    }

    // Alt is left out because Windows reports AltGr, which types characters, as Control and Alt.
    @MainActor
    private static func pressed() -> ClipboardShortcut? {
        guard isModifierHeld, !IsKeyDown(.leftAlt), !IsKeyDown(.rightAlt) else {
            return nil
        }
        if IsKeyPressed(.v) {
            return .paste
        }
        if IsKeyPressed(.c) {
            return .copy
        }
        return IsKeyPressed(.x) ? .cut : nil
    }

    @MainActor
    private static var isModifierHeld: Bool {
        #if os(macOS)
        IsKeyDown(.leftSuper) || IsKeyDown(.rightSuper)
        #else
        IsKeyDown(.leftControl) || IsKeyDown(.rightControl)
        #endif
    }
}
