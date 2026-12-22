#!/usr/bin/env python3
"""Keep tool-injected config out of the tracked harness settings.

Terminal apps and agent managers (Orca, herdr, cmux, Paseo, ...) rewrite the
settings files this repo symlinks, so their additions land in `git diff` here.
A hand-written settings file is well under the size cap; injected boilerplate
blows past it, and known app names should never appear in it.

pi also writes machine-local update state (`lastChangelogVersion`,
`extensionChangelogVersions`) into `~/.pi/agent/settings.json`. The live file
keeps those keys; scripts/settings-filter.py is a git clean filter that strips
them from the tracked blob, so they are allowed in the working copy but must
never be staged.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_SETTINGS_BYTES = 8192
APP_NAMES = re.compile(r"orca|herdr|cmux|paseo", re.IGNORECASE)
STATE_KEYS = ("lastChangelogVersion", "extensionChangelogVersions")
SETTINGS = ["pi/settings.json", "claude-code/settings.json"]


def staged_text(rel: str):
    result = subprocess.run(
        ["git", "-C", str(ROOT), "show", f":{rel}"],
        capture_output=True,
        text=True,
    )
    return result.stdout if result.returncode == 0 else None


def main() -> int:
    errors = []
    for rel in SETTINGS:
        path = ROOT / rel
        if not path.is_file():
            continue
        text = path.read_text()
        if len(text.encode()) > MAX_SETTINGS_BYTES:
            errors.append(f"{rel}: {len(text.encode())} bytes, over the {MAX_SETTINGS_BYTES}-byte cap (app-injected config?)")
        match = APP_NAMES.search(text)
        if match:
            errors.append(f"{rel}: mentions an app that injects config ({match.group(0)})")
        try:
            json.loads(text)
        except json.JSONDecodeError as exc:
            errors.append(f"{rel}: invalid JSON ({exc})")

        blob = staged_text(rel)
        if blob is not None:
            try:
                tracked = json.loads(blob)
            except json.JSONDecodeError:
                tracked = {}
            leaked = [key for key in STATE_KEYS if isinstance(tracked, dict) and key in tracked]
            if leaked:
                errors.append(
                    f"{rel}: machine state is tracked ({', '.join(leaked)}); "
                    "is the pi-settings git filter configured? (run ./install.sh)"
                )
    for e in errors:
        print(f"FAIL {e}", file=sys.stderr)
    if not errors:
        print("OK   tracked settings")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
