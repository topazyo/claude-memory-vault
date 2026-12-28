# Contributing

Thanks for considering a contribution.

This repository is a **framework**, not a notebook. It ships the structure, tooling, and
conventions for a tiered memory vault — deliberately with no real notes in it. Keeping that
boundary clean is the main thing to know before you open a pull request.

## Do not commit your notes

The single most likely accident here is publishing your own knowledge base.

If you use this repo as your actual vault, **keep your copy private**. `.gitignore` contains a
commented-out block that excludes note content from every tier; uncomment it in your fork before
you start writing, and your notes stay local while the framework stays trackable.

Be aware of the asymmetry if something does slip out: a history rewrite still cannot remove the
diff from a pull request, because GitHub stores those under `refs/pull/*` where nobody can rewrite
them, and forks and clones keep their own copies. Making a repository private is faster and more
complete than any rewrite. Check `git status` before `git add -A`.

Fictional example notes are welcome. Real ones are not — including real project names, employer
names, hostnames, and absolute paths containing a username.

## Before you open a pull request

Run both checkers:

```bash
VAULT_TEMPLATE_MAINTAINER=1 bash .claude/scripts/run-tests.sh   # control suite, template controls on
bash .claude/scripts/vault-check.sh                              # frontmatter invariants
```

Since 1.7.1 the suite's template-only controls, the ones that read this repository's own manifest,
changelog and release script, run only with `VAULT_TEMPLATE_MAINTAINER=1`, which `ci.yml` sets for
this repository. Without it they skip by name, which is what a vault made from the template wants.

Both must pass. For `vault-check.sh`, read the file count as well as the violation count:
`0 violations across 0 files` means it scanned nothing, which is a broken invocation, not a pass.

**If your change touches a file this template ships, or changes which files it ships, it owes a
release**, which means setting `VERSION` and writing a changelog entry in the same pull request.
The second half of that is easy to miss, because a commit that only moves a path between `owned`,
`seed` and `excluded` edits nothing shipped and still changes exactly what a release exists to
announce. All of this is worth knowing now rather than when CI tells you, and *Cutting a release*
below says what to do and why the rule exists.

CI (`.github/workflows/ci.yml`) runs both on ubuntu-latest, macos-latest and windows-latest, plus a
separate job that runs them under macOS's system `/bin/bash` 3.2. It deliberately does **not**
install `jq`, because `jq` is absent by default on macOS and in Git for Windows and the hooks are
written to degrade loudly without it, and installing it in CI would hide the case most users hit.
On Windows the suite runs in seven parts on separate runners (`windows-suite`), because one job took
81 to 118 minutes, and the `windows-latest` job passes only when the parts add up to the whole suite.
A new section goes in `SUITE_SECTIONS` as before. Give it a time in `SUITE_SECONDS` if it is long.
A section can run without the ones before it, so what two sections need goes in a block both open
with `suite_any`.

A control you add records itself with `ran <id>`, and CI fails until the id is on a line of
`.github/workflows/required-controls.txt` with each platform whose job must run it (`ubuntu`,
`macos`, `windows`; `macos` covers both macOS jobs), or is named in `ci.yml`'s `NOT_REQUIRED`
with a reason. Name a platform only where the control can run: the suite fails a required id that
printed `SKIP`. Dropping an id or a platform from that file fails CI against `main` unless
`ci.yml`'s `RETIRED` names the id.

## Changing a shell script

The hooks run on macOS, Linux, and Windows via Git Bash, and the differences bite in ways that
are invisible on the machine you are testing on:

- **`grep -P` is a GNU extension.** BSD grep on macOS does not have it. A `grep -P ... 2>/dev/null`
  returns empty there, which reads as "found nothing" rather than "could not run". Prefer `perl`,
  and guard both.
- **`jq` is not bundled with Git for Windows.** Guard it with `command -v` and degrade loudly.
- **Quote your paths.** A vault can live under `C:/Users/Some One/` or macOS iCloud's
  `~/Library/Mobile Documents/`. Use bash arrays for directory lists, not space-joined strings.
