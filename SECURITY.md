# Security Policy

## What "security" means for this repo

DisplayFix is a small, local macOS menu bar app. It has no network code, no accounts and no server. It does three things:

| Area | What it does |
|---|---|
| **Display control** | Changes each external display's mode through CoreGraphics (`CGConfigureDisplayWithDisplayMode`), then restores it. |
| **Reading display info** | Reads display, screen and color-space properties through CoreGraphics and AppKit. |
| **Login item** | Registers or removes itself as a login item through `SMAppService`. |

It writes a log to `~/Library/Logs/DisplayFix/displayfix.log` and one preference, `autoFixAfterWake`, to its own defaults.
A problem that matters here is one that makes it do something outside that list: run a command, read or write a file it
shouldn't, or leave a display in a state that a normal user can't recover from.

## Reporting a vulnerability

Open a private GitHub Security Advisory on this repo:
[github.com/eengelking/displayfix](https://github.com/eengelking/displayfix) → the "Security" tab →
"Report a vulnerability". That is GitHub's built-in private disclosure, so the report stays visible only to the
maintainer until it is resolved.

Please don't file a public issue for a suspected vulnerability. This repo is public, so a public issue discloses it
before there is a fix.

## Supported versions

Only the latest release gets fixes.

## What to expect

This is a solo-maintained project, so response times aren't guaranteed, but reports are read and taken seriously.
A valid report is fixed in a normal PR, with an entry under "Security" in `CHANGELOG.md`.
