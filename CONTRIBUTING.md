# Contributing

Thanks for considering a contribution to DisplayFix. This doc covers what belongs here, how to set up, how to propose a
change, and how it gets merged.

## What belongs in this repo

DisplayFix is a small macOS menu bar app with two jobs:

1. **Recover a display link.** One click drops each external display to a lower mode and restores it, which forces the link to retrain
   and clears the corrupted text some displays show after they power off.
2. **Show monitor settings side by side**, so you can see what differs between one monitor and another when you troubleshoot.

A change fits if it makes either job better or more reliable on more setups. Some things are out on purpose:

- **Not a display manager.** It doesn't replace Settings > Displays, BetterDisplay or `displayplacer`.
- **No network code.** It runs locally, collects nothing and sends nothing.
- **No private APIs.** Public CoreGraphics, AppKit and ServiceManagement only, so it keeps working across macOS releases.

If your idea needs one of those, open an issue and say why before writing code.

## Setting up

You need macOS 14 or later and the Xcode command line tools (`xcode-select --install`), which provide `swiftc`.

```sh
git clone https://github.com/eengelking/displayfix.git && cd displayfix
./build.sh                 # compiles Sources/*.swift into DisplayFix.app, ad-hoc signed
open DisplayFix.app
```

The code is two files under `Sources/`:

| File | Holds |
|---|---|
| `main.swift` | The menu bar item and icon, the right-click menu, and the fix itself (`runFix`, `pickLowMode`). |
| `DisplayInfo.swift` | Reading display settings (`monitorInfo`) into the sections the Monitors menu shows. |

To rebuild and relaunch while you work: `pkill -x DisplayFix; ./build.sh && open DisplayFix.app`.

## Checks to run

There is no test suite yet, because the app drives real displays. Before you open a PR:

```sh
./build.sh      # must succeed with no errors
```

Then run the app and check what you changed by hand: click the icon (the fix), open the right-click menu, and look at the
Monitors submenu. The PR template asks which display setup you tried (built-in only, one external, two external). If you can add a
test for logic that doesn't touch a display (the comparison in `MonitorInfo.flat`, say), please do.

## Proposing a change

1. For anything larger than a small fix, open an issue first so we agree on the approach.
2. Fork the repo and branch from `main`.
3. Keep a PR to one change. Update `README.md` if the behavior or the build steps change, and add a line under "Unreleased" in
   `CHANGELOG.md` for anything a user would notice.
4. Open the PR against `main` and fill in the template. CI builds the app on macOS.

## Style

- Plain Swift with no third-party dependencies. If a change needs one, say why in the issue first.
- Match the surrounding code. Keep comments for the why, not the what.
- A display change must always restore the original mode, even when a step fails. Log what the app did to
  `~/Library/Logs/DisplayFix/displayfix.log`.

## Reporting a problem

Use the issue templates. For a suspected vulnerability, don't open a public issue. See [SECURITY.md](SECURITY.md).

By contributing you agree that your contribution is licensed under the [MIT License](LICENSE).
