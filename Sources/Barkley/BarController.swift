import AppKit

/// Barkley's bar, left to right: Esc, Barkley and Claude Code, your next meeting, the app you're
/// using with a few buttons for it, then the focus timer, CI, Docker, local servers, CPU,
/// battery and the time. When space runs out the least useful go first (see `priority`).
final class BarController: NSObject, NSTouchBarDelegate, NSCandidateListTouchBarItemDelegate {
    struct Options: Equatable {
        var coversControlStrip = false
        var appButtons = true
        var cpu = true
        var battery = true
        var clock = true
        var focus = true
        var docker = true
        var servers = true
        var ci = true
        var meeting = false
        /// Show the app's buttons on the bar itself, rather than behind its icon.
        var appButtonsInline = false
        var git = true
        var music = true
        var clipboard = true
        var emoji = true
        var doNotDisturb = true
        /// Continue, Yes and Stop buttons for Claude Code in Terminal or iTerm2.
        var quickReplies = true
        var escape = true
        var app = true
        /// The order of the bar, from Settings.
        var order = BarItem.allCases
        // Barkley's habits.
        var walks = true
        var timeOfDay = true
        var touch = true
        // What he shows about Claude Code.
        var progress = true
        var context = true
        var failures = true
        /// No swaying or breathing on battery or in Low Power Mode.
        var calmOnBattery = true
    }

    static let trayID = id("tray")
    private static let escapeID = id("escape")
    private static let companionID = id("companion")
    private static let meetingID = id("meeting")
    private static let appID = id("app")
    private static let focusID = id("focus")
    private static let ciID = id("ci")
    private static let dockerID = id("docker")
    private static let serversID = id("servers")
    private static let cpuID = id("cpu")
    private static let batteryID = id("battery")
    private static let clockID = id("clock")
    private static let controlsID = id("controls")
    private static let gitID = id("git")
    private static let musicID = id("music")
    private static let clipboardID = id("clipboard")
    private static let emojiID = id("emoji")
    private static let doNotDisturbID = id("dnd")

    private static func id(_ name: String) -> NSTouchBarItem.Identifier {
        NSTouchBarItem.Identifier("io.github.abdulbaxit.barkley." + name)
    }

    private static func priority(_ value: Float) -> NSTouchBarItem.Priority {
        NSTouchBarItem.Priority(rawValue: value)
    }

    var options = Options() {
        didSet { if options != oldValue { optionsChanged(from: oldValue) } }
    }
    var onDecision: ((ClaudeHub.Decision) -> Void)?
    var onOpenSession: (() -> Void)?
    var onFocusTap: (() -> Void)?
    var onDockerToggle: ((DockerMonitor.Container) -> Void)?
    var onQuickReply: ((QuickReply.Message) -> Void)?
    /// Asks for `render` again, e.g. once he's back from a stroll and the status can show.
    var onNeedsRender: (() -> Void)?
    private(set) var isShown = false

    // Widgets that look after themselves; the app delegate starts and stops them.
    let git = GitWidget()
    let nowPlaying = NowPlayingWidget()
    let clipboard = ClipboardWidget()
    let emoji = EmojiWidget()
    let doNotDisturb = DoNotDisturbWidget()
    let levels = LevelControls()

    /// What he's wearing right now (see `Wardrobe`).
    var look: Look = .plain {
        didSet { if look != oldValue { drawMascot() } }
    }

    /// The app in front, and for a browser its window's title.
    var frontAppContext: AppActions.Context? { appContext }

    /// Music is playing in Music or Spotify, or YouTube Music shows a song.
    var isMusicPlaying: Bool {
        nowPlaying.track?.isPlaying == true || appContext.flatMap(AppActions.caption(for:)) != nil
    }

    private let touchBar = NSTouchBar()

