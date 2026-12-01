import AppKit
import ApplicationServices
import Carbon

/// Follows the word you're typing, for word suggestions. It keeps only the current and the
/// previous word, in memory; nothing is stored or sent. macOS hides keystrokes from it in
/// password fields (secure input), and it needs Input Monitoring permission.
final class TypingWatcher {
    /// The word being typed and the one before it.
    var onTyping: ((_ current: String, _ previous: String) -> Void)?
    /// A click landed in a text field, before anything was typed.
    var onTextFieldFocused: (() -> Void)?

    private(set) var current = ""
    private(set) var previous = ""
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var retry: Timer?

    static var isAllowed: Bool { CGPreflightListenEventAccess() }

    func start() {
        guard tap == nil, retry == nil else { return }
        if !Self.isAllowed { CGRequestListenEventAccess() }
        if !installTap() {
            // Until Input Monitoring is switched on in System Settings, try again now and then.
            retry = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                guard let self, self.installTap() else { return }
                self.retry?.invalidate()
                self.retry = nil
            }
        }
    }

    func stop() {
        retry?.invalidate()
        retry = nil
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
        reset()
    }

    /// After Barkley types a suggestion, which the tap doesn't see.
    func didType(word: String) {
        current = ""
        previous = word
    }

    func reset() {
        current = ""
        previous = ""
    }

    private func installTap() -> Bool {
        guard Self.isAllowed else { return false }
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue | 1 << CGEventType.leftMouseDown.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, watcher in
            if let watcher {
                Unmanaged<TypingWatcher>.fromOpaque(watcher).takeUnretainedValue().handle(type, event)
            }
            return Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: callback, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        return true
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return
        }
        guard event.getIntegerValueField(.eventSourceUnixProcessID) != Int64(getpid()), !IsSecureEventInputEnabled() else { return }

        if type == .leftMouseDown {
            reset()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                if Self.focusIsTextField() { self?.onTextFieldFocused?() }
            }
            return
        }

        // Shortcuts and moving the cursor end the word.
        if !event.flags.intersection([.maskCommand, .maskControl]).isEmpty { return reset() }
        switch event.getIntegerValueField(.keyboardEventKeycode) {
        case Int64(kVK_Delete):
            if current.isEmpty { previous = "" } else { current.removeLast() }
        case Int64(kVK_LeftArrow), Int64(kVK_RightArrow), Int64(kVK_UpArrow), Int64(kVK_DownArrow),
             Int64(kVK_Home), Int64(kVK_End), Int64(kVK_PageUp), Int64(kVK_PageDown),
             Int64(kVK_ForwardDelete), Int64(kVK_Escape):
            return reset()
        default:
            var length = 0
            var characters = [UniChar](repeating: 0, count: 4)
            event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: &characters)
            let text = String(utf16CodeUnits: characters, count: length)
            guard !text.isEmpty else { return }
            if text.unicodeScalars.allSatisfy({ CharacterSet.letters.contains($0) || $0 == "'" }) {
                current += text
            } else {
                if !current.isEmpty { previous = current }
                current = ""
            }
        }
        onTyping?(current, previous)
    }

    /// Asks Accessibility what has focus. A short timeout keeps a busy app from stalling Barkley.
    private static func focusIsTextField() -> Bool {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.25)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused else { return false }
        let element = focused as! AXUIElement
        var role: CFTypeRef?
        var subrole: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
        AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole)
        guard (subrole as? String) != kAXSecureTextFieldSubrole else { return false }
        return ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"].contains(role as? String ?? "")
    }
}
