<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="PokeMe icon">
</p>

<h1 align="center">PokeMe</h1>

<p align="center">
  <a href="https://github.com/Kaonashi-42/pokeme/actions/workflows/ci.yml"><img src="https://github.com/Kaonashi-42/pokeme/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/Kaonashi-42/pokeme/badges/coverage.json" alt="Coverage">
  <a href="https://github.com/Kaonashi-42/pokeme/releases/latest"><img src="https://img.shields.io/github/v/release/Kaonashi-42/pokeme?sort=semver" alt="Latest release"></a>
</p>

A macOS menu bar app that takes over your whole screen when a meeting is about to start, so you never miss one.
Inspired by [In Your Face](https://www.inyourface.app/).

![The PokeMe overlay for a meeting starting in a minute](docs/overlay.png)

## Features

- Full-screen alert on every display with a sound and a countdown, at start or 1, 2 or 5 minutes before.
- One-click **Join** for Zoom, Meet, Teams, Webex, Whereby, FaceTime and Chime. <kbd>Return</kbd> joins, <kbd>Esc</kbd> dismisses.
- Uses the calendars in Calendar.app; skips all-day, declined and canceled meetings.

## Install

Requires macOS 14 or later.

1. Download the zip from the [latest release](https://github.com/Kaonashi-42/pokeme/releases/latest), unzip it and move PokeMe to Applications.
   Optionally verify it: `gh attestation verify PokeMe-<version>.zip --repo Kaonashi-42/pokeme`
2. The app isn't notarized: on first launch, click **Open Anyway** in System Settings › Privacy & Security.
3. Allow calendar access. PokeMe only reads your events.

Or build it: `make install` (Xcode 26.6+).

## Development

`make` lints, tests and builds. Other targets: `install`, `format`, `coverage`, `package`, `icon`, `screenshot`.

To release, run **Actions › Release** on `main` and pick `patch`, `minor` or `major`.

## Security

Calendar invites are untrusted. PokeMe is sandboxed with calendar access only, makes no network connections,
joins only known video services over `https`, and asks for a click before joining invites you haven't accepted.
See [SECURITY.md](SECURITY.md) to report a vulnerability.

## Troubleshooting

- **No meetings listed**: grant access in System Settings › Privacy & Security › Calendars.
- **Access asked again after an update**: builds are ad-hoc signed, so macOS sees each one as a new app.
- **Logs**: `log stream --predicate 'subsystem == "com.pokeme.app"'`
