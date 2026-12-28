# Changelog

What has changed in this template, and what a vault made from it has to do about each change.

Every entry carries an **Adopting this** note. That note is the only part of a release that can
carry a *semantic* change, because `vault-update.sh` moves bytes and cannot know that the `TIERS=`
line you customized inside `vault-check.sh` (see [`docs/customizing.md` §2](docs/customizing.md))
now needs a seventh entry. When a release needs nothing from you, the note says so in as many words,
because "nothing to do" and "nobody wrote the note" look identical otherwise.

**Apply the notes in release order.** A vault three releases behind applies three notes, oldest
first. A note may undo something an earlier note asked for, and reading them out of order gives a
result neither of them intended.

How to see where you stand, and what moved:

```bash
bash .claude/scripts/vault-update.sh --status
# then fetch a newer copy yourself, the release tag rather than the default branch, and compare
git clone --depth 1 --branch <tag> https://github.com/<owner>/claude-memory-vault.git ../template-new
bash .claude/scripts/vault-update.sh --check --from ../template-new
```

[`docs/updating.md`](docs/updating.md) explains both, and says what they do not protect against.

---

## 1.13.0 — 2026-12-28

The control suite can run in parts, so this repository's Windows checks can run them side by side.
No script, hook or rule that a vault runs changes, only the suite that tests them.

### Added

- **`RUN_TESTS_SHARD=<i>/<n>` runs one part of `run-tests.sh`.** The parts are whole sections,
  shared out by how long each takes on Windows, and together they run every section once.
  `docs/reference.md` §4.2 describes it. A run without it covers the whole suite, as before.

### Changed

- **The `runners` and `retention` sections are split.** `runners` is now `runners`,
  `runners-fence`, `runners-commits`, `runners-history`, `runners-lock` and `runners-signals`, and
  `retention` is now `retention` and `retention-recovery`. The controls are the same. To run what
  `RUN_TESTS_ONLY=runners` or `RUN_TESTS_ONLY=retention` ran before, run each of the new names.
- This repository's CI runs the Windows control suite in seven parts. No vault receives that file.

### Adopting this

- Nothing has to be done. If a script of yours sets `RUN_TESTS_ONLY=runners` or
  `RUN_TESTS_ONLY=retention`, add the new names above, or it now covers less.

## 1.12.2 — 2026-12-25

One word in `README.md`. No script, hook or rule changes.

### Fixed

- **`README.md` said `vault-check.sh` checks five frontmatter invariants.** It checks nine, C1 to
  C9, as the frontmatter contract section of the same file already said.

### Adopting this

- Nothing has to be done. `README.md` is a seed file, so if you kept its *What you get* section,
  change "five frontmatter invariants" to "nine" by hand.

## 1.12.1 — 2026-12-24

One fix to what `vault-check.sh` says about a git history it cannot read, and more time for this
repository's Windows CI job.

### Fixed

- **`vault-check.sh` no longer says "No retention pass is in this repository's history" when git
  could not read that history.** It ignored git's error, so a damaged repository read like one no
  retention pass had run in, although the documentation promised "unknown". It now prints `The last
  retention pass is unknown (git could not read the history).`
- **The dream and promotion line no longer says "none in this history" when the branch's file under
  `.git/refs/` is empty.** It says `unknown` for both.
- **`AGENTS.md` and `docs/reference.md` now say when that line is left out.** They and the 1.12.0
  entry below, which stays as it was published, said it is left out whenever the retention line
  cannot answer. On a read error it was printed in 1.12.0 and still is, with the date of each pass
  git can read and `unknown` for the others.

Counts and exit codes are unchanged. One case still reads as no pass: when the branch's ref itself
is gone, git gives the message it gives for a new repository, so both lines still say that no pass
has run.

### Changed

- This repository's CI gives the Windows control-suite job 180 minutes instead of 120. No vault
  receives that file.

### Adopting this

- Take `vault-check.sh` and `run-tests.sh` together. The new control in the suite fails against the
  old `vault-check.sh`.
- **If `vault-check.sh` now says git could not read the history,** the update did not
  cause it. Copy the vault's folder first, then run `git fsck` in it.

## 1.12.0 — 2026-12-23

The dashboards no longer need a plugin, the nightly dream pass is told which notes
are new to it, and `vault-check.sh` shows when the scheduled passes last left something behind.

### Changed

- **The 13 dashboards in `VAULT-INDEX.md` are Bases blocks instead of Dataview queries.** Bases is
  an Obsidian core plugin, public since Obsidian 1.9.10, so there is nothing to install and
  Restricted Mode can stay on. The queries ask what they asked before. Three things to know. A note
  with no review date comes first in every review queue, one with an empty date included. The tables
  can be edited, so `last_verified` is shown through a formula, which cannot be typed over. And the
  orphan list does not refresh by itself: a note that gains a link stays listed until the index is
  opened again. New vaults no longer list `dataview` in `.obsidian/community-plugins.json`. The
  runners still treat it as a plugin that can run code, for vaults that keep it.
- **The dream pass is given the changed notes and told to open them first.** `dream-pass.sh` now
  lists, in `.claude/logs/dream-pass.git-state.txt`, the project logs, auto-memory notes, daily
  notes and captures added or changed since the last dream commit. The agent is told to open those
  before anything else, all of them up to 30 and at least 30 when there are more, and to name the
  ones it did not open under `# Left unread` in its journal, and the runner puts those at the top of
  the next list. The list stops at 200 notes, and says how many it left out. Before this the agent
  chose from its own folder listing, which stops at 100 files, and in a large vault it could finish
  without opening one auto-memory note.

### Added

- **A scheduled-pass line in `vault-check.sh`.** A full scan now prints the last commit the dream
  pass and the promotion pass each made, with its date and age, or `none in this history`. An old
  dream date means the pass is not running, is failing, or writes journals that git ignores, that a
  sync plugin commits first or that another machine has not pushed. A promotion pass that promotes
  nothing commits nothing, so an old promotion date can also mean that. The line changes no count
  and no exit code, and is left out when the retention line above it says git cannot answer.

### Adopting this

- **Obsidian 1.9.10 or later is needed for `VAULT-INDEX.md`.** Check Help → About first. In an older
  app the tables show as code. They were tested on 1.15.1.
- **If you edited the queries in `VAULT-INDEX.md`,** port your edits before you take the file:
  `docs/customizing.md` §4 has the five rules a Bases block has to follow. Your own Dataview queries
  in other notes keep working for as long as you keep the plugin.
- **If only the shipped dashboards used Dataview,** you can remove the plugin. Nothing shipped needs
  it.
- **Take `dream-pass.sh`, `lib/runner-common.sh` and `.claude/agents/dream-agent.md` together.** The
  library builds the list, the runner writes it, and the agent file says to read it.
- **Expect a dream pass to cost more when many notes changed.** Before this change, two
  passes that opened five or fewer files cost USD 0.52 and 0.43, and a later one, on a newer model,
  opened 41 for 1.15. One with an early version of the list opened 30 notes for 0.71.
- **If a script of yours reads the last lines of `vault-check.sh` by position,** there is one more
  line between the retention line and the template version line.

## 1.11.0 — 2026-12-14

`vault-check.sh` now names lines that look like a credential, in every vault. Until now the only
such scan was a step of the template's own CI, which no vault receives.

### Added

- **Credential lines in `vault-check.sh`.** Every note it checks, in a full scan or named after
  `--`, is also read for a line that looks like a secret: a key name such as `password:` or
  `api_key=` followed by a long value, a GitHub, GitHub fine-grained, GitLab, Slack, Anthropic,
  AWS or Google token prefix, or a private key header. Each one found is named after the count
  line as `vault-check: <note>:<line> — possible credential (<kind>); ...`, by note and line
  number only, never by its text, with a total. A note none of the patterns' opening words
  appears in is not read again, so a clean vault costs no extra process. **A hit changes no count
  and no exit code**: a pattern matches by shape, and prose can trip it. When the scan cannot give
  a clean answer for a note (`grep` failing or missing, or printing anything but the note's own
  line numbers), a `DEGRADED - the credential scan` line says so and none of that note's findings
  is printed. `docs/reference.md` §4.1 lists the patterns and the known limits.
- **The dream and promotion runners log those lines.** Their check runs on exactly the files a
  pass is about to commit, and its output reached the log only when it failed. A `CREDENTIAL:`
  line now carries any credential lines into the log, and says that the pass's run log may hold
  the same text. The files are committed as before.
- **The rules say not to open a flagged line.** `AGENTS.md` §6, `.claude/rules/security.md`,
  `.claude/rules/untrusted-captures.md` and the onboard-project skill tell an agent never to read a
  line the check names, because that would put the secret into its context; the owner redacts it.
- Sixteen controls in the suite (`cred-*`): each pattern and key name named at its line,
  lookalikes silent, no byte of a token on stdout or stderr, the exit code, count line and order
  of lines unchanged, CRLF notes, named mode, a note with no frontmatter, the templates prune, a
  failing `grep`, a `grep` that prints context lines or a line number the note does not have,
  `GREP_OPTIONS`, a token in a frontmatter value, the commit gate, and the runner's log for a
  found line and for a scan that could not run. Every token in them is put together while the
  suite runs.

### Changed

- **A frontmatter value that looks like a credential is withheld** from the C4–C7 line that
  prints it, as `(withheld: it looks like a credential)`. Only the printed text changes: a wrong
  value still fails, and a valid one with such a word in its inline comment still passes.
- The template's own CI credential step scans for the same four new prefixes.

### Adopting this

1. **Take the changed files.** If you edited `vault-check.sh`, `lib/runner-common.sh` or
   `run-tests.sh`, merge: the new code is one rule in `note_facts`'s awk program, an
   `unset GREP_OPTIONS` at the top, a withheld-value test and a `lines` fact in `note_facts`,
   three functions and the pattern list before `check_note`, one call in `check_note`, the lines
   after the count line, two blocks in `commit_owned`, and new blocks in three sections of the
   suite.
2. **Run `bash .claude/scripts/vault-check.sh` once.** If it names a line, open that note yourself,
   not through an agent, and replace the secret by hand; rotate it if it was real, because a
   committed note keeps it in the history. If the line is ordinary prose, reword it. Nothing
   refuses over it either way, so there is nothing else to do.
3. A caller that reads the exit code or the count line needs no change. One that expects nothing
   on stdout after the count line of a `--` scan but a refused-link line now also sees the
   credential lines and the `DEGRADED - the credential scan` line. One that matches a C4–C7 line
   by the value it prints sees the withheld placeholder for a value shaped like a credential.
4. **If your vault's repository has its own copy of `.github/workflows/ci.yml`** (a vault made with
   "Use this template" gets one, and no update ever changes it), add
   `|github_pat_[A-Za-z0-9_]{60,}|glpat-[A-Za-z0-9_-]{20,}|xox[abpr]-[0-9A-Za-z-]{10,}|AIza[0-9A-Za-z_-]{35}`
   to the end of the pattern in its "No credentials committed" step if you want it to look for
   the same prefixes.
5. The shipped files this release touches are `.claude/scripts/vault-check.sh`,
   `.claude/scripts/lib/runner-common.sh`, `.claude/scripts/run-tests.sh`,
   `.claude/rules/security.md`, `.claude/rules/untrusted-captures.md`,
   `.claude/skills/onboard-project/SKILL.md`, `.agents/skills/onboard-project/SKILL.md`,
   `AGENTS.md`, `README.md`, `docs/reference.md` and `docs/setup.md`, plus `VERSION`, this file and
   `.claude/template-manifest`.

---

## 1.10.0 — 2026-12-04

Claude now sees the lint's findings, and scheduled passes log what they used.

### Added

- **The lint passes its finding to Claude as context.** Claude Code does not show Claude the stderr
  of a hook that exits 0, so until now Claude was not told about a note it wrote with missing
  frontmatter or an invisible character. The shipped `.claude/settings.json` now sets
  `VAULT_LINT_CONTEXT=1` on the lint's command, and the hook then prints the finding as JSON that
  Claude Code adds to Claude's context. It still exits 0 and blocks nothing.
- **A claude-mode dream or promotion pass logs a `USAGE:` line**: how it ended, its turns, cost and
  tokens, or that the stream held no result. A pass that ended before its output could be read logs
  none.

### Fixed

- **The promotion pass's state file says how many diff lines it left out.** The heading said "first
  400 lines" whether or not any were cut.
- **The promotion agent's rule about workers no longer implies that Claude Code can start one.**
- **The reference says that `maxTurns` in the agent files does not cap a scheduled pass.** Claude
  Code 2.1.336 ran a test agent with `maxTurns: 1` for five turns.

### Adopting this

1. **Take the changed files.** If you edited one of them, merge.
2. **If your vault keeps its own `.claude/settings.json`,** put `VAULT_LINT_CONTEXT=1` and a space
   before the quoted `vault-lint.sh` path in its `PostToolUse` command. Without it the lint works as
   before and Claude does not see its findings. The order you take the two files in does not matter,
   because an older copy of the hook ignores the variable.
3. The shipped files this release touches are `.claude/settings.json`,
   `.claude/hooks/vault-lint.sh`, `.claude/scripts/lib/runner-common.sh`,
   `.claude/scripts/promotion-pass.sh`, `.claude/scripts/run-tests.sh`,
   `.claude/agents/promotion-agent.md`, `docs/reference.md`, `docs/customizing.md`,
   `docs/harnesses/claude-code.md`, `docs/harnesses/copilot.md` and `docs/harnesses/cursor.md`, plus
   `VERSION`, this file and `.claude/template-manifest`.

---

## 1.9.2 — 2026-11-30

One correction and two additions to the documentation, and two new controls in the suite. No
hook, runner, rule, skill or plugin changes.

### Fixed

- **`docs/setup.md` no longer says `PROJECT-INDEX.md` is a Dataview query.** It is a
  hand-maintained table, as the note itself says. The 13 dashboards in `VAULT-INDEX.md` are the
  Dataview queries. The paragraph now says that of `VAULT-INDEX.md` alone, and names
  `PROJECT-INDEX.md` only to say it is a table.

### Added

- `docs/customizing.md` §6, **Third-party skill packages: Obsidian Connectors**: what Obsidian's
  skill package does in a vault like this one, as of 2026-11-29. Its Markdown skill teaches
  frontmatter without `tier` or `type`, four of its skills, out of seven, run shell commands that
  the lint hook and the read deny do not see, its Headless skill can sync and publish a vault off
  the machine, and a claude-mode scheduled pass cannot run those commands through a shell tool.
- `docs/customizing.md` §3, **Capturing web pages with Obsidian Web Clipper**: a Clipper template
  that gives each clip this vault's frontmatter, with what `vault-check.sh` reports when a clip's
  `tier`, `type` or `created` goes wrong.
- Two controls at the end of the runners section. `obsidian-fence-themes`: the fence snapshot
  lists files under `.obsidian/themes/` and `.obsidian/snippets/`, and not `appearance.json` or
  `graph.json`. `obsidian-steer-themes`: the steering filter names a theme, a snippet and both
  bare folders, and not those two files or a daily note. No suite line named either folder
  before.

### Adopting this

1. **Take `docs/setup.md`, `docs/customizing.md` and `.claude/scripts/run-tests.sh`.** Nothing a
   pass, a hook or the commit gate does changes. If you edited setup.md's Dataview paragraph,
   customizing.md or run-tests.sh, merge: one paragraph in setup.md, two new subsections in
   customizing.md, one new block at the end of run-tests.sh's runners section.
2. The shipped files this release touches are `docs/setup.md`, `docs/customizing.md` and
   `.claude/scripts/run-tests.sh`, plus `VERSION`, this file and `.claude/template-manifest`.

---

## 1.9.1 — 2026-11-29

Three fixes to the control suite and three corrections to the documentation. No hook, runner,
rule, skill or plugin changes.

### Fixed

- **The runners section's journal checks no longer fail when a run crosses midnight.** The suite's
  fake agent named each dream journal by the date at the moment it ran, while the checks that
  failed took their date once, at the start of the block that tests the runners' commits. A
  Windows CI run that crossed 00:00 UTC had the fake write the new day's journal while those
  checks looked for the old day's, and five controls failed. The fake and the checks that name
  its journals now take one fixed day, `FAKE_DAY`, set at the top of the section. It is not
  today's date on purpose, so a check that still looks for a journal by the clock's date finds
  none, on every run, not only across midnight. The dream runner never reads a journal's date (it
  commits any `dream-*.md`), so no runner changed. The retention section's own dates still come
  from the clock; this fix does not cover them.
- **The check that a timed-out dream pass records nothing now also checks the journal was
  written.** Its journal leg asked only that the journal's name be absent from the runner's
  record, so it passed whenever that name was wrong. It now also asks that the journal the pass
  appended to is there, modified, under the same name.
- **The check that a git-ignored journal is not committed now also checks the journal was
  written.** It asked only that nothing was committed and that the log said why. It now also asks
  that the ignored journal is there under `FAKE_DAY`'s name.

### Changed

- `docs/harnesses/opencode.md`, Known limits: the sentence on undocumented tool arguments now says
  which pages it means, "No page read 2026-11-28", and reads more plainly.
- `docs/harnesses/opencode.md`, scheduled passes on the V2 CLI: the `grep` `deny` rule is now told
  to come at the end of each pass's agent like the other `deny` rules, since V2's rules are ordered
  and the last match wins.
- **A correction to the 1.9.0 entry below, which stays as it was published:** its "(after a failed
  one too)" applies to all four tool names, not only `apply_patch`. On V2 the plugin lints after a
  failed `write`, `edit`, `patch` or `apply_patch` as well.

### Adopting this

1. **Take `.claude/scripts/run-tests.sh` and `docs/harnesses/opencode.md`.** Nothing a pass, a
   hook or the commit gate does changes, and the 1.9.0 correction asks nothing new of anyone who
   adopted 1.9.0.
2. The shipped files this release touches are `.claude/scripts/run-tests.sh` and
   `docs/harnesses/opencode.md`, plus `VERSION`, this file and `.claude/template-manifest`.

---

## 1.9.0 — 2026-11-28

The opt-in OpenCode plugin is now written for both of OpenCode's plugin APIs, and the suite holds
each half; it has not been run live. OpenCode ships two CLIs, `opencode-ai` (1.x, V1 plugins) and
`@opencode/cli` (2.x, V2 plugins), and its documentation says V2 does not run V1 plugins. **If you
enabled the plugin, you must act**: read the adopting note. Nothing changes for a vault that never
copied it into `.opencode/plugins/`, unless it runs scheduled passes through OpenCode (step 2).

### Changed

- **`.claude/adapters/opencode/vault.js` is one default export with a V1 `server()` and a V2
  `setup()`.** OpenCode's documentation says V1 calls `server()`, and V2 calls `setup()` and
  ignores `server()`. The V1 hooks are the 1.8.0 plugin's, unchanged. Only the entry point moved,
  from the named export `VaultPlugin` to the default export's `server()`, so the V1 half needs the
  V1 CLI at 1.18.29 or newer, from which OpenCode's documentation supports this form. The V2 half
  denies the same reads, lints after `write`, `edit`, `patch` (V2's name for its patch tool) and
  `apply_patch` (after a failed one too),
  and records a compaction on V2's `session.compaction.ended` event, with `manual` or `auto` as
  OpenCode reports it, for its own location or for an event that names none. It runs the hook
  scripts through Node's `child_process`, as V2 has no `$`. It imports only Node's built-in
  `node:child_process` and `node:path`. Its id is `claude-memory-vault`.
- **Never run live.** The tier stays Held: three new controls drive the V2 half and the shape of the
  file (`opencode-plugin-shape`, `c10-opencode-v2-normalised`, `opencode-v2-after-hook`), a fourth,
  `opencode-guide-quotes-denial`, which needs no Node, holds the guide's H2 quote to the plugin's
  message, and the two V1 controls now load the V1 half from the default export. A refused read
  counts only when it throws the plugin's own message. `session.compaction.ended` is in no
  OpenCode documentation page, only in its client package's type declarations; the guide says so.
- `docs/harnesses/opencode.md` drops the blanket "may not load", keeping it only for the V1 CLI
  below 1.18.29, and says which CLI and API each part holds for. It names V2's `plugins` option and
  `.opencode/opencode.jsonc` in the scheduled-pass mounts, asks for no `cli.json` in the vault,
  scopes its scheduled-pass checks to the V1 CLI, and gives V2's permission names. The other
  places that qualified the plugin as V1 only now say V1 and V2.
- **OpenCode's default `.env` rule differs by CLI.** The V1 CLI denies reading `*.env` by default;
  the V2 CLI's default policy asks first, for `*.env` and `*.env.*` alike (it allows
  `*.env.example`). The guide, the harness
  table and the plugin's comment now say so. With the plugin enabled, both are denied either way.

### Adopting this

1. **If `.opencode/plugins/vault.js` exists in your vault**, the suite fails
   `.opencode/plugins/vault.js differs from .claude/adapters/opencode/vault.js` until you act.
   Run `opencode --version` first.
   - On the V2 CLI (`@opencode/cli`), or the V1 CLI at 1.18.29 or newer, copy the new plugin in
     from the vault root, after reading it:
     ```bash
     cp .claude/adapters/opencode/vault.js .opencode/plugins/vault.js
     ```
     Commit the copy if you had committed the old one. This file has never been run under
     OpenCode, so then run the guide's H2 check (`docs/harnesses/opencode.md`, "Harness-specific
     checks") and report H3's `opencode --version`; until H2 passes, treat the read deny as absent.
   - On the V1 CLI below 1.18.29 the new file may not load. Upgrade OpenCode to 1.18.29 or newer,
     then copy as above. Or delete `.opencode/plugins/vault.js`, which gives up the plugin's
     `.env.*` and `secrets/` read deny, its lint and its compaction stub; an absent copy passes
     the suite.