    // Companion
    private let mascot = MascotView()
    /// Barkley stands in a lane that widens when he goes for a stroll.
    private let lane = NSView()
    private lazy var laneExtra = lane.widthAnchor.constraint(equalTo: mascot.widthAnchor)
    private lazy var mascotX = mascot.leadingAnchor.constraint(equalTo: lane.leadingAnchor)
    private let gauge = ContextGauge()
    /// The options of a question Claude is asking.
    private let optionsRow = NSStackView()
    private var questionKey: String?
    private let repliesRow = NSStackView()
    private lazy var continueReply = button("Continue", color: nil, action: #selector(continueTapped))
    private lazy var yesReply = button("Yes", color: nil, action: #selector(yesTapped))
    private lazy var stopReply: NSButton = {
        let button = self.button("Stop", color: NSColor.systemRed.withAlphaComponent(0.6), action: #selector(stopTapped))
        setSymbol("stop.fill", on: button, description: "Stop Claude (Esc)")
        return button
    }()
    private var showsReplies = false
    private let badge = NSTextField(labelWithString: "")
    private let hostButton = NSButton()
    private let status = NSTextField(labelWithString: "")
    private lazy var statusWidth = status.widthAnchor.constraint(lessThanOrEqualToConstant: 300)
    private lazy var allow = button("Allow", color: .systemGreen, action: #selector(allowTapped))
    private lazy var always = button("Always", color: NSColor.systemGreen.withAlphaComponent(0.5), action: #selector(alwaysTapped))
    private lazy var deny = button("Deny", color: .systemRed, action: #selector(denyTapped))
    private lazy var inClaude: NSButton = {
        let button = self.button("In Claude", color: nil, action: #selector(inClaudeTapped))
        setSymbol("arrowshape.turn.up.left", on: button, description: "Answer in Claude Code")
        return button
    }()
    private var asking = false
    private var mascotLook: (mood: Mascot.Mood, animation: Animation)?
    private var animationTimer: Timer?

    private enum Animation {
        case none, wag, bounce
    }

    // The app you're using
    private let appButton = NSButton()
    private let appRow = NSStackView()
    private var appActions: [AppAction] = []
    private var appName = "the app"
    private var frontApp: NSRunningApplication?
    private var appContext: AppActions.Context?
    /// What the app's row was last built from, so it's only rebuilt when that changes.
    private var appRowKey = ""
    /// The song on YouTube Music, and the like.
    private let appCaption = NSTextField(labelWithString: "")

    // Widgets
    private let meetingLabel = NSTextField(labelWithString: "")
    private lazy var joinButton = button("Join", color: .systemBlue, action: #selector(joinTapped))
    private var meeting: MeetingMonitor.Meeting?
    private let focusButton = ProgressButton()
    private lazy var focusWidth = focusButton.widthAnchor.constraint(equalToConstant: 50)
    private var focusRunning = false
    private let ciButton = NSButton()
    private var pullRequest: CIMonitor.PullRequest?
    private let dockerButton = NSButton()
    private var docker: DockerMonitor.State = .unknown
    private let serversButton = NSButton()
    private var servers: [ServersMonitor.Server] = []
    private var detail: DetailBar?
    private var detailKind: DetailKind?

    private enum DetailKind {
        case app, docker, servers, widget
    }

    // Word suggestions while typing
    private static let suggestionsID = id("suggestions")
    private let suggestionsItem = NSCandidateListTouchBarItem<NSString>(identifier: suggestionsID)
    private var isTyping = false
    var onSuggestion: ((Int) -> Void)?

    // Stats
    private let cpu = NSTextField(labelWithString: "")
    private let battery = NSTextField(labelWithString: "")
    private let clock = NSTextField(labelWithString: "")
    private let cpuMeter = CPUMeter()
    private let clockFormat = DateFormatter()
    private var statsTimer: Timer?

    override init() {
        super.init()
        touchBar.delegate = self
        clockFormat.setLocalizedDateFormatFromTemplate("jmm")
        _ = cpuMeter.percent()
        configureViews()
        updateLayout()
    }

    // MARK: Showing the bar

    func install() {
        guard PrivateTouchBar.isAvailable else { return }
        PrivateTouchBar.showCloseBox(false)

        let tray = NSCustomTouchBarItem(identifier: Self.trayID)
        let trayButton = NSButton(image: Mascot.image(.calm, height: 18), target: self, action: #selector(trayTapped))
        tray.view = trayButton
        self.trayButton = trayButton
        PrivateTouchBar.addSystemTrayItem(tray)
        PrivateTouchBar.setControlStripPresence(Self.trayID, true)

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appActivated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        showApp(NSWorkspace.shared.frontmostApplication)

        tick()
        statsTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        // Room to line up with other wakeups, which saves power.
        statsTimer?.tolerance = 0.5
        show()
        watchOverTheBar()
    }

    // MARK: Saving power

    /// Nobody can see the bar: the display is asleep, the screen is locked, or you've been away
    /// long enough for the Touch Bar to dim. Barkley keeps still and does no drawing until you're back.
    var isQuiet = false {
        didSet {
            guard isQuiet != oldValue else { return }
            if isQuiet {
                nextBlink?.cancel()
                animationTimer?.invalidate()
                animationTimer = nil
                walkTimer?.invalidate()
                walkTimer = nil
                setMotion(.still)
            } else {
                if walking {
                    startWalkTimer()
                    setMotion(runningBack ? .run : .walk)
                } else if !performing {
                    showLook()
                }
                tick()
            }
        }
    }

    /// On battery or in Low Power Mode (when that's on in Settings): no ongoing sway or breath.
    /// Faces, blinks and quick reactions carry on.
    private var calm = false {
        didSet { if calm != oldValue, !performing, !isQuiet { showLook() } }
    }

    private func updateCalm(onBattery: Bool) {
        calm = options.calmOnBattery && (onBattery || ProcessInfo.processInfo.isLowPowerModeEnabled)
    }

    // MARK: Staying on the Touch Bar

    /// When Barkley's bar went missing while he meant to be showing.
    private var missingSince: Date?
    /// Long enough for a Touch ID prompt or the screenshot bar to finish with the Touch Bar.
    private static let missingGrace: TimeInterval = 12

    /// Other bars can take the Touch Bar for a moment (Touch ID, screenshots, the emoji
    /// picker), and sleep or locking the screen can drop Barkley's bar without telling him.
    /// So he checks every couple of seconds, and right after the Mac wakes or unlocks, and
    /// puts his bar back when it's gone. If you handed the Touch Bar back yourself, he stays away.
    private func watchOverTheBar() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(macCameBack), name: name, object: nil)
        }
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(macCameBack), name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil)
        watchdog = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.checkStillShown() }
        watchdog?.tolerance = 0.5
    }

    private var watchdog: Timer?

    @objc private func macCameBack() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, self.isShown else { return }
            self.bringBack(reason: "the Mac woke or unlocked")
        }
    }

    private func checkStillShown() {
        guard isShown, !isQuiet else {
            missingSince = nil
            return
        }
        let visible = (detail?.touchBar ?? touchBar).isVisible
        if visible {
            missingSince = nil
        } else if let since = missingSince {
            if Date().timeIntervalSince(since) >= Self.missingGrace { bringBack(reason: "it went missing") }
        } else {
            missingSince = Date()
        }
    }

    private func bringBack(reason: String) {
        missingSince = nil
        guard !(detail?.touchBar ?? touchBar).isVisible else { return }
        log.info("Showing Barkley's bar again: \(reason, privacy: .public)")
        PrivateTouchBar.setControlStripPresence(Self.trayID, true)
        PrivateTouchBar.present(detail?.touchBar ?? touchBar, coverControlStrip: options.coversControlStrip, tray: Self.trayID)
    }

    func show() {
        detail = nil
        detailKind = nil
        PrivateTouchBar.present(touchBar, coverControlStrip: options.coversControlStrip, tray: Self.trayID)
        isShown = true
    }

    func hide() {
        if let detail { PrivateTouchBar.minimize(detail.touchBar) }
        PrivateTouchBar.minimize(touchBar)
        isShown = false
    }

    func remove() {
        PrivateTouchBar.dismiss(touchBar)
        PrivateTouchBar.setControlStripPresence(Self.trayID, false)
    }

    private func optionsChanged(from old: Options) {
        updateLayout()
        if options.appButtons != old.appButtons || options.appButtonsInline != old.appButtonsInline {
            rebuildAppRow()
        }
        if options.coversControlStrip != old.coversControlStrip, isShown {
            hide()
            show()
        }
    }

    private func updateLayout() {
        var layout: [NSTouchBarItem.Identifier] = []
        if asking || isTyping {
            // Questions and word suggestions need the room: just Esc and Barkley, in your order.
            for item in options.order {
                if item == .escape, options.escape { layout.append(Self.escapeID) }
                if item == .barkley { layout.append(Self.companionID) }
            }
            if !asking {
                layout.append(Self.suggestionsID)
                if options.coversControlStrip { layout.append(Self.controlsID) }
            }
        } else {
            for item in options.order {
                if let id = identifier(for: item) { layout.append(id) }
            }
        }
        if touchBar.defaultItemIdentifiers != layout { touchBar.defaultItemIdentifiers = layout }
        fitStatusSoon()
    }

    // MARK: Room for the status

    private var fitPending = false
    private var lastRoomKey = ""
    private var lastStatsKey = ""

    /// After the bar has laid itself out.
    private func fitStatusSoon() {
        guard !fitPending else { return }
        fitPending = true
        DispatchQueue.main.async { [weak self] in
            self?.fitPending = false
            self?.fitStatus()
        }
    }

    /// Gives Claude's status whatever room is left once everything else on the bar has its
    /// place, so long lines aren't cut short next to empty space. Everything else comes first:
    /// when a widget appears, the status makes room for it rather than pushing it off.
    private func fitStatus() {
        guard let window = status.window, let companion = touchBar.item(forIdentifier: Self.companionID)?.view,
              companion.window != nil else { return }
        let layout = touchBar.defaultItemIdentifiers
        // Word suggestions take what's left while you type.
        guard !layout.contains(Self.suggestionsID) else { return setStatusWidth(260) }

        let barWidth = window.contentView?.bounds.width ?? window.frame.width
        var others: CGFloat = 0
        var items = 0
        for id in layout where id != .flexibleSpace && id != Self.companionID {
            guard let view = touchBar.item(forIdentifier: id)?.view else { continue }
            others += view.fittingSize.width
            items += 1
        }
        // Barkley, the app icon, buttons and so on, beside the status in the same item.
        let besideStatus = companion.fittingSize.width - status.fittingSize.width
        let spacing = CGFloat(items) * Self.itemSpacing + Self.edgeMargin
        setStatusWidth(barWidth - others - besideStatus - spacing)
    }

    /// How much wider a button is on the Touch Bar than AppKit's estimate of it.
    private static let touchBarButtonPadding: CGFloat = 24

    /// The Touch Bar's gap between items, and room kept free so nothing touches.
    private static let itemSpacing: CGFloat = 10
    private static let edgeMargin: CGFloat = 16

    private func setStatusWidth(_ width: CGFloat) {
        let width = max(140, width.rounded())
        if abs(width - statusWidth.constant) > 1 { statusWidth.constant = width }
    }

    /// The bar item for a row of Settings' list, when it's on and has something to show.
    private func identifier(for item: BarItem) -> NSTouchBarItem.Identifier? {
        switch item {
        case .escape: return options.escape ? Self.escapeID : nil
        case .barkley: return Self.companionID
        // While he strolls, the meeting and the app step aside to give him room.
        case .meeting: return options.meeting && meetingLabelText() != nil && !walking ? Self.meetingID : nil
        case .app: return options.app && !walking ? Self.appID : nil
        case .gap: return .flexibleSpace
        case .music: return options.music && nowPlaying.track != nil ? Self.musicID : nil
        case .focus: return options.focus ? Self.focusID : nil
        case .doNotDisturb: return options.doNotDisturb ? Self.doNotDisturbID : nil
        case .git: return options.git && git.status != nil ? Self.gitID : nil
        case .checks: return options.ci && pullRequest != nil ? Self.ciID : nil
        case .docker: return options.docker && docker != .unknown && docker != .containers([]) ? Self.dockerID : nil
        case .servers: return options.servers && !servers.isEmpty ? Self.serversID : nil
        case .clipboard: return options.clipboard ? Self.clipboardID : nil
        case .emoji: return options.emoji ? Self.emojiID : nil
        case .cpu: return options.cpu ? Self.cpuID : nil
        case .battery: return options.battery ? Self.batteryID : nil
        case .clock: return options.clock ? Self.clockID : nil
        case .controls: return options.coversControlStrip ? Self.controlsID : nil
        }
    }

    // MARK: Barkley and Claude Code

    func render(_ session: ClaudeHub.Session?, request: ClaudeHub.Request?, otherSessions: Int, pet: Pet) {
        asking = request != nil
        let question = request?.currentQuestion
        let phase = session?.phase
        showQuestion(question, of: request)

        // Quick replies, when Claude runs in a terminal tab Barkley can type into.
        let canReply = options.quickReplies && !asking && phase != nil && phase != .needsYou
            && QuickReply.isPossible(host: session?.host, tty: session?.tty)
        continueReply.isHidden = !(canReply && (phase == .done || phase == .ready))
        yesReply.isHidden = continueReply.isHidden
        stopReply.isHidden = !(canReply && (phase == .thinking || phase == .working))
        showsReplies = canReply
        updateLayout()

        let permission = asking && question == nil
        [allow, deny].forEach { $0.isHidden = !permission }
        inClaude.isHidden = !asking
        always.isHidden = !(permission && request?.canAlwaysAllow == true)

        if let request, let question {
            let step = request.questions.count > 1 ? " \(request.step + 1)/\(request.questions.count)" : ""
            let title = (question.header.isEmpty ? "Question" : question.header) + step
            status.attributedStringValue = statusText(title, color: .systemBlue, detail: question.text)
        } else if let request {
            status.attributedStringValue = statusText("Allow?", color: .systemRed, detail: request.question)
        } else if let session {
            // Like Claude Code's own line: "Puttering… 12s", then what it's doing or just said.
            let title: String
            let color: NSColor
            var detail: String
            switch session.phase {
            case .thinking, .working:
                title = session.verb + "…" + (session.turnStarted.map { " " + SpinnerWords.elapsed(since: $0) } ?? "")
                color = .systemOrange
                detail = session.phase == .working ? session.detail : session.said ?? session.project
                let justFailed = session.failedAt.map { Date().timeIntervalSince($0) < 5 } ?? false
                if justFailed, options.failures, session.detail.hasPrefix("Failed") {
                    detail = session.detail
                } else if options.progress, let progress = session.progress {
                    // Claude's to-do list: "3/7 · Writing the tests".
                    detail = "\(progress.done)/\(progress.total) · " + (progress.current ?? detail)
                }
            case .needsYou:
                title = "Needs you"
                color = .systemRed
                detail = session.detail
            case .done:
                title = "Done" + (session.turnTook.map { " in " + $0 } ?? "")
                color = .systemGreen
                detail = session.said ?? session.project
                if options.progress, let progress = session.progress, progress.done < progress.total {
                    detail = "\(progress.done)/\(progress.total) done · " + detail
                }
            case .ready:
                title = "Ready"
                color = .labelColor
                detail = session.project
            }
            // Next to the title, where a long line can't push it out of sight.
            let more = otherSessions > 0 ? " +\(otherSessions)" : ""
            status.attributedStringValue = statusText(title + more, color: color, detail: detail)
        }
        // With nothing to report, Barkley is just the robot, leaving room for the widgets.
        status.isHidden = (request == nil && session == nil) || walking

        if options.context, let used = session?.contextUsed, !asking, !walking {
            gauge.used = used
            gauge.toolTip = "\(Int((used * 100).rounded()))% of Claude's context used"
            gauge.isHidden = false
        } else {
            gauge.isHidden = true
        }

        if let host = session?.host, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: host) {
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 20, height: 20)
            hostButton.image = icon
            hostButton.toolTip = "Open " + url.deletingPathExtension().lastPathComponent
            hostButton.isHidden = false
        } else {
            hostButton.isHidden = true
        }

        // What Barkley looks like, most important first.
        var badgeText = ""
        if asking || phase == .needsYou {
            setLook(.alert, .wag)
        } else if let reaction = pet.reaction {
            // Feelings show in his eyes; only "…" for a sad moment sits beside him.
            switch reaction {
            case .celebrate: setLook(.starry, .bounce)
            case .sad:
                setLook(.sleepy, .none)
                badgeText = reaction.badge
            }
        } else if options.failures, let failed = session?.failedAt, Date().timeIntervalSince(failed) < 5, phase == .thinking || phase == .working {
            setLook(.worried, .none)
        } else if phase == .done {
            setLook(.happy, .none)
        } else if pet.isAsleep, phase == nil || phase == .ready {
            setLook(.sleepy, .none)
            badgeText = "z"
        } else if pet.isTyping {
            setLook(.lookLeft, .bounce)
        } else if phase == .thinking || phase == .working {
            setLook(.busy, .none)
        } else {
            setLook(options.timeOfDay && Outfits.isLateNight() ? .drowsy : .calm, .none)
        }
        if badgeText.isEmpty, let coffeeUntil, coffeeUntil > Date(), !asking, phase != .needsYou {
            badgeText = "☕️"
        }
        badge.stringValue = badgeText
        badge.isHidden = badgeText.isEmpty || walking
        // Only when something beside the status changed; its own words don't change its room.
        let roomKey = "\(touchBar.defaultItemIdentifiers.count)|\(badge.isHidden)|\(gauge.isHidden)|\(hostButton.isHidden)|\(status.isHidden)|\(showsReplies)|\(questionKey ?? "")|\(asking)"
        if roomKey != lastRoomKey {
            lastRoomKey = roomKey
            fitStatusSoon()
        }

        // A stroll along the bar when you've stepped away, as long as nothing needs you. "Done"
        // stays on show until Claude Code says it's waiting for your next prompt.
        let mayWander = options.walks && pet.isWandering && !asking && !isTyping && isShown && detail == nil
            && (phase == nil || phase == .ready)
        if mayWander { startWalk() } else if walking { endWalk() }
    }

