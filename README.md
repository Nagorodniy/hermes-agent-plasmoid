# Hermes Agent — Plasma 6 widget

[![Release](https://img.shields.io/github/v/release/Nagorodniy/hermes-agent-plasmoid)](https://github.com/Nagorodniy/hermes-agent-plasmoid/releases)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or-later-blue.svg)](LICENSE)

**English** · [Русский](README.ru.md)

A desktop dashboard widget for [Hermes Agent](https://hermes-agent.nousresearch.com/) on KDE Plasma 6: gateway status, active model, today's token usage and recent chats — in a dark glass card with an amber-to-violet gradient that blends with the Hermes app and a low-poly orange/indigo wallpaper.

![Desktop](screenshots/desktop.png)

| Русский интерфейс | English UI |
| --- | --- |
| ![Widget (ru)](screenshots/widget-ru.png) | ![Widget (en)](screenshots/widget-en.png) |

## Features

- **Gateway status** — `Online`, `Working` (active turn) or `Offline`, derived from `~/.hermes/gateway_state.json` and a live PID check.
- **Model / provider** — `model.default` and `model.provider` from `~/.hermes/config.yaml`.
- **Today's metrics** — tokens (input / output), cache hit rate and cache reads, chats today; hover a tile for details.
- **Recent chats** — up to 5 non-empty sessions from `~/.hermes/state.db` (opened read-only): two-line title, last activity, message count, tokens. A green dot marks a chat active right now. Click a row to open Hermes.
- **Actions** — **Open Hermes** launches `hermes desktop --skip-build` (a running instance is focused instead of duplicated), the terminal button opens `hermes chat` in a new Konsole tab (or via `xdg-terminal-exec`), the third button refreshes data immediately.
- **Panel mode** — pin it to a panel and it collapses to a compact "H" icon with a status dot; click for the full card.
- **Configurable** — refresh interval (5–300 s), show/hide recent chats, number of chats (1–5), custom Hermes home directory.
- **Localized** — English and Russian, chosen from the system/Plasma language.
- **No network access** — the widget only reads local Hermes files and runs local commands.

## Requirements

| Component | Requirement |
| --- | --- |
| Desktop | KDE Plasma 6 (developed and tested on Plasma 6.8.4, CachyOS/Arch; should work on 6.0+) |
| Python | Python 3.9+ with standard library only (`sqlite3`, `json`, `urllib.parse`). No pip packages |
| Hermes Agent | Installed locally, default home `~/.hermes` (or set a custom path in settings) |
| Terminal action | `konsole` (KDE default) or `xdg-terminal-exec`; optional |
| Icon | `hermes` icon from the Hermes desktop install (only used for the widget-picker entry) |

## Installation

### From a release (recommended)

1. Download `org.viktor.hermesagent.plasmoid` from [Releases](../../releases).
2. Install it — either in the GUI (**right-click desktop → Add Widgets… → Get New Widgets → Install Widget From Local File…**) or in a terminal:

   ```bash
   kpackagetool6 --type Plasma/Applet --install org.viktor.hermesagent.plasmoid
   ```

   To update an existing installation use `--upgrade` instead of `--install`.
3. Make Plasma reload applets (new widgets usually appear right away; if not):

   ```bash
   systemctl --user restart plasma-plasmashell.service
   ```

4. Add the widget: **right-click desktop → Add Widgets… → Hermes Agent**, or from the terminal:

   ```bash
   qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
     'desktops()[0].addWidget("org.viktor.hermesagent", 2112, 64, 0)'
   ```

   The numbers are the top-left corner and screen index — adjust to taste, or just drag the widget after adding it.

### From source

```bash
git clone https://github.com/Nagorodniy/hermes-agent-plasmoid.git
cd hermes-agent-plasmoid
make check        # validates metadata, scripts, config and translations
make install      # builds the .plasmoid and installs/upgrades it
systemctl --user restart plasma-plasmashell.service
```

`make` targets: `check`, `translations`, `package`, `install`, `uninstall`, `clean`. The package is written to `dist/org.viktor.hermesagent.plasmoid`.

### Uninstall

```bash
kpackagetool6 --type Plasma/Applet --remove org.viktor.hermesagent
```

## Configuration

Right-click the widget → **Configure Hermes Agent…**

| Option | Default | Description |
| --- | --- | --- |
| Refresh | 15 s | Data polling interval (5–300 s) |
| Recent chats | on | Show or hide the recent chats list |
| Number of chats | 3 | How many chats to list (1–5) |
| Hermes home | empty | Path to the Hermes home directory; empty means `~/.hermes`. Also honours `$HERMES_HOME` when the field is empty |

## How it works

- `contents/scripts/hermes_status.py` reads `gateway_state.json`, `config.yaml` and `state.db` (SQLite, opened with `mode=ro`, never written) and prints a single JSON object. It never crashes: errors are returned as JSON (`code`: `not_installed`, `no_db`, `db_error`, `internal`).
- `contents/scripts/hermes_action.py` detaches the launched application into its own session; if `hermes` is not found it shows a desktop notification instead of failing silently.
- `contents/ui/main.qml` polls the script through `Plasma5Support.DataSource` (executable engine) and draws everything itself (`Plasmoid.backgroundHints: NoBackground`), so the widget looks the same on any Plasma style while inheriting the system font and scale.
- Nothing leaves the machine: no network requests, no telemetry, no writes into `~/.hermes`.

## Localization

UI strings use English `msgid`s; Russian lives in `po/ru.po` and is compiled to `contents/locale/ru/LC_MESSAGES/plasma_applet_org.viktor.hermesagent.mo`.

To add a language: copy `po/ru.po` to `po/<lang>.po`, translate the `msgstr` lines, compile with `msgfmt --check -o contents/locale/<lang>/LC_MESSAGES/plasma_applet_org.viktor.hermesagent.mo po/<lang>.po`, and add the file to the repo. `python3 tools/check.py` verifies that every `i18n()` string in the QML has a translation.

## Project layout

```
metadata.json                 KPackage metadata (Plasma/Applet)
contents/
  ui/main.qml                 layout and logic (PlasmoidItem + inline components)
  ui/ConfigGeneral.qml        settings page
  config/main.xml|config.qml  kcfg schema and settings model
  scripts/hermes_status.py    read-only JSON snapshot of Hermes state
  scripts/hermes_action.py    open desktop app / terminal chat
  images/*.svg                logo mark and chat glyph
  locale/ru/.../*.mo          compiled Russian catalog
  preview.png                 widget-picker preview
po/ru.po                      Russian translation source
tools/check.py|build.py       validation and .plasmoid packaging
screenshots/                  images used in this README
Makefile                      check / package / install / uninstall
ci/                           optional GitHub Actions templates (copy to .github/workflows)
```

## Troubleshooting

- **"Hermes Agent not found in ~/.hermes"** — Hermes is not installed for this user or lives elsewhere. Install Hermes Agent, or set the path in the widget settings.
- **Status is `Offline` but chats are listed** — the gateway is not running; start Hermes (the desktop app or `hermes gateway run`). Chats are still read from `state.db`.
- **"Open Hermes" does nothing / notification about `hermes` CLI** — make sure `hermes` is on `PATH` (the widget also looks in `~/.local/bin`).
- **Widget does not appear after install** — restart the shell: `systemctl --user restart plasma-plasmashell.service`.
- **Blank card after a Plasma update** — check `journalctl --user -u plasma-plasmashell -n 50` for QML errors and open an issue.

## Disclaimer

This is an unofficial community widget. It is not affiliated with or endorsed by Nous Research. "Hermes" and "Hermes Agent" are names of their respective authors.

## License

[GPL-3.0-or-later](LICENSE) © 2026 Viktor
