import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsActions {
    let isClaudeConnected: () -> Bool
    let connectClaude: () -> Void
    let disconnectClaude: () -> Void
    let testHaptic: () -> Void
    /// What Barkley is wearing on top of your look right now, and why.
    let wearingNow: () -> String
}

final class SettingsWindowController: NSWindowController {
    convenience init(actions: SettingsActions) {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(actions: actions)))
        window.title = "Barkley Settings"
        // The form scrolls, so it has no height of its own; give the window one.
        window.styleMask = [.titled, .closable, .resizable]
        window.setContentSize(NSSize(width: 560, height: 760))
        window.contentMinSize = NSSize(width: 500, height: 420)
        window.isReleasedWhenClosed = false
        self.init(window: window)
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        if window?.isVisible == false { window?.center() }
        window?.makeKeyAndOrderFront(nil)
    }
}

private struct SettingsView: View {
    let actions: SettingsActions

    // Touch Bar items
    @AppStorage("barOrder") private var barOrder = ""
    @AppStorage("showEscape") private var showEscape = true
    @AppStorage("showApp") private var showApp = true
    @AppStorage("showMeeting") private var showMeeting = false
    @AppStorage("showNowPlaying") private var showNowPlaying = true
    @AppStorage("showFocus") private var showFocus = true
    @AppStorage("showDoNotDisturb") private var showDoNotDisturb = true
    @AppStorage("showGit") private var showGit = true
    @AppStorage("showCI") private var showCI = true
    @AppStorage("showDocker") private var showDocker = true
    @AppStorage("showServers") private var showServers = true
    @AppStorage("showClipboard") private var showClipboard = true
    @AppStorage("showEmoji") private var showEmoji = true
    @AppStorage("showCPU") private var showCPU = true
    @AppStorage("showBattery") private var showBattery = true
    @AppStorage("showClock") private var showClock = true
    @AppStorage("coverControlStrip") private var coverControlStrip = false

    // Barkley
    @AppStorage("robotShape") private var robotShape = Mascot.Shape.wider.rawValue
    @AppStorage("robotMoves") private var robotMoves = true
    @AppStorage("robotWalks") private var robotWalks = true
    @AppStorage("calmOnBattery") private var calmOnBattery = true
    @AppStorage("robotTouch") private var robotTouch = true
    @AppStorage("timeOfDay") private var timeOfDay = true
    @AppStorage("outfits") private var outfits = true
    @AppStorage("look") private var lookJSON = ""
    @AppStorage("savedLooks") private var savedJSON = ""
    @AppStorage("dailySurprise") private var dailySurprise = false
    @AppStorage("reactiveOutfits") private var reactiveOutfits = true
    @AppStorage("appOutfits") private var appOutfits = true
    @AppStorage("claudeOutfits") private var claudeOutfits = true
    @AppStorage("occasionLooks") private var occasionJSON = ""
    @State private var newLookName = ""
    @AppStorage("birthday") private var birthday = ""

    // Claude Code
    @AppStorage("answerPermissions") private var answerPermissions = true
    @AppStorage("quickReplies") private var quickReplies = true
    @AppStorage("showProgress") private var showProgress = true
    @AppStorage("showContext") private var showContext = true
    @AppStorage("showFailures") private var showFailures = true

    // Everything else
    @AppStorage("appButtons") private var appButtons = true
    @AppStorage("appButtonsInline") private var appButtonsInline = false
    @AppStorage("suggestions") private var suggestions = true
    @AppStorage("appleSuggestions") private var appleSuggestions = true
    @AppStorage("focusMinutes") private var focusMinutes = 25
    @AppStorage("sounds") private var sounds = true
    @State private var soundNames = Sounds.available()
    @AppStorage("soundVolume") private var soundVolume = 0.4
    @AppStorage("haptics") private var haptics = true
    @AppStorage("hapticStrength") private var hapticStrength = Int(Haptics.Strength.strong.rawValue)
    @State private var claudeConnected = false
    @State private var openAtLogin = LoginItem.isEnabled

    private var order: [BarItem] { BarItem.order(from: barOrder) }

