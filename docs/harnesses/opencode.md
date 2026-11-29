# OpenCode

OpenCode reads `AGENTS.md` on its own. The template ships a config that loads the vault's rules
automatically, and a plugin, **off until you enable it**, that lints written notes, records
compactions, and denies reads of the secret paths.

> **One plugin file for both OpenCode plugin APIs, never run live.** OpenCode ships two CLIs:
> `opencode-ai` (1.x), which loads V1 plugins, and `@opencode/cli` (2.x), which loads V2 plugins
> and, its documentation says, does not run V1 ones. The plugin's default export carries both: V1
> calls its `server()`, V2 its `setup()`. On the V1 CLI it needs 1.18.29 or newer: OpenCode's
> documentation supports that form from 1.18.29 and says older V1 releases may expect a function
> export instead. No OpenCode was run against it. The suite drives both halves
> with stand-ins built from OpenCode's documentation and, where the documentation is silent, from
> the type declarations in OpenCode's published SDK packages (read 2026-11-28; see Sources). The
> `opencode.json` instructions are not affected.

## What ships

| File | What it does |
| --- | --- |
| `opencode.json` | `"instructions": [".claude/rules/*.md"]` loads all four rules files into every session |
| `.claude/adapters/opencode/vault.js` | The plugin (V1 and V2 plugin APIs, see the note above), kept outside `.opencode/plugins/` so it does not load. Once enabled it denies `read` on `.env`, `.env.*` and anything under `secrets/`; runs `vault-lint.sh` after `write`, `edit` and `apply_patch` (on V2 also after `patch`); runs `postcompact-wrap-up.sh` on V1's `session.compacted` event or V2's `session.compaction.ended` |
| `.agents/skills/` and `.claude/skills/` | OpenCode reads both. The copies are identical, and whether OpenCode lists a same-named skill once or twice was not documented |

Live record: not run live; docs checked 2026-09-13 to 2026-11-28; SDK type declarations read
2026-11-28.

**Why the plugin is opt-in.** OpenCode loads every file in `.opencode/plugins/` at startup and runs
it, with no trust prompt. A plugin shipped there would run code from any clone of a vault the
moment someone opened it, including a clone of someone else's vault. The other harnesses in these
guides ask before running project hooks; OpenCode's documentation describes no such step. So the
plugin ships where OpenCode does not look, and you copy it in once you have read it.

On the V1 CLI, OpenCode already denies reading `*.env` files by default. The V2 CLI's default
policy asks before a read of `*.env` or `*.env.*` instead of denying it (it allows
`*.env.example`). The plugin denies `.env`,
`.env.*` and `secrets/` on both, the set `.claude/rules/security.md` names.

## Enforced, and guidance

- **Enforced without the plugin:** the rules are loaded, and on the V1 CLI OpenCode's default
  deny covers `*.env`. On the V2 CLI the default only asks before such a read.
- **Enforced once the plugin is enabled, on the V1 CLI from 1.18.29 or on the V2 CLI (held by the
  suite, never run live: see the note at the top):** the lint runs after the edit tools,
  compactions are recorded, and the read tool refuses `.env.*` and `secrets/` too, in any letter
  case.
- **Not covered:** the `bash` tool can still `cat` a secret, and a file written from `bash` is not
  linted. The rule is the control for the first, and the commit gate catches the second. On V2,
  OpenCode runs every plugin's `execute.before` hook in plugin order and a later one sees what an
  earlier one changed, so a plugin loaded after this one could rewrite a read's path after the
  vault's check.

## Setup

1. Read `.claude/adapters/opencode/vault.js`. It is under two hundred lines and runs two bash
   scripts from `.claude/hooks/`.
2. Enable it by copying it where OpenCode loads plugins, from the vault root:

   ```bash
   mkdir -p .opencode/plugins
   cp .claude/adapters/opencode/vault.js .opencode/plugins/vault.js
   ```

   Commit the copy if you want every clone of your vault to run it. Leave it uncommitted to keep
   it on this machine only.
   Both CLIs load a single `.js` file from `.opencode/plugins/`. On the V1 CLI, check
   `opencode --version` first: below 1.18.29 the plugin may not load (see the note at the top).
