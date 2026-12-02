# Changelog

## 0.4.1

**Lighter on your battery**
- Barkley rests when nobody can see him: with the display asleep, the screen locked, or a minute after you step away (when the Touch Bar dims), he stops animating and the busier widgets pause. Measured while away: 0.00% CPU, down from about 6%.
- Each frame of him is drawn once and reused, and slow moves use fewer frames a second.
- On battery or in Low Power Mode he skips the ongoing sway and breathing; faces and quick reactions carry on. Settings → Barkley can turn this off.
- Claude Code transcripts are only re-read when they change, and background checks run less often, with room to line up with other wakeups.

**App buttons in a menu**
- The app's buttons now live behind its icon: tap it for a menu of them, with their names. A row that doesn't fit scrolls.
- Docker Desktop's menu lists your containers, and YouTube Music's shows the song that's playing.
- The button that hands the Touch Bar back to the app is now a small icon beside back, so it never covers the menu.
- Claude's status uses its full width in every app.

## 0.4.0

The first public release. Everything below arrives together.

**Barkley himself**
- A little robot whose screen face shows how Claude Code is doing, in three shapes.
- His whole body moves: he sways, hops, shakes, trembles and breathes, and blinks and glances when he's idle.
- Tap him for one of eight animations, hold to tickle him, or slide a finger along the bar and he follows it.
- He strolls along the bar when you step away, naps after three minutes, yawns late at night and has a coffee in the morning.
- Outfits by the calendar: a Santa hat in December, party hats on New Year's, his birthday and yours, and sunglasses on Friday afternoons.

**With Claude Code**
- Live status in the style of Claude Code's own line, with a spinner word, a timer and what it's doing or just said.
- Allow, Always and Deny for permission prompts, and Claude's multiple-choice questions as buttons.
- To-do progress ("3/7 · Writing the tests"), a ring showing how full the context is, and a worried face when a command fails.
- Continue, Yes and Stop for Claude in Terminal or iTerm2.
- Short status while you're in another app, so that app's buttons get the room.

**The bar**
- Buttons for the app you're using, which change as you switch apps: Chrome follows the site (YouTube, YouTube Music), plus Slack, Notes, Docker Desktop, Cursor, VS Code, terminals, Finder, Teams and Zoom.
- Widgets: git branch, pull request checks, now playing in Music and Spotify, Docker containers, local servers, clipboard history, emoji, Do Not Disturb, focus timer, next meeting, CPU, battery and time.
- Brightness and volume like Apple's: slide on the icon, or tap for a full slider.
- Word suggestions while you type, which step aside for Apple's own in Apple's apps.
- Haptic clicks on the trackpad, and sounds for taps and for Claude, including 18 of Barkley's own.

**Settings**
- A switch for everything, and the bar's items in any order by dragging.

**Under the hood**
- One download for Intel and Apple silicon, a Homebrew cask, and a demo recorded from the real Touch Bar.
- Barkley puts his bar back if something else on the Mac takes it away.