    var body: some View {
        Form {
            Section(
                header: Text("Touch Bar items"),
                footer: Text("Drag to change the order. Items above the gap sit on the left, the rest on the right. When the bar is full, the least important step aside.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            ) {
                List {
                    ForEach(order) { item in
                        HStack(spacing: 8) {
                            Image(systemName: "line.3.horizontal")
                                .foregroundColor(.secondary)
                            Image(systemName: item.symbol)
                                .frame(width: 20)
                                .foregroundColor(item == .gap ? .secondary : .accentColor)
                            if let isOn = binding(for: item) {
                                Toggle(item.title, isOn: isOn)
                            } else {
                                Text(item.title)
                                    .foregroundColor(item == .gap ? .secondary : .primary)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 2)
                    }
                    .onMove { from, to in
                        var items = order
                        items.move(fromOffsets: from, toOffset: to)
                        barOrder = BarItem.save(items)
                    }
                }
                .frame(height: CGFloat(order.count) * 28 + 12)
                Button("Reset the order") { barOrder = "" }
                    .disabled(barOrder.isEmpty)
            }

            Section(header: Text("Barkley")) {
                Picker("Robot shape", selection: $robotShape) {
                    ForEach(Mascot.Shape.allCases, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                Toggle("Let him hop, tilt and wiggle", isOn: $robotMoves)
                Toggle("Stroll along the bar when I step away", isOn: $robotWalks)
                    .disabled(!robotMoves)
                Toggle("Calmer on battery and in Low Power Mode: no swaying or breathing, to save energy", isOn: $calmOnBattery)
                    .disabled(!robotMoves)
                Toggle("Follow my finger, and giggle when I hold him", isOn: $robotTouch)
                Toggle("Sleepy late at night, a coffee in the morning", isOn: $timeOfDay)
            }

            Section(
                header: Text("Wardrobe"),
                footer: Text("Holidays and what's happening can swap a piece for a while; your look comes back afterwards.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            ) {
                HStack {
                    Spacer()
                    Image(nsImage: Mascot.image(.calm, look: look.wrappedValue, height: 56,
                                                shape: Mascot.Shape(rawValue: robotShape) ?? .wider, room: Mascot.moveRoom))
                        .padding(.vertical, 12)
                        .padding(.horizontal, 28)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.black))
                    Spacer()
                }
                TimelineView(.periodic(from: .now, by: 2)) { _ in
                    Text(actions.wearingNow())
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Picker("Hat", selection: look.hat) {
                    ForEach(Look.Hat.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("Glasses", selection: look.eyewear) {
                    ForEach(Look.Eyewear.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("By his ears", selection: look.sides) {
                    ForEach(Look.Sides.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("Neck", selection: look.neck) {
                    ForEach(Look.Neck.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("Face", selection: look.face) {
                    ForEach(Look.FaceExtra.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("Body", selection: look.body) {
                    ForEach(Look.BodyColour.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Eyes", selection: look.eyes) {
                    ForEach(Look.EyeColour.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    TextField("Sticker: any emoji", text: look.sticker)
                    Picker("", selection: look.stickerPlace) {
                        ForEach(Look.StickerPlace.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 150)
                    .disabled(look.wrappedValue.sticker.isEmpty)
                }
                HStack {
                    Button("Surprise me") { look.wrappedValue = .surprise() }
                    Button("Plain") { look.wrappedValue = .plain }
                }
                Toggle("A new surprise look every day", isOn: $dailySurprise)
            }

            Section(header: Text("Saved looks")) {
                HStack {
                    TextField("Name this look, e.g. Work or Party", text: $newLookName)
                    Button("Save") { saveLook() }
                        .disabled(newLookName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ForEach(SavedLook.list(from: savedJSON)) { saved in
                    HStack {
                        Image(nsImage: Mascot.image(.calm, look: saved.look, height: 22, shape: Mascot.Shape(rawValue: robotShape) ?? .wider))
                        Text(saved.name)
                        Spacer()
                        Button("Wear") { look.wrappedValue = saved.look }
                        Button("Delete") {
                            savedJSON = SavedLook.json(SavedLook.list(from: savedJSON).filter { $0.name != saved.name })
                        }
                    }
                }
            }

            Section(header: Text("Outfits for the day")) {
                Toggle("Holidays dress him: Christmas, Eid, Ramadan, 14 August, New Year, Halloween, Valentine's Day, birthdays and Friday sunglasses", isOn: $outfits)
                Toggle("Party hat on my birthday", isOn: Binding(
                    get: { !birthday.isEmpty },
                    set: { birthday = $0 ? Self.monthDay.string(from: Date()) : "" }
                ))
                .disabled(!outfits)
                if !birthday.isEmpty {
                    DatePicker("My birthday", selection: Binding(
                        get: { Self.monthDay.date(from: birthday).flatMap(Self.thisYear) ?? Date() },
                        set: { birthday = Self.monthDay.string(from: $0) }
                    ), displayedComponents: .date)
                    .disabled(!outfits)
                }
                Toggle("Dress for what's happening: headphones with music, a hard hat for builds, a detective hat for searches, a chef's hat when he's cooking, a sleep cap late at night", isOn: $reactiveOutfits)
            }

            Section(header: Text("Follow the app")) {
                Toggle("Follow the app I'm using and switch his outfit for it", isOn: $appOutfits)
                ForEach(Occasion.allCases.filter(\.isApp)) { occasion in
                    occasionPicker(occasion)
                        .disabled(!appOutfits)
                }
            }

            Section(
                header: Text("What Claude is doing"),
                footer: Text("My look or a saved look sets the whole outfit; Barkley's picks then add a piece or two. Where the app and Claude both pick, the app wins, except for Claude's done confetti. Holidays and the builds-and-searches outfits go on top.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            ) {
                Toggle("Dress for what Claude is doing: working, resting, done", isOn: $claudeOutfits)
                ForEach(Occasion.allCases.filter { !$0.isApp }) { occasion in
                    occasionPicker(occasion)
                        .disabled(!claudeOutfits)
                }
            }

            Section(header: Text("Claude Code")) {
                HStack {
                    Text(claudeConnected ? "Connected" : "Not connected")
                    Spacer()
                    Button(claudeConnected ? "Disconnect" : "Connect…") {
                        claudeConnected ? actions.disconnectClaude() : actions.connectClaude()
                        claudeConnected = actions.isClaudeConnected()
                    }
                }
                Toggle("Answer permission prompts and questions on the Touch Bar", isOn: $answerPermissions)
                Toggle("Continue, Yes and Stop buttons for Claude in Terminal or iTerm2 (asks for Automation)", isOn: $quickReplies)
                Toggle("Show its to-do list as progress (3/7)", isOn: $showProgress)
                Toggle("Show how full its context is", isOn: $showContext)
                Toggle("Look worried when a command fails", isOn: $showFailures)
            }

            Section(
                header: Text("App buttons"),
                footer: Text("Tap the app's icon for its buttons. Chrome's follow the site: video controls on YouTube, music controls and the song on YouTube Music. Docker Desktop's menu is your containers, to start and stop.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            ) {
                Toggle("Buttons for the app you're using", isOn: $appButtons)
                Toggle("Show them on the bar instead of in a menu behind the app's icon", isOn: $appButtonsInline)
                    .disabled(!appButtons)
            }

            Section(
                header: Text("Typing"),
                footer: Text("Suggestions follow only the word you're typing, in memory. Nothing is saved or sent, and password fields and terminals are left alone.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            ) {
                Toggle("Word suggestions while you type (asks for Input Monitoring)", isOn: $suggestions)
                Toggle("In Apple's apps, step aside for Apple's own suggestions", isOn: $appleSuggestions)
                    .disabled(!suggestions)
            }

            Section(header: Text("Focus timer")) {
                Picker("Length", selection: $focusMinutes) {
                    ForEach([15, 25, 50], id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(!showFocus)
            }

            Section(
                header: Text("Sounds"),
                footer: Text("Each list starts with Barkley's own sounds, then macOS's. A sound plays as you pick it. Sounds you add go in ~/Library/Sounds, where macOS's own sound pickers find them too.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            ) {
                Toggle("Play sounds", isOn: $sounds)
                ForEach(Sounds.Event.allCases) { event in
                    SoundPicker(event: event, names: soundNames)
                        .disabled(!sounds)
                }
                HStack {
                    Text("Volume")
                    Image(systemName: "speaker.fill").foregroundColor(.secondary)
                    Slider(value: $soundVolume, in: 0.05...1)
                    Image(systemName: "speaker.wave.3.fill").foregroundColor(.secondary)
                }
                .disabled(!sounds)
                Button("Add your own sound…", action: addSound)
            }

            Section(header: Text("Haptics")) {
                Toggle("Click the trackpad when you tap", isOn: $haptics)
                Picker("Strength", selection: $hapticStrength) {
                    ForEach(Haptics.Strength.allCases, id: \.rawValue) { level in
                        Text(level.title).tag(Int(level.rawValue))
                    }
                }
                .pickerStyle(.segmented)
                .disabled(!haptics)
                Button("Test", action: actions.testHaptic)
                    .disabled(!haptics)
            }

            if LoginItem.isSupported {
                Section(header: Text("General")) {
                    Toggle("Open Barkley at login", isOn: Binding(
                        get: { openAtLogin },
                        set: { openAtLogin = LoginItem.set($0) }
                    ))
                }
            }
        }
        .modifier(GroupedStyle())
        .frame(minWidth: 500, idealWidth: 560, maxWidth: .infinity, minHeight: 420, idealHeight: 760, maxHeight: .infinity)
        .onAppear { claudeConnected = actions.isClaudeConnected() }
    }

    private func addSound() {
        let panel = NSOpenPanel()
        panel.title = "Add a sound"
        panel.message = "Pick a short sound: AIFF, WAV, CAF, M4A or MP3."
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let file = panel.url else { return }
        if let name = try? Sounds.add(file) {
            soundNames = Sounds.available()
            Sounds.shared.preview(name)
        }
    }

    /// Your look, saved in Settings as JSON.
    private var look: Binding<Look> {
        Binding(get: { Look.from(json: lookJSON) }, set: { lookJSON = $0.json })
    }

    /// A row choosing what he wears for one app type or moment.
    private func occasionPicker(_ occasion: Occasion) -> some View {
        Picker(selection: choice(for: occasion)) {
            Text("Barkley's pick: \(occasion.pickDescription)").tag(Occasion.Choice.barkleysPick.stored)
            Text("Nothing").tag(Occasion.Choice.nothing.stored)
            Text("My look").tag(Occasion.Choice.myLook.stored)
            ForEach(SavedLook.list(from: savedJSON)) { saved in
                Text(saved.name).tag(Occasion.Choice.saved(saved.name).stored)
            }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(occasion.title)
                Text(occasion.examples).font(.caption).foregroundColor(.secondary)
            }
        }
    }

    /// Your choice for an occasion, kept in Settings as a small JSON table.
    private func choice(for occasion: Occasion) -> Binding<String> {
        func table() -> [String: String] {
            (try? JSONDecoder().decode([String: String].self, from: Data(occasionJSON.utf8))) ?? [:]
        }
        return Binding(
            get: { Occasion.Choice(table()[occasion.rawValue]).stored },
            set: { value in
                var all = table()
                all[occasion.rawValue] = value
                occasionJSON = (try? JSONEncoder().encode(all)).map { String(decoding: $0, as: UTF8.self) } ?? ""
            }
        )
    }

    private func saveLook() {
        let name = newLookName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        var saved = SavedLook.list(from: savedJSON).filter { $0.name != name }
        saved.append(SavedLook(name: name, look: look.wrappedValue))
        savedJSON = SavedLook.json(saved)
        newLookName = ""
    }

    /// The switch for a row of the Touch Bar list; Barkley and the gap have none.
    private func binding(for item: BarItem) -> Binding<Bool>? {
        switch item {
        case .escape: return $showEscape
        case .barkley, .gap: return nil
        case .meeting: return $showMeeting
        case .app: return $showApp
        case .music: return $showNowPlaying
        case .focus: return $showFocus
        case .doNotDisturb: return $showDoNotDisturb
        case .git: return $showGit
        case .checks: return $showCI
        case .docker: return $showDocker
        case .servers: return $showServers
        case .clipboard: return $showClipboard
        case .emoji: return $showEmoji
        case .cpu: return $showCPU
        case .battery: return $showBattery
        case .clock: return $showClock
        case .controls: return $coverControlStrip
        }
    }
}

private extension SettingsView {
    static let monthDay: DateFormatter = {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "MM-dd"
        return format
    }()

    /// "MM-dd" parses to the year 2000; show it in this year instead.
    static func thisYear(_ date: Date) -> Date? {
        let calendar = Calendar.current
        var parts = calendar.dateComponents([.month, .day], from: date)
        parts.year = calendar.component(.year, from: Date())
        return calendar.date(from: parts)
    }
}

/// Chooses the sound for one moment, and plays it as you pick it.
private struct SoundPicker: View {
    let event: Sounds.Event
    let names: [String]
    @AppStorage private var name: String

    init(event: Sounds.Event, names: [String]) {
        self.event = event
        self.names = names
        _name = AppStorage(wrappedValue: event.defaultSound, event.settingsKey)
    }

    var body: some View {
        HStack {
            Picker(event.title, selection: $name) {
                Text(Sounds.none).tag(Sounds.none)
                Divider()
                ForEach(UISounds.all, id: \.id) { Text($0.title).tag($0.id) }
                Divider()
                ForEach(names, id: \.self) { Text($0).tag($0) }
            }
            .onChange(of: name) { Sounds.shared.preview($0) }
            Button {
                Sounds.shared.preview(name)
            } label: {
                Image(systemName: "play.fill")
            }
            .help("Play")
            .disabled(name == Sounds.none)
        }
    }
}

private struct GroupedStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 13, *) {
            content.formStyle(.grouped)
        } else {
            content.padding(20)
        }
    }
}