    /// Shows the options of the question Claude is asking, rebuilt only when it changes.
    private func showQuestion(_ question: ClaudeHub.Question?, of request: ClaudeHub.Request?) {
        let key = question.map { "\(request?.id.uuidString ?? "")\($0.text)\(request?.picked.sorted() ?? [])" }
        guard key != questionKey else { return }
        questionKey = key
        optionsRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        optionsRow.isHidden = question == nil
        guard let question, let request else { return }
        for (index, option) in question.options.prefix(4).enumerated() {
            let title = option.count > 16 ? String(option.prefix(15)) + "…" : option
            let choice = NSButton(title: title, target: self, action: #selector(optionTapped(_:)))
            choice.tag = index
            choice.toolTip = option
            choice.bezelColor = request.picked.contains(index) ? .systemBlue : nil
            optionsRow.addArrangedSubview(choice)
        }
        if question.multiSelect {
            let done = NSButton(title: "Done", target: self, action: #selector(donePickingTapped))
            done.bezelColor = request.picked.isEmpty ? nil : .systemGreen
            done.isEnabled = !request.picked.isEmpty
            optionsRow.addArrangedSubview(done)
        }
    }

    /// Remembers how Barkley should look. While a tap animation plays, the new look waits for it
    /// to finish, unless he needs you: that cuts the animation short.
    private func setLook(_ mood: Mascot.Mood, _ animation: Animation) {
        guard mascotLook?.mood != mood || mascotLook?.animation != animation else { return }
        mascotLook = (mood, animation)
        if mood == .alert { stopTapAnimation() }
        guard !performing else { return }
        showLook()
    }

    /// A tap animation, a finger he's following or a stroll is in charge of how he looks.
    private var performing: Bool { tapPlaying || following || walking }

    private func showLook() {
        guard let (mood, animation) = mascotLook else { return }
        showFace(mood)
        animationTimer?.invalidate()
        animationTimer = nil
        nextBlink?.cancel()

        lookMotion = {
            switch (mood, animation) {
            case (.alert, _): return .shake
            case (.worried, _): return .tremble
            case (.drowsy, _), (.sleepy, _): return .breathe
            case (.lookLeft, .bounce): return .bob
            case (_, .bounce): return .hop
            case (.busy, _): return .sway
            default: return .still
            }
        }()
        // Finishing gets a couple of happy hops before he settles.
        setMotion(mood == .happy && animation == .none ? .hops : lookMotion)

        let other: Mascot.Mood
        let interval: TimeInterval
        switch animation {
        case .none:
            if mood != .sleepy { scheduleBlink() }
            return
        case .wag: (other, interval) = (.calm, 0.45)
        case .bounce:
            switch mood {
            case .lookLeft: (other, interval) = (.lookRight, 0.35)
            case .happy: (other, interval) = (.calm, 0.3)
            default: (other, interval) = (.happy, 0.3)
            }
        }
        var flip = false
        animationTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            flip.toggle()
            self?.showFace(flip ? other : mood)
        }
    }

    private var nextBlink: DispatchWorkItem?
    private var trayButton: NSButton?

    // MARK: Face and body

    private var face: (mood: Mascot.Mood, blinking: Bool) = (.calm, false)
    private var pose = Mascot.Pose.still

    private func showFace(_ mood: Mascot.Mood, blinking: Bool = false) {
        face = (mood, blinking)
        drawMascot()
    }

    /// Where he's looking, when following your finger: -1 is all the way left.
    private var gaze: CGFloat = 0

    private struct Drawing: Hashable {
        let mood: Mascot.Mood
        let blinking: Bool
        let gaze: CGFloat
        let look: Look
        let pose: Mascot.Pose
        let shape: Mascot.Shape
    }

    private var drawn: Drawing?
    /// Finished frames, so a repeating move like a sway is drawn once and then reused.
    private var frames: [Drawing: (image: CGImage, size: NSSize)] = [:]

    private func drawMascot() {
        // Poses are rounded to steps too small to see, so near-identical frames are skipped
        // and a repeating move keeps landing on frames it has already drawn.
        let step = { (value: CGFloat, by: CGFloat) in (value / by).rounded() * by }
        let rounded = Mascot.Pose(dx: step(pose.dx, 0.002), lift: step(pose.lift, 0.002),
                                  tilt: step(pose.tilt, 0.25), squash: step(pose.squash, 0.002))
        let drawing = Drawing(mood: face.mood, blinking: face.blinking, gaze: step(gaze, 0.02), look: look,
                              pose: rounded, shape: Mascot.shape)
        guard drawing != drawn else { return }
        drawn = drawing
        if let frame = frames[drawing] {
            mascot.frameImage = frame
            return
        }
        let image = Mascot.image(drawing.mood, blinking: drawing.blinking, gaze: drawing.gaze, look: drawing.look,
                                 pose: drawing.pose, room: Mascot.moveRoom)
        guard let frame = Self.render(image) else { return }
        if frames.count > 400 { frames.removeAll() }
        frames[drawing] = frame
        mascot.frameImage = frame
    }

    /// Draws an image once, at the Touch Bar's 2x resolution.
    private static func render(_ image: NSImage) -> (image: CGImage, size: NSSize)? {
        let size = image.size
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        bitmap.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()
        guard let cgImage = bitmap.cgImage else { return nil }
        return (cgImage, size)
    }

    /// Off in Settings keeps his body still; his face still changes.
    var movesBody = true {
        didSet {
            guard movesBody != oldValue else { return }
            if !movesBody { setMotion(.still) } else if !performing { showLook() }
        }
    }

    private var motion = Motion.still
    /// The motion that goes with how he looks now; one-off moves come back to it.
    private var lookMotion = Motion.still
    private var motionStarted = Date()
    /// Where his body was when the current motion began; he eases from there.
    private var motionFrom = Mascot.Pose.still
    private var motionTimer: Timer?
    private static let easeTime: TimeInterval = 0.15

    private func setMotion(_ wanted: Motion) {
        var new = movesBody && !isQuiet ? wanted : .still
        if calm, new.isOngoing { new = .still }
        // A looping motion that's already playing carries on; one that plays once starts again.
        guard new != motion || new.duration != nil else { return }
        motion = new
        motionFrom = pose
        motionStarted = Date()
        motionTimer?.invalidate()
        motionTimer = nil
        if new == .still, pose == .still { return }

        let timer = Timer(timeInterval: 1 / new.framesPerSecond, repeats: true) { [weak self] _ in self?.stepMotion() }
        timer.tolerance = 0.1 / new.framesPerSecond
        RunLoop.main.add(timer, forMode: .common)
        motionTimer = timer
        stepMotion()
    }

    private func stepMotion() {
        let t = Date().timeIntervalSince(motionStarted)
        // Settling back to still takes just the ease.
        if let ends = motion == .still ? Self.easeTime : motion.duration, t >= ends {
            motionTimer?.invalidate()
            motionTimer = nil
            let wasStill = motion == .still
            motion = .still
            if !wasStill, !performing, lookMotion != .still {
                // A hop or a wiggle is over: back to swaying, breathing or whatever he was doing.
                setMotion(lookMotion)
                return
            }
            pose = .still
            drawMascot()
            return
        }
        let f = CGFloat(min(1, t / Self.easeTime))
        pose = motionFrom.blended(to: motion.pose(at: t), by: f * f * (3 - 2 * f))
        drawMascot()
    }

    // MARK: Tap animations

    private struct Frame {
        let mood: Mascot.Mood
        let seconds: TimeInterval
        let blinking: Bool
        /// How his body moves from this frame on; nil keeps the motion already playing.
        let motion: Motion?

        init(_ mood: Mascot.Mood, _ seconds: TimeInterval, _ motion: Motion? = nil, blinking: Bool = false) {
            self.mood = mood
            self.seconds = seconds
            self.motion = motion
            self.blinking = blinking
        }
    }

    /// What Barkley does when you tap him. Each tap plays the next one from a shuffled deck, so
    /// all of them come round before any repeats, and never the same one twice in a row.
    private static let tapAnimations: [[Frame]] = [
        // Each runs about 3 to 4 seconds.
        // Heart eyes, swaying dreamily
        [Frame(.love, 3.0, .swoon), Frame(.love, 0.15, .still, blinking: true), Frame(.love, 0.6)],
        // Sparkles, bouncing
        [Frame(.starry, 0.5, .hop), Frame(.happy, 0.25), Frame(.starry, 0.5), Frame(.happy, 0.25),
         Frame(.starry, 0.5), Frame(.happy, 0.25), Frame(.starry, 1.0, .still)],
        // A wink with a head tilt
        [Frame(.calm, 0.25, .still), Frame(.wink, 1.8, .lean(6)), Frame(.happy, 0.5, .still), Frame(.happy, 1.0, .hopOnce)],
        // Dizzy
        [Frame(.surprised, 0.5, .hopOnce), Frame(.dizzy, 2.4, .wobble), Frame(.surprised, 0.15, .still, blinking: true),
         Frame(.surprised, 0.4), Frame(.happy, 0.9)],
        // Looking around, leaning each way
        [Frame(.lookLeft, 0.6, .lean(-5)), Frame(.lookRight, 0.6, .lean(5)), Frame(.lookLeft, 0.6, .lean(-5)),
         Frame(.lookRight, 0.6, .lean(5)), Frame(.calm, 0.4, .still), Frame(.happy, 1.0, .hopOnce)],
        // Party
        [Frame(.happy, 0.3, .hop), Frame(.love, 0.3), Frame(.starry, 0.3), Frame(.happy, 0.3), Frame(.love, 0.3),
         Frame(.starry, 0.3), Frame(.happy, 0.3), Frame(.love, 0.3), Frame(.starry, 1.0, .still)],
        // Surprised jump, then slow blinks
        [Frame(.surprised, 1.0, .hopOnce), Frame(.surprised, 0.15, blinking: true), Frame(.surprised, 0.7),
         Frame(.surprised, 0.15, blinking: true), Frame(.surprised, 0.4), Frame(.happy, 1.2, .fidget)],
        // Giggles
        [Frame(.happy, 0.25, .giggle), Frame(.wink, 0.2), Frame(.happy, 0.25), Frame(.wink, 0.2), Frame(.happy, 0.25),
         Frame(.wink, 0.2), Frame(.happy, 0.25), Frame(.wink, 0.2), Frame(.calm, 0.15, .still, blinking: true), Frame(.happy, 1.0)],
    ]

    private var tapDeck: [Int] = []
    private var lastTap: Int?
    private var tapPlaying = false
    /// Bumped whenever an animation starts or stops, so frames from an older one drop out.
    private var tapRun = 0

    /// A long press tickles him.
    private static let tickle: [Frame] = [
        Frame(.happy, 0.25, .giggle), Frame(.wink, 0.2), Frame(.happy, 0.25), Frame(.love, 0.25), Frame(.happy, 0.25),
        Frame(.wink, 0.2), Frame(.happy, 0.25), Frame(.love, 1.4, .swoon), Frame(.happy, 0.8, .hopOnce),
    ]

    /// Waking up in the morning: a yawn and a big stretch, then a hop.
    private static let wakingUp: [Frame] = [
        Frame(.yawn, 1.6, .stretch), Frame(.drowsy, 0.6, .still), Frame(.calm, 0.15, blinking: true),
        Frame(.calm, 0.4), Frame(.happy, 1.0, .hopOnce),
    ]

    private func playTapAnimation() {
        // When he's asking for you, that stays on screen.
        guard mascotLook?.mood != .alert else { return }
        if tapDeck.isEmpty {
            tapDeck = Array(Self.tapAnimations.indices).shuffled()
            if tapDeck.first == lastTap { tapDeck.swapAt(0, tapDeck.count - 1) }
        }
        let pick = tapDeck.removeFirst()
        lastTap = pick
        play(Self.tapAnimations[pick])
    }

    private func play(_ frames: [Frame]) {
        tapRun += 1
        tapPlaying = true
        animationTimer?.invalidate()
        animationTimer = nil
        nextBlink?.cancel()
        playFrames(frames[...], run: tapRun)
    }

    /// Called when you're back in the morning after he's slept: he wakes with a stretch and has
    /// a coffee for a while. Without the animation, just the coffee (when Barkley opens).
    func wakeUp(animated: Bool) {
        coffeeUntil = Date().addingTimeInterval(15 * 60)
        badge.stringValue = "☕️"
        badge.isHidden = false
        if animated, mascotLook?.mood != .alert, !performing { play(Self.wakingUp) }
    }

    private var coffeeUntil: Date?

    // MARK: Following your finger

    private var following = false

    private func follow(_ offset: CGFloat) {
        if !following {
            following = true
            stopTapAnimation()
            animationTimer?.invalidate()
            animationTimer = nil
            nextBlink?.cancel()
        }
        gaze = max(-1, min(1, offset / 90))
        let mood = mascotLook?.mood ?? .calm
        showFace([.calm, .busy, .happy, .alert, .worried].contains(mood) ? mood : .calm)
        setMotion(.lean(max(-6, min(6, offset / 25))))
    }

    private func endFollowing() {
        guard following else { return }
        following = false
        gaze = 0
        showLook()
    }

    private func tickled() {
        guard mascotLook?.mood != .alert else { return }
        Haptics.shared.done()
        Sounds.shared.play(.tickle)
        play(Self.tickle)
    }

    // MARK: Strolling

    private var walking = false
    private var runningBack = false
    private var walkX: CGFloat = 0
    private var walkHeading: CGFloat = 1
    private var walkTimer: Timer?
    private var lastStep = Date()
    private static let laneLength: CGFloat = 240

    private func startWalk() {
        guard !walking, !tapPlaying, !following, movesBody else { return }
        walking = true
        runningBack = false
        walkHeading = 1
        animationTimer?.invalidate()
        animationTimer = nil
        nextBlink?.cancel()
        laneExtra.constant = Self.laneLength
        status.isHidden = true
        badge.isHidden = true
        gauge.isHidden = true
        updateLayout()
        setMotion(.walk)
        startWalkTimer()
    }

    private func startWalkTimer() {
        walkTimer?.invalidate()
        lastStep = Date()
        let timer = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in self?.stepWalk() }
        timer.tolerance = 0.005
        RunLoop.main.add(timer, forMode: .common)
        walkTimer = timer
    }