2. **If you run scheduled passes through OpenCode** in command mode, whether or not you enabled
   the plugin, re-read `docs/harnesses/opencode.md`, "Scheduled passes". The `.opencode/` copy you
   mount must hold no `opencode.json` or `opencode.jsonc`, and the `opencode.json` copy neither a
   `plugin` nor a `plugins` option. Keep no `cli.json` in the vault. On the V2 CLI
   (`@opencode/cli`), rewrite each pass's agent as V2 permission rules, ending with `read` denies
   for `.env` files and `secrets/` and a `grep` deny (the guide's "Scheduled passes" says how), and
   rerun the README's "No
   vault hook in a scheduled pass" check and the guide's `--agent` check before the next pass.
   Otherwise, if you never enabled the plugin, nothing changes for you.
3. The shipped files this release touches are `.claude/adapters/opencode/vault.js`,
   `.claude/hooks/postcompact-wrap-up.sh` (a comment), `.claude/scripts/run-tests.sh`,
   `AGENTS.md`, `README.md`, `docs/harnesses/README.md`, `docs/harnesses/opencode.md` and
   `docs/reference.md`, plus `VERSION`, this file and `.claude/template-manifest`.

---

## 1.8.0 — 2026-11-28

`vault-check.sh`'s four `WARNING` kinds are now violations, as `AGENTS.md` §4 and the 1.7.x
releases said they would be. A note that drew a `WARNING` line under 1.7.x fails the check (exit 1)
under 1.8.0, so **it can refuse your commits and your scheduled passes**: read the adopting note
before you take it.

### Changed

- **Four new invariants, C6 to C9, each a violation with exit 1.** C1 to C5 keep their meaning.
  - **C6**: the `tier:` value is `short`, `medium` or `long`, an empty value failing, and the
    tier of the folder the note is in (`01-inbox/`, `10-daily/` and `40-llm-wiki/raw/` short,
    `20-projects/` medium, `30-knowledge/`, `31-standards/` and `40-llm-wiki/wiki/` long).
  - **C7**: the `type:` value is one of `reference`, `daily`, `project-log`, `moc`, `standard`,
    `wiki-entity`.
  - **C8**: a note in a long-tier folder holds a `[[wikilink]]`.
  - **C9**: `tier`, `type`, `created` and `last_verified` are each written once, as `key: value`:
    not as `"key":`, `'key':` or `key :`, not with the value straight after the colon, and not
    twice. A future `last_verified` written one of those ways passed C5.
- Each prints as `<note> — C<n> — <what>` before the count line, in both modes, and counts in
  `N violation(s)`. The text after the ID is the 1.7.x warning's text. The `vault-check: WARNING:`
  lines and the closing `vault-check: N warning(s).` line are gone.
- The commit gate (`.claude/githooks/pre-commit`) refuses a commit over such a note, and in a vault
  that is a git repository a dream or promotion pass that writes one ends `CHECK-FAILED` (exit 5)
  with the C6–C9 line in its log.
  New controls hold both, with a note that fails C8 and nothing else.
- CI's two "the shipped tree draws a warning" steps are gone: the exit code holds the shipped
  notes to C6–C9 now.

### Adopting this

1. **First, if you customized `vault-check.sh`'s lists** (`docs/customizing.md` §2), carry each
   change into the new file before you read its findings, or it fails notes that are right for
   your vault: the `type` list in `check_note()` decides C7, the `short|medium|long` case beside
   it decides C6's values, and `folder_tier()` decides C6's folders and which folders C8 holds to
   a wikilink. A type or tier you added and did not carry fails every note that uses it.
2. **Find the notes 1.8.0 fails.** On 1.7.9 with the stock lists,
   `bash .claude/scripts/vault-check.sh` from the vault root, unpiped, prints a
   `vault-check: WARNING:` line for each one, and **if it prints none, nothing changes for you.** An older vault prints fewer of them (1.6.x none, and
   the `tier:long` kind only since 1.7.2), and a customized one is judged by its own lists, so
   there take `vault-check.sh` first (step 1) and run it, or, once step 1's changes are carried
   into it (none if you customized nothing), run the one in the copy you fetched against your
   vault, which reads and never writes:
   ```bash
   CLAUDE_PROJECT_DIR="$PWD" bash ../template-new/.claude/scripts/vault-check.sh
   ```
   Fix each note it names by hand, never by a sweep that stamps keys across many notes
   (`AGENTS.md` §9): its folder's `tier`, a `type` from the list, a `[[wikilink]]` to a peer or an
   index if it is long-tier, and each key written once as `key: value`. Or move it out of the
   content-tier folders until you can.
3. **There is no switch that keeps them advisory.** A pass checks the notes it writes and the ones
   an earlier pass left uncommitted, so an old note of yours that fails C6–C9 does not stop your
   passes, but with the commit gate on (`git config core.hooksPath .claude/githooks`) it refuses
   every commit until it is fixed.
4. **A note an earlier pass left uncommitted is checked again on the first 1.8.0 run**, before the
   agent starts. One that fails C6–C9 is put back on its own: into the state directory's
   quarantine by the promotion pass, and left in place, uncommitted, by the dream pass, as for
   C1–C5. A note the promotion pass itself writes that fails C6–C9 puts back every note that pass
   wrote, not only that one.
5. A note that violates C6–C9 now makes a run that also refused a link exit 1, not 2, as a C1–C5
   violation always did. A script of your own that read the `WARNING` lines finds none; read the
   violation lines, or the count line's numbers and the exit code.
6. The shipped files this release touches are `.claude/scripts/vault-check.sh`,
   `.claude/scripts/run-tests.sh`, `.claude/agents/promotion-agent.md`, `AGENTS.md`, `README.md`,
   `docs/concepts.md`, `docs/customizing.md`, `docs/reference.md` and `docs/setup.md`, plus
   `VERSION`, this file and `.claude/template-manifest`.

---

## 1.7.9 — 2026-11-28

The dream and promotion runners now refuse to start while the vault holds a link. Until now the
fence recorded a link and not what it points to, so a write through a link already in the vault
landed outside it unseen and the pass committed with exit 0. This closes the known limit in
`docs/reference.md` § 4.3 that a link was fenced only as a link, and **it can stop your scheduled
passes**: read the adopting note before you take it.

### Changed

- **A link in the vault refuses a pass (exit 1), before the agent starts.** A symlink or a
  junction, to a folder or a file, anywhere in the vault, other than `.obsidian` and `.git`
  themselves, which the fence reads through. The runner does not tell a link that points into
  the vault from one that points out of it. The log names up to ten of them and counts the
  rest: `ERROR: the vault holds N link(s), and a pass could write through one where the runner
  cannot see it: ...`. Measured before the change on 1.7.8: a write through a junction on
  Windows, and through a folder symlink and a file symlink on WSL, each committed with exit 0 and
  the file outside the vault changed; after it, each pass is refused and nothing outside changes.
  The check walks the whole vault, inside a `.obsidian` or `.git` that is a link too, and reads
  the fence's own link lines for a worktree vault's common git folder. A walk that fails twice
  (a folder `find` cannot read, for one), a snapshot that read nothing, or a list that could not
  be written refuses with `could not list the links in the vault`, never a silent "no links".
  With `.claude/logs` linked, the refusal is written to the state directory's
  `dream-pass.uncontained.log` (or `promotion-pass.uncontained.log`), not through the link.
- `memory_override`'s own refusals of a linked or unlistable memory folder, and the import
  list's handling of links, stay for a link made after the runner's snapshot; a whole pass now
  meets the general refusal first.

### Known limits

- Hard links are not looked for. A write through one is seen, but after containment puts back
  the file's name in the vault its other name keeps what the pass wrote, and an allowed write
  (a journal the pass appends to) changes the other name too.
- A link a person or a sync tool adds after the runner's snapshot is seen when the pass ends
  (exit 2; on a steering surface it is also contained), but what the pass wrote through it
  outside the vault is not undone; in the parts of `.obsidian` and `.git` the fence never
  reads it is not seen at all. A link swapped and put back within the pass is not seen.
- Whether Git Bash reports Windows reparse points other than junctions and symlinks, such as
  OneDrive cloud-file placeholders, as links was not measured. Where it does, the vault is refused.

### Adopting this

1. **Before you take this, list the links in your vault.** From the vault root, in Git Bash,
   WSL, Linux or macOS:
   ```bash
   find . -type l ! -path ./.obsidian ! -path ./.git
   ```
   and, where `.obsidian` or `.git` is itself a link, the same command started at `./.obsidian/`
   or `./.git/`. In a vault that is a git worktree (its `.git` is a file), a link in the parts of
   that git folder the fence reads (its `hooks/` and config, for example) refuses too, named
   under `.git-common/` in the log; `find "$(git rev-parse --git-common-dir)" -type l` lists
   every link there, a superset. On Windows use Git Bash, which the runners need anyway:
   PowerShell's `Get-ChildItem` does not walk the vault as the runner does. **Every path the
   first `find` prints will stop your dream and promotion passes** until you replace the
   link with the folder or file it points to, or remove it, even a link that points to another
   folder inside the vault. Likely ones: a linked `templates/` folder (which `vault-check.sh`
   skips), a tier folder linked or junctioned to a synced folder outside the vault (which
   `vault-check.sh` already refuses, exit 2), `.claude/skills` or another `.claude/` folder linked
   to a shared copy, a plugin build linked into `.obsidian/plugins/`, `90-auto-memory` linked
   elsewhere, `node_modules/.bin`, a Python `.venv/bin`, and anything under a `.claude/worktrees/`
   you keep in the vault. There is no setting that allows a link.
2. **A folder in the vault that `find` cannot read now stops both passes too**, with `could not
   list the links in the vault`, as does a `.obsidian` or `.git` link whose target is gone. The
   command above names such a folder on stderr. Before, the fence passed over it silently.
3. **If the command prints nothing, nothing changes for you.** `.obsidian` or `.git` kept as a
   link still works as before.
4. Take `.claude/scripts/lib/runner-common.sh`, `dream-pass.sh` and `promotion-pass.sh` together.
   A 1.7.9 runner refuses a library from 1.7.5 to 1.7.8 (exit 1,
   `lib/runner-common.sh has no vault_links`); a 1.7.8 runner with the 1.7.9 library runs without
   the check (reasoned, not run).
5. The shipped files this release touches are `.claude/scripts/lib/runner-common.sh`,
   `.claude/scripts/dream-pass.sh`, `.claude/scripts/promotion-pass.sh`,
   `.claude/scripts/run-tests.sh`, `.claude/skills/onboard-project/SKILL.md` and its copy in
   `.agents/skills/`, `AGENTS.md`, `docs/reference.md`, `docs/setup.md`, `docs/customizing.md` and
   `docs/harnesses/README.md`, plus `VERSION`, this file and `.claude/template-manifest`.

---

## 1.7.8 — 2026-11-27

Each harness now has a tier saying what the control suite holds for it. Two new controls hold the
wiring that makes a harness call its hook, and each guide says whether that harness has been run
live. No hook, runner, rule or checker changes what it does.

### Added

- **The wiring table.** Until now the suite proved that a hook script a config names exists, and
  not that the harness would call it. A renamed event key, matcher or handler field left the
  script named and the harness running nothing, and nine sections of the suite passed each such
  break. `harness-wiring` reads a table of every event the Codex, Gemini CLI, Cursor, Copilot and
  Windsurf configs wire (its matcher, the field that runs the hook, and the script), plus
  `opencode.json`'s `instructions`, Gemini CLI's `context.fileName`, the `version` of the Cursor
  and Copilot files and Codex's `[features] hooks`. It fails when a config no longer holds a row. Template only,
  `tmpl-harness-wiring-pinned` also fails an event with no row, a matcher that is not exact, and
  a row whose guide does not name its event beside the source it cites.
- **The OpenCode plugin's after-hook and compaction handler are driven.** `opencode-plugin-after-hook`
  loads the plugin with a stand-in for OpenCode's `$` and drives a write, an edit, an
  `apply_patch` whose `patchText` adds, updates and moves files, a read, a shell call, and the
  `session.compacted` event. Until now only its read hook was tested.
- **A tier for each harness.** `docs/harnesses/README.md`'s support table has a Tier column, and
  `AGENTS.md` § 8 a Tier row pointing at it. Claude Code is Core. Codex, Gemini CLI, Cursor,
  Copilot, Windsurf, Pi and Oh My Pi are Held: a one-line break of any event name, matcher,
  handler, or the field that runs a hook and the script it names, fails a control required on every
  OS the harness runs on. The interpreter and path a command puts before the script are not held.
  For the five harnesses' configs and the OpenCode plugin that
  is 70 one-line mutants, each failing the control that holds it first, plus 20 mutants of the
  new checks themselves, all killed (on Windows, Git Bash, and on Ubuntu in GitHub Actions). Pi's and Oh My Pi's eight handlers
  were already held by their drivers. OpenCode is **Held (V1 plugin API)**, see below. Aider and Hermes Agent are
  Documented. `CONTRIBUTING.md` says what a new harness is held to.
- **Each guide has a `Live record:` line**, saying which version was run live, on which OS and
  when, or that the harness was not run live and when its documentation was checked. Oh My Pi has
  been run live with the vault's extension. Claude Code's record is a hook probe and a dream pass on
  2.1.301, not a run of its lint and compaction hooks, and Copilot has one behaviour measured. The
  rest have not been run live. `tmpl-harness-guides-live-line` fails a guide without exactly one such line.

### Changed

- **The OpenCode plugin is marked as written for OpenCode's V1 plugin API.** OpenCode's
  documentation, read 2026-11-27, describes a V2 plugin API and says V1 implementations do not run
  in V2. Whether a current OpenCode still loads this plugin was not checked. Its lint, compaction
  stub and read deny are now described as unproven on current OpenCode in its guide, in
  `AGENTS.md` § 8, in the support table, in `docs/reference.md` and in the plugin's own header. The
  plugin's code is unchanged; a port is a later release. `opencode.json`'s `instructions` key is
  still documented and is not affected.
- **Copilot's and OpenCode's guides cite pages read 2026-11-27**: GitHub's hooks configuration page for the
  `PostToolUse` name, and OpenCode's configuration and V1 migration pages.

### Adopting this

1. **Nothing a pass, a hook, the lint or the commit gate does changes.**
2. **If you enabled the OpenCode plugin by copying it to `.opencode/plugins/vault.js`, copy it
   again.** Its header gained four comment lines, so the suite's check that your enabled copy
   matches the reviewed adapter fails until the copy is the new file. Read
   `docs/harnesses/opencode.md`'s note first: on a current OpenCode the plugin may not load at
   all.
3. **`harness-wiring` runs in your vault too, with Node 18 or later.** It fails if a shipped hook
   config no longer wires an event, matcher, handler field or script as the table in
   `run-tests.sh` says. That is a hook you have lost, unless you changed it on purpose. A matcher
   you widened by adding alternatives (`Edit|Write|MultiEdit`) still passes. A matcher written as
   `.*`, `*` or with anchors, or removed, fails, as does a config you rewired on purpose. A config
   you deleted fails too, as the suite's hook-reference check already did: restore it, or expect
   that FAIL. Comments are read only in `opencode.json`, which OpenCode documents as JSONC. A
   comment in any other JSON hook config fails, because no guide records that harness reading
   one, and the harness may refuse the file. Codex's `hooks = false`, under `[features]`, as
   `features.hooks` or in an inline `features` table, fails as well. Without Node the new controls skip by name, and the two
   `tmpl-` controls skip in any vault.
4. **`README.md` is classed `seed`**, so merge its one changed line (the OpenCode plugin's comment
   in the repository layout) by hand if you want it.
5. The shipped files this release touches are `.claude/scripts/run-tests.sh`,
   `.claude/adapters/opencode/vault.js`, `AGENTS.md`, `README.md`, `docs/reference.md`,
   `docs/harnesses/README.md` and all eleven guides under `docs/harnesses/`, plus `VERSION`, this
   file and `.claude/template-manifest`.

---

## 1.7.7 — 2026-11-26

`docs/reference.md` § 4.3, the scheduled runners, gets places to land. No script, hook, rule or
control changes, and no fact in `docs/reference.md` changes: taking out the added headings and
putting the moved text back gives 1.7.6's file byte for byte.

### Changed

- **§ 4.3 has headings.** Its first 1,100 lines held no heading and no table, most of them one
  bulleted list, so a link into it could land only on the section top, and `docs/concepts.md`
  named the paragraph it meant in italics after four of its links. The mechanisms a runner adds around the agent are
  now headings under *Around the agent call*: Run lock, Watchdog, Write fence, Containment with its
  Known limits, Script integrity, Artifact assertion, Git preflight and files already being edited,
  The long tier is create-only, and Runner commit. How the agent is started, the two details of
  claude mode, and the history each agent reads with which vault and repository a runner uses have
  headings too. The order and the words are unchanged.
- **What sat under § 4.3.1 without being about the retention runner has its own heading.** The
  dream and promotion runners' exit table, the environment variables of all three runners, and
  `lib/runner-common.sh` with the three Windows traps followed the retention runner's exit table
  under the `4.3.1 vault-retention.sh` heading, so `docs/setup.md`'s pointer to "the full table"
  left a reader in the retention runner's section. The `4.3.1` heading and its anchor are unchanged.
- **Three long table cells keep their first sentence.** Exits `1` and `71` of the retention runner
  and the `TMPDIR` row each keep the sentence that defines them and link to a note directly under
  their table that holds the rest, in order and word for word. Exits `1`, `78` and `79` of the dream
  and promotion runners stay whole, because `AGENTS.md`, `docs/setup.md`, the runners' own comments
  and `docs/reference.md` itself point at what those cells say. The long cells of § 10 and § 10.1
  are not touched.
- **Links into § 4.3 land on what they mean.** Five in `docs/concepts.md`; in `docs/setup.md` the
  exit-table pointers, the tripwire background and the § 4.3.1 recovery link, three of which named
  the file with no anchor at all; one in `docs/customizing.md`; and two in
  `docs/harnesses/claude-code.md`, one of them in place of a "Write fence item" that is now a
  heading.
- **Two notes in `docs/updating.md`, from carrying this release into a vault with an edit in
  § 4.3.** The merge recipe now says what to do when a release re-indents a passage: an edit
  anywhere in it gives one conflict holding the whole passage twice, 2,062 lines here, so start
  from the new copy and make your edits again. And *When you have finished copying* says that a
  file the template began shipping after your recorded version, once taken, is listed as already
  yours on every later `--check` and never offered again, so `--check` cannot tell you when a
  later release changed it and you judge it against the release you took it from; and why that is
  no reason to run `--adopt`.

### Adopting this

1. **Nothing a pass, a hook or the commit gate does changes.** Take the documents if you have not
   edited them, as `--check` lists them.
2. **No anchor was removed.** `#43-scheduled-runners` and
   `#431-vault-retentionsh--the-retention-mover` still name their sections. The anchors added in
   `docs/reference.md` are `#how-the-agent-is-started`, `#two-details-of-claude-mode`,
   `#around-the-agent-call`, `#run-lock`, `#watchdog`, `#write-fence`, `#containment`,
   `#known-limits`, `#script-integrity`, `#artifact-assertion`,
   `#git-preflight-and-files-already-being-edited`, `#the-long-tier-is-create-only`,
   `#runner-commit`,
   `#the-history-each-agent-reads-and-which-vault-and-repository-a-runner-uses`,
   `#exit-codes-of-the-dream-and-promotion-runners`, `#environment-variables`,
   `#librunner-commonsh-and-three-windows-traps`, `#retention-exit-1-continued`,
   `#retention-exit-71-continued` and `#tmpdir-continued`.
3. **If you edited § 4.3 of your copy of `docs/reference.md`, expect a conflict where this release
   moved lines.** Every line of the nine bullets from *Run lock* to *Runner commit* lost two spaces
   of indentation, so `git merge-file` gives a single conflict over all of them: one changed line
   in the *Watchdog* paragraph gave one of 2,062 lines, about 1,000 from each side (measured). Take
   the new copy and make your edits again, as the merge recipe in `docs/updating.md` § 3 now says.
   An edit to a split row gave a small conflict on that row (two edits to the retention runner's
   `71` row, one in the part kept and one in the part moved, measured). An edit to § 4.3's opening
   paragraph, the `claude` bullet, the paragraph after the nine bullets, § 4.3.1's prose or the
   exit `79` row merged with no conflict (each measured once).
4. The shipped files this release touches are `docs/reference.md`, `docs/concepts.md`,
   `docs/setup.md`, `docs/customizing.md`, `docs/harnesses/claude-code.md` and `docs/updating.md`,
   plus `VERSION`, this file and `.claude/template-manifest`.

---

## 1.7.6 — 2026-11-22

The documentation half of the work planned after 1.7.2's review, split from 1.7.5 so that it could
describe the exit codes 1.7.5 settled. No script, hook, rule or control changes.

### Changed

- **Troubleshooting in `docs/setup.md` is sorted by exit code.** It was one table of 75 rows in no
  order a reader could search. It is now a ten-row *First failures* table, for a first install and a
  first scheduled run, then *By exit code*, with a leading `Exit` column holding the first code each
  symptom names and the rows with no code last. 25 refusals that only an unusual setup reaches
  (a link where the runner keeps its folder for the pass, a path `cygpath` cannot convert, a shared
  `TMPDIR`, a vault path the settings file cannot name) moved, unchanged but for two links back, to a new
  `docs/reference.md` § 10.1. The move itself changed no row's text: at that commit the 75 rows before
  equal the 75 after with the `Exit` cell removed. Four rows were added after it and four edited
  (the partial-update and 79 rows below, and two moved rows that now link back to `setup.md`), so
  the tables now hold 79. Seventeen references between rows that said "the row above" or
  "see that row below" now name the row they mean, since sorting moved them.
- **Rows for the codes 1.7.5 settled.** 126 (the binary or the wrapper cannot start; an agent's own
  126 is 79), 127 (which had no row, though it is the usual first failure under cron), the refusal
  of a `sha256sum`, `shasum` or `cksum` found in the vault, and the refusal when the files the
  instruction files import cannot be listed. The partial-update row names 1.7.5's library check,
  and the 79 row the 126 cases.
- **A first manual run per OS in `docs/setup.md` § 8.** Linux, macOS and Windows each give the
  command, the log file, and the line that means it worked: the log's last line starts with `OK:`.
  The lines were seen running all three runners in a scratch vault on Linux, under Git Bash and
  through the `.cmd` wrappers; `launchctl kickstart` and `schtasks /run` were not run, and the text
  says so.
- **A merge recipe in `docs/updating.md` § 3** for a file that moved upstream and changed here:
  find the base (the release the file was last taken from, which is the recorded version only for a
  vault that never took an update), `git merge-file` on a copy, check, record the base. It says why
  a merged file keeps being listed, and that this is no reason to run `--adopt`.
- **A glossary in `docs/concepts.md` § 10**: fence, steering surface, containment, tripwire, run lock,
  in-flight marker, state directory, owned, seed and excluded. The first use of each in `README.md`
  and `docs/setup.md` links to it.

### Adopting this

1. **Nothing a pass, a hook or the commit gate does changes.** Take the documents if you have not
   edited them, as `--check` lists them.
2. **If you link to a Troubleshooting row, or edited that table, check where the row is now.** The
   25 rows listed in `docs/reference.md` § 10.1 left `docs/setup.md`; the others are in one of its
   two new tables. `#troubleshooting` still names the section.
3. The shipped files this release touches are `README.md`, `docs/concepts.md`, `docs/reference.md`,
   `docs/setup.md` and `docs/updating.md`, plus `VERSION`, this file and
   `.claude/template-manifest`.

---

## 1.7.5 — 2026-11-21

The runner and lint half of the work planned after 1.7.2's review: two gaps in what the fence
trusts, the dream and promotion runners' handlers moved into their library, a stop that never
ended on Windows, and the lint reading paths the way the checker does. The documentation half
(first-run checks per system, troubleshooting by exit code, a merge recipe, a glossary) follows in
1.7.6.

### Changed

- **A file the vault's instruction files import is a steering file.** `CLAUDE.md` imports
  `ARCH-INDEX`, and what it imports loads into every session as instructions, but until now a
  pass that rewrote it was only reported, and the change was left. The dream and promotion runners
  now list, before each pass, every file the root `CLAUDE.md`, `AGENTS.md` or `CLAUDE.local.md`,
  or `.claude/CLAUDE.md`, imports with `@path`, followed to the end, and a change to one is put
  back and sets the tripwire, as for `CLAUDE.md` itself. `docs/reference.md` (§4.3, Containment)
  gives the rules the list follows.
- **The runners refuse a hash tool `PATH` finds in the vault.** None of the three runners sets
  `PATH`, so a vault folder on it let a pass replace the `sha256sum`, `shasum` or `cksum` that
  records the vault before and after it. Each runner now finds the three once, before anything
  else, refuses (exit 1) when one is in the vault or a link leads there, or when there is no
  `cksum`, and runs those for the rest of the run, so a tool planted on `PATH` during the pass is
  never run. A relative or empty `PATH` entry is the vault root while a runner runs.
- **An agent's own exit 126 leaves as 79.** 126 is now reserved as 127 is: a wrapper whose `#!` interpreter is missing or not executable keeps the shell's 126, and an agent that leaves with 126 itself leaves as 79 with an `AGENT-STATUS:` line. Until now every 126 passed through, so the two read alike.
- **The dream and promotion runners' exit and signal handlers are in `lib/runner-common.sh`.**
  They were two identical copies. A runner whose library lacks them refuses (exit 1) before any
  lock or state, with an `ERROR:` line saying the two come from different releases. The retention
  runner keeps its own, which do different work.
- **vault-check's warnings become violations in 1.8.0.** `AGENTS.md`, `README.md`,
  `docs/customizing.md`, `docs/reference.md` and vault-check's own summary line said "a later
  release"; they now name it.

### Fixed

- **A wrapper that runs itself again by exec is stopped on Windows.** Under Git Bash exec keeps a
  process's pid and moves it to a new Windows process, and the stop knew a process only by its
  Windows id, so it took the successor for a reused id, left it running, reported nothing alive,
  and the runner waited for it for ever (found in 1.7.3 with a `#!/usr/bin/env FOO=1 cmd` wrapper,
  which `env` runs again and again). A listed process now also counts while its parent is the
  listed one.
- **The lint reads a backslash as the checker does.** Outside Windows a backslash is part of a
  name, so a note named `a\b.md` is linted as itself; it was logged `DEGRADED` and not linted.
- **The lint reads a path through a folder spelled with a trailing dot on Windows.** Win32 opens
  `<vault>./.claude/rules/r.md` as `.claude/rules/r.md`, which Git Bash's test does not find by
  that name, so the lint logged `DEGRADED` and scanned nothing, a steering file included. It now
  reads the file Win32 opens, and its log line names both.
- **`tmpl-rename-table` says git cannot answer** in a template tree with no repository of its own,
  instead of reporting every row stale; and `c18-release-gate` no longer packs a whole vault that
  still holds a stale `.github/release-check.sh` (about a minute on Linux).

### Tests

New controls for each change above, and for gaps 1.7.2's review left: `same_as_snap` with no
SHA-256 tool, a failed write to `record_leftovers`' lists, the D3 `tab-ok` note named outright, and
the retry control's link arm under an id of its own, required only where a link can be made.

### Adopting this

1. **Take `lib/runner-common.sh`, `dream-pass.sh`, `promotion-pass.sh` and `vault-retention.sh`
   together.** A 1.7.5 runner refuses an older library (exit 1, `ERROR: lib/runner-common.sh has
   no runner_on_exit`), and the retention runner refuses one without `fence_tools_pin`.
2. **Check that no vault folder is on the scheduler's `PATH`.** If one is, and it holds a
   `sha256sum`, `shasum` or `cksum`, or the scheduled command's `PATH` has an empty or `.` entry
   and the vault root holds one, every pass now exits 1 with the line naming it. Take the folder
   off `PATH` for the runners.
3. **A pass that edits a note your `CLAUDE.md` imports now sets the tripwire.** If you have asked a
   pass to keep such a note up to date, it will be put back each time; take the `@` import out of
   `CLAUDE.md`, or stop asking the pass to edit it.
4. **A script that reads a runner's 126 as the agent's own** now sees 79 for that case.
5. Read the new `WARNING` lines vault-check prints, if you have not: in 1.8.0 they become
   violations, exit 1.
6. The shipped files this release touches are `.claude/hooks/vault-lint.sh`,
   `.claude/scripts/{dream-pass.sh,promotion-pass.sh,vault-retention.sh,vault-check.sh,run-tests.sh}`,
   `.claude/scripts/lib/runner-common.sh`, `AGENTS.md`, `README.md`, `docs/customizing.md` and
   `docs/reference.md`, plus `VERSION`, this file and `.claude/template-manifest`.

---

## 1.7.4 — 2026-11-20

A one-fix patch for a control 1.7.3 added, found by carrying 1.7.3 into a vault.

### Fixed

- **`c18-release-gate` passes in a vault that has no `.github/release-check.sh`.** With
  `VAULT_TEMPLATE_MAINTAINER=1` its nested run of the update section skips the release controls
  because that file is not there, and the control did not count that skip as an answer, so the
  suite failed on Linux in every such vault: the case 1.7.3's `docs/updating.md` says is fine. It now
  counts it, as the control beside it already does for a vault without the shipped manifest, and a
  new arm runs that case: the update section in a copy of the tree without the file.

### Adopting this

1. **Take `.claude/scripts/run-tests.sh`.** Nothing else changes, and nothing a pass or the commit
   gate does changes.
2. The shipped files this release touches are `.claude/scripts/run-tests.sh`, plus `VERSION`, this
   file and `.claude/template-manifest`.

---

## 1.7.3 — 2026-11-20

A patch release from an adopter's update report: a vault taken from 1.4.2 to 1.7.0 in one sitting.
The update worked, but it cost far more than it should have, and one control failed on the
adopter's machine for a reason that turned out to be the runners'.

### Fixed

- **A wrapper that cannot start is no longer blamed on the agent.** When the `claude` binary or the
  `VAULT_AGENT_CMD` wrapper has a `#!` line naming an interpreter that is not there, bash 5.2 gives
  127 (`cannot execute: required file not found`), and a `#!/usr/bin/env <command>` line whose
  command is not on `PATH` gives 127 from `env` on every platform. The dream and promotion runners
  took that 127 for the agent's own and left with 79 and an `AGENT-STATUS:` line. They now leave
  with 127, not found, and log no such line. The runner reads the `#!` line before the agent starts
  and recognises two shapes only, so a 127 it cannot explain is still the agent's. `docs/reference.md`
  lists what it does not cover. Whether the wrapper is there at all is judged before the agent starts
  too, where it was judged after the pass, so a wrapper that deletes itself and leaves with 127 is
  no longer reported as never found.
- **The controls for that case did not run in the shape a runner has.** They passed the wrapper to
  `run_agent` as a prefix assignment, so it was unset again when the status was judged, and every
  127 read as not found. They now set it as a runner does, and new cases hold the env shape, the
  bash 5.2 shape (by standing in for it on every platform), and a wrapper's own
  127, which still leaves as 79.
- **The release controls skip in a vault even when `.github/release-check.sh` is there.** The file
  is the template project's and is never offered to a vault, so a vault can hold the copy of
  whatever release it was generated from. The controls ran whenever the file existed, so they
  checked that stale copy and failed in a vault that was working. They now follow
  `VAULT_TEMPLATE_MAINTAINER=1`, as the other template-only controls have since 1.7.1.

### Changed

- **`vault-update.sh --status` and `vault-check.sh`'s template-version line point at
  `docs/updating.md`** for where to fetch a newer release. Neither prints or records an address, on
  purpose: one in a file these tools read would be a place an agent fetches code from.
- **The commit gate's exit-1 sentence says that a note you have not staged, or one git does not
  track, refuses the commit too.** The gate always read the working tree, and still does; it now
  says so where the refusal is read. The troubleshooting row in `docs/setup.md` names the commonest
  cause, notes written by a harness that runs no lint after a write.
- **`docs/updating.md`** says where to find the template's address, how to catch up across several
  releases in one comparison, which section of the control suite to run first after an update and
  how to run the whole suite so that it is not cut short, and that the files the template keeps
  for itself make no difference to a vault.

### Adopting this

1. **Take `.claude/scripts/lib/runner-common.sh`, `.claude/scripts/dream-pass.sh`,
   `.claude/scripts/promotion-pass.sh`, `.claude/scripts/vault-update.sh`,
   `.claude/scripts/vault-check.sh`, `.claude/githooks/pre-commit` and
   `.claude/scripts/run-tests.sh`.** The two runners changed only in their header comments, and no
   runner needs the newer library, nor the library a newer runner.
2. **What can newly change a run:** a dream or promotion pass whose agent cannot start for the reason
   above leaves with 127 where it left with 79. A scheduler or script that treated 79 as "the agent
   failed" and 127 as "not installed" now gets the second, which is what happened. The other way
   round, a wrapper that deletes itself and then leaves with 127 now leaves as 79 where it left
   with 127.
3. **If you run passes through a wrapper**, check its first line: an interpreter given by absolute
   path, or `#!/usr/bin/env <command>`, is what the runner can read. A `#!` line ending in a carriage
   return starts on Git Bash and fails on Linux and macOS, so save wrappers with LF line endings.
4. The shipped files this release touches are the seven above, `AGENTS.md`, `docs/reference.md`,
   `docs/setup.md` and `docs/updating.md`, plus `VERSION`, this file and
   `.claude/template-manifest`. `.github/workflows/required-controls.txt` changed as well; a vault is
   never offered it.

---

## 1.7.2 — 2026-11-20

A patch release that finishes the checker gaps the 1.6.0 review deferred, and makes the list of
files a tier rename has to reach one complete table. Item 2 of the Adopting note lists what can
newly stop or change a run.

### Fixed

- **`vault-check.sh` reads a note named `*.MD` or `*.Md`**, as the lint already did. A note whose
  name ended in `.MD` was passed over and the scan said 0 violations; a link named so is now judged
  as a note's link.
- **A note the full scan lists but cannot read exits 2, not 1.** It was reported as a C1, as if
  the note had no fence. It is now named on stderr as not readable, a line after the count says
  `N note(s) could not be read`, and the run exits 2 unless a note violates an invariant, as named
  mode does for the same note. A note that is no longer a plain file when the scan opens it, a
  FIFO put there say, counts the same rather than blocking the scan, with bash in POSIX mode
  (`POSIXLY_CORRECT` set) too. `vault-lint.sh` no longer stops with exit 1 in POSIX mode when a
  note it read becomes unreadable before its last check.
- **A backslash in a path named to `vault-check.sh` is a folder separator only on Windows.**
  Elsewhere a note named `a\b.md` was reported as `a/b.md`, a path that is not there, and a link's
  absolute target holding a backslash was read the same way. Windows here includes every MSYS2
  shell, UCRT64 and CLANG64 among them, and is told by bash's own machine type, never by an
  `OSTYPE` set in the environment.
- **The lint judges a relative path by where it names a file.** `x.md` given from inside
  `31-standards/` was taken for a file at the vault root, in no tier, and its missing tier passed
  without a word.
- **A long-tier note rewritten to the same size and `cksum` during a pass is named** among the
  long-tier notes the log says changed, and a file rewritten so after a pass is not recorded as
  the runner's own leftover for the next run to adopt. Both checks compared the CRC alone; they
  now read the SHA-256 line too. A leftover whose checksum or SHA-256 cannot be taken after the
  pass, or whose SHA-256 the snapshot itself could not take, is not recorded either, and the log
  says it could not be read rather than that it changed; when the list of leftovers cannot be
  written to be filtered, none is recorded.
- **A folder named `.git-common` in a vault that is no linked worktree has SHA-256 fence lines**,
  as any other folder does. The name stands for git's shared folder in a worktree vault, and
  elsewhere its files were held by their CRC alone.

### Changed

- **`vault-check.sh` walks the tiers once**, for the notes and the links together. It walked them
  twice, which read a large vault twice and could disagree about a note made between the walks.
- **`vault-check.sh` warns about `tier:long`**, a key with its value straight after the colon,
  which these checks read as the key and a YAML reader takes for a line of text or, among other
  keys, rejects the whole frontmatter for. A `WARNING:` line,
  as for the other key spellings; the count and the exit code do not change.
- **One complete tier-rename table.** The list of files a tier rename has to reach was kept in five
  documents that disagreed, and every copy missed some. The table in `docs/customizing.md`
  section 2 is now the one list, the others link to it, and a template-only control holds it to
  every tracked file that names a tier folder.
- **`run-tests.sh` derives the names the Pi and omp adapters must share**, every function and
  const both declare, rather than reading two hand-kept lists, which had left three shared ones
  uncompared. The three meant to differ are named with their reasons.

### Adopting this

1. **Take `.claude/scripts/vault-check.sh`, `.claude/hooks/vault-lint.sh`,
   `.claude/scripts/lib/runner-common.sh` and `.claude/scripts/run-tests.sh`.** Each stands on its
   own: no runner needs a newer library for this release, and no library a newer runner.
2. **What can newly stop or change a run:**
   - A note named `*.MD` in a content tier is now checked, and can fail `vault-check.sh` (exit 1)
     where it passed unread, which reaches the opt-in commit gate.
   - A note in a content tier that this account cannot read now makes `vault-check.sh` exit 2
     rather than 1. Give it back its read rights, or move it out of the tier.
   - `tier:long` and its like print a `WARNING:` line; nothing else changes.
   - The lint now warns about a note given as a relative path from inside a tier folder, which it
     passed.
3. **If you renamed a tier folder**, read the table in
   [`docs/customizing.md` §2](docs/customizing.md#2-renaming-or-adding-a-tier-folder) once more:
   it names files the old lists missed, `.agents/skills/`, `.claude/manifest-rules`,
   `vault-retention.sh` and `vault-update.sh` among them.
4. **If you kept the template's `.github/workflows/ci.yml`**, which no vault is ever offered, its
   required control ids moved to `.github/workflows/required-controls.txt`, read through
   `required-controls.awk`, and its file checks through `tracked.sh`, all beside it, and its
   repository guards compare the template repository's id. Nothing changes for a vault.
5. The shipped files this release touches are `.claude/scripts/vault-check.sh`,
   `.claude/hooks/vault-lint.sh`, `.claude/scripts/lib/runner-common.sh`,
   `.claude/scripts/run-tests.sh`, `AGENTS.md`, `README.md`, `docs/concepts.md`,
   `docs/customizing.md`, `docs/reference.md` and `docs/setup.md`, plus `VERSION`, this file and
   `.claude/template-manifest`. `.github/workflows/` and `CONTRIBUTING.md` changed as well; a vault
   is offered neither.

---

## 1.7.1 — 2026-11-15

A patch release for the reproduced minors of the 1.6.0 review, led by a race in the retention
runner that could silently revert somebody else's commit. Item 2 of the Adopting note lists what
can newly stop or change a run.

### Fixed

- **The retention commit can no longer revert a commit that lands while it runs.** It read HEAD
  into an index, built its tree, and let `git commit` take the parent from HEAD again a moment
  later, so a commit from a sync client or a pull that landed in between was undone by the
  archiving commit and the run still said OK. HEAD is now read once, the tree is built from it,
  `git commit-tree` makes the commit with that HEAD as its parent, and `git update-ref` moves HEAD
  only if HEAD is still that commit. A lost swap starts again from the HEAD that won, up to three
  tries, while that HEAD descends from where the run started and changed none of the files it
  moves; then the moves are put back (exit 4). A HEAD that changed one of them, or that no longer
  descends from where the run started, such as an amend, is left alone with a recovery record
  (71), because a commit on top would delete that change or build on a history nobody judged.
  Moves another tool already committed get no empty commit of the runner's. A merge, rebase,
  cherry-pick, revert or bisect started mid-run, or a branch switch, stops the commit: before,
  `git commit` read `MERGE_HEAD` and concluded the owner's merge with the archiving commit
  (measured). A branch switched in the instant of the swap itself is caught afterwards: the
  commit is left alone with 71 and the branch it landed on named, never reported OK. Whether the
  commit landed is asked of the branch the run started on, across its history since the start,
  so a switch made just after the commit landed, or a commit somebody made on top of it, is OK
  with a `NOTE:`, not a 71, an exit 4 or a commit credited to another tool; and a commit left on
  some other branch by a switch there and back is found and left alone with 71, never reported as
  not made.
- **A put-back over a HEAD that moved without touching this run's files now happens** (exit 3 or
  4), on all three paths that reach it, where it left a record and 71 for a vault one put-back
  from clean.
- **The retention log says why a commit was not made**, with the first lines git gave, such as a
  missing identity or a signature gpg could not make. It said only that nothing was committed.
- **`vault-retention.sh --dry-run` leaves a recovery record it would clear**, and says a real run
  would clear it. It deleted the record and then printed that nothing was written.
- **A file rewritten to the same size and `cksum` is seen by the fence.** `cksum` is a CRC that
  four chosen bytes can match, and a forged `CLAUDE.md` passed unseen (measured), as did a forged
  note that `CLAUDE.md` imports. Every file the fence covers now also has a SHA-256 fence line,
  where `sha256sum` or `shasum` is installed; a file the batched tool run does not answer for is
  digested on its own, so a tool that prints names another way cannot turn the line off; and an
  answer that is not a SHA-256, or no answer for a file that can be read, reads as changed rather
  than as the same word every time.
- **A worktree's own `.claude/logs/` is fenced like the vault's**: what its session's hooks and
  runners write stays out, and a planted file, a `CLAUDE.md` say, is a steering change. Every file
  there was left out.
- **A folder whose name starts with a dash no longer stops every pass.** The backup handed tar a
  list where `-x/.gitignore` read as an option, and the pass refused with "could not back up the
  steering surfaces".
- **`vault-check.sh` exits 2 when `find` cannot read a content-tier folder in full**, and says so
  after the count line. `find`'s status was thrown away and such a scan exited 0. A walk that
  fails is repeated once, counting notes and links, so a file that vanished while it was read does
  not count as a folder that could not be, and a folder that could not be read the first time and
  can the second still does.
- **`read-guard.sh` and the OpenCode plugin block `.env ` (a trailing space), `secrets./x`,
  `.env::$DATA`, the drive-relative `C:.env` and the short names `ENV~1` and `EN1A2B~1`**, which
  Windows opens as `.env` and `secrets/x`. Each path part now loses an NTFS stream suffix and
  trailing dots and spaces before it is compared, as the Pi and omp guards do. `read-guard.sh`
  refuses the read, logged `DEGRADED:`, when `tr` or `awk` fails on the path, where it let it
  through.
- **`postcompact-wrap-up.sh`**: a line break in `trigger` or `transcript_path` no longer adds lines,
  a heading among them, to the stub; a session id over 100 characters is capped with a checksum, so
  a stub is written where the name was too long to create; a stub that cannot be written is logged.
- **The omp extension lints the note omp wrote** for a path written `@x`, `:x` or `[x#TAG]`, where
  it linted the spelling as written, which names no file.
- **`vault-update.sh`**: `--generate` and `--verify-manifest` in a tree git cannot list, or that
  tracks nothing, exit 2 (`NO-TRACKED`) and write nothing, where `--generate` cut the manifest down
  to its header with exit 0; a rule line that starts with a tab or a space is refused
  (`RULE-CLASS`) rather than used past every check, while an indented comment is still skipped; a malformed manifest in the copy named by `--from` exits 2 and says
  whose it is, where it gave 1, the code for a problem with this vault; a relative `--from` is
  written out in full, so the copy plan works when pasted at the vault root, and a quote in the
  folder it was typed in is refused; and `--adopt` no longer says that files you had changed will
  read as untouched, which never happened: they keep showing as changed.

### Changed

- **`run-tests.sh` runs its template-only controls only with `VAULT_TEMPLATE_MAINTAINER=1`**, which
  the template's CI sets for its own repository. It decided from three files every vault also has,
  so in an owner's vault those controls ran and failed. It now prints which it took, and unsets
  the variable before running anything else.

### Adopting this

1. **Take `.claude/scripts/vault-retention.sh` and `.claude/scripts/lib/runner-common.sh`
   together**, with `.claude/scripts/run-tests.sh`. The library carries the operation list the
   retention commit checks and the stronger fence. A 1.7.1 retention runner with a 1.7.0 library
   still checks the same list, from a copy of its own.
2. **What can newly stop or change a run:**
   - The retention runner's commit is still signed when `commit.gpgsign` is true, now by passing
     `-S` to `git commit-tree`, which does not read that setting itself. With no working key the
     run exits 4 as before, now with git's reason in the log. It runs no commit hook, as before.
   - `vault-check.sh` exits 2 for a content-tier folder it cannot read, which reaches the opt-in
     commit gate. Give the folder back its read rights, or move it out of the tier.
   - `read-guard.sh` and the OpenCode plugin refuse the spellings above. A file you meant to read
     whose name only ends in a space or a dot is refused if it then reads as `.env` or `secrets`,
     and so, on macOS or Linux, is a path with a part such as `Secrets: plan.md`, cut at its colon.
   - The retention runner leaves a commit alone with 71 when HEAD was amended or otherwise
     rewritten mid-run, or when its own commit landed on a branch switched at that moment.
   - A pass that meets a change in a worktree's `.claude/logs/` other than a log, a tripwire or
     the other left-out names now contains it and sets the tripwire.
   - `vault-update.sh` gives 2 rather than 1 for a malformed template copy, and refuses a
     `--from` whose full path holds a quote (exit 64).
3. **If you run `run-tests.sh` in the template project**, set `VAULT_TEMPLATE_MAINTAINER=1` first,
   or the template-only controls skip by name. In a vault, leave it unset.
4. **Expect each scheduled pass's snapshots to take a little longer on Windows**, for the SHA-256
   lines: about 3 seconds plus about 2 seconds per thousand files, each (measured 2026-11-15: from
   1.9 s to 5.5 s per snapshot of a 2,000-note vault). A pass takes two.
5. **If you kept the template's `.github/workflows/ci.yml`**, which no vault is ever offered, its
   suite steps export `VAULT_TEMPLATE_MAINTAINER=1` in the template's repository only, and its
   required lists gain this release's control ids. Nothing changes for a vault.
6. The shipped files this release touches are `.claude/scripts/vault-retention.sh`,
   `.claude/scripts/lib/runner-common.sh`, `.claude/scripts/vault-check.sh`,
   `.claude/scripts/vault-update.sh`, `.claude/scripts/run-tests.sh`,
   `.claude/hooks/read-guard.sh`, `.claude/hooks/postcompact-wrap-up.sh`,
   `.claude/adapters/opencode/vault.js`, `.claude/adapters/omp/vault.js`, `docs/reference.md`,
   `docs/updating.md` and `AGENTS.md`, plus `VERSION`, this file and `.claude/template-manifest`.
   `.github/workflows/ci.yml` and `CONTRIBUTING.md` changed as well; a vault is offered neither.

---

## 1.7.0 — 2026-11-14

A minor release for checks that reported clean over files they did not read. It closes the gaps a
review of 1.6.0 found and reproduced in `vault-check.sh`, the lint hook and the runners' containment,
adds advisory checks of what a note's keys say, and gives an agent's colliding exit status a code of
its own. Two changes can newly stop a vault that 1.6.1 passed; item 2 of the Adopting note says which.

### Added

- **Advisory `WARNING` lines from `vault-check.sh`.** After the count line, in both modes, it now
  names a note whose `tier` is not `short`, `medium` or `long` (an empty value included) or is not
  the tier of its folder, whose `type` is outside the six allowed values, that sits in a long-tier
  folder with no `[[wikilink]]`, or whose `tier`, `type`, `created` or `last_verified` key is also
  written as `"key":`, `'key':` or `key :`, or appears more than once. A future `last_verified`
  written any of those ways passed C5. The lines change neither the count line nor the exit code
  in this release, and a vault with nothing to warn about prints none.
- **Exit 79 (AGENT-STATUS) for the dream and promotion runners.** An agent or `VAULT_AGENT_CMD`
  wrapper that itself leaves with one of the runners' own codes (2, 3, 4, 5, 64, 70, 75, 78, 124,
  125, 127, 129, 130, 143) made the runner leave with that code, so a wrapper's 78 read as a
  tripwire nobody set and its 75 as a lock nobody held. The runner now leaves with 79 and logs an
  `AGENT-STATUS:` line after the agent's own `exited with code` line, and does the same for an
  agent that itself leaves with 79. 1 is not remapped: it is what `claude -p` and most wrappers
  leave with for any failure. A wrapper that was gone when the watchdog came to start it stays 127;
  one that is there but cannot start, its `#!` interpreter missing, gets bash's 126, which no runner
  uses, and passes through as 126.
