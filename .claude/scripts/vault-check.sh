#!/usr/bin/env bash
# .claude/scripts/vault-check.sh
# Frontmatter invariant checker for the content tiers. Unlike the PostToolUse
# hook .claude/hooks/vault-lint.sh — which is advisory and ALWAYS exits 0 — this
# script exits 1 when any note violates an invariant, so it can gate a pass.
#
# REPORT ONLY. It never writes to a note, never stamps, never repairs. Repair is
# a human act; an automated fix here would be the "resolution by writing" failure
# the freshness standard warns about (.claude/rules/verification.md).
#
# Checks:
#   C1  first line is a bare `---` fence
#   C2  frontmatter contains a `tier:` key
#   C3  frontmatter contains a `type:` key
#   C4  if both `created:` and `last_verified:` exist, last_verified >= created
#       (a non-empty `created:` that is not a YYYY-MM-DD date is also a C4 violation)
#   C5  if `last_verified:` exists, it is not later than today
#       (a non-empty `last_verified:` that is not a YYYY-MM-DD date is also a C5 violation)
#   C6  the `tier:` value is short, medium or long, and the tier of the folder
#       the note is in where folder_tier() names one (an empty value fails)
#   C7  the `type:` value is one of reference, daily, project-log, moc,
#       standard, wiki-entity
#   C8  a note in a long-tier folder holds a [[wikilink]]
#   C9  tier, type, created and last_verified are each written as `key: value`
#       once: not as "key":, 'key':, key : or key:value, and not twice
#
# And one report beside them (since 1.11.0): a line of a scanned note that looks
# like a credential is named after the count line, by note and line number
# only, never by its text. It changes no count and no exit code. See
# "Credential lines" below.
#
# Exit:   0  at least one note scanned and no violations
#         1  the vault has a problem. A note violates an invariant.
#         2  this checker could not run, so it is saying nothing about the
#            vault. No notes were scanned at all, or there are no content-tier
#            folders under the root, or a named note is not a readable file, or
#            (since 1.7.0) a link in a content tier, or a named note, dangles or
#            resolves to something the scan does not read where it is, so what
#            it holds was not read.
#         64 the command line was wrong.
#         78 a scheduled pass set the tripwire, so nothing was checked and a
#            human has to look first. The three runners use 78 for the same
#            thing, so one number means one thing across all four.
#         A credential line, or a credential scan that could not run over a
#         note (DEGRADED), changes none of these (since 1.11.0).
#
# C6-C9 were advisory WARNING lines, printed after the count line and
# changing neither the count nor the exit code, from 1.7.0 to 1.7.9. Release
# 1.8.0 made them violations, as those releases said it would.
#
# These used to be a single 1, which meant a caller could not tell "the vault
# has a problem" from "the checker could not run", and those want opposite
# responses. A violation is a fact about the notes that a person should fix. A
# 2 is a fact about the invocation, most often a wrong root or a wrong working
# directory, and a vault that has not been looked at. "0 violations across 0
# files" is still a vacuous result rather than a pass, and it now says which
# kind of not-a-pass it is.
#
# Every caller was read before this changed. The commit gate reports whatever
# code it got and refuses, and the runners test for success with `if !` or with
# `&&`. Nothing matched on the number 1, so no caller changes meaning.
#
# Usage:  bash .claude/scripts/vault-check.sh   # do not pipe: a pipe would report
#                                               # the pager's status, not ours
#         bash .claude/scripts/vault-check.sh [--] <note>...
#             checks only the named notes, relative to the vault root or
#             absolute, wherever they are. The runners use this to check exactly
#             the files a pass is about to commit.

# A cd that finds its folder through CDPATH prints the folder, and every cd
# below is inside a command substitution or feeds find's output, so an
# exported CDPATH would put a path into either.
unset CDPATH
# BSD grep, and GNU grep before 3.6, read options from GREP_OPTIONS. A context
# or colour option there would put note text into what the credential scan
# reads as line numbers (it would then refuse it, see cred_scan).
unset GREP_OPTIONS
ROOT="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/../.." && pwd)}"
TODAY="$(date +%F)"

# A scheduled pass sets this tripwire when it changed a steering or execution
# surface (see "Containment" in lib/runner-common.sh), when it was stopped and a
# process may still be running, when it died before containment, or when the
# runner's own folder for it changed while it ran. Until a human has read it
# and deleted it, a clean report here would read as "the vault is fine", and the
# commit gate would let the aftermath be committed. So refuse, loudly.
# -L as well as -e: a dangling symlink planted at the path is not -e, and must
# not read as "no tripwire". The runners keep a second copy in their state
# directory outside the vault, so a deleted in-vault copy does not clear it.
TW_VAULT="$ROOT/.claude/logs/runner-tripwire"
TW_STATE=""
RUNNER_LIB="$(dirname "$0")/lib/runner-common.sh"
state_dir=""
if [ -f "$RUNNER_LIB" ]; then
  state_dir="$( . "$RUNNER_LIB" && vault_state_dir "$ROOT")"
fi
if [ -n "$state_dir" ]; then
  TW_STATE="$state_dir/runner-tripwire"
else
  printf 'vault-check: WARNING - could not work out the runners'"'"' state directory from %s, so the tripwire copy kept there was not checked.\n' "$RUNNER_LIB" >&2
fi
tw_present() {
  [ -n "$1" ] && { [ -e "$1" ] || [ -L "$1" ]; }
}
if tw_present "$TW_STATE" || tw_present "$TW_VAULT"; then
  # The copy is named by the runners' rule (tripwire_check). The state directory
  # copy when it is a file, because a pass cannot write it. Otherwise the vault's
  # copy when there is one, which a pass can write, so its instructions are not
  # vouched for. Otherwise the state path.
  printf 'vault-check: TRIPWIRE - a scheduled pass changed a steering or execution surface, was interrupted before containment, or may have left a process running.\n' >&2
  printf 'vault-check: docs/setup.md, section "A tripwire is set", has the steps in order.\n' >&2
  if [ -n "$TW_STATE" ] && [ -f "$TW_STATE" ] && [ ! -L "$TW_STATE" ]; then
    printf 'vault-check: read %s and do what it says, then delete it and its copy. Nothing was checked.\n' "$TW_STATE" >&2
  elif tw_present "$TW_VAULT" && [ -n "$TW_STATE" ]; then
    printf 'vault-check: read %s, then delete it and its copy. No copy in %s is a file, and a pass can write the copy in the vault, so a pass may have written this one. Check its reason against the runner logs before you do anything it says. Nothing was checked.\n' "$TW_VAULT" "$state_dir" >&2
  elif tw_present "$TW_VAULT"; then
    printf 'vault-check: read %s, then delete it and its copy. The copy in the runners'"'"' state directory could not be checked, and a pass can write the copy in the vault, so a pass may have written this one. Check its reason against the runner logs before you do anything it says. Nothing was checked.\n' "$TW_VAULT" >&2
  else
    printf 'vault-check: %s is not a file, so it holds no tripwire text. Remove it, then read the runner logs for why the tripwire was set. Nothing was checked.\n' "$TW_STATE" >&2
  fi
  # 78, the same number the three runners use for a tripwire, so a caller
  # reading an exit code does not have to know which of the four it called.
  exit 78
