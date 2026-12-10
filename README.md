# PeakBar

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/joohann/PeakBar?label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-blue" alt="macOS 13 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon%20%26%20Intel-universal-blue" alt="Apple silicon and Intel">
  <img src="https://img.shields.io/badge/languages-10-green" alt="10 languages">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-lightgrey" alt="MIT license"></a>
</p>

<p align="center">
  English · Nederlands · Deutsch · Français · Español · 日本語 · 简体中文 · العربية · Türkçe · Bahasa Indonesia
</p>

A tiny macOS menu bar app that shows whether it is currently **Claude peak hours**, how much of your **session and weekly usage** you have used, and whether **status.claude.com** reports a disruption. It can notify you before peak hours start and end, when your session resets, and when you are running low.

<p align="center">
  <img src="docs/demo.gif" width="760" alt="PeakBar on a laptop: off-peak, peak hours, a disruption and the settings">
</p>

> Unofficial. Not affiliated with or endorsed by Anthropic.

## Features

**Menu bar**
- 🟢 off-peak, 🔴 peak hours, and a ⚠️ before the dot during a Claude disruption
- Session percentage next to the dot, e.g. `42%`, and the peak countdown during peak hours: `42% · Peak 2h`
- From 75% weekly usage an arc around the dot that fills with the week: orange, red from 90%
- Once your weekly limit will run out before the current session, the menu bar shows the week instead: `W 93%`. PeakBar learns from your own usage how much of the week one session takes (stored only on your Mac); until it has seen enough, it switches at 90%
- A red ⊗ once the weekly limit is used up, with a countdown to the reset: `2d 14h`
- A cloud with a stroke before the percentage when usage has not updated for 15 minutes, and a key instead of it when Claude Code is signed out, with a Sign in again button in the panel

**Panel**
- Session (5 hours) and weekly usage with reset times
- Weekly pace: a marker shows how much of the week has passed, so you see at a glance whether you are ahead
- Forecast, e.g. "At this pace you run out Thu 20:31", and a daily budget to stay on track
- Peak window in your own time zone, daylight saving handled on both sides
- Live Claude status with open incidents
- The gear flips the card over to the settings; refresh is an icon next to it

**Notifications**
- Before peak hours start and when they have ended; optionally also before they end (minutes ahead are adjustable)
- A session warning at 90%, and optionally when your session resets
- Weekly warnings at 75% and 90%, and when your pace runs out before the reset
- Claude disruptions and their recovery

**Claude app during peak hours** (optional)
- When you open the Claude desktop app during peak hours, PeakBar asks whether you really want to use it now. **Quit Claude** closes it again, **Open anyway** keeps it, and you can silence the question for the rest of the day. macOS cannot stop an app before it starts, so Claude is briefly visible. Claude Code in the terminal and claude.ai in the browser are not affected.

