# DisplayFix

A macOS menu bar button that fixes corrupted, fuzzy text on external monitors after they power off, and shows monitor settings side by side.

![platform: macOS 14+](https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey)
![license: MIT](https://img.shields.io/badge/license-MIT-blue)

<p align="center">
  <img src="docs/menu.png" alt="The DisplayFix menu bar icon and its right-click menu: Fix Displays Now, Monitors, Auto-fix After Display Wake, Launch at Login, Quit" width="296">
</p>

## The problem

After an external monitor powers off and back on, text can come back with halos, smeared edges and colored fringes. macOS reports
the same resolution and refresh rate as before, so nothing in Settings looks wrong. Changing to a lower resolution and back clears it,
because the mode change makes macOS tear down and retrain the display link. If you drive the monitors through a USB-C to HDMI
adapter, the adapter and the Mac can resume out of step with each other.

DisplayFix does that mode change for you with one click.

## What it does

- **One-click fix.** Left-click the menu bar icon (an HDMI plug next to a monitor). Every external display drops to a lower mode,
  waits three seconds, then returns to the exact mode it had, refresh rate included. While it runs, a dot appears in the icon.
- **Auto-fix after wake** (optional). Runs the fix 8 seconds after the displays wake.
- **Monitors menu.** Right-click → **Monitors** lists every attached display, including the built-in screen when it's active. Each one opens a
  submenu of identity, mode, geometry and color settings. A dot on a row means that setting differs from another monitor.
  **Differences Between Monitors** lists only the settings that differ. Click any row to copy its value.
- **Launch at login** (optional).

The intermediate mode is 3008x1692. If a display doesn't offer it, DisplayFix picks the largest mode with the same aspect ratio
that is at most 85% of the current width. To change the preferred size or the hold time, edit `lowWidth`, `lowHeight` and
`holdSeconds` at the top of `Sources/main.swift`.

## Install

You need macOS 14 or later and the Xcode command line tools (`xcode-select --install`).

```sh
git clone https://github.com/eengelking/displayfix.git
cd displayfix
./build.sh
open DisplayFix.app
```

`build.sh` compiles `Sources/*.swift` with `swiftc` and writes an ad-hoc signed `DisplayFix.app` next to the script. To keep it, copy it to
`/Applications`, open it from there, then choose **Launch at Login** from the right-click menu.

## Use

| Action | Result |
|---|---|
| Left-click the icon | Run the fix on every external display |
| Right-click the icon | Open the menu |
| Right-click → Monitors → *a monitor* | Show that monitor's settings (click a row to copy it) |
| Right-click → Monitors → Differences Between Monitors | Show only the settings that differ |

The log is at `~/Library/Logs/DisplayFix/displayfix.log`. It records each display's before and after mode.

## Limits

- It treats the symptom. It can't prevent the corruption, and it doesn't detect it, because macOS reports the same mode in the good and the bad state.
- The display and color values it shows come from public CoreGraphics and AppKit calls. The link-level color format (RGB vs YCbCr, bit depth,
  DSC) isn't exposed through those, so the Monitors menu doesn't show it.
- Changing the mode briefly blanks the displays. Don't use the fix in the middle of a recording or a call that shares your screen.
- The app is ad-hoc signed, not notarized. macOS may ask you to approve it the first time you open a copy you didn't build yourself.

If the corruption keeps coming back, try a different adapter or a DisplayPort connection. A direct DisplayPort link has no protocol
converter that can resume out of step.

## Contributing

Issues and PRs are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md). For a security problem, see
[SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