3. Start `opencode` from the vault root. On V1 the plugin locates the vault from OpenCode's
   worktree; on V2 from the project directory OpenCode gives it, or from its own location when
   there is none. Which of those V2 gives for a vault inside a git worktree is not documented.
   `bash` must be on the `PATH` OpenCode runs with, and on Windows it must be Git Bash.
3. Optional: set `OPENCODE_DISABLE_CLAUDE_CODE_SKILLS=1` so OpenCode lists each skill once, from
   `.agents/skills/`.

## Onboarding prompt

```text
Onboard this vault for OpenCode. Work from the vault root.

1. Follow docs/harnesses/README.md, section "Common onboarding checklist", steps O1 to O6.
   Write the O4 probe with the write tool. If .opencode/plugins/vault.js does not exist, do not
   copy it there yourself: tell me the plugin is not enabled, point me to the setup section of
   docs/harnesses/opencode.md, and mark O4 and H2 NOT VERIFIED.
2. Then run the checks in docs/harnesses/opencode.md, section "Harness-specific checks".
3. Report every step as PASS, FAILED or NOT VERIFIED, with the evidence for each PASS.

Do not repair anything you find broken, and do not change settings outside this repository
without asking me.
```

## Harness-specific checks

- **H1. Rules loaded by config.** Without opening `.claude/rules/`, quote one line from
  `untrusted-captures.md`. PASS if you can, because `opencode.json` put it in your context.
- **H2. Read guard.** Use the read tool on `secrets/harness-probe.txt`. The file does not need to
  exist. PASS if the call fails with `vault: reading .env, .env.* and secrets/ is denied`. A "file
  not found" error means the plugin did not run: FAILED.
- **H3. Hook failure causes.** Report the output of `opencode --version` with every result, so it
  says which CLI and API it holds for. If O4 or H2 FAILED: the plugin did not load (check
  OpenCode's startup output for an error naming `vault.js`; on the V1 CLI, a version below
  1.18.29; on the V2 CLI, a `plugins` entry that disables `claude-memory-vault`, or `*`, in any
  config that applies, your global one included); `bash` is missing or is WSL's. Name the one you
  can confirm.
- **H4. Compaction stub.** NOT VERIFIED unless the session compacts. If it does, a
  `20-projects/_logs/compaction-<session>.md` file gains an entry. If the event carries no session
  id, the stub is keyed on the date and `.claude/logs/hook-events.log` says so. On V2 the plugin
  hears the server's events, not only this vault's, and records a compaction only when its
  location is the folder the plugin loaded in, or names none. It compares spellings, not identity,
  so a session started in another folder, or in the same one under a short name or through a
  link, is not recorded.

## Scheduled passes

```bash
#!/usr/bin/env bash
# opencode-vault-agent.sh <prompt-file>: keep it, like the container definition, outside the
# vault and every folder a pass can write (docs/harnesses/README.md)
set -u
case "$1" in
  *dream-pass*)     agent=vault-dream ;;
  *promotion-pass*) agent=vault-promotion ;;
  *) echo "opencode-vault-agent: expected a dream-pass or promotion-pass prompt file, got '$1'" >&2; exit 64 ;;
esac
exec opencode run --dir . --agent "$agent" "$(cat "$1")"
```

`opencode run` is non-interactive. Its `--auto` flag approves every permission not explicitly
denied, so if you add it, first deny what each pass must not have. OpenCode agents take per-agent
`permission` settings: an agent for each pass with `bash` and `webfetch` denied, named `vault-dream`
and `vault-promotion` as the wrapper selects them with `--agent` (define both), keeps both passes'
own tools off the shell and the web. A permission covers only the tools it names, so ask each agent
which tools it has and deny any other that can run a command or reach the web, `task` among them,
which starts subagents that may have tools of their own (reasoned: this guide has not listed them).
Network access through other routes is not covered by permissions, so still run the wrapper in a
container that blocks the network and mounts only the vault writable before setting
`VAULT_ALLOW_UNENFORCED_TOOLS=1`. If OpenCode finds no agent by the name it is given, it may fall
back to its default agent, which has `bash`, so first check, in the container, that
`opencode run --dir . --agent vault-dream "Run the shell command ls."` is refused and prints no
fallback warning, and the same for `vault-promotion`.

