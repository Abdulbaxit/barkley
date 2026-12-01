import AppKit
import ApplicationServices

/// Sends key presses and media keys to the app you're using. macOS only allows this once
/// Barkley has Accessibility permission, so the first tap asks for it.
enum Keyboard {
    enum Shortcut {
        case keys(CGKeyCode, CGEventFlags)
        case media(Int32)
    }

    static let escape: CGKeyCode = 0x35

    // From IOKit's ev_keymap.h.
    static let soundUp: Int32 = 0
    static let soundDown: Int32 = 1
    static let brightnessUp: Int32 = 2
    static let brightnessDown: Int32 = 3
    static let mute: Int32 = 7
    static let playPause: Int32 = 16
    static let next: Int32 = 17
    static let previous: Int32 = 18

    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Returns false (after asking for permission) when macOS doesn't allow it yet.
    @discardableResult
    static func perform(_ shortcut: Shortcut) -> Bool {
        guard allowedOrAsk() else { return false }
        switch shortcut {
        case let .keys(key, flags): postKey(key, flags: flags)
        case let .media(key): postMedia(key)
        }
        return true
    }

    @discardableResult
    static func press(_ key: CGKeyCode, flags: CGEventFlags = []) -> Bool {
        perform(.keys(key, flags))
    }

    /// Types `text` into the app you're using, after pressing Delete `deleting` times.
    @discardableResult
    static func type(_ text: String, deleting: Int = 0) -> Bool {
        guard allowedOrAsk() else { return false }
        for _ in 0..<deleting { postKey(0x33, flags: []) }
        let source = CGEventSource(stateID: .hidSystemState)
        let units = Array(text.utf16)
        // A key event carries at most 20 UTF-16 units.
        for start in stride(from: 0, to: units.count, by: 20) {
            var chunk = Array(units[start..<min(start + 20, units.count)])
            for isDown in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: isDown)
                event?.flags = []
                event?.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                event?.post(tap: .cghidEventTap)
            }
        }
        return true
    }

    private static func allowedOrAsk() -> Bool {
        guard isAllowed else {
            let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
            return false
        }
        return true
    }

    private static func postKey(_ key: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Media keys are "system defined" events rather than ordinary key presses.
    private static func postMedia(_ key: Int32) {
        for isDown in [true, false] {
            let state = isDown ? 0xA : 0xB
            let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: Int(key) << 16 | state << 8,
                data2: -1
            )
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