- **Count with `awk`, not `grep -c`.** `grep -c` prints `0` *and* exits 1 on no-match, so
  `n=$(grep -c x f || echo 0)` yields `"0\n0"` and breaks numeric comparisons.

If you add a check, **add a positive control for it** in `run-tests.sh`. A check that cannot fail
is not a check, and a test suite that only ever asserts "clean" cannot tell a working instrument
from a broken one. The suite pairs known-bad inputs that must be flagged with known-good inputs
that must stay silent; please give a new check at least one of each.

`VAULT_FORCE_NO_JQ=1` makes the hooks take their no-jq fallback even where `jq` is installed — the
path most macOS and Git for Windows users actually run. The suite already uses it for its no-jq
tests; if your change touches a `jq` code path, add a test there that sets it.

Line endings are governed by `.gitattributes`: `*.sh` is `eol=lf`, `*.cmd` is `eol=crlf`. A CR in
a shebang gives `bad interpreter` on Linux. Windows has no executable bit, so a
script committed from Windows lands as `100644`; fix it in the index with
`git update-index --chmod=+x <file>` and verify with `git ls-files -s`.

## Adding or removing a file

Two artifacts have to keep up, and CI fails when they do not.

**`.claude/manifest-rules` decides what happens to every tracked file in somebody else's vault.**
It has no catch-all rule on purpose, so a file matching none of them fails generation by name.

