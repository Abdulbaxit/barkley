import Foundation

/// What Barkley is wearing: one thing in each slot, plus colours and an emoji sticker. Your own
/// look is saved in Settings; holidays and what's happening can swap a slot for a while.
struct Look: Codable, Hashable {
    var hat: Hat = .none
    var eyewear: Eyewear = .none
    var sides: Sides = .none
    var neck: Neck = .none
    var face: FaceExtra = .none
    var body: BodyColour = .silver
    var eyes: EyeColour = .yellow
    /// Any emoji, or empty.
    var sticker = ""
    var stickerPlace: StickerPlace = .ear

    static let plain = Look()

    /// As saved in Settings.
    var json: String {
        (try? JSONEncoder().encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    static func from(json: String) -> Look {
        (try? JSONDecoder().decode(Look.self, from: Data(json.utf8))) ?? .plain
    }

    enum Hat: String, Codable, CaseIterable {
        case none, santa, party, beanie, cap, capBackwards, crown, topHat, chef, hardHat, wizard, flowerCrown, detective, sleepCap, kufi

        var title: String {
            switch self {
            case .none: return "None"
            case .santa: return "Santa hat"
            case .party: return "Party hat"
            case .beanie: return "Beanie"
            case .cap: return "Cap"
            case .capBackwards: return "Cap, backwards"
            case .crown: return "Crown"
            case .topHat: return "Top hat"
            case .chef: return "Chef's hat"
            case .hardHat: return "Hard hat"
            case .wizard: return "Wizard hat"
            case .flowerCrown: return "Flower crown"
            case .detective: return "Detective hat"
            case .sleepCap: return "Sleep cap"
            case .kufi: return "Prayer cap"
            }
        }
    }

    enum Eyewear: String, Codable, CaseIterable {
        case none, sunglasses, round, hearts, monocle, eyePatch

        var title: String {
            switch self {
            case .none: return "None"
            case .sunglasses: return "Sunglasses"
            case .round: return "Round glasses"
            case .hearts: return "Heart glasses"
            case .monocle: return "Monocle"
            case .eyePatch: return "Eye patch"
            }
        }
    }

    enum Sides: String, Codable, CaseIterable {
        case none, headphones, earrings, flower

        var title: String {
            switch self {
            case .none: return "None"
            case .headphones: return "Headphones"
            case .earrings: return "Earrings"
            case .flower: return "Flower by his ear"
            }
        }
    }

    enum Neck: String, Codable, CaseIterable {
        case none, bowTie, tie, scarf, greenScarf, bandana

        var title: String {
            switch self {
            case .none: return "None"
            case .bowTie: return "Bow tie"
            case .tie: return "Tie"
            case .scarf: return "Scarf"
            case .greenScarf: return "Green scarf"
            case .bandana: return "Bandana"
            }
        }
    }

    enum FaceExtra: String, Codable, CaseIterable {
        case none, moustache, blush

        var title: String {
            switch self {
            case .none: return "None"
            case .moustache: return "Moustache"
            case .blush: return "Rosy cheeks"
            }
        }
    }

    enum BodyColour: String, Codable, CaseIterable {
        case silver, black, cobalt, pink, gold

        var title: String { rawValue.capitalized }
    }

    enum EyeColour: String, Codable, CaseIterable {
        case yellow, green, blue, pink, white

        var title: String { rawValue.capitalized }
    }

    enum StickerPlace: String, Codable, CaseIterable {
        case ear, top, pin, hand

        var title: String {
            switch self {
            case .ear: return "By his ear"
            case .top: return "On his head"
            case .pin: return "Pinned on"
            case .hand: return "In his hand"
            }
        }
    }

    /// Older saved looks keep working when slots are added: anything missing is left plain.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        hat = (try? values.decode(Hat.self, forKey: .hat)) ?? .none
        eyewear = (try? values.decode(Eyewear.self, forKey: .eyewear)) ?? .none
        sides = (try? values.decode(Sides.self, forKey: .sides)) ?? .none
        neck = (try? values.decode(Neck.self, forKey: .neck)) ?? .none
        face = (try? values.decode(FaceExtra.self, forKey: .face)) ?? .none
        body = (try? values.decode(BodyColour.self, forKey: .body)) ?? .silver
        eyes = (try? values.decode(EyeColour.self, forKey: .eyes)) ?? .yellow
        sticker = (try? values.decode(String.self, forKey: .sticker)) ?? ""
        stickerPlace = (try? values.decode(StickerPlace.self, forKey: .stickerPlace)) ?? .ear
    }

    init() {}

    /// A random look, the same all day when given the day.
    static func surprise(seed: UInt64? = nil) -> Look {
        var random = SeededRandom(seed: seed ?? UInt64.random(in: 1...UInt64.max))
        func pick<T>(_ all: [T]) -> T { all[Int(random.next() % UInt64(all.count))] }
        var look = Look()
        look.hat = pick(Hat.allCases.filter { $0 != .sleepCap && $0 != .kufi })
        look.eyewear = random.next() % 3 == 0 ? pick(Eyewear.allCases) : .none
        look.sides = random.next() % 3 == 0 ? pick(Sides.allCases) : .none
        look.neck = random.next() % 2 == 0 ? pick(Neck.allCases) : .none
        look.face = random.next() % 4 == 0 ? pick(FaceExtra.allCases) : .none
        look.body = pick(BodyColour.allCases)
        look.eyes = pick(EyeColour.allCases)
        return look
    }

    /// The pieces this look wears that `base` doesn't, in words: "headphones", "☕️".
    func pieces(addedOver base: Look) -> [String] {
        var pieces: [String] = []
        if hat != base.hat, hat != .none { pieces.append(hat.title.lowercased()) }
        if eyewear != base.eyewear, eyewear != .none { pieces.append(eyewear.title.lowercased()) }
        if sides != base.sides, sides != .none { pieces.append(sides.title.lowercased()) }
        if neck != base.neck, neck != .none { pieces.append(neck.title.lowercased()) }
        if face != base.face, face != .none { pieces.append(face.title.lowercased()) }
        if sticker != base.sticker, !sticker.isEmpty { pieces.append(sticker) }
        return pieces
    }

    /// Lays one look over another: every slot the change sets wins.
    func wearing(_ change: Change) -> Look {
        var look = self
        if let hat = change.hat { look.hat = hat }
        if let eyewear = change.eyewear { look.eyewear = eyewear }
        if let sides = change.sides { look.sides = sides }
        if let neck = change.neck { look.neck = neck }
        if let sticker = change.sticker {
            look.sticker = sticker
            look.stickerPlace = change.stickerPlace ?? look.stickerPlace
        }
        return look
    }

    /// A few slots changed for a while, by a holiday or by what's happening.
    struct Change: Equatable {
        var hat: Hat?
        var eyewear: Eyewear?
        var sides: Sides?
        var neck: Neck?
        var sticker: String?
        var stickerPlace: StickerPlace?
    }
}

/// Repeatable random numbers, so "surprise me every day" gives the same look all day.
struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 6_364_136_223_846_793_005 &+ 1 }

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state >> 11
    }
}

