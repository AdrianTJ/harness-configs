## Git
Branches use a prefix (`feat/`, `fix/`, `bug/`, `chore/`, `docs/`), then a short kebab-case name. No model or vendor names, no generated suffix. Rename before pushing. Commit subjects are conventional: `type(scope): summary`.

## Safety
Never commit secrets or credential files (`.env`, `*.pem`, `credentials.json`). Check `git diff --cached` first.

Ask before destructive or public actions (`reset --hard`, `push --force`, `clean -fd`, publishing, deploys): state the command and wait. Reads, edits, and test runs need no permission.
