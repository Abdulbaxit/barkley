# Changelog

## 0.5.2

**Simpler**
- Removed the git branch, pull request checks and Docker widgets from the bar. Docker Desktop's own menu still lists your containers to start and stop, and Barkley no longer runs `git` or `gh` in the background.

## 0.5.1

**Simpler**
- Removed quick replies (Continue, Yes and Stop for Claude in Terminal or iTerm2), the Do Not Disturb button and the next-meeting widget, along with the Automation and Calendar permissions they needed.
- Removed Claude's to-do progress from the status.
- Removed the focus timer.
- A shorter menu bar menu: haptics, disconnecting Claude Code and the wardrobe are in Settings, and the demo is gone from the menu.
- Answering permission prompts and questions on the Touch Bar is always on, and Barkley always steps aside for Apple's own suggestions in Apple's apps; neither needs a switch any more.

## 0.5.0

**A wardrobe for Barkley**
- Dress him up in Settings → Wardrobe, with a live preview: 15 hats, five kinds of glasses, headphones or earrings, a bow tie, tie, scarf or bandana, a moustache or rosy cheeks, five body colours, five eye colours, and any emoji as a sticker.
- Save looks by name and switch them from the menu bar's new Outfit menu, or get a surprise look every day.
- A line under the preview says what he's wearing on top of your look right now, and which setting it comes from.

**Outfits that follow along**
- Follow the app: a backwards cap and round glasses for coding, a beanie for browsing, popcorn on YouTube, headphones for music, a speech bubble in Slack, a tie in Zoom, a pencil in Notes and a whale in Docker. Each can be Barkley's pick, nothing, your look or a saved look, and the whole thing has its own switch, in Settings and in the Outfit menu.
- What Claude is doing: headphones while it works, a coffee while it rests, confetti when it's done, with its own switch.
- What's happening: headphones while music plays, a hard hat while Claude builds or tests, a detective hat while it searches, a chef's hat when he's cooking, a sleep cap late at night.

**More holidays**
- Eid al-Fitr and Eid al-Adha (from the Islamic calendar), Ramadan, 14 August, Halloween and Valentine's Day, alongside Christmas, New Year, birthdays and Friday sunglasses.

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
