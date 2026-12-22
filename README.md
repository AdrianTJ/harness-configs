# harness-configs

One file of global instructions, [shared/AGENTS.md](shared/AGENTS.md), linked into each agent harness I use. Each harness keeps its own settings, at its defaults.

From the root of this repo, run the line for each harness you have:

```sh
ln -s "$PWD/shared/AGENTS.md" ~/.claude/CLAUDE.md
ln -s "$PWD/shared/AGENTS.md" ~/.codex/AGENTS.md
ln -s "$PWD/shared/AGENTS.md" ~/.pi/agent/AGENTS.md
```

`ln` refuses to replace a file that is already there. Look at it first, then move it aside.

pi has no built-in subagents or web search, so add them:

```sh
pi install npm:pi-subagents
pi install npm:pi-web-access
```