fi

# Content tiers only. 90-auto-memory/ is machine-managed under Claude Code's own
# schema and is deliberately out of scope (see the freshness standard § 2).
TIERS="01-inbox 10-daily 20-projects 30-knowledge 31-standards 40-llm-wiki"

case "${1:-}" in
  --) shift ;;
  -*)
    printf 'vault-check: unknown option %s. Name notes after --, for example vault-check.sh -- 10-daily/2026-01-15.md\n' "$1" >&2
    # 64 for a wrong command line, the number the retention runner already uses
    # for the same thing. A caller that cannot spell the arguments has learned
    # nothing about the vault.
    exit 64
    ;;
esac
NAMED=("$@")

# A bash ARRAY, not a space-joined string. The string form depends on word
# splitting at the `find` call, so any vault whose path contains a space -
# "C:/Users/Some One/...", "My Documents", or macOS iCloud's
# "~/Library/Mobile Documents/..." - silently scans the wrong paths or nothing
# at all, and still prints a reassuring "0 violations".
DIRS=()
for d in $TIERS; do
  [ -d "$ROOT/$d" ] && DIRS+=("$ROOT/$d")
done
if [ "${#NAMED[@]}" -eq 0 ] && [ "${#DIRS[@]}" -eq 0 ]; then
  printf 'vault-check: no content-tier folders found under %s\n' "$ROOT"
  # 2, because this says nothing about the notes. The usual cause is a wrong
  # root or a wrong working directory, not a vault with a problem in it.
  exit 2
fi

# Frontmatter extraction matches .claude/hooks/vault-lint.sh line for line, so the
# two checkers can never disagree about where a note's frontmatter ends.
#
# The awk regexes below spell whitespace as [ \t\r] rather than [[:space:]].
# macOS ships the "one true awk" as /usr/bin/awk, and the version shipped through
# macOS 13 does not implement POSIX bracket expressions - it would read
# [[:space:]] as the literal characters : a c e p s, so a frontmatter fence would
# never match and EVERY note would be reported as missing tier and type. The
# explicit list is understood identically by BWK awk, mawk and gawk. Keep \r in
# the set or notes checked out with CRLF endings stop matching.
#
# note_facts <file> - everything the checks need from one note, in ONE awk pass,
# as lines of NAME<US>VALUE (US is the unit separator, byte 31):
#   fence     1 when the first line is a bare --- fence (C1), else 0
#   link      1 when the note holds [[ anywhere, else 0
#   n_<key>   how many frontmatter lines start <key>: (C2, C3), for tier, type,
#             created and last_verified
#   r_<key>   the first such line's value with a trailing CR and trailing
#             spaces removed, quotes and any inline comment still on it, for
#             yaml_scalar to read (C4-C7)
#   spell     one C9 finding about how one of those keys is written
#   cred      1 when some line holds what a credential pattern below begins
#             with, else 0. Only such a note is read again by grep
#   lines     how many lines the note has, the bound for a line number grep
#             gives the credential scan
#   w_<key>   1 when that key's first value, comment included, holds what a
#             credential pattern starts with, so C4-C7 withhold it if printed
# The frontmatter is the lines after an opening fence on line 1, up to the next
# fence line, the same anchored pattern vault-lint.sh uses. Before 1.7.0 this
# took six processes a note (the fence, the frontmatter, two counts, two
# values); the checks C6-C9 would have made it twelve.
#
# The apostrophe and the separator are built with sprintf rather than written
# as \047 or \037, because the awk macOS ships does not read an octal escape in
# a string the way gawk and mawk do. That difference has already cost this
# repository two silent wrong answers, both of which took a CI run to see.
#
# Spellings (C9): a key a YAML reader would also find written as "tier":,
# 'tier': or tier :, which C2-C5 do not read, or one that appears more than
# once, where C4 and C5 read the first and a YAML reader the last. A future
# last_verified written either way passed C5, so it fails C9 instead.
note_facts() {
  LC_ALL=C awk '
    BEGIN {
      us = sprintf("%c", 31); q = sprintf("%c", 39)
      split("tier type created last_verified", keys, " ")
      fence = 0; f = 0; link = 0; cred = 0
    }
    index($0, "[[") { link = 1 }
    # Every line, the body included, and before the fence rules below skip one.
    # What each pattern in CRED_RES starts with, with no interval and no class
    # name, which the awk macOS ships and old mawk do not read. Keep it a
    # superset: a pattern added there and not here is never looked for.
    /(api[_-]?key|secret|password|passwd|token)[^A-Za-z0-9]*[:=]|gh[pousr]_|github_pat_|glpat-|xox[abpr]-|sk-ant-|AKIA|AIza|-----BEGIN [A-Z ]*PRIVATE KEY-----/ { cred = 1 }
    NR == 1 { if ($0 ~ /^---[ \t\r]*$/) { fence = 1; f = 1 }; next }
    f && /^---[ \t\r]*$/ { f = 0; next }
    f {
      s = $0
      sub(/\r$/, "", s)
      for (i = 1; i <= 4; i++) {
        k = keys[i]
        if ($0 ~ ("^" k ":")) {
          n[k]++
          # tier:long - a value straight after the colon (Release C). These
          # checks read the key; a YAML reader takes the line for text.
          rest = substr(s, length(k) + 2)
          gsub(/\r/, "", rest)
          if (rest != "" && rest !~ /^[ \t]/) nospace[k] = 1
          if (n[k] == 1) {
            v = $0
            sub(/^[^:]*:[ \t]*/, "", v)
            gsub(/\r/, "", v)
            sub(/[ \t\r]+$/, "", v)
            # C4-C7 print this value when it is wrong. One that holds what a
            # credential pattern starts with is flagged here, inline comment
            # and all, and withheld only where it would be printed (1.11.0),
            # so the value itself, and whether it is valid, never change.
            if (v ~ /(api[_-]?key|secret|password|passwd|token)[^A-Za-z0-9]*[:=]|gh[pousr]_|github_pat_|glpat-|xox[abpr]-|sk-ant-|AKIA|AIza|PRIVATE KEY/) wh[k] = 1  # collation-ok: an awk regex under LC_ALL=C
            raw[k] = v
          }
          continue
        }
        if (substr(s, 1, 1) == "\"" || substr(s, 1, 1) == q) {
          c = substr(s, 1, 1)
          if (substr(s, 2, length(k) + 1) == k c) {
            r = substr(s, length(k) + 3)
            sub(/^[ \t]*/, "", r)
            if (substr(r, 1, 1) == ":" && !(k in odd)) odd[k] = c k c ":"
          }
          continue
        }
        if (index(s, k) == 1) {
          r = substr(s, length(k) + 1)
          if (r ~ /^[ \t]+:/ && !(k in odd)) odd[k] = k " :"
        }
      }
    }
    END {
      printf "fence%s%d\n", us, fence
      printf "link%s%d\n", us, link
      printf "cred%s%d\n", us, cred
      printf "lines%s%d\n", us, NR
      for (i = 1; i <= 4; i++) {
        k = keys[i]
        printf "n_%s%s%d\n", k, us, n[k] + 0
        if (n[k] > 0) printf "r_%s%s%s\n", k, us, raw[k]
        if (k in odd) printf "spell%sthe key %s is also written as %s, which these checks do not read\n", us, k, odd[k]
        if (k in wh) printf "w_%s%s1\n", k, us
        if (k in nospace) printf "spell%sthe key %s has no space after its colon, so a YAML reader takes the line for text or rejects the whole block\n", us, k
        if (n[k] > 1) printf "spell%sthe key %s appears %d times; these checks read the first, a YAML reader the last\n", us, k, n[k]
      }
    }' "$1"
}
US=$'\037'