Most additions need no rule at all, because they already fall under a glob — a new page under
`docs/` is covered by `owned docs/*`. Add a rule only when nothing above would catch your file, or
when something above would catch it *wrongly*. The classes are `owned` (template machinery this
project maintains), `seed` (shipped once, then the reader's — examples, scaffolds, Obsidian config)
and `excluded` (belongs to this project rather than to a vault, such as the workflows and this file).

**Match order beats the class blocks.** The file is grouped by class so it can be read, but the
matcher takes the first line that matches. A rule that has to beat a broader one goes physically
above it, even when that means leaving its own block. The four per-tier `templates/` rules sit above
the tier `seed` rules for exactly that reason.

One more thing if you add a file the template is meant to keep maintaining. The
`may_be_machinery()` function, in the awk program inside `read_manifest` in `vault-update.sh`,
carries the list of places a template is allowed to ship machinery, so that nothing a manifest says
can widen it, and that list and the rules have to agree. Under a content tier the allowance is five
exact strings, and outside one it is `MACHINERY_ROOTS` and `MACHINERY_FILES` near the top of the
same script. The `tmpl-exempt-set-matches-the-tree` control fails when a path the rules ship as
`owned` is one that list would narrow away, which would mean the template shipped a file its own
tool never offers to anybody.

**`.claude/template-manifest` is generated from those rules, and goes stale the moment you edit a
shipped file.** Regenerate it in the same commit:

```bash
VAULT_TEMPLATE_MAINTAINER=1 bash .claude/scripts/vault-update.sh --generate
bash .claude/scripts/vault-update.sh --verify-manifest
```

The environment variable is not ceremony. Inside somebody's vault, `--generate` takes that vault's
notes in as template entries and restamps every hash from the current files, after which every file
reads as untouched and the record of what they had changed is gone.

Expect a conflict in the hash lines when two pull requests touch the same file. Regenerate after
merging rather than resolving the hashes by hand — a hand-edited hash is a claim nobody checked.

The CI step that verifies the manifest is guarded to this repository, because "Use this template"
copies the whole workflow into somebody's vault where their tree and the manifest diverge on their
first note. So it runs on your **pull request**, where the base repository is this one, and it does
**not** run on pushes to your own fork. Watching it skip there does not mean it is unenforced.

## Adding a harness

**Never ship a file that a harness discovers and runs by itself when that harness has no project
trust gate.** Ship it opt-in instead, under `.claude/adapters/<harness>/`, for a user to load
deliberately or copy into place, and say in the harness's guide what loading it does. A harness
with no trust gate runs whatever it finds in its project folder as soon as it starts there, so a
shipped hook would run on every clone of every vault and inside every scheduled pass, where the
guides take care that no vault hook runs. The OpenCode plugin and the Pi extension already follow
this rule. OpenCode runs `.opencode/plugins/` without asking, and Pi runs `.pi/extensions/` once a
folder is trusted, but its trust covers every folder below it. Oh My Pi (omp) follows the same rule,
because its extension API answers that every project is trusted. CI fails a tracked file under
`.opencode/plugin/`, `.opencode/plugins/`, `.opencode/tool/`, `.opencode/tools/`, `.pi/` or
`.omp/`, at any depth, for this reason.

**A harness touches several closed lists, and nothing finds the ones you forget.** Each list below
names files the way that harness does. A harness missing from one is a gap that looks exactly like
safety: the fence reports a planted file and leaves it in place, or the lint never reads a steering
file. That is how `.omp/` and `.hermes.md` stayed unfenced until 1.5.1. For a harness the template
supports, go through all of them. For one it does not support but that reads files or runs code
from a vault, as Antigravity's `_agents/` was in 1.5.2, the fence, the reserved names, the lint,
`docs/reference.md` and the tests still apply. The guide index, the support table, `AGENTS.md` §8,
the harness lists in `README.md` and `docs/setup.md` §6a, and the CI guard wait until the template
ships something for the harness. The guard came before the
adapter for omp only because the adapter was already planned.

- `steering_filter` in `.claude/scripts/lib/runner-common.sh` has three lists. Root-only file names
  go on the line that begins `if (lp == ".aider.conf.yml"`. File names that count at any depth go on the line under
  `# reserved-names: base`. Folder names go on the line under `# reserved-names: component`. Use a
  folder name for any folder a harness reads instructions from or runs code from.
- The two `Reserved` bullets in `.claude/agents/promotion-agent.md` must match the two marked lines
  above. The `reserved-names` control in `run-tests.sh` fails until they do.
- The character-scan `case` in `.claude/hooks/vault-lint.sh` covers every Markdown file the harness
  loads as instructions, rules, skills, prompts, commands or workflows. Update its comment too.
- In `docs/reference.md`, §3.1 is the one complete list of what the scan covers. The *Containment*
  paragraph names what the fence contains, and the controls section describes the new tests.
- `docs/harnesses/README.md` needs a row in the guide index and the support table. Update the
  hook-surface list, the container mount list and the scheduled-pass section wherever the harness
  reads or runs something there.
- `AGENTS.md` §8 needs the harness's row values in its mechanism table, and its name in the list of
  guides that opens the section.
- `README.md` names the supported harnesses in two places: the "It works with any harness"
  paragraph, which lists what the template ships config for, and the repository layout block,
  which has a line for each adapter and harness config file or folder the template ships (a
  harness that ships nothing, as Hermes Agent does, has none there). `README.md` is classed `seed`,
  so say in the changelog's *Adopting this* that vaults merge it by hand.
- `docs/setup.md` §6a, "Wiring any other harness", opens with the same list of shipped harnesses.
- `.github/workflows/ci.yml` needs a guard that the template ships nothing in a folder the harness
  runs by itself, modelled on the `.pi` and `.omp` steps.
- `run-tests.sh` needs a positive control for each new name or pattern, a negative look-alike for
  each, and an end-to-end containment case for one of each kind. Mutate each new literal and check
  that its own control is what fails.
- In `.claude/scripts/vault-update.sh`, add to `MACHINERY_ROOTS` or `MACHINERY_FILES` when the
  template starts shipping into a folder or file it did not ship before.
- A static hook config needs a row in `run-tests.sh`'s wiring table (the `harness-configs`
  section) for every event it wires, with its matcher, handler field and script. The guide's
  Sources bullet must name each event in backticks beside the URL the row cites, or
  `tmpl-harness-wiring-pinned` fails. An adapter needs a driver through a stand-in of the
  harness's declared API, as the Pi, omp and OpenCode sections have.
- The guide needs one `Live record:` line after its "What ships" table, or
  `tmpl-harness-guides-live-line` fails.

