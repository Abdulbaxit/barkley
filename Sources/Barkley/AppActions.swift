import AppKit
import ApplicationServices
import Carbon.HIToolbox

struct AppAction {
    let title: String
    let symbol: String
    let shortcut: Keyboard.Shortcut
}

/// The buttons Barkley shows for the app you're using. Each one presses that app's own
/// keyboard shortcut. In a browser they follow the site you're on, read from the window's
/// title: video controls on YouTube, music controls on YouTube Music. Apps without a set get
/// media controls. Shortcuts are from each app's own documentation.
enum AppActions {
    /// What's in front: the app, and for browsers and web apps, the window's title.
    struct Context: Equatable {
        let bundleID: String?
        let name: String?
        let windowTitle: String?
    }

    static func actions(for context: Context) -> [AppAction] {
        switch site(context) {
        case .youTubeMusic: return media
        case .youTube: return youTube
        case nil: return context.bundleID.flatMap { table[$0] } ?? media
        }
    }

    /// A line to show next to the buttons, like the song that's playing.
    static func caption(for context: Context) -> String? {
        guard site(context) == .youTubeMusic, let title = context.windowTitle else { return nil }
        let song = title.replacingOccurrences(of: " - YouTube Music", with: "")
            .trimmingCharacters(in: .whitespaces)
        return song.isEmpty || song == "YouTube Music" ? nil : "♪ " + song
    }

    /// Whether the window title matters for this app, so Barkley keeps an eye on it.
    static func followsTitle(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return browsers.contains(bundleID) || bundleID.hasPrefix("com.google.Chrome.app.")
    }

    private enum Site {
        case youTube, youTubeMusic
    }

    private static func site(_ context: Context) -> Site? {
        let title = context.windowTitle ?? ""
        // YouTube Music installed as an app from Chrome is named after the site.
        if context.name == "YouTube Music" || title.hasSuffix("YouTube Music") || title.contains("YouTube Music -") {
            return .youTubeMusic
        }
        guard context.bundleID.map(browsers.contains) == true else { return nil }
        if title.hasSuffix("- YouTube") || title.contains("- YouTube -") || title == "YouTube" { return .youTube }
        return nil
    }

    // MARK: Keys

    private static func command(_ key: Int, shift: Bool = false, option: Bool = false) -> Keyboard.Shortcut {
        var flags: CGEventFlags = .maskCommand
        if shift { flags.insert(.maskShift) }
        if option { flags.insert(.maskAlternate) }
        return .keys(CGKeyCode(key), flags)
    }

    private static func control(_ key: Int) -> Keyboard.Shortcut {
        .keys(CGKeyCode(key), .maskControl)
    }

    private static func plain(_ key: Int, shift: Bool = false) -> Keyboard.Shortcut {
        .keys(CGKeyCode(key), shift ? .maskShift : [])
    }

    // MARK: Sets

    static let media = [
        AppAction(title: "Previous", symbol: "backward.fill", shortcut: .media(Keyboard.previous)),
        AppAction(title: "Play or pause", symbol: "playpause.fill", shortcut: .media(Keyboard.playPause)),
        AppAction(title: "Next", symbol: "forward.fill", shortcut: .media(Keyboard.next)),
    ]

    private static let browser = [
        AppAction(title: "Back", symbol: "chevron.left", shortcut: command(kVK_ANSI_LeftBracket)),
        AppAction(title: "Forward", symbol: "chevron.right", shortcut: command(kVK_ANSI_RightBracket)),
        AppAction(title: "Reload", symbol: "arrow.clockwise", shortcut: command(kVK_ANSI_R)),
        AppAction(title: "Address bar", symbol: "magnifyingglass", shortcut: command(kVK_ANSI_L)),
        AppAction(title: "Previous tab", symbol: "arrow.left.square", shortcut: command(kVK_LeftArrow, option: true)),
        AppAction(title: "Next tab", symbol: "arrow.right.square", shortcut: command(kVK_RightArrow, option: true)),
        AppAction(title: "New tab", symbol: "plus", shortcut: command(kVK_ANSI_T)),
        AppAction(title: "Reopen closed tab", symbol: "arrow.uturn.backward", shortcut: command(kVK_ANSI_T, shift: true)),
    ]

    /// YouTube's own keys (support.google.com/youtube/answer/7631406).
    private static let youTube = [
        AppAction(title: "Back 10 seconds", symbol: "gobackward.10", shortcut: plain(kVK_ANSI_J)),
        AppAction(title: "Play or pause", symbol: "playpause.fill", shortcut: plain(kVK_ANSI_K)),
        AppAction(title: "Forward 10 seconds", symbol: "goforward.10", shortcut: plain(kVK_ANSI_L)),
        AppAction(title: "Next video", symbol: "forward.end.fill", shortcut: plain(kVK_ANSI_N, shift: true)),
        AppAction(title: "Mute", symbol: "speaker.slash", shortcut: plain(kVK_ANSI_M)),
        AppAction(title: "Captions", symbol: "captions.bubble", shortcut: plain(kVK_ANSI_C)),
        AppAction(title: "Theatre mode", symbol: "rectangle.expand.vertical", shortcut: plain(kVK_ANSI_T)),
        AppAction(title: "Full screen", symbol: "arrow.up.left.and.arrow.down.right", shortcut: plain(kVK_ANSI_F)),
    ]

    private static let cursor = [
        AppAction(title: "Chat", symbol: "bubble.left.and.bubble.right", shortcut: command(kVK_ANSI_L)),
        AppAction(title: "Edit with AI", symbol: "wand.and.stars", shortcut: command(kVK_ANSI_K)),
        AppAction(title: "Go to file", symbol: "doc.text.magnifyingglass", shortcut: command(kVK_ANSI_P)),
        AppAction(title: "Commands", symbol: "command", shortcut: command(kVK_ANSI_P, shift: true)),
        AppAction(title: "Terminal", symbol: "terminal", shortcut: control(kVK_ANSI_Grave)),
    ]

