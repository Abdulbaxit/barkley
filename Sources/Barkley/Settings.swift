import Foundation

/// Barkley's preferences, in UserDefaults. The settings window binds to the same keys.
enum Settings {
    private static let defaults = UserDefaults.standard

    static func register() {
        defaults.register(defaults: [
            "haptics": true,
            "hapticStrength": Int(Haptics.Strength.strong.rawValue),
            "coverControlStrip": false,
            "appButtons": true,
            "showCPU": true,
            "showBattery": true,
            "showClock": true,
            "answerPermissions": true,
            "showFocus": true,
            "focusMinutes": 25,
            "showCI": true,
            "showDocker": true,
            "showServers": true,
            "showMeeting": false,
            "appButtonsInline": false,
            "robotShape": Mascot.Shape.wider.rawValue,
            "robotMoves": true,
            "outfits": true,
            "look": "",
            "savedLooks": "",
            "dailySurprise": false,
            "reactiveOutfits": true,
            "appOutfits": true,
            "claudeOutfits": true,
            "occasionLooks": "",
            "birthday": "",
            "quickReplies": true,
            "showGit": true,
            "showNowPlaying": true,
            "showClipboard": true,
            "showEmoji": true,
            "showDoNotDisturb": true,
            "showEscape": true,
            "calmOnBattery": true,
            "showApp": true,
            "barOrder": "",
            "robotWalks": true,
            "robotTouch": true,
            "timeOfDay": true,
            "showProgress": true,
            "showContext": true,
            "showFailures": true,
            "sounds": true,
            "soundVolume": 0.4,
        ])
        defaults.register(defaults: Dictionary(uniqueKeysWithValues: Sounds.Event.allCases.map { ($0.settingsKey, $0.defaultSound as Any) }))
        // The two outfit switches used to be one; keep it off if it was off.
        if defaults.object(forKey: "occasionOutfits") as? Bool == false {
            defaults.set(false, forKey: "appOutfits")
            defaults.set(false, forKey: "claudeOutfits")
            defaults.removeObject(forKey: "occasionOutfits")
        }
        for event in Sounds.Event.allCases where defaults.string(forKey: event.settingsKey)?.hasPrefix("robot.") == true {
            defaults.removeObject(forKey: event.settingsKey)
        }
        defaults.register(defaults: [
            "suggestions": true,
            "appleSuggestions": true,
        ])
    }