**Updates**
- Checks GitHub once a day for a new version, notifies you and shows an **Update** button on the card
- Downloads, verifies and installs the new version, then restarts. Powered by [Sparkle](https://sparkle-project.org)

In 10 languages, following your macOS language: English, Dutch, German, French, Spanish, Japanese, Simplified Chinese, Arabic, Turkish and Indonesian. Native Swift, about 4 MB, Apple silicon and Intel, macOS 13 or later.

## Settings

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/panel-ahead-dark.png">
    <img src="docs/panel-ahead-light.png" width="380" alt="PeakBar panel during peak hours, with session and weekly usage">
  </picture>
  &nbsp;&nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/panel-settings-dark.png">
    <img src="docs/panel-settings-light.png" width="380" alt="PeakBar settings on the back of the card">
  </picture>
</p>

All settings are on the back of the card (gear icon).

| Group | Setting | Default |
| --- | --- | --- |
| General | Open at login | off |
| | Updates: check once a day (with a **Check now** button) | on |
| Menu bar | Show session usage | on |
| | Show peak status | on |
| | Only during peak hours | on |
| | Ring at high weekly usage (arc from 75%, red from 90%; `W` when the week runs out first; ⊗ with reset countdown when full) | on |
| | Show disruptions (⚠️ before the dot) | on |
| Notifications | Peak hours start (at the start or 1 to 60 min before) | on, 5 min |
| | Peak ending soon (1 to 60 min before the end) | off, 5 min |
| | Peak hours over | on |
| | Session warning at 90% | on |
| | When your session resets | off |
| | Weekly limit warnings (75%, 90%, running out early) | on |
| | Claude disruptions and recovery | on |
| | New version available | on |
| Claude app during peak hours | Warn when opening: quit Claude or open it anyway, optionally not again today | off |

Each warning is sent at most once per session or week. macOS asks once for permission to show notifications.

## Updates

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/panel-update-dark.png">
    <img src="docs/panel-update-light.png" width="380" alt="PeakBar panel with a new version available and an Update button">
  </picture>
</p>

PeakBar checks for a new version once a day. When there is one, you get a notification and the card shows the new version with an **Update** button. Click it (or the notification) to see what is new; PeakBar then downloads the update, checks its signature, installs it and restarts. **Check now** on the back of the card checks right away.

Updates arrive from version 1.2.0 on. If you have 1.1.1 or older, install 1.2.0 once by hand.

## Install

1. Download `PeakBar-x.y.z.dmg` from [Releases](../../releases) and drag **PeakBar** to **Applications**.
2. Open PeakBar. The app is not notarized, so macOS warns you. Click **Done**.
3. Open **System Settings → Privacy & Security** and click **Open Anyway**.
4. Allow notifications when macOS asks.
5. Optional: tick **Open at login** on the back of the card.

Don't see the dot? Menu bar managers such as Hidden Bar or Bartender may hide new icons. Hold **⌘** and drag the dot to a visible spot.

## Where the data comes from

| What | Source |
| --- | --- |
| Peak hours | Calculated locally from the published window: weekdays 05:00 to 11:00 Pacific time. There is no official API. |
| Service status | [status.claude.com](https://status.claude.com) public Statuspage API, every 5 minutes. |
| Updates | `appcast.xml` in this repository, once a day. The download is the DMG from the GitHub release. |
| Usage | `api.anthropic.com/api/oauth/usage`, an **undocumented** endpoint that Claude Code's `/usage` also uses. It may change or stop working at any time. |

### Usage and your credentials

Usage only works if [Claude Code](https://docs.claude.com/en/docs/claude-code) is installed and you are logged in with `claude`. PeakBar then:

- reads Claude Code's access token from the macOS Keychain, read only, through `/usr/bin/security`: the tool Claude Code itself uses to store it, so macOS does not ask for your password (also not after Claude Code renews its token),
- keeps it in memory only, never logs it or writes it to disk,
- sends it only over HTTPS to the endpoint in `config.json`, identifying itself as PeakBar,
- when the token has expired, makes the smallest possible Claude Code call (one short answer from the smallest model, no tools, nothing saved) so **Claude Code renews its own token**. While Claude Code runs in a terminal, PeakBar first waits 15 minutes for it to do so. PeakBar never touches the refresh token.

Without Claude Code, peak hours and status still work.

## Build from source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```bash
scripts/build.sh            # build/PeakBar.app
scripts/build.sh install    # also install to /Applications and start
scripts/package.sh          # build/PeakBar-<version>.dmg
scripts/preview.sh          # build/preview.png, renders the panel offscreen
scripts/preview.sh docs     # also writes the README images and demo.gif to docs/
```

All names and settings live in `config.json`: app name, bundle id, version, peak window, URLs, poll intervals and signing. Renaming the app is a change in that one file.

### Updates

Every release is signed with an EdDSA key; the app only installs updates that carry a valid signature, and the feed itself is signed too. The public key is in `config.json`, the private key stays in the maintainer's Keychain (create it with `build/vendor/Sparkle-*/bin/generate_keys --account <update.keyAccount>`). Sparkle is downloaded by `scripts/build.sh` at the version pinned in `config.json` and checked against its SHA-256.

Releasing a new version:

1. Set `version` in `config.json` and add a `## <version>` section to `CHANGELOG.md` (it becomes the release notes in the update dialog).
2. Run `scripts/package.sh`. It builds the DMG, writes a signed `appcast.xml` and renders the README images in `docs/`.
3. Publish the GitHub release `v<version>` with the DMG.
4. Commit and push `appcast.xml`. Only then do installed apps see the update.

To sign and notarize with a Developer ID, set `signing.identity` and `signing.notaryProfile` (a `notarytool` keychain profile) in `config.json`; `scripts/package.sh` then does the rest.

## Translations

Texts live in `Resources/<lang>.lproj/Localizable.strings`. English is the source; missing or empty keys fall back to English. Improvements by native speakers are very welcome: open a pull request with the changed file.

```bash
scripts/i18n.sh             # report missing keys per language
scripts/i18n.sh new de      # create an empty German file with all keys
scripts/i18n.sh fill nl     # add only missing keys (empty) to Dutch
scripts/preview.sh && build/preview build/PeakBar.app build/preview-de.png -previewLanguage de   # check a language
```

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE)
