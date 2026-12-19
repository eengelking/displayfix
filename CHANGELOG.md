# Changelog

All notable changes to this project are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Menu bar button (HDMI plug and monitor icon). Left-click drops every external display to a lower resolution and restores it,
  which forces the display link to retrain and clears corrupted text.
- Right-click menu: Fix Displays Now, Monitors, Auto-fix After Display Wake, Launch at Login, Quit.
- Monitors submenu: per-monitor identity, mode, geometry and color settings, with a dot on any setting that differs from
  another monitor, and a "Differences Between Monitors" list. Clicking a row copies its value.
- Optional automatic fix 8 seconds after the displays wake.
- Optional launch at login.