**What a harness is held to (the tiers, decided 2026-11-27).** `docs/harnesses/README.md` gives
each harness a tier by what a test holds, on top of the opt-in rule and the closed lists above:

| Tier | A test must | Live record |
| --- | --- | --- |
| Core (Claude Code) | fail on a one-line break of its wiring, on every OS | the version measured, in each release that changes `.claude/settings.json` or `CLAUDE.md` |
| Held | fail on a one-line break of every event name, matcher, handler, and field that runs a hook with the script it names, required on every OS it runs on: a static config through the wiring table, an adapter through a driver | a dated line, run live or not; recorded, not required |
| Documented | hold whatever it ships (Aider's two git flags) | a dated line |

A new harness is accepted when:

1. It enters at Held, or at Documented if it ships no wiring. (Shape-held, where six harnesses sat
   until 1.7.8 built the wiring table and the OpenCode driver, is no way in.)
2. It reuses `vault-lint.sh` and `postcompact-wrap-up.sh`, and adds its payload shape to
   the list of where each harness names the written file in `vault-lint.sh`, to the parsing
   beside it, and to the lint section, under both parsers.
3. Its wiring is held: a one-line mutant of each event name, matcher, handler, and field that runs
   a hook with the script it names fails a control.
   Whoever adds it runs those mutants and records the kills in the pull request.
4. Its guide carries the `Live record:` line: `run live: <version>, <OS>, <date>`, or
   `not run live; docs checked <dates>`.
5. The pull request states its cost against the two harnesses added so far (about 1,750 to 1,920
   insertions across 16 to 19 files) and lists each place above as done, because most of them
   have no test.
6. A harness that ships nothing, as Hermes Agent does, still owes rule 4 and the fence places.

Pin every claim about the harness to its source, either a URL or a repository path, line and commit,
with the date you read it. Harnesses change their file names between releases.

## Cutting a release

**Every merge that changes a file this template ships is a release.** That is a policy rather than
a side effect of one, and CI enforces it, so it is worth knowing before you open a pull request
that touches a shipped file.

**And so is every merge that changes WHICH files it ships**, even when no file's bytes move.
Moving a path between `owned`, `seed` and `excluded` in `.claude/manifest-rules` changes what every
vault is told this template ships, and the only files it edits are that rules file and the manifest
generated from it, both of which are themselves excluded. So a reclassification looks like a commit
that touches nothing shipped while being exactly the kind of change a vault has to hear about.
(*Told*, rather than *offered*, because the two are not the same for every direction —
[`docs/updating.md` §5](docs/updating.md) explains that a path in both manifests takes its class
from the reader's own record, so an `owned`↔`seed` move reaches them only once their baseline is
renewed, while a move to or from `excluded` changes what they are offered straight away.) `release-check.sh` compares the classes as well as the content
for that reason and refuses with `SHIPPED-RECLASSIFIED`. The direction that matters most is a path
leaving the set, because once the next release is cut for any reason the new tag does not name it
either, and from then on every change to it is invisible to the comparison.

The reason is that a release is the only way anybody downstream finds out. `vault-update.sh` tells
a vault what moved by comparing manifests, and `docs/updating.md` tells the reader to hear about a
newer copy by watching this repository's releases. A merge that edited a shipped file, left
`VERSION` alone and was never tagged produced a template whose newest content no vault could
discover, while the manifest still verified and CI still went green. Version 1.0.0 was itself
merged first and tagged afterwards by hand, because somebody remembered.

**The tag is the source of truth.** `VERSION`, the manifest header and the newest changelog entry
are three claims about a release that any single commit can rewrite together. The tag is the only
one that becomes immutable once pushed and the only one a vault can fetch. So `tmpl-version-agrees`
checks that the three claims agree with each other, and `.github/release-check.sh` checks that what
they agree on has actually been published.

**The tag is spelled with digits and dots and no `v`,** so `1.1.0` rather than `v1.1.0`.
`CHANGELOG.md` heads its entries that way and the clone example in `docs/updating.md` names a tag
that way, so a prefix would have to move in the tag, the changelog and that example together. A
tag that looks like a prefixed version is therefore refused by name rather than skipped, and so is
a `VERSION` holding anything but digits and dots — a suffix like `1.2.0-rc1` would otherwise be
tagged once and then be invisible to every run after it.

The work splits in two, and it is worth saying which half is yours. **Anybody opening a pull
request does the four steps below.** Publishing the release afterwards needs push access to this
repository and an authenticated `gh`, so it is the maintainer's, and an outside contributor who
tries it will be denied for a permission they were never meant to have.

In a pull request that changes a shipped file, or that changes which files are shipped:

1. **Set `VERSION` to a number above the newest tag.** `git tag -l --sort=-v:refname | head -n 1`
   names the newest one. Sort it that way rather than reading the list, because plain text order
   puts `1.10.0` before `1.9.0`.
2. **Add a `CHANGELOG.md` entry with an Adopting this note.** Two strings are matched literally,
   so copy the shape of the entry above rather than inventing one:
   ```markdown
   ## 1.3.0 — 2026-11-01

   ### Adopting this

   Nothing to do.
   ```
   The heading must be `## <version>` with the version as its second word, because that is what
   `release-check.sh --tag` reads to find the entry and what it compares against `VERSION`. A
   bracketed form like `## [1.3.0] - 2026-11-01` reads as the version `[1.3.0]` and is refused. The
   note must be a `### Adopting this` heading, because `tmpl-changelog-adopting` matches that line
   and nothing else — bold text or a different heading level is invisible to it.

   **It must also be the newest entry in the file**, since that is the one both checks read. An
   `## Unreleased` section above the releases counts as the newest and will be read instead.

   Say "nothing to do" in as many words when that is the answer, because a note nobody wrote and a
   release that needs nothing look identical otherwise. The note is the only part of a release that
   can carry a meaning rather than bytes, so it has to cover every shipped file the branch touches
   — including `AGENTS.md` and anything under `docs/`, which are shipped and which a vault owner
   will be offered.
3. **Regenerate the manifest, last.** This has to be the final edit to a shipped file in the
   branch, because anything changed after it leaves the manifest stale and fails the CI step that
   verifies it.
   ```bash
   VAULT_TEMPLATE_MAINTAINER=1 bash .claude/scripts/vault-update.sh --generate
   ```
   The environment variable is explained under *Adding or removing a file* above, and without it
   this refuses with exit 64.
4. **Run `VAULT_TEMPLATE_MAINTAINER=1 bash .claude/scripts/run-tests.sh`.** `tmpl-version-agrees`
   fails a release whose three statements of the version disagree, and `tmpl-changelog-adopting`
   fails one whose newest entry carries no adopting note. Neither fires unless somebody runs the
   suite with that variable set: without it both skip by name (1.7.1).

After it merges, `main` carries a version that names no tag, and the repository hygiene job goes
red saying so. Clearing that red takes the four steps below and then a re-run of that job.

**Do this from the main checkout, with `main` pulled, and from the repository root.** `--tag` tags
whatever `HEAD` is, and it neither knows nor asks which branch that is. Run it from the feature
branch, or from a `main` you have not pulled since the merge, and it writes the tag on the wrong
commit — and a pushed tag is the one artefact here that cannot be quietly corrected. This is easy
to get wrong because the person doing it is the likeliest to be sitting in a linked worktree on the
branch that just merged. Walk over to the main checkout rather than running `git checkout main`
where you are, because git refuses a branch another worktree already holds and exits 128 saying so,
and the two obvious ways around that refusal both end in a tag on the wrong commit.

```bash
git checkout main && git pull
bash .github/release-check.sh --tag
git push origin <the version>
gh release create <the version> --title <the version> --notes-file <the file it named>
```

The second writes the annotated tag with the changelog entry as its message, and prints the last
two filled in. Those last two are the only steps the script refuses to run for you, because they
are the ones that publish something nobody can take back, so it prints them filled in rather than
running them. **The push is what clears the red**, because the job checks
out with tags and only sees the ones that have been pushed, so re-running it after the tag exists
only locally leaves it exactly as red. Re-run the job after the push, because tagging does not
re-trigger the workflow.

You can run the check itself at any time. It works from any directory inside the repository,
though the path below is written from the root:

```bash
bash .github/release-check.sh
```

It exits 0 when the release keeps up with what this tree ships, 1 when a release is owed or the
tree claims a version it is not, 2 when it could not answer, and 64 when the command line was
wrong. It could not answer when there is no git, no readable `VERSION`, a `VERSION` spelled a way
it cannot read, no readable manifest, no tags in the checkout, a tag whose tree holds no manifest,
a shipped set git does not recognise, a comparison git could not make, or a tag git would not
write. **The 2 matters:** a shallow clone has no tags and looks exactly like a project that has
never released one, and those two want opposite responses. The CI step gives each of them its own
annotation for that reason, because the usual answer to a red release check is to weaken it.

Two of those causes used to leave on 1, and they are the third and the last. A `VERSION` holding
something that is not a version, and a `git tag` the tool refused to write, are both the check
failing to get an answer rather than the check finding that a release is owed, and both said so in
their own words while leaving by the other door. They moved in 1.2.0. No vault read either code,
because this script is classed `excluded` and is never copied into one, and the reader that does
read them is the CI step above — which from 1.2.0 gives both of them its could-not-answer
annotation rather than its release-owed one, which is the point of the change.

The script's header publishes every refusal tag it can print, so output can be grepped against a
document rather than against a memory of one. Four of those names also appear in
`vault-update.sh` and do not mean the same thing there, and the header says which.

**The CI step is guarded by repository and is not path filtered.** A path filtered step shows as
skipped on a pull request that touches nothing matching the filter, and a reviewer reading the
checks list cannot tell a skip from a pass. This one runs on every pull request and every push to
`main` here, including pull requests from forks, because `github.repository_id` is still this
repository's for those. The guards hold the repository's numeric id rather than its name, so a
rename does not turn them off. Each guard is its own copy of the id, so an unguarded hygiene step
fails, here and after a rename, unless every line of `ci.yml` outside a comment that names the id
is an `if:` or an env value holding exactly `github.repository_id == '<this repository's id>'`,
and when a step is guarded by name again. So a guard's copy of the id typed wrong, negated,
combined with another condition or spelled in other letters fails CI rather than skipping its
step. How a step then uses an env value such as `TEMPLATE_REPO` is for review: nothing checks it.

It skips everywhere else, and that includes **pushes to your own fork** as well as a repository
made with "Use this template". This is the same wrinkle the manifest step has above, and it has the
same answer: watching it skip on your fork does not mean it is unenforced, and it will run on the
pull request.

The same holds for every other step guarded to this repository: the published-changelog check, the
two control-list checks, the documented-counts check, the Pi, omp and OpenCode opt-in checks and
the user-path scan. Outside this repository both control-suite steps also drop their
`RUN_TESTS_REQUIRED` lists, so a green push to your fork does not show that a platform-gated
control ran. Read those on the pull request.

## Changing the documentation

Docs live in `docs/` and should stay accurate rather than aspirational. If a step needs manual
setup, say so. If a feature is advisory rather than enforced, say that too — the lint hook always
exits 0 by design, and claiming otherwise would be the kind of overselling this project's own
standards argue against.

## Changing the frontmatter contract

Adding an optional key is non-breaking; a dashboard ignores keys it does not name. Removing or
renaming `tier` or `type` breaks the lint hook, `vault-check.sh`, and most dashboards at once, so
those changes need a matching update across `.claude/rules/`, both checkers, and
`30-knowledge/moc/VAULT-INDEX.md`. See `docs/customizing.md` for the full list of files that
hardcode tier names.

## Reporting a problem

Please include your platform, your bash version, whether `jq` and `perl` are present, and the
output of `bash .claude/scripts/run-tests.sh`. That last one usually identifies the issue on its
own.
