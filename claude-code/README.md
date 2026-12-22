# Claude Code

`CLAUDE.md` and `settings.json` are tracked and linked into `~/.claude/`. `CLAUDE.md` imports the shared instructions, which are linked alongside it as `~/.claude/AGENTS.md`. Shared skills are merged into `~/.claude/skills/`.

The import is the only way the shared instructions reach Claude Code globally: its native `AGENTS.md` support is a project-level fallback, and the user-level `~/.claude/CLAUDE.md` always loads without triggering it. The import is written as the absolute `@~/.claude/AGENTS.md` because a relative path would resolve against the symlink target.

## settings.json

Hard limits live here rather than in `AGENTS.md`, because a deny rule holds after compaction and a sentence may not.

- `permissions.deny` blocks reads of credential folders (`~/.ssh`, `~/.aws`, `~/.gnupg`) and every harness's auth file. Deny rules are checked before auto mode, so a matched call never runs.
- `autoMode` tells the auto mode classifier which GitHub accounts are ours, and that publishing, deploys and paid runs need an explicit request. Each list keeps `"$defaults"`, because a list without it replaces Anthropic's defaults.
- `sandbox` turns on OS-level limits for every command and anything it starts. It is not a security boundary. Check it with `claude --settings '{"sandbox": {"enabled": true, "allowUnsandboxedCommands": false}}'` and ask Claude to run `touch ../hello.txt`, which should fail.

Permissions approved while working go to `settings.local.json` files, which are never tracked. If a tool rewrites this file, `scripts/check-settings.py` fails on the size cap or the app name.