    static var appButtonsInline: Bool { defaults.bool(forKey: "appButtonsInline") }
    static var robotShape: Mascot.Shape {
        defaults.string(forKey: "robotShape").flatMap(Mascot.Shape.init(rawValue:)) ?? .wider
    }
    static var robotMoves: Bool { defaults.bool(forKey: "robotMoves") }
    /// Holidays dress him.
    static var outfits: Bool { defaults.bool(forKey: "outfits") }
    static var look: Look {
        get { Look.from(json: defaults.string(forKey: "look") ?? "") }
        set { defaults.set(newValue.json, forKey: "look") }
    }
    static var savedLooks: [SavedLook] { SavedLook.list(from: defaults.string(forKey: "savedLooks") ?? "") }
    static var dailySurprise: Bool { defaults.bool(forKey: "dailySurprise") }
    static var reactiveOutfits: Bool { defaults.bool(forKey: "reactiveOutfits") }
    /// Follow the app you're in, and switch his outfit for it.
    static var appOutfits: Bool {
        get { defaults.bool(forKey: "appOutfits") }
        set { defaults.set(newValue, forKey: "appOutfits") }
    }
    /// Dress for what Claude is doing: working, resting, done.
    static var claudeOutfits: Bool { defaults.bool(forKey: "claudeOutfits") }
    /// Your choice for each occasion, by its raw value: "auto", "none", "mine" or "saved:<name>".
    static var occasionLooks: [String: String] {
        get {
            let json = defaults.string(forKey: "occasionLooks") ?? ""
            return (try? JSONDecoder().decode([String: String].self, from: Data(json.utf8))) ?? [:]
        }
        set {
            let json = (try? JSONEncoder().encode(newValue)).map { String(decoding: $0, as: UTF8.self) } ?? ""
            defaults.set(json, forKey: "occasionLooks")
        }
    }
    /// Yours, as "MM-dd", for a party hat; empty when not given.
    static var birthday: String? { defaults.string(forKey: "birthday").flatMap { $0.isEmpty ? nil : $0 } }
    static var quickReplies: Bool { defaults.bool(forKey: "quickReplies") }
    static var showGit: Bool { defaults.bool(forKey: "showGit") }
    static var showNowPlaying: Bool { defaults.bool(forKey: "showNowPlaying") }
    static var showClipboard: Bool { defaults.bool(forKey: "showClipboard") }
    static var showEmoji: Bool { defaults.bool(forKey: "showEmoji") }
    static var showDoNotDisturb: Bool { defaults.bool(forKey: "showDoNotDisturb") }
    static var showEscape: Bool { defaults.bool(forKey: "showEscape") }
    static var calmOnBattery: Bool { defaults.bool(forKey: "calmOnBattery") }
    static var showApp: Bool { defaults.bool(forKey: "showApp") }
    static var barOrder: [BarItem] { BarItem.order(from: defaults.string(forKey: "barOrder") ?? "") }
    static var robotWalks: Bool { defaults.bool(forKey: "robotWalks") }
    static var robotTouch: Bool { defaults.bool(forKey: "robotTouch") }
    static var timeOfDay: Bool { defaults.bool(forKey: "timeOfDay") }
    static var showProgress: Bool { defaults.bool(forKey: "showProgress") }
    static var showContext: Bool { defaults.bool(forKey: "showContext") }
    static var showFailures: Bool { defaults.bool(forKey: "showFailures") }
    static var sounds: Bool { defaults.bool(forKey: "sounds") }
    static var soundVolume: Float { Float(defaults.double(forKey: "soundVolume")) }
    static var suggestions: Bool { defaults.bool(forKey: "suggestions") }
    static var appleSuggestions: Bool { defaults.bool(forKey: "appleSuggestions") }

    static var showFocus: Bool { defaults.bool(forKey: "showFocus") }
    static var focusMinutes: Int { max(1, defaults.integer(forKey: "focusMinutes")) }
    static var showCI: Bool { defaults.bool(forKey: "showCI") }
    static var showDocker: Bool { defaults.bool(forKey: "showDocker") }
    static var showServers: Bool { defaults.bool(forKey: "showServers") }

    static var showMeeting: Bool {
        get { defaults.bool(forKey: "showMeeting") }
        set { defaults.set(newValue, forKey: "showMeeting") }
    }

    /// The last folder Claude Code worked in, so CI status survives the session ending.
    static var lastProjectDirectory: String? {
        get { defaults.string(forKey: "lastProjectDirectory") }
        set { defaults.set(newValue, forKey: "lastProjectDirectory") }
    }

    static var haptics: Bool {
        get { defaults.bool(forKey: "haptics") }
        set { defaults.set(newValue, forKey: "haptics") }
    }

    static var hapticStrength: Haptics.Strength {
        get { Haptics.Strength(rawValue: Int32(defaults.integer(forKey: "hapticStrength"))) ?? .strong }
        set { defaults.set(Int(newValue.rawValue), forKey: "hapticStrength") }
    }

    static var coverControlStrip: Bool {
        get { defaults.bool(forKey: "coverControlStrip") }
        set { defaults.set(newValue, forKey: "coverControlStrip") }
    }

    static var appButtons: Bool {
        get { defaults.bool(forKey: "appButtons") }
        set { defaults.set(newValue, forKey: "appButtons") }
    }

    static var showCPU: Bool { defaults.bool(forKey: "showCPU") }
    static var showBattery: Bool { defaults.bool(forKey: "showBattery") }
    static var showClock: Bool { defaults.bool(forKey: "showClock") }

    static var answerPermissions: Bool {
        get { defaults.bool(forKey: "answerPermissions") }
        set { defaults.set(newValue, forKey: "answerPermissions") }
    }
}