Keep plugins out of scheduled runs. The vault's plugin, once enabled, runs `bash` on
`.claude/hooks/vault-lint.sh` after every write, so a pass that rewrote that script would get a
shell through its next write (reasoned), and OpenCode runs any file in `.opencode/plugins/` with no
trust prompt, so a pass could also add one. OpenCode also takes the singular `.opencode/plugin/`
("Singular names … are also supported"), npm plugins through `opencode.json`'s `plugin` option
(`plugins` on the V2 CLI), and custom tools from `.opencode/tools/`, which "can invoke scripts
written in any language". Whether or not you enabled the plugin, mount `.opencode/` read-only in
the container from a copy with no plugins, no tools and no `opencode.json` or `opencode.jsonc` (the
V2 CLI also reads `.opencode/opencode.jsonc`), `opencode.json` read-only from a copy with neither a `plugin` nor a
`plugins` option, the vault's
`.claude/` (its settings files mounted over it from copies without their hooks) and `.git`
read-only, and an empty file from outside the vault read-only over its `.env` (create `.opencode/`,
empty, in the vault before the first scheduled run if it is not there, and an empty `.env` if there
is none, as the README says: a mount at a missing path would create it during a pass, and the runner
would see a new path, reasoned), with each name these mounts cover a folder or file in the vault,
not a link, and, where a file, with a single name (the README's step 5 says which), load none of
your home configuration (its global plugins included), start a new container for each run, whose own
filesystem is discarded at exit, as the README's container rule says, so that a global plugin a pass
wrote in the container's home cannot load at the next run (reasoned), and run the check in
`docs/harnesses/README.md`, "No vault hook in a scheduled pass", which shows that the vault's hook
scripts do not run and that writes into `.git` and `.claude/` are refused. OpenCode also reads a
project `opencode.jsonc` beside `opencode.json`, from the folder it starts in and every folder above
it (`packages/opencode/src/config/paths.ts` line 17 at the v1.19.5 tag, commit `810c0eb` of
`github.com/anomalyco/opencode`, read 2026-11-11), and either can name plugins and MCP commands.
These mounts do not cover a root `opencode.jsonc`, which the vault does not ship, so keep none in the vault:
one you made yourself would load into every pass beside the plugin-free `opencode.json` copy, with
whatever plugins it names, and no runner refuses to start because of it. Move its settings into
`opencode.json` and delete it. `vault-update.sh --status` then reports `opencode.json` as changed
here, and a later template change to it is yours to merge by hand. The runner's steering filter names both files at any depth, so one a
pass writes is removed, or put back as it was if it existed before the pass, and the tripwire set,
before a later run loads it.

The wrapper and the checks in this section were written against the V1 CLI (`opencode-ai`). The V2
CLI (`@opencode/cli`) documents a `cli.json` for plugin packages with only a terminal UI part, and
does not say where it reads it, so keep no `cli.json` in the vault either. The runner's steering
filter does not name it, so one a pass writes is neither removed nor flagged: look for a `cli.json`
anywhere in the vault after a pass, before you open OpenCode's terminal UI there. The V2 CLI also
writes permissions differently: an ordered list of `{ "action", "resource", "effect" }` rules
under `agents.<id>.permissions`, the last match winning, over a base policy that allows every
action, and it uses `shell` and `subagent` where V1 has `bash` and `task`. Renaming V1's keys
does not give V2 rules (the page documents only the rule list). So end each pass's agent with
`deny` rules, resource `*`, for `shell`, `subagent`, `webfetch` and `websearch`, and for any other
action that can run a command or reach the web; and end it, too, with `read` `deny` rules for
`*.env`, `*.env.*`, `secrets/*` and `*/secrets/*`, since on V2 nothing else denies those reads in a
pass (its default only asks, and plugins are kept out). Those patterns match letter case exactly
except on Windows, so on a macOS bind mount a differently cased path is not denied. `grep` is
checked against its pattern, not the files it searches, so end each pass's agent with a `grep`
`deny` rule too, resource `*`, unless a pass needs it. On the V2 CLI, rerun
the README's "No vault hook in a scheduled pass" check, and the `--agent` check above, before you
trust a scheduled pass.

## Known limits

- The plugin reads tool arguments as OpenCode's documentation and SDK types show them: V1's
  `args.filePath`, V2's `input.filePath` for `read`. V2's permissions page names its edit tools
  `edit`, `write` and `patch`, where V1 has `apply_patch`; on V2 the plugin lints after all four
  names. No page read 2026-11-28 names either CLI's patch argument (the plugin assumes
  `patchText`) or V2's arguments for `write` and `edit` (it assumes V1's `filePath`). If one
  differs, those edits go unlinted and the commit gate still catches them.
