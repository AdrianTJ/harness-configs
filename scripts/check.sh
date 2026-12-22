#!/usr/bin/env bash
# Everything the validate workflow runs, in one place so the same checks can run
# before a push instead of after. The workflow calls this file, and so does
# .githooks/pre-push, so CI and the local run cannot drift apart.
set -euo pipefail
cd "$(dirname "$0")/.."

SHELL_FILES=(install.sh scripts/check.sh scripts/check-manifest.sh scripts/check-skill-refs.sh)

command -v shellcheck >/dev/null 2>&1 || { echo "shellcheck is required: brew install shellcheck" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 is required" >&2; exit 1; }

echo "== shellcheck"
shellcheck -S warning "${SHELL_FILES[@]}"

echo "== syntax"
for f in "${SHELL_FILES[@]}"; do bash -n "$f"; done

echo "== manifest structure"
bash scripts/check-manifest.sh

echo "== tracked settings stay free of app-injected config"
python3 scripts/check-settings.py

echo "== pi settings filter strips machine state"
printf '%s' '{"theme":"dark","lastChangelogVersion":"9.9.9","extensionChangelogVersions":{"k":"1"}}' \
  | python3 scripts/settings-filter.py \
  | python3 -c 'import json, sys; assert json.load(sys.stdin) == {"theme": "dark"}'

echo "== skill frontmatter"
python3 scripts/validate-skills.py

echo "== spec conformance (skills-ref)"
bash scripts/check-skill-refs.sh

echo "== no credentials tracked"
if git ls-files | grep -Ei '(^|/)(\.credentials\.json|auth|credentials?|models)\.json$|(^|/)settings\.local\.json$|\.local\.json$|\.env$|\.pem$|\.key$'; then
  echo "credential-looking file is tracked" >&2
  exit 1
fi
if git grep -InE 'gh[pousr]_[A-Za-z0-9]{36}|AKIA[0-9A-Z]{16}|sk-ant-[A-Za-z0-9_-]{20,}|-----BEGIN [A-Z ]*PRIVATE KEY-----' -- . ':!scripts/check.sh'; then
  echo "secret-looking content is tracked" >&2
  exit 1
fi

echo "== install smoke test (throwaway HOME)"
smoke_home="$(mktemp -d)"
conflict_home="$(mktemp -d)"
unlink_home="$(mktemp -d)"
dry_home="$(mktemp -d)"
trap 'rm -rf "$smoke_home" "$conflict_home" "$unlink_home" "$dry_home"' EXIT
export HARNESS_CONFIGS_SMOKE_TEST=1

HOME="$smoke_home" XDG_CONFIG_HOME="$smoke_home/.config" ./install.sh --harness pi --harness claude-code --harness codex >/dev/null
for f in .pi/agent/settings.json .pi/agent/AGENTS.md .pi/agent/agents/researcher.md .pi/agent/skills/conventions .pi/agent/skills/harness-configs .claude/CLAUDE.md .claude/AGENTS.md .claude/settings.json .claude/skills/conventions .claude/skills/harness-configs .codex/AGENTS.md; do
  [[ -L "$smoke_home/$f" && -e "$smoke_home/$f" ]] || { echo "not linked or dangling: ~/$f" >&2; exit 1; }
done
second_log="$smoke_home/second-run.log"
HOME="$smoke_home" XDG_CONFIG_HOME="$smoke_home/.config" ./install.sh >"$second_log" 2>&1
if grep -Eq '^  (linked|backup) ' "$second_log"; then
  echo "second install run was not idempotent" >&2
  exit 1
fi

echo "== conflicts are backed up, not clobbered"
mkdir -p "$conflict_home/.codex" "$conflict_home/.claude"
printf 'real file\n' > "$conflict_home/.codex/AGENTS.md"
ln -s /tmp/foreign-target "$conflict_home/.claude/CLAUDE.md"
HOME="$conflict_home" XDG_CONFIG_HOME="$conflict_home/.config" ./install.sh >/dev/null 2>&1
[[ -L "$conflict_home/.codex/AGENTS.md" ]] || { echo "real file was not replaced by a symlink" >&2; exit 1; }
[[ -L "$conflict_home/.claude/CLAUDE.md" ]] || { echo "foreign symlink was not replaced" >&2; exit 1; }
codex_bak="" claude_bak=""
for b in "$conflict_home"/.codex/AGENTS.md.bak-*; do
  if [[ -f "$b" ]]; then codex_bak="$b"; fi
done
for b in "$conflict_home"/.claude/CLAUDE.md.bak-*; do
  if [[ -L "$b" ]]; then claude_bak="$b"; fi
done
[[ -n "$codex_bak" ]] || { echo "real file was not backed up" >&2; exit 1; }
[[ -n "$claude_bak" ]] || { echo "foreign symlink was not backed up" >&2; exit 1; }

echo "== unlink removes only our links"
mkdir -p "$unlink_home/.claude/skills"
ln -s /tmp/foreign-target "$unlink_home/.claude/skills/foreign-link"
HOME="$unlink_home" XDG_CONFIG_HOME="$unlink_home/.config" ./install.sh --harness claude-code >/dev/null
HOME="$unlink_home" XDG_CONFIG_HOME="$unlink_home/.config" ./install.sh --harness claude-code --unlink >/dev/null
[[ -L "$unlink_home/.claude/skills/foreign-link" ]] || { echo "unlink removed a foreign symlink" >&2; exit 1; }
[[ ! -e "$unlink_home/.claude/CLAUDE.md" && ! -L "$unlink_home/.claude/CLAUDE.md" ]] || { echo "unlink left our CLAUDE.md behind" >&2; exit 1; }
[[ ! -e "$unlink_home/.claude/skills/conventions" && ! -L "$unlink_home/.claude/skills/conventions" ]] || { echo "unlink left our skill link behind" >&2; exit 1; }

echo "== dry run writes nothing"
HOME="$dry_home" XDG_CONFIG_HOME="$dry_home/.config" ./install.sh --dry-run >/dev/null
dry_links="$(find "$dry_home" -type l)"
if [[ -n "$dry_links" ]]; then
  echo "dry run created symlinks" >&2
  exit 1
fi

echo "== unknown harness rejected"
if ./install.sh --harness bogus --status; then
  echo "expected --harness bogus to fail" >&2
  exit 1
fi

echo "harness-configs: all checks passed"
