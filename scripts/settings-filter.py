#!/usr/bin/env python3
"""Git clean filter for pi/settings.json.

pi rewrites machine-local update state (`lastChangelogVersion` and
`extensionChangelogVersions`) into ~/.pi/agent/settings.json when pi or an
installed package updates. That file is a symlink into this repo, so the keys
would otherwise churn in every diff. `.gitattributes` routes pi/settings.json
through this filter: git sees the file without the state keys while the live
file on disk keeps them.
"""
import json
import sys

STATE_KEYS = ("lastChangelogVersion", "extensionChangelogVersions")


def main() -> int:
    raw = sys.stdin.read()
    if not raw.strip():
        return 0
    try:
        settings = json.loads(raw)
    except json.JSONDecodeError:
        # Leave malformed input untouched; check-settings.py reports it.
        sys.stdout.write(raw)
        return 0
    if isinstance(settings, dict):
        for key in STATE_KEYS:
            settings.pop(key, None)
    sys.stdout.write(json.dumps(settings, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