/// Your saved looks, by name.
struct SavedLook: Codable, Equatable, Identifiable {
    var name: String
    var look: Look
    var id: String { name }

    static func list(from json: String) -> [SavedLook] {
        (try? JSONDecoder().decode([SavedLook].self, from: Data(json.utf8))) ?? []
    }

    static func json(_ looks: [SavedLook]) -> String {
        (try? JSONEncoder().encode(looks)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}

/// The app you're in, or what Claude is doing, each with an outfit: Barkley's own pick, nothing,
/// your look, or one of your saved looks.
enum Occasion: String, CaseIterable, Identifiable {
    // Apps
    case coding, browsing, watching, listening, chatting, meeting, writing, docker
    // What Claude is doing
    case working, resting, done

    var id: String { rawValue }

    /// The kinds of app, as opposed to what Claude is doing.
    var isApp: Bool {
        switch self {
        case .working, .resting, .done: return false
        default: return true
        }
    }

    var title: String {
        switch self {
        case .coding: return "Coding"
        case .browsing: return "Browsing"
        case .watching: return "Watching"
        case .listening: return "Listening"
        case .chatting: return "Chatting"
        case .meeting: return "In a meeting"
        case .writing: return "Writing"
        case .docker: return "Docker"
        case .working: return "Claude working"
        case .resting: return "Resting"
        case .done: return "Claude done"
        }
    }

    var examples: String {
        switch self {
        case .coding: return "Cursor, VS Code, Xcode, terminals, Claude"
        case .browsing: return "Chrome, Safari, Arc, Firefox"
        case .watching: return "YouTube"
        case .listening: return "YouTube Music, Spotify, Music"
        case .chatting: return "Slack, WhatsApp, Discord, Telegram, Messages, Teams"
        case .meeting: return "Zoom, FaceTime"
        case .writing: return "Notes, Pages, Word, Obsidian, Notion, TextEdit"
        case .docker: return "Docker Desktop"
        case .working: return "While Claude thinks and works"
        case .resting: return "When Claude is idle"
        case .done: return "When Claude finishes"
        }
    }

    /// Barkley's own pick.
    var pick: Look.Change {
        switch self {
        case .coding: return Look.Change(hat: .capBackwards, eyewear: .round)
        case .browsing: return Look.Change(hat: .beanie)
        case .watching: return Look.Change(sticker: "🍿", stickerPlace: .hand)
        case .listening: return Look.Change(sides: .headphones, sticker: "🎵", stickerPlace: .top)
        case .chatting: return Look.Change(sticker: "💬", stickerPlace: .ear)
        case .meeting: return Look.Change(sides: .headphones, neck: .tie)
        case .writing: return Look.Change(eyewear: .round, sticker: "✏️", stickerPlace: .hand)
        case .docker: return Look.Change(sticker: "🐳", stickerPlace: .hand)
        case .working: return Look.Change(sides: .headphones)
        case .resting: return Look.Change(sticker: "☕️", stickerPlace: .hand)
        case .done: return Look.Change(sticker: "🎉", stickerPlace: .hand)
        }
    }

    var pickDescription: String {
        switch self {
        case .coding: return "backwards cap and round glasses"
        case .browsing: return "a beanie"
        case .watching: return "popcorn"
        case .listening: return "headphones and a music note"
        case .chatting: return "a speech bubble"
        case .meeting: return "a tie and a headset"
        case .writing: return "round glasses and a pencil"
        case .docker: return "a whale"
        case .working: return "headphones"
        case .resting: return "a coffee"
        case .done: return "confetti"
        }
    }

    private static let codingApps: Set<String> = [
        "com.todesktop.230313mzl4w4u92", "com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.apple.dt.Xcode",
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty", "dev.zed.Zed",
        "com.anthropic.claudefordesktop", "com.github.wez.wezterm", "net.kovidgoyal.kitty",
    ]
    private static let listeningApps: Set<String> = ["com.spotify.client", "com.apple.Music"]
    private static let chattingApps: Set<String> = [
        "com.tinyspeck.slackmacgap", "net.whatsapp.WhatsApp", "com.hnc.Discord", "ru.keepcoder.Telegram",
        "com.apple.MobileSMS", "com.microsoft.teams2", "com.microsoft.teams",
    ]
    private static let meetingApps: Set<String> = ["us.zoom.xos", "com.apple.FaceTime"]
    private static let writingApps: Set<String> = [
        "com.apple.Notes", "com.apple.iWork.Pages", "com.microsoft.Word", "md.obsidian", "notion.id", "com.apple.TextEdit",
    ]

    /// Which kind of app is in front, if Barkley knows it.
    static func app(for context: AppActions.Context?) -> Occasion? {
        guard let context, let id = context.bundleID else { return nil }
        switch AppActions.site(context) {
        case .youTubeMusic: return .listening
        case .youTube: return .watching
        case nil: break
        }
        if codingApps.contains(id) || id.hasPrefix("com.jetbrains.") { return .coding }
        if listeningApps.contains(id) { return .listening }
        if chattingApps.contains(id) { return .chatting }
        if meetingApps.contains(id) { return .meeting }
        if writingApps.contains(id) { return .writing }
        if id == "com.docker.docker" { return .docker }
        if AppActions.browsers.contains(id) { return .browsing }
        return nil
    }

    /// What Claude is doing, as an occasion. Nothing while it needs you, so his face stays clear.
    static func claude(_ phase: ClaudeHub.Phase?) -> Occasion? {
        switch phase {
        case .thinking?, .working?: return .working
        case .done?: return .done
        case .ready?, nil: return .resting
        case .needsYou?: return nil
        }
    }

    /// What you chose for an occasion in Settings.
    enum Choice: Equatable {
        case barkleysPick, nothing, myLook, saved(String)

        init(_ stored: String?) {
            switch stored {
            case "none"?: self = .nothing
            case "mine"?: self = .myLook
            case let name? where name.hasPrefix("saved:"): self = .saved(String(name.dropFirst("saved:".count)))
            default: self = .barkleysPick
            }
        }

        var stored: String {
            switch self {
            case .barkleysPick: return "auto"
            case .nothing: return "none"
            case .myLook: return "mine"
            case let .saved(name): return "saved:" + name
            }
        }
    }
}

enum Wardrobe {
    /// Dresses Barkley for an occasion: Barkley's pick swaps a few pieces; your look or a saved
    /// look replaces the whole outfit.
    static func dress(_ look: Look, for occasion: Occasion, choice: Occasion.Choice, mine: Look, saved: [SavedLook]) -> Look {
        switch choice {
        case .barkleysPick: return look.wearing(occasion.pick)
        case .nothing: return look
        case .myLook: return mine
        case let .saved(name): return saved.first { $0.name == name }?.look ?? look
        }
    }

    /// The order things are put on. Whole outfits first (your look or a saved one), then
    /// Barkley's picks add their pieces: what Claude is up to, then the app you're in (which wins
    /// where they overlap), then "done" confetti for its moment.
    static func dressForTheMoment(
        _ look: Look, app: Occasion?, claude: Occasion?, choices: [String: String], mine: Look, saved: [SavedLook]
    ) -> Look {
        let order = [claude == .done ? nil : claude, app, claude == .done ? .done : nil].compactMap { $0 }
        func choice(_ occasion: Occasion) -> Occasion.Choice { Occasion.Choice(choices[occasion.rawValue]) }
        var dressed = look
        for occasion in order where choice(occasion) != .barkleysPick {
            dressed = dress(dressed, for: occasion, choice: choice(occasion), mine: mine, saved: saved)
        }
        for occasion in order where choice(occasion) == .barkleysPick {
            dressed = dressed.wearing(occasion.pick)
        }
        return dressed
    }

    // MARK: Holidays

    /// What a holiday adds today, if anything. `birthday` is yours as "MM-dd".
    static func holiday(on date: Date = Date(), birthday: String? = nil, calendar: Calendar = .current) -> Look.Change? {
        let parts = calendar.dateComponents([.month, .day, .weekday, .hour], from: date)
        guard let month = parts.month, let day = parts.day else { return nil }
        var islamic = Calendar(identifier: .islamicUmmAlQura)
        islamic.timeZone = calendar.timeZone
        let hijri = islamic.dateComponents([.month, .day], from: date)

        if let birthday, birthday == String(format: "%02d-%02d", month, day) { return Look.Change(hat: .party) }
        // Eid al-Fitr (1 to 3 Shawwal) and Eid al-Adha (10 to 12 Dhu al-Hijjah), by the Islamic calendar.
        if hijri.month == 10, (1...3).contains(hijri.day ?? 0) { return Look.Change(hat: .kufi, sticker: "🌙", stickerPlace: .top) }
        if hijri.month == 12, (10...12).contains(hijri.day ?? 0) { return Look.Change(hat: .kufi, sticker: "✨", stickerPlace: .ear) }
        if month == 8, day == 14 { return Look.Change(neck: .greenScarf, sticker: "🇵🇰", stickerPlace: .pin) }
        if month == Outfits.barkleysBirthday.month, day == Outfits.barkleysBirthday.day { return Look.Change(hat: .party) }
        if (month == 12 && day == 31) || (month == 1 && day == 1) { return Look.Change(hat: .party, sticker: "🎉", stickerPlace: .hand) }
        if month == 12, day <= 26 { return Look.Change(hat: .santa) }
        if month == 10, day == 31 { return Look.Change(hat: .wizard, sticker: "🎃", stickerPlace: .hand) }
        if month == 2, day == 14 { return Look.Change(eyewear: .hearts) }
        // The month of Ramadan.
        if hijri.month == 9 { return Look.Change(sticker: "🌙", stickerPlace: .top) }
        // Friday afternoon: weekend mode.
        if parts.weekday == 6, (parts.hour ?? 0) >= 15 { return Look.Change(eyewear: .sunglasses) }
        return nil
    }

    // MARK: What's happening

    /// What's going on right now that Barkley can dress for.
    struct Moment {
        var musicPlaying = false
        /// The tool Claude is using, e.g. "Bash" or "Grep", and for Bash its command.
        var claudeTool: String?
        var claudeCommand: String?
        /// Barkley's spinner word for Claude's turn, e.g. "Cooking".
        var claudeVerb: String?
        var lateNight = false
    }

    static func reaction(to moment: Moment) -> Look.Change? {
        var change = Look.Change()
        var changed = false
        if moment.musicPlaying {
            change.sides = .headphones
            changed = true
        }
        if moment.claudeTool == "Bash", let command = moment.claudeCommand,
           command.range(of: buildCommands, options: [.regularExpression, .caseInsensitive]) != nil {
            change.hat = .hardHat
            changed = true
        } else if let tool = moment.claudeTool, searchTools.contains(tool) {
            change.hat = .detective
            changed = true
        }
        if change.hat == nil, moment.claudeVerb == "Cooking" {
            change.hat = .chef
            changed = true
        }
        if change.hat == nil, moment.lateNight {
            change.hat = .sleepCap
            changed = true
        }
        return changed ? change : nil
    }

    /// Tools that search the code or the web: a detective hat goes on.
    private static let searchTools: Set<String> = ["Grep", "Glob", "WebSearch", "WebFetch"]

    /// Commands that build or test: a hard hat goes on.
    private static let buildCommands = #"\b(build|test|tests|compile|make|cargo|xcodebuild|gradle|mvn|pytest|jest|vitest|tsc|webpack|vite build|npm run|pnpm|yarn)\b"#
}
