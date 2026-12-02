import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsActions {
    let isClaudeConnected: () -> Bool
    let connectClaude: () -> Void
    let disconnectClaude: () -> Void
    let testHaptic: () -> Void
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
                Toggle("Seasonal outfits (Santa hat in December, party hats, Friday sunglasses)", isOn: $outfits)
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
