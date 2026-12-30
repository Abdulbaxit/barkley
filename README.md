

https://github.com/user-attachments/assets/187d6d7f-597d-4fe9-8aeb-0268dfc572fa



# Barkley

**A tiny robot companion that lives on your MacBook's Touch Bar.**

Barkley shows what Claude Code is doing and lets you answer its permission prompts without leaving the keyboard. His face turns orange while Claude works, red when you're needed and green when it's done.

![Barkley on the Touch Bar: Claude works, a build fails, Barkley asks to allow git push, asks which outfit to wear, then celebrates](docs/demo.gif)

| | |
|---|---|
| ![Claude Code working, with what it's doing](docs/working.png) | ![A command failed: Barkley looks worried](docs/failed.png) |
| ![Asking whether Claude Code may run git push, with Allow, Always, Deny and answer-in-Claude buttons](docs/needs-you.png) | ![A question from Claude, with its options as buttons](docs/question.png) |

## Install

```sh
brew install --cask abdulbaxit/barkley/barkley
```

Or download the zip from [Releases](https://github.com/Abdulbaxit/barkley/releases) and drag Barkley to Applications. He runs on Intel and Apple silicon MacBook Pros with a Touch Bar, and lives in the menu bar.

**The first time you open him**, macOS says it can't check the app, because notarizing needs a paid Apple developer account. Open **System Settings → Privacy & Security** and choose **Open Anyway**. Barkley is open source and has no analytics, and you can [build him yourself](#development).

Then choose **Connect Claude Code…** in Barkley's menu and start a new Claude Code session.

## What he does

- **Live Claude Code status:** what it's doing, for how long, and how full its context is.
- **Prompts on the Touch Bar:** tap Allow, Always or Deny, or pick an answer to Claude's question.
- **Haptic taps:** he clicks the trackpad, so Touch Bar buttons feel real.
- **A personality:** he hops, naps, follows your finger, and has a wardrobe of hats, glasses and holiday outfits.
- **Useful widgets:** now playing, local servers, clipboard history and emoji.
- **Buttons for the app you're in:** browsers, YouTube, Slack, VS Code, Cursor, Zoom and more.
- **Light on battery:** he stops animating when nobody can see him.

Every part has its own switch. See [everything Barkley does](docs/features.md) and the [changelog](CHANGELOG.md).

## Privacy and permissions

Everything stays on your Mac. Clipboard history is kept in memory only, and anything a password manager marks as secret is skipped. The only network requests Barkley makes are for Spotify's album artwork while Spotify plays.

macOS asks for **Accessibility** (Esc, app buttons, pasting), **Input Monitoring** (word suggestions, optional) and **Automation** (now playing) when each is first needed. [What each one is for](docs/features.md#permissions-in-detail).

Barkley uses private Apple APIs to show a bar in every app, so a future macOS update could break him. [More on that](docs/features.md#private-apis).

## Uninstall

Choose **Disconnect** in Barkley's Settings → Claude Code first, so its hooks come out of `~/.claude/settings.json`, then quit Barkley and move it to the Bin. Its files are in `~/Library/Application Support/Barkley`.

## Development

You only need the Command Line Tools (`xcode-select --install`), not Xcode:

```sh
git clone https://github.com/Abdulbaxit/barkley.git
cd barkley
scripts/build.sh
open build/Barkley.app
```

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