# show <text> - sets SHOWN to <text> with every control byte as ?. A note's own
# text (a value, a file or link name) reaches the report, and a capture is
# untrusted: an escape sequence there could repaint or erase the lines around
# the count line. The bytes are listed one by one, not as a range, because
# bash 3.2 reads a range in a pattern by the locale's collating order.
CTRL_CHARS="$(printf '\001\002\003\004\005\006\007\010\011\012\013\014\015\016\017\020\021\022\023\024\025\026\027\030\031\032\033\034\035\036\037\177')"
show() {
  SHOWN="${1//[$CTRL_CHARS]/?}"
}

# True when the value is shaped like an ISO calendar date. The C4/C5 comparisons
# below are string comparisons, which are only date comparisons when both sides
# are YYYY-MM-DD. Without this guard a value like "Jan 5" or "2026-1-5" is
# compared as text, and a malformed stamp silently switches both checks off.
is_iso_date() {
  case "$1" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) return 0 ;;
    *) return 1 ;;
  esac
}

violations=0
files=0

report() {
  local shown_rel
  show "$1"; shown_rel="$SHOWN"
  show "$3"
  printf '%s — %s — %s\n' "$shown_rel" "$2" "$SHOWN"
  violations=$((violations + 1))
}

# folder_tier <rel> - sets FOLDER_TIER to the tier the folder a note sits in
# calls for, from the table in AGENTS.md section 3, or to nothing where that
# table names none. A variable, not printed, so no subshell is spent per note.
folder_tier() {
  case "$1" in
    01-inbox/*|10-daily/*|40-llm-wiki/raw/*) FOLDER_TIER=short ;;
    20-projects/*) FOLDER_TIER=medium ;;
    30-knowledge/*|31-standards/*|40-llm-wiki/wiki/*) FOLDER_TIER=long ;;
    *) FOLDER_TIER="" ;;
  esac
}

# yaml_scalar <value> - sets SCALAR to a value as note_facts's r_ line gives it
# (quotes still on), less an inline comment (whitespace, then #) and the quotes
# around what is left, so `tier: long   # short | medium | long`, which
# docs/customizing.md shows, and `tier: "long" # the "long" tier` both read as
# long. C4 and C5 read their dates through it too (since 1.7.0), so
# `last_verified: "2026-01-15"   # ...`, which docs/customizing.md also shows,
# is the date and not a malformed one.
yaml_scalar() {
  local v="$1" q rest
  case "$v" in
    \"*|\'*)
      # Quoted: the text up to the closing quote, whatever follows it.
      q="${v:0:1}" rest="${v:1}"
      case "$rest" in *"$q"*) v="${rest%%"$q"*}" ;; esac
      ;;
    *)
      v="${v%%[[:space:]]#*}"
      v="${v%"${v##*[![:space:]]}"}"
      ;;
  esac
  SCALAR="$v"
}

# The vault root as the file system has it, for telling where a link really
# points. Empty when it cannot be resolved, which link_target_ok reads as
# "cannot tell" and refuses.
ROOT_P="$(cd -P "$ROOT" 2>/dev/null && pwd -P)"

# link_target_ok <absolute path> - true when the path, a link or a path through
# one, resolves to something the full scan reads where it really is: a folder
# under one of this vault's content-tier folders and not in a templates folder
# there, or a .md file such a folder holds that is not a compaction stub in
# 20-projects/_logs. Sets LINK_WHY to the reason when it does not. Identity is
# tested with -ef against each tier folder, walking up from the resolved
# folder, so two spellings of one folder (a Windows short name, a different
# letter case) still match.
link_target_ok() {
  local p="$1" n=0 t d prev base="" sub="" isdir=0
  LINK_WHY=""
  LINK_REL=""
  if [ ! -e "$p" ]; then
    LINK_WHY="does not resolve"
    return 1
  fi
  if [ -d "$p" ]; then
    isdir=1
    d="$(cd -P "$p" 2>/dev/null && pwd -P)"
  else
    # Follow the chain of links to the last name, then resolve its folder. A
    # link readlink cannot read is refused rather than taken at its own name.
    while [ -L "$p" ]; do
      if [ "$n" -ge 40 ] || ! t="$(readlink "$p" 2>/dev/null)" || [ -z "$t" ]; then
        LINK_WHY="could not be resolved"
        return 1
      fi
      # A target spelled with a drive letter is absolute too: Git Bash's
      # readlink can give C:/... for a link Windows made.
      case "$t" in
        /*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:[\\/]*) slashed "$t"; p="$SLASHED" ;;
        *) p="${p%/*}/$t" ;;
      esac
      n=$((n + 1))
    done
    # The name the walk ended on has to be the file the link opens, or the
    # walk went wrong and its folder says nothing about the target.
    if ! [ "$p" -ef "$1" ]; then
      LINK_WHY="could not be resolved"
      return 1
    fi
    base="${p##*/}"
    # The trailing / keeps a target at the file system root, /x.md, from
    # becoming cd "", which some bash versions treat as staying where they are.
    d="$(cd -P "${p%/*}/" 2>/dev/null && pwd -P)"
  fi
  if [ -z "$d" ] || [ -z "$ROOT_P" ]; then
    LINK_WHY="could not be resolved"
    return 1
  fi
  prev=""
  while [ -n "$d" ] && [ "$d" != "$prev" ]; do
    for t in $TIERS; do
      if [ -d "$ROOT_P/$t" ] && [ ! -L "$ROOT_P/$t" ] && [ "$d" -ef "$ROOT_P/$t" ]; then
        # Under a tier. What the scan prunes there it never reads, so a link
        # to it is a note, or folder of notes, nobody checks.
        case "/$sub" in
          */templates/*) LINK_WHY="points into a templates folder, which the scan does not read"; return 1 ;;
        esac
        if [ "$isdir" -eq 0 ]; then
          # A note is *.md in any case (Release C), as the scan reads it.
          case "$base" in
            *.[mM][dD]) ;;
            *) LINK_WHY="points to $base, which is not a .md note"; return 1 ;;
          esac
          if [ "$t/$sub" = "20-projects/_logs/" ]; then
            case "$base" in
              compaction-*.md) LINK_WHY="points to a compaction stub, which the scan does not read"; return 1 ;;
            esac
          fi
          # Where the note really is, so named mode judges its folder's
          # tier by that and not by the folder the link sits in.
          LINK_REL="$t/$sub$base"
        fi
        return 0
      fi
    done
    [ "$d" -ef "$ROOT_P" ] && break
    prev="$d"
    sub="${d##*/}/$sub"
    d="${d%/*}"
  done
  LINK_WHY="points outside the vault's content-tier folders"
  return 1
}

