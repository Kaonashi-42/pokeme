<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="PokeMe icon">
</p>

<h1 align="center">PokeMe</h1>

<p align="center">
  <a href="https://github.com/Kaonashi-42/pokeme/actions/workflows/ci.yml"><img src="https://github.com/Kaonashi-42/pokeme/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/Kaonashi-42/pokeme/badges/coverage.json" alt="Coverage">
  <a href="https://github.com/Kaonashi-42/pokeme/releases/latest"><img src="https://img.shields.io/github/v/release/Kaonashi-42/pokeme?sort=semver" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
</p>

A macOS menu bar app that takes over your whole screen when a meeting is about to start, so you never miss one.
Inspired by [In Your Face](https://www.inyourface.app/).

![The PokeMe overlay for a meeting starting in a minute](docs/overlay.png)

## Features

- Full-screen alert on every display, even over full-screen apps, with a sound and a live countdown.
- One-click **Join** for Zoom, Google Meet, Teams, Webex, Whereby, FaceTime and Chime links.
  <kbd>Return</kbd> joins meetings you accepted, <kbd>Esc</kbd> dismisses, or snooze for a minute.
- Works with every account in Calendar.app (iCloud, Google, Exchange…); pick which calendars to watch.
- Alert at start, or 1, 2 or 5 minutes before.
- Skips all-day, declined and canceled meetings.
- Launch at login.

## Install

1. Download `PokeMe-<version>.zip` from the [latest release](https://github.com/Kaonashi-42/pokeme/releases/latest).
   It runs natively on Apple silicon and Intel, macOS 14 or later.
2. Recommended: check that the download was built by this repository, with the [GitHub CLI](https://cli.github.com):
   `gh attestation verify PokeMe-<version>.zip --repo Kaonashi-42/pokeme`
3. Unzip it and move PokeMe to Applications.
4. The app is not notarized, so macOS can't check it for you: on first launch, click **Open Anyway** in
   System Settings › Privacy & Security.
5. Allow full calendar access. macOS has no read-only option; PokeMe never changes your events.

Or build it yourself: clone the repository and run `make install` (requires Xcode 26.6 or later).

Click the hand in the menu bar for today's meetings and settings; **Preview Overlay** shows the alert right away.

## Development

Requires Xcode 26.6 or later.

| Command           | What it does                                                 |
| ----------------- | ------------------------------------------------------------ |
| `make`            | Lint, test and build `PokeMe.app`                            |
| `make install`    | Build, replace `/Applications/PokeMe.app` and relaunch it    |
| `make lint`       | Check style (`swift format`, rules in `.swift-format`)       |
| `make format`     | Fix style issues                                             |
| `make test`       | Run the unit tests                                           |
| `make coverage`   | Run the tests and print line coverage                        |
| `make package`    | Build the universal app and zip it (`VERSION=1.2.0` optional) |
| `make icon`       | Regenerate the app icon                                      |
| `make screenshot` | Regenerate `docs/overlay.png`                                |

CI runs lint and tests with coverage on every pull request and push to `main`. Coverage covers the `PokeMeCore` logic; the app
target is UI and calendar glue.

### Releasing

In GitHub, run **Actions › Release › Run workflow** on `main` and choose `patch`, `minor` or `major`. It tests,
tags the next semver version, builds the universal app and publishes a release listing the commits since the previous
tag.

## Security

Anyone can send a calendar invite, so event content is treated as untrusted:

- The app runs in the App Sandbox with only calendar access. It makes no network connections itself: macOS syncs the
  calendars, and meeting links open in your browser or their default app.
- Only links to known video services can be joined, always over `https`.
- Invites you haven't accepted still alert, but joining them takes a click. The overlay shows who sent them.
- The overlay ignores clicks and keys for 0.8 s after it appears, so typing in another app can't join a call.

CI runs CodeQL on the Swift code and [zizmor](https://docs.zizmor.sh) on the workflows for every pull request, push to
`main` and weekly; Dependabot keeps the pinned actions and zizmor up to date.

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## Troubleshooting

- **No meetings listed**: give PokeMe full access in System Settings › Privacy & Security › Calendars.
- **Calendar access asked again after an update or a local rebuild**: builds are ad-hoc signed, so macOS sees each one
  as a new app.
- **Logs**: `log stream --predicate 'subsystem == "com.pokeme.app"'`