    private static let vsCode = [
        AppAction(title: "Go to file", symbol: "doc.text.magnifyingglass", shortcut: command(kVK_ANSI_P)),
        AppAction(title: "Commands", symbol: "command", shortcut: command(kVK_ANSI_P, shift: true)),
        AppAction(title: "Search", symbol: "magnifyingglass", shortcut: command(kVK_ANSI_F, shift: true)),
        AppAction(title: "Terminal", symbol: "terminal", shortcut: control(kVK_ANSI_Grave)),
    ]

    private static let terminal = [
        AppAction(title: "New tab", symbol: "plus", shortcut: command(kVK_ANSI_T)),
        AppAction(title: "Clear", symbol: "clear", shortcut: command(kVK_ANSI_K)),
        AppAction(title: "Stop (Ctrl-C)", symbol: "stop.circle", shortcut: control(kVK_ANSI_C)),
    ]

    private static let finder = [
        AppAction(title: "New folder", symbol: "folder.badge.plus", shortcut: command(kVK_ANSI_N, shift: true)),
        AppAction(title: "Go to folder", symbol: "arrow.right.circle", shortcut: command(kVK_ANSI_G, shift: true)),
        AppAction(title: "Show hidden files", symbol: "eye", shortcut: command(kVK_ANSI_Period, shift: true)),
    ]

    private static let teams = [
        AppAction(title: "Mute", symbol: "mic.slash", shortcut: command(kVK_ANSI_M, shift: true)),
        AppAction(title: "Camera", symbol: "video.slash", shortcut: command(kVK_ANSI_O, shift: true)),
    ]

    private static let zoom = [
        AppAction(title: "Mute", symbol: "mic.slash", shortcut: command(kVK_ANSI_A, shift: true)),
        AppAction(title: "Video", symbol: "video.slash", shortcut: command(kVK_ANSI_V, shift: true)),
        AppAction(title: "Share screen", symbol: "rectangle.on.rectangle", shortcut: command(kVK_ANSI_S, shift: true)),
    ]

    /// Slack's own keys (slack.com/help/articles/201374536).
    private static let slack = [
        AppAction(title: "Jump to", symbol: "magnifyingglass", shortcut: command(kVK_ANSI_K)),
        AppAction(title: "All unreads", symbol: "tray.full", shortcut: command(kVK_ANSI_A, shift: true)),
        AppAction(title: "Threads", symbol: "bubble.left.and.bubble.right", shortcut: command(kVK_ANSI_T, shift: true)),
        AppAction(title: "Direct messages", symbol: "person.2", shortcut: command(kVK_ANSI_K, shift: true)),
        AppAction(title: "Activity", symbol: "bell", shortcut: command(kVK_ANSI_M, shift: true)),
        AppAction(title: "Huddle", symbol: "headphones", shortcut: command(kVK_ANSI_H, shift: true)),
        AppAction(title: "Mark all read", symbol: "checkmark.circle", shortcut: plain(kVK_Escape, shift: true)),
    ]

    /// Notes' own keys.
    private static let notes = [
        AppAction(title: "New note", symbol: "square.and.pencil", shortcut: command(kVK_ANSI_N)),
        AppAction(title: "Title", symbol: "textformat.size.larger", shortcut: command(kVK_ANSI_T, shift: true)),
        AppAction(title: "Heading", symbol: "textformat.size", shortcut: command(kVK_ANSI_H, shift: true)),
        AppAction(title: "Body", symbol: "textformat", shortcut: command(kVK_ANSI_B, shift: true)),
        AppAction(title: "Checklist", symbol: "checklist", shortcut: command(kVK_ANSI_L, shift: true)),
        AppAction(title: "Tick the item", symbol: "checkmark.square", shortcut: command(kVK_ANSI_U, shift: true)),
        AppAction(title: "Table", symbol: "tablecells", shortcut: command(kVK_ANSI_T, option: true)),
        AppAction(title: "Search all notes", symbol: "magnifyingglass", shortcut: command(kVK_ANSI_F, option: true)),
    ]

    private static let browsers: Set<String> = [
        "com.google.Chrome", "com.apple.Safari", "com.microsoft.edgemac", "com.brave.Browser",
        "company.thebrowser.Browser", "org.mozilla.firefox",
    ]

    private static let table: [String: [AppAction]] = {
        var table: [String: [AppAction]] = [
            "com.todesktop.230313mzl4w4u92": cursor,
            "com.microsoft.VSCode": vsCode,
            "com.microsoft.VSCodeInsiders": vsCode,
            "com.apple.finder": finder,
            "com.microsoft.teams2": teams,
            "com.microsoft.teams": teams,
            "us.zoom.xos": zoom,
            "com.tinyspeck.slackmacgap": slack,
            "com.apple.Notes": notes,
        ]
        for id in browsers { table[id] = browser }
        for id in ["com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable"] {
            table[id] = terminal
        }
        return table
    }()
}

/// The title of an app's front window, through Accessibility (which Barkley already uses for
/// its keys). No other permission needed.
enum FrontWindow {
    static func title(of app: NSRunningApplication) -> String? {
        guard AXIsProcessTrusted() else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        // An app that's busy shouldn't hold Barkley up.
        AXUIElementSetMessagingTimeout(element, 0.25)
        var window: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &window) == .success,
              let window, CFGetTypeID(window) == AXUIElementGetTypeID() else { return nil }
        var title: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window as! AXUIElement, kAXTitleAttribute as CFString, &title) == .success else { return nil }
        return title as? String
    }
}