# A backslash separates folders only on Windows (Git Bash, MSYS, Cygwin), where
# tab completion names 31-standards\x.md and a link Windows made can give
# C:\... as its target. Elsewhere it is a character a name may hold, so a path
# keeps it (Release C; a\b.md was reported as a/b.md, which is not there).
# bash's own machine type says msys or cygwin under every MSYS2 shell, Git
# Bash's included, at no cost. It is read from BASH_VERSINFO, which is read-only,
# not from OSTYPE, which bash takes from the environment when one is exported
# there (round 2 of the 1.7.2 review). uname covers a bash built otherwise, and
# its *_NT-* the MSYS2 shells (UCRT64_NT-..., CLANG64_NT-...) that do not start
# MINGW.
BACKSLASH_SEP=0
case "${BASH_VERSINFO[5]:-}" in *-msys*|*-cygwin*) BACKSLASH_SEP=1 ;; esac
if [ "$BACKSLASH_SEP" -eq 0 ]; then
  case "$(uname -s 2>/dev/null)" in MINGW*|MSYS*|CYGWIN*|*_NT-*) BACKSLASH_SEP=1 ;; esac
fi
# slashed <path> - sets SLASHED to the path with each backslash as a slash on
# Windows, and to the path unchanged elsewhere.
slashed() {
  if [ "$BACKSLASH_SEP" -eq 1 ]; then SLASHED="${1//\\//}"; else SLASHED="$1"; fi
}

# named_tier_rel <absolute path> - true when the path lies in one of this
# vault's content-tier folders, by identity rather than by spelling, so
# ./31-standards/x.md, a doubled slash or the other Windows spelling of the
# root count as well. Sets NAMED_REL to the path from the vault root, and
# NAMED_VIA_LINK to 1 when the note or a folder on the way to its tier folder,
# that folder included, is a link. Only then does the link rule apply: a note
# named plainly is checked whatever its name, as named mode always did.
named_tier_rel() {
  local f d sub="" t prev=""
  slashed "$1"; f="$SLASHED"
  d="${f%/*}"
  NAMED_REL=""
  NAMED_VIA_LINK=0
  [ -L "$f" ] && NAMED_VIA_LINK=1
  while [ -n "$d" ] && [ "$d" != "$prev" ]; do
    for t in $TIERS; do
      if [ -e "$ROOT/$t" ] && [ "$d" -ef "$ROOT/$t" ]; then
        { [ -L "$d" ] || [ -L "$ROOT/$t" ]; } && NAMED_VIA_LINK=1
        NAMED_REL="$t/$sub${f##*/}"
        return 0
      fi
    done
    [ -L "$d" ] && NAMED_VIA_LINK=1
    [ "$d" -ef "$ROOT" ] && return 1
    prev="$d"
    sub="${d##*/}/$sub"
    d="${d%/*}"
  done
  return 1
}

# Links a scan refused, each one a note or folder of notes that was not read.
refused=0
# 1 when find could not read a content-tier folder in full (1.7.1).
UNREAD_WALK=0
# Notes the full scan listed and could not read (Release C).
unreadable=0
refuse_link() {  # refuse_link <rel> <why>
  local shown_rel
  show "$1"; shown_rel="$SHOWN"
  show "$2"
  printf 'vault-check: %s is a link that %s, so what it holds was not checked.\n' "$shown_rel" "$SHOWN" >&2
  refused=$((refused + 1))
}

# Credential lines (since 1.11.0). A secret pasted or clipped into a note is
# named by note and line, so a person can redact it by hand, and never shown:
# the report reaches a terminal, the commit gate's output, the runners' logs
# and an agent's context. So grep -n's output goes straight to cut, which
# keeps the line number and drops the rest, only a field that is all digits is
# used, and no byte of a matching line is printed or logged. A hit changes no
# count and no exit
# code (AGENTS.md section 6): it is a report, as the archive lines are,
# because a pattern matches by shape and prose can trip it.
#
# The list is the one .github/workflows/ci.yml scans the template's own
# repository with, plus four prefixes from the Memory Defense list of
# hindsightai/hindsight (memory_defense.py at ff633e0): github_pat_, glpat-,
# xox[abpr]- and AIza. Each prefix is held to a word boundary there, ported
# here as a byte that cannot be part of a token, or the line's edge. ci.yml
# keeps its own copy, with the same four, and without the boundaries.
#
# grep -E, not awk: an interval such as {36} is read by every grep -E and not
# by the awk macOS shipped or old mawk. LC_ALL=C so each range is the ASCII
# bytes it names. -a so a note holding a NUL byte is read, not skipped as
# binary. note_facts's cred key decides which notes are read at all.
CRED_LABELS=()
CRED_RES=()
cred_pattern() {  # cred_pattern <label> <ERE>
  CRED_LABELS+=("$1")
  CRED_RES+=("$2")
}
cred_pattern 'key=value' "(api[_-]?key|secret|password|passwd|token)[[:space:]]*[:=][[:space:]]*[\"']?[A-Za-z0-9/+_-]{20,}"
cred_pattern 'GitHub token' '(^|[^A-Za-z0-9_])gh[pousr]_[A-Za-z0-9]{36}([^A-Za-z0-9_]|$)'  # collation-ok: grep ERE under LC_ALL=C
cred_pattern 'GitHub fine-grained token' '(^|[^A-Za-z0-9_])github_pat_[A-Za-z0-9_]{60,}'  # collation-ok: grep ERE under LC_ALL=C
cred_pattern 'GitLab token' '(^|[^A-Za-z0-9_])glpat-[A-Za-z0-9_-]{20,}'  # collation-ok: grep ERE under LC_ALL=C
cred_pattern 'Slack token' '(^|[^A-Za-z0-9_])xox[abpr]-[0-9A-Za-z-]{10,}'  # collation-ok: grep ERE under LC_ALL=C
cred_pattern 'Anthropic key' '(^|[^A-Za-z0-9_])sk-ant-[A-Za-z0-9_-]{20,}'  # collation-ok: grep ERE under LC_ALL=C
cred_pattern 'AWS access key id' '(^|[^A-Za-z0-9_])AKIA[0-9A-Z]{16}([^A-Za-z0-9_]|$)'  # collation-ok: grep ERE under LC_ALL=C
cred_pattern 'Google API key' '(^|[^A-Za-z0-9_])AIza[0-9A-Za-z_-]{35}([^A-Za-z0-9_]|$)'  # collation-ok: grep ERE under LC_ALL=C
cred_pattern 'private key block' '-----BEGIN [A-Z ]*PRIVATE KEY-----'

# What the scan found, printed after the count line: one line per hit, and how
# many notes grep could not read.
CRED_OUT=""
cred_hits=0
cred_degraded=0
# What a C4-C7 line prints in place of a value note_facts flagged (w_<key>).
CRED_WITHHELD='(withheld: it looks like a credential)'

# cred_unread <shown rel> <why> - the note could not be scanned, said on stderr
# and counted for the DEGRADED line after the count line.
cred_unread() {
  printf 'vault-check: the credential scan could not read %s (%s), so it was not checked for credentials.\n' "$1" "$2" >&2
  cred_degraded=$((cred_degraded + 1))
}

