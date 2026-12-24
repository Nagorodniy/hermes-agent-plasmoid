#!/usr/bin/env python3
"""Actions for the Hermes Agent plasmoid.

Usage: hermes_action.py <open|chat> [hermes_home]

  open  launch the Hermes desktop app (an already running instance is focused)
  chat  open a Hermes TUI chat in a new Konsole tab

The launched process is detached into its own session so the Plasma
executable data engine can finish immediately.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys

HOME = os.path.expanduser("~")
ENV = os.environ.copy()
ENV["PATH"] = ":".join(
    [
        os.path.join(HOME, ".local", "bin"),
        "/usr/local/bin",
        "/usr/bin",
        "/bin",
        ENV.get("PATH", ""),
    ]
)


def detach(cmd):
    subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
        close_fds=True,
        env=ENV,
        cwd=HOME,
    )


def notify(message):
    """Best-effort desktop notification when an action cannot be performed."""
    tool = shutil.which("notify-send", path=ENV["PATH"])
    if tool:
        detach([tool, "-a", "Hermes Agent", "-i", "hermes", "Hermes Agent", message])


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else "open"
    if len(sys.argv) > 2 and sys.argv[2].strip():
        ENV["HERMES_HOME"] = os.path.abspath(os.path.expanduser(sys.argv[2].strip()))

    hermes = shutil.which("hermes", path=ENV["PATH"])
    if not hermes:
        fallback = os.path.join(HOME, ".local", "bin", "hermes")
        if os.path.isfile(fallback) and os.access(fallback, os.X_OK):
            hermes = fallback

    if not hermes:
        message = "CLI not found: install Hermes Agent or add `hermes` to PATH"
        notify(message)
        print("error: " + message)
        return 1

    if action == "chat":
        terminal = shutil.which("konsole", path=ENV["PATH"])
        if terminal:
            detach([terminal, "--new-tab", "-e", hermes, "chat"])
        else:
            xdg_term = shutil.which("xdg-terminal-exec", path=ENV["PATH"])
            if xdg_term:
                detach([xdg_term, hermes, "chat"])
            else:
                message = "No terminal emulator found (konsole or xdg-terminal-exec)"
                notify(message)
                print("error: " + message)
                return 1
    else:
        detach([hermes, "desktop", "--skip-build"])

    print("ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
