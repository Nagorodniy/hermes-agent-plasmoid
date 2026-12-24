# Changelog

All notable changes to this project are documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] — 2026-12-24

First public release.

### Added

- Dark glass desktop widget for KDE Plasma 6 with a self-drawn amber/violet card, gradient logo mark and custom icons.
- Gateway status pill (`Online` / `Working` / `Offline`) with live PID check.
- Today's metrics: tokens (input/output), cache hit rate and cache reads, chats today — with hover tooltips.
- Recent chats list from `state.db` (read-only): two-line titles, relative time, message and token counts, active-chat indicator, click to open Hermes.
- Quick actions: open Hermes desktop app (single-instance aware), terminal chat (`hermes chat` in Konsole / `xdg-terminal-exec`), refresh now.
- Compact panel representation with status dot.
- Settings: refresh interval, recent chats toggle, number of chats, custom Hermes home directory.
- English and Russian UI (gettext catalog in `contents/locale`), locale-aware decimal separator.
- Packaging and tooling: `Makefile`, `tools/check.py`, `tools/build.py`, `.plasmoid` release artifact, GPL-3.0-or-later license, English and Russian README, optional GitHub Actions workflow templates in `ci/`.
