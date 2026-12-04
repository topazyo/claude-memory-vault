# GitHub Copilot

Covers Copilot in VS Code, Copilot CLI and the Copilot cloud agent. All three read `AGENTS.md`,
and all three load hooks from `.github/hooks/`.

## What ships

| File | What it does |
| --- | --- |
| `.github/hooks/vault.json` | `PostToolUse` on `Edit|Write` runs `vault-lint.sh` |
| `.agents/skills/` and `.claude/skills/` | Copilot reads both. The copies are identical, so a skill may be listed twice |

Live record: not run live; docs checked 2026-09-13 to 2026-11-27. One behaviour was measured on a
running Copilot CLI 1.0.86: it runs the vault's repository hooks in `-p` mode in a folder it trusts (Windows,
2026-10-18).

The hook uses the PascalCase event name `PostToolUse`, which selects Copilot's VS Code-compatible
payload (`tool_input`), and the lint reads that shape. Copilot's documentation describes
Claude-style `Edit|Write` matching for PascalCase `PreToolUse`. If your version does not apply the
matcher to `PostToolUse`, the lint also runs after non-edit tools, finds no file path, and logs a
`DEGRADED` line. That is noise, not a failure. The command is in
the `bash` field, the only one the cloud agent honors, and it locates the vault with
`git rev-parse --show-toplevel`.

**In VS Code the lint may run twice.** VS Code also loads hooks from `.claude/settings.json` and
rules from `.claude/rules/` by default. Two log lines per write are harmless. Whether VS Code sets
the `CLAUDE_PROJECT_DIR` variable those Claude-format commands use was not documented; if it does
not, that copy fails to find the script and `.github/hooks/vault.json` is the one that lints. If
you want a single lint, turn off the `.claude/settings.json` entry in the `chat.hookFilesLocations`
setting. That copy's command starts with a variable assignment (`VAULT_LINT_CONTEXT=1`), which needs
a POSIX shell, and prints a JSON line when a note has a defect. What VS Code does with either has not
been measured.

## Enforced, and guidance

- **Enforced:** the lint after agent edits. In VS Code, `.claude/rules/` is also loaded
  automatically.
- **No compaction stub:** no compaction hook was found in Copilot's documentation.
- **Guidance:** reads of `.env` and `secrets/`. Nothing shipped blocks them.

## Setup

1. **VS Code:** open the vault folder and check that `chat.useAgentsMdFile` is enabled.
2. **Copilot CLI:** start `copilot` in the vault root and trust the folder when asked.
3. On Windows, make sure `bash` resolves to Git Bash. If the hook does not fire, add a
   `powershell` entry to `.github/hooks/vault.json` that calls Git Bash's `bash.exe` by full path.

## Onboarding prompt

```text
Onboard this vault for GitHub Copilot. Work from the vault root, and tell me which surface you
are running in (VS Code, Copilot CLI or cloud agent).

1. Follow docs/harnesses/README.md, section "Common onboarding checklist", steps O1 to O6.
   Write the O4 probe with your file edit or create tool.
2. Then run the checks in docs/harnesses/copilot.md, section "Harness-specific checks".
3. Report every step as PASS, FAILED or NOT VERIFIED, with the evidence for each PASS.

Do not repair anything you find broken, and do not change settings outside this repository
without asking me.
```

## Harness-specific checks

- **H1. Hook failure causes.** If O4 FAILED: the folder is not trusted (CLI); hooks are disabled
  in your settings; `bash` is missing or is WSL's (Windows). Name the one you can confirm.
- **H2. Duplicate lint (VS Code).** Count the `vault-lint.log` lines for the O4 probe. Report one
  or two. Both are PASS.
- **H3. Skills visible.** List your skills. PASS if all five vault skills appear.

## Scheduled passes

```bash
#!/usr/bin/env bash
# copilot-vault-agent.sh <prompt-file>
set -u
exec copilot -p "$(cat "$1")"
```