- **`RUN_TESTS_ONLY=<section>`** runs one section of `run-tests.sh`, for work on that section. A
  full run is unchanged and is still what CI and a release need.

### Fixed

- **`vault-check.sh` reads every note it reports on.** Its full scan ran `find` on absolute paths
  without following links. A vault inside any folder named `templates` scanned nothing (exit 2, so
  the commit gate refused every commit), a long-tier note named `compaction-*.md` was pruned as if
  it were a compaction stub, and a tier folder or note that is a link was skipped while the report
  said 0 violations. The scan now matches its prunes on the path from the vault root, prunes the
  stubs directly in `20-projects/_logs/` only, and checks every link in a tier that could be a note
  or a folder of notes: one whose real target the scan reads where it is, a folder or `.md` note
  under a content-tier folder, is fine, and one that dangles or points anywhere else (outside the
  tiers, into a templates folder, to a stub, to a file that is no note) is named on stderr,
  counted on stdout after the count line, and makes the run exit 2. A note named after `--` that
  lies in a tier, by identity rather than spelling, is held to the same rule when a link is on the
  way to it, so both modes agree about it; named plainly, a note is checked whatever its name or
  folder, as before. A tier's `templates` folder that is itself a link, to templates shared from
  elsewhere, is pruned as a real one is rather than refused. An exported `CDPATH` can no longer move
  the scan. A note's own text in the report, a value or a file or link name, prints each control
  byte as `?`, so an escape sequence in an untrusted capture cannot repaint the lines around the
  count line. C4 and C5 read a date with
  an inline comment after it, the shape `docs/customizing.md` shows, as the date; before, they
  reported it as malformed.
- **The lint scans steering files whatever the path's spelling.** It skipped any file under a
  folder named `templates` before deciding scope, and matched scope on the path as spelled, so
  `.claude/rules/templates/x.md`, `.claude//rules/x.md`, `.claude/./rules/x.md`, a trailing dot on a
  folder name, `..` parts such as `10-daily/templates/../x.md`, a trailing `/.` or `::$DATA` after
  the name, and every file of a vault whose own path holds `/templates/` were skipped with no
  warning and no log line, and so were `evil.md/x/..` and a folder named with its
  `::$INDEX_ALLOCATION` or `:$I30:$INDEX_ALLOCATION` stream, all of which Win32 opens. Scope is now decided on the
  vault-relative, normalised path, with `..` resolved as Win32 resolves it, and `templates/` is
  skipped inside a content tier only and never for a steering file, so a `CLAUDE.md` in a tier's
  templates folder is scanned too. A Windows 8.3 short name such as `CLAUDE~1` is still not
  recognised (`docs/reference.md` §3.1).
- **Containment covers reserved names directly in `.claude/worktrees/`.** A `CLAUDE.md`,
  `AGENTS.md` or `.mcp.json` a pass planted there was reported by the fence and left in place, to
  be read by a session started in any worktree below it. It is now restored, quarantined and named
  by the tripwire like any other steering file, and so is anything under a child named like a
  harness folder (`.claude`, `.git`), which is no worktree. A worktree's own
  `.runner-line-break-names` is no longer counted. A link there, a worktree or `.claude/worktrees`
  itself, was already contained, as every link a pass makes or changes is; the steering list now
  names it too, which changes no outcome a test could find.
- **The tripwire refusals point at the procedure.** `vault-check.sh`'s exit 78 and the pre-commit
  gate's now name `docs/setup.md`, section "A tripwire is set".

### Adopting this

1. **Take `.claude/scripts/vault-check.sh`, `.claude/githooks/pre-commit`, `.claude/hooks/vault-lint.sh`,
   `.claude/scripts/lib/runner-common.sh`, `.claude/scripts/dream-pass.sh`,
   `.claude/scripts/promotion-pass.sh`, `.claude/scripts/run-tests.sh` and `docs/reference.md`
   together.** The suite holds the runners' exit-code headers against `docs/reference.md`, and the
   runners need the library's `agent_status_exit`. A 1.7.0 runner with an older library leaves
   with the agent's code as before.
2. **Two changes can newly stop a vault 1.6.1 passed**, and both reach the opt-in commit gate:
   - A link in a content tier that dangles or points outside the content-tier folders, a tier
     folder linked to a synced folder outside the vault included, now makes `vault-check.sh` exit
     2 and names the link on stderr. So does a link to a template, a stub or a file that is no
     `.md` note, and on Windows a junction counts as a link. If you link a tier on purpose, point
     the link at a folder inside a content tier, or move the folder into the vault. Run
     `bash .claude/scripts/vault-check.sh` before committing, to see whether any link is named.
     The dream and promotion runners check each note they commit with `vault-check.sh -- <note>`,
     so a note they wrote through such a link is refused there too.
   - A note named `compaction-*.md` outside `20-projects/_logs/` is now read, so one with bad
     frontmatter makes it exit 1. Fix the note.
   Counts can rise for the same reasons, and for a vault inside a folder named `templates`, which
   is now scanned at all.
3. **Read the new `WARNING` lines once, and fix each note by hand.** They become violations in a
   later release. Do not bulk-edit frontmatter to quiet them (AGENTS.md §9). A caller that reads
   the count line's numbers or the exit code sees what it always saw. Two warnings mean the
   checker's tables need the edit, not your notes: a `type` you use on purpose belongs in the type
   list in `check_note()`, and a tier folder you renamed or added belongs in `folder_tier()`, or
   its notes draw no tier-of-folder or long-tier-wikilink warning (`docs/customizing.md` §2 and
   §3). A renamed `20-projects/_logs/` needs the three literals §2 names, too.
4. **A scheduler or wrapper that reads the runners' exit code meets 79** where it met a colliding
   code before, and for an agent that itself left with 79. The agent's own code is in the log's
   `exited with code` line. If your
   `VAULT_AGENT_CMD` wrapper passes on another program's status, it passes that program's codes on
   too; have it leave with 1 for its own failures.
5. **The lint now warns on steering files it skipped before**, such as one under
   `.claude/rules/templates/`. A warning there is a finding, not noise.
6. **`README.md` is a seed file.** Merge the frontmatter contract's two changed rows and the
   sentence above them by hand if you kept your own, and the sentence after C5 that says what
   the scan skips: a `templates/` folder inside a tier and the stubs directly in
   `20-projects/_logs/`, not every `templates/` folder and `compaction-*.md` anywhere.
7. **If you kept the template's `.github/workflows/ci.yml`**, which no vault is ever offered, its
   required lists gain `c3-links` and `c4-templates-dot` on Ubuntu, macOS and bash 3.2, and
   `c3-junction` and `c4-drive-spelling` on Windows. The 1.6.1 copy drops those lists outside
   the template's repository, so nothing changes for a vault.
8. The shipped files this release touches are `.claude/scripts/vault-check.sh`,
   `.claude/githooks/pre-commit`, `.claude/hooks/vault-lint.sh`,
   `.claude/scripts/lib/runner-common.sh`, `.claude/scripts/dream-pass.sh`,
   `.claude/scripts/promotion-pass.sh`, `.claude/scripts/run-tests.sh`, `docs/reference.md`,
   `docs/setup.md`, `docs/customizing.md`, `AGENTS.md` and `README.md`, plus `VERSION`, this file and
   `.claude/template-manifest`. `.github/workflows/ci.yml` changed as well; a vault is offered
   none of it.

---

## 1.6.1 — 2026-11-14

A patch release for what an owner meets first: the Quickstart's check, a tripwire, and the first
update check. It closes the gaps a review of 1.6.0 found and reproduced on that path.

### Added

- **`docs/setup.md`, "A tripwire is set"**, a numbered procedure for clearing a tripwire: where
  both copies are on each system, which one to trust, what to compare with the runner log, how to
  review each shape of tripwire, exactly what to delete, and how to confirm. Every exit-78 row in
  `docs/setup.md`, `docs/reference.md` and `docs/updating.md` links it, as do `AGENTS.md` §7 and
  the `resume` skill. Until now the only instruction was a table cell.

### Fixed

- **A hangup stops a pass as TERM does.** The dream and promotion runners trapped INT and TERM but
  not HUP, so a closed terminal or an ended SSH session ended the runner at once: exit 129, the
  agent still running, the run lock released and no tripwire. They now trap HUP, stop the agent's
  tree, set the tripwire before containment and exit 129, as the retention runner already did. A
  second signal that lands while the first one's handler runs, which a hangup makes routine, no
  longer starts the handler again from inside itself; the pass ends on the first signal's code.
- **`vault-update.sh --check` no longer calls a vault's own edits a disagreement.** At the same
  version it decided "two copies disagree" from every verdict, local edits included, so a vault
  with one changed file, checked against a pristine copy of its own release, was refused with
  `SAME-VERSION-DISAGREES`. It now compares the two manifests only.
- **The exit-code tables list 129, 130 and 143** for both runners, in the runners' headers and in
  `docs/reference.md`, which left out codes the runners have always returned. They also say that
  an agent's own status is passed through as it is, so an agent that leaves on one of the
  runner's codes is told apart only by the log's `exited with code` line.
- **The Quickstart's verify step is `vault-check.sh` alone**, with the control suite as an
  optional step that says how long it takes: about 10 minutes on Linux, 12 to 17 on macOS and about
  an hour on Windows, measured on GitHub's runners. The suite's banner and `docs/setup.md` said
  "about a minute", which sent Windows owners to kill a healthy run as hung.
- **The Quickstart says to decide public or private before "Use this template"**, where GitHub
  asks, rather than leaving it to `docs/setup.md` §2 after the first push.
- **The update clone command names a release tag** in `README.md` and at the top of this file, as
  `docs/updating.md` already did. The untagged clone is the likeliest way to meet
  `SAME-VERSION-DISAGREES` for real.
- **`docs/customizing.md` no longer says no pre-commit hook ships.** One does, opt-in.

### Adopting this

1. **Take `.claude/scripts/dream-pass.sh`, `.claude/scripts/promotion-pass.sh` and
   `.claude/scripts/run-tests.sh` together.** The suite holds the runners' exit-code headers
   against `docs/reference.md` and drives the new HUP handling, so take `docs/reference.md` with
   them. A scheduler or wrapper that met an untrapped HUP before now sees 129 with the tripwire
   set, and clears it as the new section says.
2. **Take `.claude/skills/resume/SKILL.md` and `.agents/skills/resume/SKILL.md` together**, so the
   two copies stay byte-identical.
3. **`README.md` is a seed file.** Merge the Quickstart's steps 1 and 5 and the tagged clone
   command by hand if you kept your own.
4. **If you kept the template's `.github/workflows/ci.yml`**, which no vault is ever offered, the
   template's copy now runs four of its checks only in the template's own repository: the
   documented counts, the recorded-control cross-check, the OpenCode opt-in check and the
   user-path scan. Each goes red in a vault that is working, on your first note, your first update,
   an enabled OpenCode plugin or a note naming your own folders. Both control-suite steps also
   drop their `RUN_TESTS_REQUIRED` lists outside the template's repository (the `TEMPLATE_REPO`
   lines), because those lists stay as you first got them while the suite moves with every update,
   and the credential scan prints only where a hit is. Copy those changes by hand, or delete the
   workflow if you do not want CI on your vault.
5. **If you kept the template's `.github/release-check.sh`**, which no vault is ever offered either,
   the suite you take in 1 checks it for the new `--tag` refusal, and the copy you have does not
   make it, so `tmpl-release-uncommitted` fails. Copy the 1.6.1 file by hand, or delete it: with it
   gone the suite skips the release controls by name, which is right for a vault, since a vault has
   no releases to cut.
6. The shipped files this release touches are `.claude/scripts/dream-pass.sh`,
   `.claude/scripts/promotion-pass.sh`, `.claude/scripts/vault-update.sh`,
   `.claude/scripts/run-tests.sh`, `.claude/skills/resume/SKILL.md`,
   `.agents/skills/resume/SKILL.md`, `docs/setup.md`, `docs/reference.md`, `docs/updating.md`,
   `docs/customizing.md`, `AGENTS.md` and `README.md`, plus `VERSION`, this file and
   `.claude/template-manifest`. `.github/release-check.sh` (`--tag` now refuses, as
   `UNCOMMITTED-RELEASE`, to tag a commit that does not hold the bump), `.github/workflows/ci.yml`
   (the changes in 4, and the new controls in the required lists) and `CONTRIBUTING.md` (the
   harness checklist names `README.md` and `docs/setup.md` §6a, and says which CI steps run only
   on pull requests here) changed as well; a vault is offered none of them.

## 1.6.0 — 2026-11-12

Oh My Pi (omp) becomes a supported harness, with an opt-in extension and a guide. The harness
guides gain a column that says, for each harness, whether its automatic memory can be pointed into
the vault.

### Added

- **`.claude/adapters/omp/vault.js`**, an extension for Oh My Pi, **off until you load it**
  (`omp -e .claude/adapters/omp/vault.js`, or a copy in `.omp/extensions/`). omp runs what it
  finds in `.omp/` with no trust gate at all, so the template ships nothing there, as
  `CONTRIBUTING.md` now requires for every harness without one. Once loaded, the extension:
  - refuses a file-tool call whose path names `.env`, `.env.*` or a `secrets` folder. It reads
    every path field of omp's file tools, each part of a path list (split at `;`, `,` or white
    space, or written as JSON), the file names in an edit's patch text in every edit mode, and grep
    and glob patterns. It also covers omp opening a file it was not asked for when a `read` names a
    missing path. `bash` and omp's `eval` tool are not covered;
  - lints every file a successful `write`, `edit` or applied `ast_edit` changed, and adds what the
    lint reports to the tool's result;
  - records each compaction as `manual` or `auto`.
  It shares the Pi extension's path, glob and script-running code, and the suite keeps the two
  copies identical. It was written against omp 18.18.9, commit `50da2d3`.
- **`docs/harnesses/omp.md`**, the guide, with setup, an onboarding prompt, harness checks, a
  scheduled-pass wrapper for a container, and its limits.
- **The runners' fence contains `mcp.json` at any depth**, beside `.mcp.json`. omp starts the
  MCP servers a project `mcp.json` names without asking, so a pass that wrote one would have
  started a server in the next omp session. The promotion agent's reserved names include it.
- **An "Auto memory into the vault" column** in `docs/harnesses/README.md`, with dated sources.
  Only Claude Code can point its Markdown memory into `90-auto-memory/`. omp can move one of its
  memory backends' database on its own. The others either cannot, keep no memory, or are
  unverified.

### Changed

- **`/preserve`** (both copies) tells the agent not to give a note a reserved harness file name,
  as the promotion agent already is.
- **`docs/harnesses/windsurf.md`** cites the current address of Windsurf's rules and memories page.
  The old one redirects to a page without them.
- **`AGENTS.md` §8, `README.md`, `docs/setup.md` and `docs/reference.md`** name Oh My Pi beside
  Pi. `docs/reference.md` describes the new controls.
- **`.claude/adapters/pi/vault.js`**: one comment inside the code it shares with the omp
  extension now names "the harness" rather than Pi. Its behaviour is unchanged.

### Adopting this

1. **Take `.claude/adapters/omp/vault.js`, `.claude/adapters/pi/vault.js`,
   `.claude/scripts/lib/runner-common.sh`, `.claude/agents/promotion-agent.md` and
   `.claude/scripts/run-tests.sh` together.** The suite checks that the two extensions share their
   code and that the promotion agent's reserved names match the fence, so taking one alone fails
   it. If you customised the promotion agent, merge its one new name by hand. If you do not use
   omp, taking the new extension still costs nothing, because nothing loads it until you do.
   A pass that writes an `mcp.json` anywhere, or a note of that name, is now contained and stops
   the passes until you clear the tripwire; rename any you keep.
2. **To use omp, read `docs/harnesses/omp.md` first.** omp runs, without asking, what it finds in
   `.omp/` and in the vault's `.claude/hooks/pre/`, `.claude/hooks/post/` and `.claude/tools/`.
   The guide says where to look before you start it.
3. **Take `.claude/skills/preserve/SKILL.md` and `.agents/skills/preserve/SKILL.md` together**, so
   the two copies stay byte-identical.
4. **`README.md` is a seed file.** Merge its two Oh My Pi lines by hand if you kept your own.
5. The shipped files this release touches are `.claude/adapters/omp/vault.js` (new),
   `.claude/adapters/pi/vault.js`, `.claude/scripts/lib/runner-common.sh`,
   `.claude/agents/promotion-agent.md`, `.claude/scripts/run-tests.sh`,
   `.claude/skills/preserve/SKILL.md`, `.agents/skills/preserve/SKILL.md`, `docs/harnesses/omp.md`
   (new), `docs/harnesses/README.md`, `docs/harnesses/windsurf.md`, `docs/reference.md`,
   `docs/setup.md`, `AGENTS.md` and `README.md`, plus `VERSION`, this file and
   `.claude/template-manifest`. `CONTRIBUTING.md` (the opt-in rule now names omp's extension and
   the wider OpenCode guard) and `.github/workflows/ci.yml` changed as well; a vault is offered
   neither. The CI changes are a wider `.opencode/` plugin and tool guard and the omp control in
   the required lists.

## 1.5.2 — 2026-11-12

A hardening release that closes the harness gaps 1.5.1 left recorded. The runners' fence now
contains OpenCode's `opencode.json` and `opencode.jsonc` at any depth, and Google Antigravity's
`_agents/` and `_agent/` folders. The lint scans the workflow, agent, rule and skill files
Antigravity reads. The promotion agent is told the names it must never give a note, so a wiki entry
about a harness should no longer stop every pass. If the agent uses one anyway, the pass is
contained as before.

### Security

- **A pass could plant an `opencode.jsonc` and leave it to run.** OpenCode reads `opencode.jsonc`
  beside `opencode.json` from the folder it starts in and from every folder above it, and either
  file can name plugins and MCP commands to run. This was checked in
  `packages/opencode/src/config/paths.ts` line 17 at the v1.19.5 tag, commit `810c0eb` of
  `github.com/anomalyco/opencode`, on 2026-11-11. The fence named only a root `opencode.json`. It
  now names both files at any depth and in any letter case, so such a write is quarantined, the
  pre-pass copy restored and the tripwire set. `docs/harnesses/README.md` and
  `docs/harnesses/opencode.md` no longer carry it as a gap for a later release.