# cred_scan <file> <rel> - adds a report line to CRED_OUT for each line of the
# note a pattern matches. One grep -q over every pattern first, which prints
# nothing, so a note the prefilter sent here for a word in prose costs one
# process; the patterns one at a time only when it matched. Anything but a
# clean answer is not "no match", and none of the note's hits is reported then:
# grep exiting 2 or more (an error, or 127 when it is not installed), cut
# failing, a match that gave no line number, or a field that is not all
# digits, which is what a grep told to print context lines (GREP_OPTIONS, or a
# wrapper) gives, with the matching text in it. The note counts as one the
# scan could not read. So a field that is not a number is never printed.
cred_scan() {
  local file="$1" max="${3:-0}" i=0 nums n prev rc shown_rel out="" hits=0
  local -a args
  show "$2"; shown_rel="$SHOWN"
  args=()
  while [ "$i" -lt "${#CRED_RES[@]}" ]; do
    args+=(-e "${CRED_RES[$i]}")
    i=$((i + 1))
  done
  LC_ALL=C grep -aqE "${args[@]}" -- "$file" 2>/dev/null
  rc=$?
  [ "$rc" -eq 1 ] && return
  if [ "$rc" -ne 0 ]; then
    cred_unread "$shown_rel" "grep exited $rc"
    return
  fi
  i=0
  while [ "$i" -lt "${#CRED_RES[@]}" ]; do
    # 199 when cut failed, so an empty result from a broken cut is not read
    # as no match.
    nums="$(LC_ALL=C grep -anE -e "${CRED_RES[$i]}" -- "$file" 2>/dev/null | cut -d: -f1
      s=("${PIPESTATUS[@]}"); [ "${s[1]}" = 0 ] || exit 199; exit "${s[0]}")"
    rc=$?
    if [ "$rc" -eq 199 ]; then
      cred_unread "$shown_rel" "cut failed"
      return
    elif [ "$rc" -ge 2 ]; then
      cred_unread "$shown_rel" "grep exited $rc"
      return
    elif [ "$rc" -eq 0 ] && [ -z "$nums" ]; then
      cred_unread "$shown_rel" "grep matched and gave no line number"
      return
    fi
    # Line by line by parameter expansion, not word splitting, so nothing in
    # the output is ever taken for a glob. A number must also be one of the
    # note's lines, and rise, as grep -n's do: a grep that dropped -n would
    # give note text that happens to be digits.
    prev=0
    while [ -n "$nums" ]; do
      n="${nums%%$'\n'*}"
      case "$nums" in
        *$'\n'*) nums="${nums#*$'\n'}" ;;
        *) nums="" ;;
      esac
      case "$n" in
        ''|*[!0123456789]*)
          cred_unread "$shown_rel" "grep gave something other than a line number"
          return
          ;;
      esac
      if [ "${#n}" -gt 18 ] || [ "$n" -le "$prev" ] || [ "$n" -gt "$max" ]; then
        cred_unread "$shown_rel" "grep gave a line number the note does not have"
        return
      fi
      prev="$n"
      out+="vault-check: $shown_rel:$n — possible credential (${CRED_LABELS[$i]}); do not open this line, redact it by hand. An agent must not Read or quote it."$'\n'
      hits=$((hits + 1))
    done
    i=$((i + 1))
  done
  CRED_OUT+="$out"
  cred_hits=$((cred_hits + hits))
}

check_note() {
  local file="$1" rel="${2:-}" facts line key val created="" verified="" created_ok verified_ok tierv typev
  local fence=0 haslink=0 n_tier=0 n_type=0 r_tier="" r_type="" spells="" cred=0 nlines=0
  local w_tier=0 w_type=0 w_created=0 w_verified=0 shown_v
  files=$((files + 1))
  [ -n "$rel" ] || rel="${file#"$ROOT"/}"

  # One pass over the note, split here by parameter expansion: a here-document
  # can make bash write a temporary file, and this checker writes nothing.
  facts="$(note_facts "$file")"
  while [ -n "$facts" ]; do
    line="${facts%%$'\n'*}"
    case "$facts" in
      *$'\n'*) facts="${facts#*$'\n'}" ;;
      *) facts="" ;;
    esac
    key="${line%%"$US"*}" val="${line#*"$US"}"
    case "$key" in
      fence) fence="$val" ;;
      link) haslink="$val" ;;
      cred) cred="$val" ;;
      lines) nlines="$val" ;;
      w_tier) w_tier=1 ;;
      w_type) w_type=1 ;;
      w_created) w_created=1 ;;
      w_last_verified) w_verified=1 ;;
      n_tier) n_tier="$val" ;;
      n_type) n_type="$val" ;;
      r_created) yaml_scalar "$val"; created="$SCALAR" ;;
      r_last_verified) yaml_scalar "$val"; verified="$SCALAR" ;;
      r_tier) r_tier="$val" ;;
      r_type) r_type="$val" ;;
      spell) spells+="$val"$'\n' ;;
    esac
  done

  # Before the C1 return below: a note with no frontmatter can hold a pasted
  # secret as well as any other.
  [ "$cred" = 1 ] && cred_scan "$file" "$rel" "$nlines"

  if [ "$fence" != 1 ]; then
    report "$rel" "C1" "first line is not a bare --- fence"
    # Without an opening fence there is no frontmatter to inspect; C2-C5 would
    # otherwise read the note body and report nonsense.
    return
  fi

  [ "$n_tier" -eq 0 ] && report "$rel" "C2" "frontmatter has no 'tier:' key"
  [ "$n_type" -eq 0 ] && report "$rel" "C3" "frontmatter has no 'type:' key"

  # What the keys say, not only that they are there (C6-C9). Advisory WARNING
  # lines from 1.7.0 to 1.7.9, violations since 1.8.0.
  folder_tier "$rel"
  if [ "$n_tier" -gt 0 ]; then
    yaml_scalar "$r_tier"
    tierv="$SCALAR"
    case "$tierv" in
      short|medium|long)
        if [ -n "$FOLDER_TIER" ] && [ "$tierv" != "$FOLDER_TIER" ]; then
          report "$rel" "C6" "tier is $tierv, but the folder it is in holds $FOLDER_TIER-tier notes"
        fi
        ;;
      *)
        shown_v="$tierv"; [ "$w_tier" = 1 ] && shown_v="$CRED_WITHHELD"
        report "$rel" "C6" "tier '$shown_v' is not short, medium or long" ;;
    esac
  fi
  if [ "$n_type" -gt 0 ]; then
    yaml_scalar "$r_type"
    typev="$SCALAR"
    case "$typev" in
      reference|daily|project-log|moc|standard|wiki-entity) ;;
      *)
        shown_v="$typev"; [ "$w_type" = 1 ] && shown_v="$CRED_WITHHELD"
        report "$rel" "C7" "type '$shown_v' is not one of reference, daily, project-log, moc, standard, wiki-entity" ;;
    esac
  fi
  if [ "$FOLDER_TIER" = long ] && [ "$haslink" != 1 ]; then
    report "$rel" "C8" "a long-tier note with no [[wikilink]] to a peer or an index"
  fi
  while [ -n "$spells" ]; do
    report "$rel" "C9" "${spells%%$'\n'*}"
    spells="${spells#*$'\n'}"
  done

  # An empty value is treated as absent. A bare `last_verified:` compares as ""
  # against created, and "" sorts before every date, which would invent a C4
  # violation for a key that carries no claim at all. Templates ship
  # `last_verified: ""` for exactly this reason: no stamp until a real re-probe.
  created_ok=0
  verified_ok=0
  if [ -n "$created" ]; then
    if is_iso_date "$created"; then created_ok=1
    else
      shown_v="$created"; [ "$w_created" = 1 ] && shown_v="$CRED_WITHHELD"
      report "$rel" "C4" "created '$shown_v' is not a YYYY-MM-DD date"
    fi
  fi
  if [ -n "$verified" ]; then
    if is_iso_date "$verified"; then verified_ok=1
    else
      shown_v="$verified"; [ "$w_verified" = 1 ] && shown_v="$CRED_WITHHELD"
      report "$rel" "C5" "last_verified '$shown_v' is not a YYYY-MM-DD date"
    fi
  fi

  # ISO YYYY-MM-DD sorts lexicographically, so string comparison is the date
  # comparison — no date parsing, no locale dependency. TODAY is the local date,
  # so a stamp made in a timezone ahead of this machine's can read as one day in
  # the future for a few hours; that is a reason to look, not a defect.
  if [ "$created_ok" -eq 1 ] && [ "$verified_ok" -eq 1 ] && [ "$verified" \< "$created" ]; then
    report "$rel" "C4" "last_verified $verified is earlier than created $created"
  fi

  if [ "$verified_ok" -eq 1 ] && [ "$verified" \> "$TODAY" ]; then
    report "$rel" "C5" "last_verified $verified is later than today $TODAY"
  fi
}