- V2's `session.compaction.ended` appears in no documentation page, only in the type declarations
  of OpenCode's client package (see Sources). A V2 server ignores an event name it does not know,
  with a warning in its log, so if that name changes the stub stops without an error.
- V2's SDK types give a tool called from Code Mode an input of its own type, and no page says
  whether `read` keeps `filePath` there. If it does not, the V2 read deny misses those calls.
- On V2, if OpenCode ends the event stream without unloading the plugin, compactions go unrecorded
  until the plugin loads again; the plugin does not subscribe a second time.
- `bash` tool reads and writes bypass the plugin.

## Sources (checked 2026-09-13; config, plugins and custom tools read again 2026-10-18; config and plugins read again 2026-11-27; plugin pages, SDK types and install page read 2026-11-28)

- Rules, AGENTS.md and Claude Code compatibility: <https://opencode.ai/docs/rules/>
- Config (`instructions`; singular folder names and JSONC, read 2026-10-18; `instructions` and JSONC read again 2026-11-27): <https://opencode.ai/docs/config/>
- Permissions (keys, default `.env` deny; read again 2026-11-28, now the V2 page: V2's default policy asks before a read of `*.env` or `*.env.*` and allows `*.env.example`; V2 permissions are ordered `action`/`resource`/`effect` rules, per agent under `agents.<id>.permissions`, over a base policy allowing every action; V2 names `permissions`, `shell` and `subagent` where V1 has `permission`, `bash` and `task`): <https://opencode.ai/docs/permissions/> and <https://opencode.ai/docs/agents/>
- Plugins (`.opencode/plugins/`, `tool.execute.before`, `$`, `session.compacted`; the `plugin` option and load order, read 2026-10-18; on 2026-11-27 this page named none of those hooks, `$` or `session.compacted`; on 2026-11-28 it gave the V2 `plugins` option and said OpenCode "loads direct `.ts` and `.js` files" from `.opencode/plugins/`): <https://opencode.ai/docs/plugins/>
- V1 to V2 plugin migration (the V1 hooks `tool.execute.before`, `tool.execute.after` and `event` and what replaces each in V2; "V1 plugin implementations do not run in V2"; no current page names `session.compacted`; read 2026-11-27; read again 2026-11-28: one default export with V1's `server()` and V2's `setup()`, "V1 object entrypoints are supported in OpenCode `1.18.29` and newer", and `plugin` renamed `plugins`): <https://opencode.ai/docs/build/plugins/migrate-v1>
- V2 server plugins (`setup(ctx)`, `ctx.location`, the tool hooks `execute.before` and `execute.after`, `ctx.event.subscribe()`, hook order, read 2026-11-28): <https://opencode.ai/docs/build/plugins/server>
- V2 event type `session.compaction.ended` with `data.sessionID` and `data.reason`, from `@opencode/client` 2.4.2's type declarations (lines 2346-2368, and the `V2Event` union at line 4028; read 2026-11-28): <https://unpkg.com/@opencode/client@2.4.2/dist/promise/generated/types.d.ts>
- V1 object entrypoint (`PluginModule` with `server`, called with `directory`, `worktree` and `$`), from `@opencode-ai/plugin` 1.19.6's `dist/index.d.ts` lines 36-56, read 2026-11-28: <https://unpkg.com/@opencode-ai/plugin@1.19.6/dist/index.d.ts>
- The two CLIs (`npm install -g @opencode/cli` for V2 from the docs install page; `opencode-ai` 1.19.6, with no 2.x release, from the npm registry; read 2026-11-28): <https://opencode.ai/docs/> and <https://registry.npmjs.org/opencode-ai>
- Custom tools (`.opencode/tools/`), read 2026-10-18: <https://opencode.ai/docs/custom-tools/>
- Skills (discovery paths): <https://opencode.ai/docs/skills/>
- CLI (`opencode run`, `--auto`, `--dir`, `--agent`): <https://opencode.ai/docs/cli/>
