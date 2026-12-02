# Barkley

**A tiny robot companion that lives on your MacBook's Touch Bar.**

Barkley shows what Claude Code is doing, lets you answer its permission prompts and questions from the Touch Bar, and gives every tap a haptic click. His screen face shows how things are going: blue when calm, orange while Claude works, yellow when a command fails, red when you're needed and green when it's done. He also hops, wobbles, follows your finger and dresses up for the holidays.

![Barkley on the Touch Bar: Claude works through a to-do list, a build fails, Barkley asks to allow git push, asks which outfit to wear, then celebrates](docs/demo.gif)

| | |
|---|---|
| ![Working through a to-do list: 0/3 · Drawing the robot](docs/working.png) | ![A command failed: Barkley looks worried](docs/failed.png) |
| ![Asking whether Claude Code may run git push, with Allow, Always, Deny and answer-in-Claude buttons](docs/needs-you.png) | ![A question from Claude, with its options as buttons](docs/question.png) |

## Install

**Download:** get `Barkley-<version>.zip` from [Releases](https://github.com/Abdulbaxit/barkley/releases), unzip it and drag Barkley to Applications. It runs on Intel and Apple silicon Touch Bar MacBook Pros. Barkley isn't notarized (that needs a paid Apple developer account), so the first time, macOS says it can't check it: open **System Settings → Privacy & Security** and choose **Open Anyway**.

**Homebrew:**

```sh
brew install --cask abdulbaxit/barkley/barkley
```

**From source** (needs only the Command Line Tools, `xcode-select --install`; Xcode isn't needed):

```sh
git clone https://github.com/Abdulbaxit/barkley.git
cd barkley
scripts/build.sh
open build/Barkley.app
```

Barkley lives in the menu bar (look for the little robot). Choose **Play demo** to watch a made-up Claude Code session without connecting anything.

What's new in each version is in the [changelog](CHANGELOG.md).

## What it does

### With Claude Code

- **Live status for every session**, in the style of Claude Code's own line: a spinner word with a running timer ("Puttering… 12s"), then what Claude is doing ("Editing page.tsx", "Running npm test") or the latest line it wrote, "Needs you", and "Done in 1m 12s" with its last line. Claude Code chooses its own spinner word on screen and doesn't share it, so Barkley picks his own from a list of his own words. It shows the icon of the app the session runs in (Claude, Cursor, VS Code, Terminal…); tap it to bring that app to the front.
- **Its to-do list as progress:** "3/7 · Writing the tests".
- **How full its context is**, as a small ring: green, yellow past half, red past 80%, when it's time for `/compact` or a fresh session.
- **Permission prompts on the Touch Bar:** Allow, Always, Deny, or ↩︎ to answer in Claude Code instead. If you don't answer within about two minutes, Claude Code asks you the usual way.
- **Claude's questions on the Touch Bar:** when Claude asks a multiple-choice question, its options become buttons. For questions where you can pick several, tick them and tap Done.
- **A worried face** when one of Claude's commands fails, so you notice without reading the log.
- **Quick replies** when Claude Code runs in Terminal or iTerm2: Continue and Yes when it's waiting for you, Stop (Esc) while it works. Barkley types into the exact tab Claude runs in, and only while Claude is the program in front there. Inside an editor's Claude panel there's no tab to type into, so use the Esc key on the bar instead.

### Barkley himself

- **Tap him** and he plays one of eight little animations (heart eyes, a wink, dizzy wobbles, a party…), never the same one twice in a row. **Hold** to tickle him. **Slide a finger** along the bar and he watches it and leans towards it.
- **His whole body moves:** he sways while Claude works, shakes when he needs you, trembles when a command fails, hops when things finish, bobs while you type and breathes while he naps. You can keep him still in Settings.
- **He strolls along the bar** when you step away, and runs back when you return. After three minutes he naps.
- **A wardrobe** in Settings, with a live preview:
  - **Hats:** Santa, party, beanie, cap (forwards or backwards), crown, top hat, chef's hat, hard hat, wizard hat, flower crown, detective hat, sleep cap and prayer cap.
  - **Glasses:** sunglasses, round, heart, a monocle or an eye patch.
  - **Other pieces:** headphones or earrings, a bow tie, tie, scarf or bandana, a moustache or rosy cheeks.
  - **Colours:** five body colours and five eye colours.
  - **Any emoji as a sticker,** by his ear, on his head, pinned on or in his hand.

  Save looks by name, switch them from the menu bar's **Outfit** menu, or let him surprise you with a new one every day.
- **Outfits for the day,** each of which you can turn off:
  - **Holidays:** a Santa hat in December, a prayer cap for Eid al-Fitr and Eid al-Adha (from the Islamic calendar), a crescent moon in Ramadan, a green scarf and 🇵🇰 on 14 August, party hats for New Year and birthdays, a pumpkin at Halloween, heart glasses on Valentine's Day and sunglasses on Friday afternoons.
  - **The app you're in:** a backwards cap and round glasses for coding (Cursor, VS Code, terminals), a beanie for browsing, popcorn on YouTube, headphones on YouTube Music or Spotify, a speech bubble in Slack or WhatsApp, a tie and headset in Zoom, glasses and a pencil in Notes, and a whale in Docker.
  - **What Claude is doing:** headphones while it works, a coffee while it rests, confetti when it's done.
  - **What's happening:** headphones while music plays, a hard hat while Claude builds or tests, a detective hat while it searches, a chef's hat when he's "Cooking", and a sleep cap late at night.
  - In Settings each app type and moment can use Barkley's pick, nothing, your look or one of your saved looks. **Follow the app** and **What Claude is doing** each have their own switch, and Follow the app is also in the menu bar's **Outfit** menu. Your look comes back afterwards.
- **Time of day:** heavy eyelids and yawns late at night, and a stretch and a coffee when you're back in the morning.
- **Haptic feedback.** The Touch Bar has no motor of its own, so Barkley clicks the trackpad's Taptic Engine: a click on every tap, two firm clicks when Claude needs you, a softer one when it finishes. Light, medium, strong or max, or off.
- **Sounds:** a short sound on every tap, and optionally when Claude needs you or finishes. Barkley has 18 interface sounds of his own (tap, click, soft pop, droplet, wood, glass, chime, swoosh…), made in the app rather than recorded, or pick from macOS's sound effects or add your own. They play as you pick them; set the volume, or turn them off.

**Light on your battery.** When nobody can see him (the display asleep, the screen locked, or a minute away, when the Touch Bar dims), Barkley stops animating and his busier widgets rest, so he uses next to no power; everything catches up the moment you're back. Each frame of him is drawn once and reused, and on battery or in Low Power Mode he skips the ongoing sway and breathing (you can turn that off in Settings).

He only reads how long it's been since your last key or click, never what you type (word suggestions, below, are separate and optional).

### Widgets

They appear when there's something to show, and the least useful step aside when the bar is full.

- **Git:** the branch and how many files have changed in the folder Claude Code is working in. Tap to copy the branch name.
- **Pull request checks** for that branch, through the `gh` command: ✓, ✗ or running, with a tap when they finish. Tap to open the PR.
- **Now playing** in Music or Spotify, with the artwork. Tap for previous, play/pause, next and a slider to skip through the song.
- **Docker containers:** how many are running; tap for the list and start or stop one. Barkley never removes containers or images.
- **Local servers** you're running (Node, Python, Postgres…): tap for the list; web servers open in the browser, databases copy their address.
- **Clipboard history:** the last dozen things you copied; tap one to paste it.
- **Emoji:** a scrolling row, with the ones you use most first. Tap to type.
- **Do Not Disturb**, through a Shortcut you make once (see below).
- **Focus timer:** tap ⏱ for a 15, 25 or 50-minute session; the button fills as time passes, and the trackpad taps you when it's over.
- **Your next meeting**, from macOS Calendar, with a Join button for Zoom, Meet, Teams and Webex links. Off until you turn it on, because it asks for Calendar access.

### Everyday bits

- **Word suggestions while you type**, like Apple's. In Apple's own apps (Notes, Mail, Safari, Messages, Pages…) Barkley steps aside so Apple's suggestions show; everywhere else he shows his own, from macOS's on-device spell checker. Terminals and password fields are left alone.
- **Buttons for the app you're using.** The app's icon sits on the bar and changes as you switch apps; tap it and that app's buttons open as a menu, each pressing one of the app's own keyboard shortcuts.

  | App | Buttons |
  |---|---|
  | Chrome, Safari, Edge, Brave, Arc, Firefox | Back, forward, reload, address bar, previous and next tab, new tab, reopen closed tab |
  | …on YouTube | Back and forward 10 seconds, play/pause, next video, mute, captions, theatre mode, full screen |
  | …on YouTube Music (site or app) | Previous, play/pause, next, and the song that's playing |
  | Slack | Jump to, all unreads, threads, direct messages, activity, huddle, mark all read |
  | Notes | New note, title, heading, body, checklist, tick an item, table, search |
  | Docker Desktop | Your containers, to start and stop |
  | Cursor | Chat, edit with AI, go to file, commands, terminal |
  | VS Code | Go to file, commands, search, terminal |
  | Terminal, iTerm, Warp | New tab, clear, Ctrl-C |
  | Finder | New folder, go to folder, show hidden files |
  | Teams | Mute, camera |
  | Zoom | Mute, video, share screen |
  | Anything else | Previous, play/pause, next |

  Browsers follow the site from the window's title, through the Accessibility permission Barkley already has. Tap the app's icon and all its buttons open as a menu, with their names; swipe if they don't all fit. The menu's last button hands the Touch Bar back to the app itself, and Barkley in the Control Strip brings him back.

- An Esc key, CPU, battery and the time. The Control Strip (brightness, volume, Siri) stays on the right, or Barkley can cover the whole bar and bring his own **brightness and volume**, which work like Apple's: touch the icon and slide to change it there and then, or tap it for a full-width slider that closes itself after a few seconds.
- **Settings** (⌘, from the menu): every part has its own switch, and you **drag the Touch Bar items into any order**, with a gap that splits the left side from the right.

## Connect Claude Code

Choose **Connect Claude Code…** in Barkley's menu. It writes a small hook script to `~/Library/Application Support/Barkley/` and adds it to `~/.claude/settings.json`, saving a backup of that file first. Start a new Claude Code session and Barkley follows along. **Disconnect Claude Code** removes the hooks again.

If you connected an older Barkley, choose **Update Claude Code Connection…** once, so new sessions also report failed commands and to-do lists.

How it works:

- Status events (prompt sent, tool used, failed, finished, …) run as background hooks, so they never slow Claude Code down.
- Permission prompts and questions go through a `PermissionRequest` hook that waits for your answer on the Touch Bar. Turn off **Answer permission prompts and questions on the Touch Bar** to only show the status.
- The hook posts to a server on `127.0.0.1` with a random token that only your user account can read. If Barkley isn't running, the hook exits quietly and Claude Code carries on as normal.

## Do Not Disturb

macOS doesn't let apps switch Focus modes themselves, so the moon button runs a Shortcut. Make it once: in Shortcuts, create a shortcut named **Barkley Do Not Disturb** with a single **Set Focus** action set to **Do Not Disturb** and **Toggle**. macOS doesn't let apps read whether Focus is on either, so the moon follows your taps on it.

## Permissions

macOS asks for each of these the first time it's needed:

- **Accessibility**, for Esc, the app buttons, pasting from clipboard history, typing emoji and the media, brightness and volume keys. Builds signed differently count as a new app, so macOS asks again after rebuilding; run `scripts/make-dev-cert.sh` once and `scripts/build.sh` signs with a local certificate that keeps the permission.
- **Input Monitoring**, for word suggestions: Barkley follows only the word you're typing, keeps it in memory, and never saves or sends it. Turn suggestions off and the permission isn't used.
- **Automation**, for quick replies (Terminal or iTerm2) and now playing (Music or Spotify).
- **Calendar**, only if you turn on the next-meeting widget.

## Privacy

Everything stays on your Mac. Clipboard history is kept in memory only, and anything a password manager marks as secret is skipped. The only network requests Barkley makes are for Spotify's album artwork while Spotify plays; the pull request widget runs `gh`, which talks to GitHub with your own login.

## Private APIs

Showing a bar in every app uses private DFRFoundation and AppKit calls, and the haptics use MultitouchSupport. MTMR, Pock and HapticKey use the same ones. That means Barkley can't be on the Mac App Store, and a future macOS update could break it.

## Uninstall

Choose **Disconnect Claude Code** in Barkley's menu first, so its hooks come out of `~/.claude/settings.json`, then quit Barkley and move it to the Bin. Its files are in `~/Library/Application Support/Barkley`.

## Development

- `scripts/build.sh [debug]` builds `build/Barkley.app`.
- `scripts/release.sh` builds the universal zip for a GitHub release and prints the SHA-256 for the Homebrew cask in `packaging/homebrew/`.
- `scripts/record-demo.sh` records `docs/demo.gif` from the real Touch Bar, using `Barkley --showcase`.
- `scripts/make-icon.sh` redraws `Resources/AppIcon.icns` from the same robot.

Developed on a 13-inch MacBook Pro (2019, Intel) with macOS 15.

## Roadmap

- **0.6:** shareable presets for the bar and the wardrobe, and plugins: any script that prints a line becomes a widget.

## Credits

Barkley stands on the shoulders of three MIT-licensed projects: [MTMR](https://github.com/Toxblh/MTMR) and [Pock](https://github.com/pock/pock) showed how to put a custom bar on the Touch Bar, and [HapticKey](https://github.com/niw/HapticKey) showed how to click the trackpad's Taptic Engine.

Barkley isn't affiliated with Anthropic. Claude and Claude Code are trademarks of Anthropic.

## Licence

MIT © 2026 Abdul Basit. See [LICENSE](LICENSE).