missing=0
if [ "${#NAMED[@]}" -gt 0 ]; then
  for file in "${NAMED[@]}"; do
    # The drive letter is spelled out rather than written as a range. A range
    # follows the locale's collating order, where a letter carrying an accent
    # sorts beside the letter it is built from and so falls inside A-Z, which
    # would read a relative name beginning with such a letter and a colon as an
    # absolute path on one platform and not on another.
    case "$file" in /*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:[\\/]*) ;; *) file="$ROOT/$file" ;; esac
    # Opened, not asked about: Git Bash answers [ -r ] from mode bits, so a
    # note whose Windows ACL denies reading passed it and was reported as a C1
    # (round 1 of the 1.7.2 review). The -f first keeps a FIFO from blocking.
    # true, not ":": a failed redirection on a special builtin such as ":"
    # ends a shell in POSIX mode, and with it the run, with 1 (round 3).
    if [ ! -f "$file" ] || ! { true < "$file"; } 2>/dev/null; then
      show "$file"
      printf 'vault-check: %s is not a readable file, so it was not checked.\n' "$SHOWN" >&2
      missing=$((missing + 1))
      continue
    fi
    # A note named inside a content tier is held to the full scan's rule for
    # links (since 1.7.0): it is read only when it really lies where the scan
    # reads it, so the two modes agree about the same note. Inside a tier is
    # decided by identity, not spelling, so ./31-standards/x.md or the other
    # Windows spelling of the root count too, and the path from the root is
    # what C6 and C8 read. A note named anywhere else is checked as
    # it always was.
    if named_tier_rel "$file"; then
      # Backslashes as slashes for the link walk, which splits on /: Windows
      # tab completion names 31-standards\x.md. Only there (Release C).
      LINK_REL=""
      slashed "$file"
      if [ "$NAMED_VIA_LINK" -eq 1 ] && ! link_target_ok "$SLASHED"; then
        show "$file $LINK_WHY"
        printf 'vault-check: %s, so it was not checked.\n' "$SHOWN" >&2
        refused=$((refused + 1))
        continue
      fi
      # Through an accepted link, the folder the note really is in decides its
      # tier for C6 and C8, as it does in the full scan.
      check_note "$file" "${LINK_REL:-$NAMED_REL}"
    else
      check_note "$file"
    fi
  done
else
  # Paths relative to the root, never absolute: the prune patterns are matched
  # against the whole path, so before 1.7.0 a vault under any folder named
  # templates matched '*/templates/*' at its root and scanned nothing, and a
  # compaction-*.md note in any tier was pruned as if it were a stub. The
  # templates prune now applies inside a tier and the stub prune in
  # 20-projects/_logs only.
  #
  # find does not follow links (no -L, no -H), so it never reads a note twice
  # or walks out of the vault. Every link it meets that could be a note or a
  # folder of notes is then checked on its own: one whose real target is
  # something this walk reads where it is (link_target_ok) is fine, and one
  # that dangles or points anywhere else (a synced folder outside the vault, a
  # template, a file that is no .md note) is refused, and the run exits 2. A
  # link to a file under another name than *.md, an image say, is no note and
  # is left alone, and so is a dangling one whose name has an extension other
  # than .md. Before 1.7.0 a linked tier folder or note was skipped without a
  # word.
  #
  # The stub prune matches only directly in 20-projects/_logs: find's * crosses
  # a /, so the pattern alone would also prune a folder named compaction-*.
  # A templates entry is pruned by its own name too, so one that is a link (a
  # shared templates folder) is skipped as a real one is, not refused: the scan
  # reads neither. The retry below keeps the same prune, so they agree on scope.
  TIER_NAMES=()
  for d in $TIERS; do
    { [ -d "$ROOT/$d" ] || [ -L "$ROOT/$d" ]; } && TIER_NAMES+=("$d")
  done
  # -print0 / read -d '': several vault notes have spaces in their filenames.
  #
  # One walk lists the notes and the links together (Release C). There were
  # two, one for each, which read a large vault twice and could disagree about
  # a note made or removed between them. A note is a file named *.md in any
  # case, as the lint takes it, so X.MD is read too (it was passed over).
  #
  # find's own status comes back as a last record, //find-status=<n>, because
  # a process substitution's status is lost and bash 3.2 cannot wait for one.
  # No path find prints here can begin with //, since each begins with a tier
  # name. A folder find could not read used to leave the scan short with exit
  # 0 (1.7.1); now the run says so and exits 2 unless a note violates an
  # invariant, as for a refused link. A walk that never reported is treated as
  # one that failed.
  FIND_RC=""
  WALK_N=0
  WALK_L=0
  while IFS= read -r -d '' file; do
    case "$file" in //find-status=*) FIND_RC="${file#//find-status=}"; continue ;; esac
    if [ -L "$ROOT/$file" ]; then
      WALK_L=$((WALK_L + 1))
      case "$file" in
        *.[mM][dD]) ;;
        *)
          if [ -d "$ROOT/$file" ]; then
            :
          elif [ -e "$ROOT/$file" ]; then
            continue
          else
            case "${file##*/}" in *.*) continue ;; esac
          fi
          ;;
      esac
      link_target_ok "$ROOT/$file" || refuse_link "$file" "$LINK_WHY"
      continue
    fi
    # Only a note's name can be a note: an entry the walk listed as a link and
    # that was replaced or removed before the test above is no note unless so
    # named.
    case "$file" in *.[mM][dD]) ;; *) continue ;; esac
    WALK_N=$((WALK_N + 1))
    # A note the walk lists and this account cannot read is not a note with
    # no fence: nothing in it was checked, so the run says so and exits 2
    # unless a note violates an invariant, as named mode does for the same
    # note (Release C; it was reported as a C1). Opened rather than asked
    # about with [ -r ], which Git Bash answers from mode bits alone. The -f
    # first, as in named mode: a FIFO put where the walk listed a note blocked
    # the scan on the open (round 2 of the 1.7.2 review).
    if [ ! -f "$ROOT/$file" ] || ! { true < "$ROOT/$file"; } 2>/dev/null; then
      show "$file"
      printf 'vault-check: %s is not a readable file, so it was not checked.\n' "$SHOWN" >&2
      unreadable=$((unreadable + 1))
      continue
    fi
    check_note "$ROOT/$file" "$file"
  done < <(cd "$ROOT" && find "${TIER_NAMES[@]}" \( -path '*/templates' -o -path '*/templates/*' -o \( -type f -path '20-projects/_logs/compaction-*.md' ! -path '20-projects/_logs/*/*' \) \) -prune -o \( -type l -o -type f -iname '*.md' \) -print0; printf '//find-status=%s\0' "$?")
  if [ "$FIND_RC" != 0 ]; then
    # find also fails when a file vanishes between being listed and being
    # read, which a sync client or an editor's temporary file does all the
    # time, and that leaves no folder unread. One more walk tells the two
    # apart: a folder find cannot read fails it again (round 1 of the 1.7.1
    # review). It counts the notes and the links the walk would have found,
    # too, because a folder that could not be read a moment ago and can now,
    # such as a cloud placeholder or a network share, passes a walk that only
    # asks whether it fails. More now than the walk found means some were
    # never read; a file that vanished only makes a count smaller (rounds 2 and
    # 3). Known limits: files vanishing between the walks can cancel out an
    # unread folder's count, and a note made between them reads as unread.
    RETRY_N=0
    RETRY_L=0
    RETRY_RC=""
    while IFS= read -r -d '' file; do
      case "$file" in //find-status=*) RETRY_RC="${file#//find-status=}"; continue ;; esac
      if [ -L "$ROOT/$file" ]; then RETRY_L=$((RETRY_L + 1)); else RETRY_N=$((RETRY_N + 1)); fi
    done < <(cd "$ROOT" && find "${TIER_NAMES[@]}" \( -path '*/templates' -o -path '*/templates/*' -o \( -type f -path '20-projects/_logs/compaction-*.md' ! -path '20-projects/_logs/*/*' \) \) -prune -o \( -type l -o -type f -iname '*.md' \) -print0 2>/dev/null; printf '//find-status=%s\0' "$?")
    if [ "$RETRY_RC" = 0 ] && [ "$RETRY_N" -le "$WALK_N" ] && [ "$RETRY_L" -le "$WALK_L" ]; then
      printf 'vault-check: find reported an error and a second walk read every folder, so a file most likely vanished while it was read; the scan is taken as complete.\n' >&2
    else
      UNREAD_WALK=1
      printf 'vault-check: find could not read every content-tier folder (status %s; a second walk gave status %s and found %s note(s) where %s were listed and %s link(s) where %s were), so the notes in what it could not read were not checked. Its own message above names what it could not read.\n' \
        "${FIND_RC:-none}" "${RETRY_RC:-none}" "$RETRY_N" "$WALK_N" "$RETRY_L" "$WALK_L" >&2
    fi
  fi