`-p` runs Copilot CLI in programmatic mode. Add the tool-approval options your installed version
documents (`copilot --help`), because a programmatic run cannot answer approval prompts. Those
options are not a sandbox, so run the wrapper in a container that blocks the network and, for both
passes, gives the agent no shell and mounts only the vault writable.

Copilot CLI also runs the vault's hooks: `.github/hooks/vault.json`, and the hooks in
`.claude/settings.json` and `.claude/settings.local.json`, which its hooks reference says it reads
too. Each runs a script inside the vault, and Copilot CLI 1.0.86 runs the vault's repository hooks
in `-p` mode in a folder it trusts (measured on Windows, 2026-10-18), so a pass that rewrote such a
script would get a shell through its next edit (reasoned). Keep them out of the container: mount
`.github/` read-only with its `hooks/vault.json` from a copy that has no hooks (Copilot also reads
`.github/copilot/settings.json` and `.github/copilot/settings.local.json`, which a pass could
otherwise create), `.claude/` read-only from the vault's own folder, with its `settings.json`, and
any `settings.local.json`, mounted over it from copies without their hooks (run the check again
whenever one appears or changes), the vault's `.git` read-only, and an empty file from outside the
vault read-only over its `.env` (if the vault has no `.env`, create an empty one there first, as the
README says), with each name these mounts cover a folder or file in the vault, not a link, and,
where a file, with a single name (the README's step 5 says which), load none of your
home configuration (Copilot reads hooks from `~/.copilot/` too), start a new container for each run,
whose own filesystem is discarded at exit, as the README's container rule says, so that a hook a
pass wrote under `~/.copilot/` in the container cannot run at the next run (reasoned; within the
same run it stays open, as the README says, because the hooks reference does not say when Copilot
loads its hooks), and run the check in `docs/harnesses/README.md`, "No vault hook in a scheduled
pass", which shows that the vault's hook scripts do not run and that writes into `.git` and
`.claude/` are refused. Copilot also documents a `disableAllHooks` setting; this guide does not use
it, because the file it would sit in is one a pass could write, or one a mount would create inside
the vault. Only then set `VAULT_ALLOW_UNENFORCED_TOOLS=1`.

## Known limits

- No compaction stub.
- The cloud agent runs hooks in its own Linux sandbox, and its writes reach the vault only through
  a pull request. If you kept `.github/workflows/ci.yml`, that pull request runs `vault-check.sh`.

## Sources (checked 2026-09-13; the hooks configuration page read again 2026-11-27)

- Repository instructions and AGENTS.md: <https://docs.github.com/en/copilot/how-tos/configure-custom-instructions/add-repository-instructions>
- Hooks (file format, `bash`/`powershell`, payload formats, matchers; the `PostToolUse` alias and the PascalCase names that select the VS Code-compatible payload, read 2026-11-27): <https://docs.github.com/en/copilot/how-tos/use-copilot-agents/coding-agent/use-hooks> and <https://docs.github.com/en/copilot/reference/hooks-configuration>
- Hooks reference (hook sources incl. `.claude/settings.json` and `~/.copilot/`, `disableAllHooks`; checked 2026-10-18; `.github/copilot/settings.local.json` read 2026-10-19): <https://docs.github.com/en/copilot/reference/hooks-reference>
- Copilot CLI (`-p`, trusted directories, AGENTS.md): <https://docs.github.com/en/copilot/how-tos/use-copilot-agents/use-copilot-cli>
- Agent skills (skill directories): <https://docs.github.com/en/copilot/concepts/agents/about-agent-skills>
- VS Code instructions (`chat.useAgentsMdFile`, `.claude/rules`): <https://code.visualstudio.com/docs/copilot/customization/custom-instructions>
- VS Code hooks (`.github/hooks`, `.claude/settings.json`, `chat.hookFilesLocations`): <https://code.visualstudio.com/docs/copilot/customization/hooks>
