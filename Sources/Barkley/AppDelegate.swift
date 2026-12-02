import AppKit
import os

let log = Logger(subsystem: "io.github.abdulbaxit.barkley", category: "app")

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let bar = BarController()
    private let hub = ClaudeHub()
    private let server = HookServer()
    private let pet = Pet()
    private let focus = FocusTimer()
    private let docker = DockerMonitor()
    private let servers = ServersMonitor()
    private let ci = CIMonitor()
    private let meetings = MeetingMonitor()
    private var askingForCalendar = false
    private let typing = TypingWatcher()
    private var suggestions: [Suggestions.Suggestion] = []
    private var typingEnds: DispatchWorkItem?
    /// Closes the suggestion bar shortly after it runs out of words, without flickering
    /// between keystrokes.
    private var emptyEnds: DispatchWorkItem?
    /// Barkley stepped aside so an Apple app's own suggestions show.
    private var steppedAside = false
    /// Counts the seconds up while Claude works, like Claude Code's own timer.
    private var turnTimer: Timer?
    private var turnTicks = 0
    /// Nobody can see the Touch Bar (see `updateQuiet`).
    private var isQuiet = false
    private var displayAsleep = false
    private var screenLocked = false

    /// Apps whose own Touch Bar has Apple's typing suggestions.
    private static let appleSuggestionApps: Set<String> = [
        "com.apple.Notes", "com.apple.mail", "com.apple.Safari", "com.apple.MobileSMS", "com.apple.TextEdit",
        "com.apple.iWork.Pages", "com.apple.iWork.Keynote", "com.apple.iWork.Numbers", "com.apple.reminders",
    ]
    /// Typing here is commands and code, not words.
    private static let noSuggestionApps: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable",
    ]
    private lazy var demo = Demo(hub: hub)
    /// `--showcase` plays the demo by itself, for recording, and ignores real Claude Code sessions.
    private let showcase = CommandLine.arguments.contains("--showcase")
    private lazy var settingsWindow = SettingsWindowController(actions: SettingsActions(
        isClaudeConnected: { ClaudeSetup.isInstalled },
        connectClaude: { [weak self] in self?.connectClaude() },
        disconnectClaude: { [weak self] in self?.disconnectClaude() },
        testHaptic: { Haptics.shared.tap() },
        wearingNow: { [weak self] in self?.wearingNow ?? "" }
    ))
    private var statusItem: NSStatusItem!
    private var answerPermissions = true

    func applicationDidFinishLaunching(_ notification: Notification) {
        Settings.register()
        ClaudeSetup.refreshScript()
        answerPermissions = Settings.answerPermissions
        applySettings()
        NotificationCenter.default.addObserver(
            self, selector: #selector(settingsChanged), name: UserDefaults.didChangeNotification, object: nil)

        hub.onChange = { [weak self] in self?.render() }
        hub.onAttention = {
            Haptics.shared.alert()
            Sounds.shared.play(.needsYou)
        }
        hub.onFinished = { [weak self] in
            Haptics.shared.done()
            Sounds.shared.play(.finished)
            self?.pet.react(.celebrate)
        }
        bar.onDecision = { [weak self] decision in self?.hub.decide(decision) }
        bar.onOpenSession = { [weak self] in self?.openSession() }
        bar.onFocusTap = { [weak self] in self?.focus.toggle() }
        bar.onDockerToggle = { [weak self] container in self?.docker.toggle(container) }
        bar.onQuickReply = { [weak self] message in self?.quickReply(message) }
        bar.onNeedsRender = { [weak self] in self?.render() }
        bar.doNotDisturb.onMissingShortcut = { [weak self] in self?.explainDoNotDisturb() }
        setUpWidgets()
        setUpSuggestions()
        watchTheScreen()

        server.onReady = { [weak self] port in
            guard let self else { return }
            ClaudeSetup.writeConnection(port: port, token: self.server.token)
            log.info("Listening for Claude Code on 127.0.0.1:\(port)")
        }
        server.onEvent = { [weak self] event, host in
            guard self?.showcase == false else { return }
            self?.hub.receive(event, host: host)
        }
        server.onPermission = { [weak self] event, host, reply in
            guard let self, Settings.answerPermissions, !self.showcase else {
                reply(nil)
                return {}
            }
            return self.hub.receivePermission(event, host: host, reply: reply)
        }
        do {
            try server.start()
        } catch {
            log.error("Couldn't start the hook server: \(error.localizedDescription)")
        }

        setUpMenu()
        bar.install()
        if !PrivateTouchBar.isAvailable { log.error("This Mac's Touch Bar API isn't available") }
        render()
        if Settings.timeOfDay, Outfits.isMorning() { bar.wakeUp(animated: false) }
        if CommandLine.arguments.contains("--settings") { showSettings() }
        if showcase {
            demo.showcase = true
            demo.tapBarkley = { [weak self] in self?.bar.tapForDemo() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.playDemo() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        ClaudeSetup.clearConnection()
        bar.remove()
    }

    // MARK: Widgets

    private func setUpWidgets() {
        pet.onChange = { [weak self] in
            self?.updateQuiet()
            self?.render()
        }
        pet.onWake = { [weak self] slept in
            // A proper night's sleep, or at least a long break, ends with a stretch and a coffee.
            if Settings.timeOfDay, Outfits.isMorning(), slept >= 20 * 60 { self?.bar.wakeUp(animated: true) }
        }
        pet.start()

        focus.onChange = { [weak self] in
            guard let self else { return }
            self.bar.showFocus(self.focus)
        }
        focus.onFinished = { [weak self] in
            Haptics.shared.alert()
            self?.pet.react(.celebrate, for: 6)
        }
        bar.showFocus(focus)

        docker.onChange = { [weak self] in
            guard let self else { return }
            self.bar.showDocker(self.docker.state)
        }
        servers.onChange = { [weak self] in
            guard let self else { return }
            self.bar.showServers(self.servers.servers)
        }
        ci.onChange = { [weak self] in
            guard let self else { return }
            self.bar.showPullRequest(self.ci.pullRequest)
        }
        ci.onFinished = { [weak self] outcome in
            if outcome == .passing {
                Haptics.shared.done()
                self?.pet.react(.celebrate)
            } else {
                Haptics.shared.alert()
                self?.pet.react(.sad)
            }
        }
        ci.directory = Settings.lastProjectDirectory
        meetings.onChange = { [weak self] in
            guard let self else { return }
            self.bar.showMeeting(self.meetings.next)
        }
        meetings.onStartingSoon = { Haptics.shared.alert() }
    }

    private func applyWidgetSettings() {
        focus.minutes = Settings.focusMinutes
        // While nobody can see the bar, the widgets that run commands every few seconds rest.
        if Settings.showGit, !isQuiet { bar.git.start() } else { bar.git.stop() }
        if Settings.showNowPlaying, !isQuiet { bar.nowPlaying.start() } else { bar.nowPlaying.stop() }
        if Settings.showClipboard { bar.clipboard.start() } else { bar.clipboard.stop() }
        updateDocker()
        if Settings.showServers, !isQuiet { servers.start() } else { servers.stop() }
        if Settings.showCI && ci.isInstalled { ci.start() } else { ci.stop() }

        guard Settings.showMeeting else { return meetings.stop() }
        if MeetingMonitor.isAuthorized {
            meetings.start()
        } else if !askingForCalendar {
            askingForCalendar = true
            NSApp.activate(ignoringOtherApps: true)
            meetings.requestAccess { [weak self] granted in
                self?.askingForCalendar = false
                if granted {
                    self?.meetings.start()
                } else {
                    Settings.showMeeting = false
                }
            }
        }
    }

    // MARK: Settings

    @objc private func settingsChanged() {
        DispatchQueue.main.async {
            self.applySettings()
            self.render()
        }
    }

    private func applySettings() {
        Haptics.shared.enabled = Settings.haptics
        Haptics.shared.strength = Settings.hapticStrength
        Sounds.shared.enabled = Settings.sounds
        Sounds.shared.volume = Settings.soundVolume
        if Mascot.shape != Settings.robotShape {
            Mascot.shape = Settings.robotShape
            bar.refreshMascot()
            render()
        }
        bar.movesBody = Settings.robotMoves
        bar.options = BarController.Options(
            coversControlStrip: Settings.coverControlStrip,
            appButtons: Settings.appButtons,
            cpu: Settings.showCPU,
            battery: Settings.showBattery,
            clock: Settings.showClock,
            focus: Settings.showFocus,
            docker: Settings.showDocker,
            servers: Settings.showServers,
            ci: Settings.showCI,
            meeting: Settings.showMeeting,
            appButtonsInline: Settings.appButtonsInline,
            git: Settings.showGit,
            music: Settings.showNowPlaying,
            clipboard: Settings.showClipboard,
            emoji: Settings.showEmoji,
            doNotDisturb: Settings.showDoNotDisturb,
            quickReplies: Settings.quickReplies,
            escape: Settings.showEscape,
            app: Settings.showApp,
            order: Settings.barOrder,
            walks: Settings.robotWalks && Settings.robotMoves,
            timeOfDay: Settings.timeOfDay,
            touch: Settings.robotTouch,
            progress: Settings.showProgress,
            context: Settings.showContext,
            failures: Settings.showFailures,
            calmOnBattery: Settings.calmOnBattery
        )
        applyWidgetSettings()
        if Settings.suggestions {
            typing.start()
        } else {
            typing.stop()
            stopTyping()
        }
        // The PermissionRequest hook is only installed while answering on the Touch Bar is on.
        if Settings.answerPermissions != answerPermissions {
            answerPermissions = Settings.answerPermissions
            if ClaudeSetup.isInstalled {
                do {
                    try ClaudeSetup.install(answerPermissions: answerPermissions)
                } catch {
                    alert("Couldn't update Claude Code's settings", error.localizedDescription)
                }
            }
        }
    }

    // MARK: Saving power

    private func watchTheScreen() {
        let workspace = NSWorkspace.shared.notificationCenter
        let screen: [(NSNotification.Name, Bool)] = [
            (NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false),
        ]
        for (name, asleep) in screen {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.displayAsleep = asleep
                self?.updateQuiet()
            }
        }
        // Locked, or another user switched in.
        let locks: [(NSNotification.Name, NotificationCenter, Bool)] = [
            (NSNotification.Name("com.apple.screenIsLocked"), DistributedNotificationCenter.default(), true),
            (NSNotification.Name("com.apple.screenIsUnlocked"), DistributedNotificationCenter.default(), false),
            (NSWorkspace.sessionDidResignActiveNotification, workspace, true),
            (NSWorkspace.sessionDidBecomeActiveNotification, workspace, false),
        ]
        for (name, center, locked) in locks {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.screenLocked = locked
                self?.updateQuiet()
            }
        }
    }

    /// Quiet when the display is asleep, the screen is locked, or you've been away for a minute
    /// (when the Touch Bar dims). Barkley stops animating and the busier widgets rest; everything
    /// catches up the moment you're back.
    private func updateQuiet() {
        let quiet = displayAsleep || screenLocked || pet.isAway
        guard quiet != isQuiet else { return }
        isQuiet = quiet
        log.info("Quiet: \(quiet, privacy: .public)")
        bar.isQuiet = quiet
        applyWidgetSettings()
        updateDocker()
        if !quiet {
            hub.readActiveTranscripts()
            render()
        }
    }

    // MARK: Word suggestions

    private func setUpSuggestions() {
        typing.onTyping = { [weak self] current, previous in
            self?.typed { Suggestions.make(current: current, previous: previous) }
        }
        typing.onTextFieldFocused = { [weak self] in
            self?.typed { Suggestions.starters }
        }
        bar.onSuggestion = { [weak self] index in self?.useSuggestion(index) }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appSwitched), name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    private func typed(_ make: () -> [Suggestions.Suggestion]) {
        let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        guard Settings.suggestions, !Self.noSuggestionApps.contains(app), hub.currentRequest == nil else { return }
        keepTyping()
        if Settings.appleSuggestions, Self.appleSuggestionApps.contains(app) {
            if bar.isShown, !steppedAside {
                steppedAside = true
                bar.hide()
            }
            return
        }
        suggestions = make()
        showSuggestions()
    }

    private func showSuggestions() {
        bar.showSuggestions(suggestions.map(\.label))
        if suggestions.isEmpty {
            guard emptyEnds == nil else { return }
            let end = DispatchWorkItem { [weak self] in
                self?.emptyEnds = nil
                self?.bar.endTyping()
            }
            emptyEnds = end
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: end)
        } else {
            emptyEnds?.cancel()
            emptyEnds = nil
        }
    }

    /// Typing mode ends a few seconds after the last key.
    private func keepTyping() {
        typingEnds?.cancel()
        let end = DispatchWorkItem { [weak self] in self?.stopTyping() }
        typingEnds = end
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: end)
    }

    private func stopTyping() {
        typingEnds?.cancel()
        emptyEnds?.cancel()
        emptyEnds = nil
        suggestions = []
        bar.endTyping()
        if steppedAside {
            steppedAside = false
            bar.show()
        }
    }

    @objc private func appSwitched() {
        if steppedAside || !suggestions.isEmpty { stopTyping() }
        updateDocker()
    }

    /// Docker is checked for its widget, and while Docker Desktop is in front so its menu can
    /// list your containers.
    private func updateDocker() {
        let dockerInFront = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.docker.docker"
        if docker.isInstalled, !isQuiet, Settings.showDocker || dockerInFront {
            docker.start()
        } else {
            docker.stop()
        }
    }

    private func useSuggestion(_ index: Int) {
        guard suggestions.indices.contains(index) else { return }
        let suggestion = suggestions[index]
        if Keyboard.type(suggestion.text, deleting: suggestion.replacing) {
            typing.didType(word: suggestion.label)
        }
        suggestions = []
        showSuggestions()
        keepTyping()
    }

    // MARK: Companion

    private func render() {
        let request = hub.currentRequest
        if request != nil, steppedAside || !suggestions.isEmpty { stopTyping() }
        let session = request.flatMap { hub.sessions[$0.sessionID] } ?? hub.headline
        bar.look = currentLook(for: session)
        bar.render(session, request: request, otherSessions: max(0, hub.sessions.count - 1), pet: pet)

        let working = hub.sessions.values.contains { $0.turnStarted != nil }
        if working, turnTimer == nil {
            turnTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                // The running timer and Claude's latest line only matter while someone can see them.
                guard let self, !self.isQuiet else { return }
                self.turnTicks += 1
                if self.turnTicks % 3 == 0 { self.hub.readActiveTranscripts() }
                self.render()
            }
            turnTimer?.tolerance = 0.1
        } else if !working {
            turnTimer?.invalidate()
            turnTimer = nil
        }
        if let directory = session?.directory, directory != ci.directory {
            ci.directory = directory
            Settings.lastProjectDirectory = directory
        }
        bar.git.directory = session?.directory ?? Settings.lastProjectDirectory
        statusItem?.button?.image = Mascot.image(session?.phase == .needsYou ? .alert : .calm, height: 16)
    }

    /// Your look (or today's surprise), dressed for the app you're in and what Claude is doing,
    /// then a holiday, then whatever's happening right now.
    private func currentLook(for session: ClaudeHub.Session?) -> Look {
        var look = Settings.look
        if Settings.dailySurprise {
            let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
            look = Look.surprise(seed: UInt64(day))
        }
        // Why he's wearing what he's wearing, for Settings.
        var reasons: [String] = []
        func note(_ before: Look, _ after: Look, _ reason: String) {
            let added = after.pieces(addedOver: before)
            if !added.isEmpty { reasons.append(added.joined(separator: " and ") + ", because " + reason) }
        }

        let app = Settings.appOutfits ? Occasion.app(for: bar.frontAppContext) : nil
        let claude = Settings.claudeOutfits ? Occasion.claude(session?.phase) : nil
        if app != nil || claude != nil {
            let dress = { (app: Occasion?, claude: Occasion?) in
                Wardrobe.dressForTheMoment(look, app: app, claude: claude, choices: Settings.occasionLooks,
                                           mine: Settings.look, saved: Settings.savedLooks)
            }
            let forClaude = dress(nil, claude)
            let forBoth = dress(app, claude)
            if let claude {
                let why = claude == .working ? "Claude is working" : claude == .done ? "Claude just finished" : "Claude is resting"
                note(look, forClaude, why + " (What Claude is doing)")
            }
            if app != nil { note(forClaude, forBoth, "you're in \(bar.frontAppContext?.name ?? "this app") (Follow the app)") }
            look = forBoth
        }
        if Settings.outfits, let holiday = Wardrobe.holiday(birthday: Settings.birthday) {
            let before = look
            look = look.wearing(holiday)
            note(before, look, "it's a special day (Outfits for the day)")
        }
        if Settings.reactiveOutfits {
            let busy = session?.phase == .working || session?.phase == .thinking
            let moment = Wardrobe.Moment(
                musicPlaying: bar.isMusicPlaying,
                claudeTool: session?.phase == .working ? session?.tool : nil,
                claudeCommand: session?.phase == .working ? session?.command : nil,
                claudeVerb: busy ? session?.verb : nil,
                lateNight: Settings.timeOfDay && Outfits.isLateNight()
            )
            if let change = Wardrobe.reaction(to: moment) {
                let before = look
                look = look.wearing(change)
                note(before, look, "of what's happening: music, a build, a search or the time (Dress for what's happening)")
            }
        }
        wearingNow = reasons.isEmpty
            ? "Right now he's wearing just your look."
            : "Right now he's also wearing " + reasons.joined(separator: "; ") + "."
        return look
    }

    /// What he's wearing on top of your look, and why, for the Wardrobe in Settings.
    private var wearingNow = ""

    /// Types a quick reply into the terminal tab the shown session runs in.
    private func quickReply(_ message: QuickReply.Message) {
        guard let session = hub.headline, let host = session.host, let tty = session.tty else { return }
        QuickReply.send(message, host: host, tty: tty) { sent in
            if !sent { Haptics.shared.alert() }
        }
    }

    private func explainDoNotDisturb() {
        let explain = NSAlert()
        explain.messageText = "Make a Shortcut for Do Not Disturb"
        explain.informativeText = """
        macOS doesn't let apps switch Focus modes themselves, so Barkley runs a Shortcut for it.

        In Shortcuts, make a new shortcut named "\(DoNotDisturbWidget.shortcutName)" with one action: \
        Set Focus → Do Not Disturb → Toggle. Then tap the moon again.
        """
        explain.addButton(withTitle: "Open Shortcuts")
        explain.addButton(withTitle: "Later")
        NSApp.activate(ignoringOtherApps: true)
        if explain.runModal() == .alertFirstButtonReturn, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.shortcuts") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Brings forward the app the shown session runs in, e.g. the terminal or editor.
    private func openSession() {
        let session = hub.currentRequest.flatMap { hub.sessions[$0.sessionID] } ?? hub.headline
        guard let host = session?.host,
              let app = NSRunningApplication.runningApplications(withBundleIdentifier: host).first else { return }
        if #available(macOS 14, *) {
            app.activate()
        } else {
            app.activate(options: .activateIgnoringOtherApps)
        }
    }

    // MARK: Menu

    private func setUpMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = Mascot.image(.calm, height: 16)
        statusItem.button?.toolTip = "Barkley"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if !PrivateTouchBar.isAvailable {
            menu.addItem(disabled("This Mac has no Touch Bar"))
            menu.addItem(.separator())
        }
        menu.addItem(item("Show on Touch Bar", #selector(toggleShown), on: bar.isShown))
        menu.addItem(item("Haptic feedback", #selector(toggleHaptics), on: Settings.haptics))
        if !Haptics.shared.isAvailable { menu.addItem(disabled("No trackpad haptics found")) }
        menu.addItem(.separator())

        if ClaudeSetup.needsUpdate {
            menu.addItem(item("Update Claude Code Connection…", #selector(updateClaude)))
        }
        if ClaudeSetup.isInstalled {
            menu.addItem(item("Disconnect Claude Code", #selector(disconnectClaude)))
        } else {
            menu.addItem(item("Connect Claude Code…", #selector(connectClaude)))
        }
        menu.addItem(item("Play demo", #selector(playDemo)))
        menu.addItem(outfitMenu())
        menu.addItem(.separator())

        menu.addItem(item(focus.state == .idle ? "Start focus timer" : "Stop focus timer", #selector(toggleFocusTimer)))
        menu.addItem(.separator())

        let settings = item("Settings…", #selector(showSettings))
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(item("About Barkley", #selector(showAbout)))
        menu.addItem(NSMenuItem(title: "Quit Barkley", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func item(_ title: String, _ action: Selector, on: Bool? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        if let on { item.state = on ? .on : .off }
        return item
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    @objc private func toggleShown() {
        bar.isShown ? bar.hide() : bar.show()
    }

    @objc private func toggleHaptics() {
        Settings.haptics.toggle()
        applySettings()
        Haptics.shared.tap()
    }

    @objc private func toggleFocusTimer() {
        focus.state == .idle ? focus.toggle() : focus.stop()
    }

    @objc private func showSettings() {
        settingsWindow.show()
    }

    @objc private func connectClaude() {
        let confirm = NSAlert()
        confirm.messageText = "Connect Claude Code to Barkley?"
        confirm.informativeText = """
        Barkley will add hooks to ~/.claude/settings.json so Claude Code can tell it what it's doing. \
        A backup of the file is saved next to it first.

        When "Answer permission prompts on the Touch Bar" is on, permission prompts wait for your \
        answer on the Touch Bar for up to two minutes; tap ↩︎ to answer in Claude Code instead.
        """
        confirm.addButton(withTitle: "Connect")
        confirm.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard confirm.runModal() == .alertFirstButtonReturn else { return }

        do {
            let backup = try ClaudeSetup.install(answerPermissions: Settings.answerPermissions)
            let saved = backup.map { "\n\nBackup: \($0.path)" } ?? ""
            alert("Claude Code is connected", "Start a new Claude Code session and Barkley will follow along.\(saved)")
        } catch {
            alert("Couldn't connect Claude Code", error.localizedDescription)
        }
    }

    /// Adds the hooks a newer Barkley listens for, like failed commands and to-do lists.
    @objc private func updateClaude() {
        do {
            let backup = try ClaudeSetup.install(answerPermissions: Settings.answerPermissions)
            let saved = backup.map { "\n\nBackup: \($0.path)" } ?? ""
            alert("Claude Code connection updated", "New Claude Code sessions will tell Barkley about failed commands and to-do lists too.\(saved)")
        } catch {
            alert("Couldn't update Claude Code's settings", error.localizedDescription)
        }
    }

    @objc private func disconnectClaude() {
        do {
            try ClaudeSetup.uninstall()
        } catch {
            alert("Couldn't disconnect Claude Code", error.localizedDescription)
        }
    }

    private func outfitMenu() -> NSMenuItem {
        let outfits = NSMenu()
        outfits.addItem(item("Follow the app", #selector(toggleFollowApp), on: Settings.appOutfits))
        outfits.addItem(.separator())
        for (index, saved) in Settings.savedLooks.enumerated() {
            let wear = item(saved.name, #selector(wearSavedLook(_:)), on: saved.look == Settings.look)
            wear.tag = index
            outfits.addItem(wear)
        }
        if !Settings.savedLooks.isEmpty { outfits.addItem(.separator()) }
        outfits.addItem(item("Surprise me", #selector(surpriseLook)))
        outfits.addItem(item("Plain", #selector(plainLook)))
        outfits.addItem(.separator())
        outfits.addItem(item("Wardrobe…", #selector(showSettings)))
        let outfit = NSMenuItem(title: "Outfit", action: nil, keyEquivalent: "")
        outfit.submenu = outfits
        return outfit
    }

    @objc private func wearSavedLook(_ sender: NSMenuItem) {
        let saved = Settings.savedLooks
        guard saved.indices.contains(sender.tag) else { return }
        Settings.look = saved[sender.tag].look
    }

    @objc private func surpriseLook() { Settings.look = .surprise() }
    @objc private func toggleFollowApp() { Settings.appOutfits.toggle() }
    @objc private func plainLook() { Settings.look = .plain }

    @objc private func playDemo() {
        if !bar.isShown { bar.show() }
        demo.play()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(string: "A tiny companion that lives on your Touch Bar.\nInspired by MTMR, Pock and HapticKey."),
        ])
    }

    private func alert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