    /// You're back: he runs home.
    private func endWalk() {
        guard walking, !runningBack else { return }
        runningBack = true
        setMotion(.run)
        showFace(.lookLeft)
    }

    private func stepWalk() {
        let now = Date()
        let seconds = CGFloat(min(0.1, now.timeIntervalSince(lastStep)))
        lastStep = now
        if runningBack {
            walkX = max(0, walkX - 220 * seconds)
            if walkX == 0 { return finishWalk() }
        } else {
            walkX += walkHeading * 26 * seconds
            if walkX >= Self.laneLength {
                walkX = Self.laneLength
                walkHeading = -1
            } else if walkX <= 0 {
                walkX = 0
                walkHeading = 1
            }
            showFace(walkHeading > 0 ? .lookRight : .lookLeft)
        }
        mascotX.constant = walkX
    }

    private func finishWalk() {
        walkTimer?.invalidate()
        walkTimer = nil
        walking = false
        runningBack = false
        walkX = 0
        mascotX.constant = 0
        laneExtra.constant = 0
        updateLayout()
        showLook()
        setMotion(.hopOnce)
        onNeedsRender?()
    }

    private func playFrames(_ frames: ArraySlice<Frame>, run: Int) {
        guard run == tapRun else { return }
        guard let frame = frames.first else {
            tapPlaying = false
            showLook()
            return
        }
        if let motion = frame.motion { setMotion(motion) }
        showFace(frame.mood, blinking: frame.blinking)
        DispatchQueue.main.asyncAfter(deadline: .now() + frame.seconds) { [weak self] in
            self?.playFrames(frames.dropFirst(), run: run)
        }
    }

