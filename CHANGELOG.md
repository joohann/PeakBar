# Changelog

## 1.6.3

### Security

- **Sparkle 2.11.2.** Fixes a [high severity issue](https://github.com/sparkle-project/Sparkle/security/advisories/GHSA-x8vx-9cjg-vr2f) in the component that installs updates, which affects apps signed like PeakBar. If macOS asks for an administrator password during an update, another program already running on your Mac could misuse that update to gain full control. If your updates ask for a password, install this version by hand from the DMG instead.

## 1.6.2

### Changed

- **Sparkle 2.11.1.** The component that installs updates is now the latest version, with its security fixes. The issues it fixes concern sandboxed apps, package installers and delta updates, none of which PeakBar uses.
- **Stricter update checks.** PeakBar now accepts only an update feed made for PeakBar itself, and refuses package installers and a change of signing key.

## 1.6.1

### Fixed

- **Usage comes back after the login expires.** Claude Code's login lasts 8 hours and is renewed only when Claude Code is used; `claude auth status`, which PeakBar relied on, does not renew it. PeakBar now renews it with the smallest possible Claude Code call (one short answer from the smallest model, nothing saved), and checks that the login really works again. With Claude Code running in a terminal it first waits 15 minutes for Claude Code to do it. This likely also ends most of the sign-ins that seemed needed several times a day.

## 1.6.0

### New

- **Sign in again from PeakBar.** When Claude Code is signed out, the panel shows a Sign in again button and a notification offers the same. PeakBar runs Claude Code's own `claude auth login`, which opens your browser; if that does not finish, Terminal opens with the command.
- **See when usage is not up to date.** After 15 minutes without a fresh reading, a cloud with a stroke stands before the percentage and the weekly arc is hidden; the panel shows when it was last updated, with a Refresh now button. A key replaces the percentage when you are signed out. Opening the panel retries at once.

### Fixed

- **Fewer forced sign-ins.** PeakBar no longer renews the Claude Code login itself while Claude Code is running, since two renewals at once can sign you out. It waits for Claude Code to renew it, and only renews itself after 15 minutes without Claude Code running, or after an hour.

## 1.5.0

### New

- **The week takes over when it runs out first.** Once your weekly limit will run out before the current session, the menu bar shows the weekly percentage, e.g. `W 93%`, and the panel says so. PeakBar learns from your own usage how much of the week one session takes; until it has seen half a session, it switches at 90%.

### Fixed

- **Clearer message when Claude Code is signed out.** When the login can no longer be renewed, PeakBar now says so and tells you to run `claude auth login` in Terminal, instead of asking you to open Claude Code.

## 1.4.0

### New

- **Think twice before opening Claude during peak hours.** An optional setting (off by default) asks, when you open the Claude desktop app during peak hours, whether you want to use it now. Quit it again, open it anyway, or silence the question for the rest of the day.
- **New menu bar icons.** Off-peak stays green, peak hours are now red. From 75% weekly usage an arc around the dot fills with the week (orange, red from 90%), instead of a full ring from 80%.
- **Weekly limit reached in the menu bar.** Once the week is used up, a red circle with a white cross replaces the dot and the menu bar counts down to the weekly reset, e.g. `2d 14h`, instead of showing the session percentage and peak countdown.

## 1.3.2

### New

- **Show disruptions setting.** A switch under Menu bar hides the ⚠️ in the menu bar. Disruption notifications have their own switch, as before.

### Fixed

- **Dutch labels fit.** "Sessie op 90%" and "Waarschuwing weeklimiet" are no longer cut off in the settings.

## 1.3.1

### Changed

- **Disruptions get a caution sign.** During a Claude disruption a yellow ⚠️ now stands before the dot in the menu bar, instead of the dot turning red. The dot keeps showing peak or off-peak, and is no longer confused with the red ring at 90% weekly usage.

### Fixed

- **Arabic reads right to left.** The panel and the settings are mirrored in Arabic, with the switches on the left and the bars filling from the right.

## 1.3.0

### New

- **10 languages.** PeakBar now also speaks German, French, Spanish, Japanese, Simplified Chinese, Arabic, Turkish and Indonesian, next to English and Dutch. It follows your macOS language.

## 1.2.1

### Fixed

- **No more duplicate usage warnings.** The usage API sometimes reports the same reset as 00:59:59 and sometimes as 01:00:00, which PeakBar took for a new session and warned again. Reset times are now rounded to the minute.
- **The card always opens on the front.** Closing the panel while the settings were showing used to leave the card turned over.

### Changed

- **New settings card.** Settings are grouped like System Settings, with an icon and a switch per row and a small menu for the minutes. All notifications are in one group; the status page link is on the front of the card only.
- **Fewer notifications by default.** The session warning is now only sent at 90% (no longer also at 80%), and "Peak ending soon" (formerly "Peak hours end") and "When your session resets" are off by default. Existing settings are kept.
- Clearer names for the two peak-end notifications: "Peak ending soon" and "Peak hours over".

## 1.2.0

### New

- **Updates from within the app.** PeakBar checks GitHub once a day for a new version. When there is one, you get a notification and an **Update** button on the card; one click downloads, verifies and installs it, then restarts PeakBar. Powered by [Sparkle](https://sparkle-project.org).
- Settings: **Check for updates** with a **Check now** button, and **Notify when an update is available**. The back of the card also shows the version.

### Security

- Updates and the update feed are signed with an EdDSA key; unsigned or altered updates are refused.

### Note

- Version 1.1.1 and older have no updater: install this version once by hand, later versions arrive by themselves.

## 1.1.1

### Fixed

- **No more repeated Keychain password prompts.** The token is now read through `/usr/bin/security`, which macOS already trusts for Claude Code's Keychain item. "Always Allow" used to be lost whenever Claude Code renewed its token or the app was rebuilt.

### Changed

- Settings card is about a quarter shorter: minute steppers sit on the same line as their notification.

## 1.1.0

### New

- **Settings on the back of the card.** The gear icon flips the panel over to all settings; **Done** flips it back.
- **Refresh as an icon.** The refresh button is now an icon next to the gear and spins while loading.
- **Weekly pace.** The week bar shows a marker for how much of the week has passed, so you can see at a glance whether you are ahead of schedule.
- **Weekly forecast.** A line under the week bar tells you where your current pace leads, for example "At this pace you run out Thu 20:24" or "On track: about 42% at the reset".
- **Daily budget.** Shows how much of the weekly limit you can use per remaining day to stay on track.
- **Weekly usage ring.** The menu bar dot gets an orange ring at 80% weekly usage and a red ring at 90%.
- **Notifications** (each can be switched off on the back of the card):
  - Peak hours: before they start (0 to 60 minutes ahead, 0 = at the start), before they end (1 to 60 minutes ahead), and when they have ended. Scheduled with macOS ahead of time, so they arrive on time.
  - Session: warnings at 80% and 90% of the 5-hour session, and a notification when the session resets.
  - Week: warnings at 75% and 90%, and when the current pace runs out before the reset. Each is sent at most once per week.
  - Claude status: when status.claude.com reports a disruption and when it is resolved.
- **Peak status only during peak hours.** Outside peak hours the menu bar shows just the session percentage, e.g. "42%"; during peak hours it shows "42% · Peak 2h".

### Changed

- The menu bar percentage is always the 5-hour session.
- "Open status page" moved to an icon next to Claude status; "Quit" moved to the back of the card.

### Under the hood

- Settings are one value object (`AppSettings`), stored in `UserDefaults`.
- Notification rules live in `NotificationPlanner`, which has no side effects; delivery goes through `UserNotificationService`.
- Weekly pace, forecast and daily budget are calculated in `WeekPace`.
- New English and Dutch strings for all of the above.

## 1.0.0

First release: peak hours, session and weekly usage, and live Claude status in the menu bar.