fi

printf 'vault-check: %s violation(s) across %s file(s) checked (as of %s).\n' \
  "$violations" "$files" "$TODAY"

# A link refused above is a note, or folder of notes, the count does not
# cover, so it is said on stdout beside the count as well as on stderr, for a
# caller that reads only the first.
if [ "$refused" -gt 0 ]; then
  printf 'vault-check: %s link(s) refused, so what they hold was not checked; stderr names them, and the exit code is 2 unless a note violates an invariant.\n' "$refused"
fi
# The same for a note the full scan could not read (Release C).
if [ "$unreadable" -gt 0 ]; then
  printf 'vault-check: %s note(s) could not be read, so they were not checked; stderr names them, and the exit code is 2 unless a note violates an invariant.\n' "$unreadable"
fi
# The same for a folder find could not read, on stdout beside the count for
# the same reason (1.7.1).
if [ "$UNREAD_WALK" -eq 1 ]; then
  printf 'vault-check: a content-tier folder could not be read in full, so the notes in it were not checked; stderr says which, and the exit code is 2 unless a note violates an invariant.\n'
fi
# Credential lines, in both modes, and nothing at all when there is neither a
# hit nor a note the scan could not read, so a clean run prints what it did
# before 1.11.0. Neither changes the exit code.
if [ "$cred_hits" -gt 0 ]; then
  printf '%s' "$CRED_OUT"
  printf 'vault-check: %s possible credential(s) named above, by note and line only; the exit code does not change for them.\n' "$cred_hits"
fi
if [ "$cred_degraded" -gt 0 ]; then
  printf 'vault-check: DEGRADED - the credential scan could not run over %s note(s) (grep or cut failed, or grep gave something other than line numbers), so this run says nothing about credentials in them; stderr names them.\n' "$cred_degraded"
fi

# A scan that examined nothing proves nothing. Fail it, so a caller that only
# reads the exit code - a CI step, a pre-commit hook, an agent - cannot mistake
# a path or folder-name problem for a clean vault.
if [ "$files" -eq 0 ]; then
  if [ "$refused" -gt 0 ]; then
    # Some were refused as links, and any others could not be read, each said
    # above; the root is not the cause (round 3 of the 1.7.2 review).
    printf 'vault-check: VACUOUS - no notes were scanned, so this is not a pass: every note was refused as a link or could not be read, as said above. Check where each link leads, and the paths and permissions of the rest.\n' >&2
  elif [ "$unreadable" -gt 0 ]; then
    # The notes are there; none of them could be opened, as said above.
    printf 'vault-check: VACUOUS - no notes were scanned, so this is not a pass: every note the scan found could not be read. Check their permissions.\n' >&2
  elif [ "$missing" -gt 0 ]; then
    # Named mode: the lines above name each note that could not be read, which
    # may be there and closed to this account (round 2 of the 1.7.2 review).
    printf 'vault-check: VACUOUS - no notes were scanned, so this is not a pass: no note named could be read, as said above. Check each path and its permissions, and CLAUDE_PROJECT_DIR for a path relative to the root.\n' >&2
  else
    printf 'vault-check: VACUOUS - no notes were scanned, so this is not a pass. Check CLAUDE_PROJECT_DIR and the TIERS list.\n' >&2
  fi
  exit 2
fi

