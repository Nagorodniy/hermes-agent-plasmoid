#!/usr/bin/env python3
"""Validate the plasmoid package: metadata, QML translation coverage, scripts, config."""
from __future__ import annotations

import json
import py_compile
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PKG_ID = "org.viktor.hermesagent"
DOMAIN = f"plasma_applet_{PKG_ID}"

errors = []


def fail(message):
    errors.append(message)


# --- metadata ------------------------------------------------------------
meta_path = ROOT / "metadata.json"
try:
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
except Exception as exc:  # noqa: BLE001
    fail(f"metadata.json: {exc}")
    meta = {}
if meta:
    plugin = meta.get("KPlugin", {})
    if meta.get("KPackageStructure") != "Plasma/Applet":
        fail("metadata.json: KPackageStructure must be Plasma/Applet")
    if plugin.get("Id") != PKG_ID:
        fail(f"metadata.json: KPlugin.Id must be {PKG_ID}")
    for key in ("Name", "Description", "License", "Version", "Icon"):
        if not plugin.get(key):
            fail(f"metadata.json: KPlugin.{key} is missing")
    if not meta.get("X-Plasma-API-Minimum-Version", "").startswith("6"):
        fail("metadata.json: X-Plasma-API-Minimum-Version must be 6.x")

# --- required files ------------------------------------------------------
required = [
    "contents/ui/main.qml",
    "contents/ui/ConfigGeneral.qml",
    "contents/config/main.xml",
    "contents/config/config.qml",
    "contents/scripts/hermes_status.py",
    "contents/scripts/hermes_action.py",
    "contents/images/hermes-mark.svg",
    "contents/images/chat-glyph.svg",
    "contents/preview.png",
    f"contents/locale/ru/LC_MESSAGES/{DOMAIN}.mo",
    "po/ru.po",
    "LICENSE",
    "README.md",
    "README.ru.md",
]
for rel in required:
    if not (ROOT / rel).is_file():
        fail(f"missing required file: {rel}")

# --- python scripts compile ---------------------------------------------
for rel in ("contents/scripts/hermes_status.py", "contents/scripts/hermes_action.py"):
    try:
        py_compile.compile(str(ROOT / rel), doraise=True)
    except Exception as exc:  # noqa: BLE001
        fail(f"{rel}: {exc}")

# --- config xml well-formed ---------------------------------------------
try:
    ET.parse(ROOT / "contents/config/main.xml")
except Exception as exc:  # noqa: BLE001
    fail(f"contents/config/main.xml: {exc}")

# --- QML i18n coverage ---------------------------------------------------
qml_files = list((ROOT / "contents/ui").glob("*.qml")) + [ROOT / "contents/config/config.qml"]
qml_strings = set()
pattern = re.compile(r'i18n(?:p|c)?\("((?:[^"\\]|\\.)*)"')
for path in qml_files:
    text = path.read_text(encoding="utf-8")
    for match in pattern.finditer(text):
        qml_strings.add(match.group(1).replace("\\n", "\n").replace('\\"', '"'))

po_path = ROOT / "po/ru.po"
if po_path.is_file():
    po_text = po_path.read_text(encoding="utf-8")
    msgids = set(re.findall(r'^msgid "(.+)"$', po_text, re.M))
    # "Hermes Agent" is a product name and is not translated on purpose.
    untranslatable = {"Hermes Agent"}
    missing = sorted(s for s in qml_strings if s not in msgids and s not in untranslatable)
    if missing:
        fail("po/ru.po lacks translations for: " + ", ".join(repr(s) for s in missing))
    # every non-header msgid must have a non-empty msgstr
    blocks = re.split(r"\n\s*\n", po_text)
    for block in blocks:
        m_id = re.search(r'^msgid "(.+)"$', block, re.M)
        m_str = re.search(r'^msgstr "(.*)"$', block, re.M)
        if m_id and m_str and m_str.group(1) == "":
            fail(f"po/ru.po: empty translation for {m_id.group(1)!r}")

    # --- compiled catalog is up to date (msgfmt available) --------------
    msgfmt = None
    for candidate in ("msgfmt", "/usr/bin/msgfmt", "/usr/sbin/msgfmt"):
        try:
            subprocess.run([candidate, "--version"], capture_output=True, check=True)
            msgfmt = candidate
            break
        except Exception:  # noqa: BLE001
            continue
    if msgfmt:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "check.mo"
            proc = subprocess.run(
                [msgfmt, "--check", "-o", str(out), str(po_path)],
                capture_output=True,
                text=True,
            )
            if proc.returncode != 0:
                fail("msgfmt: " + (proc.stderr.strip() or "invalid po file"))
            else:
                committed = ROOT / f"contents/locale/ru/LC_MESSAGES/{DOMAIN}.mo"
                if committed.is_file() and committed.read_bytes() != out.read_bytes():
                    fail("compiled .mo is stale: run `make translations`")

if errors:
    for message in errors:
        print("FAIL:", message, file=sys.stderr)
    sys.exit(1)

print(f"OK: metadata, {len(qml_strings)} i18n strings, scripts, config and translations are valid")