    private func stopTapAnimation() {
        guard tapPlaying else { return }
        tapRun += 1
        tapPlaying = false
    }

    /// Redraws Barkley after his shape changes in Settings.
    func refreshMascot() {
        drawMascot()
        trayButton?.image = Mascot.image(.calm, height: 18)
    }

    /// Keeps Barkley alive whenever nothing else is animating: a blink every couple of seconds,
    /// sometimes two in a row, and when he's calm, now and then a glance, a hop or a wiggle.
    private func scheduleBlink(after delay: TimeInterval = .random(in: 2...4.5)) {
        let blink = DispatchWorkItem { [weak self] in
            guard let self, !self.performing, !self.isQuiet, let look = self.mascotLook, look.animation == .none else { return }
            if look.mood == .drowsy, Int.random(in: 0..<4) == 0 {
                // A big yawn and a stretch.
                self.showFace(.yawn)
                self.setMotion(.stretch)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
                    guard let self, !self.performing, self.mascotLook?.mood == .drowsy else { return }
                    self.showFace(.drowsy)
                    self.scheduleBlink()
                }
                return
            }
            let roll = look.mood == .calm ? Int.random(in: 0..<8) : -1
            let glance = roll == 0
            if roll == 1 { self.setMotion(Bool.random() ? .fidget : .hopOnce) }
            if glance {
                self.showFace(Bool.random() ? .lookLeft : .lookRight)
            } else {
                self.showFace(look.mood, blinking: true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + (glance ? 0.8 : 0.13)) { [weak self] in
                guard let self, !self.performing, let now = self.mascotLook, now.mood == look.mood, now.animation == .none else { return }
                self.showFace(now.mood)
                let doubleBlink = !glance && Int.random(in: 0..<4) == 0
                self.scheduleBlink(after: doubleBlink ? 0.18 : .random(in: 2...4.5))
            }
        }
        nextBlink?.cancel()
        nextBlink = blink
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: blink)
    }

    private func statusText(_ title: String, color: NSColor, detail: String) -> NSAttributedString {
        let oneLine = NSMutableParagraphStyle()
        oneLine.lineBreakMode = .byTruncatingTail
        let text = NSMutableAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 15, weight: .semibold),
            .foregroundColor: color,
            .paragraphStyle: oneLine,
        ])
        text.append(NSAttributedString(string: "  " + detail, attributes: [
            .font: NSFont.systemFont(ofSize: 15),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: oneLine,
        ]))
        return text
    }

    // MARK: The app you're using

    @objc private func appActivated(_ note: Notification) {
        showApp(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
        if isShown, detail == nil || detailKind == .app { show() }
        // Claude's status is long or short depending on which app you're in.
        onNeedsRender?()
    }

    private func showApp(_ app: NSRunningApplication?) {
        guard let app, app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
        frontApp = app
        appName = app.localizedName ?? "the app"
        if let icon = app.icon?.copy() as? NSImage {
            icon.size = NSSize(width: 20, height: 20)
            appButton.image = icon
        }
        appContext = context(for: app)
        rebuildAppRow()
    }

    private func context(for app: NSRunningApplication) -> AppActions.Context {
        let title = AppActions.followsTitle(app.bundleIdentifier) ? FrontWindow.title(of: app) : nil
        return AppActions.Context(bundleID: app.bundleIdentifier, name: app.localizedName, windowTitle: title)
    }

    /// The app's buttons live behind its icon, and go on the bar itself only when you choose that.
    private var appButtonsOnBar: Bool { options.appButtonsInline }

    private static let dockerApp = "com.docker.docker"

    private func rebuildAppRow() {
        guard let context = appContext else { return }
        let onBar = appButtonsOnBar && options.appButtons
        let containers: String = {
            guard context.bundleID == Self.dockerApp, case let .containers(list) = docker else { return "" }
            return list.map { "\($0.name)\($0.isRunning)" }.joined()
        }()
        let key = "\(context)|\(onBar)|\(options.appButtons)|\(containers)"
        guard key != appRowKey else { return }
        appRowKey = key

        appActions = options.appButtons ? AppActions.actions(for: context) : []
        appRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        appRow.addArrangedSubview(appButton)
        if onBar {
            // Docker Desktop gets your containers, to start and stop.
            let buttons = context.bundleID == Self.dockerApp && !containers.isEmpty
                ? containerButtons() : actionButtons(appActions, action: #selector(actionTapped(_:)))
            buttons.forEach(appRow.addArrangedSubview)
            if let caption = AppActions.caption(for: context) {
                appCaption.stringValue = caption
                appRow.addArrangedSubview(appCaption)
            }
        }
        appButton.toolTip = appActions.isEmpty || onBar ? "Use \(appName)'s own Touch Bar" : "\(appName)'s buttons"
        updateLayout()
    }

    /// Browsers change with the site you're on, so their window title is checked now and then.
    private func followFrontWindow() {
        guard let app = frontApp, AppActions.followsTitle(app.bundleIdentifier) else { return }
        let now = context(for: app)
        guard now != appContext else { return }
        let site = { (context: AppActions.Context?) in context.flatMap(AppActions.site) }
        let siteChanged = site(now) != site(appContext)
        appContext = now
        rebuildAppRow()
        // On to YouTube, say: time for different clothes.
        if siteChanged { onNeedsRender?() }
    }

    // MARK: Word suggestions

    /// Shows suggestions in place of the app and widgets while you type. An empty list only
    /// clears them; `endTyping` brings the usual bar back.
    func showSuggestions(_ words: [String]) {
        suggestionsItem.setCandidates(words.map { $0 as NSString }, forSelectedRange: NSRange(location: 0, length: 0), in: nil)
        guard !words.isEmpty, !isTyping else { return }
        isTyping = true
        updateLayout()
    }

    func endTyping() {
        guard isTyping else { return }
        isTyping = false
        updateLayout()
    }

    func candidateListTouchBarItem(_ anItem: NSCandidateListTouchBarItem<AnyObject>, endSelectingCandidateAt index: Int) {
        guard index != NSNotFound else { return }
        Haptics.shared.tap()
        onSuggestion?(index)
    }

    // MARK: Widgets

    func showFocus(_ timer: FocusTimer) {
        switch timer.state {
        case .idle:
            focusButton.title = ""
            setSymbol("timer", on: focusButton, description: "Start a focus timer", compact: false)
            focusButton.progress = 0
            focusWidth.constant = 50
        case .running, .paused, .finished:
            focusButton.image = nil
            focusButton.title = timer.label
            focusButton.progress = timer.progress
            focusButton.fillColor = {
                switch timer.state {
                case .paused: return .systemGray
                case .finished: return .systemGreen
                default: return .systemOrange
                }
            }()
            focusWidth.constant = 96
        }
        let running = timer.state != .idle
        if running != focusRunning {
            focusRunning = running
            touchBar.item(forIdentifier: Self.focusID)?.visibilityPriority = Self.priority(running ? -100 : -600)
        }
    }

    func showDocker(_ state: DockerMonitor.State) {
        docker = state
        switch state {
        case .unknown:
            break
        case .daemonOff:
            dockerButton.title = "off"
        case let .containers(containers):
            dockerButton.title = "\(containers.filter(\.isRunning).count)/\(containers.count)"
        }
        dockerButton.contentTintColor = state == .daemonOff ? .secondaryLabelColor : nil
        updateLayout()
        if detailKind == .docker { openDetail(.docker) }
        if frontApp?.bundleIdentifier == Self.dockerApp {
            rebuildAppRow()
            if detailKind == .app { openDetail(.app) }
        }
    }

    func showServers(_ servers: [ServersMonitor.Server]) {
        self.servers = servers
        serversButton.title = "\(servers.count)"
        updateLayout()
        if detailKind == .servers { openDetail(.servers) }
    }

    func showPullRequest(_ pullRequest: CIMonitor.PullRequest?) {
        self.pullRequest = pullRequest
        if let pullRequest {
            ciButton.title = "#\(pullRequest.number)"
            ciButton.toolTip = pullRequest.title
            let (symbol, color): (String, NSColor?) = {
                switch pullRequest.outcome {
                case .passing?: return ("checkmark.circle.fill", .systemGreen)
                case .failing?: return ("xmark.circle.fill", .systemRed)
                case .running?: return ("clock.fill", .systemYellow)
                case nil: return ("arrow.triangle.pull", nil)
                }
            }()
            ciButton.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Checks")
            ciButton.contentTintColor = color
        }
        updateLayout()
    }

    func showMeeting(_ meeting: MeetingMonitor.Meeting?) {
        self.meeting = meeting
        if let text = meetingLabelText() {
            meetingLabel.stringValue = text
            let startsSoon = meeting.map { $0.start.timeIntervalSinceNow <= 10 * 60 } ?? false
            joinButton.isHidden = !(startsSoon && meeting?.link != nil)
        }
        updateLayout()
    }

    /// "Standup · in 12 min", or nil when the next meeting is more than an hour away.
    private func meetingLabelText() -> String? {
        guard let meeting else { return nil }
        let seconds = meeting.start.timeIntervalSinceNow
        guard seconds <= 3600 else { return nil }
        let title = meeting.title.count > 18 ? String(meeting.title.prefix(17)) + "…" : meeting.title
        let when = seconds <= 0 ? "now" : "in \(Int((seconds / 60).rounded(.up))) min"
        return "\(title) · \(when)"
    }

    private func openDetail(_ kind: DetailKind) {
        let back = NSButton(title: "Back", target: self, action: #selector(detailBackTapped))
        setSymbol("chevron.left", on: back, description: "Back")
        var views: [NSView] = [back]
        switch kind {
        case .app:
            // Docker Desktop's menu is your containers, to start and stop.
            // A small icon beside the back button, so the app's buttons run to the bar's edge,
            // where a button cut off plainly means there's more to swipe to.
            let handBack = NSButton(title: "", target: self, action: #selector(handBackTapped))
            setSymbol("rectangle.on.rectangle", on: handBack, description: "Use \(appName)'s own Touch Bar")
            handBack.toolTip = "Use \(appName)'s own Touch Bar"
            views.append(handBack)
            if appContext?.bundleID == Self.dockerApp, case let .containers(list) = docker, !list.isEmpty {
                views.append(swipeRow(containerButtons(), maxWidth: menuRoom()))
            } else {
                views.append(contentsOf: appMenuButtons())
            }
        case .docker:
            guard case .containers = docker else { return }
            views += containerButtons()
        case .servers:
            for (index, server) in servers.prefix(8).enumerated() {
                let button = NSButton(title: "\(server.port) \(server.name)", target: self, action: #selector(serverTapped(_:)))
                button.tag = index
                views.append(button)
            }
        case .widget:
            return
        }
        present(views, kind: kind)
    }

    /// Shows a widget's own views in a second bar, after a back button.
    private func presentWidgetDetail(_ views: [NSView]) {
        let back = NSButton(title: "Back", target: self, action: #selector(detailBackTapped))
        setSymbol("chevron.left", on: back, description: "Back")
        present([back] + views, kind: .widget)
    }

    private func present(_ views: [NSView], kind: DetailKind) {
        let detail = DetailBar(views: views)
        self.detail = detail
        detailKind = kind
        PrivateTouchBar.present(detail.touchBar, coverControlStrip: options.coversControlStrip, tray: Self.trayID)
    }

    // MARK: Stats

    private func tick() {
        let reading = Battery.read()
        updateCalm(onBattery: reading.map { !$0.isPluggedIn } ?? false)
        guard !isQuiet else { return }
        if let percent = cpuMeter.percent() { cpu.stringValue = "CPU \(percent)%" }
        if let reading {
            battery.stringValue = "\(reading.percent)%" + (reading.isCharging ? " ⚡︎" : reading.isPluggedIn ? " ⏚" : "")
        }
        clock.stringValue = clockFormat.string(from: Date())
        if options.coversControlStrip { levels.refresh() }
        followFrontWindow()
        let statsKey = "\(cpu.stringValue.count)|\(battery.stringValue.count)|\(clock.stringValue.count)|\(touchBar.defaultItemIdentifiers.count)"
        if statsKey != lastStatsKey {
            lastStatsKey = statsKey
            fitStatus()
        }
    }

    // MARK: Taps

    @objc private func escapeTapped() {
        perform(.keys(Keyboard.escape, []))
    }

    @objc private func trayTapped() {
        Haptics.shared.tap()
        isShown ? hide() : show()
    }

    /// Opens the app's buttons in their own bar; for an app without any, hands the Touch Bar
    /// back to it instead.
    /// Opens the app's buttons as a menu, with their names. An app without any hands the Touch
    /// Bar straight back to itself.
    @objc private func appTapped() {
        Haptics.shared.tap()
        if appActions.isEmpty {
            hide()
        } else {
            openDetail(.app)
        }
    }

    /// Hands the Touch Bar back to the app, so its own buttons show. The Control Strip button
    /// brings Barkley back.
    @objc private func handBackTapped() {
        Haptics.shared.tap()
        hide()
    }

    /// For the demo: taps him as if with a finger.
    func tapForDemo() {
        mascotTapped()
    }

    private func mascotTapped() {
        Haptics.shared.tap(sound: false)
        Sounds.shared.play(.barkley)
        if walking { return endWalk() }
        playTapAnimation()
    }

    @objc private func optionTapped(_ sender: NSButton) { decide(.pick(sender.tag)) }
    @objc private func donePickingTapped() { decide(.donePicking) }

    @objc private func continueTapped() { reply(.text("continue")) }
    @objc private func yesTapped() { reply(.text("yes")) }
    @objc private func stopTapped() { reply(.escape) }

    private func reply(_ message: QuickReply.Message) {
        Haptics.shared.tap()
        onQuickReply?(message)
    }

    @objc private func hostTapped() {
        Haptics.shared.tap()
        onOpenSession?()
    }

    @objc private func allowTapped() { decide(.allow) }
    @objc private func alwaysTapped() { decide(.allowAlways) }
    @objc private func denyTapped() { decide(.deny) }
    @objc private func inClaudeTapped() { decide(.askInClaude) }

    private func decide(_ decision: ClaudeHub.Decision) {
        Haptics.shared.tap()
        onDecision?(decision)
    }

    /// A button in the app's menu: does it, and the menu stays open for the next one.
    @objc private func menuActionTapped(_ sender: NSButton) {
        guard appActions.indices.contains(sender.tag) else { return }
        perform(appActions[sender.tag].shortcut)
    }

    @objc private func actionTapped(_ sender: NSButton) {
        guard appActions.indices.contains(sender.tag) else { return }
        perform(appActions[sender.tag].shortcut)
    }

    @objc private func focusTapped() {
        Haptics.shared.tap()
        onFocusTap?()
    }

    @objc private func ciTapped() {
        Haptics.shared.tap()
        if let url = pullRequest?.url { NSWorkspace.shared.open(url) }
    }

    @objc private func joinTapped() {
        Haptics.shared.tap()
        if let link = meeting?.link { NSWorkspace.shared.open(link) }
    }

    @objc private func dockerTapped() {
        Haptics.shared.tap()
        if docker == .daemonOff {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Docker.app"))
        } else {
            openDetail(.docker)
        }
    }

    @objc private func serversTapped() {
        Haptics.shared.tap()
        openDetail(.servers)
    }

    @objc private func detailBackTapped() {
        Haptics.shared.tap()
        show()
    }

    @objc private func containerTapped(_ sender: NSButton) {
        guard case let .containers(containers) = docker, containers.indices.contains(sender.tag) else { return }
        Haptics.shared.tap()
        sender.title = containers[sender.tag].isRunning ? "Stopping…" : "Starting…"
        onDockerToggle?(containers[sender.tag])
    }

    /// Web servers open in the browser; databases copy their address instead.
    @objc private func serverTapped(_ sender: NSButton) {
        guard servers.indices.contains(sender.tag) else { return }
        Haptics.shared.tap()
        let server = servers[sender.tag]
        if server.opensInBrowser, let url = server.url {
            NSWorkspace.shared.open(url)
        } else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("localhost:\(server.port)", forType: .string)
            sender.title = "Copied"
        }
    }

    private func perform(_ shortcut: Keyboard.Shortcut) {
        if Keyboard.perform(shortcut) {
            Haptics.shared.tap()
        } else {
            Haptics.shared.alert()
        }
    }

    // MARK: NSTouchBarDelegate

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        let item = NSCustomTouchBarItem(identifier: identifier)
        switch identifier {
        case Self.suggestionsID:
            return suggestionsItem
        case Self.escapeID:
            item.view = NSButton(title: "esc", target: self, action: #selector(escapeTapped))
            item.visibilityPriority = .high
        case Self.companionID:
            item.view = row([lane, badge, hostButton, gauge, status, optionsRow, allow, always, deny, inClaude, repliesRow], spacing: 8)
            item.visibilityPriority = .high
        case Self.musicID:
            item.view = nowPlaying.button
            item.visibilityPriority = Self.priority(-700)
        case Self.gitID:
            item.view = git.button
            item.visibilityPriority = Self.priority(-1100)
        case Self.doNotDisturbID:
            item.view = doNotDisturb.button
            item.visibilityPriority = Self.priority(-1500)
        case Self.clipboardID:
            item.view = clipboard.button
            item.visibilityPriority = Self.priority(-1700)
        case Self.emojiID:
            item.view = emoji.button
            item.visibilityPriority = Self.priority(-1900)
        case Self.meetingID:
            item.view = row([meetingLabel, joinButton], spacing: 8)
            item.visibilityPriority = Self.priority(200)
        case Self.appID:
            item.view = appRow
            item.visibilityPriority = .low
        case Self.focusID:
            item.view = focusButton
            item.visibilityPriority = Self.priority(focusRunning ? -100 : -600)
        case Self.ciID:
            item.view = ciButton
            item.visibilityPriority = Self.priority(-1200)
        case Self.dockerID:
            item.view = dockerButton
            item.visibilityPriority = Self.priority(-1400)
        case Self.serversID:
            item.view = serversButton
            item.visibilityPriority = Self.priority(-1600)
        case Self.cpuID:
            item.view = cpu
            item.visibilityPriority = Self.priority(-2000)
        case Self.batteryID:
            item.view = battery
            item.visibilityPriority = Self.priority(-1800)
        case Self.clockID:
            item.view = clock
            item.visibilityPriority = .normal
        case Self.controlsID:
            item.view = levels.view
            item.visibilityPriority = .normal
        default:
            return nil
        }
        return item
    }

    // MARK: Views

    private func configureViews() {
        mascot.onTap = { [weak self] in self?.mascotTapped() }
        mascot.onFollow = { [weak self] offset in
            guard let self, self.options.touch else { return }
            self.follow(offset)
        }
        mascot.onFollowEnd = { [weak self] in self?.endFollowing() }
        mascot.onLongPress = { [weak self] in
            guard let self, self.options.touch else { return }
            self.tickled()
        }
        mascot.toolTip = "Tap, hold or slide a finger along the bar"
        mascot.translatesAutoresizingMaskIntoConstraints = false
        lane.translatesAutoresizingMaskIntoConstraints = false
        lane.addSubview(mascot)
        NSLayoutConstraint.activate([
            mascotX, laneExtra,
            mascot.centerYAnchor.constraint(equalTo: lane.centerYAnchor),
            lane.heightAnchor.constraint(equalToConstant: 30),
        ])

        gauge.isHidden = true
        for stack in [optionsRow, repliesRow] {
            stack.orientation = .horizontal
            stack.alignment = .centerY
            stack.spacing = 6
            stack.detachesHiddenViews = true
        }
        optionsRow.isHidden = true
        [continueReply, yesReply, stopReply].forEach(repliesRow.addArrangedSubview)

        nowPlaying.present = { [weak self] views in self?.presentWidgetDetail(views) }
        clipboard.present = { [weak self] views in self?.presentWidgetDetail(views) }
        clipboard.close = { [weak self] in self?.show() }
        emoji.present = { [weak self] views in self?.presentWidgetDetail(views) }
        levels.present = { [weak self] views in self?.presentWidgetDetail(views) }
        levels.close = { [weak self] in
            if self?.detailKind == .widget { self?.show() }
        }
        git.onChange = { [weak self] in self?.updateLayout() }
        nowPlaying.onChange = { [weak self] in
            self?.updateLayout()
            // Headphones on and off with the music.
            self?.onNeedsRender?()
        }

        badge.font = .systemFont(ofSize: 15, weight: .bold)
        badge.textColor = .secondaryLabelColor
        badge.isHidden = true

        hostButton.isBordered = false
        hostButton.imagePosition = .imageOnly
        hostButton.target = self
        hostButton.action = #selector(hostTapped)
        hostButton.isHidden = true

        status.lineBreakMode = .byTruncatingTail
        status.maximumNumberOfLines = 1
        status.usesSingleLineMode = true
        status.translatesAutoresizingMaskIntoConstraints = false
        statusWidth.isActive = true
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        appButton.target = self
        appButton.action = #selector(appTapped)
        appButton.imagePosition = .imageOnly
        compact(appButton)
        appRow.orientation = .horizontal
        appRow.alignment = .centerY
        appRow.spacing = 6
        appCaption.font = .systemFont(ofSize: 14)
        appCaption.textColor = .secondaryLabelColor
        appCaption.lineBreakMode = .byTruncatingTail
        appCaption.translatesAutoresizingMaskIntoConstraints = false
        appCaption.widthAnchor.constraint(lessThanOrEqualToConstant: 240).isActive = true

        suggestionsItem.delegate = self
        suggestionsItem.allowsCollapsing = false
        suggestionsItem.allowsTextInputContextCandidates = false

        meetingLabel.lineBreakMode = .byTruncatingTail
        meetingLabel.textColor = .systemBlue

        focusButton.isBordered = false
        focusButton.target = self
        focusButton.action = #selector(focusTapped)
        focusButton.font = .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
        focusButton.translatesAutoresizingMaskIntoConstraints = false
        focusWidth.isActive = true
        focusButton.heightAnchor.constraint(equalToConstant: 30).isActive = true

        for (button, symbol, action) in [
            (ciButton, "arrow.triangle.pull", #selector(ciTapped)),
            (dockerButton, "shippingbox.fill", #selector(dockerTapped)),
            (serversButton, "network", #selector(serversTapped)),
        ] {
            button.target = self
            button.action = action
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
        }
        dockerButton.toolTip = "Docker containers"
        serversButton.toolTip = "Local servers"

        for label in [cpu, battery, clock] {
            label.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        }
        cpu.textColor = .secondaryLabelColor
        battery.textColor = .secondaryLabelColor
    }

    /// A start or stop button for each container.
    private func containerButtons() -> [NSButton] {
        guard case let .containers(containers) = docker else { return [] }
        return containers.prefix(8).enumerated().map { index, container in
            let button = NSButton(title: container.name, target: self, action: #selector(containerTapped(_:)))
            button.image = NSImage(systemSymbolName: container.isRunning ? "stop.fill" : "play.fill", accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.bezelColor = container.isRunning ? NSColor.systemGreen.withAlphaComponent(0.45) : nil
            button.tag = index
            return button
        }
    }

    private func actionButtons(_ actions: [AppAction], action: Selector) -> [NSButton] {
        actions.enumerated().map { index, appAction in
            let button = NSButton(title: appAction.title, target: self, action: action)
            button.tag = index
            button.toolTip = appAction.title
            setSymbol(appAction.symbol, on: button, description: appAction.title)
            return button
        }
    }

    /// Uses an SF Symbol when this macOS has it, otherwise keeps the button's title. Icon buttons
    /// are narrower than the Touch Bar's default, so more of them fit.
    private func setSymbol(_ name: String, on button: NSButton, description: String, compact makeCompact: Bool = true) {
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: description) else { return }
        button.title = ""
        button.image = image
        button.imagePosition = .imageOnly
        if makeCompact { compact(button) }
    }

    private func compact(_ button: NSButton) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: 50).isActive = true
    }

    private func button(_ title: String, color: NSColor?, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelColor = color
        button.isHidden = true
        return button
    }

    /// The app's menu: its buttons with their names, in a row you can swipe when they don't all
    /// fit, after the song that's playing on YouTube Music.
    private func appMenuButtons() -> [NSView] {
        var views: [NSView] = []
        var songWidth: CGFloat = 0
        if let context = appContext, let caption = AppActions.caption(for: context) {
            let song = NSTextField(labelWithString: caption)
            song.textColor = .secondaryLabelColor
            song.lineBreakMode = .byTruncatingTail
            song.translatesAutoresizingMaskIntoConstraints = false
            songWidth = min(240, song.fittingSize.width)
            song.widthAnchor.constraint(equalToConstant: songWidth).isActive = true
            views.append(song)
        }
        let named = appActions.enumerated().map { index, appAction -> NSButton in
            let button = NSButton(title: appAction.title, target: self, action: #selector(menuActionTapped(_:)))
            button.image = NSImage(systemSymbolName: appAction.symbol, accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            button.tag = index
            return button
        }
        views.append(swipeRow(named, maxWidth: menuRoom(besides: songWidth)))
        return views
    }

    /// The room a menu's row of buttons has: the bar's width, less the back and hand-back
    /// buttons, the gaps between them, and anything else beside the row.
    private func menuRoom(besides other: CGFloat = 0) -> CGFloat {
        let barWidth = touchBar.item(forIdentifier: Self.companionID)?.view?.window?.contentView?.bounds.width ?? 1000
        let buttons: CGFloat = 50 + 50
        let gaps = CGFloat(other > 0 ? 3 : 2) * Self.itemSpacing
        return max(200, barWidth - buttons - gaps - other - 4)
    }

    /// A row that scrolls sideways under your finger when it's wider than `maxWidth`.
    private func swipeRow(_ views: [NSView], maxWidth: CGFloat) -> NSView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        // Touch Bar buttons are roomier than the sizes AppKit works out before they're on the bar.
        let needed = stack.fittingSize.width + CGFloat(views.count) * Self.touchBarButtonPadding
        guard needed > maxWidth else { return stack }
        let width = maxWidth

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasHorizontalScroller = false
        scroll.hasVerticalScroller = false
        scroll.horizontalScrollElasticity = .allowed
        scroll.verticalScrollElasticity = .none
        scroll.documentView = stack
        scroll.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.widthAnchor.constraint(equalToConstant: width),
            scroll.heightAnchor.constraint(equalToConstant: 30),
            stack.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentView.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
        ])
        return scroll
    }

    private func row(_ views: [NSView], spacing: CGFloat) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = spacing
        stack.detachesHiddenViews = true
        return stack
    }
}