# last_pass_commit <pass> <format>: the newest commit with that pass's trailer,
# or nothing when there is none. Returns 1 when git could not read the history.
# git log also fails on a branch with no commit yet, where "none" is the true
# answer, and only git's message tells the two apart. LC_ALL=C keeps that message
# in English; no test holds that, because it needs a git with translations. Any
# other message counts as a failed read, so a wording this does not know ends as
# "unknown" and never as "no pass".
#
# grep.patternType is pinned because --grep honours it from the user config,
# and the anchors in the pattern are load bearing. Somebody carrying
# grep.patternType=fixed in their own git config would otherwise be told
# that no retention pass is in the history straight after a pass ran, which
# is a wrong answer in the reassuring direction.
last_pass_commit() {
  local git_log
  git_log=(git -C "$ROOT" -c core.fsmonitor=false -c log.showSignature=false -c grep.patternType=basic
    log -1 --grep="^Vault-Pass: $1\$" --format="$2")
  LC_ALL=C GIT_TERMINAL_PROMPT=0 GIT_NO_REPLACE_OBJECTS=1 "${git_log[@]}" 2>/dev/null && return 0
  case "$(LC_ALL=C GIT_TERMINAL_PROMPT=0 GIT_NO_REPLACE_OBJECTS=1 "${git_log[@]}" 2>&1 >/dev/null)" in
    *'does not have any commits yet'*) return 0 ;;
  esac
  return 1
}

# What the retention pass has taken out of the live tiers. 99-archive is not a
# content tier and nothing above scans it, so without this line a note that has
# been archived simply disappears from every count this script prints, and there
# is no way to tell an archived vault from one that lost notes. Reported on a
# full scan only, because a scan of named notes is answering a different
# question. It changes no count and no exit code.
if [ "${#NAMED[@]}" -eq 0 ]; then
  archived=0
  if [ -d "$ROOT/99-archive" ]; then
    archived="$(find "$ROOT/99-archive" -type f -iname '*.md' 2>/dev/null | awk 'END { print NR + 0 }')"
  fi
  printf 'vault-check: 99-archive/ holds %s note(s) on disk.\n' "$archived"
  # Replace refs off and hooks and fsmonitor out of the way, for the same reason
  # the runners do it. The vault has to be the top of its own repository, or the
  # history being read belongs to something else.
  pass_line=""
  pass_known=0
  if ! command -v git >/dev/null 2>&1; then
    pass_line="The last retention pass is unknown (git is not installed)."
  elif ! git_top="$(GIT_TERMINAL_PROMPT=0 git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null)" || [ -z "$git_top" ]; then
    pass_line="The last retention pass is unknown (this vault is not in a git repository)."
  elif [ "$(cd "$git_top" 2>/dev/null && pwd -P)" != "$(cd "$ROOT" 2>/dev/null && pwd -P)" ]; then
    pass_line="The last retention pass is unknown (this vault is not the top of its own repository)."
  elif [ "$(GIT_TERMINAL_PROMPT=0 git -C "$ROOT" rev-parse --is-shallow-repository 2>/dev/null)" = true ]; then
    pass_line="The last retention pass is unknown (this is a shallow clone, so the history is incomplete)."
  else
    if ! last_pass="$(last_pass_commit retention '%h%x09%cs')"; then
      pass_line="The last retention pass is unknown (git could not read the history)."
    elif [ -z "$last_pass" ]; then
      pass_line="No retention pass is in this repository's history."
    else
      moved="$(GIT_TERMINAL_PROMPT=0 GIT_NO_REPLACE_OBJECTS=1 git -C "$ROOT" \
        -c core.fsmonitor=false -c log.showSignature=false -c grep.patternType=basic \
        log -1 --grep='^Vault-Pass: retention$' --format=%B 2>/dev/null \
        | awk '/^Vault-Retention-Move: / { n++ } END { print n + 0 }')"
      pass_line="The last retention pass ($(printf '%s' "$last_pass" | cut -f1) on $(printf '%s' "$last_pass" | cut -f2)) moved $moved note(s)."
    fi
    pass_known=1
  fi
  printf 'vault-check: %s\n' "$pass_line"

  # When the dream and promotion passes last committed a note. A scheduled task
  # that was turned off leaves nothing in the vault to notice. Every dream pass
  # that succeeds writes a journal, but the journal is committed only where git
  # does not ignore it, and a promotion pass that promotes nothing commits
  # nothing, so this says what the history holds and leaves the judgement to the
  # reader. Left out only where neither read could mean anything: outside a
  # repository and in a shallow clone. When git reports an error it is printed,
  # because one pass's commit can lie above the damage and its date is still true.
  if [ "$pass_known" -eq 1 ]; then
    agent_line=""
    for agent_pass in dream promotion; do
      if last_pass="$(last_pass_commit "$agent_pass" '%h on %cs, %cr')"; then
        last_pass="${last_pass:-none in this history}"
      else
        last_pass="unknown (git could not read the history)"
      fi
      agent_line="$agent_line${agent_line:+; }$agent_pass $last_pass"
    done
    printf 'vault-check: Last notes committed by a scheduled pass: %s.\n' "$agent_line"
  fi

  # Which template version this vault records, in the same shape as the
  # lines above: it reports, it does not judge, and it changes no count and no
  # exit code. Deliberately it does NOT hash anything. Reading every template
  # file would put dozens of file reads into the command people run most often,
  # and would give this script a second job. `vault-update.sh --status` answers
  # the drift question, and this line says where to ask it.
  tmpl_line="No template provenance marker, so which template version this vault came from is unknown."
  tmpl_manifest="$ROOT/.claude/template-manifest"
  if [ -f "$tmpl_manifest" ] && [ -r "$tmpl_manifest" ]; then
    # Filtered to digits and dots, not merely read. This line goes into the
    # command people run most often and its wording is quoted in three
    # documents, and a field with no whitespace in it can still carry escape
    # bytes. An unfiltered version could therefore repaint or erase the report
    # around it. Anything else falls through to the line that says the manifest
    # names no version, which is true of a version this cannot print.
    tmpl_version="$(LC_ALL=C awk '
      { sub(/\r$/, "") }
      $1 == "version" {
        if ($2 ~ /^[0-9][0-9.]*$/ && index($2, "..") == 0 && substr($2, length($2)) != ".") print $2
        exit
      }' "$tmpl_manifest")"
    if [ -n "$tmpl_version" ]; then
      # Spelled as a command that runs. Every other command in this repository
      # is written with its path, and three documents quote this line verbatim,
      # so a bare script name would appear four times as something that gives
      # "command not found" when it is pasted.
      tmpl_line="This vault records template version $tmpl_version. Run bash .claude/scripts/vault-update.sh --status for what has changed since, and see docs/updating.md for where to fetch a newer release."
    else
      tmpl_line="$ROOT/.claude/template-manifest names no version, so which template version this vault came from is unknown."
    fi
  fi
  printf 'vault-check: %s\n' "$tmpl_line"
fi

[ "$violations" -gt 0 ] && exit 1
# A named note that could not be read is the checker failing to run over that
# note, not the note being wrong, so it is a 2 and not a 1. The distinction
# matters most to the runners, which name exactly the files a pass is about to
# commit. A 1 tells them a note they wrote is bad. A 2 tells them a path is
# wrong, and those want different answers from whoever reads the log. A link
# the full scan refused is the same kind of answer: notes it did not read.
[ "$missing" -gt 0 ] && exit 2
[ "$refused" -gt 0 ] && exit 2
# And a note the full scan listed and could not read (Release C).
[ "$unreadable" -gt 0 ] && exit 2
# And a content-tier folder find could not read in full (1.7.1).
[ "$UNREAD_WALK" -eq 1 ] && exit 2
exit 0