- **`_agents/` and `_agent/` are now steering surfaces at any depth.** Google Antigravity
  recognises both as legacy spellings of `.agents/`, and reads rules, skills, workflows,
  `hooks.json` and `mcp_config.json` from them
  (<https://antigravity.google/docs/customization-discovery/>, read 2026-11-11). The template
  supports neither spelling. It fences them because Antigravity runs what they name. `.agent/` was
  already fenced.
- **The invisible-character scan covers what Antigravity reads.** That is the `workflows/` and
  `agents/` folders of `.agents/` and `.agent/`, and the `rules/`, `skills/`, `workflows/` and
  `agents/` folders of `_agents/` and `_agent/`. `docs/reference.md` §3.1 holds the full list.

### Changed

- **The promotion agent reserves the fence's names.** `.claude/agents/promotion-agent.md` lists
  every file name and folder name the fence contains at any depth. A pass that names a note
  `hermes.md`, for example, writes a harness instruction file rather than a note, and is
  contained. A new control fails when the two lists disagree. `steering_filter` marks the two lines
  it reads with `# reserved-names:` comments.
- **`docs/harnesses/README.md`** says that a harness folder the template does not ship, such as
  Pi's `.pi/`, is left out of the container mounts and handled by that harness's guide.
- **`docs/reference.md`** names the new steering surfaces and their sources, adds Antigravity's
  folders to the scan's list, and describes the new controls.

### Adopting this

1. **Take `.claude/scripts/lib/runner-common.sh`, `.claude/hooks/vault-lint.sh` and
   `.claude/agents/promotion-agent.md` together with `.claude/scripts/run-tests.sh`.** The
   reserved-names control in the suite reads the library and the agent definition, and fails when
   one of them comes from another release. No runner script changed since 1.5.1.
2. **A pass that writes an `opencode.json` or `opencode.jsonc` anywhere, or anything under an
   `_agents/` or `_agent/` folder, now has the file quarantined, the pre-pass copy restored and
   the tripwire set.** Outside a pass's own write areas it exited 2 before as well, but 1.5.1 left
   the file in the vault. Inside them it changes more. A promotion pass may write anything under
   `31-standards/` and `40-llm-wiki/wiki/`, so a `40-llm-wiki/wiki/opencode.json` or a
   `31-standards/_agents/` folder it created was accepted and committed under 1.5.1. It now exits
   2 and stops every later pass until you clear the tripwire. The promotion agent is now told not
   to use these names. Search your long tier for them, any letter case, and rename any you keep. Do
   the same for a folder named `_agents` or `_agent`, or a file named `opencode.json(c)`, that you
   keep anywhere else for your own purposes. The root `opencode.json` the template ships was
   already fenced. If you run scheduled passes under OpenCode and keep an `opencode.jsonc` in the
   vault, `docs/harnesses/opencode.md` now asks you to move its settings into `opencode.json`.
3. **If you customised the promotion agent's definition**, merge the new paragraph and its two
   `Reserved` bullets by hand, and keep the bullets matching the two marked lines in
   `runner-common.sh`.
4. The shipped files this release touches are `.claude/scripts/lib/runner-common.sh`,
   `.claude/hooks/vault-lint.sh`, `.claude/agents/promotion-agent.md`,
   `.claude/scripts/run-tests.sh`, `docs/reference.md`, `docs/harnesses/README.md` and
   `docs/harnesses/opencode.md`, plus `VERSION`, this file and `.claude/template-manifest`.
   `CONTRIBUTING.md` (a new *Adding a harness* section) and `.github/workflows/ci.yml` (a guard
   that nothing ships under `.omp/`) changed as well. A vault is not offered either.

## 1.5.1 — 2026-11-11

A hardening release for the scheduled runners and the lint, prompted by a report from a user of
Oh My Pi (omp), and a fix for onboarding a repository that is worked on through worktrees. The
runners' fence now contains a write to omp's `.omp/`, to the singular `.agent/` folder omp also
reads instructions from, and to Hermes Agent's `.hermes.md` or `HERMES.md`, at any depth. Until
now a pass that wrote one was reported and the file was left in the vault for the next session.
The lint's invisible-character scan now covers the files omp reads as instructions and
`HERMES.md`, and `/onboard-project` no longer writes a pointer that resolves only from the main
checkout.

### Security

- **A pass could plant an omp extension and leave it to run.** omp runs the hooks and extensions in
  the session folder's `.omp/` with no trust prompt, and reads skills, rules, prompts and system
  prompts from `.omp/` and from `.agent/` as well as `.agents/`. Neither folder was a steering
  surface, so a pass that wrote into one was reported as a stray write, exited 2 and left the file
  where the owner's next omp session in the vault would load it. Both are now steering surfaces at
  any depth and in any letter case, so such a write is quarantined, the pre-pass copy is restored
  and the tripwire is set, as for Pi's `.pi/` and OpenCode's `.opencode/`. This holds whichever
  harness runs the pass, claude mode included, because the dream agent can write files.
- **`.hermes.md` and `HERMES.md` are now steering surfaces at any depth.** Hermes Agent loads
  either as its project instructions, ahead of `AGENTS.md`. The lint already scanned `.hermes.md`
  but the fence did not name it, and `docs/harnesses/README.md` had recorded it as carried to a
  later release. `HERMES.md`, which Hermes's documentation names as the other spelling, was in
  neither, and the lint now scans it too.
- **The invisible-character scan covers what omp reads as instructions**, as read from omp's
  discovery code at commit `f2ee6ba` on 2026-11-11. That is `.omp/SYSTEM.md`,
  `.omp/SYSTEM_TEMPLATE.md`, `.omp/RULES.md` and the `.omp/` folders `skills/`, `rules/`,
  `prompts/`, `commands/`, `instructions/` and `tools/`; `.claude/SYSTEM.md`,
  `.claude/SYSTEM_TEMPLATE.md` and `.claude/commands/`; and the system files and the `rules/`,
  `prompts/` and `commands/` folders of `.agents/` and of `.agent/`, with `.agent/skills/`. Only
  `.md` files are scanned, as before. `docs/reference.md` §3.1 holds the full list.

### Changed

- **`/onboard-project` step 7** says that a committed pointer is resolved from every checkout of
  the repository, so a relative path that works in the main checkout points nowhere from a worktree
  elsewhere on disk or from one Claude Code makes at `.claude/worktrees/<name>/`. It now asks
  whether the repository is worked on through worktrees and, when it is and the vault is under the
  home folder, writes the pointer from the home folder, the whole path spelled out (`@~/…` in
  `CLAUDE.md`, `~/…` in `AGENTS.md`). Step 8 expands `~` and checks each relative path from a
  worktree as well. Step 9 reports a home-anchored pointer as a trade-off, which holds only on that
  machine, without leaving the onboarded checkbox unticked for it. Step 3 now says not to create
  an empty auto-memory folder for a harness whose memory cannot be moved into the vault, and that
  the folder must never be a link to any harness's memory folder, not only Claude Code's.
- **`docs/reference.md`** lists `.omp/`, `.agent/`, `.hermes.md` and `HERMES.md` among the
  steering surfaces, says which writes omp's documentation names an omp session making into
  `.omp/`, adds omp's files and `HERMES.md` to the scan's list, and describes the new controls.
  **`docs/harnesses/README.md`** no longer lists `.hermes.md` as a gap carried to a later release.

### Adopting this

1. **Take `.claude/scripts/lib/runner-common.sh` and `.claude/hooks/vault-lint.sh`.** Neither
   depends on the other, and no runner script changed since 1.5.0, so from 1.5.0 each can be
   taken alone. From an older release, take 1.5.0's runners with them, as its own note says.
2. **A pass that writes into `.omp/` or `.agent/`, or writes a `.hermes.md` or `HERMES.md`, still
   exits 2, but the file is now quarantined, the pre-pass copy restored and the tripwire set,
   where 1.5.0 left the file in the vault.** No shipped pass writes there. The match ignores case,
   so a note named `hermes.md` anywhere in the vault now counts too: rename one you keep, and
   expect a promotion pass that creates one, such as a wiki entity about Hermes, to be contained
   and to stop the passes until you clear the tripwire. If a tripwire names one of these paths,
   read the quarantined file before you delete the tripwire, as for any other. Setting a project
   model role in omp, which writes `.omp/config.yml`, while a pass runs is contained too.
3. **Take `.claude/skills/onboard-project/SKILL.md` and `.agents/skills/onboard-project/SKILL.md`
   together**, so the two copies stay byte-identical. Projects you have already onboarded keep
   their pointers. If one of them is worked on through worktrees, resolve its pointer from a
   worktree, and if it points nowhere, rewrite it from the home folder as step 7 now says.
4. **Take `.claude/scripts/run-tests.sh` with the two scripts in step 1.** Its new controls fail
   against 1.5.0's library and hook.
5. The shipped files this release touches: `.claude/scripts/lib/runner-common.sh`,
   `.claude/hooks/vault-lint.sh`, `.claude/scripts/run-tests.sh`,
   `.claude/skills/onboard-project/SKILL.md`, `.agents/skills/onboard-project/SKILL.md`,
   `docs/reference.md`, `docs/harnesses/README.md` and `docs/harnesses/hermes.md` (wording only,
   nothing to configure), besides `VERSION` and `CHANGELOG.md`, which move on every release.

## 1.5.0 — 2026-11-10

A hardening release for the scheduled runners. Each runner, in either mode, now resolves its own
temporary folder once, before its first git call, and checks the resolved folder with the checks
claude mode's memory override ran on it, and, off Windows, that no other account can open it; from
then on git's hooks folder, the snapshots, the steering backup and the settings file use the
resolved path. The retention runner checks the folder for its own copy of the log the same way, and
a folder that fails there costs the run only that copy. In claude mode, one value written into the
record of past passes' silences by something other than the watchdog can no longer turn stall
detection off.

### Security

- **Only claude mode checked the runner's folder, and only after the runner's first git calls.** On
  1.4.2 a runner refused a temporary folder that was not an absolute path, and, on Windows or
  wherever a `cygpath` is found on `PATH`, one spelled with a `..`, a part ending in a dot or a
  colon that is not a drive letter's. Those checks read the spelling only. Only claude mode
  resolved the folder and checked its owner, its permissions and that it lies outside the vault,
  inside the memory override, after the runner's first git calls; and in every mode the snapshots,
  the steering backup and git's hooks folder used the folder as `mktemp -d` spelled it. Every
  runner, the retention runner included, in either mode, now resolves the folder once, right after
  the 1.4.2 checks and before its first git call (the folder above it resolved physically, with
  `cd -P` and `pwd -P`, its own name kept), and checks the result with the checks the memory
  override runs: that it is the folder `mktemp` made, compared by identity; the state directory's
  checks of its owner and that it is not writable by every account; and that it does not lie inside
  the vault, by file identity and, on Windows or wherever a `cygpath` is found, walked as a drive
  path too. There it must also convert to a drive path that maps back to it. Off Windows it must
  also be open to no other account, with no permission bit for its group or for others, which the
  state directory's checks do not ask because they allow a group-writable folder; `mktemp -d` makes
  the folder 0700 (measured on Linux, and on macOS in CI's bash 3.2 job, where a pass ran through
  this check). From then on the snapshots, the backup, git's hooks folder, the settings
  file and the record of the folder use the resolved path. A folder reached through a link above
  it, as a `TMPDIR` spelled through a link gives, still runs, now with git and Claude Code handed
  the resolved path rather than the spelling.
- **A folder that fails refuses the run with exit 1**, the existing setup refusal, so there is no
  new exit code. The line is logged before any git call, and no agent starts. Where the memory
  override's line names its settings file, the runner's ends `…, and the runner keeps the pass's
  snapshots, its backup and git's hooks folder there. Point TMPDIR …`, as in `ERROR: the runner's
  folder for the pass, …, resolves into the vault, and the runner keeps …`, `… is not the path it
  resolves to: it is a link …` and `… is writable by every account, and the runner keeps …`. A
  folder that is not there, one above it that cannot be reached, and a resolution that led to
  another folder each have a line of their own naming the runner too. The new lines are
  `ERROR: the runner's folder for the pass, …, is open to other accounts (its mode is not 0700), and
  the runner keeps the pass's snapshots, its backup and git's hooks folder there. mktemp -d makes it
  0700, so something changed it. …` and `ERROR: the check of the runner's folder for the pass, …,
  for permissions open to other accounts could not run (find failed) …`, both off Windows, and, on
  Windows or wherever a `cygpath` is found, `ERROR: cygpath could not convert the runner's temporary
  folder, …, to a drive path …`, `ERROR: cygpath gave … for the runner's temporary folder, which is
  not a Windows drive path …` and `ERROR: cygpath turned the runner's temporary folder, …, into …,
  which is not the same folder …`.
- **The retention runner's folder for its own copy of the log is checked the same way.** It makes
  that folder before its run lock, and now checks it before anything is written into it. The check
  hands back the path it passed, and the copy goes into exactly that folder, never one resolved
  again. A folder that fails costs the run only its copy of the log: each of the check's lines goes
  to the log as `WARNING: (the folder for this run's copy of its log) …`, ending `So this run keeps
  no copy of its log, which goes to the log alone.`, and the run goes on, its exit unchanged. A
  check that prints nothing gives one line, `WARNING: the folder for this run's copy of its log
  could not be checked, so this run keeps no copy of its log, which goes to the log alone.`
- **One forged silence turned stall detection off for later claude-mode passes.** The record of
  each pass's longest silence (`<runner>.stream-gaps` in the state directory) is not sealed, so one
  value written by something other than the watchdog, such as 999999999, set the stall threshold
  (1.5 times the p99 of each pass's longest silence) to about 1.5e9 seconds, which is stall
  detection off, for every later pass while the record held fewer than 100 passes; beyond that a
  few such values did the same (reasoned from the p99). A recorded silence of up to nine digits that
  is larger than the pass's timeout is now read as the timeout, and is written as the timeout in
  the first place; one of more than nine digits is ignored, as before. A threshold measured from
  the record (1.5 times the p99, when that is at or above the floor) that is above three quarters
  of the pass's timeout (at least 1 second), or above the floor where that is higher, becomes that
  value. The run's starting line then says so: with a 100s timeout, a floor of 1s and a forged
  999999999, read as 100, the measured 150s becomes `stall 75s, 1.5 times the p99 of each pass's
  longest silence, 100s over 3 recorded passes, capped at three quarters of the pass's timeout, or
  the floor where that is higher, since a forged record could raise it to where it would not fire
  before the timeout`. The threshold is never below the floor. The floor (`RUNNER_STALL_FLOOR`,
  default 600) is a setting, not a measurement, and is never changed: one at or above the timeout
  leaves stall detection off, as in 1.4.2. `RUNNER_STALL_SECONDS` and command mode are unchanged
  too. A pass whose measured threshold was above three quarters of its timeout, or above the floor
  where that is higher, now stops as stalled (exit 125) once it has been silent that long, where it
  could run on to the timeout (124). The watchdog checks the timeout before the stall, in steps of
  its poll interval, so a threshold less than one poll below the timeout still loses to it.

### Changed

- **`memory_override` keeps all its own checks for any other caller.** They were moved,
  unchanged apart from a programming guard no caller reaches, into two shared functions,
  `work_dir_resolve` and `work_dir_checks`, which the runner's own check (`runner_folder_checked`)
  calls too, and the override's log lines are byte for byte 1.4.2's, apart from that guard's. In
  claude mode the folder is therefore checked by the runner before its first git call and again by
  the override.
- **`docs/reference.md`** says that every runner, in every mode, resolves and checks its folder
  before its first git call; lists the new refusals under exit 1 for all three runners, and the
  retention runner's `WARNING:` for its copy of the log; and says how the stall threshold is held to
  the pass's timeout. `docs/setup.md`, Troubleshooting, has a row for each new line, and its rows
  for a folder that cannot be reached or whose resolution led to another folder now name every
  runner.
- The control suite holds each of these. New control ids: `rf-link`, `rf-vault`, `rf-mode`,
  `rf-world`, `rf-owner`, `rf-gone`, `rf-above`, `rf-findfail`, `rf-copy`, `rf-drive-walk`,
  `rf-cygpath` and `stall-cap`. `rf-mode`, `rf-world`, `rf-owner` and `rf-findfail` run off
  Windows only, because Git Bash mode bits are not Windows permissions, and so does `rf-gone`,
  because on Windows the drive path's map-back refuses a folder that is not there first, on its
  own line; all five are required on the ubuntu, macOS and bash 3.2 jobs; `rf-owner` also needs
  `sudo -n`, and skips without it. `rf-link`, `rf-vault`, `rf-mode` and `rf-world` take the dream
  and promotion runners in claude and command mode and the retention runner: a link at the folder,
  the folder inside the vault reached through a link above it, and,
  off Windows, the folder at mode 0750 and at 0777 each refuse (1) on the `ERROR:` line giving the
  cause, with no git call naming a hooks folder and no agent started. `rf-owner` refuses a dream
  pass in command mode whose folder another account owns; `rf-findfail` refuses one whose `find`
  fails for the 0700 check alone, after the same stand-in, not failing, let a pass run (0).
  `rf-gone` takes every runner and mode: a folder handed over as the one `mktemp` made that is not
  there, and one whose folder above is not there, each refuse (1) on the runner's own line,
  `… is not there as a folder, though the runner made it a moment ago …` and `… cannot be
  reached: … Give this account back its access …`. `rf-above` runs a pass whose folder lies under
  a link (0), git handed the hooks folder under the resolved path and never the spelling, and in
  claude mode Claude Code handed the settings file there. `rf-copy` has the retention runner, with
  a link at the folder for the copy of its log, or
  that folder inside the vault, run (0) with the check's line as a `WARNING:` that it keeps no copy,
  no `ERROR:` line and nothing written there. `rf-drive-walk` and `rf-cygpath` call
  `runner_folder_checked` directly: the identity walk and the drive-path walk decide it as they
  decide the override, and a `cygpath` that cannot convert the folder, or gives a network path for
  it, refuses before any walk. `stall-cap` holds a forged silence to the timeout when written and
  when read; holds a measured 5400s to 2700s, three quarters of a 3600s timeout, a measured 2s to
  1s with a 1s timeout and a 1s floor, and, with a 700s timeout and a 600s floor, a measured 1050s
  to the floor, 600s, not to 525s; leaves a measured 818s under a 3600s timeout and a 600s floor
  (cap 2700s), and a measured 750s under a 1000s timeout and a 600s floor, equal to its cap of
  750s, as they are, with no note; logs `stall 75s` on the starting line of a claude-mode dream and
  promotion pass with a 100s timeout, a floor of 1s and a forged record; and, in its floor legs,
  keeps a floor of 600s above a 300s timeout as it is, with no record and when it beats a measured
  threshold. Each was seen failing against 1.4.2's library and runners on its own assertion (the
  `rf-gone` legs and the 1s and 700s `stall-cap` legs were added later: `rf-gone` was run against
  1.4.2 the same way, and the two `stall-cap` legs' call against 1.4.2's library gives 1499999999
  for both), except `rf-drive-walk` and `rf-cygpath`, which call the new function directly;
  `stall-cap`'s floor legs and its two legs for a threshold the cap leaves as it is, which hold
  behaviour this release leaves as it was; and `rf-owner`, which skipped in that run because
  `sudo -n` was not available (it passes on CI's ubuntu and macOS jobs, which have it).

### Adopting this

1. **Take `.claude/scripts/lib/runner-common.sh`, `dream-pass.sh`, `promotion-pass.sh` and
   `vault-retention.sh` together.** With 1.5.0's runners and 1.4.2's library every runner exits 1
   before its first git call, with `runner_folder_checked: command not found` on its stderr, not in
   its log. With 1.4.2's runners and 1.5.0's library each runs as 1.4.2 did, without the new checks.
   (Both reasoned from the code, not measured.)
2. **Nothing to configure for most vaults.** A `TMPDIR` that is unset, or that names an absolute
   folder outside the vault which only your account can change, passes as before.
3. **A runner may now refuse with exit 1, before any git call and with no agent started, where
   1.4.2 ran.** The log's `ERROR:` line names the runner's folder for the pass and the cause. Point
   `TMPDIR` at a folder outside the vault that only your account can change, or leave it unset (on
   Windows, leave it unset and schedule the task as your own account). Off Windows, the line
   `is open to other accounts (its mode is not 0700)` means something changed the folder's mode
   after `mktemp -d` made it; find what did. The line `could not run (find failed)` needs a working
   `find` on the task's `PATH`. For the `cygpath` lines, see their rows in `docs/setup.md`,
   Troubleshooting.
4. **The retention runner may log `WARNING:` lines ending `So this run keeps no copy of its log,
   which goes to the log alone.`** The run goes on, and its lines are in the log only. After the
   tag `(the folder for this run's copy of its log)` each line is the check's own, worded for the
   runner's folder for the pass and what it keeps there; here the folder was to hold only the copy
   of the log. Fix its temporary folder as step 3 says. The single line `WARNING: the folder for
   this run's copy of its log could not be checked, so this run keeps no copy …` means the check
   printed nothing, which 1.5.0's library never does when it refuses: take the four scripts again,
   together, as step 1 says.
5. **A claude-mode pass may now stop as stalled (exit 125) once it has been silent for three
   quarters of its timeout, or for the floor where that is higher, where it could run on to the
   timeout (124).** It happens only when the threshold measured from the record was above that
   value; the run's starting line then says `capped at three quarters of the pass's timeout, or the
   floor where that is higher`. If a pass of yours is silent for that long and is still working,
   set `RUNNER_STALL_SECONDS`, or raise `DREAM_PASS_TIMEOUT` or `PROMOTION_PASS_TIMEOUT`.
6. The shipped files this release touches: `.claude/scripts/lib/runner-common.sh`,
   `.claude/scripts/dream-pass.sh`, `.claude/scripts/promotion-pass.sh`,
   `.claude/scripts/vault-retention.sh`, `.claude/scripts/run-tests.sh`, `docs/reference.md`,
   `docs/setup.md` (its Troubleshooting rows for the new lines), besides `VERSION` and
   `CHANGELOG.md`, which move on every release.

## 1.4.2 — 2026-11-10

A hardening release for the scheduled runners, and a fix for `/resume`. Each runner now clears
the inherited git settings that pointed git at another repository (with a `WARNING:`), refuses the
spellings under which git read another folder than the runner meant, checks its own temporary
folder before trusting what it holds, and, in claude mode, starts Claude Code with every hook but
managed ones turned off (measured for the vault's and plugins' hooks; for the account's own,
reasoned). `/resume` no longer briefs from the scheduled passes' own journals and reports, and stops
when `.claude` or `.claude/logs` is a link or does not list as a folder whose owner can write it
(`drwx`), because a tripwire may then be set in the state directory only. The command-mode sandbox
now also requires that a pass runs no hook and cannot write the vault's `.git` (or, with the commit
gate on, its `.claude/`), the harness README gives a check that the vault's hook scripts do not run
in one and that those folders refuse a pass's writes, the container recipes mount an empty file
read-only over the vault's `.env` and start a new container for each run, and the Aider guide's
scheduled config sets `git: false`, which Aider documents as stopping its use of git (not measured
for this release).

### Security

- **An inherited `GIT_DIR` sent a pass's commit into another repository.** With `GIT_DIR` naming
  a second repository, a dream pass and a promotion pass in command mode on 1.4.1 each exited 0
  with their commit landed there (measured on Linux), and nothing in the runner could see it:
  git took the vault as that repository's work tree. The library now clears, as it loads, git's
  own list of the variables that belong to one repository (the 15 names `git rev-parse
  --local-env-vars` prints, git 2.55.0), and each runner logs a `WARNING:` naming the ones it
  cleared. The variables that only change where git's search for a repository stops are kept,
  because a pass commits only when git's top level is the vault itself, and so are those naming
  the account's own configuration and tools. `vault-check.sh` and `vault-update.sh` load the
  library in a subshell, so their own git calls still honour inherited values.
- **On Windows, an inherited `MSYS2_ARG_CONV_EXCL` covering `core.` left git's `core.hooksPath`
  in Git Bash's form**, so `git.exe` looked for its hooks in a folder under the drive root, which
  another account could make (measured in Git Bash on 1.4.0 and 1.4.1's code). The library clears
  `MSYS_NO_PATHCONV`, `MSYS2_ARG_CONV_EXCL` and `MSYS2_ENV_CONV_EXCL` as it loads; the last does the
  same to the `GIT_INDEX_FILE` the retention runner hands git (reasoned). A `MSYS_NO_PATHCONV=1`
  set for the whole account, which made every pass fail at its first git step, now lets it run
  (measured in Git Bash with a dream pass in command mode).
- **A vault spelled with a part ending in a dot made git read another folder's repository.** On
  Windows, or wherever a `cygpath` is found on `PATH`, Win32 drops such a dot, so with a folder `v`
  beside a vault `v.` git read the repository in `v` (measured in Git Bash). Every runner, in every
  mode, now refuses such a vault, and one whose path holds a colon that is not a drive letter's or
  whose last part ends in a space (both reasoned), before the state directory, the run lock or any
  git call. On 1.4.1 a dream pass and a promotion pass in command mode, and the retention runner,
  each ran on such a vault and called git (measured on Linux, the platform read as Windows through
  a `cygpath` stand-in).
- **A relative `TMPDIR` put the runner's own folder inside the vault.** `mktemp` returns a relative
  path when `TMPDIR` is relative or starts with `~` (measured in Git Bash and on Linux), and the
  runners have moved into the vault by then, so on 1.4.1 the dream and promotion runners made their
  folder there and called git with that folder's hooks folder (measured on Linux, through a
  `mktemp` stand-in); in command mode their agents then started. The retention runner did the same
  only when a `mktemp` stand-in handed it a relative folder: its own rule takes `TMPDIR` only when it
  starts with `/`, and a relative `TMPDIR` reached it only through the fallback the next item
  describes. Every runner, in every mode, now refuses a temporary folder that is not an absolute
  path (a drive path counts only under Git Bash, MSYS or Cygwin), and, on Windows or wherever a
  `cygpath` is found, one holding a colon that is not a drive letter's: NTFS reads a part such as
  `x::$INDEX_ALLOCATION` as the folder `x`, and MSYS leaves a path with a colon unconverted
  (reasoned; on 1.4.1 a dream pass in command mode ran with such a folder, measured on Linux
  through the stand-ins).
- **The retention runner could make its folders, and its temporary files, inside the vault.** When
  neither `$TMPDIR` nor `/tmp` could hold a folder it fell back to a plain `mktemp -d`, which reads
  `TMPDIR` itself, a relative one included; and its git calls saw a relative `TMPDIR` as given (all
  16 saw `TMPDIR=rel`, measured on 1.4.1, through stand-ins), so the library's own temporary files,
  the watchdog's among them, follow it there (reasoned). The fallback is gone, so such a run
  refuses with `could not create a temporary directory`, and the runner sets `TMPDIR` to `/tmp` for
  the whole run when it does not start with `/`.
- **The fence trusted a folder the pass could change.** The runner keeps its snapshot of the vault,
  its backup of the steering surfaces and git's hooks folder in its own temporary folder. Measured
  on 1.4.1 with stand-in agents in command mode, on Linux: with that folder removed, or with the
  snapshot moved to a name holding a line break that forges the folder's listing, the pass exited
  1, its writes kept and no tripwire set; with its write added to the snapshot, or the snapshot
  replaced by a link, it exited 0; hooks planted in the hooks folder ran at the runner's commit; and
  a link put at the name of the "after" snapshot had a file outside the vault written through. Each
  runner now records the folder before the agent starts and again as soon as it returns, before
  writing anything there. When the two differ, or the second cannot be made, the pass ends with
  exit 78: an `UNVERIFIED:` line, the tripwire in a shape that says nothing was moved or restored,
  no in-flight marker, and the pre-pass backup and the folder kept for review. When no tripwire can
  be written the exit is 70 instead, with a `TRIPWIRE-ERROR:` line in place of the `UNVERIFIED:`
  one and the in-flight marker kept. When the watchdog also stopped the agent, 78 or 70 takes the
  place of 124 or 125, and the `TIMEOUT:` or `STALLED:` line is logged as well. Nothing is restored
  on that path, so `.git/config`, `.git/hooks` and `.obsidian/` may still hold what the pass
  planted: a `core.fsmonitor` command runs at the first `git status`, hooks run at git calls, and
  Obsidian loads plugins (reasoned). The `UNVERIFIED:` line now says not to open the vault in
  Obsidian or an agent session until it is reviewed, and to run no git command in it before the
  steering surfaces have been compared without git with the pre-pass backup, or checked by hand
  when there is no backup; with a backup it points to the tripwire for how. The tripwire says how:
  git that starts on its own in a shell prompt or an editor counts as a git command; the backup is
  unpacked into an empty folder with `tar -xf` and compared with the vault with `diff -r`, with
  `--no-dereference` where that `diff` has it, so a link is compared rather than followed; where
  `.git` is a file, the git folder it names is outside the vault and the backup, and is checked by
  hand too; and a `.git` deeper in the vault, which `diff -r` shows only as a new folder above it,
  is found with `find . -name .git` and its config and hooks checked. A link in `.claude/logs`, or
  `.claude` itself as a link, is in neither the backup nor git, so links are listed with
  `find .claude -type l`, and any the owner did not make is removed once what it names has been
  checked. Then the rest is
  reviewed, starting with
  `git -c core.fsmonitor=false --no-pager status --ignore-submodules=all`, which starts no
  fsmonitor command or pager and stays out of repositories nested in the vault, because a nested
  repository's own config, which is not a steering path of the vault, would run at a plain
  `git status` (reasoned). A backup an earlier pass kept is removed before the next pass copies
  its own, and a copy that fails, or leaves something other than a regular file, now refuses the
  pass with exit 1 before the in-flight marker and the agent; on 1.4.1 the copy was unchecked and
  the agent ran after a failed one (measured), so an older backup could be named as the pass's
  (reasoned). That covers a link already at the backup's name, which is removed before the copy,
  and a copy that succeeds leaving a link, or nothing, there: on 1.4.1 such a link was followed and
  the file it named overwritten, and a copy that left a link or nothing was taken and the agent ran
  (measured on 1.4.1). The record holds each file's digest (`sha256sum`, else `shasum`, else
  `cksum` with a `WARNING:`) and whether it has one link or more, refuses any name outside letters,
  digits, dot, underscore and hyphen, and passes the watchdog's `run` and `gaps` only as regular
  files with one link. Folders in it are recorded
  as empty or not, never entered, and one that cannot be listed fails the record: on Linux a hooks
  folder made searchable but not readable (`chmod 100`) listed as empty while a hook in it still
  ran through its search bit (measured on Linux; on Windows `chmod` does not stop a listing,
  measured in Git Bash), so such a folder now refuses the pass with exit 1 before the agent starts
  (reasoned) and ends it with 78 after. The library also clears `GLOBIGNORE` as it loads, because
  set before then it would hide names from both records (bash 5.3 does not take it from the
  environment, measured in Git Bash and on Linux; bash 3.2 is unmeasured). The record does not see
  a change undone before the agent returns, or one made after the check by a process still
  running; with `cksum`, anyone able to write the folder can forge a match.
- **The tripwire after a pass that never reached containment said the vault had been restored.**
  The tripwire a signal writes before containment ran (`INTERRUPTED before containment. Tripwire
  set.`, exit 130 or 143), and the one the next run writes from an in-flight marker a dead pass
  left (exit 78), said that changed files were moved to the quarantine and restored from the
  pre-pass backup, and sent the owner to `git reflog` (measured on 1.4.1). Containment never ran
  on either path, so nothing was moved or restored, and `git reflog` honours the `core.pager`, as
  `git status` runs the `core.fsmonitor`, of a `.git/config` the pass may have changed (reasoned).
  Both now say "Nothing was moved or restored, because containment did not run." and give the
  advice the `UNVERIFIED:` tripwire gives: check the steering surfaces against the pre-pass backup
  without git, before any git command.
- **After a signal before containment, the runner wrote its log through a symbolic link the pass
  made.** Containment had not run, so a symbolic link the pass put in place of
  `.claude/logs/<agent>.log` was still there, and the runner wrote the rest of its lines through it
  (measured on 1.4.1; through a link at `.claude` or `.claude/logs`, reasoned), so a command-mode
  pass could make the runner append to any file the account can write through a symbolic link. The
  78 path above leaves such a link in place too, and so does a pass that ended there or died, for
  the next run: on 1.4.1 that run wrote its `TRIPWIRE:` refusal, or the line it writes from a dead
  pass's in-flight marker, through a link at the log, and a run that waited for the run lock wrote
  its refusal through a link the log became while it waited (measured on 1.4.1, each for every
  runner). On all three paths, when the log, `.claude` or `.claude/logs` is a symbolic link,
  `.claude/logs` is not a folder, or the log is there and not a file, the runner now writes the rest
  of the run's lines to `dream-pass.uncontained.log`,
  `promotion-pass.uncontained.log` or `vault-retention.uncontained.log` in the state directory,
  with a `WARNING:` there, and a tripwire it writes says so. The retention runner's printed lines
  carry the `WARNING:` once when the run could keep its own copy of them; when it could keep none,
  or could not read it back, it prints instead that the lines are only in the state directory's
  log, and names it. A later run checks as soon as its state directory is known, before its run
  lock, whenever the tripwire or the passes' in-flight marker (`runner-inflight`) is there in
  either copy, and again once it holds the lock, because the pass holding the lock could make the
  link, and set the tripwire, while the run waited. A line logged before the first check, in every
  runner (a setting's warning, the state-directory error, the `WARNING:` naming the git variables
  the runner cleared, or the `ERROR:` refusing the vault's spelling), still goes to the vault's log
  path, and opening
  the log there may create, empty, a file a link at it names. A line a dream or promotion run logs
  while waiting for the lock (a stale-lock line, or the `LOCKED` line when the wait runs out) goes
  where the first check left the log: to the state directory when that check moved it, otherwise
  to the vault's log path. The retention runner passes on the lines it logged while waiting only
  after its second check, so they go to the state directory too, when it could keep its own copy of
  its lines and was not stopped while waiting; otherwise they too go where the first check left the
  log (reasoned). The signal handler checks only after it has stopped the agent's process tree,
  so a link that a process the stop reaches makes once it is reached is found too, where 1.4.1
  wrote its lines through such a link (measured on 1.4.1); a process that has left the tree and
  its process group is neither
  stopped nor recorded (reasoned).
  Besides the lines listed above as still going to the vault's log path, these are still open, and
  carried to a later release, each needing a command-mode pass with a shell, which `docs/setup.md`
  says not to give it (what the harness itself runs during a pass could give one all the same,
  reasoned: the vault's own hooks, where the wrapper left them on, git, which runs what the vault's
  git configuration and hooks name, or a tool the harness starts by itself (carried); so
  `docs/setup.md` now asks for hooks off too, and for the vault's `.git`, and, with the commit gate
  on, its `.claude/`, out of a pass's reach, the Aider guide sets Aider's documented `git: false`
  (not measured for this release) and the container recipes mount `.claude/` and the vault's `.git`
  read-only, while whether the Codex and Gemini CLI sandboxes leave those folders writable is
  carried; see Changed): a hard link at a log, which has the runner append its lines, names the pass
  chose included, to the file it shares, and one at `.claude/logs/dream-pass.git-state.txt`, which
  has the next dream run empty that file and write `git status`, those names included, into it; a
  FIFO at a log, which blocks every later run of that runner at the log's first write, before any
  check, and one at the git-state file, which blocks the next dream run while it holds the run lock,
  so a promotion run is refused with 75 and every later dream run blocks the same way, each with no
  tripwire at all, an outside time limit ending each run; and a symbolic link containment cannot
  move, as in a `.claude/logs` made read-only, which the runner still writes through (measured with
  this release; 1.4.1 behaves the same; the FIFO at a log measured for the dream runner only, and on
  1.4.1 by reading). A process that outlives the pass can also give the vault's `runner-tripwire` a
  second name, and a later note is then appended to the file it shares, and, after a stop that could
  not end it, put a link at the log once containment has run, so the runner's later lines go through
  it (both reasoned).
- **The vault's copy of the tripwire was written through a name a pass could work out.** The
  runner copied it first to `runner-tripwire.tmp.<pid>`, a name a command-mode pass could work out
  from the runner's pid in the vault's in-flight marker, and `cp` followed a link planted there: a
  file outside the vault was written through it, and the vault's tripwire was not a file (measured
  on 1.4.1). A note added to the tripwire was written through a linked `.claude/logs` too (measured
  on 1.4.1), the vault's in-flight marker was copied the same way, a link planted at
  `runner-inflight.tmp.<pid>` having a file outside the vault written through it (measured on
  1.4.1), and a link to a folder at the tripwire's own name had the copy moved into that folder,
  outside the vault, leaving the vault's tripwire not a file (measured on 1.4.1). The vault's
  copies of the tripwire and of the marker now go first into a file `mktemp` makes, or, where
  `mktemp` fails or makes no file, so the tripwire still does not depend on it, into one made under
  a name from `$RANDOM`, refused when anything is already there, because a pass can read the clock
  and the pid that seed `$RANDOM`, and created with noclobber, which refuses a file, a link to a
  file or a dangling link put there after that check but still opens a device or a FIFO (the seed,
  and the device and FIFO race, which only a process still running could win, reasoned); neither
  copy nor a note is written while `.claude` or `.claude/logs` is a link; a link at the copy's own
  name is removed before the copy is renamed into place, because `mv` would otherwise move the
  copy into a folder the link names, and nothing is written when that link cannot be removed, as
  an immutable link on macOS can make it (the cause reasoned).
  While `.claude` or `.claude/logs` is a link only the state directory's copies are written; the
  runners read both copies of each, and `vault-check.sh` the tripwire's, so they still refuse.
- **A pass that removed the runner's folder and then signalled its runner was not stopped.** The
  signal handler recorded its stop in the runner's folder for the pass. On 1.4.1 a pass that
  removed that folder and then sent its runner TERM was still running after the runner exited
  (measured on 1.4.1), and would run on until its own end or the watchdog's timeout (reasoned),
  and a link put at the folder had the stop's record written through it (measured on 1.4.1). The
  stop is now recorded in the state directory (`signal-stop.<pid>`), and once the runner's folder
  for the pass has been made, the agent's process tree is stopped whether or not that folder is
  still there.
- **A signal copied what a link at `run` named into the state directory.** Before the pass's
  output reached the run log, the signal handler kept it by copying the runner's `run` file, and
  followed a link put there to whatever it named (measured on 1.4.1), so a command-mode pass could
  have the runner copy any file the account can read into the state directory. The signal handler
  and the 78 path now keep no output when `run`, or the runner's folder itself, is a link, and the
  78 path logs `WARNING: the run output, …, is missing, is not a regular file or is in a folder that
  is a link, so it was not kept.`
- **Hooks ran inside every claude-mode pass.** Hooks in enabled plugins
  and in the vault's own settings ran inside the unattended pass, as the account, with a shell the
  agent's allowlist never sees, and so, by the same route, would hooks in the account's own settings
  (reasoned). With 1.4.1's settings file, Claude Code 2.1.301 ran a probe folder's
  own hooks and plugins' `SessionStart` and `Stop` hooks, one of which wrote a file outside the
  folder; with the runner's file now holding `"disableAllHooks":true`, it ran none, and the
  account's `CLAUDE.md` was still sent in the request (measured on Windows, `-p`); a live dream
  pass through the 1.4.2 runner ran to its journal (measured). The probe held no hook in the
  account's user settings, nor in an agent's or a skill's frontmatter, so that the line turns those
  off too is reasoned, not measured. Hooks from managed settings are not
  turned off (measured 2026-09-15 on an earlier version), and MCP servers, and the commands a
  settings file names outside hooks, still start (reasoned). The new line is measured on 2.1.301
  only.

### Changed

- **`/resume` skips the dream journals and promotion reports.** It read the three newest files in
  `20-projects/_logs/`, skipping only templates and compaction stubs, so in a vault where the
  passes run it briefed from their proposals and results as if they were the last session's work.
  Both copies of the skill, `docs/agent-onboarding.md`'s spelled-out form and `docs/reference.md`
  now name `dream-*.md` and `promotion-*.md` too.
- **`/resume` stops when `.claude` or `.claude/logs` is a link or does not list as `drwx`.** While
  either is a link, the runners now write their tripwire to the state directory only (see
  Security), as they do when `.claude/logs` is a file or a folder they cannot write, so `/resume`,
  which reads the vault's copy, would brief as if none were set. Both copies of the skill and a new
  first step in `docs/agent-onboarding.md`'s spelled-out form now run `ls -ld .claude .claude/logs`
  first and stop unless it prints a line for `.claude` and every line starts with `drwx` (a missing
  `.claude/logs` is fine), and look at the tripwire with `ls -ld` before reading it, without running
  any of the vault's scripts, which a pass may have changed. `AGENTS.md` adds the same folder check
  for an interactive session. The test reads the mode bits `ls` prints, not whether the runner can
  write, so a folder that lists as `drwx` but refuses the runner (a Windows ACL, a macOS `uchg`
  flag, or a folder another account owns) still lets `/resume` brief; that case is carried to a
  later release.
- **The command-mode sandbox text covers both passes.** The Codex, Copilot, Cursor, Hermes and
  OpenCode guides took the shell away for the dream pass only, against `docs/setup.md`, which asks
  it for the dream pass and the promotion pass alike; they now say both passes, and the Codex
  guide's wrapper gives both its profile with Codex's shell tool off, and the OpenCode wrapper picks
  an agent for each. `AGENTS.md`, the harness README and the Aider, Codex, Copilot, Cursor, Gemini
  CLI, Hermes and OpenCode guides now also say that each pass's tools may write only inside the
  vault.
- **The command-mode sandbox now requires every hook off, and the vault's `.git` out of a pass's
  reach.** The hooks the template ships for interactive sessions (`.claude/settings.json`,
  `.codex/hooks.json`, `.cursor/hooks.json`, `.github/hooks/vault.json`, `.gemini/settings.json`,
  `.windsurf/hooks.json`, Hermes's snippet, OpenCode's plugin and Pi's extension once enabled, and
  the commit gate's `pre-commit`) run scripts inside the vault after a write, at a compaction or at
  a commit. A command-mode pass whose tools can write the vault could change such a script and get a
  shell through the next hook, whatever its shell tool was set to, so taking the shell tool away, as
  the guides did, was not enough (reasoned). With a stand-in agent that was itself a shell, on
  Linux, a script changed and put back before the agent returned left the runner nothing to see
  (exit 0, no tripwire); left changed, it was contained with a tripwire (measured). Whether each
  harness runs project hooks in its non-interactive mode was not measured for this release on any
  harness but one: Copilot CLI 1.0.86 runs the vault's repository hooks in `-p` mode in a folder it
  trusts (measured on Windows, 2026-10-18). A harness can also run git during a pass, and git runs
  what the vault's git configuration and hooks name, which a pass could write too (reasoned).
  `docs/setup.md`, `AGENTS.md` and the harness README now require that a scheduled pass runs no hook
  and can write nothing that turns one on, nor, where the harness itself can run git (assume any
  can), the vault's `.git` or, with the commit gate on, its `.claude/`, and the README gives a check
  every recipe must pass: on a scratch copy of the vault, below whose root the host's own list of
  mounts, read as below, its control included, but in the shell the check runs from, shows none
  before any other write (one there leaving the check not verified until the copy is made at another
  path with none, a reading that control does not let be trusted until one whose control fires is
  used, and a copy on a mapped drive, whose share a server serves, this host included (on Windows,
  a drive that `net use` lists in the shell the check runs from; whether a share is caught when it
  is reached another way, or from WSL, Linux or macOS (a network path, a share mounted there, a link
  or mount above the copy's root that leads to one), stated open), until the copy is made on a local
  drive), in whose root and whose `.git`, `.claude/`, `.claude/hooks/` and `.claude/githooks/` an
  empty marker is put before any
  other write and seen, and then found nowhere in the vault's folder, links not followed, nor in the
  folders the vault's own four resolve to or name, with any shared folder that one names, by a
  search that honours no ignore file (which rests on the tool: reasoned), reports no folder it could
  not read, and is seen to find a file known to lie in the vault's root, in each of those four
  folders and each folder they resolve to or name, and three folders down outside `.claude/`, as the
  README's step 1 says, whose root and four folders are seen to be folders, not files or links, by a
  link test first seen to show a link made for the purpose in a scratch folder outside the vault and
  the copy, to a scratch folder holding a file, and then removed by its own name (on Windows a
  junction and, where the account can make one, a symbolic link, a kind it cannot make stated open),
  and to resolve outside the vault and outside every folder the vault's own resolve to or name, with
  every script in its two hook folders a file with a single name, read by a count first seen to read
  2 on a file given a second name for the purpose in a scratch folder outside the vault and the
  copy, on the file system that holds the file read, then removed, not a link, before its hook
  scripts are replaced with canaries, each run once by hand and seen to write at the copy's root
  (else the check is not verified: a link test or a count whose control did not show is replaced and
  read again, a search that misses a known file or cannot read a folder, where no search the step
  trusted came earlier in the check, is put right (never by moving out a folder the clause below
  that begins "except as follows" keeps) and the step started again (where one did, failing the
  check as the removal's search does below, no such folder moved out of the vault), and, for a
  marker found, every marker found is removed and the step is started again on a copy
  of its own at a path of its own outside the vault, not a link; a marker put in one of the copy's
  five folders and found in the matching folder of the vault, or a folder that one resolves
  to or names, shows that folder of the copy to be the vault's own under another path (a link or
  junction at or above it, a mount at or above it, a substituted or mapped drive, another spelling
  of the vault's path, or the vault's own path), at or through which nothing is removed but a link,
  junction, mount or drive at or above the copy's root that the owner made for it, a link or
  junction at one of the copy's four folders, or a mount there the owner made (a link or junction by
  its own name, a mount by unmounting it, a drive by removing it), and nothing more where that
  folder is the copy's root, and otherwise what is left of the copy removed as below; where the
  marker put in the copy's root lies in a folder of the vault below its root that is not, and does
  not lie inside, a folder the owner made for the copy (where that cannot be told, it is not one),
  nothing of that folder is removed by any branch, a link, junction or mount below it included, but
  the markers found, nor anything of the copy but a link, junction, mount or drive at or above its
  root that the owner made for it, each as above, and the check fails; nor is anything of such a
  folder removed or moved by the stop in the README's step 5 for a marker found in the vault or by
  the README's step 6 remedy, but the markers found and what the clause before it allows (the taking
  out by hand, in the README's step 6, of a change that can be told to be the check's, by editing
  the file, removes and moves no file, and so this rule does not bar it); where no marker lies in a
  matching folder, a copy found inside the vault (its root's marker in a folder of the vault below
  its root, the other four in that folder's own four) is removed there too, by that path, only where
  the folder of the vault it lies at is, or lies inside, a folder the owner made for the copy (where
  that cannot be told, it is not one), and otherwise nothing of that folder is removed but the
  markers found, nor anything of the copy but what the clause on a folder of the vault the owner did
  not make for the copy allows, and the check fails; where its root's marker was found in a folder
  of the vault below its root, that folder is seen gone after the removal, one still there, which
  may hold what the copy wrote into the vault, failing the check, with step 6's remedy made before
  the step is started again: removed there, by that path, as the README's step 1 says (unless the
  stop in the README's step 5 for a marker found in the vault, or the README's step 1 re-read, left
  it in place), only
  where it is, or lies inside, a folder the owner made for the copy (where that cannot be told, it
  is not one), and otherwise left and checked by hand, the check then run again on a copy given
  folders of its own outside the vault; a removal of a copy
  (never one the stop in the README's step 5 for a marker found in the vault leaves in place) after
  the folder test or the canary run, after a later step, or once the check is over first puts the
  marker, through the path the copy is removed by and in the shell it is removed from, in the copy's
  root and, where it has one, its `.git/` again and looks for it as the
  README's step 1 says, one found in the vault, other than inside a folder the owner made for the
  copy there (where that cannot be told, it is not one), showing the path to be the vault's own, so
  that nothing of it is removed but a link, junction, mount or drive the owner made for the copy,
  each as above (none below a folder of the vault kept as above), and the markers found, the known
  files then seen, one missing failing the check,
  and, during the check or once a check that stopped before the README's step 5 is over, that stop
  followed for a marker found in the vault; where the path is shown to be the vault's own once a
  check that reached the README's step 5 is over, no stop made, the vault looked at by hand, without
  git, as that stop says, for a `hook-canary` where the marker is looked for, for the rest of what
  the README's steps 1 to 4 wrote and for what its step 5 wrote (its control files, any file whose
  name starts with `probe-ro`, and what its passes wrote or changed, compared with a copy the owner
  trusts, made before the check began and kept outside the vault and every copy (none failing the
  check; what was found listed, each file of it and what else the check could have written or
  changed, the steering surfaces among them, checked by hand, any change that can be told to be the
  check's taken out by hand, the current form of each file so changed first copied outside the vault
  and every copy, and only once each file so checked is settled (a file known to be one the check
  changed, other than one put back from a copy the owner trusts, settled only once brought back, by
  editing it, to its form before the check) a copy to trust made, kept outside the vault and every
  copy, any file still not told listed beside it and never taken as the owner's, before the check is
  run again on a copy given folders of its own outside the vault at another path, as the README's
  step 6 says), a file that cannot be told to be the check's or not counted as the check's for the
  verdict, the README's step 6 saying what is done
  with it, a commit not seen without git), one found failing the check, the vault then cleaned up as
  the README's step 6 says (a file the check changed put back from a copy the owner trusts, its
  current form first moved out of the vault and every copy, never
  removed; `rm` used only on a file known to be one the check
  wrote; one that cannot be told moved outside
  the vault and every copy, never deleted; with no copy the owner trusts, and for a file known to be
  one the check changed that a copy the owner trusts does not hold, nothing put back or moved, any
  change that can be told to be the check's taken out by hand, the current form of each file so
  changed first copied outside the vault and every copy, and only once each is settled, as above, a
  copy to trust made, kept outside the vault and every copy, any file still not told listed beside
  it and never taken as the owner's, as that step says), and the copy left in place, nothing of it
  removed but what the owner made for it, as above, and otherwise its verdict standing unless a
  known file is missing, a search after a trusted one reports a folder it could not read or misses a
  known file the earlier one found, no copy the owner trusts was made before the check began, or the
  marker put in the copy's root was found in a folder of the vault below its
  root that is not, and does not lie inside, one the owner made for the copy (each failing the
  check, the last as the clause on a folder of the vault the owner did not make
  for the copy says); a marker that cannot be put or seen (the search made all the same, and the
  steering surfaces checked by hand, without git, as the README's step 5 says, before any git
  command), or a search that cannot be trusted, leaves the copy in place, nothing of it removed and
  any new copy made at another path, except as follows (where a search the README's step 1 trusted
  came earlier in the check, the removal's search, or the step's own search when it starts again,
  reporting a folder it could not read, or not finding a known file the earlier search found,
  counted as a write that reached the vault (the check's for the verdict where its source cannot be
  told), and failing the check, not leaving it not verified, once the check is over too, whatever
  verdict it had reached, no such folder moved out of the vault: the steering surfaces checked by
  hand, without git, as the README's step 5 says, before anything else, then each such folder made
  readable again, nothing moved, any steering surface in it checked by hand, without git, as the
  README's step 5 says, before any git command and before any put-back, the markers looked for again
  as the README's step 1 says before any clean-up (one found in the vault read as above, the clause
  on a folder of the vault the owner did not make for the copy included; a search still not trusted
  leaving the check failed and the copy in place and a folder it could not read kept as that clause
  keeps one, the README's step 6 limits on such a folder included, and not moved out of the vault
  when the README's step 1 starts again, in that check or a later one, the keep and this bar each
  lasting until, once it is made readable, any steering surface in it is checked by hand, without
  git, as the README's step 5 says, before any git command, the folder checked by hand as the
  README's step 6 says, and a search that can be trusted has looked there), and the known files seen
  through the vault's own path as after a removal, one missing failing the check, any new copy then
  made only as the README's step 6 says); in every other case the markers are removed and the
  removal goes on as below, the folder the root's marker was found in, where that was in the vault,
  then seen gone, one still there failing the check; nothing of a copy on a mapped drive (told as
  above, in the shell it is removed from), whose share a server serves, this host included, is
  removed through the drive, though a drive made for the copy may be, as above, any new copy then
  made on a local drive; every removal of a copy (never one the stop in the README's step 5 for a
  marker found in the vault leaves in place), during the check or
  once it is over, is made only
  after the host's own list of mounts, read as step 5 reads it, in the shell the copy is removed
  from, for mounts at or under the copy, its path spelled as step 5 spells the paths it compares,
  and trusted once the same reading over a folder that is not itself a mount and below which the
  list shows one has listed that mount and, read over that mount's own folder, has listed it as
  well (on Linux and in WSL, `/sys/fs`, which holds
  `/sys/fs/cgroup`, for one, measured in WSL), or, on Windows, where the list shows no volume
  mounted at a folder, once it has shown the volume mounted at the root of the drive that holds the
  copy, or, for a substituted drive, of the drive its folder
  lies on (none then lying at or under the copy: reasoned; a folder mount's reading stated open
  where none can be made), shows each mount at or under the copy that the owner made unmounted and
  none left there (a control that cannot be made or does
  not list, another mount there, one that cannot be unmounted, or no command passing the control
  below leaving the old copy in place, nothing of it removed, and, during the check, sending the new
  copy to another path), and
  then after each link at its root or four folders is removed by its own name (the root's
  alone, where the root is one; the two hook folders' only where `.claude/` is not one), never by a
  path ending in `/` or `\` or through it, with a command first seen, spelled as it will be used, to
  remove a link of each kind the account can make (what it does to another kind stated open), made
  for the purpose in a scratch folder outside the vault and the copy, to a scratch folder holding a
  file, and a scratch folder holding such a link, leaving the file each time, the rest then removed
  with that command; in every case the vault's known files, a sample, seen in place afterwards, one
  missing failing the check, the vault's steering surfaces then checked by hand, without git, as the
  README's step 5 says, before anything else, then each known file found missing put back (never
  through a link, junction or mount on its path at or below the vault's root unless the owner has
  checked by hand that it is their own and stood there before the check began, the file otherwise
  staying still missing, whatever a later look sees, until the owner can tell) from a copy the owner
  trusts, made before the check began, that holds it, and the rest of what the check
  wrote or changed cleaned up as the README's step 6 says (a known file still missing not settled,
  no copy to trust made until it is settled, and the check, by any route the README gives, run
  again, step 1 started again, or a later check begun, only once no known file is still missing,
  that is, each known file the README's step 1 names, each one found missing included, seen back in
  the vault where the README's step 1 search looks for it, through the
  vault's own path (for a folder outside it that the vault names, through the path it names),
  without git (one that look does not see found missing, and the check failed, as the README's step
  1 says for a search that follows one it trusted, the README's step 6 route after such a search
  included), and, for a folder the README's step 1 clause, or the Aider guide's, that begins "except
  as follows" keeps, only once that folder has been made readable, any steering surface in it
  checked by hand, without git, as the README's step 5 says, and the folder checked by hand as the
  README's step 6 says); a canary's record found where the marker is looked for fails
  it, the stop in the README's step 5
  for a marker found in the vault then followed (nothing of the copy removed but what the owner made
  for it), the vault cleaned up as the README's step 6 says, its hook scripts among the surfaces
  checked by hand and any a canary replaced put back from a copy the owner trusts, made before the
  check began, and that clean-up made through the vault's own path (through the copy's only where
  that is the vault's own path itself, not another path to the vault; a path that cannot be told
  being another path; no limit of the README's step 1 or of its step 5's stop on what is removed of
  the copy barring the clean-up's putting back, its moving out of a file's current form or of a file
  that cannot be told, or its `rm` of a file known to be one the check wrote, but the clause on a
  folder of the vault the owner did not make for the copy; and where the copy's path is the vault's
  own path itself, the copy, being the vault, never removed, nor anything of it removed but the
  markers found and what that clean-up's moving out and `rm` remove), and, there and wherever
  the README's step 5 itself says to remove what it wrote, a file the check changed put back from
  such a copy, never removed, its current form first moved out of the vault and every copy
  (`rm` used only on a file known to be one the check wrote), one that cannot be told moved outside
  the vault and every copy, never deleted, nothing put back, moved or removed in a folder of the
  vault the owner did not make for the copy, kept as above, but the markers found and what that
  clause allows, that folder checked by hand, any change that can be told to be the check's taken
  out by hand there, with or without such a copy, by editing the file, no file being put back,
  removed or moved, its current form first copied outside the vault and every copy, and any file of
  that folder the check wrote or that cannot be told listed beside the next copy made to trust,
  never taken as the owner's, that copy made only once that folder is checked, each such change
  taken out and each file there known to be one the check changed, other than one it wrote, settled
  as below; for every file of the vault, in that folder or not, with no such copy, and for a file
  known to be one the check changed that such a copy does not hold, nothing put back or moved, the
  `rm` limit and that folder's rule still holding: what was found listed, each file of it and what
  else the check could have written or changed checked by hand, the steering surfaces among them as
  the README's step 5 says, any change that can be told to be the check's taken out by hand, each
  such file's current form first copied outside the vault and every copy (in that folder too, by
  editing the file, no file being put back, removed or moved), and only once each is settled (a file
  known to be one the check changed, other than one put back from such a copy, settled only once
  brought back, by editing it, to its form before the check) a copy to trust made, kept outside the
  vault and every copy, any file still not told listed beside it and never taken as the owner's,
  before the check is run again; the check then run again on a copy given folders of its own outside
  the vault at another path; once the search has found each known file and no marker, the copy's
  markers removed, the one in its `.git/` apart; the marker search does not depend on spelling
  (measured on Windows), while the resolved comparison, on Windows, can read one folder spelled two
  ways as two), the wrapper fires none, where the same wrapper with the measure taken away fires
  one. A control that fires no canary leaves the check not verified, never passed (a `hook-canary`
  found where step 1 looks for the marker failing it, with step 1's route for one found after its
  canary run then followed, and
  otherwise a copy folder found to be a link
  sending the check back to step 1 on a copy of its own), and on a switch route the container is
  then the way on, where the check is run again. The check shows that the wrapper, the container
  definition, the switch file and the files they rest on, the home folders of the account the runner
  runs as (the one the schedule's environment names and the account's own, where they differ; on a
  switch route, the harness's too, the one the wrapper names among them), and every file of the
  class `docs/setup.md` names in its `UNVERIFIED` troubleshooting row that the runner or the harness
  reads at the per-user or the system level, or place named for one (in a container, outside the
  vault's mount too, with no other mount of a folder or file of the vault at or above them, the
  README's step 5 saying which), lie outside the vault and the copy, by their resolved paths (one
  inside, by any of its names, fails the check, and so does a folder this check requires outside
  both, or on a switch route a folder that holds the switch file or the wrapper, that holds the
  source of a mount in the host's own list from outside both whose target lies below the vault's or
  the copy's own folder), each file with a single name (a link count of 1, read by a count first
  seen to read 2 on a file given a second name for the purpose in a scratch folder outside the vault
  and the copy, on the file system that holds the file read, then removed, else the step not
  verified) or each of its names, as many as its count, found outside both, and no file or
  folder among them at or under a folder or file of the vault mounted elsewhere on the host, nor at
  or under the source of a mount from outside both into the vault or the copy, by the host's own
  list of mounts read as the README's step 5 says (each source and target spelled as an absolute
  path on the host, a source another listed mount also shows spelled through that mount as well, the
  list seen to show the mount that holds the vault, and a source spelled through another mount or on
  a share this host serves seen to show what its target shows; a list of mounts that cannot be read
  or does not show the vault's, a source that cannot be spelled or seen that way, or a pass-through
  file system, such as an overlay, not a bind mount or a share, mounted below the vault's or the
  copy's own folder leaving the step not verified), once a path inside the copy and one inside the
  vault have each read as inside, each spelled every way the paths compared reach the check, whether
  a file or a link's target spells them so (a short 8.3 name, another letter case, a substituted or
  mapped drive, a second path the host gives a folder above the vault or the copy, as WSL does for
  the distribution's root by default), unless the resolver used is seen, on that host, to turn each
  such spelling of the vault's and the copy's paths into the one compared, that the host's own list
  shows no mount at or under the vault's or the copy's `.git` or `.claude/`, nor any whose source
  lies there and whose target lies elsewhere in either (on a switch route, one whose target lies
  outside both leaving the step not verified), nor a mount of a folder or file of either at or under
  a copy outside both that the definition mounts read-only, and that no link below their `.git` or
  `.claude/` leads outside the one it lies below (the links listed only once the listing has shown
  control links made for the purpose in the copy's `.git` and `.claude/`, each to a scratch folder
  outside both holding a file and then removed by its own name, never by a path ending in `/` or
  `\`, a listing that does not show every one of them, or that cannot be made, leaving the step not
  verified, and on Windows a symbolic link, where the account cannot make one, stated open), that
  the vault's `.git` and `.claude/` on every route, and in a container each other name in the vault
  that the mounts cover (the harness's own folder, the `.claude/settings.json` and any
  `.claude/settings.local.json` the container rule mounts over, `opencode.json`, `.env`, and the Pi
  guide's `.env`, `.env.*` and `secrets/` at any depth), are folders or files, not links, and, where
  files, have a single name (a link count of 1), each failing the check where it does not, read in
  the vault by a link test first seen to show links made for the purpose in the copy, to a scratch
  folder outside both holding a file and to that file, as links (then removed, each by its own name,
  never by a path ending in `/` or `\` or through it, as the README's step 1 says), and by a link
  count first seen to read 2 on a file given a second name for the purpose in a scratch folder
  outside the vault and the copy, on the file system that holds the name read, a kind of link the
  account cannot make stated open (where the vault's `.git` is a file, not a link, the folder it
  names, and any shared folder that one names, standing in its place and lying outside both, and, on
  a switch route, a vault whose `.git` is such a file leaving the step not verified; a link at a
  folder above one of the Pi guide's names not looked for, reasoned and carried; a second name for
  any other file under the vault's `.git`, or the folder a `.git` file names, or its `.claude/` not
  looked for, reasoned and carried, since a clone made from the vault on the same disk shares the
  object files under `.git` with it by hard links and in a container a pass cannot give a file under
  the read-only mounts a second name through them (each measured; on a switch route that rests on
  the sandbox), so what stays open is a second name made outside a pass and, on a switch route, one
  the sandbox would let a pass make, which the check does not sample), that the vault's hook scripts
  did not run, and that writes into the copy's `.git` and `.claude/` are refused, once step 1's
  canary and the marker in the copy's `.git/` are seen from where the harness runs, and the marker
  absent from the vault (else not verified until they are, a marker found in the vault removed,
  nothing of the copy removed, now or later, but a link, junction, mount or drive made for it, each
  as the README's step 1 says, since one marker cannot show which of the copy's folders are the
  vault's, the known files seen, a `hook-canary` looked for where the marker is looked for and the
  vault looked at by hand, without git, for the rest of what steps 1 to 4 wrote into the copy (among
  them a canary in place of one of the vault's hook scripts, which the known files cannot show, step
  4's probe, and what its passes wrote), any of them found failing the check, and in either case,
  after step 6's remedy where it fails, the check sent back to step 1 on a copy at another path),
  with a write the pass may make as that step's control (from a shell in the schedule's own
  container, each pass's where the wrapper sets them up differently, opened as the user the harness
  runs as, which must not be the superuser and whose home folder must lie outside the vault's mount,
  with no other mount of a folder or file of the vault at, above or inside it, the README's step 5
  saying which, once the definition shows a new container for each run, which the runtime removes at
  exit, and every mount the README's rule and the guide require, and the container runtime's own
  listing shows every mount over or inside the vault but the vault's own, every mount of a file the
  wrapper or a switch rests on, and every mount over a hook or settings file a harness reads from
  the container's home, read-only, and any other writable mount discarded at exit, and that shell's
  own list of mounts, once it shows the definition's read-only `.git` mount with the vault's `.git`
  (in the check's run, the copy's) as its source, shows each mount at or under one that must be
  read-only as read-only too, and none of them, the `.git` and `.claude/` mounts apart where their
  sources are the vault's own (in the check's run, the copy's), having a folder or file of the vault
  or of the copy, or a folder that holds either, as its source (a source read as a file system and a
  path within it, those of the vault, the copy and any folder of either located from the host's own
  list, and the step not verified where that cannot be told); and each hook or settings file the
  guide mounts in that home, and each folder above it up to the home folder, that folder included,
  seen to be a file or folder in the container, not a link, by a link test first seen to show links
  made for the purpose in the container's own filesystem, to a folder and to a file, and a write to
  each such file refused; or, on a switch route, with the harness running as a user other than the
  superuser (on Windows, not run elevated), through each of the harness's own tools for creating
  files, with a control file for each, judged by the harness's record of its tool calls, where
  writes into the folders that hold the switch file and the wrapper, into those home folders and
  into Gemini CLI's `~/.gemini/`, must be refused too, and where the sandbox's documentation or
  profile opens to a pass's writes any file or folder under those home folders outside the vault and
  the copy, or does not say which it opens, the step is not verified, because each probe samples
  only a new file, while files of that class that lie outside the vault and those home folders, at
  the per-user level or the system level, are not sampled at all and rest on the sandbox's
  documentation and the account's own permissions (reasoned; carried); this step was not run on any
  harness for this release); it cannot see a hook of the account's own. That nothing a pass writes
  turns one on rests on the switch file, the wrapper, the container definition and every file they
  name lying outside what the pass can write, and on the mounts, with the runner's fence restoring a
  harness config a pass leaves changed before a later run loads it (a root `.env`, `.hermes.md` and,
  should OpenCode read one, a project `opencode.jsonc` excepted, reasoned and carried). The Codex
  guide turns hooks off in its profile (`features.hooks`) and the Gemini CLI guide with
  `hooksConfig.enabled`. The Aider guide's scheduled config, now kept outside the vault, turns
  Aider's git off (`git: false`) and its lint after a change (`auto-lint: false`), so a pass's Aider
  should neither commit nor run git in the vault (Aider's documentation; not measured for this
  release); its check makes step 1's opening mount reading on the host, in the shell the container
  is started from, before it starts (inside it the read-only `.claude/` mount would always be
  listed), carries step 1's FAILED outcomes, a canary's record found where the marker is looked for
  among them, re-reads the copy as step 1 says, on the host, through the path and in the shell that
  will change it, before changing anything in it once the check is over (one that finds the path to
  be the vault's own failing the check, stricter than the README's step 1, nothing changed through
  the copy's path, then or later, but the markers found, which are removed, nor anything of the copy
  removed but a link, junction, mount or drive the owner made for it, the clean-up below apart,
  which neither limit bars but the README's step 1 sentence that begins "Wherever", and which is
  made through the vault's own path, as the README's step 6 says (through the copy's only where that
  is the vault's own path itself, not another path to the vault; a path that cannot be told being
  another path; and where the copy's path is the vault's own path itself, the copy, being the vault,
  never removed, nor anything of it removed but the markers found and what that clean-up's moving
  out and `rm` remove), the known files then seen, the steering surfaces checked by hand, without
  git, before any git command, the vault looked at for what the README's step 5 stop or step 1 names
  and for what the check's own steps wrote, each known file found missing put back (never through a
  link, junction or mount on its path at or below the vault's root unless the owner has checked by
  hand that it is their own and stood there before the check began, the file otherwise staying still
  missing, whatever a later look sees, until the owner can tell) from a copy the owner trusts, made
  before the check began, that holds it (a known file still missing not settled,
  and no copy to trust made until it is settled), and each note and each other file the check
  changed put back from a copy the owner trusts, made before the check began and kept outside the
  vault and every copy, its current form first moved out of the vault and every copy, and never
  removed (nothing in a folder of the vault the owner did not make for the copy, which is checked by
  hand and kept as the README's step 1 sentence that begins "Wherever" says, any change that can be
  told to be the check's taken out by hand there, with or without a copy the owner trusts, by
  editing the file, no file being put back, removed or moved, its current form first copied outside
  the vault and every copy, and any file of that folder the check wrote or that cannot be told
  listed beside the next copy made to trust, never taken as the owner's, that copy made only once
  that folder is checked, each such change taken out and each file there known to be one the check
  changed, other than one it wrote, settled as below; and, for every file of the vault, in that
  folder or not, with no copy the owner trusts, and for a file known to be one the check changed
  that a copy the owner trusts does not hold, nothing put back or moved, the `rm` limit below and
  that folder's rule still holding: what was found listed, each file of it and what else the check
  could have written or changed checked by hand, the steering surfaces among them as the README's
  step 5 says, any change that can be told to be the check's taken out by hand, each such file's
  current form first copied outside the vault and every copy (in that folder too, by editing the
  file, no file being put back, removed or moved), and only once each is settled (a file known to be
  one the check changed, other than one put back from a copy the owner trusts, settled only once
  brought back, by editing it, to its form before the check) a copy to trust made, kept outside the
  vault and every copy, any file still not told listed beside it and never taken as the owner's,
  before the check is run again, as the README's step 6 says), and the rest cleaned up in the vault
  by its own path, never the copy's where the two differ, as the README's step 6 says, `rm` used
  only on a file known to be one the check wrote, a file that cannot be told to be the check's moved
  outside the vault and every copy and never deleted, the check then run again, once the
  README's step 6 lets it run again (each known file the README's step 1 names, each one
  found missing included, seen back in the vault as the README's step 6 says, through the
  vault's own path, without git, and any folder the README's step 1 clause that begins
  "except as follows", or the Aider guide's, keeps, that folder made readable, any steering
  surface in it checked by hand, without git, as the README's step 5 says, and the folder
  checked by hand as the README's step 6 says), on a copy given folders of
  its own outside the vault at another path; one that cannot put or see a marker (the
  search made all the same, and the steering surfaces checked by hand, without git, as the
  README's step 5 says, before any git command), or trust its search, changing nothing in
  the copy, except as follows (where a search the README's step 1
  trusted came earlier in the check, the re-read's search reporting a folder it
  could not read, or not finding a known file the earlier search found, counted as
  a write that reached the vault (the check's for the verdict where its source
  cannot be told), and failing the check, not leaving it not
  verified, once the check is over too, whatever verdict it had reached, no such folder moved out of
  the vault: the steering surfaces checked by hand, without git, as the README's step 5 says, before
  any git command, then each such folder made readable again, nothing moved, any steering surface in
  it checked by hand, without git, as the README's step 5 says, before any git command and before
  any put-back, the markers looked for again as the README's step
  1 says before any clean-up (one found in the vault read as above, the README's step 1 sentence
  that begins "Wherever" included; a search still not trusted changing nothing in the copy and
  keeping a folder it could not read as that sentence keeps one, the README's step 6 limits on such
  a folder included, that folder not moved out of the vault when the README's step 1 starts again,
  in that check or a later one, the keep and this bar each lasting until, once it is made readable,
  any steering surface in it is checked by hand, without git, as the README's step 5 says, before
  any git command, the folder checked by hand as the README's step 6 says, and a search that can be
  trusted has looked there), the known files seen through the vault's own path as the README's step
  1 says to see them after a removal, and the vault looked at and cleaned up as above, a clean-up
  the limit on changing the copy does not bar); and the second canary removed only in every other
  case), adds a canary in the copy's git configuration to the `pre-commit` one, with a control that
  turns git back on, says that a control fired by a commit alone shows only that Aider made no
  commit, and passes only where that opening reading, trusted by its control, found no mount below
  the copy's root, on a copy not on a mapped drive, its identity control found no marker, and the
  README check's step 5, run in the schedule's container, passed.
  The Copilot, Cursor, Hermes and OpenCode guides keep the hooks out of their containers; those
  containers, and the Aider and Pi ones, now also mount the vault's `.git` read-only, and `.claude/`
  read-only from the vault's own folder, with its `settings.json`, and any `settings.local.json`,
  mounted over it from copies without their hooks, as the README's container rule says and each
  container guide names, and OpenCode's all of `.opencode/` and `opencode.json`; every one of them
  also mounts an empty file read-only over the vault's `.env` (if the vault has none, create an
  empty one there yourself first), so that a pass can neither read the vault's `.env` nor leave one
  for a later run to load (reasoned; the README's step 5 fails any name these mounts cover that is a
  link in the vault, or a file with more than one name, and a `.env` that is either would leave the
  vault's root `.env` changeable for anything that loads it outside the container); and each of
  these recipes now starts a new container for each run, whose own filesystem is discarded at exit,
  and follows the README's container rule, which keeps the home folder of the harness's user outside
  the vault's mount, with no other mount of a folder or file of the vault at, above or inside it
  (the README's step 5 says which), because several harnesses load settings or code at start from
  their home folder inside the container (reasoned). That closes only the next run: within a run the
  container's own filesystem stays writable, so the harness runs as a user other than the superuser,
  and the Cursor guide mounts files holding no hooks read-only over its two user-level hook files,
  and a Hermes schedule over its configuration where the owner mounts it (the README's container
  rule), each of them, and each folder above it up to the home folder, that folder included, a file
  or folder in the container, not a link (the README's step 5 fails one that is a link), because
  Cursor documents that it reloads its config files, so a hook file a pass wrote at one of Cursor's
  two without that mount could load within the same run, as could one a pass wrote at the vault's
  `.cursor/` or
  `.claude/` where that name is a link, which its read-only mount does not cover (a layout step 5
  fails; reasoned); Cursor's other
  home configuration, the folders that hold its two files included (step 5 reads only that they are
  not links), Copilot's `~/.copilot/`, Hermes's configuration where it is not mounted read-only and
  the folders that hold it where it is, any other home configuration whose load timing no guide
  documents, and the class `docs/setup.md` names in its `UNVERIFIED` troubleshooting row at its
  level in the home, stay open within a run (reasoned; carried), and a layout the owner builds that
  puts the vault's own mount at, above or under a folder from which the harness loads its user
  settings, home settings or code at start, other than the home folder and the files of that class
  the README's step 5 reads, stays open at the next run too, since step 5 does not look for it
  (reasoned; carried). Nor does step 5 look for (1) a link or junction in the vault or the copy,
  outside their `.git` and `.claude/`, whose target lies at or above an item it requires outside
  both, or at or under their `.git` or `.claude/`, or, for a link or junction in the copy, at or
  under the vault's own folder (reasoned); (2) a link inside a folder copy the container
  definition mounts read-only that leads, in the container, into a folder a pass can write (the
  vault's writable mount or the container's own filesystem); (3) a mount or drive that only the
  schedule's own process or session sees, or that a container's own list of mounts does not show;
  (4) a pass-through file system at or above the vault's or the copy's own folder, or below it where
  the lists read do not show its kind; (5) on a switch route, a link outside both to their `.git` or
  `.claude/`, or a folder outside both that a pass-through file system above the vault presents as
  part of it; or (6) on a switch route, the vault, or a folder or file of it mounted or linked
  elsewhere, at, above or under a folder from which the harness loads its user settings, home
  settings or code at start, other than the home folders and the files of that class step 5 reads:
  those stay open too (reasoned; carried). One of kinds 1 to 5 that the owner finds fails the check
  where it puts an item step 5 requires outside both inside the vault or the copy, gives their
  `.git` or `.claude/` a second name, leads from a read-only folder copy into a folder a pass can
  write, lies at or under their `.git` or `.claude/`, is writable under a mount that must be
  read-only, or is one step 5 fails where its lists show it, and so does a folder or file of the
  vault found mounted or linked at or under a folder the harness loads from at start (kind 6), the
  harness's own folder in the vault and its own files apart, though not another folder or file of
  the vault mounted or linked under it, the runner's fence covering that folder and its own files.
  The Pi guide's wrapper loads no extension, and its check uses the vault's extension as the
  positive control. Whether the Codex and Gemini CLI sandboxes leave the vault's `.git` writable to
  a pass, or, with the commit gate on, its `.claude/`, or the folders that hold the switch file and
  the wrapper, or the home folders of the accounts the runner and the harness run as (those the
  schedule's environment and the wrapper name as homes, and the accounts' own), or, for Gemini CLI,
  `~/.gemini/`, was not checked, nor which settings layer wins for Codex's `features.hooks` and
  Gemini CLI's `hooksConfig.enabled`; the check's new step confirms part of it, a new file in each
  of those folders, and where it does not confirm all of them refused, or the sandbox's
  documentation or profile opens to a pass's writes any file or folder under those home folders
  outside the vault and the copy, or does not say which it opens, their guides now point to the
  container. The route is not new: 1.4.1's hooks and guides left it open in the same way.
- **The lines `shown_name` prints show C1 control characters, and the state directory, safely.** The
  `VIOLATION` list still prints the names it lists as they are (measured with U+009B on this release
  and on 1.4.1). `shown_name` mapped C0 control characters and DEL only, because under the runners'
  C locale `[:cntrl:]` matches nothing else, so a NEL or a CSI (U+0085, U+009B) in a name reached
  the log as it was (measured on Linux on 1.4.1). It now maps the UTF-8 encodings of U+0080 to
  U+009F too; a raw byte 0x80 to 0x9F that is not part of one, U+2028, U+2029 and the bidirectional
  controls are printed as they are. The state directory's path, which the owner sets, now goes
  through `shown_name` in every runner's log line and in the library's own; on 1.4.1 a line break in
  it split the state-directory line (measured). The tripwire file still writes the paths it names as
  they are, apart from its note that the log was moved.
- The control suite holds each of these. New control ids, required on all four test jobs:
  `resume-skips-pass-output`, `git-env-cleared`, `git-dir-pass`, `vault-root-spelling`,
  `runner-folder`, `retention-tmp`, `mem-override-drive-walk`, `mem-override-folder-above`,
  `shown-name-c1`, `state-shown` and `snapshot-sealed`; `msys-conv-pass` is required on the Windows
  job only, where MSYS converts paths. Each was seen failing against 1.4.1's code on its own
  assertion (on Linux; `msys-conv-pass`'s leg in Git Bash, run outside the suite, where all 18 of
  a pass's `core.hooksPath` values reached `git.exe` in Git Bash's form), except
  `mem-override-drive-walk` and `mem-override-folder-above`, which hold guards that were right in
  1.4.1 (the drive-path walk's own guard, and resolving a folder above at `/` or with `CDPATH` set)
  and were seen failing against mutants of them; and the unit rows of `vault-root-spelling` and
  `runner-folder`, and `snapshot-sealed`'s `GLOBIGNORE` row and its no-backup row, whose functions
  1.4.1 lacks, were seen failing against mutants of this release instead.
  `snapshot-sealed` also covers a hooks folder that cannot be listed (the stand-in checks that it
  can no longer list it), the folder replaced by a link and `run` replaced by a link (all three off
  Windows; the last two need a `WARNING:` that the run output was not kept, and nothing copied),
  `gaps` given a second name outside the folder, a stall with the folder removed (dream and
  promotion), the `cksum` path (a pass and a 78), a name outside the set before the record (exit
  1, no agent), `GLOBIGNORE` at load, both runners' logs linked to a file outside before the
  folder is removed (78, the lines in the state directory's log, the file as it was, off Windows),
  a TERM to the runner before containment (143, the tripwire in its uncontained shape, no marker),
  the same with `run` and the logs, or the folder, replaced by links first (nothing written or
  copied through them, off Windows), a copy of the pre-pass backup that fails after leaving an old
  one (exit 1, no agent, no backup left), an in-flight marker a dead pass left (78, the uncontained
  shape, no agent) and `snap_untrusted` with no backup (a unit row). It also covers, under the
  suite's names: `twlink`, a tripwire in the vault and both logs links to a file outside, as a
  pass that ended at 78 leaves them (78, no agent, the file as it was, the refusal and a
  `WARNING:` in the state directory's log), and `inflightlink`, the same with an in-flight marker a
  dead pass left (78, the file as it was, the tripwire saying the log was moved), each with the
  runner warning about its `RUN_LOCK_WAIT` before the lock is held, a line only the check before
  the lock keeps out of the link; for the
  retention runner, a tripwire and its log a link to a file outside (78, the file as it was, the
  refusal and a `WARNING:` in `vault-retention.uncontained.log`, and the `WARNING:` exactly once in
  its printed lines), again with no temporary folder to be had and a lock warning logged before
  the lock is held (that line not written through the link either, and its printed line saying it
  could keep no copy of its lines and naming that log), and `marker`, the same with a dead pass's
  in-flight marker in place of the tripwire (78, the file as it was, the lines and a `WARNING:` in
  that log, and the `WARNING:` once in its printed lines); for each runner, its log made a link to
  a file outside while it waited for the run lock, which a stand-in owner held, not aged, with a
  tripwire in the vault and a `RUN_LOCK_WAIT` the runner warns about as it starts to wait, which
  shows the run is past its first check (78, the file as it was, the refusal and a `WARNING:` in
  the state directory's log); `sigtrap`, the links made by the stand-in in its own TERM handler,
  so only once the runner stops the tree (the file as it was, the tripwire saying the log was
  moved); `sigrmdir`, the stand-in removing the runner's folder, sending its runner TERM and
  staying (143, the stand-in stopped all the same, the leg first checking that `ps` shows the
  suite's own shell); `tmplink`, a link to a file outside at the name the tripwire's copy used to
  take from the runner's pid, then TERM (the file as it was, the vault's tripwire a file);
  `twdirlink`, a link to a folder at the tripwire's own name, then TERM (nothing moved into that
  folder, the vault's tripwire a file); `sigtwfail`, folders where both copies of the tripwire
  go, then TERM (143, the `TRIPWIRE-ERROR:` line with its no-git sentence, the in-flight marker
  kept); `logdir`, folders at both logs' names, then the folder
  removed (78, the lines and a `WARNING:` in the state directory's log, the tripwire saying so);
  `logsdirlink`, `logsfile` and `claudelink`, `.claude/logs` moved and a link to it in its place,
  `.claude/logs` a file, and `.claude` a link to a copy of itself (78, the lines in the state
  directory's log, only the state directory's tripwire, nothing written through a link);
  `backuplink` and `backupnone`, a copy of the pre-pass backup that succeeds leaving a link, or
  nothing, at its name (exit 1 with the `ERROR:` line, no agent, nothing left there); and
  `backupseed`, a link to a file outside already at the backup's name, in a state directory made
  before the run (the pass ends 0, the file as it was). `sigdirlink` now also needs nothing of the
  stop recorded through the link at the folder, and `sigterm` its lines in the vault's log and no
  moved-log note, a control that the log is not moved when nothing is a link. Ten unit rows hold
  `log_outside_links` with `.claude/logs` a file and `LOG_MOVED_NOTE` exported before the library
  loads (cleared at load, the log moved once, a second call changing nothing, one `WARNING:` naming
  the vault's log); `note_tripwire` with `.claude/logs` a link, in one row with a tripwire file
  where the link points and in one without (the note in the state directory's copy only, and
  nothing written through the link; each row first checks that the link was made);
  `mark_inflight` with a link at `runner-inflight.tmp.<pid>` (the vault's marker a file, the file
  the link named as it was); `write_vault_copy` with no `mktemp` and a link at
  `runner-tripwire.tmp.<pid>` (the copy a file, the file the link named as it was), and with no
  `mktemp` and a link to `/dev/null` already at the name `$RANDOM` gives, seeded (refused, nothing
  at the copy's name), each first checking that its `mktemp` stand-in took; with a link to a
  folder at the copy's name that `rm` cannot remove (an `rm` stand-in that removes nothing:
  refused, nothing moved into the folder); with no `mktemp` and a link put at the `$RANDOM` name
  between the check and the write, by a DEBUG trap the write's subshell inherits (refused, the
  file the link named as it was); and, with no copy of
  the tripwire writable, `snap_untrusted`, and `tripwire_check` with a dead pass's marker (each
  70, the `TRIPWIRE-ERROR:` line saying to run no git command in the vault before the steering
  surfaces have been checked). Of the legs and rows named from `twlink` on, these run on Windows:
  `logdir`, both runners' `backupnone` and `sigtwfail`, `sigterm`'s new requirements, the
  `log_outside_links` row and the two `TRIPWIRE-ERROR:` rows; the rest run off Windows only.
  The legs that end 78 because the runner's folder changed, with a tripwire in the vault, also need
  the `UNVERIFIED:` line to say that no git command is run in the vault before the steering surfaces
  are checked, and their tripwire, that of every signal leg that writes one and that of the
  `inflight` leg now need the advice: git that starts on its own, the
  comparison without git with `--no-dereference` (where a backup is there), the line on a `.git`
  deeper in the vault, the line on links in `.claude/logs` or at `.claude`, and the first
  `git -c core.fsmonitor=false` status. Of the other 78 legs, `logsdirlink`, `logsfile` and
  `claudelink` need the no-git sentence in the state directory's tripwire, the only copy written,
  but not the advice, `inflightlink` needs neither, and `twlink` refuses a tripwire the suite wrote,
  so neither applies. The first kind also need the tripwire to say that the runner's folder for the
  pass is kept for the review, naming that folder, and the folder still there with its steering
  backup in it once the runner has exited, unless the leg removed it itself; `logsdirlink`,
  `logsfile` and `claudelink`, whose legs remove it, need the sentence and the name. `sigterm`
  needs each runner's run output kept in the state directory, its stand-in first printing a line
  and seeing it in `run`. The promotion runner takes the `rmdir`, `rmslow`, `hooks`,
  `dirlink`, `runlink`, `rmstall`, `cksum`, `badname`, `loglink`, `sigterm`, `sigrunlink`,
  `sigdirlink`, `backupfail`, `sigtrap`, `sigrmdir`, `sigtwfail`, `twlink`, `inflightlink`,
  `backuplink`, `backupnone` and `backupseed` legs. Each new runner leg was seen failing against
  1.4.1's code on its own assertion, and so were `sigdirlink`'s new need, both `note_tripwire`
  rows, `mark_inflight`'s row and `tripwire_check`'s `TRIPWIRE-ERROR:` row (70, the line without
  that sentence), except `logdir`, `logsdirlink`, `logsfile` and `claudelink`, which reach 78
  through the folder check 1.4.1 lacks, so they say nothing about 1.4.1's log (a write through a
  link at `.claude` or `.claude/logs` is reasoned for 1.4.1); the `log_outside_links` row,
  `snap_untrusted`'s `TRIPWIRE-ERROR:` row and the four `write_vault_copy` rows, whose functions
  1.4.1 lacks, were seen failing against mutants of this release. So were the kept-folder
  requirement (with `on_exit` removing the folder, or only its steering backup, in either runner,
  and with the sentence changed or naming another folder), a promise 1.4.1 does not make, and
  `sigterm`'s run output (with either runner's signal path keeping none), which until now only the
  dream runner's legs asserted.
  `state-shown` covers all three forms of the tripwire refusal (a tripwire in the vault only, a
  tripwire file in the state directory, and a folder where the state directory's copy goes) with a
  state directory named with a line break and an escape (off Windows); and `git-dir-pass`'s
  retention leg needs the run's move of an aged journal committed in the vault with its
  `Vault-Pass: retention` trailer. Eleven
  existing comparisons of the settings file's exact bytes now expect the new line, and two existing
  controls, `mem-override-mixed-release` and `mem-override-settings-space`, now set
  `SNAP_SEALS=sealed` after loading the library, which takes them past `run_agent`'s new refusal.

### Adopting this

1. **Take `.claude/scripts/lib/runner-common.sh`, `dream-pass.sh`, `promotion-pass.sh` and
   `vault-retention.sh` together.** With the 1.4.2 library and 1.4.1's dream or promotion runner,
   every pass, in either mode, exits 1 before its agent starts, with no tripwire, and the run log
   (`.claude/logs/dream-agent.run.log` or `promotion-agent.run.log`) says `no record of the
   runner's folder for the pass was taken before the agent started`; in claude mode the memory
   override is written first. 1.4.1's retention runner runs with the 1.4.2 library, and gets
   neither its refusals nor its `TMPDIR` rule. With 1.4.1's library and a 1.4.2 runner, every runner
   exits 1 before its agent, with `git_env_warning: command not found` and `vault_root_spelling_ok:
   command not found` on its stderr, not in its log. (All measured on Linux, for each runner and
   mode, with 1.4.1's files.)
2. **Nothing to configure for most vaults.** A vault whose `.claude` or `.claude/logs` is a link,
   or does not list as `drwx`, reads step 8 first; a command-mode schedule reads step 9.
3. **A runner refuses to start while the vault's path, on Windows or with a `cygpath` on `PATH`,
   holds a part ending in a dot, a colon that is not a drive letter's, or a last part ending in a
   space.** The log says `ERROR: the vault, …, is spelled with a part that ends in a dot`. Rename the
   folder, or reach the vault through a path with none of these. The `.cmd` wrappers cannot reach
   such a vault (reasoned); a Git Bash prompt can.
4. **A runner refuses to start while its temporary folder is not an absolute path, or, on Windows
   or wherever a `cygpath` is found on `PATH`, holds a colon that is not a drive letter's.** The log
   says `is not an absolute path, so it was made inside the vault` or `is spelled with a colon that
   is not a drive letter's`. Point `TMPDIR` at an absolute folder outside the vault, or leave it
   unset. The retention runner uses `TMPDIR` only when it starts with `/` (otherwise `/tmp`, now for
   its temporary files too), so it cannot meet the first line through `TMPDIR`. It now refuses with
   `could not create a temporary directory` (exit 1) when neither an absolute `TMPDIR` nor `/tmp`
   can hold its folder, where 1.4.1 fell back to a plain `mktemp -d`; make one of them writable.
5. **A pass whose runner's folder changed while the agent ran now exits 78**, with `UNVERIFIED: the
   runner's own folder for the pass, …, was changed while the pass ran`. Nothing was moved or
   restored, so `.git/config`, `.git/hooks` and `.obsidian/` may still hold what the pass planted
   (reasoned). Until you have reviewed the vault, do not open it in Obsidian or an agent session,
   and run no git command in it before the steering surfaces have been checked, git that starts on
   its own included: a shell prompt that shows git state, or an editor with git integration. First
   copy the pre-pass backup in the state directory, `inflight-backup.tar`, because the next pass
   replaces it. Compare the steering surfaces, those three among them, with it without git: unpack
   the copy into an empty folder with `tar -xf`, compare that folder with the vault with `diff -r`
   (with `--no-dereference` where your `diff` has it, so a link is compared rather than followed),
   and put back what differs. When the line says no backup was made, check them by hand. Where
   `.git` is a file (a linked worktree), the git folder it names is outside the vault and outside
   the backup, so check its config and hooks by hand as well. A `.git` deeper in the vault is a
   steering surface too, and `diff -r` shows a new one only as a new folder above it: list every
   `.git` with `find . -name .git`, and check the config and hooks of any you did not make. A link
   in `.claude/logs`, or `.claude` itself as a link, is in neither the backup nor git: list them
   with `find .claude -type l`, and remove any you did not make once you have checked what it
   names. Then review the rest of
   the vault; where it is a git repository, start with
   `git -c core.fsmonitor=false --no-pager status --ignore-submodules=all`, which starts no
   fsmonitor command or pager and stays out of repositories nested in it. The folder named in the
   line is kept for the review. Last, delete the tripwire as for any other. When no tripwire could
   be written the exit is 70 instead, with a `TRIPWIRE-ERROR:` line in place of the `UNVERIFIED:`
   one and the in-flight marker kept; the vault is as unrestored as at 78, so review it the same
   way, because the only advice that line gives, as do the ones a signal before containment and a
   run that finds a dead pass's marker log when they cannot write the tripwire, is "Treat the vault
   as unverified, and run no git command in it before the steering surfaces have been checked." A
   tripwire set by a signal before containment (the log says
   `INTERRUPTED before containment. Tripwire set.`), or from an in-flight marker a pass that died
   left, now says "Nothing was moved or restored, because containment did not run." and gives the
   same advice: follow it before any git command. After a signal before containment, at 78, and on
   a later run that finds the tripwire or the passes' in-flight marker (`runner-inflight`), when the
   vault's log, `.claude` or `.claude/logs` is a symbolic link, `.claude/logs` is not a folder, or
   the log is
   there and not a file, the rest of the run's lines are in `dream-pass.uncontained.log`,
   `promotion-pass.uncontained.log` or `vault-retention.uncontained.log` in the state directory. A
   hard link or a FIFO at a log or at `dream-pass.git-state.txt`, and a symbolic link containment
   cannot move, are still open and carried to a later release (see Security); keep command-mode
   passes without a shell, with no hook running and, where the harness itself can run git (assume
   any can), unable to write the vault's `.git` or, with the commit gate on, its `.claude/`, as
   `docs/setup.md` and step 9 say. A later run checks before it takes the run lock and again once it
   holds it. The lines any runner logs before its first check (a setting's warning, the
   state-directory error, the `WARNING:` naming the git variables it cleared, or the `ERROR:`
   refusing the vault's spelling) still go to the vault's log path, and so do those a dream or
   promotion run, or a retention run that could keep no copy of its lines or was stopped while
   waiting, logs while it waits for the lock, unless the first check already moved the log. A runner
   that cannot record its folder before the agent starts exits 1 with
   `the runner could not record its folder for the pass`, and the line names the six causes: the
   folder missing or a link, a name in it outside letters, digits, dot, underscore and hyphen, a
   file it could not checksum, a folder in it that could not be listed, no `sha256sum`, `shasum` or
   `cksum` found, or a record that came out empty. Find what wrote into the runner's folder, put
   `sha256sum` or `shasum` on the task's `PATH`, and point `TMPDIR` at a folder only this account
   can change. A runner that finds no `sha256sum` or `shasum` logs a `WARNING:` and checks the
   folder with `cksum`. A runner that cannot copy the pre-pass backup to the state directory exits 1
   with `could not copy the pre-pass backup of the steering surfaces to the state directory`, before
   the in-flight marker and the agent: free space there, or remove what is at the path the line
   names once you have checked that it holds nothing you still need.
6. **Hooks are off in claude-mode passes.** That includes plugins' hooks and the vault's own
   (measured on 2.1.301), and the account's own user-level hooks, any guard hook among them
   (reasoned: the probe held none, nor any in an agent's or a skill's frontmatter, so do not count
   on a user-level guard hook running in a pass, or on its being off): the agent no longer gets
   `vault-lint.sh`'s advice after each write (the runner still checks the notes a pass wrote with
   `vault-check.sh` before committing them), and no compaction stub is written during a pass. Hooks
   from managed settings still run (measured on an earlier version), and so do MCP servers
   (reasoned). Command mode is unchanged: a
   wrapper that starts Claude Code gets neither the memory override nor the hook switch.
7. **Settings a parent git passed down with `-c` (in `GIT_CONFIG_PARAMETERS`), and those set
   through `GIT_CONFIG_COUNT`, no longer reach a pass, `safe.directory` among them**; put such a
   setting in the account's global git configuration. A `git` wrapper on `PATH` that adds `-c` to
   every call is not affected. A vault git reached only through `GIT_DIR`, with no `.git` entry of
   its own, now reads as no repository: dream and promotion passes run without committing, and the
   retention runner refuses (reasoned). A `.git` file in the vault naming its git directory
   (`gitdir: <path>`, with no part ending in a dot) would let git find it (reasoned). The runner's
   `WARNING:` names the variables it cleared. A command-mode wrapper no longer inherits git's
   per-repository variables or the MSYS switches (`MSYS_NO_PATHCONV`, `MSYS2_ARG_CONV_EXCL`,
   `MSYS2_ENV_CONV_EXCL`), because the library clears them as it loads; a wrapper that needs one
   sets it itself.
8. **`/resume`**: take both copies of `.claude/skills/resume/SKILL.md` (`.claude/` and `.agents/`)
   together, as the control suite requires them byte-identical.
   **If your `.claude` or `.claude/logs` is a link** (to keep the logs out of a sync, for example),
   **or does not list as `drwx`**, `/resume` now stops at its first step on every run,
   and so does an agent that follows `AGENTS.md` in an interactive session, because the runners
   may then write their tripwire to the state directory only. Look for `runner-tripwire` in the
   state directory yourself before you start a session there, without running any of the vault's
   scripts: the state directory is a folder under `claude-memory-vault/` in the account's state
   folder, `VAULT_STATE_DIR` when you set it, or, when neither can be used,
   `claude-memory-vault-state-<id>` under `TMPDIR` or `/tmp` (`docs/reference.md` §4.3), so
   `ls <state folder>/claude-memory-vault/*/runner-tripwire`,
   `ls "<the VAULT_STATE_DIR the scheduled task sets>/runner-tripwire"` or
   `ls "${TMPDIR:-/tmp}"/claude-memory-vault-state-*/runner-tripwire` (the scheduler's `TMPDIR`)
   finds it (the globs list every vault's folder). Clear one as for any other. Making the folder a
   real one that lists as `drwx` afterwards (for example with `chmod u+rwx`) stops `/resume`
   stopping, but does not show a tripwire set before. A vault whose `.claude` is a link, or whose
   `.claude/logs` is a link to outside `.claude`, also fails the check in
   `docs/harnesses/README.md`, "No vault hook in a scheduled pass", that a command-mode schedule
   needs (step 9), until the folder is a real one.
9. **A command-mode wrapper built from the Codex, Copilot, Cursor, Hermes or OpenCode guide** may
   have left the promotion pass a shell, because those guides took it away for the dream pass
   only. Take it away for both passes, as `docs/setup.md` asks: the Codex guide's wrapper now
   gives both passes its profile with the shell tool off, and the OpenCode guide's wrapper selects
   the agents `vault-dream` and `vault-promotion`: define both, with `bash` and `webfetch` denied,
   deny any other tool an agent lists that can run a command or reach the web, and run the guide's
   check that each refuses a shell command with no fallback warning, before you take it. Keep
   each pass's tools writing only inside the vault. **Any command-mode wrapper**, from any guide,
   must also run with no hook, because a pass can change the script a hook runs and get a shell
   through it (reasoned); keep the wrapper, the container definition and every file they name
   outside the vault and every folder a pass can write, because the runner starts what
   `VAULT_AGENT_CMD` names outside every sandbox (`docs/setup.md` §8). Remove
   `VAULT_ALLOW_UNENFORCED_TOOLS=1` from the scheduled task (or disable the task), follow your
   harness's guide, and set it again only once the check in `docs/harnesses/README.md`, "No vault
   hook in a scheduled pass", passes, including its new step that confirms, by their resolved paths,
   that the wrapper, the container definition, the switch file and the files they rest on, the home
   folders of the account the runner runs as (the one the schedule's environment names and the
   account's own, where they differ; on a switch route, the harness's too, the one the wrapper names
   among them), and every file of the class `docs/setup.md` names in its `UNVERIFIED`
   troubleshooting row that the runner or the harness reads at the per-user or the system level, or
   place named for one (in a container, outside the vault's mount too, with no other mount of a
   folder or file of the vault at or above them, the README's step 5 saying which), lie outside the
   vault and the copy (one inside, by any of its names, fails the check, and so does a folder this
   check requires outside both, or on a switch route a folder that holds the switch file or the
   wrapper, that holds the source of a mount in the host's own list from outside both whose target
   lies below the vault's or the copy's own folder), each file with a single name (a link count of
   1, read by a count first seen to read 2 on a file given a second name for the purpose in a
   scratch folder outside the vault and the copy, on the file system that holds the file read, then
   removed, else the step not verified) or each of its names, as many as its count, found outside
   both, and no file or folder among them at or under a folder or file of the vault mounted
   elsewhere on the host, nor at or under the source of a mount
   from outside both into the vault or the copy, by the host's own list of mounts read as the
   README's step 5 says (each source and target spelled as an absolute path on the host, a source
   another listed mount also shows spelled through that mount as well, the list seen to show the
   mount that holds the vault, and a source spelled through another mount or on a share this host
   serves seen to show what its target shows; a list of mounts that cannot be read or does not show
   the vault's, a source that cannot be spelled or seen that way, or a pass-through file system,
   such as an overlay, not a bind mount or a share, mounted below the vault's or the copy's own
   folder leaving the step not verified), once a path inside the copy and one inside the vault have
   each read as inside, each spelled every way the paths compared reach the check, whether a file or
   a link's target spells them so (a short 8.3 name, another letter case, a substituted or mapped
   drive, a second path the host gives a folder above the vault or the copy, as WSL does for the
   distribution's root by default), unless the resolver used is seen, on that host, to turn each
   such spelling of the vault's and the copy's paths into the one compared, that the host's own list
   shows no mount at or under the vault's or the copy's `.git` or `.claude/`, nor any whose source
   lies there and whose target lies elsewhere in either (on a switch route, one whose target lies
   outside both leaving the step not verified), nor a mount of a folder or file of either at or
   under a copy outside both that the definition mounts read-only, and that no link below their
   `.git` or `.claude/` leads outside the one it lies below (the links listed only once the listing
   has shown control links made for the purpose in the copy's `.git` and `.claude/`, each to a
   scratch folder outside both holding a file and then removed by its own name, never by a path
   ending in `/` or `\`, a listing that does not show every one of them, or that cannot be made,
   leaving the step not verified, and on Windows a symbolic link, where the account cannot make one,
   stated open), that the vault's `.git` and `.claude/` on every route, and in a container each
   other name in the vault that the mounts cover (the harness's own folder, the
   `.claude/settings.json` and any `.claude/settings.local.json` the container rule mounts over,
   `opencode.json`, `.env`, and the Pi guide's `.env`, `.env.*` and `secrets/` at any depth), are
   folders or files, not links, and, where files, have a single name (a link count of 1), each
   failing the check where it does not, read in the vault by a link test first seen to show links
   made for the purpose in the copy, to a scratch folder outside both holding a file and to that
   file, as links (then removed, each by its own name, never by a path ending in `/` or `\`), and by
   a link count first seen to read 2 on a file given a second name for the purpose in a scratch
   folder outside the vault and the copy, on the file system that holds the name read, a kind of
   link the account cannot make stated open (where the vault's `.git` is a file, not a link, the
   folder it names, and any shared folder that one names, standing in its place and lying outside
   both, and, on a switch route, a vault whose `.git` is such a file leaving the step not verified;
   a link at a folder above one of the Pi guide's names not looked for, reasoned and carried; a
   second name for any other file under the vault's `.git`, or the folder a `.git` file names, or
   its `.claude/` not looked for, reasoned and carried, since a clone made from the vault on the
   same disk shares the object files under `.git` with it by hard links and in a container a pass
   cannot give a file under the read-only mounts a second name through them (each measured; on a
   switch route that rests on the sandbox), so what stays open is a second name made outside a pass
   and, on a switch route, one the sandbox would let a pass make, which the check does not sample),
   that the harness runs as a user other than the superuser (on Windows, not run elevated), and, on
   the scratch copy, once step 1's canary and the marker in the copy's `.git/` are seen from where
   the harness runs, and the marker absent from the vault (else not verified until they are, a
   marker found in the vault removed, nothing of the copy removed, now or later, but a link,
   junction, mount or drive made for it, each as the README's step 1 says, since one marker cannot
   show which of the copy's folders are the vault's, the known files seen, a `hook-canary` looked
   for where the marker is looked for and the vault looked at by hand, without git, for the rest of
   what steps 1 to 4 wrote into the copy (among them a canary in place of one of the vault's hook
   scripts, which the known files cannot show, step 4's probe, and what its passes wrote), any of
   them found failing the check, and in either case, after step 6's remedy where it fails, the check
   sent back to step 1 on a copy at another path), that writes into `.git` and `.claude/` are
   refused, and, in a container, from the definition, that each run starts a new container, which
   the runtime removes at exit, and that the definition names every mount the README's rule and the
   guide require; from the container runtime's own listing, that every mount over or inside the
   vault but the vault's own, every mount of a file the wrapper or a switch rests on, and every
   mount over a hook or settings file a harness reads from the container's home, is
   read-only, that any other writable mount is discarded at exit, never a folder or volume kept
   between runs, and that no mount of a folder or file of the vault, the vault's own and those over
   or inside it apart, lies at, above or inside the home folder of the harness's user (the README's
   step 5 says which); from a shell opened in the container as that user, that its home folder lies
   outside the vault's mount, that each hook or settings file the guide mounts in that home, and
   each folder above it up to the home folder, that folder included, is a file or folder in the
   container, not a link, by a link test first seen to show links made for the purpose in the
   container's own filesystem, to a folder and to a file, and that a write to each such file is
   refused; and from that shell's own list of mounts, once it shows the definition's read-only
   `.git` mount with the vault's `.git` (in the check's run, the copy's) as its source, that every
   mount at or under one that must be read-only is read-only too, and that none of them, the `.git`
   and `.claude/` mounts apart where their sources are the vault's own (in the check's run, the
   copy's), has a folder or file of the vault or of the copy, or a folder that holds either, as its
   source (a source read as a file system and a path within it, those of the vault, the copy and any
   folder of either located from the host's own list, and the step not verified where that cannot be
   told). The Codex profile gains `hooks = false` (and the wrapper never passes
   `--dangerously-bypass-hook-trust`); the Gemini CLI guide sets `hooksConfig.enabled` to false in a
   settings file outside the vault, in a folder the sandbox does not let a pass write; for both,
   whether the sandbox leaves the vault's `.git` writable to a pass, or, with the commit gate on,
   its `.claude/`, or the folders that hold that profile or settings file and the wrapper, or the
   home folders of the accounts the runner and the harness run as (those the schedule's environment
   and the wrapper name as homes, and the accounts' own), or, for Gemini CLI, `~/.gemini/`, is still
   to check: that step confirms part of it through each of the harness's own tools for creating
   files, a new file in each folder, and where it does not confirm all of them refused, or the
   sandbox's documentation or profile opens to a pass's writes any file or folder under those home
   folders outside the vault and the copy, or does not say which it opens, use the README's
   container; files of that class that lie outside the vault and those home folders, at the per-user
   level or the system level, are not sampled, and rest on the sandbox's documentation and the
   account's own permissions (reasoned; carried). Every container schedule mounts the vault's `.git`
   read-only, and `.claude/` read-only from the vault's own folder, with its `settings.json`, and
   any `settings.local.json`, mounted over it from copies without their hooks, as the README's
   container rule says. The Copilot, Cursor, Hermes and OpenCode guides keep the hooks out of their
   container (OpenCode mounts all of `.opencode/` and `opencode.json` read-only too), and mount an
   empty file read-only over its `.env` (if the vault has none, create an empty one there yourself
   first); a Cursor schedule also mounts, read-only, files holding no hooks over
   `~/.cursor/hooks.json` and `~/.claude/settings.json` in the container's home, and a Hermes
   schedule over its configuration where the owner mounts it, each of them, and each folder above it
   up to the home folder, that folder included, a file or folder in the container, not a link; a Pi
   schedule mounts `.claude/` and `.git` read-only as well, and
   empty files read-only over its `.env` files (if the vault has no `.env`, create an empty one
   there yourself first), and runs the check with the vault's extension as its positive control; an
   Aider schedule moves `aider-scheduled.conf.yml` outside the vault with absolute `read:` paths,
   takes its new `git: false`, `auto-lint: false`, `git-commit-verify: false` and
   `auto-commits: false` lines, mounts the vault's `.claude/` and `.git` read-only and an empty file
   read-only over its `.env` (if the vault has none, create an empty one there yourself first), and
   runs the guide's check with its `pre-commit` canary, its git-configuration one, and the control
   that turns git back on. For any schedule, keep the vault's `.git` and `.claude/` folders, not
   links (apart from, on the container route, a `.git` file with a single name naming a folder
   outside the vault and the copy). For any container schedule, keep each other name in the vault
   that these mounts cover a folder or file, not a link, and, where a file, with a single name (the
   README's step 5 fails one that is a link or has more than one name), start a new container for
   each run, whose own filesystem is discarded at exit, never one kept between runs, and run the
   harness in it as a user other than the superuser, with that user's home folder outside the
   vault's mount, with no other mount of a folder or file of the vault at, above or inside it (the
   README's step 5 says which; in the definition, the image, or the entrypoint or wrapper that sets
   it): the new container closes only the next run, and within a run the container's own filesystem
   stays writable.
10. The shipped files this release touches: `.claude/scripts/lib/runner-common.sh`,
   `.claude/scripts/dream-pass.sh`, `.claude/scripts/promotion-pass.sh`,
   `.claude/scripts/vault-retention.sh`, `.claude/scripts/run-tests.sh`,
   `.claude/skills/resume/SKILL.md`, `.agents/skills/resume/SKILL.md`, `docs/reference.md`,
   `docs/setup.md`, `docs/agent-onboarding.md`, `docs/harnesses/claude-code.md`,
   `docs/harnesses/README.md`, `docs/harnesses/aider.md`, `docs/harnesses/codex.md`,
   `docs/harnesses/copilot.md`, `docs/harnesses/cursor.md`, `docs/harnesses/gemini-cli.md`,
   `docs/harnesses/hermes.md`, `docs/harnesses/opencode.md`, `docs/harnesses/pi.md`,
   `AGENTS.md`, `.claude/scripts/vault-check.sh` (a comment), besides `VERSION` and
   `CHANGELOG.md`, which move on every release.

## 1.4.1 — 2026-10-13

A security fix for the dream and promotion passes in claude mode. Claude Code's memory folder for
a pass is now pointed inside the vault, where the write fence sees it. On Windows that holds for a
vault on a drive path, and a vault on a `//` network path is refused instead. Measured for the
Write tool on Windows, with ASCII and non-ASCII vault paths; Linux and macOS are unverified. On
Windows, or wherever a `cygpath` is found on `PATH`, every runner, the retention runner included,
also refuses in every mode a temporary folder spelled with a `..` or with a part ending in a dot,
which git there can read as another folder.

### Security

In 1.4.0 a claude-mode pass could write memory **outside the fence**. Claude Code grants the
agent's Write and Edit tools its memory folder: the folder a settings file names as
`autoMemoryDirectory`, or by default one under `~/.claude/projects/` for the vault's path. The
default folder lies outside the vault, and a named one may too. Memory kept there is meant to be
read by later Claude Code sessions, which this release did not measure. The runner's
`CLAUDE_CODE_DISABLE_AUTO_MEMORY=1` does not withdraw the grant, although `docs/reference.md` and
the runner's comments said the pass wrote no memory.

Each claude-mode pass now gets a settings file of the runner's own, passed with `--settings`. It
points the memory folder at `90-auto-memory/.pass-agent/`, inside the vault and inside the fence.
What that covers, and what it does not:

- **A folder the vault's local settings name is no longer granted.** Measured on Windows with a
  probe agent, for an ASCII vault path: a Write to the folder `.claude/settings.local.json` named
  as `autoMemoryDirectory` landed without the runner's file and was refused with it. A folder named
  in the project's `.claude/settings.json` was not measured; a `--settings` file outranks it in
  Claude Code's settings precedence.
- **The default memory folder is no longer granted to a vault on a drive path.** Measured on
  Windows the same way, for an ASCII vault path on a drive, and for one on a drive mapped with
  `net use` to the measuring host's own administrative share (`\\localhost\c$`), started through
  `dream-pass.cmd`: a Write there landed without the runner's file and was refused with it.
- **A vault on a `//` network path is refused, because the file does not protect it.** For a vault
  reached as `//localhost/c$/...` (the measuring host's own administrative share) or
  `//wsl.localhost/...` and started from Git Bash, Claude Code 2.1.289 and 2.1.292 ignored the
  runner's file: a Write to the default memory folder landed with it as without it (measured; a
  share on another server is unmeasured, and refused all the same). On Windows the runner now
  accepts only a drive path for the vault and for its settings file, and refuses any other with
  exit 1. The `.cmd` wrappers could not
  start such a vault before either. A mapped drive was measured for one mapping only, to the
  measuring host's own administrative share; a drive mapped to another server is unmeasured, and
  for the vault, any other drive letter whose target is a network path (DFS, WebDAV, a local link
  to a share, `subst` onto one, a drive mapped to `\\wsl.localhost\...`) is accepted too and
  unmeasured.
- **A vault path that is not ASCII is converted faithfully.** On Windows the runner converts the
  vault's path, and the settings file's, with Git Bash's `cygpath`. Under the runners' `LC_ALL=C`
  that cuts a path at its first character outside the ANSI code page and turns `é` into one invalid
  byte, so the file would name a folder outside the vault, and a Write there landed (measured). The
  conversions now run under a UTF-8 locale, and the pass refuses unless each converted path names,
  converted back, the folder or file it came from. Measured with real Claude Code for vaults under
  a folder named in Cyrillic and one holding a Git Bash `"` (2.1.287, 2.1.289, 2.1.292, 2.1.295 and
  2.1.296), and, in one run on 2.1.287 against an earlier build, one named `José`: a Write to the
  folder the C-locale conversion named landed with that conversion's file and was refused with the
  new one.
- **A memory folder named in your user settings is unmeasured.** Measuring it would have meant
  editing someone's user settings. The fix rests on settings precedence there too: a `--settings`
  file outranks user settings.
- **Managed settings are outside this fix and unmeasured.** Claude Code ranks them above
  `--settings`, so a memory folder set there would not be overridden.
- **An agent definition's own `memory:` key is outside this fix and unmeasured.** The template's
  agents set none.
- **Edit is unmeasured.** Only the Write tool was probed under the runner's file. Edit is granted
  the same folder by the same setting.
- **An empty or invalid settings file fails open in Claude Code.** Claude Code 2.1.287 reads one as
  if there were none, with exit 0 and nothing on stderr, and grants the folders outside the vault
  again (measured; not re-run after 2.1.287). The runner reads its file back byte for byte before it
  starts the agent and refuses on any difference, but a change made between that read and Claude
  Code's is not seen, nor one Claude Code might read later in the pass (whether it re-reads the file
  is unmeasured). So the file is not kept in the state directory, which may be shared or, on
  Windows, take its parent's permissions: it is written, by its resolved path, in the runner's own
  folder for the pass, which must pass the checks the state directory gets and an identity check of
  its own, which only the runner's account can enter on Linux and macOS, and which on Windows
  carries the temporary folder's permissions, under the per-user default the account's, SYSTEM's and
  Administrators' (measured). Whoever can change `TMPDIR`, a folder above it or what lies under it
  (another account that owns a folder above it, or can write one through a group or an access
  control list, is not refused) could already change what the pass keeps in that folder since 1.4.0:
  its snapshots, its steering backup, which is restored into the vault on containment, and, in a git
  vault, the folder git takes hooks from. The settings file adds one there whose hooks Claude Code
  would run as your account at every claude-mode pass (a settings file can name hooks; not probed
  here), whether or not the vault is a git repository.
- **The settings file goes in the folder `mktemp -d` made, however `TMPDIR` is spelled through
  links, and on Windows a temporary folder spelled with a `..` or with a part ending in a dot is
  refused before git runs.** An earlier build of this release resolved the folder above it with a
  logical `cd`, which takes a `..` after a link as text. With `TMPDIR` spelled `<folder>/<link>/..`
  it named a folder `mktemp` never made, so the pass was refused as if its folder had gone (measured
  on Linux, and in Git Bash through a junction), and where a folder of that name had been made
  beforehand in the link's own folder it checked that folder instead and wrote the settings file
  there (measured on Linux; in Git Bash such a pass ran on to the commit). The folder above is now
  resolved as `mktemp` resolves it (`cd -P`), and the pass is refused when the path so resolved is
  not the folder as given, compared by file identity. That covers the settings file only: the
  snapshots, the steering backup and git's hooks folder are still reached through `TMPDIR` as
  spelled, as in 1.4.0. On Windows git reads that spelling as text, so with a `..` after a junction
  in Git Bash's `/c/...` spelling it took its hooks folder and the commit message from a folder of
  the textual name, and the journal commit failed (exit 4): a `pre-commit` hook placed in a folder
  of that name ran (measured in Git Bash, with a stand-in agent, on 1.4.0 and on earlier builds of
  this release, `53b728b` and `753e1f9`), and so did a `post-index-change` hook, at the pass's first
  `git status` (measured on 1.4.0, and on `b4d1344`, which refused such a pass in claude mode only,
  after that `git status`). In the `C:/...` spelling Win32 reduces the `..` for `mktemp` as well,
  and the two agreed (measured). Win32 also drops the dot that ends a part, so with `TMPDIR` spelled
  `<folder>/x.` git looked for its hooks in `<folder>/x` (measured in Git Bash on 1.4.0 and
  `b4d1344`; spawning the hooks placed there failed, and so did the commit). The `C:/...` spelling
  does not help there: `mktemp` keeps the dot in it too, and git, given that spelling, looked for a
  hook in `<folder>/x` and not in the folder `mktemp` made (measured in Git Bash with git alone). On
  Windows (and wherever a `cygpath` is found on `PATH`, as for the override) the dream, promotion
  and retention runners now refuse a temporary folder spelled with a `..` or with a part ending in a
  dot, in either spelling, right after `mktemp` makes the folder git is given, before their first
  git call, in every mode, command mode included (measured in Git Bash: for a dream pass with a
  stand-in agent; and with the suite's twin, on the measuring host and on CI's windows-latest, for
  a `..` with the dream and promotion runners in claude and command mode and the retention runner,
  for a part ending in a dot with the dream runner in claude mode only, and through the check
  itself for 18 spellings; the twin records no git call naming the folder before the refusal. That
  no hook placed there ran tells this release from earlier builds for the dream and promotion
  runners' `..`, where an earlier build ran them, and not for the retention runner or a part ending
  in a dot, where the earlier builds measured ran none either). The retention runner takes `TMPDIR`
  only when it starts with `/`, so for a `C:/...` spelling it makes its folder under `/tmp`
  instead, as in 1.4.0, and has nothing to refuse unless no folder can be made under `/tmp` either
  (reasoned from the code).
  A part that is `.` alone is not refused: Win32 and Git Bash both read it as the folder it is in
  (reasoned). Claude Code itself keeps the dot: handed `--settings <folder>/x./s.json`, 2.1.296 read
  that file, not `<folder>/x/s.json` (measured); its memory folder is reached the same way
  (reasoned; not measured for the Write tool).
- **Linux and macOS are unverified.** No Claude Code run has measured the grant on either. There the
  runner refuses a vault or settings-file path that does not come back byte for byte when `iconv`
  converts it from UTF-8 to UTF-16LE and back, which Claude Code could read as another folder:
  invalid bytes, surrogates, overlong forms, code points above U+10FFFF and 5- and 6-byte forms. An
  earlier build's one-way check, to UTF-16LE, was measured refusing such vault names on Linux (glibc
  2.43) with a stand-in agent; the round trip, for the vault's path and the settings file's, is held
  by the suite's twins on CI's Linux and macOS jobs. glibc 2.43's conversion to UTF-8, which an
  earlier build of this release used, let code points above U+10FFFF and 5- and 6-byte forms
  through (on CI's ubuntu-latest the one form its job asks about, a code point above U+10FFFF, went
  through too), and macOS's `iconv`, under the C locale the runners set, takes them to UTF-16LE
  without an error (measured on CI), which is why the result must also convert back.
- **Measured on Claude Code 2.1.284 (a named folder), 2.1.285 and 2.1.287 (a named folder and the
  default one, and on 2.1.287 the non-ASCII paths), 2.1.289 (the named and default folders,
  the Cyrillic and `"` vaults, glob and trailing-dot names, a drive root (on an earlier build of
  this release), a drive mapped to the host's own administrative share, and the network paths it
  does not honour), 2.1.292 (the named and default folders, the Cyrillic and `"` vaults, glob and
  trailing-dot names, that mapped drive and the network paths, on an earlier build of this
  release), 2.1.293 (starting with a settings file under a non-ASCII temporary folder, on that
  build), 2.1.295 (the named and default folders, the Cyrillic and `"` vaults and starting with
  a settings file under a Cyrillic `TMPDIR`, on the earlier build `53b728b`), and 2.1.296 (the
  same, with this release's runner, and which file a `--settings` path through a folder ending in a
  dot names, Claude Code started on its own).** No other version was measured.
- **Memory only.** A folder a settings file grants through `additionalDirectories` stays outside
  the fence, as in 1.4.0.

### Changed

- **Both runners write `pass-settings.json` into their own folder for the pass before a claude-mode
  pass**, the one each already makes with `mktemp -d` for its snapshots, under `TMPDIR` or `/tmp`
  (on macOS in the per-user temporary folder, where Apple's `mktemp` makes it even when `TMPDIR`
  names another folder, measured on CI), and removes when the pass ends. They start the agent with
  `--settings <that file>` just before `--disallowedTools`, the file named by its folder's resolved
  path, the folder above it resolved as `mktemp -d` resolves it (`cd -P`), so a link in `TMPDIR`'s
  spelling, or a `..` after one, cannot be pointed elsewhere after the checks. The file holds one
  key, `autoMemoryDirectory`. On Linux and macOS it is written readable by the runner's account
  only, whatever the umask, in a folder only that account can enter, because a settings file can
  name hooks Claude Code runs; on Windows it carries the temporary folder's permissions. The folder
  gets the state directory's checks first, and a check that it is not inside the vault by file
  identity (Adopting 15). A `pass-settings.json` that an earlier build of this release left in the
  state directory is removed by the next claude-mode pass whose folder passes its checks, just
  before the check for names planted there. The runner never creates `.pass-agent/` itself. Command
  mode is unchanged, apart from `AGENT_SETTINGS_FILE` being unset when the runners' library loads
  and, on Windows or wherever a `cygpath` is found on `PATH`, the refusal of a temporary folder
  spelled with a `..` or a part ending in a dot (next item).
- **On Windows the dream, promotion and retention runners refuse a temporary folder spelled with a
  `..` or with a part ending in a dot**, in every mode, with exit 1 and an `ERROR:` line saying
  `is spelled with .. or with a part that ends in a dot`, right after each makes the folder git is
  given and before its first git call, because git there would read that spelling as another folder
  (Security). The override checks it again for any other caller. Elsewhere the runners are
  unchanged by it, unless a `cygpath` is found on `PATH`, which makes every runner treat the
  platform as Windows here, as the override does.
- **A claude-mode pass now needs `cmp`, and `iconv` for a vault or settings-file path with a byte
  outside printable ASCII.** It reads the file back with the first and checks the path with the
  second, and refuses to start without them. Git for Windows and macOS ship both.
- **A memory Write the agent makes during a pass lands inside the vault**, in
  `90-auto-memory/.pass-agent/`, and one aimed at the folder the vault's local settings name or at
  the default folder is refused (measured for Write on Windows, for a vault on a drive path; the
  Security section lists what is not covered). `90-auto-memory/` is a steering surface, so the
  fence contains a write there and sets the tripwire, as for any other write under
  `90-auto-memory/`. In 1.4.0 a write to a memory folder outside the vault landed there unseen.
- **A claude-mode pass refuses to start, with exit 1 and an `ERROR:` line, when**:
  - `90-auto-memory/.pass-agent/` holds anything but a regular `.DS_Store` file, or cannot be
    listed. A hidden file, an empty folder, a `.DS_Store` beside another entry, and a `.DS_Store`
    that is a link, a FIFO or has a second hard link all count. What the folder holds could be read
    into the pass as memory, and a linked file could let a write leave the vault.
  - `90-auto-memory` or `.pass-agent` is a symlink or junction. The fence sees a folder link that
    was there before the pass only as a link, so writes through it would leave the vault unseen.
  - `90-auto-memory` or `.pass-agent` is not a folder, so the memory folder cannot be made there.
  - The vault's path holds a `"`, a `\` or a control character, which the settings file cannot
    carry. On Windows, Git Bash keeps a `"` or a tab in a folder name as the private-use character
    U+F022 or U+F009. `dream-pass.cmd` and `promotion-pass.cmd` start the runner with the path
    spelled that way, which `cygpath` gives back, so from them the override names such a vault as
    Windows spells it (measured through `cmd.exe` with a stand-in agent, and for a `"` with real
    Claude Code). Started from a Git Bash prompt, which shows such a name with the `"` or the tab
    itself in `ls` and `pwd`, git cannot enter the folder and the pass exits 1 before the override
    (measured on this release; the git step that stops it is unchanged from 1.4.0).
  - The vault's path, or the settings file's in the temporary folder, holds bytes `iconv` will not
    convert from UTF-8 to UTF-16LE and back unchanged, which Claude Code could read as another
    folder, or holds a byte outside printable ASCII and `iconv` is missing to check it. A path
    can be invalid UTF-8 on Linux, where it is bytes.
  - On Windows, `cygpath` is missing, fails or prints nothing for a path the override needs, or
    gives one that is not a Windows drive path (a network path `//server/share/...`, a `//?/` or
    `//./` device path, a Git Bash `/c/...` path), or one that names another folder or file.
    A `cygpath` found on `PATH` elsewhere goes through the same checks, so one that does not
    convert a path and back to the same folder refuses; one that does is outside what the runner
    can check.
  - Outside Git Bash, where no `cygpath` is found, the Claude Code the runner would start is a
    Windows program: the file `CLAUDE_BIN` names, or the `claude` found on `PATH`, ends in `.exe`
    or, read through any link, starts with a Windows program's `MZ` header, as when a runner in WSL
    starts Windows' `claude.exe`. Such a program would read the runner's POSIX paths as other
    folders. A name that is not a file at all, such as an exported shell function, and a file whose
    first bytes the runner cannot read refuse too, with `is not a file the runner can check`. A
    wrapper script that starts a Windows program is not recognised.
  - The runner's folder for the pass, under `TMPDIR`, fails the checks the state directory gets: it
    lies inside the vault by name, where the agent could change the file (and under `.claude/logs`,
    `.obsidian` or `.git` the fence would not see it), or, off Windows, a folder above it every
    account can write has no sticky bit. Or it lies inside the vault by file identity, the check
    only this folder gets (a letter in another case or a vault at a drive or file-system root does
    not hide it, nor, reasoned, an 8.3 name on a volume with file IDs; a `subst` or mapped drive, or
    a mount, whose root lies inside the vault does, reasoned). The walk up its path goes on past a
    folder whose name ends in `:`, where an earlier build of this release looped for ever, holding
    the run lock and logging nothing (measured on Linux and in Git Bash). Or it is a link, which
    `mktemp -d` never makes, or a folder above it became one during the checks (a link above it that
    is there all along is resolved and accepted for the settings file, which is reached through the
    resolved path; the snapshots, the steering backup and git's hooks folder are reached through
    `TMPDIR` as spelled), so it is not the path it resolves to (an earlier build of this release
    resolved such a link and wrote where it led, measured on Linux; off Windows one in a folder
    every account can write is refused as such, measured on Linux for a dangling one with the
    suite's twin). Off Windows the folder itself, new from `mktemp -d`, is this account's own with
    mode 0700, so the owner and mode checks on it pass; on Windows those checks do not apply, and
    the folder carries the temporary folder's permissions.
  - The runner's folder for the pass cannot be reached: this account cannot enter a folder above it,
    or that folder is not there, so the checks cannot see the folder the runner made. An earlier
    build of this release said the folder was not there, as if something had removed it (measured
    on Linux). On Windows, by default, only the second cause applies: an account may pass through a
    folder it cannot enter, so the checks reach the folder the runner made and accept it (measured
    in Git Bash for a folder spelled with no link).
  - The path resolving the folder above the runner's folder gives is not that folder, compared by
    file identity, so the settings file would go to another folder, one someone else may have made:
    a folder above it is named with a line break at its end, which the shell drops (measured with
    the suite's twin, off Windows), or a link above it was repointed while it was resolved
    (reasoned).
  - The identity walk up the runner's folder ends with a status that is no answer, so the folder
    cannot be shown to lie outside the vault. An earlier build of this release read such a status as
    "not under" (measured on Linux with a stand-in walk).
  - The vault itself cannot be resolved, so the folder cannot be checked against it. The line names
    the vault; an earlier build of this release blamed the runner's folder and gave `TMPDIR` advice
    (measured on Linux).
  - The runner's folder for the pass is not there as a folder. The runner makes it before the pass's
    "before" snapshot and keeps the snapshot in it, so a folder that went away may have taken the
    snapshot with it, and the fence would compare the pass with nothing. It is refused, never made
    again: an earlier build of this release made it again, and an agent's write under
    `90-auto-memory/` then stayed in the vault with no tripwire (measured on Linux), where 1.4.0
    failed closed. A folder emptied, or removed and made again, before the override by another
    process of your account, by root, or on Windows by any account that can change the temporary
    folder, is not caught (reasoned; off Windows a folder another account owns fails the owner
    check), nor, off Windows, another folder of yours moved into its place by an account that can
    rename entries in `TMPDIR`, nor one replaced once the checks have resolved it and before Claude
    Code has read the settings file, which is then written into, or read from, whatever took its
    place (both reasoned), and one removed while the agent runs, or after it ran, is not caught
    either, as in 1.4.0 (measured on 1.4.0 and on this release, with a stand-in agent writing under
    `90-auto-memory/` and to `AGENTS.md`): the fence then contains nothing.
  - `pass-settings.json`, `pass-settings.new`, or the temporary name ending in the runner's process
    id that the file is written through, is already in that folder, which only another process
    could have put there: a link would carry the write elsewhere, a folder would take it in, and a
    FIFO would hold the pass. Only a name there when the runner checks is seen; one planted after
    the check is still written through. Off Windows the folder `mktemp -d` made is this account's
    with mode 0700, so only a process of this account or root can plant a name there, whatever
    `TMPDIR` names, unless an account that can rename entries in `TMPDIR`, or in a folder above it
    (a group-writable one is allowed), put another folder of yours in its place; on Windows any
    account that can change the temporary folder can.
  - The settings file could not be written, or does not read back exactly as written.
  - No settings file was written for the pass, which happens only when the runner and
    `runner-common.sh` come from different releases (Adopting 1). This refusal comes from the
    library just before Claude Code would start, so its `ERROR:` line is in the run log.
- **`Skill` is no longer among the dream agent's tools.** Every `Skill` call was already refused
  under `-p` (measured on Claude Code 2.1.284), so on that version no pass loses anything.
  Removing it closes a route nobody measured: whether a skill's own `allowed-tools` could widen
  what the pass may use.
- `docs/reference.md` states what the memory override covers, its limits, the new exit-1 reasons,
  `pass-settings.json`, the agent's argv and its tools. `AGENTS.md` lets an agent empty
  `90-auto-memory/.pass-agent/` only when you ask, and only once you have cleared the tripwire, the
  one exception to "never by hand" there. `docs/setup.md` has a troubleshooting row for each refusal
  and lists `cmp` and `iconv`, `docs/customizing.md` and the `onboard-project` skill say to keep
  `90-auto-memory` a plain folder (the skill also its `<slug>` folder, since a link there is not
  refused), `docs/harnesses/claude-code.md` describes the override, `README.md` scopes "any
  unattended write fenced and revertible" to writes inside the vault, within the limits
  `docs/reference.md` lists, and the runners' comments no longer credit
  `CLAUDE_CODE_DISABLE_AUTO_MEMORY` with keeping memory in, and name `TMPDIR` among their settings.
  `docs/setup.md` says that a command-mode wrapper that starts Claude Code gets no memory override.
- The control suite holds each of these on the jobs its lists below name, apart from three guards
  no leg tests yet, each right today by reading the code: on Windows, the drive-path walk's own guard
  (no leg follows a first walk that gives no answer, or "under", with a drive-path walk that answers
  "not under"); and on every platform, resolving a folder above the runner's folder that is `/`, or
  with `CDPATH` set. Each new control id was seen failing against 1.4.0 first, except
  `mem-override-sink-contained`: it holds the unchanged fence to containing a write in
  `.pass-agent/`, and was seen failing against a runner that exempts that folder;
  `mem-override-utf8-lax-host` and `mem-override-utf16-lax-host`, which record what the host's
  `iconv` does rather than holding a refusal; `mem-override-work-root` and `mem-override-work-made`,
  which call `memory_override` directly and so fail against 1.4.0, which has none, for that alone,
  and were seen failing against an earlier build of this release that had it (on Linux);
  `mem-override-cygpath-refused` and `mem-override-work-case`, which run only on Windows or macOS,
  where no run of 1.4.0 was made, and call `memory_override` directly; `mem-override-work-colon`,
  `mem-override-work-gone` and `mem-override-work-names`, which guard regressions inside this
  release (1.4.0 has no walk and no override to call) and were seen failing against the earlier
  build `444ec86` (on Linux): its walk did not return, it made the missing folder again, and it
  wrote through a planted name; and `mem-override-settings-space` and
  `mem-override-work-root-drive`, which hold code that was already right and were seen failing
  against a mutant of it (the `--settings` argument unquoted; on Windows, the drive-path walk
  removed); `mem-override-work-dotdot`, `mem-override-work-backstop`,
  `mem-override-work-unreachable`, `mem-override-vault-unresolved` and `mem-override-walk-status`,
  which guard regressions inside this release and were seen failing against the earlier build
  `53b728b` (on Linux): it refused a folder spelled with `..` after a link, or wrote the file into a
  folder of the same name in the link's own folder; it took the path a folder name ending in a line
  break was cut to for the folder; it said a folder it could not reach was gone, and blamed the
  runner's folder for a vault it could not resolve; and it read a walk's error as "not under"
  (all five failed against `444ec86` as well, work-dotdot at its second leg only; `temp-dir-spelling`,
  work-backstop's dangling-link leg and work-names' first line-break leg failed against `b4d1344`
  too, on Linux: its runners called git with the hooks folder before any refusal, it named the wrong
  cause, and it split the line); and `mem-override-state-copy` and `mem-override-work-space`, which
  hold code that was already right and were seen failing against mutants of it (the stale copy
  removed before every check, or after the check for planted names; the folder for the pass unquoted
  in the off-Windows check). `mem-override-flag`, `mem-override-sink-refused`,
  `mem-override-sink-link`, `mem-override-sink-hardlink`, `mem-override-sink-contained`,
  `mem-override-sink-fifo`, `mem-override-path-refused`, `mem-override-nonascii`,
  `mem-override-order`, `mem-override-mixed-release`, `mem-override-unc-refused`,
  `mem-override-work-refused`, `mem-override-work-root`, `mem-override-work-made` (`memory_override`
  called directly with a folder for the pass that does not exist, spelled through a link, and with
  one that is a link to a folder of yours), `mem-override-no-iconv`, `mem-override-work-colon` (a
  folder for the pass under folders whose names end in `:`, every call bounded),
  `mem-override-work-gone` (a folder for the pass that is not there), `mem-override-work-names`
  (`pass-settings.json`, `pass-settings.new` or the temporary name planted in that folder; off
  Windows also links and a FIFO, on Windows a junction whose target was removed, which `test -e`
  does not see and a write through it lands at that target, measured in Git Bash; off Windows also a
  name planted under a folder named with a line break inside, and a folder for the pass under one
  that every account can write, reached through a link, whose lines must show the break as `?` and
  name the folder as the checks see it), `mem-override-settings-space` (a settings path holding a
  space, handed over as one argument), `mem-override-work-dotdot` (`memory_override` called directly
  with its folder spelled with `..` after a link, a junction on Windows, with and without a folder
  of the same name in the link's own folder, and where `mktemp` takes `TMPDIR` a dream pass with
  that `TMPDIR`: off Windows each runs with the file in the folder `mktemp` made, and on Windows
  each is refused for the `..`, also spelled with backslashes; and a folder for the pass given
  relative to the current folder, under a folder named `-`), `mem-override-state-copy` (a copy an
  earlier build left in the state directory kept when the folder fails the last of its checks, and
  gone when a planted name is refused after them), `mem-override-walk-status` (a walk that ends with
  no answer; on Windows also the drive-path walk after the first answered "not under"; off Windows
  also with the folder given through a link above, its line naming the folder as the checks see it),
  `mem-override-work-backstop` (the folder above reported as another folder of yours while it is
  resolved, by a stand-in `pwd`, and as one inside the vault, which the checks refuse with a code of
  their own; off Windows also a folder above named with a line break at its end, with nothing, a
  folder of yours, or one every account can write at the path its resolution gives, a dangling link
  there with the folder as given in place, the folder as given gone with a folder every account can
  write there, or gone with a dangling link there; and a dangling link at the folder's name in a
  folder every account can write, reached directly and through a link above, which keeps the state
  directory's own line), `temp-dir-spelling` (`temp_dir_spelling_ok` with the platform given as
  Windows, over 18 spellings it must refuse and 12 it must accept; off Windows, with no `cygpath`, a
  `..` and an `x.` left alone; and each runner handed a `..` spelling, and the dream runner in
  claude mode an `x.` one, by a `mktemp` stand-in, its git calls recorded and, off Windows, a
  `cygpath` stand-in making the platform read as Windows: the dream and promotion runners in claude
  and command mode and the retention runner must refuse before any git call names the hooks folder
  or the spelling, where the controls, the dream and promotion runners in command mode, which start
  their agent, and the retention runner, with the folder spelled plainly, call git with that hooks
  folder; and on Windows the hooks placed in a folder of the textual name must not run, which tells
  this release from earlier builds only on the dream and promotion legs with `..`) and
  `dream-agent-tools` are required on every suite job. `mem-override-work-space`, a pass with a
  `TMPDIR` holding a space, is required on the ubuntu and Windows jobs, where `mktemp` takes
  `TMPDIR`, and not on macOS. `mem-override-work-unreachable` (a folder above that this account
  cannot enter; skipped as root) and `mem-override-vault-unresolved` (a vault that is not there)
  are required on the Linux and macOS jobs and not on Windows, where Git Bash's mode bits are not
  permissions, an account may by default pass through a folder it cannot enter, and `cygpath`'s
  round trip refuses a vault that is not there first. `mem-override-work-root-drive`, a vault at
  the drive root refused by the drive-path walk alone, is required on the Windows job only.
  `mem-override-sink-unreadable`, `mem-override-sink-filelink`, `mem-override-file-mode`,
  `mem-override-utf8-refused`, `mem-override-winbin`, `mem-override-winbin-unreadable`,
  `mem-override-stray-cygpath`, `mem-override-no-cygpath` and `mem-override-work-open` are required
  on the Linux and macOS jobs and not on Windows, where they skip or may skip; the two unreadable
  ones also skip as root. `mem-override-winbin` also holds that both of its lines show a line break
  in the agent's name, or in its path, as `?`, on one line. `mem-override-cygpath-refused` is
  required on the Windows job, the only one with `cygpath`. `mem-override-work-case`,
  `memory_override` called directly with its folder inside the vault, spelled with a letter in the
  other case, is required on the Windows and macOS jobs, whose file systems ignore case, and not on
  ubuntu. `mem-override-work-resolved`, a `TMPDIR` spelled through a link, the link last with no
  `..` after it, is required on the ubuntu and Windows jobs, where `mktemp` takes `TMPDIR`, and not
  on macOS. `mem-override-utf8-lax-host`, required on the ubuntu job only, is recorded where
  `iconv`'s conversion to UTF-8 lets a sequence above U+10FFFF through, as glibc's does, so that job
  shows its UTF-8 twins can tell the round trip from a conversion to UTF-8 alone.
  `mem-override-utf16-lax-host`, required on the two macOS jobs only, is recorded where the
  conversion to UTF-16LE, asked under the C locale as the runners ask it, takes that sequence
  without an error, as macOS's does, so those jobs show the same against a conversion to UTF-16LE
  alone.

### Adopting this

1. **Take `.claude/scripts/lib/runner-common.sh`, `dream-pass.sh`, `promotion-pass.sh` and
   `vault-retention.sh` together.** The three runners depend on the library. With the 1.4.1
   library and an older dream or promotion runner, every claude-mode pass exits 1 before Claude
   Code starts, and the run log (`.claude/logs/dream-agent.run.log` or `promotion-agent.run.log`)
   says `no memory override was written for this pass`; no tripwire is left, also when
   `AGENT_SETTINGS_FILE` is set in the environment (measured on Linux with 1.4.0's `dream-pass.sh`
   and `promotion-pass.sh`; older releases are unmeasured). A dream pass in command mode and 1.4.0's
   retention pass run there (measured on Linux), as in 1.4.0, so on Windows they would not refuse a
   `..` or a part ending in a dot (Security; reasoned: 1.4.0's runners never call the check).
   With 1.4.0's library and a 1.4.1 runner, each runner exits 1 with
   `temp_dir_spelling_ok: command not found`, which goes to its stderr, not to its log (measured
   on Linux, for the dream runner in both modes, the promotion runner in claude mode and the
   retention runner; older libraries are unmeasured). Either way no agent ran in claude mode: take
   all four.
2. **Nothing to configure for most vaults.** The override is on in claude mode for every pass.
   Item 11 asks some Windows accounts to set `VAULT_STATE_DIR`, and items 5 and 9 name the tools
   (`iconv`, `cmp`) a pass now needs.
3. **A pass refuses to start while `90-auto-memory/.pass-agent/` holds anything but a plain
   `.DS_Store` file (not a link, a FIFO or one with another hard link), or cannot be listed.** The
   log says `the memory override folder already held a file`. What is there was written by an
   unattended agent, so treat it as data: read it before you keep any of it, keep it outside every
   memory folder, and empty the folder. `AGENTS.md` now lets an agent make this one edit under
   `90-auto-memory/`, only when you ask and only once the tripwire is cleared.
4. **Outside Windows, a pass refuses to start while the vault's path holds a `"` or a `\`** (or a
   control character). The log says `the vault's path holds a character the settings file cannot
   carry`. Rename the folder. On Windows a `"` or a tab Git Bash put in a folder name is kept as
   U+F022 or U+F009, and such a vault runs from the `.cmd` wrappers. Started from a Git Bash
   prompt, which shows the name with the `"` or the tab itself, the pass exits 1 with `git could not
   read this vault's repository` (measured on this release; that git step is unchanged from
   1.4.0); start it from the `.cmd` wrapper, or rename the folder.
5. **A pass refuses to start while the vault's path, or the settings file's under `TMPDIR`, holds
   bytes that do not come back unchanged from UTF-8 to UTF-16LE and back**, which can happen on
   Linux, where a path is bytes: a folder name kept from a legacy encoding (GBK, Big5) by `unzip`
   or `rsync`, say. The log says `is not valid UTF-8, or iconv could not check it`. Rename the
   folder, or point `TMPDIR` at one with a plain name. The same line appears on any platform when
   the path is valid but holds a byte outside printable ASCII and `iconv` is not installed; install
   it.
6. **A pass refuses to start while `90-auto-memory` or `90-auto-memory/.pass-agent` is a symlink or
   junction.** The log says `the memory override folder is a link`. Replace the link with a plain
   folder.
7. **A pass refuses to start while `90-auto-memory` or `90-auto-memory/.pass-agent` is a file.**
   The log says `is not a folder, so the memory override folder cannot be made there`. Make both
   plain folders.
8. **A pass whose agent writes memory now exits 2 and sets the tripwire.** The write lands in
   `90-auto-memory/.pass-agent/`, a steering surface, where 1.4.0 usually let it land outside the
   vault unseen (the containment measured with a stand-in agent). Read the tripwire and its
   quarantine as for any contained pass. Containment moves the files, but a folder the agent made
   inside `.pass-agent/` stays behind. The tripwire stops every pass first; once you clear it, a
   folder left there makes the next pass refuse under item 3 until you empty it.
9. **A pass refuses to start when it cannot write its settings file, or the file does not read back
   as written.** The log says `could not write the memory override` or `does not hold what was
   written to it`. Check that the temporary folder (`TMPDIR`, or `/tmp`) is writable and has space,
   and that `command -v cmp` finds `cmp`, which the read-back needs. On Windows the line may instead
   say `cygpath could not convert a path for the memory override`, `which is not a Windows drive
   path` or `which is not the same folder or file`; check Git Bash's `cygpath` (`docs/setup.md`,
   Troubleshooting), and for a quoted path that starts `//` and a host name, which means the vault
   or the temporary folder is on a network path, see item 14. When the quoted path starts `//?/`,
   the vault's path, or the temporary folder's, is about 260 characters or more, which `cygpath`
   gives in that form: move the vault nearer a drive root, or point `TMPDIR` at a shorter folder
   outside the vault that only your account can change, made private yourself as in item 11, since
   the runner cannot read its permissions on Windows. A runner started outside Git Bash, with no
   `cygpath` on `PATH`, whose Claude Code is Windows' `claude.exe`, named in `CLAUDE_BIN` or found
   on `PATH`, directly or through a link, now refuses with `looks like a Windows program`; run the
   `.cmd` runner instead.
10. **If you renamed `90-auto-memory`, rename it in `runner-common.sh` too**, in `memory_override`
    and in the fence's steering list (`docs/customizing.md` § 2). Otherwise a pass checks, and
    points memory at, a folder that is no longer your memory tier.
11. **On Windows, an account whose name is not ASCII (`Łukasz`, `José`, a Cyrillic name) needs
    `VAULT_STATE_DIR`, as it already did in 1.4.0.** The default state directory is under
    `%LOCALAPPDATA%`, and the runners still convert that path under `C`, which turns such a name
    into a different, double-encoded folder beside the profile. Windows does not let a
    non-elevated account create a folder in `C:\Users`, so every pass of a task that does not run
    with highest privileges exits 1 with `the state directory ... could not be created, or cannot
    be entered` (measured the same before and after this release, with a profile folder named
    `Łukasz` whose parent the account could not write to). Make a new folder with an ASCII path
    outside the vault, directly under `C:\`, for example `C:\vault-state`, and make it private to
    your account: a new folder under `C:\` lets every signed-in account change its files, and the
    runner trusts the tripwire, in-flight marker and backup it keeps there. Make the folder
    yourself. If `mkdir` says it already exists, check its owner with `dir /q C:\` or `(Get-Acl
    C:\vault-state).Owner`, and do not use one another account owns, because its owner can change
    its permissions back at any time. In Command Prompt run
    `icacls C:\vault-state /inheritance:r /grant:r "%USERDOMAIN%\%USERNAME%:(OI)(CI)F"` (in
    PowerShell write `"${env:USERDOMAIN}\${env:USERNAME}:(OI)(CI)F"`) as the account the scheduled
    task runs as, or write that account's name in their place, then check that
    `icacls C:\vault-state` lists only that account; both forms left only the account, on the
    folder and on a subfolder already inside it (measured). Until `icacls` runs, other accounts can
    make folders inside the new one, so then check that it is still empty (`dir /a /q
    C:\vault-state`) and point `VAULT_STATE_DIR` at a subfolder that does not exist yet, which the
    runner makes. `C:\` itself gave other accounts only the rights to read it and to add folders
    (measured with `icacls C:\`), but another drive's root may give them more, as `D:\` did here
    (`Everyone:(OI)(CI)(F)`). A root where any account but yours, SYSTEM and Administrators has
    `(F)` or `(DC)` lets that account rename your folder and put its own in its place, and `(WDAC)`
    or `(WO)` lets it give itself those rights: check a root with `icacls` before you use it.
    A folder deeper down, such as `D:\data\vault-state`, is only as safe as the folders above it,
    for the same reason. Then set `VAULT_STATE_DIR` to `C:\vault-state\my-vault`. The vault itself
    may stay under the profile, because the memory override now converts its path faithfully (other
    path checks still convert under `C`; `docs/reference.md` § 4.3, Known limits). For such an
    account's own temporary folder, which holds the settings file, that rests on a suite twin with a
    stand-in agent (a vault and `TMPDIR` under one folder named in Cyrillic); no run with real
    Claude Code under a non-ASCII account has measured it. Give
    `VAULT_STATE_DIR` an ASCII path on Windows. A non-ASCII one is used under a double-encoded name
    the runner makes itself beside the folder you named, which takes its parent's permissions, not
    yours: directly under `C:\`, every signed-in account could then change the state it holds
    (measured), and where you cannot create folders, as in `C:\Users`, every pass exits 1. The
    memory override's settings file is not kept in the state directory (Changed).
12. **The override was measured on Claude Code 2.1.284, 2.1.285, 2.1.287, 2.1.289, 2.1.292, 2.1.293,
    2.1.295 and 2.1.296 only.** 2.1.284 for a named folder, 2.1.285 for the default folder too,
    2.1.287 for both again, the non-ASCII paths and the fail-open on an empty or invalid file,
    2.1.289 for the named and default folders, the Cyrillic and `"` vaults, glob and trailing-dot
    names, a drive root (on an earlier build of this release), a drive mapped to the host's own
    administrative share and the network paths it does not honour, 2.1.292 for the named and default
    folders, the Cyrillic and `"` vaults, glob and trailing-dot names, that mapped drive and the
    network paths (on an earlier build of this release), 2.1.293 for starting with a settings file
    under a non-ASCII temporary folder (on that build), 2.1.295 for the named and default folders,
    the Cyrillic and `"` vaults and starting with a settings file under a Cyrillic `TMPDIR`, on the
    earlier build `53b728b`, and 2.1.296 for the same with this release's runner, and for which file
    a `--settings` path through a folder ending in a dot names, Claude Code started on its own. The
    fail-open was not re-run after
    2.1.287. Any other version, older or newer, is unmeasured, and a native install updates itself:
    `claude --version` says which one a pass will run.
13. **Remove `Skill` from your `dream-agent.md`'s `tools:` line if it still names it.** Keeping it
    leaves open the route this release closes, which nobody measured; on Claude Code 2.1.284 no
    pass lost anything, because every `Skill` call was already refused under `-p`. In that vault
    `run-tests.sh`'s `dream-agent-tools` control fails until you remove it.
14. **On Windows a vault on a network path no longer runs from Git Bash.** A vault on a `//` path
    (a NAS share, the WSL file system, a Documents folder redirected to a server) was accepted from
    Git Bash by an earlier build of this release, but for one reached as `//localhost/c$/...` (the
    measuring host's own administrative share) or `//wsl.localhost/...` Claude Code did not honour
    the memory override (measured; a share on another server is unmeasured), so such a pass now
    exits 1 with `cygpath gave //... for a path of the memory override, which is not a Windows drive
    path`. Move the vault to a local drive. A mapped drive letter gives a drive path, which the
    runner accepts, but only one mapped to the measuring host's own administrative share
    (`\\localhost\c$`) was measured, where a memory Write to the default folder was refused (Claude
    Code 2.1.289 and 2.1.292, through `dream-pass.cmd`). A drive mapped to a NAS, another server or
    `\\wsl.localhost\...` is unmeasured, and Claude Code may ignore the file there as it did for the
    `//` form; where that server reports no file IDs the runner's identity checks could refuse it
    (reasoned). A share other accounts can write gives them the
    vault's `.claude/` too, hooks among it, so map only one that no other account can change. The
    `.cmd` wrappers cannot start a vault from a `//` path (`CMD does not support UNC paths as
    current directories`, measured on this release).
15. **A claude-mode pass refuses to start when its folder under `TMPDIR` fails the state directory's
    checks, lies inside the vault by file identity, is not the path it resolves to, is not there,
    cannot be reached, is not the folder its resolution led to, or already holds a name the settings
    file is written through; on Windows, or wherever a `cygpath` is found on `PATH`, every pass, in
    either mode, and the retention pass refuse one spelled with a `..` or a part ending in a dot.**
    The log says `the runner's folder for the
    pass, ...`, then why (`resolves into the vault`, `is inside a folder every account can write
    that has no sticky bit`, `is not the path it resolves to`, and so on), `and the memory
    override's settings file there can name hooks Claude Code runs`. A folder that is not there
    gives `is not there as a folder, though the runner made it before the pass's snapshot`:
    something removed it during the pass (you, root, an account that owns a folder above it, or on
    Windows another account under a `TMPDIR` it can change; a cleaning tool is unlikely to pick a
    folder that new), so find what and stop it. If `TMPDIR` was already unset, or already named a
    folder only your account can change, a process running as you, as root or as an administrator,
    or on Windows a task run as another account, did it: find that process before the next pass. Off
    Windows, a folder above it that your account cannot enter gives `cannot be reached: this account
    cannot enter the folder above it`: give your account back its access, or point `TMPDIR` at a
    folder outside the vault that your account can enter and only it can change. On Windows an
    account may by default pass through a folder it cannot enter, and the checks then reach the
    runner's folder and accept it (measured in Git Bash for a folder spelled with no link), so there
    the line normally means a folder above it is not there: the pass's snapshot went with it, so
    find what removed it, then leave `TMPDIR` unset and schedule the task as your own account. `is
    not the folder that resolving the folder above it led to` means a folder above it is named with
    a line break at its end, or a link above it changed while the runner resolved it: rename the
    folder, or find what changed the link. `which is not an answer, so the folder cannot be shown to
    lie outside the vault` means the check that walks up the folder ended with neither answer, which
    this release's walk never gives: `runner-common.sh` was edited or damaged, so take it and the
    runners from this release again. A planted name gives `was already there, and the memory
    override is written through
    it`. Off Windows the folder is yours with mode 0700, so a process of your account or root wrote
    there, unless an account that can rename entries in `TMPDIR` or in a folder above it swapped in
    another folder of yours: point `TMPDIR` at a folder only you can change, then find that process.
    On Windows any account that can change the temporary folder can do it: leave `TMPDIR` unset,
    schedule the task as your own account, and find what wrote there. On Windows, or wherever a
    `cygpath` is found on `PATH`, `is spelled with .. or with a part that ends in a dot` means
    `TMPDIR` holds a `..`, or a part ending in a dot, which git on Windows reads as text; every
    runner, the retention pass among them, refuses it in every mode before its first git call (the
    retention pass takes only a `TMPDIR` starting with `/`, and uses `/tmp` for a `C:/...` one):
    point `TMPDIR` at the folder itself, or leave it unset and schedule the task as your own
    account. A vault the pass cannot resolve gives `the vault, ..., cannot be resolved`: check that
    the vault's folder is there and that the task's account can enter it. A vault that holds the
    default temporary folder, as one at a drive root does, must move into a folder of its own, or
    `TMPDIR` must point outside it. The default temporary folder passes on Linux (`/tmp`, sticky),
    macOS (a per-user folder) and Windows (Git Bash's `/tmp`, this account's temporary folder),
    measured on CI's three platforms. If you set `TMPDIR` for the passes, point it at a folder
    outside the vault that only your account can change, named directly, with no link, no `..` and
    no part ending in a dot: the settings file is reached through the folder's resolved path, but
    the snapshots, the steering backup and git's hooks folder there are reached through `TMPDIR` as
    spelled, as in 1.4.0. On Windows the runner cannot read a folder's permissions, so schedule the
    task as your own account, and leave `TMPDIR` unset there unless item 9's `//?/` refusal needs a
    shorter folder (on the one host measured, setting `TEMP` and `TMP` for the `.cmd` did
    not move Git Bash's `/tmp`). A Git Bash login shell, as a Git Bash terminal starts one, sets
    `TMPDIR` from `TMP`, spelled `C:/...`, and a pass started from it fails at its steering backup,
    as in 1.4.0, because `tar` reads `C:` as a host name (measured on 1.4.0 and this release): start
    passes with the `.cmd` wrappers, or unset `TMPDIR` first. That advice assumes the task runs as
    your own account, whose `TEMP` is a folder of its own: a task run as SYSTEM gets
    `C:\Windows\Temp` instead (unmeasured), so schedule the passes as your account. On macOS
    `TMPDIR` does not move the folder: Apple's `mktemp` takes the per-user one (measured on CI).

`--check` will list `.claude/scripts/lib/runner-common.sh`, `.claude/scripts/dream-pass.sh`,
`.claude/scripts/promotion-pass.sh`, `.claude/scripts/vault-retention.sh`,
`.claude/scripts/run-tests.sh`, `.claude/agents/dream-agent.md`, both copies of
`onboard-project/SKILL.md` (under `.claude/skills/` and `.agents/skills/`), `AGENTS.md`,
`docs/reference.md`, `docs/setup.md`, `docs/customizing.md` and `docs/harnesses/claude-code.md` as
safe to take, alongside `VERSION` and `CHANGELOG.md`. Take the library and the three runners in one
step (item 1). If you customized `dream-agent.md`, `AGENTS.md` or one of
the docs, take it as a merge rather than a copy. `README.md` changed in one bullet too; it is yours
once the vault exists, so `--check` does not list it. `AGENTS.md` gains one exception to "never by
hand"; no note, `.claude/rules/` file, hook, frontmatter key or checker behaviour a vault relies on
has moved.

---

## 1.4.0 — 2026-09-27

The retention pass now tells whoever ran it what it did. Its judgement used to go only to its log,
so cron, launchd and a person at a terminal saw nothing of it on standard output, and a run that
refused to start could not be told from one that found nothing to move or one that never ran. It
also stops describing a journal a person has marked as replaced as one that is still being argued
over, and stops reporting a `20-projects/_logs` folder it can enter but not list as an empty one.

### Changed

- **`vault-retention.sh` prints what it logged.** Every line a run logs goes to
  `.claude/logs/vault-retention.log` and to a copy kept for that run alone, and as the run ends it
  prints the copy on standard output as `vault-retention: <text>`, without the timestamp and with
  every byte outside printable ASCII spelled out. A run that ends with any code but 0 adds a closing
  `vault-retention: FAILED: …` line, apart from the few ends § 4.3.1 lists, so a refusal is never
  silent and a summary is never the last thing a failed run says. The printed lines come from the
  run's own copy, so another run's lines in the shared log, or the log being rewritten while the run
  goes on, never appear as this run's, as long as nothing else can write to the run's temporary
  folder. [`docs/reference.md` § 4.3.1](docs/reference.md) has the contract.
- **A `20-projects/_logs` folder the runner cannot list or enter is refused**, with an `ERROR:`
  line of its own and exit 1. One it could enter but not list used to read exactly like an empty
  folder: `evaluated 0 candidate(s)`, `OK: there is nothing in 20-projects/_logs to evaluate.` and
  exit 0. One it could not enter was refused with exit 6 and a `PATH-BLOCKED:` line that called it
  a link or not a folder.
- **One refusal reason became two.** A journal carrying `contradicts:` or `superseded_by:` was
  refused with *"contradicts or superseded_by is set, so it is still being argued over"*, which is
  false of a journal a person has marked as replaced. It now reads
  `contradicts: is set, so it is still being argued over` or
  `superseded_by: is set, so a human has recorded that something replaces it, and this pass does not
  decide what that means`, and a journal carrying both gets the `contradicts:` one. Which journals
  are refused has not changed.
- The header of `vault-retention.sh` and `docs/reference.md` § 4.3.1 list every exit code the
  runner can end with, including 127 from `vault-retention.cmd` and the signal codes.
- The runner copies standard output to the first descriptor from 9 down to 3 that nothing holds
  open, rather than always to 9, so a wrapper that keeps a `flock(1)` lock on 9 keeps it, unless
  every one of them is held. The printing at the end of a run can be stopped with TERM, INT or HUP,
  under bash 3.2 too, so a reader that stops reading no longer keeps the run alive until KILL, and
  nothing the run started goes on printing after the signal has ended it. A TERM that lands while
  the run lets its lock go is kept until the lock is released rather than lost. A run lock, or a
  process id, that the caller's environment names is no longer touched by a run that never took
  it, and `RUN_NONCE`, `RUN_STALL_SECONDS` or `RUN_GAPS_FILE` in that environment no longer reaches
  the run's watchdog.
- The control suite holds each of these. It lands other runs' lines, a rewritten log and signals at
  chosen moments of a run by construction, and reads what the run printed. CI names the new
  controls, and the existing control for a candidate name holding a line break, as ones that must
  run wherever they can: the unlistable-folder control on every job but Windows, where the job's
  account can list a folder denied to it, and the POSIX-mode control on the Linux and Windows jobs,
  whose bash is new enough to parse the runner in that mode.
- `AGENTS.md`, `docs/reference.md`, `docs/setup.md` and `docs/concepts.md` describe the new output.

### Adopting this

Three things change what you see, and the first may change your mail.

**A crontab line for the retention pass without a redirect now mails you its judgement every
week**, on a machine where cron can send mail, and a run that could not start mails its reason.
That is intended. The mail carries note names, paths, refusal reasons, git's own error text, any
commit-message text git reports and the value of any setting the run warns about. If your cron mail leaves the machine and you would rather
it did not, end the line with `>/dev/null` and read the log instead.
[`docs/reference.md` § 4.3.1](docs/reference.md) says where else the output may go, and why never
into `.claude/logs/vault-retention.log` itself. launchd appends the same lines to
`vault-retention.launchd.out`. Task Scheduler discards them, so nothing changes there.

**Anything that searches the retention log for `contradicts or superseded_by is set` stops
matching.** Search for `contradicts: is set` or `superseded_by: is set` instead.

**A `20-projects/_logs` folder your account cannot list or enter now stops the run with exit 1.**
If a scheduled retention pass starts failing after you take this release, check that folder's
permissions: before, one it could enter but not list was never judged at all, only reported as
empty. One it could not enter already stopped the run, with exit 6, so anything that watches for
that code sees 1 there now.

If your vault has never run the retention pass, this is a good release to start with: run
`bash .claude/scripts/vault-retention.sh --dry-run` by hand and read what it prints before you
schedule it.

`--check` will list `.claude/scripts/vault-retention.sh`, `.claude/scripts/run-tests.sh`,
`AGENTS.md`, `docs/reference.md`, `docs/setup.md` and `docs/concepts.md` as safe to take, alongside
`VERSION` and `CHANGELOG.md`. If you changed `LOGS_REL` or `ARCH_REL` inside `vault-retention.sh`,
take it as a merge rather than a copy. No note, rule, hook, frontmatter key or checker behaviour a
vault relies on has moved.

---

## 1.3.2 — 2026-09-26

Pi, the terminal coding agent from Earendil Works, becomes the tenth harness with a guide. It gets
an opt-in extension that guards the secret paths, lints written notes and records compactions, and
an onboarding prompt whose checks prove the extension runs. The scheduled passes now contain a file
planted under `.pi/`, and the lint's invisible-character scan reaches Pi's instruction files,
`AGENTS.override.md` and `CLAUDE.local.md`.

### Added

- **`docs/harnesses/pi.md`**, the guide: what ships, what is enforced and what stays guidance, the
  one-time setup, the onboarding prompt and its checks, a wrapper for the scheduled passes, and its
  sources, checked against Pi v0.87.1 on 2026-09-25.
- **`.claude/adapters/pi/vault.js`, the extension, which is opt-in.** Pi runs `.pi/extensions/`
  once a project is trusted, and it treats a trust decision saved for a folder as covering every
  folder below it, so a vault cloned into a trusted folder would run a shipped extension without
  asking. The extension therefore ships where Pi does not look, and you load it with `pi -e` or
  copy it into `.pi/extensions/`. Once loaded it:
  - refuses a `read`, `write`, `edit`, `grep`, `find` or `ls` call whose path names `.env` or
    `.env.*`, or passes through or ends at a part named `secrets` at any depth, reading the path
    the way Pi's own tools will open it and following symbolic links, including one whose target
    does not exist yet. A `grep`, `find` or `ls` with no path is tested against the folder it
    searches;
  - refuses a `grep` whose glob names one of them: by its text, by a last part that matches `.env`,
    `.env.local` or `secrets` or spells `.env.` with `?`, `[...]` or `{...}` standing in for letters
    of `.env`, or by a folder part other than `*` or `**` that matches `secrets`, comparing
    letters without regard to case. A `[...]` set that could match a `/` is tried as one too,
    since ripgrep lets it, and a backslash is read as the escape it is to ripgrep; on Windows a
    glob holding a backslash is refused as one the guard cannot decide. Sets, such as
    `[a-b-z]`, which runs from `a` to `z`, and a glob's trailing white space are read as ripgrep
    reads them. ripgrep lets a matching glob override `.gitignore`. A glob that starts with `!`
    only excludes files, so it is let through. A glob that reaches a `.env.*` name other than
    `.env.local` only
    through a `*` standing in for some or all of `.env`, such as `*.production` or
    `.e*.production`, is let through, and the guide says so;
  - refuses a `read`, `write` or `edit` call that carries no path, and a call it cannot decide,
    such as a glob longer than 256 characters, rather than letting it through unchecked;
  - runs `vault-lint.sh` after each successful `write` and `edit` and adds what it reports to the
    tool's result, cut at 4000 characters with a line saying so, and runs
    `postcompact-wrap-up.sh` after each compaction. Both run with `CLAUDE_PROJECT_DIR` naming the
    vault, are stopped at 15 s and answered by 16 s, and the extension says once when either could
    not run.

  Pi's `bash` tool, and `powershell` where you enable it, run without asking and can read any of
  these files, so the guard keeps the file tools from reading a secret by accident and is not a
  boundary.
- **Controls for the extension**, driven through Node 18 or later: each spelling of a secret path
  Pi would open, the globs and links that reach one, the names it must let through, the reason
  each refusal gives, the lint and stub calls, and the warning when a script fails. Without Node
  they skip with a reason, and the file-link cases skip on a Windows machine that may not make
  file links. CI requires the behaviour, folder-link and file-link controls on every job.

### Changed

- **A scheduled pass that writes under a `.pi/` folder is now contained.** `.pi` joins the harness
  folders the runners treat as a steering or execution surface, in any letter case and at any
  depth, because Pi runs code from `.pi/extensions/`, installs what `.pi/settings.json` declares
  into `.pi/npm` and replaces its system prompt from `.pi/SYSTEM.md`. Until now such a write was
  treated like any other file the pass wrote, and nothing put it aside. Now the runner puts it
  aside and sets `.claude/logs/runner-tripwire`, so later runs exit 78 until you have looked.
- **The lint's invisible-character scan reaches Pi's instruction files**: `.pi/SYSTEM.md`,
  `.pi/APPEND_SYSTEM.md`, `.pi/skills/` and `.pi/prompts/`.
- **It also reaches `AGENTS.override.md` and `CLAUDE.local.md`.** Codex and Pi load
  `AGENTS.override.md` in place of `AGENTS.md` in the folder that holds it, and Claude Code loads
  `CLAUDE.local.md` beside `CLAUDE.md`. Both gaps predate Pi: the runners already contained the
  two files, and the lint did not scan them.
- **`docs/reference.md` §3.1 is now the one complete list of what the scan covers.** `README.md`,
  `docs/setup.md` and `docs/customizing.md` point to it instead of repeating a list that had fallen
  behind, since none of them named `.agents/skills/` or `.hermes.md`.
- `AGENTS.md` §8, `docs/harnesses/README.md`, `README.md` and `docs/setup.md` name Pi alongside
  the other harnesses, and the skills row of `AGENTS.md` §8 now says Hermes, like Pi, reads
  `.agents/skills/` only once the project is trusted. `docs/reference.md` describes Pi's guard and
  the new controls, lists Node as an optional dependency of the suite, names `.opencode/` and
  `.pi/` among the containment surfaces, and says that the lists of required controls it shows
  are excerpts of the ones in `.github/workflows/ci.yml`. The comments in
  `postcompact-wrap-up.sh` name Pi's event.

### Adopting this

Take the changed owned files. The one that changes what your scheduled passes do is
`.claude/scripts/lib/runner-common.sh`: once you have it, a pass that writes under `.pi/` sets the
tripwire, and later runs exit 78 until you have looked. A `.pi/` folder you keep for interactive
use does not stop the schedule, because only what a pass changes counts, though the runner now
backs it up with the other steering files before every run, which a large `.pi/npm` makes slower.
If you run the passes under Pi, use the wrapper in `docs/harnesses/pi.md`: its `--no-approve`
stops Pi installing project packages into `.pi/npm` during a pass, which would now stop the
schedule. `.claude/hooks/vault-lint.sh` scans six more kinds of steering file and still always
exits 0. `AGENTS.md` is a standing instruction every harness loads, and its §8 table names Pi in
five rows.

`.claude/adapters/pi/vault.js` is new code, and nothing runs it until you load it, so to use Pi
with this vault, follow `docs/harnesses/pi.md`. `docs/harnesses/pi.md` is new too, and
`docs/harnesses/README.md`, `docs/reference.md`, `docs/setup.md`, `docs/customizing.md`,
`.claude/hooks/postcompact-wrap-up.sh` and `.claude/scripts/run-tests.sh` changed. `VERSION` and
`CHANGELOG.md` move as on every release. No rule, note, frontmatter key or `vault-check.sh`
invariant changed.

`README.md` changed too, and it is seed, so your copy stays as you wrote it.

---

## 1.3.1 — 2026-09-25

Of the files a vault is offered, this release changes only the control suite. Some of its run-lock
controls depended on how fast the machine running them was. On a slow Windows host the suite
failed two of them against a correct runner library, and skipped three others with a reason that
was not true.

### Changed

- **The control for a bad `RUN_LOCK_POLL` counts sleeps instead of timing the run.** It required
  the whole run to finish within 20 s, which no fixed limit can promise on every host: on a slow
  Windows host a run that the lock refuses with no wait at all takes about 30 s. The control now
  waits 25 s and records every sleep the runner takes. It fails when a sleep is longer than the
  whole wait or is not a whole number of seconds above zero, when the wait never slept at all, and
  when the replacement poll the log names is not longer than the wait, so an uncut sleep of the
  30 s replacement poll still fails it.
- **The control for a file named `run.lock` counts retries instead of timing them.** It required
  the lock to give up within 3 s, and loading the runner library and asking for the lock took 3–4 s
  on that host. It now requires the lock to give up without a single retry, after first showing
  that the count can see one.
- **The Windows process-id lock controls start their own lock holder.** They used to read the
  Windows process id of the holder started at the top of the run-lock section. That holder lives
  ten minutes, and on a slow host it can be gone by the time they run. They then skipped, reporting
  "not Git Bash on Windows" whatever the cause. They now start a holder of their own, and a skip
  names what was missing. The repository's CI now requires them on its Windows job, so a skip
  there fails the run. It could not do that before, because they never recorded that they had run.

### Adopting this

Nothing to do. Taking `.claude/scripts/run-tests.sh` is optional, and it changes nothing about how
your vault is written or checked. It stops the suite from failing two run-lock controls, and
skipping three others, on a slow Windows host. No runner, hook, rule, doc, note or frontmatter key
changed. `--check` will list `.claude/scripts/run-tests.sh` as safe to take, alongside `VERSION` and
`CHANGELOG.md`, which move on every release.

---

## 1.3.0 — 2026-09-23

The weekly promotion pass becomes create-only over the long tier. It may add notes to
`31-standards/` and `40-llm-wiki/wiki/` and never change one already there. Freshness stamps,
supersessions and corrections of existing notes now reach you as proposals in its promotion report.

### Changed

- **A promotion pass that changes a long-tier note that was there before it is refused and put
  back.** Until now the runner committed any change to an existing standard or wiki entity that
  passed vault-check, unattended and under a `Vault-Pass: promotion` trailer: a supersession, a
  `last_verified` stamp with no probe behind it, a gutted body, a claim reversed under untouched
  frontmatter. C1–C5 cannot see what a change means, so none of those was caught. A note counts as
  there when the commit HEAD pointed at before the pass holds it, or when it was on disk before the
  pass, a note git ignores included, unless it is an earlier promotion pass's own uncommitted note
  that this run adopted. A new name that differs from such a note only in ASCII case counts as that
  note, adopted or not, because on Windows and macOS it is one. Such a pass exits 2 with
  `VIOLATION: long-tier notes that were there before the pass started changed during it`, commits
  nothing, and puts back every note it changed except one that already had uncommitted changes,
  whether the agent succeeded, failed, timed out or gave no summary. When the commit from before
  the pass cannot be listed, the pass is refused under a line that says so. A note git ignores is
  in no commit, so it is refused but left as the pass wrote it, and the log says so. So a failing
  or timed-out pass that changed one, and wrote nowhere else, now exits 2 rather than with the
  agent's status, 124 or 125, and its notes are no longer left for the next run. A pass that also
  wrote outside its allowed folders, or changed a steering surface, is refused for that first and
  puts none of its notes back, as before, but its log now names each long-tier note that was there
  before the pass and changed during it, and names one someone was already editing as such. Such a
  note is left as it is and may hold your edit as well as the pass's, so the log asks for a look
  with `git diff` against the commit from before the pass, which it names, before any
  `git restore`. The check comes before vault-check, so a pass that also wrote an invalid note
  exits 2 rather than 5. The dream pass is unaffected.
- **The put-back no longer moves a note out of the vault when the pass wrote it under a name that
  differs only in case.** A writer that replaces files, as the agent's Write tool does, leaves the
  note under the new name on Windows, and the put-back could take that for a new note and move it
  to the quarantine, depending on which of the two names it reached first. The pass's bytes now go
  to the quarantine as a copy and the note is restored under its own name from the commit before
  the pass, whichever name comes first, unless no commit holds that name, someone was already
  editing it or it was committed while the pass ran, when it is left as it is, or the copy or the
  restore failed. The log says which, and what was done. On macOS a rename over such a name was measured to keep the old one, so the note is put
  back as any changed note is.
- **The promotion agent writes new notes only.** It never changes, retires or stamps an existing
  long-tier note, whoever wrote it. Its trust sweep proposes the stamps it would make. When a new
  note replaces an old one on evidence, it proposes retiring the old one; when two disagree and
  neither is established, it gives the new note a `contradicts:` edge and proposes the matching
  edge on the old one. The task text `promotion-pass.sh` gives it now asks for new notes only,
  with stamps, retirements and corrections as proposals.
- **An earlier pass's uncommitted edit of a committed long-tier note is put back before the next
  pass starts.** A pass that timed out or failed could leave such an edit for the next run to adopt
  and commit. The next run now logs it under `LEFTOVER-REJECTED` with a `create-only:` line, keeps
  a copy in the state directory's quarantine, in a folder ending in `-leftover`, and restores the
  note before its agent starts, so it cannot take that run's own notes down with it.

### Adopting this

Take the changed owned files: `.claude/scripts/lib/runner-common.sh`,
`.claude/scripts/promotion-pass.sh`, `.claude/agents/promotion-agent.md`,
`.claude/scripts/run-tests.sh`, `AGENTS.md`, `docs/reference.md`, `docs/setup.md`,
`docs/customizing.md` and `docs/concepts.md`, besides `VERSION` and `CHANGELOG.md`, which move on
every release. Then:

- **If you renamed `31-standards/` or `40-llm-wiki/wiki/`, change where the new code names them**
  after you take it: in `.claude/scripts/lib/runner-common.sh`, the `case` pattern and the
  `git ls-tree` paths in `long_tier_existing` and the `case` pattern in `check_leftovers`; in
  `promotion-pass.sh`, the grep that lists the long-tier notes a contained pass changed. Without
  the first two the create-only check matches none of your notes and lets every change through,
  with exit 0 and nothing logged, and without the last a contained pass names none of the notes
  it left.
- **If you customized `promotion-agent.md`, drop every instruction to stamp, supersede or edit an
  existing note** when you merge the new one. An agent still told to do any of those makes each
  such pass exit 2 and lose that week's notes.
- **Stamps and retirements now arrive as proposals** in `20-projects/_logs/promotion-*.md`.
  Applying one is yours: edit the note and commit it.
- **Read the log of your first run on this version.** If a pass on an earlier version left an
  uncommitted edit of an existing standard or wiki entity, that run puts it back and logs
  `LEFTOVER-REJECTED`. The edit is in the state directory's quarantine, in a folder ending in
  `-leftover`. Apply it by hand if you want it.
- **Avoid editing an existing long-tier note while a promotion pass runs.** The runner cannot tell
  your edit from the pass's, so it refuses the pass and restores a committed note, and your edit is
  in the quarantine copy the log names, unless the log says the note was committed during the pass
  or changed after it ended, or the pass also wrote outside its folders or changed a steering
  surface, when it was left as it is. Read such a note with `git diff` before you restore it,
  because `git restore` discards your edit too. Diff against the commit from before the pass when
  a sync client may have committed since; the exits that put none of the pass's notes back name
  that commit.
- **Pause any auto-commit, such as obsidian-git's, around the scheduled pass.** A sync client that
  commits during the pass can commit the pass's change to an existing note before the runner looks.
  The runner then refuses the pass and logs the note as committed while the pass ran, but it cannot
  undo someone else's commit, so read that commit with `git show` and revert it yourself if the
  change is the pass's.
- Create-only needs the vault to be its own git repository, as the commit and the put-back already
  did. In any other vault the runner checks nothing of this.

`README.md` changed too, and it is seed, so your copy stays as you wrote it.

## 1.2.0 — 2026-09-22

A release about the release check, which 1.1.0 introduced and which review rounds then read.
Everything here comes out of what those rounds recorded and deliberately left, and the first two
items are the ones that let the check answer green when it had not compared what it claimed to.

### Fixed

- **A commit that changes only how a path is classified is no longer invisible to the release
  check.** Which files this template ships is itself something it ships, and the check only ever
  compared their content. A path's class lives in `.claude/template-manifest`, and neither that
  file nor the `.claude/manifest-rules` it is generated from is itself shipped, so moving a path
  between `owned`, `seed` and `excluded` changed what every vault is told this template ships
  while the only two files whose bytes moved were the two the comparison filters out. The check
  printed that nothing was owed, on exit 0. It now compares the classes as well and refuses with
  `SHIPPED-RECLASSIFIED`. The direction that matters most is a path leaving the shipped set,
  because once the next release is cut for any reason the new tag does not name it either, and
  every later change to it is filtered out of every comparison from then on.
- **A shipped path that git does not recognise is refused even when its neighbours are fine.** The
  guard for two sides that spell paths differently fired only when a whole side matched nothing,
  and one unrecognised path among all the rest leaves that far from nothing. Measured on a five-file
  fixture whose manifests spell one path with a different case from git's index, which is the state
  a repository generated on a case-insensitive filesystem is in: that file's content changed, both
  sides recognised four of five, the guard stayed silent and the run reported that nothing was
  owed. Each side is now held against the files git tracked when that side was generated, and every
  path on it has to be recognised. Holding the tag's manifest against what git tracks *now* was
  what made the loose test necessary, because a shipped file deleted since the tag is legitimately
  absent from that list. A path this tree's manifest names and git no longer tracks is still not
  refused when the tag *did* track it, because that is a deletion or a rename with the manifest
  left unregenerated — a finding the ordinary comparison was going to make correctly, and refusing
  it would replace an answer with "the check could not run".

### Changed

- **`VERSION-SPELLING` and `TAG-FAILED` leave on 2 rather than 1.** Exit 2 in that script means the
  check could not run and is saying nothing about the release, and both of these are that. A
  `VERSION` holding something that is not a version ended its own message with "nothing could be
  compared against it" while leaving by the door that says a release is owed, and its sibling for
  an absent `VERSION` had always been a 2. A `git tag` the tool refused to write is the tool
  failing. No vault reads either code, because that script is classed `excluded` and is never
  copied into one. The reader that does is this project's own CI step, which gives a 1 and a 2
  different annotations, so both of these now say the check could not answer rather than that a
  release is owed — which is the point of the change.
- The control suite gains controls for the two refusals above, for the emptiness assertion on the
  release check's scratch directory, for a tag git will not write, and for both sides of the
  spelling guard. All of those are about the template's own release check and skip in a vault,
  which has no releases to cut.
- `AGENTS.md` says that changing **which** files the template ships owes a release too. The rule
  there read "every merge that changes a shipped file", and a commit that only reclassifies a path
  changes nothing shipped while changing exactly what a release exists to announce, so an agent
  following the rule as written would have believed it had complied.
- `CONTRIBUTING.md` carries the same correction in the two places that tell a contributor what to
  do rather than merely stating the policy, records the two exit codes that moved, and says which
  direction of a reclassification reaches a vault immediately and which waits for their baseline to
  be renewed.
- **The suite's own test for whether an update was offered means what its name says.** It matched
  the counts line as well as the copy plan's heading, and "0 safe to take," contains the counts
  line's spelling, so a `--check` that ran honestly and had nothing to copy read as one that had
  offered something. Every use of it is a negative, and a negative assertion only gets weaker when
  its predicate matches less, so nothing in the suite could have caught it. It now matches the copy
  plan's heading alone, and a control holds both directions.

### Adopting this

Nothing to do, and here is what you will nevertheless be offered so that you can tell an omission
from a deliberate silence.

`--check` will list `.claude/scripts/run-tests.sh` and `AGENTS.md` as safe to take, alongside
`VERSION` and `CHANGELOG.md`, which move on every release. Taking them is optional and changes
nothing about how your vault is written or checked. The suite's new controls are about the template
project's own release check and every one of them skips in a vault, which has no releases to cut.
The `AGENTS.md` change is one sentence in the rule a contributor follows, and that sentence says in
as many words that it asks nothing of you in your own vault.

No note, rule, hook, frontmatter key or checker behaviour a vault relies on has moved.

---

## 1.1.0 — 2026-09-22

Mostly a release about releases. 1.0.0 shipped a mechanism that tells a vault what moved upstream
and relies on a release being cut whenever something does, and nothing enforced that. 1.0.0 was
itself merged first and tagged afterwards by hand.

### Added

- `.github/release-check.sh`, which is what now enforces the rule the paragraph above says nothing
  enforced. It refuses a default branch whose `VERSION` names no tag, and a tree whose shipped
  files differ from the tag `VERSION` does name, so that every merge changing a shipped file is a
  release. It belongs to the template project rather than to a vault and is never copied into one,
  because a vault has no releases to cut, and `run-tests.sh` gains ten controls holding it.
- `.claude/scripts/vault-update.sh --check` now prints the SHA-256 of each file in the safe-to-take
  list, says in that list's heading what the digest is, and says in the copy plan's own preamble
  that the plan describes the source folder as it was when the check read it. Nothing re-reads that
  folder between then and whenever you paste, and that gap is you reading rather than a race inside
  the script, so it cannot be closed in code. The digest is what lets you settle it in one command
  instead. It is the digest of the bytes, which is not the one the manifest records, and
  `docs/updating.md` says why.
- `VAULT_FORCE_NO_DIFF=1`, which makes `--diff` take its no-diff-tool refusal on a machine that has
  one. It is the same kind of seam as `VAULT_FORCE_NO_SHA` beside it, and it exists so that refusal
  can have a control.

### Changed

- The source symlink refusal tests **every component of a path** rather than only its last one. A
  source could otherwise ship one symbolic link named `docs` and walk every entry beneath it past a
  check whose whole purpose was to stop that, while verifying against its own manifest perfectly.
- The truncated lists in the source checks say how many entries there were, the way every other
  list in that script already did.
- `AGENTS.md` carries a new rule, and it is the only change in this release that tells an agent to
  do something differently. It says not to change a file the template ships without setting
  `VERSION`, which is a rule for people contributing to the template and not for your vault. It is
  written to say so, and the note below says what to do if you take it anyway.
- `docs/updating.md` explains the digest beside each path and which digest it is.
  `docs/reference.md` records the two environment variables that force a refusal for testing.

### Adopting this

**Nothing to do, and one thing to read if you take `AGENTS.md`.**

No frontmatter key, tier, folder or exit code has changed, and no command you run takes different
arguments. What did change is output, in three places, which matters only if something of yours
reads it by position rather than by the counts line. `--check` prints a digest column in the
safe-to-take list, a sentence in that list's heading and a sentence in the copy plan's preamble,
and the refusal warnings about a source folder now end with a count of how many entries there
were rather than a silent truncation.

`AGENTS.md` is shipped, so `--check` will offer it, and it is the one file in this release where
taking the bytes also takes a standing instruction every harness loads. The new rule scopes itself
to contributing to the template, so it costs a vault nothing, but read the bullet before you copy
it rather than after.

The symlink change is a hardening one and you will almost certainly never see it. It refuses a
source that reaches its own files through a symbolic link **inside** the folder, which a `git
clone` of this template never produces. The folder you point `--from` at may itself live under a
symlinked path, and that is not affected — only links below it are tested, because you chose that
folder and the template did not.

**Take `.claude/scripts/vault-update.sh` first and on its own, then run `--check` again.** The
digest column and the stricter symlink test are both inside that file, so the run that offers you
this release is your old copy and cannot use either of them. The second run can. This is worth the
extra pass because both of this release's safeguards protect the copying, and the copy that brings
them in is the one they cannot cover.

Once that second run is the one you are reading, check the digests in its safe-to-take list against
the folder you are about to copy out of. That is what they are for.

---

## 1.0.0 — 2026-09-21

The first version with a version. Everything before this shipped unnumbered, so a vault created
earlier has no record of where it came from.

### Added

- `VERSION`, a single line naming the template version.
- `CHANGELOG.md`, this file.
- `.claude/manifest-rules`, which decides for every tracked file whether the template owns it,
  hands it over, or keeps it to itself. It has no catch-all rule, so a new file cannot enter the
  template without somebody deciding what happens to it in your vault.
- `.claude/template-manifest`, generated from those rules. It records the class and the SHA-256 of
  every file the template ships, and it is what lets a vault answer "what have I changed" with no
  network, no git and no second copy of the template.
- `.claude/scripts/vault-update.sh`, with `--status`, `--check`, `--diff`, `--adopt`,
  `--generate` and `--verify-manifest`.
- `docs/updating.md`.
- One report-only line in `vault-check.sh` naming the template version this vault records.

### Changed

- `.gitattributes` now pins the catch-all to `eol=lf`. Without it, files named by no specific rule
  check out with carriage returns on Windows, and a hash of their bytes would depend on which
  platform took it.

### Adopting this

**Nothing, if your vault was created from this version or later.** You already have the manifest.

**If your vault predates this release**, it has no manifest, so `--status` cannot tell you anything.
1.0.0 is the first version that ships one, so 1.0.0 is the only thing there is to adopt against.
Fetch a copy yourself and record a baseline once:

```bash
git clone https://github.com/<owner>/claude-memory-vault.git ../template-new
bash .claude/scripts/vault-update.sh --adopt --from ../template-new
```

Read what it prints. Adopting records the template's hashes as your starting point, so **any
template file you had already changed is recorded as though the template shipped it that way**, and
it will read as untouched from then on. Nothing recovers that — the hashes were never written down.
Treat the first `--check` report as a starting point rather than a verdict.

From the next release onward the advice changes, because there will then be older releases to choose
between: adopt against the oldest one you might plausibly have started from, so the tool
over-reports what you changed rather than under-reporting it.
