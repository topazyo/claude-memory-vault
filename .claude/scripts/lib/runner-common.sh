#!/usr/bin/env bash
# .claude/scripts/lib/runner-common.sh
#
# Shared helpers for the scheduled runners (dream-pass.sh, promotion-pass.sh).
# Sourced, not executed. Bash 3.2 compatible (macOS /bin/bash), no GNU-only
# flags, no jq.
#
# The runners exist to make an UNATTENDED agent run trustworthy, and each helper
# below closes one way such a run fails quietly:
#
#   ts                 an undated log cannot tell last night from last month
#   run_with_watchdog  a hung run never exits, so the next run never starts
#   snapshot_tree      an agent told "write only X" is trusting a prompt; the
#   changed_paths      snapshot diff turns that instruction into a detected fence
#   containment        a fence that only reports leaves a planted file in place
#   agent_preflight    a harness that cannot enforce a tool allowlist must not
#                      run an unattended pass unless someone said so on purpose
#   write_agent_prompt / run_agent   one invocation path per harness kind

# Portable ISO-8601 timestamp. `date -Iseconds` is a GNU extension: BSD/macOS
# date has no -I flag, and an unguarded call yields an empty string.
ts() {
  date -Iseconds 2>/dev/null || date +%Y-%m-%dT%H:%M:%S%z
}

RUNNER_UNAME="$(uname -s 2>/dev/null)"

# Set only by memory_override, so a value from the environment cannot reach
# run_agent, even under a runner that never calls memory_override.
unset AGENT_SETTINGS_FILE
# Set only by a runner, from snap_manifest, so a value from the environment
# cannot stand in for the record of its folder that run_agent requires.
unset SNAP_SEALS
# Set only by log_outside_links, so a value from the environment can neither put
# a note into a tripwire nor keep the log from being moved.
unset LOG_MOVED_NOTE
# Set only by fence_tools_pin (1.7.5), so a value from the environment can name
# neither the hash tool nor the cksum the fence runs.
unset RUNNER_SNAP_TOOL RUNNER_CKSUM
# Set only by a runner, from steering_imports (1.7.5), so a value from the
# environment cannot choose which notes count as steering files.
unset STEERING_IMPORTS_FILE

# Git's variables for one repository are cleared here, before any function
# runs. GIT_DIR beats discovery and git -C changes only the working directory,
# so with GIT_DIR exported a dream pass committed its journal into that other
# repository (measured in command mode on 1.4.0 and 1.4.1), and git_preflight
# could not see it: git then takes the vault as that repository's work tree. The
# list is git's own, the names git rev-parse --local-env-vars prints (git
# 2.55.0), which git clears itself when it moves into another repository. It is
# written out rather than asked of git, so loading the library runs no git.
# GIT_REPO_ENV_SET keeps the names that were set, for git_env_warning. This
# reaches the three runners; vault-check.sh and vault-update.sh source the
# library inside a subshell, so their own git calls are not covered.
#
# Kept: GIT_CEILING_DIRECTORIES and GIT_DISCOVERY_ACROSS_FILESYSTEM change only
# where discovery stops, and a pass commits only when git's top level is the
# vault itself (git_preflight), so they can make the vault read as no
# repository, never move the commit. GIT_CONFIG_GLOBAL, GIT_CONFIG_SYSTEM,
# GIT_CONFIG_NOSYSTEM, GIT_EXEC_PATH, GIT_SSH* and GIT_TRACE* are the account's
# own configuration and tools, trusted as its ~/.gitconfig and PATH are. Such a
# configuration can run commands, so it must lie outside the vault. GIT_NAMESPACE
# names the refs a server advertises, and GIT_ATTR_SOURCE a tree of this
# repository.
#
# The MSYS switches go too. Git Bash converts a POSIX path in an argument or an
# environment variable before git.exe sees it. With MSYS2_ARG_CONV_EXCL covering
# core., git was handed core.hooksPath=/c/... and looked for its hooks in a
# folder under the drive root (measured in Git Bash); MSYS2_ENV_CONV_EXCL does
# the same to the GIT_INDEX_FILE the retention runner hands git, and
# MSYS_NO_PATHCONV=1 turns every conversion off. Each place this library wants
# no conversion says so on the command itself.
GIT_REPO_ENV_VARS="GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_PARAMETERS
  GIT_CONFIG_COUNT GIT_OBJECT_DIRECTORY GIT_DIR GIT_WORK_TREE GIT_IMPLICIT_WORK_TREE
  GIT_GRAFT_FILE GIT_INDEX_FILE GIT_NO_REPLACE_OBJECTS GIT_REPLACE_REF_BASE GIT_PREFIX
  GIT_SHALLOW_FILE GIT_COMMON_DIR"
GIT_REPO_ENV_SET=
for runner_git_var in $GIT_REPO_ENV_VARS; do
  [ -n "${!runner_git_var+x}" ] && GIT_REPO_ENV_SET="${GIT_REPO_ENV_SET:+$GIT_REPO_ENV_SET }$runner_git_var"
done
unset runner_git_var $GIT_REPO_ENV_VARS MSYS_NO_PATHCONV MSYS2_ARG_CONV_EXCL MSYS2_ENV_CONV_EXCL
# GLOBIGNORE drops the names it matches from every glob, so set before the
# library loads it would hide entries from both records of the runner's folder
# (snap_manifest), which would then agree. bash 5.3 does not take it from the
# environment (measured in Git Bash and on Linux); bash 3.2 is unmeasured, and
# a script that sources this library may have set it.
unset GLOBIGNORE

# is_windows_bash
# True under Git Bash, MSYS or Cygwin, where a native Windows process is stopped
# with taskkill rather than a signal.
is_windows_bash() {
  case "$RUNNER_UNAME" in MINGW*|MSYS*|CYGWIN*) return 0 ;; *) return 1 ;; esac
}

# file_size <file>
# The size in bytes, or 0 when the file is missing.
file_size() {
  local n
  n="$(wc -c < "$1" 2>/dev/null | tr -d ' ')"
  printf '%s\n' "${n:-0}"
}

# new_uuid
# A random version 4 UUID. It is the session id Claude Code is started with, and
# the nonce that finds the pass's processes after a kill. Falls back to
# checksums of the time, the pid and $RANDOM when /dev/urandom cannot be read.
new_uuid() {
  local hex i
  hex="$(od -An -tx1 -N16 /dev/urandom 2>/dev/null | tr -d ' \n')"
  # Spelled out rather than 0-9a-f. The digits are safe under any collation but
  # a-f is a letter range, so a UTF-8 collation would let an upper case or an
  # accented letter through the test that is meant to reject anything that is
  # not hex. This library is sourced by vault-check.sh as well as by the three
  # runners, and vault-check carries no locale pin, so the pattern has to stand
  # on its own here.
  case "$hex" in *[!0123456789abcdef]*) hex="" ;; esac
  if [ "${#hex}" -ne 32 ]; then
    hex=""
    for i in 1 2 3 4; do
      hex="$hex$(printf '%08x' "$(printf '%s %s %s %s' "$i" "$(date +%s)" "$$" "${RANDOM:-0}${RANDOM:-0}" | cksum | cut -d' ' -f1)")"
    done
  fi
  printf '%s-%s-4%s-%x%s-%s\n' "${hex:0:8}" "${hex:8:4}" "${hex:13:3}" $(( (0x${hex:16:1} & 3) | 8 )) "${hex:17:3}" "${hex:20:12}"
}

# tree_pids <pid>
# Outside Windows, prints the pid, every descendant of it by parent pid, and
# every process in the process group the pid leads, one per line. The list is
# taken before a kill, because a child whose parent has died is re-parented and
# can no longer be found by its parent pid. Returns 1, having printed only the
# pid, when ps gives no process list.
tree_pids() {
  local list
  list="$(ps -A -o pid= -o ppid= -o pgid= 2>/dev/null)"
  if [ -z "$list" ]; then
    printf '%s\n' "$1"
    return 1
  fi
  printf '%s\n' "$list" | awk -v root="$1" '
    { pid[NR] = $1; ppid[NR] = $2; pgid[NR] = $3 }
    END {
      keep[root] = 1
      print root
      for (i = 1; i <= NR; i++) if (pgid[i] == root && !(pid[i] in keep)) { keep[pid[i]] = 1; print pid[i] }
      grew = 1
      while (grew) {
        grew = 0
        for (i = 1; i <= NR; i++) if ((ppid[i] in keep) && !(pid[i] in keep)) { keep[pid[i]] = 1; print pid[i]; grew = 1 }
      }
    }'
}

# pid_alive <pid>
# True when the pid is running and is not a zombie waiting to be reaped.
pid_alive() {
  kill -0 "$1" 2>/dev/null || return 1
  case "$(ps -o stat= -p "$1" 2>/dev/null)" in Z*) return 1 ;; esac
  return 0
}

# group_of <pid>
# The process group id of the pid, digits only, or nothing.
group_of() {
  ps -o pgid= -p "$1" 2>/dev/null | tr -d ' '
}

# group_members <pgid>
# Outside Windows, prints each pid whose process group is <pgid>, one per line.
# Returns 1 when ps gives no process list.
group_members() {
  local list
  list="$(ps -A -o pid= -o pgid= 2>/dev/null)"
  [ -n "$list" ] || return 1
  printf '%s\n' "$list" | awk -v g="$1" '$2 == g { print $1 }'
}

# win_msys_tree <pid>
# On Git Bash for Windows, prints "<pid> <winpid> <ppid>" for the pid and each
# of its descendants in the Git Bash process table. That table keeps a child's
# parent even after the Windows process between them has exited, which happens
# every time Git Bash runs a program, so it finds children the Windows parent
# ids no longer link. Returns 1 when ps gives no process list.
win_msys_tree() {
  local list
  list="$(ps -l 2>/dev/null)"
  [ -n "$list" ] || return 1
  printf '%s\n' "$list" | awk -v root="$1" '
    NR > 1 { sub(/^[^0-9]*/, ""); n++; pid[n] = $1; ppid[n] = $2; win[n] = $4 }
    END {
      keep[root] = 1
      for (i = 1; i <= n; i++) if (pid[i] == root) print pid[i], win[i], ppid[i]
      grew = 1
      while (grew) {
        grew = 0
        for (i = 1; i <= n; i++) if ((ppid[i] in keep) && !(pid[i] in keep)) { keep[pid[i]] = 1; print pid[i], win[i], ppid[i]; grew = 1 }
      }
    }'
}

# win_same_member <pid> <listed winpid> <listed ppid>
# True while a Git Bash pid listed by win_msys_tree still names that process or
# the one it became by exec. Git Bash hands pids out again once they are free,
# so the Windows id is the first test. But exec keeps a process's pid and its
# parent's and moves it to a new Windows process, with a new start time too
# (measured on Git Bash 5.3.15, 1.7.5), so the Windows id alone read every exec
# as a reused pid: a wrapper that execs itself was left running, the stop
# reported nothing alive, and run_agent waited on it for ever. So a pid whose
# parent is still the listed one counts as well. A pid handed out again under
# that same parent is a new child of a process of the tree, which is the tree's
# too, with one exception: for the command itself the parent is the runner,
# and when the runner stops the tree itself (a signal) it forks subshells of
# its own, one of which could be given the command's freed pid. The caller's
# own process is therefore never a member (round 1 of the 1.7.5 review).
win_same_member() {
  local now
  [ "$1" = "${BASHPID:-}" ] && return 1
  now="$(cat "/proc/$1/winpid" 2>/dev/null)"
  [ -n "$now" ] || return 1
  [ "$now" = "$2" ] && return 0
  [ -n "$3" ] && [ "$(cat "/proc/$1/ppid" 2>/dev/null)" = "$3" ]
}

# win_tree_stop <winpid> <nonce> <record-file> [<more winpids> [<listed-epoch>]]
# On Windows, stops the native process tree under <winpid>, every process in the
# space-separated <more winpids>, and every process whose command line carries
# <nonce>, which finds one whose parent in the tree had already exited. Appends
# to <record-file> each process still running afterwards, as
# "alive <id> <name>", "none" when there is none, and "unknown (...)" when
# PowerShell does not finish within WINDOWS_STOP_LIMIT seconds (default 60).
#
# PowerShell takes one process list and works from it. With no list at all it
# still runs taskkill on <winpid> and answers unknown. <winpid> and <more
# winpids> count only for a process that started no later than <listed-epoch>,
# the time the caller listed them, and a child only when it started no earlier
# than its parent, because Windows reuses process ids. Times are compared in
# UTC, so a daylight saving change cannot reorder them. taskkill runs on the root
# only after that check, and each process is stopped, or reported alive, only
# while its id still belongs to the process in that list. The stop then goes in
# rounds of a second, up to 10. Each round lists the processes again and adds
# every new one that carries the nonce, and every child that started before its
# parent's stop began, because a process of the tree can start one between the
# list and the stop. A child started while its parent's stop ran is found only by
# the nonce, because after the stop the parent's id may belong to a process that
# has come and gone. A child whose parent id now belongs to a newer process,
# which started no later than the child, is that process's, and is left alone.
# An id already picked counts as picked only while it still belongs to the same
# process. Rounds end once nothing picked is left.
#
# The ids, the nonce and the time reach PowerShell in the environment, never on
# its command line, and PowerShell leaves its own process out. Otherwise the
# sweep would find PowerShell itself by the nonce and stop it before it could
# report.
win_tree_stop() {
  local winpid="$1" nonce="$2" record="$3" more="${4:-}" listed="${5:-}" script limit out ps_pid ps_win waited=0
  is_uint "$winpid" || winpid=0
  is_uint "$listed" || listed=0
  # Spelled out rather than a range. This value is interpolated into a
  # PowerShell script, so what it may hold is a security question, and a range
  # follows the locale's collating order, where a letter carrying an accent
  # sorts beside the letter it is built from and falls inside A-Z and a-z.
  case "$nonce" in *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-]*) nonce="" ;; esac
  case "$more" in *[!0-9\ ]*) more="" ;; esac
  limit="${WINDOWS_STOP_LIMIT:-60}"
  is_uint "$limit" && [ "$limit" -gt 0 ] || limit=60
  script="\$ProgressPreference = 'SilentlyContinue'
\$root = 0; [void][int]::TryParse([string]\$env:VAULT_STOP_ROOT, [ref]\$root)
\$nonce = [string]\$env:VAULT_STOP_NONCE
\$listed = [DateTime]::MaxValue
\$t = [long]0
if ([long]::TryParse([string]\$env:VAULT_STOP_LISTED, [ref]\$t) -and \$t -gt 0) { \$listed = [DateTimeOffset]::FromUnixTimeSeconds(\$t + 1).UtcDateTime }
\$all = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
if (\$all.Count -eq 0) {
  if (\$root -gt 0) { & taskkill.exe /T /F /PID \$root 2>&1 | Out-Null; 'unknown (PowerShell got no process list, so only taskkill on the agent ran)' }
  else { 'unknown (PowerShell got no process list, so nothing could be stopped)' }
  exit
}
\$byId = @{}
foreach (\$p in \$all) { \$byId[[int]\$p.ProcessId] = \$p }
function Born(\$p) { \$p.CreationDate.ToUniversalTime() }
\$pick = @{}
if (\$root -gt 0 -and \$byId.ContainsKey(\$root) -and (Born \$byId[\$root]) -le \$listed) { \$pick[\$root] = \$true }
foreach (\$x in ([string]\$env:VAULT_STOP_IDS).Split(' ')) { \$i = 0; if ([int]::TryParse(\$x, [ref]\$i) -and \$byId.ContainsKey(\$i) -and (Born \$byId[\$i]) -le \$listed) { \$pick[\$i] = \$true } }
if (\$nonce) { foreach (\$p in \$all) { if (\$p.CommandLine -and \$p.CommandLine.Contains(\$nonce)) { \$pick[[int]\$p.ProcessId] = \$true } } }
\$pick.Remove([int]\$PID)
\$grew = \$true
while (\$grew) {
  \$grew = \$false
  foreach (\$p in \$all) {
    \$id = [int]\$p.ProcessId; \$pp = [int]\$p.ParentProcessId
    if (\$id -ne \$PID -and \$pick.ContainsKey(\$pp) -and -not \$pick.ContainsKey(\$id) -and (Born \$byId[\$pp]) -le (Born \$p)) { \$pick[\$id] = \$true; \$grew = \$true }
  }
}
function Same(\$id) { \$c = Get-CimInstance Win32_Process -Filter ('ProcessId=' + \$id) -ErrorAction SilentlyContinue; if (\$c -and \$c.CreationDate -eq \$byId[\$id].CreationDate) { \$c } }
\$stopAt = @{}
if (\$pick.ContainsKey(\$root) -and (Same \$root)) { \$stopAt[\$root] = [DateTime]::UtcNow; & taskkill.exe /T /F /PID \$root 2>&1 | Out-Null }
\$left = @()
for (\$round = 1; \$round -le 10; \$round++) {
  foreach (\$id in @(\$pick.Keys)) { if (Same \$id) { if (-not \$stopAt.ContainsKey(\$id)) { \$stopAt[\$id] = [DateTime]::UtcNow }; Stop-Process -Id \$id -Force -ErrorAction SilentlyContinue } }
  Start-Sleep -Seconds 1
  \$now = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
  \$nowById = @{}
  foreach (\$p in \$now) { \$nowById[[int]\$p.ProcessId] = \$p }
  foreach (\$p in \$now) {
    \$id = [int]\$p.ProcessId; \$pp = [int]\$p.ParentProcessId
    if (\$id -eq \$PID -or (\$pick.ContainsKey(\$id) -and \$byId[\$id].CreationDate -eq \$p.CreationDate)) { continue }
    \$child = \$stopAt.ContainsKey(\$pp) -and (Born \$p) -ge (Born \$byId[\$pp]) -and (Born \$p) -le \$stopAt[\$pp]
    if (\$child -and \$nowById.ContainsKey(\$pp) -and \$nowById[\$pp].CreationDate -ne \$byId[\$pp].CreationDate -and (Born \$p) -ge (Born \$nowById[\$pp])) { \$child = \$false }
    if ((\$nonce -and \$p.CommandLine -and \$p.CommandLine.Contains(\$nonce)) -or \$child) { \$byId[\$id] = \$p; \$pick[\$id] = \$true; \$stopAt.Remove(\$id) }
  }
  \$left = @()
  foreach (\$id in @(\$pick.Keys)) { \$c = Same \$id; if (\$c) { \$left += ('alive ' + \$id + ' ' + \$c.Name) } }
  if (\$left.Count -eq 0) { break }
}
if (\$left.Count -eq 0) { 'none' } else { \$left }"
  out="$(mktemp 2>/dev/null || mktemp -t winstop)" || out="$record.powershell"
  VAULT_STOP_ROOT="$winpid" VAULT_STOP_NONCE="$nonce" VAULT_STOP_IDS="$more" VAULT_STOP_LISTED="$listed" \
    MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' \
    powershell.exe -NoProfile -NonInteractive -Command "$script" > "$out" 2>/dev/null &
  ps_pid=$!
  while kill -0 "$ps_pid" 2>/dev/null && [ "$waited" -lt "$limit" ]; do
    sleep 1
    waited=$((waited + 1))
  done
  if kill -0 "$ps_pid" 2>/dev/null; then
    # A PowerShell that hangs, as one whose process query waits on a wedged
    # WMI service does, is stopped with its children.
    ps_win="$(cat "/proc/$ps_pid/winpid" 2>/dev/null)"
    is_uint "$ps_win" && [ "$ps_win" -gt 0 ] && MSYS_NO_PATHCONV=1 taskkill /T /F /PID "$ps_win" >/dev/null 2>&1
    kill -KILL "$ps_pid" 2>/dev/null
    wait "$ps_pid" 2>/dev/null
    printf 'unknown (PowerShell did not finish within %ss)\n' "$limit" >> "$record"
  else
    wait "$ps_pid" 2>/dev/null
    tr -d '\r' < "$out" | awk '/^(none|alive [0-9]+ .*|unknown \(PowerShell .*\))$/' >> "$record"
  fi
  rm -f "$out"
}

# stop_tree <pid> <grace-seconds> <record-file> <nonce> <own-group: 0|1>
# Stops the command started by run_with_watchdog and everything it started, and
# records what is still running afterwards in <record-file>, "alive <pid>" per
# process, "unknown (...)" when the processes could not be listed or checked, or
# "none". <own-group> is 1 when the command was started in a process group of
# its own.
#
# Outside Windows the process group is signalled only when the command really
# leads its own group and that group is not the runner's, so a kill never reaches
# the runner itself. Each process of the tree recorded before the kill is
# signalled as well, in every case. TERM comes first, then KILL after the grace
# period. On Windows a native process ignores those signals, so the tree is
# stopped with taskkill and the sweep in win_tree_stop.
#
# With RUN_REAPED=1 the command has already ended and been reaped, and its pid
# may belong to another process. Outside Windows only the members left in its
# process group are signalled, because the group id stays reserved while it has
# members. On Windows only the nonce finds what it left.
stop_tree() {
  local pid="$1" grace="$2" record="$3" nonce="$4" own="$5" members targets winpid g p w pp group=0 left listed
  : > "$record"
  if is_windows_bash; then
    listed="$(date +%s)"
    if [ "${RUN_REAPED:-0}" = 1 ]; then
      win_tree_stop 0 "$nonce" "$record" "" "$listed"
      grep -qE '^(none|alive|unknown \(PowerShell)' "$record" || printf 'unknown (PowerShell gave no answer)\n' >> "$record"
      return 0
    fi
    # The tree is listed and stopped before any signal, while the command's own
    # process still links it to its children. A TERM first would let a Git Bash
    # wrapper exit and leave a child with no parent to be found by, and no
    # nonce on its command line.
    if ! members="$(win_msys_tree "$pid")"; then
      printf 'unknown (ps gave no process list, so the Git Bash processes of the tree are not known)\n' >> "$record"
    fi
    winpid="$(cat "/proc/$pid/winpid" 2>/dev/null)"
    win_tree_stop "$winpid" "$nonce" "$record" "$(printf '%s\n' "$members" | awk '$2 ~ /^[0-9]+$/ { printf "%s ", $2 }')" "$listed"
    grep -qE '^(none|alive|unknown \(PowerShell)' "$record" || printf 'unknown (PowerShell gave no answer)\n' >> "$record"
    # Git Bash pids are handed out again once free, so each is signalled and
    # checked only while it is still the process that was listed, or the one it
    # became by exec (win_same_member). Which pids those are is decided for
    # every member before any is signalled, because a member whose parent is
    # stopped first gets another parent and would no longer pass the test
    # (round 1 of the 1.7.5 review). Each is kept with its Windows id then, the
    # one the checks below compare, as well as the listed one and its parent,
    # an empty field written as - so a record cannot shift. Each is checked
    # again just before its kill, because a member may end, and its pid be
    # handed out again, while the others are decided (round 2). The command
    # itself is left to the line after, which the runner runs in its own
    # process, and no loop ever takes its own pid.
    targets="$(printf '%s\n' "$members" | while read -r p w q; do
      [ -n "$p" ] && [ "$p" != "$pid" ] || continue
      win_same_member "$p" "$w" "$q" || continue
      n="$(cat "/proc/$p/winpid" 2>/dev/null)"
      printf '%s %s %s %s\n' "$p" "${n:--}" "${w:--}" "${q:--}"
    done)"
    printf '%s\n' "$targets" | while read -r p n w q; do
      [ -n "$p" ] && [ "$p" != "${BASHPID:-}" ] || continue
      [ "$q" = - ] && q=""
      { [ "$(cat "/proc/$p/winpid" 2>/dev/null)" = "$n" ] || win_same_member "$p" "$w" "$q"; } \
        && kill -KILL "$p" 2>/dev/null
    done
    pp="$(printf '%s\n' "$members" | awk -v p="$pid" '$1 == p { print $3; exit }')"
    [ -n "$winpid" ] && win_same_member "$pid" "$winpid" "$pp" && kill -KILL "$pid" 2>/dev/null
    sleep 1
    printf '%s\n' "$targets" | while read -r p n w q; do
      [ -n "$p" ] && [ "$p" != "$pid" ] && [ "$p" != "${BASHPID:-}" ] || continue
      [ "$q" = - ] && q=""
      { [ "$(cat "/proc/$p/winpid" 2>/dev/null)" = "$n" ] || win_same_member "$p" "$w" "$q"; } \
        && kill -0 "$p" 2>/dev/null && printf 'alive %s\n' "$p" >> "$record"
    done
    return 0
  fi
  if [ "${RUN_REAPED:-0}" = 1 ]; then
    if ! members="$(group_members "$pid")"; then
      printf 'unknown (ps gave no process list, so what the ended command left in its group is not known)\n' >> "$record"
    fi
  elif ! members="$(tree_pids "$pid")"; then
    printf 'unknown (ps gave no process list, so only the command itself could be stopped)\n' >> "$record"
  fi
  if [ "${RUN_REAPED:-0}" != 1 ] && [ "$own" = 1 ] && [ "$(group_of "$pid")" = "$pid" ] && [ "$(group_of "$pid")" != "$(group_of "$$")" ]; then
    group=1
  fi
  if [ "$group" -eq 1 ]; then kill -TERM -- "-$pid" 2>/dev/null; fi
  for p in $members; do kill -TERM "$p" 2>/dev/null; done
  g=0
  while [ "$g" -lt "$grace" ]; do
    left=""
    for p in $members; do pid_alive "$p" && left=1; done
    [ -z "$left" ] && break
    sleep 1
    g=$((g + 1))
  done
  if [ "$group" -eq 1 ]; then kill -KILL -- "-$pid" 2>/dev/null; fi
  for p in $members; do kill -KILL "$p" 2>/dev/null; done
  sleep 1
  for p in $members; do
    [ "$p" = "$pid" ] && continue
    pid_alive "$p" && printf 'alive %s\n' "$p" >> "$record"
  done
  [ -s "$record" ] || printf 'none\n' >> "$record"
  return 0
}

# run_with_watchdog <timeout-seconds> <output-file> <command> [args...]
#
# Runs the command with stdin at /dev/null (it must never wait for input), its
# output appended to <output-file>, and a watchdog that stops it when the
# timeout elapses, or when RUN_STALL_SECONDS is above 0 and the output has not
# grown for that many seconds. Outside Windows the command starts in a process
# group of its own, and a stop reaches everything it started (stop_tree). Sets
# these globals:
#   RUN_PID          the command's pid, so a signal handler can stop it, set
#                    while the command runs and while a stop of it runs, and
#                    empty once the call returns
#   RUN_REAPED       1 once the command has ended and been reaped, else 0
#   RUN_RC           the command's exit status (143/137 when the watchdog fired)
#   RUN_TIMED_OUT    1 if the timeout fired, else 0
#   RUN_STALLED      1 if the output stopped growing for RUN_STALL_SECONDS, else 0
#   RUN_KILL_FAILED  1 if a process of the stopped command was still running
#                    afterwards, the stop could not be checked, or its output
#                    kept growing, else 0
#   RUN_KILL_REPORT  what stop_tree recorded, one process per line
#
# Optional inputs, set for one call as VAR=value run_with_watchdog ...:
#   RUN_STALL_SECONDS  seconds without output growth before a stop (0 = never)
#   RUN_GAPS_FILE      where each silent stretch the watchdog saw is appended,
#                      in seconds, for record_stream_gaps to keep
#   RUN_NONCE          a string in the command's arguments, which the Windows
#                      stop uses to find processes that left the tree
#
# The watchdog polls rather than sleeping for the full timeout, so it exits on
# its own within one poll interval of the command finishing and never outlives
# the run by more than that. It measures time and silence in poll intervals.
# WATCHDOG_POLL and WATCHDOG_GRACE are overridable so the test suite can exercise
# the stop paths in seconds instead of hours.
run_with_watchdog() {
  local timeout="$1" out="$2"
  shift 2
  local poll="${WATCHDOG_POLL:-5}" grace="${WATCHDOG_GRACE:-15}" stall="${RUN_STALL_SECONDS:-0}"
  local gaps="${RUN_GAPS_FILE:-}" nonce="${RUN_NONCE:-}" flag own=0 before_size after_size
  is_uint "$stall" || stall=0
  # The stop result belongs to the command started here from now on, so a result
  # an earlier watchdog left, such as a stopped liveness probe of the run lock,
  # cannot be read by a signal handler while this command runs.
  RUN_KILL_FAILED=0
  RUN_KILL_REPORT=""
  flag="$(mktemp 2>/dev/null || mktemp -t runner)" || flag="${out}.watchdog"
  rm -f "$flag" "$flag.stalled" "$flag.stopped"

  # A process group of its own, so a stop reaches a child that has left the
  # tree. Job control is switched on only around the launch.
  if ! is_windows_bash; then
    set -m
    own=1
  fi
  "$@" </dev/null >>"$out" 2>&1 &
  local pid=$!
  [ "$own" -eq 1 ] && set +m
  RUN_PID=$pid
  RUN_REAPED=0

  (
    waited=0
    silent=0
    size="$(file_size "$out")"
    while kill -0 "$pid" 2>/dev/null; do
      if [ "$waited" -ge "$timeout" ] || { [ "$stall" -gt 0 ] && [ "$silent" -ge "$stall" ]; }; then
        if [ "$waited" -ge "$timeout" ]; then : >"$flag"; else : >"$flag.stalled"; fi
        stop_tree "$pid" "$grace" "$flag.stopped" "$nonce" "$own"
        exit 0
      fi
      sleep "$poll"
      waited=$((waited + poll))
      now="$(file_size "$out")"
      if [ "$now" != "$size" ]; then
        [ -n "$gaps" ] && printf '%s\n' "$((silent + poll))" >> "$gaps"
        size="$now"
        silent=0
      else
        silent=$((silent + poll))
      fi
    done
  ) &
  local watchdog=$!

  # bash reports a job killed by a signal on stderr, which launchd writes into
  # .claude/logs. RUN_RC carries the status.
  wait "$pid" 2>/dev/null
  RUN_RC=$?
  # The pid is reaped and may be handed to another process. While no stop has
  # begun, a signal handler has nothing left to stop. While the watchdog's stop
  # runs, what the command left may still be running, so the handler is still
  # offered the pid, marked as reaped, and stop_tree then leaves the pid itself
  # alone.
  RUN_REAPED=1
  # A watchdog that has not begun a stop is only sleeping, so it is ended at
  # once. One that has is left to finish, and a stop cut short when the two met
  # is finished here.
  if [ ! -f "$flag" ] && [ ! -f "$flag.stalled" ]; then
    RUN_PID=""
    kill "$watchdog" 2>/dev/null
  fi
  wait "$watchdog" 2>/dev/null
  if { [ -f "$flag" ] || [ -f "$flag.stalled" ]; } && [ ! -s "$flag.stopped" ]; then
    stop_tree "$pid" "$grace" "$flag.stopped" "$nonce" "$own"
  fi

  RUN_TIMED_OUT=0
  RUN_STALLED=0
  RUN_KILL_FAILED=0
  RUN_KILL_REPORT=""
  [ -f "$flag" ] && RUN_TIMED_OUT=1
  [ -f "$flag.stalled" ] && RUN_STALLED=1
  if [ -f "$flag.stopped" ]; then
    RUN_KILL_REPORT="$(cat "$flag.stopped" 2>/dev/null)"
    # Set before the growth check, so a signal handler during it sees the result.
    case "$RUN_KILL_REPORT" in *alive*|*unknown*) RUN_KILL_FAILED=1 ;; esac
    # A stopped command whose output still grows has a writer left somewhere.
    before_size="$(file_size "$out")"
    sleep 2
    after_size="$(file_size "$out")"
    if [ "$before_size" != "$after_size" ]; then
      RUN_KILL_REPORT="$(printf '%s\noutput still growing after the stop\n' "$RUN_KILL_REPORT")"
      RUN_KILL_FAILED=1
    fi
  fi
  rm -f "$flag" "$flag.stalled" "$flag.stopped"
  RUN_PID=""
  RUN_REAPED=0
  return 0
}

# ---------------------------------------------------------------------------
# What the fence sees.

# git_dirs_of <root>
# For a vault whose .git is a FILE (a linked worktree), prints the per-worktree
# git directory and the common git directory, one per line, read from the
# pointer file without running git. Returns 1 when .git is not a file.
git_dirs_of() {
  local root="$1" gd cd
  [ -f "$root/.git" ] || return 1
  gd="$(sed -n 's/^gitdir: //p' "$root/.git" | tr -d '\r' | head -n 1)"
  [ -n "$gd" ] || return 1
  command -v cygpath >/dev/null 2>&1 && gd="$(cygpath -u "$gd")"
  case "$gd" in /*) ;; *) gd="$root/$gd" ;; esac
  if [ -f "$gd/commondir" ]; then
    cd="$(tr -d '\r' < "$gd/commondir" | head -n 1)"
    command -v cygpath >/dev/null 2>&1 && cd="$(cygpath -u "$cd")"
    case "$cd" in /*) ;; *) cd="$gd/$cd" ;; esac
  else
    cd="$gd"
  fi
  printf '%s\n%s\n' "$gd" "$cd"
}

# fence_find <find start and prune arguments...>
# One line per file ("checksum size path", from cksum) and per symlink
# ("L<checksum of the link target> 0 path"), so a file swapped for a symlink, or
# a link retargeted, changes its line. `find -exec ... +` rather than xargs:
# xargs with empty input runs cksum with no arguments on some platforms, and
# cksum would then wait on stdin forever.
#
# A path with a line break in it is left out. It would print as two lines, and
# the second could name any path, such as .git, which containment would then
# move out of the vault. snapshot_tree sums such paths into one line of their own.
# find matches names in the C locale, byte by byte, because in some UTF-8 locales
# a * does not match a byte that is not valid UTF-8, and such a name would slip
# past the test.
RUNNER_NL='
'
LINE_BREAK_MARKER=".runner-line-break-names"
# unescape_cksum
# Undoes the escaping a checksum line carries when the name in it holds a
# backslash or a line break: the line is prefixed with a backslash, and in the
# name a backslash reads \\ and a line break \n.
#
# GNU's plain cksum does not escape. uutils coreutils, which Ubuntu ships in
# place of GNU's from 25.10, does, and has no --no-escape to turn it off. Left
# alone, the fence records `back\\bslash.md` for a note named `back\bslash.md`,
# no such file exists, and every later step reads the note as changed by
# somebody else: the pass is refused, and the note it should have quarantined
# stays in the vault. The same vault then fences differently on two machines,
# which is how this hid -- it is green wherever coreutils is GNU's.
#
# A name with a line break never reaches here, because fence_find leaves those
# out, and \n is decoded anyway rather than left half-undone. A line that is
# not "<checksum> <size> <name>" is passed through rather than guessed at.
unescape_cksum() {
  LC_ALL=C awk '
    substr($0, 1, 1) != "\\" { print; next }
    {
      line = substr($0, 2)
      head = ""
      for (f = 0; f < 2; f++) {
        sp = index(line, " ")
        if (sp == 0) { head = ""; break }
        head = head substr(line, 1, sp)
        line = substr(line, sp + 1)
      }
      if (head == "") { print; next }
      out = ""
      while ((k = index(line, "\\")) > 0) {
        out = out substr(line, 1, k - 1)
        c = substr(line, k + 1, 1)
        if (c == "\\") out = out "\\"
        else if (c == "n") out = out "\n"
        else out = out "\\" c
        line = substr(line, k + 2)
      }
      print head out line
    }
  '
}

fence_find() {
  LC_ALL=C find "$@" ! -path "*$RUNNER_NL*" -type f -exec "${RUNNER_CKSUM:-cksum}" {} + 2>/dev/null | unescape_cksum
  LC_ALL=C find "$@" ! -path "*$RUNNER_NL*" -type l -print 2>/dev/null | while IFS= read -r link; do
    printf 'L%s 0 %s\n' "$(readlink "$link" 2>/dev/null | "${RUNNER_CKSUM:-cksum}" | cut -d' ' -f1)" "$link"
  done
}

# relabel <prefix> <label>
# Rewrites the leading <prefix> of each fence line's path to <label>, for files
# that live outside the vault but belong to it (a worktree vault's git dirs).
relabel() {
  awk -v pre="$1" -v lab="$2" '{ i = index($0, pre); if (i) $0 = substr($0, 1, i - 1) lab substr($0, i + length(pre)); print }'
}

# snapshot_tree <root> <output-file>
#
# Writes one fence line per file and symlink under <root>, sorted.
#
# Not fenced: the files the runners and hooks write in .claude/logs/, and in .obsidian/
# everything except what carries or enables code: community-plugins.json and
# the plugins/, themes/ and snippets/ folders. Obsidian rewrites its workspace,
# graph and app settings while open, and none of them runs anything.
# .obsidian/ is not a path Claude Code protects, so the code-bearing part must
# be inside the fence.
#
# A plugin's data.json holds its settings, and many plugins rewrite it during
# normal use, so it is fenced only for the plugins in CODE_PLUGINS, which run
# code or commands named in their settings. A plugin counts as one of them when
# its folder name or the id in its manifest.json is in the list, ignoring case,
# because Obsidian takes the id from the manifest and a plugin can be installed
# under any folder name. Everything else in a plugin folder (main.js,
# manifest.json, styles.css, and any folder, even one named data.json) is fenced
# for every plugin, so a pass that edits a manifest's id is caught by that edit.
#
# Agent memory (.claude/agent-memory*) and 90-auto-memory/ are fenced in every
# mode. Memory loads into later sessions, so an unseen write there would be a
# planted instruction. In claude mode, memory_override points Claude Code's
# memory folder at 90-auto-memory/.pass-agent/, inside the fence. That withdraws
# the grant the agent's Write tool otherwise has to a memory folder outside the
# vault (measured on Windows only), which CLAUDE_CODE_DISABLE_AUTO_MEMORY does not.
#
# In .git/ only the files that make git run code are fenced. They are config,
# config.worktree, commondir (git reads config and hooks from the directory it
# names), hooks/, info/attributes, info/grafts and objects/info/alternates, and
# info/, objects/ and objects/info/ as links when they are symlinks. The same
# files, and every symlink, are fenced in every linked worktree's git directory
# under .git/worktrees/ and every submodule's under .git/modules/, except inside
# the ref folders heads, tags, remotes, prefetch, notes and rewritten. The rest
# of info/ is not, because `git gc --auto` after an ordinary commit rewrites
# info/refs. HEAD and refs are NOT fenced, because a human or a sync plugin may
# commit while a pass runs. A rewound HEAD is caught separately
# (head_moved_backwards). For a worktree vault,
# whose .git is a file, the pointer is fenced and the same files in the common
# git directory appear under the label .git-common/.
#
# A .obsidian or .git that is itself a symlink is fenced as a link, and the files
# above are still fenced through it, so swapping or retargeting it is a change.
#
# Any other link is fenced as a link, not by its target's contents, so a write
# through it would not be seen. From 1.7.9 the runners refuse to start while the
# vault holds one (vault_links), so a link the agent could write through was
# made or changed after the runner's snapshot. Where this snapshot reads, that
# changes a line here; in the parts of .obsidian and .git it never reads, it
# does not.
CODE_PLUGINS="dataview templater-obsidian obsidian-shellcommands quickadd customjs obsidian-git execute-code terminal"

# code_plugin_dirs
# Run from the vault root. Prints each folder under .obsidian/plugins/ whose
# name, or the id in whose manifest.json, is in CODE_PLUGINS, ignoring ASCII
# case. Two awk processes do the work for every plugin at once, because a
# process per plugin is slow on Git Bash.
code_plugin_dirs() {
  local d
  local -a dirs manifests
  dirs=()
  manifests=()
  for d in .obsidian/plugins/*/ .obsidian/plugins/.[!.]*/; do
    [ -d "$d" ] || continue
    dirs+=("${d%/}")
    # Only readable manifests, because some awk versions stop at one they cannot open.
    [ -f "${d}manifest.json" ] && [ -r "${d}manifest.json" ] && manifests+=("${d}manifest.json")
  done
  [ "${#dirs[@]}" -gt 0 ] || return 0
  {
    printf 'D\t%s\n' "${dirs[@]}"
    # The first "id" key in each manifest.
    [ "${#manifests[@]}" -gt 0 ] && LC_ALL=C awk '
      FNR == 1 { got = 0 }
      !got && match($0, /"id"[ \t\r]*:[ \t\r]*"[^"]*"/) {
        s = substr($0, RSTART, RLENGTH)
        sub(/^"id"[ \t\r]*:[ \t\r]*"/, "", s)
        sub(/"$/, "", s)
        f = FILENAME
        sub(/\/manifest\.json$/, "", f)
        print "I\t" f "\t" s
        got = 1
      }' "${manifests[@]}" 2>/dev/null
  } | LC_ALL=C awk -F '\t' -v list="$CODE_PLUGINS" '
    BEGIN { n = split(tolower(list), w, " "); for (i = 1; i <= n; i++) code[w[i]] = 1 }
    $1 == "D" { key = $2; sub(/.*\//, "", key); key = tolower(key) }
    $1 == "I" { key = tolower($3) }
    ($1 == "D" || $1 == "I") && (key in code) && !seen[$2]++ { print $2 }'
}

snapshot_tree() {
  local root="$1" out="$2" dirs gd cdir
  (
    cd "$root" || exit 1
    fence_find . \( -path ./.git -o -path ./.claude/logs -o -path ./.obsidian \) -prune -o
    # .claude/logs holds what the runners, the hooks and the launchd jobs in
    # setup.md write while a pass runs, so only those file names are left out of
    # the fence. Any other file there, such as a planted CLAUDE.md, and any
    # symlink, is fenced.
    if [ -L .claude/logs ]; then
      fence_find ./.claude/logs
    elif [ -d .claude/logs ]; then
      fence_find ./.claude/logs \( -type f \( -name '*.log' -o -name dream-pass.git-state.txt -o -name promotion-pass.git-state.txt \
        -o -name dream-pass.prompt.md -o -name promotion-pass.prompt.md -o -name runner-tripwire -o -name runner-inflight \
        -o -name 'runner-tripwire.tmp.*' -o -name 'runner-inflight.tmp.*' \
        -o -name 'dream-agent.run.log.runner-tmp.[A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9]' \
        -o -name 'promotion-agent.run.log.runner-tmp.[A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9]' \
        -o -name dream-pass.launchd.out -o -name dream-pass.launchd.err \
        -o -name promotion-pass.launchd.out -o -name promotion-pass.launchd.err \
        -o -name vault-retention.launchd.out -o -name vault-retention.launchd.err \) \) -prune -o
    fi
    # Every path with a line break, .claude/logs included, summed by name and
    # content into one line under a name no file has. A change to any of them
    # changes the line, and containment moves them out (move_line_break_names).
    lb="$( { LC_ALL=C find . -path "*$RUNNER_NL*" -print; \
             LC_ALL=C find . -path "*$RUNNER_NL*" -type f -exec "${RUNNER_CKSUM:-cksum}" {} +; } 2>/dev/null )"
    [ -n "$lb" ] && printf 'N%s 0 ./%s\n' "$(printf '%s' "$lb" | "${RUNNER_CKSUM:-cksum}" | cut -d' ' -f1)" "$LINE_BREAK_MARKER"
    # The scan above prunes .obsidian by name, so a .obsidian that is a symlink
    # gets its own line here. The files below are still read through it.
    [ -L .obsidian ] && fence_find ./.obsidian
    [ -e .obsidian/community-plugins.json ] && fence_find ./.obsidian/community-plugins.json
    if [ -e .obsidian/plugins ] || [ -L .obsidian/plugins ]; then
      # A plugin's settings file, a FILE named data.json directly in its folder,
      # is pruned from the fence unless the folder is a code plugin's. In find's
      # -path a * also matches /, so the two depth tests pin the file to exactly
      # plugins/<folder>/data.json. Glob characters in a folder name are escaped.
      keep=()
      while IFS= read -r p; do
        [ -n "$p" ] || continue
        keep+=(! -path "./$(printf '%s' "$p" | sed 's/[][\\*?]/\\&/g')/data.json")
      done <<EOF
$(code_plugin_dirs)
EOF
      # The ${keep[@]+...} form, because bash 3.2 treats an empty array as unset
      # under set -u.
      fence_find ./.obsidian/plugins \( -type f -name data.json -path './.obsidian/plugins/*/*' \
        ! -path './.obsidian/plugins/*/*/*' ${keep[@]+"${keep[@]}"} \) -prune -o
    fi
    # The files in a git directory that make git run code, or read config and
    # hooks from somewhere else, and every symlink, because a linked hooks or
    # info folder moves those files where the fence does not look. A ref may be
    # named config or hooks/x, and refs change whenever someone commits or git
    # maintenance prefetches, so the ref folders heads, tags, remotes, prefetch,
    # notes and rewritten under refs/ (and their reflogs under logs/refs) are left
    # out. Only those, because a submodule or worktree may itself be named refs.
    # Callers pass relative paths, so a folder named refs above the git directory
    # changes nothing. Known limit: a submodule whose own path contains one of
    # those pairs, such as vendor/refs/tags/lib, is left out too, because find
    # cannot tell where a submodule's name ends.
    gitdir_code=( \( -type l -o -name config -o -name config.worktree -o -name commondir \
      -o -path '*/info/attributes' -o -path '*/info/grafts' -o -path '*/objects/info/alternates' \
      -o -path '*/hooks/*' \) ! -path '*/refs/heads/*' ! -path '*/refs/tags/*' ! -path '*/refs/remotes/*' \
      ! -path '*/refs/prefetch/*' ! -path '*/refs/notes/*' ! -path '*/refs/rewritten/*' )
    for d in .obsidian/themes .obsidian/snippets; do
      { [ -e "$d" ] || [ -L "$d" ]; } && fence_find "./$d"
    done
    if [ -d .git ]; then
      [ -L .git ] && fence_find ./.git
      for f in .git/config .git/config.worktree .git/commondir .git/objects/info/alternates .git/info/attributes .git/info/grafts; do
        { [ -e "$f" ] || [ -L "$f" ]; } && fence_find "./$f"
      done
      { [ -e .git/hooks ] || [ -L .git/hooks ]; } && fence_find ./.git/hooks
      # A folder that holds a fenced file, replaced by a link, is fenced as the link.
      for d in .git/info .git/objects .git/objects/info; do
        [ -L "$d" ] && fence_find "./$d"
      done
      for d in .git/worktrees .git/modules; do
        [ -d "$d" ] && fence_find "./$d" "${gitdir_code[@]}"
      done
    elif [ -e .git ] || [ -L .git ]; then
      fence_find ./.git
      if dirs="$(git_dirs_of "$root")"; then
        gd="$(printf '%s\n' "$dirs" | sed -n 1p)"
        cdir="$(printf '%s\n' "$dirs" | sed -n 2p)"
        [ -e "$gd/config.worktree" ] && fence_find "$gd/config.worktree" | relabel "$gd" ./.git-common/worktree
        [ -e "$gd/commondir" ] && fence_find "$gd/commondir" | relabel "$gd" ./.git-common/worktree
        for f in config objects/info/alternates info/attributes info/grafts; do
          [ -e "$cdir/$f" ] && fence_find "$cdir/$f" | relabel "$cdir" ./.git-common
        done
        [ -e "$cdir/hooks" ] && fence_find "$cdir/hooks" | relabel "$cdir" ./.git-common
        for d in info objects objects/info; do
          [ -L "$cdir/$d" ] && fence_find "$cdir/$d" | relabel "$cdir" ./.git-common
        done
        for d in worktrees modules; do
          [ -d "$cdir/$d" ] && ( cd "$cdir" && fence_find "./$d" "${gitdir_code[@]}" ) | relabel ./ ./.git-common/
        done
      fi
    fi
  ) | LC_ALL=C sort >"$out"
  # A second line for every regular file, with its SHA-256 (1.7.1). The line
  # above is cksum, a CRC: for a file of a given size, four chosen bytes give
  # any CRC wanted, and a rewritten CLAUDE.md of the same size and CRC passed
  # the fence unseen (measured 2026-11-15). Notes are held to it as well as
  # steering files, because an instruction file can load a note into every
  # session (CLAUDE.md imports ARCH-INDEX), and a note forged the same way
  # passed too (round 2 of the 1.7.1 review). cksum has already read every byte
  # by then, so the cost is a second read, not a process per file.
  { cat "$out"; fence_strong "$out" "$root"; } | LC_ALL=C sort >"$out.strong" && mv -f "$out.strong" "$out"
}

# fence_strong <snapshot> <root>
# Prints "S<digest> 0 ./<path>" for every regular file among the snapshot's
# paths, the digest from snap_tool. Paths under .git-common/ are read from the
# git directories they stand for when those are known (a linked worktree), and
# from the vault otherwise (1.7.2). Known limit: in a linked worktree vault a
# folder of the vault that is itself named .git-common is read as git's, so
# its files have no SHA-256 line of their own, or git's file's where the names
# match; such a folder is a steering change all the same. Prints nothing where snap_tool finds only
# cksum, which would add nothing, and the known limit says so. A file the tool
# did not answer for gets the word unreadable, so it reads as changed if it was
# readable before. An answer that is not 64 hex digits gets malformed and a
# value new to this snapshot, so it reads as changed every time: a tool that
# printed the same odd word for every file would otherwise make every line the
# same before and after (round 2 of the 1.7.1 review).
#
# One run of the tool over all of them, not one per file: per file, a snapshot
# of the template took 33 s on Windows against 7 s without these lines
# (measured 2026-11-15), almost all of it process start-up. The answers are
# matched back by name, never by order, so a file the tool could not read
# shifts nothing.
#
# It must never fail open. A file the batch did not answer for, because the
# tool printed its name in another spelling or not at all, is digested again
# on its own through standard input, and only a file that cannot be read there
# either is "unreadable". A name holding a backslash or any control byte, a
# tab included, is escaped or split by the batch's output, so it goes that way
# from the start, and so does every file when the list cannot be written.
# Before this, a mismatch gave every steering file the same "unreadable" line
# before and after, which left only the CRC the line exists to back up (round
# 1 of the 1.7.1 review).
# fence_digest <file> <tool name> <tool path>
# One file's fence digest on its own: the 64 hex digits, unreadable, or
# malformed with a value from /dev/urandom. Not $RANDOM, which bash before 5.1
# repeats in two subshells forked from the same parent, and the before and
# after snapshots are exactly that. A file that can be read and that the tool
# answered nothing for is malformed too, since a tool broken for every file
# would otherwise give every file the same word before and after (round 3 of
# the 1.7.1 review); only a file that cannot be read is unreadable.
fence_digest() {
  local d
  if ! d="$(snap_digest "$1" "$2" "$3")"; then
    if [ -r "$1" ]; then
      printf 'malformed-%s%s%s' "$(od -An -N8 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')" "$$" "$(date +%s 2>/dev/null)"
    else
      printf 'unreadable'
    fi
    return 0
  fi
  # The bare digest, as the batch gives it, so a file that goes one way in one
  # snapshot and the other way in the next does not read as changed:
  # snap_digest's answer ends ":-" or ":*-" after it.
  d="${d%%:*}"
  case "$d" in
    *[!0123456789abcdef]*) d="" ;;
  esac
  if [ "${#d}" -eq 64 ]; then
    printf '%s' "$d"
  else
    printf 'malformed-%s%s%s' "$(od -An -N8 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')" "$$" "$(date +%s 2>/dev/null)"
  fi
}

fence_strong() {
  local snap="$1" root="$2" tool name path p f d dirs gd="" cdir="" list ok_list=1 tab
  tab="$(printf '\t')"
  tool="$(snap_tool)" || return 0
  name="${tool%% *}" path="${tool#* }"
  [ "$name" = cksum ] && return 0
  if [ -e "$root/.git" ] && [ ! -d "$root/.git" ] && dirs="$(git_dirs_of "$root")"; then
    gd="$(printf '%s\n' "$dirs" | sed -n 1p)"
    cdir="$(printf '%s\n' "$dirs" | sed -n 2p)"
  fi
  list="$snap.strong-list"
  : > "$list" 2>/dev/null || ok_list=0
  snapshot_paths "$snap" | LC_ALL=C sort -u | while IFS= read -r p; do
    # .git-common/ names a worktree vault's git folders only when they are
    # known. In any other vault it is a folder of the vault like any other, and
    # it was skipped, so its files had only their CRC (Release C).
    f="$root/$p"
    case "$p" in
      .git-common/worktree/*) [ -z "$gd" ] || f="$gd/${p#.git-common/worktree/}" ;;
      .git-common/*) [ -z "$cdir" ] || f="$cdir/${p#.git-common/}" ;;
    esac
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    case "$ok_list:$f" in
      0:*|*\\*|*[[:cntrl:]]*)
        printf 'S%s 0 ./%s\n' "$(fence_digest "$f" "$name" "$path")" "$p"
        ;;
      *) printf '%s\t%s\n' "$p" "$f" >> "$list" ;;
    esac
  done
  [ "$ok_list" = 1 ] || return 0
  [ -s "$list" ] || { rm -f "$list"; return 0; }
  # The digest is the first 64 characters of an answer, and the name follows
  # two characters later (two spaces, or a space and the * of binary mode).
  # The list's path reaches awk through the environment, because -v would
  # treat a backslash in it as an escape. A path the batch did not answer for
  # is printed as "MISS <path> <file>" for the loop below, and so is one whose
  # answer is not 64 hex digits, which fence_digest then judges on its own.
  cut -f2- "$list" | tr '\n' '\0' | {
    if [ "$name" = shasum ]; then LC_ALL=C xargs -0 "$path" -a 256 --; else LC_ALL=C xargs -0 "$path" --; fi
  } 2>/dev/null | FS_LIST="$list" LC_ALL=C awk '
    { sub(/\r$/, "")
      h = substr($0, 1, 64)
      if (length($0) > 66 && h !~ /[^0123456789abcdef]/) sum[substr($0, 67)] = h }
    END {
      lf = ENVIRON["FS_LIST"]
      while ((getline l < lf) > 0) {
        t = index(l, "\t"); p = substr(l, 1, t - 1); f = substr(l, t + 1)
        if (f in sum) printf "S%s 0 ./%s\n", sum[f], p
        else printf "MISS\t%s\t%s\n", p, f
      }
    }' | while IFS= read -r p; do
      case "$p" in
        "MISS$tab"*)
          p="${p#MISS"$tab"}"
          f="${p#*"$tab"}"
          p="${p%%"$tab"*}"
          printf 'S%s 0 ./%s\n' "$(fence_digest "$f" "$name" "$path")" "$p"
          ;;
        *) printf '%s\n' "$p" ;;
      esac
    done
  rm -f "$list"
}

# changed_paths <before-snapshot> <after-snapshot>
#
# Prints each path that was added, removed or modified between two snapshots,
# once, sorted. comm needs both inputs sorted under the same collation, which is
# why snapshot_tree sorts with LC_ALL=C.
changed_paths() {
  LC_ALL=C comm -3 "$1" "$2" \
    | sed 's/^[[:space:]]*//' \
    | cut -d' ' -f3- \
    | sed 's|^\./||' \
    | LC_ALL=C sort -u
}

# snapshot_paths <snapshot>
# The relative paths a snapshot covers, each once. A regular file has two lines
# since 1.7.1, its cksum and its SHA-256.
snapshot_paths() {
  cut -d' ' -f3- "$1" | sed 's|^\./||' | LC_ALL=C sort -u
}

# vault_links <root> <before-snapshot> <runner> <out-file>
#
# Known limit 16 until 1.7.9: the fence records a link, not what it points to,
# so a write through a link that was already in the vault landed outside it
# unseen, and the pass committed with exit 0 (measured with a junction on
# Windows and a directory and a file symlink on WSL). From 1.7.9 the runners
# refuse to start while the vault holds any link other than .obsidian and .git
# themselves, which the fence reads through.
#
# Writes the links found to <out-file>, one per line, sorted, each spelled
# ./<path>, and returns 0 when there are none, 1 when there are some, and 2
# when it could not tell, with VAULT_LINKS_PROBLEM saying why. Three sources:
#   1. a walk of the whole vault, from inside it, so a vault reached through a
#      link of its own is walked too (find does not descend a start point that
#      is a link);
#   2. a walk inside .obsidian and .git where either is a link, because the
#      first walk lists the link and does not descend it;
#   3. the snapshot's link lines, which add the links in a worktree vault's git
#      folders, which lie outside the vault (.git-common/...).
# A link whose name, or a folder above it, holds a line break is listed as
# "<a name with a line break>", once for each, after the sort.
#
# A walk that reports an error is run once more, because a file that vanishes
# while find reads it fails it too, and only a second error gives 2 (as
# vault-check.sh does). A list the runner could not write gives 2. When no
# link is found, an empty snapshot, or one without the runner's own script,
# gives 2, since a snapshot that read nothing would list no links. Hard links
# are not looked for (docs/reference.md, Known limits).
VAULT_LINKS_PROBLEM=
VAULT_LINKS_NAMEBREAK="<a name with a line break>"

# vault_links_walk <root> <sub> <list> <err>
# One walk of <root>/<sub> (the vault itself when <sub> is empty), NUL
# separated, ending with a //find-status=<rc> record. Returns 0.
vault_links_walk() {
  local root="$1" sub="$2" list="$3" err="$4"
  (
    if cd "$root${sub:+/$sub}" 2>"$err"; then
      LC_ALL=C find . -type l -print0 2>"$err"
      printf '//find-status=%s\0' "$?"
    else
      printf '//find-status=cd\0'
    fi
  ) > "$list" 2>/dev/null
  return 0
}

# vault_links_read <list> <prefix> <paths-out> <breaks-out>
# Prints the walk's status, or "write" when it could not write its own
# answer. Writes each path to <paths-out> as <prefix><path without ./> and
# one line per name with a line break to <breaks-out>, both made afresh.
vault_links_read() {
  local list="$1" prefix="$2" paths="$3" breaks="$4" p st=missing
  { : > "$paths" && : > "$breaks"; } 2>/dev/null || { printf 'write'; return 0; }
  [ -f "$list" ] && [ -r "$list" ] || { printf '%s' "$st"; return 0; }
  while IFS= read -r -d '' p; do
    case "$p" in
      //find-status=*) st="${p#//find-status=}" ;;
      *"$RUNNER_NL"*) printf 'x\n' >> "$breaks" 2>/dev/null || { printf 'write'; return 0; } ;;
      .) ;;
      *) printf '%s%s\n' "$prefix" "${p#./}" >> "$paths" 2>/dev/null || { printf 'write'; return 0; } ;;
    esac
  done < "$list"
  printf '%s' "$st"
}

vault_links() {
  local root="$1" snap="$2" runner="$3" out="$4" sub prefix st st2 tmp n w
  VAULT_LINKS_PROBLEM=
  tmp="$out.work"
  rm -rf "$tmp" 2>/dev/null
  if ! { : > "$out" && mkdir "$tmp" && : > "$tmp/paths" && : > "$tmp/breaks"; } 2>/dev/null; then
    VAULT_LINKS_PROBLEM="the runner could not write its list of links"
    rm -rf "$tmp" 2>/dev/null
    return 2
  fi
  if [ ! -f "$snap" ] || [ ! -r "$snap" ]; then
    VAULT_LINKS_PROBLEM="the fence's snapshot of the vault could not be read"
    rm -rf "$tmp" 2>/dev/null
    return 2
  fi
  for sub in "" .obsidian .git; do
    if [ -n "$sub" ]; then
      [ -L "$root/$sub" ] || continue
      prefix="./$sub/"
    else
      prefix="./"
    fi
    # Each walk is read into files of its own, and only the one that finished
    # is kept, so a retried walk adds nothing twice.
    vault_links_walk "$root" "$sub" "$tmp/walk1" "$tmp/err1"
    st="$(vault_links_read "$tmp/walk1" "$prefix" "$tmp/p1" "$tmp/b1")"
    w=1
    if [ "$st" != 0 ] && [ "$st" != write ]; then
      vault_links_walk "$root" "$sub" "$tmp/walk2" "$tmp/err2"
      st2="$(vault_links_read "$tmp/walk2" "$prefix" "$tmp/p2" "$tmp/b2")"
      w=2
      if [ "$st2" != 0 ] && [ "$st2" != write ]; then
        VAULT_LINKS_PROBLEM="find could not walk ${prefix%/} twice (status $st, then $st2): $(shown_name "$(head -n 1 "$tmp/err2" 2>/dev/null)")"
        rm -rf "$tmp" 2>/dev/null
        return 2
      fi
      st="$st2"
    fi
    if [ "$st" = write ] || ! { cat "$tmp/p$w" >> "$tmp/paths" && cat "$tmp/b$w" >> "$tmp/breaks"; } 2>/dev/null; then
      VAULT_LINKS_PROBLEM="the runner could not write its list of links"
      rm -rf "$tmp" 2>/dev/null
      return 2
    fi
  done
  # The snapshot's link lines: field three onward, so a name with spaces
  # survives. Every step writes a file of its own and is checked, so a full
  # disk or a failing tool gives 2, never an empty list read as no links.
  if ! LC_ALL=C awk 'substr($0, 1, 1) == "L" { sub(/^[^ ]* [^ ]* /, ""); print }' "$snap" >> "$tmp/paths" 2>/dev/null \
     || ! LC_ALL=C sort -u "$tmp/paths" > "$tmp/sorted" 2>/dev/null \
     || ! LC_ALL=C awk '$0 != "./.obsidian" && $0 != "./.git"' "$tmp/sorted" > "$out" 2>/dev/null \
     || ! n="$(LC_ALL=C awk 'END { print NR + 0 }' "$tmp/breaks" 2>/dev/null)" || [ -z "$n" ]; then
    VAULT_LINKS_PROBLEM="the runner could not write its list of links"
    rm -rf "$tmp" 2>/dev/null
    return 2
  fi
  while [ "$n" -gt 0 ]; do
    if ! printf '%s\n' "$VAULT_LINKS_NAMEBREAK" >> "$out" 2>/dev/null; then
      VAULT_LINKS_PROBLEM="the runner could not write its list of links"
      rm -rf "$tmp" 2>/dev/null
      return 2
    fi
    n=$((n - 1))
  done
  rm -rf "$tmp" 2>/dev/null
  [ -s "$out" ] && return 1
  # No link was found. Only now is the snapshot asked whether it read the
  # vault at all, because one that read nothing lists no links either. Asked
  # last, a linked .claude or .claude/scripts, which leaves the runner out of
  # the snapshot, is refused by name above rather than as an empty snapshot.
  if [ ! -s "$snap" ] || ! VL_WANT="./.claude/scripts/$runner.sh" LC_ALL=C awk '
       { p = $0; if (sub(/^[^ ]* [^ ]* /, "", p) && p == ENVIRON["VL_WANT"]) { found = 1; exit } }
       END { exit !found }' "$snap"; then
    VAULT_LINKS_PROBLEM="the fence's snapshot of the vault is empty or does not hold the runner itself"
    return 2
  fi
  return 0
}

# links_refusal_text <links-file>
# The refusal sentence for vault_links' rc 1: the count, at most ten of the
# links through shown_name, and how many more.
links_refusal_text() {
  local f="$1" n shown="" i=0 p
  n="$(LC_ALL=C awk 'END { print NR + 0 }' "$f")"
  while IFS= read -r p && [ "$i" -lt 10 ]; do
    shown="$shown${shown:+, }$(shown_name "$p")"
    i=$((i + 1))
  done < "$f"
  [ "$n" -gt 10 ] && shown="$shown, and $((n - 10)) more"
  printf 'the vault holds %s link(s), and a pass could write through one where the runner cannot see it: %s. Replace each with the folder or file it points to, or remove it (one under .git-common/ is in the git folder the vault'"'"'s .git file names). .obsidian and .git themselves may be links.' "$n" "$shown"
}

# ---------------------------------------------------------------------------
# Containment.
#
# A fence that only reports leaves whatever a steered pass planted in place: the
# run exits 2, the scheduler shows a task that ran, and the planted Obsidian
# plugin or git hook runs the next time something opens the vault. So a change
# to a STEERING or EXECUTION surface is contained before the runner exits:
#
#   1. the file as the pass left it is moved to a quarantine directory OUTSIDE
#      the vault (never deleted, so nothing a human wrote at the same moment is
#      lost). If that move fails, the file is renamed in place with the suffix
#      .runner-quarantined, which stops Obsidian or git from loading it;
#   2. the pre-pass copy is restored from a backup taken before the agent ran;
#   3. a tripwire is written, inside the vault and in the per-vault state
#      directory, and every runner and vault-check.sh refuse to run until a human
#      has read it and deleted it.
#
# A pass that dies before containment runs (the scheduler ends the task, the
# machine powers off) leaves an in-flight marker, and the next runner turns that
# marker into a tripwire instead of adopting the unknown state as its baseline.
#
# Changes to ordinary notes are not contained. A human may be editing one at the
# same moment, and git already shows the diff, so the fence reports them as
# before. A plugin that runs code from notes or script folders (DataviewJS,
# Templater, QuickAdd, CustomJS) is a documented limit of this choice.

TRIPWIRE_REL=".claude/logs/runner-tripwire"
INFLIGHT_REL=".claude/logs/runner-inflight"

# steering_filter [snapshot...]
# Reads relative paths on stdin and prints the ones that are steering or
# execution surfaces. One awk program, so the fence, the backup and containment
# can never disagree about the set, and matching is case-insensitive (a
# case-insensitive filesystem loads Gemini.md as GEMINI.md), except for the
# temporary names of the run log in .claude/logs, which match as written. Inside
# .claude/worktrees/<name>/ the same rules apply to the rest of the path, so a
# worktree's own CLAUDE.md or .claude/ counts and its notes do not. The symlink
# entries of the snapshots named as arguments mark which paths are links, because
# a link inside a nested git directory can move its hooks or config elsewhere.
steering_filter() {
  # Every test is a plain anchored pattern: the BWK awk that macOS ships does not
  # reliably treat $ or ^ as anchors inside an alternation group.
  #
  # LC_ALL=C, and it is load bearing rather than tidiness. Every name below is
  # compared as a literal after tolower, and tolower folds in whatever locale
  # the ambient session happens to have. Under tr_TR.UTF-8 or az_AZ.UTF-8 a
  # capital I folds to a dotless i, so tolower("GEMINI.md") is gemini.md with
  # the dot missing, the literal test fails, and a planted steering file is
  # reported by the fence and then left in place to load into the next session
  # as instructions. Measured on 2026-09-20 against this function: under that
  # locale GEMINI.md was not contained while CLAUDE.md and AGENTS.md were,
  # because only a name holding a capital I folds wrong.
  #
  # Pinning here rather than in the runners, because this is a containment
  # decision and it has to hold however it is reached. The retention runner
  # never calls this function at all, so a pin in the two passes that do call
  # it would leave anyone checking the third with the wrong answer.
  #
  # The files the vault's instruction files import (steering_imports, 1.7.5) are
  # steering files too. Their list is read through the environment, never -v,
  # which would treat a backslash in it as an escape. A list that is named but
  # cannot be read makes every path steering: the run cannot tell which notes
  # load into a session, so it fences them all.
  STEERING_IMPORTS_FILE="${STEERING_IMPORTS_FILE:-}" LC_ALL=C awk '
    BEGIN {
      impf = ENVIRON["STEERING_IMPORTS_FILE"]
      if (impf != "") {
        while ((r = (getline l < impf)) > 0) imp[tolower(l)] = 1
        if (r < 0) impall = 1
        close(impf)
      }
    }
    function steer(lp, islink) {
      if (lp == ".runner-line-break-names") return 1
      if (lp == ".claude/logs" || lp ~ /^\.claude\/logs\//) return 0
      if (lp == ".obsidian/community-plugins.json") return 1
      if (lp ~ /^\.obsidian\/plugins\// || lp ~ /^\.obsidian\/themes\// || lp ~ /^\.obsidian\/snippets\//) return 1
      if (lp == ".obsidian/plugins" || lp == ".obsidian/themes" || lp == ".obsidian/snippets") return 1
      if (lp ~ /^\.obsidian\//) return 0
      if (lp == ".git" || lp ~ /^\.git\// || lp == ".git-common" || lp ~ /^\.git-common\//) return 1
      if (lp == "90-auto-memory" || lp ~ /^90-auto-memory\//) return 1
      if (lp == ".aider.conf.yml" || lp == ".geminiignore" || lp == ".cursorignore" || lp == ".cursorrules" || lp == ".windsurfrules") return 1
      n = split(lp, part, "/")
      base = part[n]
      # .hermes.md, or HERMES.md, is the project context file of Hermes Agent,
      # which loads it as instructions the way other harnesses load AGENTS.md.
      # OpenCode reads opencode.json and opencode.jsonc from the folder it is
      # started in and from every folder above it, and either can name plugins
      # and MCP commands to run, so both count at any depth. Oh My Pi starts the
      # MCP servers a project mcp.json names, beside .mcp.json, without asking,
      # so that name counts too. The two reserved
      # names markers let run-tests.sh check that the promotion agent is told
      # every name on the line below each of them.
      # reserved-names: base
      if (base == "claude.md" || base == "claude.local.md" || base == "agents.md" || base == "agents.override.md" || base == "gemini.md" || base == ".hermes.md" || base == "hermes.md" || base == ".mcp.json" || base == "mcp.json" || base == ".gitattributes" || base == ".gitignore" || base == "opencode.json" || base == "opencode.jsonc") return 1
      # A .git entry below the vault root is a submodule gitlink or an embedded
      # repository, and rewriting it points git at another config and hooks.
      # Inside a nested git directory only the files that run code or redirect
      # git count, and any symlink. Its index, objects, refs and logs change in
      # normal use. A ref may have any name, config included, so the ref folders
      # heads, tags, remotes, prefetch, notes and rewritten are left out, as the
      # fence leaves them out of .git/modules and .git/worktrees.
      if (base == ".git") return 1
      for (i = 1; i < n; i++) {
        if (part[i] != ".git") continue
        for (j = i + 1; j < n - 1; j++) {
          if (part[j] != "refs") continue
          ns = part[j + 1]
          if (ns == "heads" || ns == "tags" || ns == "remotes" || ns == "prefetch" || ns == "notes" || ns == "rewritten") return 0
        }
        if (islink) return 1
        if (base == "config" || base == "config.worktree" || base == "commondir") return 1
        for (j = i + 1; j < n; j++) if (part[j] == "hooks") return 1
        if (part[n - 1] == "info" && (base == "attributes" || base == "grafts")) return 1
        if (n >= 3 && part[n - 2] == "objects" && part[n - 1] == "info" && base == "alternates") return 1
        break
      }
      # Every component, the last included: a symlink named .claude is a harness
      # folder too, wherever it points. .omp belongs to Oh My Pi, which runs the
      # hooks and extensions in it with no trust prompt, and .agent is the
      # singular folder it reads skills, rules and system prompts from too.
      # Google Antigravity reads rules, skills, workflows, hooks.json and
      # mcp_config.json from .agents and also from .agent, _agents and _agent.
      for (i = 1; i <= n; i++) {
        # reserved-names: component
        if (part[i] == ".claude" || part[i] == ".agents" || part[i] == ".agent" || part[i] == ".codex" || part[i] == ".gemini" || part[i] == ".cursor" || part[i] == ".windsurf" || part[i] == ".opencode" || part[i] == ".pi" || part[i] == ".omp" || part[i] == ".github" || part[i] == ".vscode" || part[i] == "_agents" || part[i] == "_agent") return 1
      }
      return 0
    }
    # A file in a .claude/logs folder that a runner, a hook or a launchd job
    # writes, which is never steering. <lp> is the lower-cased path; the last
    # part of the line as written ($0) is used for the temporary names of the
    # run log, matched as written because snapshot_tree leaves out that same
    # name. A name whose fixed part differs in case belongs to no runner, and
    # stays fenced. One function for the vault root and for a worktree, whose
    # logs used to be left out whatever they held (1.7.1).
    function logkept(lp,   n, part, base, m, opart, obase) {
      n = split(lp, part, "/")
      base = part[n]
      m = split($0, opart, "/")
      obase = opart[m]
      return (base ~ /\.log$/ || base == "dream-pass.git-state.txt" || base == "promotion-pass.git-state.txt" \
          || base == "dream-pass.prompt.md" || base == "promotion-pass.prompt.md" \
          || base == "runner-tripwire" || base == "runner-inflight" \
          || base ~ /^runner-tripwire\.tmp\./ || base ~ /^runner-inflight\.tmp\./ \
          || obase ~ /^dream-agent\.run\.log\.runner-tmp\.[A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9]$/ \
          || obase ~ /^promotion-agent\.run\.log\.runner-tmp\.[A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9][A-Za-z0-9]$/ \
          || base == "dream-pass.launchd.out" || base == "dream-pass.launchd.err" \
          || base == "promotion-pass.launchd.out" || base == "promotion-pass.launchd.err" \
          || base == "vault-retention.launchd.out" || base == "vault-retention.launchd.err")
    }
    # A snapshot line is "checksum size ./path", and a symlink checksum starts with L.
    phase == 1 {
      if ($0 ~ /^L/) {
        p = $0
        sub(/^[^ ]* [^ ]* /, "", p)
        sub(/^\.\//, "", p)
        link[tolower(p)] = 1
      }
      next
    }
    {
      lp = tolower($0)
      if ((lp in imp) || (impall && lp !~ /^\.claude\/logs\//)) { print $0; next }
      islink = (lp in link)
      # In the vault .claude/logs only files the runners, hooks and launchd jobs
      # do not write are fenced, so any change there is a planted file. The
      # names left out are the ones snapshot_tree leaves out. snapshot_tree
      # matches them as written and this filter in any case, so a planted name
      # that differs only in case is listed and reported, and not contained. The
      # temporary names of the run log match as written on both sides. The
      # .claude/logs of a worktree is held to the same rule below.
      if (lp ~ /^\.claude\/logs\//) {
        if (logkept(lp)) next
        print $0
        next
      }
      # A direct child of .claude/worktrees/ is a worktree folder, which is not
      # steering, unless its own name is: a CLAUDE.md or .mcp.json placed there
      # is read by a session started in any worktree below it. A link there is
      # steering too, since a worktree is a folder and a link can put one
      # anywhere, and so is everything under a child whose own name is a
      # harness folder (.claude, .git): that is no worktree. The line-break
      # marker means something only at the vault root, so the one in a
      # worktree belongs to its session. .claude/worktrees itself is a folder
      # like the others, unless it is a link, which puts every worktree, and
      # the instruction files a session there reads, wherever it points.
      if (lp ~ /^\.claude\/worktrees\/[^\/]+\//) {
        wt = lp
        sub(/^\.claude\/worktrees\//, "", wt)
        sub(/\/.*$/, "", wt)
        if (wt != ".runner-line-break-names" && steer(wt, 0)) { print $0; next }
        sub(/^\.claude\/worktrees\/[^\/]+\//, "", lp)
        if (lp == ".runner-line-break-names") next
        # The .claude/logs of a worktree gets the same rule as the root: what
        # the hooks and runners of its session write stays out, and anything
        # else is fenced. It used to be left out whatever it held, so a
        # CLAUDE.md planted there passed (1.7.1).
        if (lp ~ /^\.claude\/logs\//) {
          if (logkept(lp)) next
          print $0
          next
        }
      } else if (lp == ".claude/worktrees") {
        if (islink) print $0
        next
      } else if (lp ~ /^\.claude\/worktrees\/[^\/]*$/) {
        sub(/^\.claude\/worktrees\//, "", lp)
        if (lp == "" || lp == ".runner-line-break-names") next
        if (!islink && !steer(lp, islink)) next
        print $0
        next
      }
      if (steer(lp, islink)) print $0
    }' phase=1 "$@" phase=2 -
}

# steering_norm <relative-path>
# Sets SI_NORM to the path with empty and . parts dropped and each .. taken out
# with the part before it, as steering_imports' awk norm() does. Fails when a ..
# would climb above where the path starts. Parameter expansion only.
steering_norm() {
  local rest="$1" part out=""
  SI_NORM=""
  while [ -n "$rest" ]; do
    case "$rest" in
      */*) part="${rest%%/*}"; rest="${rest#*/}" ;;
      *) part="$rest"; rest="" ;;
    esac
    case "$part" in
      ''|.) ;;
      ..)
        case "$out" in
          '') return 1 ;;
          */*) out="${out%/*}" ;;
          *) out="" ;;
        esac ;;
      *) out="${out:+$out/}$part" ;;
    esac
  done
  SI_NORM="$out"
}

# steering_imports <root> <out>
# Writes to <out>, one per line and relative to <root>, every file the vault's
# instruction files import, followed to the end (1.7.5, H2): a note an
# instruction file imports loads into every session as instructions, so a pass
# that rewrites it steers the next session as surely as one that rewrites
# CLAUDE.md. The runners list them once, from the vault as it is before the
# pass, so the fence, the backup and containment hold one set for the run
# (steering_filter reads <out> through STEERING_IMPORTS_FILE).
#
# The roots are CLAUDE.md, AGENTS.md and CLAUDE.local.md at the vault root and
# .claude/CLAUDE.md, matched without regard to case. Claude Code's rules
# (code.claude.com/docs/en/memory.md, "Import additional files", read
# 2026-11-21) take a relative path from the importing file's folder and end it
# at the first space, "\ " being a space. Everything that could be an import
# under those rules is listed, and more: an @ counts unless a letter or digit
# comes just before it (so an e-mail address does not), the path ends at a
# space, tab, no-break space, form feed or vertical tab, and code spans, fenced
# blocks and quotes are not skipped, because a fence or a span read wrongly
# would drop every import after it, and a file listed that loads nowhere costs
# only a tripwire when a pass changes it, while one missed is not put back. For
# the same reason each path is also listed without leading quotes or brackets
# and trailing punctuation, imports are followed past Claude Code's four hops
# (other harnesses load AGENTS.md too), and a file reached through a link is
# listed, and its imports read, by its real path in the vault as well. A CR at
# a line's end is dropped. Listed whether or not the file exists, so a pass that
# creates one is contained too. An absolute or ~/ path counts only when it is
# inside the vault as <root> spells it, its pwd -P spelling or the other Git
# Bash spelling of either; anything outside the vault is outside the fence
# anyway. Known limit: other instruction files (a CLAUDE.md below the root,
# .claude/rules) are steering files themselves, but what they import is not
# followed. Fails when <out> cannot be written or more than 5000 files would be
# read, so a runner refuses rather than fence part of the set.
steering_imports() {
  local root="$1" out="$2" roots rootp new p d l phys hops round=0
  : > "$out" 2>/dev/null || return 1
  rootp="$(cd "$root" 2>/dev/null && pwd -P)" || return 1
  roots="$(cd "$root" 2>/dev/null && {
    LC_ALL=C find . -maxdepth 1 \( -type f -o -type l \) \( -iname claude.md -o -iname agents.md -o -iname claude.local.md \) -print 2>/dev/null
    [ -d .claude ] && LC_ALL=C find ./.claude/ -maxdepth 1 \( -type f -o -type l \) -iname claude.md -print 2>/dev/null
  })"
  while :; do
    printf '%s\n' "$roots" | SI_ROOT="${root%/}" SI_ROOT_REAL="${rootp%/}" SI_HOME="${HOME:-}" LC_ALL=C awk '
      function norm(p,   n, part, i, k, st, o) {
        n = split(p, part, "/")
        k = 0
        for (i = 1; i <= n; i++) {
          if (part[i] == "" || part[i] == ".") continue
          if (part[i] == "..") { if (k == 0) return ""; k--; continue }
          st[++k] = part[i]
        }
        o = ""
        for (i = 1; i <= k; i++) o = o (i > 1 ? "/" : "") st[i]
        return o
      }
      function rel_of(raw, dir,   p, lp, a) {
        p = raw
        if (substr(p, 1, 2) == "~/") {
          if (home == "") return ""
          p = home substr(p, 2)
        }
        if (p ~ /^\// || p ~ /^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:[\/\\]/) {
          gsub(/\\/, "/", p)
          lp = tolower(p)
          for (a = 1; a <= nsp; a++) if (index(lp, sp[a] "/") == 1) return norm(substr(p, length(sp[a]) + 2))
          return ""
        }
        return norm(dir == "" ? p : dir "/" p)
      }
      function add(rel) {
        if (rel == "" || (rel in seen)) return
        seen[rel] = 1
        q[++qn] = rel
        print rel
      }
      function trimmed(t,   lead, trail) {
        lead = "\"\047([<*`"
        trail = ".,;:!?)]>*`|_~\"\047"
        while (length(t) && index(lead, substr(t, 1, 1))) t = substr(t, 2)
        while (length(t) && index(trail, substr(t, length(t), 1))) t = substr(t, 1, length(t) - 1)
        return t
      }
      # The path up to the first character Markdown wraps a word in, so
      # [@x.md](u) and |@x.md| give x.md too (round 2 of the review).
      function cut(t,   i, set) {
        set = "]|*<>()`\"\047"
        for (i = 2; i <= length(t); i++) if (index(set, substr(t, i, 1))) return substr(t, 1, i - 1)
        return t
      }
      function scan(rel,   dir, f, line, n, i, j, c, path, t) {
        dir = rel
        if (dir ~ /\//) sub(/\/[^\/]*$/, "", dir); else dir = ""
        f = root "/" rel
        while ((getline line < f) > 0) {
          sub(/\r$/, "", line)
          n = length(line)
          for (i = 1; i <= n; i++) {
            if (substr(line, i, 1) != "@") continue
            if (i > 1 && index("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789", substr(line, i - 1, 1))) continue
            path = ""
            j = i + 1
            while (j <= n) {
              c = substr(line, j, 1)
              if (c == "\\" && substr(line, j + 1, 1) == " ") { path = path " "; j += 2; continue }
              if (c == " " || c == "\t" || c == "\f" || c == "\v" || substr(line, j, 2) == "\302\240") break
              path = path c
              j++
            }
            i = j
            if (path == "") continue
            add(rel_of(path, dir))
            t = trimmed(path)
            if (t != path && t != "") add(rel_of(t, dir))
            t = trimmed(cut(trimmed(path)))
            if (t != path && t != "") add(rel_of(t, dir))
          }
        }
        close(f)
      }
      BEGIN {
        root = ENVIRON["SI_ROOT"]
        home = ENVIRON["SI_HOME"]
        sub(/\/+$/, "", home)
        nsp = 0
        r[1] = root
        r[2] = ENVIRON["SI_ROOT_REAL"]
        for (k = 1; k <= 2; k++) {
          if (r[k] == "") continue
          sp[++nsp] = tolower(r[k])
          if (r[k] ~ /^\/[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]\//) sp[++nsp] = tolower(substr(r[k], 2, 1) ":" substr(r[k], 3))
          if (r[k] ~ /^[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:\//) sp[++nsp] = tolower("/" substr(r[k], 1, 1) substr(r[k], 3))
        }
      }
      { x = norm($0); if (x != "") add(x) }
      END {
        for (h = 1; h <= qn && h <= 5000; h++) scan(q[h])
        if (qn > 5000) exit 3
      }
    ' > "$out.new" 2>/dev/null || { rm -f "$out.new"; return 1; }
    # Each listed file that is there through a link, or in a linked folder, is
    # listed by its real path in the vault too, and read from there, so its
    # relative imports are taken from both folders. Whether or not the file
    # exists yet, so long as its folder does: a pass that creates it creates it
    # at its real path (round 2 of the review).
    new=""
    while IFS= read -r p; do
      case "$p" in
        */*) d="$(cd "$root/${p%/*}/" 2>/dev/null && pwd -P)" || continue ;;
        *) d="$rootp" ;;
      esac
      phys="$d/${p##*/}"
      hops=0
      while [ -L "$phys" ] && [ "$hops" -lt 40 ]; do
        l="$(readlink "$phys" 2>/dev/null)" || break
        case "$l" in /*) phys="$l" ;; *) phys="${phys%/*}/$l" ;; esac
        d="$(cd "${phys%/*}/" 2>/dev/null && pwd -P)" || break
        phys="$d/${phys##*/}"
        hops=$((hops + 1))
      done
      case "$phys" in "$rootp"/*) phys="${phys#"$rootp"/}" ;; *) continue ;; esac
      # A hop into a folder that is not there leaves the link's own spelling
      # (./gone/x.md), which the next round lists as gone/x.md: without this
      # the same path read as new every round, and a dangling link made every
      # pass refuse (round 3 of the review).
      steering_norm "$phys" || continue
      phys="$SI_NORM"
      [ -n "$phys" ] && [ "$phys" != "$p" ] || continue
      LC_ALL=C grep -qxF -- "$phys" "$out.new" && continue
      new="$new$phys
"
    done < "$out.new"
    mv -f "$out.new" "$out" 2>/dev/null || return 1
    [ -n "$new" ] && [ "$round" -lt 5 ] || break
    roots="$roots
$new"
    round=$((round + 1))
  done
  # Links still leading somewhere new after five rounds: the set is not known
  # in full, so this fails, as the 5000-file cap does, and the runner refuses.
  if [ -n "$new" ]; then
    printf '%s' "$new" >> "$out"
    return 1
  fi
  return 0
}

# is_restorable_path <relative-path>
# .git-common/ lives outside the vault, so it is detected and put in the
# tripwire but never restored by this runner.
is_restorable_path() {
  case "$1" in
    .git-common|.git-common/*) return 1 ;;
    *) return 0 ;;
  esac
}

# backup_steering <root> <before-snapshot> <tarball>
# Archives every steering file the before-snapshot lists, and every symlink it
# lists, because containment treats any link the pass changes as steering and
# puts the old one back. A link with other listed paths below it, such as a
# .obsidian that is a symlink, is left out: those paths are read through it, and
# extracting the link first would carry them through it. Writes <tarball>.list.
# Returns non-zero, after which the runner must refuse to start, when tar is
# missing or the archive does not hold every listed member. GNU tar exits 1 when
# a file changed while it was read, which is not a failure if the member is
# there, so the archive's own listing is the evidence, not the status.
backup_steering() {
  local root="$1" snap="$2" tarball="$3" want have
  command -v tar >/dev/null 2>&1 || return 1
  {
    snapshot_paths "$snap" | steering_filter "$snap"
    awk '/^L/ { sub(/^[^ ]* [^ ]* /, ""); sub(/^\.\//, ""); print }' "$snap"
  } | grep -v '^\.git-common' | grep -vxF "$LINE_BREAK_MARKER" | LC_ALL=C sort -u | awk '
    # Sorted, so the paths below a path follow it, with only names that start
    # with the same text in between. A path with any path below it is dropped.
    { lines[NR] = $0 }
    END {
      for (i = 1; i <= NR; i++) {
        below = 0
        for (j = i + 1; j <= NR; j++) {
          if (index(lines[j], lines[i] "/") == 1) { below = 1; break }
          if (substr(lines[j], 1, length(lines[i])) != lines[i]) break
        }
        if (!below) print lines[i]
      }
    }' > "$tarball.list"
  if [ ! -s "$tarball.list" ]; then
    : > "$tarball"
    return 0
  fi
  # tar is given its own copy of the list with ./ in front of every line, so a
  # path such as -x/.gitignore is read as a name and not as an option (C7,
  # 1.7.1). The plain list stays as it is, because containment greps it for the
  # vault-relative path. Members are stored as ./path and extract to the same
  # place.
  sed 's|^|./|' "$tarball.list" > "$tarball.tarlist" || return 1
  ( cd "$root" && tar -cf "$tarball" -T "$tarball.tarlist" ) 2>/dev/null
  want="$(awk 'END{print NR+0}' "$tarball.list")"
  have="$(tar -tf "$tarball" 2>/dev/null | awk 'END{print NR+0}')"
  [ "$have" -ge "$want" ] && [ "$want" -gt 0 ]
}

# path_key <path>
# The form in which two paths are compared. Repeated slashes are squeezed. On
# Windows the path is first converted to its long Windows form, because Git Bash
# can spell one folder as /tmp/x, /c/Users/.../Temp/x or with 8.3 short names.
# On Windows and macOS, whose file systems ignore case by default, ASCII letters
# are lowercased, in the C locale so that a scheduler's locale and a terminal's
# give the same result.
path_key() {
  case "$RUNNER_UNAME" in
    MINGW*|MSYS*|CYGWIN*)
      { cygpath -m -l "$1" 2>/dev/null || printf '%s' "$1"; } | tr -s '/' | LC_ALL=C tr 'A-Z' 'a-z' ;;
    Darwin*) printf '%s' "$1" | tr -s '/' | LC_ALL=C tr 'A-Z' 'a-z' ;;
    *) printf '%s' "$1" | tr -s '/' ;;
  esac
}

# resolved_path <absolute-path>
# The path with symlinks resolved through its nearest existing ancestor, so a
# directory that does not exist yet is judged by where it would be created.
resolved_path() {
  local p="$1" rest=""
  while [ ! -d "$p" ]; do
    case "$p" in /|"") break ;; esac
    rest="/${p##*/}$rest"
    p="${p%/*}"
    [ -n "$p" ] || p="/"
  done
  printf '%s%s\n' "$(cd "$p" 2>/dev/null && pwd -P)" "$rest"
}

# vault_state_dir <root>
# Per-vault state directory OUTSIDE the vault, so nothing kept there is indexed by
# Obsidian, synced with the vault folder, or reachable by an agent's file tools
# in the vault. VAULT_STATE_DIR overrides it (the test suite uses that). Only an
# absolute path that is not inside the vault is accepted. A Windows path such as
# "C:/Users/Some One/vault-state" is converted first. A rejected value is replaced
# with a directory under the system temp folder, and a warning saying so goes to
# stderr, which the runners append to their log. Set VAULT_STATE_DIR the same way
# for both runners and for any shell that runs vault-check.sh, or they look in
# different places.
#
# The default <id> is a checksum of the vault's resolved path, compared as
# path_key does, so a symlinked, relative, short-name or differently cased
# spelling of the same vault gets the same state directory in every runner and
# in vault-check.sh. A subst or mapped drive letter, and on macOS a differently
# normalized Unicode name, still count as another path.
vault_state_dir() {
  local root="$1" base id dir croot kroot
  croot="$(cd "$root" 2>/dev/null && pwd -P)"
  kroot="$(path_key "${croot:-$root}")"
  id="$(printf '%s' "$kroot" | "${RUNNER_CKSUM:-cksum}" | cut -d' ' -f1)"
  if [ -n "${VAULT_STATE_DIR:-}" ]; then
    dir="$VAULT_STATE_DIR"
    command -v cygpath >/dev/null 2>&1 && dir="$(cygpath -u "$dir" 2>/dev/null || printf '%s' "$dir")"
  else
    base=""
    if [ -n "${LOCALAPPDATA:-}" ] && command -v cygpath >/dev/null 2>&1; then
      base="$(cygpath -u "$LOCALAPPDATA")"
    fi
    case "$base" in /*) ;; *) base="${XDG_STATE_HOME:-${HOME:-}/.local/state}" ;; esac
    dir="$base/claude-memory-vault/$id"
  fi
  case "$dir" in
    ""|/.local/state/*|*/../*|*/..|"$root"|"$root"/*) dir="" ;;
    /*) case "$(path_key "$(resolved_path "$dir")")" in "$kroot"|"$kroot"/*) dir="" ;; esac ;;
    *) dir="" ;;
  esac
  if [ -z "$dir" ]; then
    dir="${TMPDIR:-/tmp}/claude-memory-vault-state-$id"
    [ -n "${VAULT_STATE_DIR:-}" ] && printf '[%s] WARNING: VAULT_STATE_DIR "%s" is not an absolute path outside the vault. Using %s instead.\n' \
      "$(ts)" "$(shown_name "$VAULT_STATE_DIR")" "$(shown_name "$dir")" >&2
  fi
  printf '%s\n' "$dir"
}

# state_dir_ready <dir> <root>
# Creates the state directory, private to this account where the platform
# allows, and prints the path it resolves to. Fails unless it is a directory
# this account owns and can write, that is not world-writable, and that does not
# resolve into the vault. Another account could otherwise plant a forged tripwire
# or marker there, and a symlink planted at the temp-folder fallback could put
# the state back inside the agent's reach. A group-writable directory is
# allowed, because many Linux systems give each user a private group. Git Bash
# reports every file as owned by the current user and its mode bits are not
# ACLs, so on Windows only the check against the vault means anything.
#
# A symlink named as the state directory in a folder every account can write,
# such as the shared temp folder, is refused before anything else, because
# another account may have planted it. Then the path is resolved, every other
# check runs on the resolved path, and the runners use the printed path from then
# on, so pointing a symlink elsewhere after the check changes nothing. A folder
# above the resolved directory that every account can write and that has no
# sticky bit is refused too, because another account could rename the directory
# and put its own in its place. A folder above it that another account owns is
# not checked, so do not put the state directory under one.
#
# Returns 0 when ready, 1 when it could not be created or entered, 2 when this
# account does not own it or cannot write it, 3 when it is world-writable, 4 when
# it resolves into the vault, 5 when it is a symlink in a world-writable folder,
# 6 when find could not check the mode, and 7 when a folder above it is
# world-writable with no sticky bit. state_dir_problem turns the code into words.
# With nocreate as a third argument, a <dir> that is not a folder (once the link
# check above has passed) is not made, and the code is 9; the caller says what
# that means. A <root> that cannot be resolved is 10, which state_dir_problem
# words as 1, so only a caller that says what it means tells the two apart.
state_dir_ready() {
  local name parent real kroot open up
  name="$(printf '%s' "$1" | sed 's|//*$||')"
  parent="${name%/*}"
  [ -n "$parent" ] || parent=/
  if [ -L "$name" ]; then
    # -H, because the folder itself may be a link, as /tmp is on macOS.
    open="$(find -H "$parent" -maxdepth 0 -perm -0002 -print 2>/dev/null)" || return 6
    [ -z "$open" ] || return 5
  fi
  if [ ! -d "$1" ]; then
    [ "${3:-}" = nocreate ] && return 9
    ( umask 077 && mkdir -p "$1" ) 2>/dev/null || return 1
  fi
  real="$(cd "$1" 2>/dev/null && pwd -P)" || return 1
  [ -n "$real" ] && [ -d "$real" ] || return 1
  [ -O "$real" ] && [ -w "$real" ] || return 2
  open="$(find "$real" -maxdepth 0 -perm -0002 -print 2>/dev/null)" || return 6
  [ -z "$open" ] || return 3
  up="$real"
  while [ "$up" != / ] && [ -n "$up" ]; do
    up="${up%/*}"
    [ -n "$up" ] || up=/
    open="$(find "$up" -maxdepth 0 -perm -0002 ! -perm -1000 -print 2>/dev/null)" || return 6
    [ -z "$open" ] || return 7
  done
  kroot="$(path_key "$(cd "$2" 2>/dev/null && pwd -P)")"
  [ -n "$kroot" ] || return 10
  case "$(path_key "$real")" in "$kroot"|"$kroot"/*) return 4 ;; esac
  printf '%s\n' "$real"
}
# state_dir_problem <code> - the words for a state_dir_ready code, and for 8,
# which only the checks of the folder for the pass give (work_dir_checks, for
# memory_override and for the runner's own check): a folder that is not the path
# it resolves to, because it is a link, a folder above it changed between the
# resolution and the check's, or pwd -P spells its last part another way. A link
# above it that is there all along is resolved and accepted, and from 1.5.0 the
# snapshots, the backup, git's hooks folder and the settings file all use the
# resolved path.
state_dir_problem() {
  case "$1" in
    2) printf 'is not owned by this account, or this account cannot write it' ;;
    3) printf 'is writable by every account' ;;
    4) printf 'resolves into the vault' ;;
    5) printf 'is a symlink in a folder every account can write' ;;
    6) printf 'could not be checked for write access by other accounts' ;;
    7) printf 'is inside a folder every account can write that has no sticky bit' ;;
    8) printf 'is not the path it resolves to: it is a link, or a folder above it changed during the checks, or pwd -P spells its last part another way (. or .., or on Windows an 8.3 name)' ;;
    *) printf 'could not be created, or cannot be entered' ;;
  esac
}

# path_under_by_identity <dir> <root>
# True when <dir>, or a folder above it, is <root> itself by file identity
# (test -ef), however either is spelled. <dir> is an absolute Git Bash or POSIX
# path, or on Windows a drive path (C:/...), which Git Bash's test compares
# with its own spelling of the same folder. <dir> must be absolute: a relative
# one is compared from the current folder. Only a drive letter alone gets its
# slash back, so a folder whose name ends in a colon (a:) is walked past, not
# turned into a:/ and back again forever.
path_under_by_identity() {
  local up="$1"
  while [ -n "$up" ]; do
    [ "$up" -ef "$2" ] && return 0
    case "$up" in
      /|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/) return 1 ;;
      */*)
        up="${up%/*}"
        case "$up" in
          '') up=/ ;;
          [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:) up="$up/" ;;
        esac ;;
      *) return 1 ;;
    esac
  done
  return 1
}

# write_file_atomic <path> <content-file>
# Copies <content-file> to a temporary name beside <path> and renames it into
# place, then verifies a regular file (not a symlink) is there.
write_file_atomic() {
  local path="$1" src="$2" tmp
  tmp="$path.tmp.$$"
  mkdir -p "$(dirname "$path")" 2>/dev/null
  cp "$src" "$tmp" 2>/dev/null && mv -f "$tmp" "$path" 2>/dev/null
  rm -f "$tmp" 2>/dev/null
  [ -f "$path" ] && [ ! -L "$path" ]
}

# vault_logs_linked <root>
# True when .claude or .claude/logs in the vault is a link, which a pass may have
# made, so a write into .claude/logs would land wherever the link points.
vault_logs_linked() {
  [ -L "$1/.claude" ] || [ -L "$1/.claude/logs" ]
}

# write_vault_copy <root> <path> <content-file>
# write_file_atomic for a copy in the vault, where a pass can reach it. Nothing is
# written while vault_logs_linked holds. The temporary file is one mktemp made,
# under a name it picked, or, where mktemp fails or makes no file (the tripwire
# must not depend on mktemp), one made here under a name from $RANDOM: refused
# when anything is already there, which a pass could have put at a name it
# guessed, and created with noclobber, which refuses a file, a link to a file or a
# dangling link put there after that check but still opens a device or a FIFO (a
# process still running could race it; nothing in shell closes that). A link at <path>
# itself is removed first, because mv would move the copy into a folder it
# names, outside the vault; when it cannot be removed nothing is written.
# Returns 1 when no copy is in place.
write_vault_copy() {
  local root="$1" path="$2" src="$3" tmp
  vault_logs_linked "$root" && return 1
  mkdir -p "$(dirname "$path")" 2>/dev/null
  if [ -L "$path" ]; then
    rm -f "$path" 2>/dev/null
    [ -L "$path" ] && return 1
  fi
  tmp="$(mktemp "$path.tmp.$$.XXXXXX" 2>/dev/null)"
  if [ -n "$tmp" ] && [ -f "$tmp" ]; then
    cp "$src" "$tmp" 2>/dev/null && mv -f "$tmp" "$path" 2>/dev/null
  else
    tmp="$path.tmp.$$.${RANDOM:-0}${RANDOM:-0}"
    { [ -e "$tmp" ] || [ -L "$tmp" ]; } && return 1
    ( set -C; cat "$src" > "$tmp" ) 2>/dev/null && mv -f "$tmp" "$path" 2>/dev/null
  fi
  rm -f "$tmp" 2>/dev/null
  [ -f "$path" ] && [ ! -L "$path" ]
}

# guard_exists <root> <state-dir> <relative-name>
# True when the named guard file exists, or is a symlink (even a dangling one),
# in the vault or in the state directory.
guard_exists() {
  local p1="$1/$3" p2="$2/$(basename "$3")"
  [ -e "$p1" ] || [ -L "$p1" ] || [ -e "$p2" ] || [ -L "$p2" ]
}

# write_tripwire <root> <state-dir> <runner> <reason> <quarantine-dir> <handled-list> [<errors-list> [stop]]
# Writes the tripwire in the vault and in the state directory. Returns 0 when at
# least one copy is verified in place, 1 when neither could be written. With
# "stop" the handled list is what a stop found, and nothing was quarantined.
write_tripwire() {
  local state="$2" body ok=1
  # The body is built in the state directory when no temporary file can be made
  # or written, because the tripwire must not depend on TMPDIR.
  for body in "$(mktemp 2>/dev/null || mktemp -t tripwire 2>/dev/null)" "$state/tripwire-body.$$"; do
    [ -n "$body" ] || continue
    tripwire_text "$@" 2>/dev/null > "$body" && break
    rm -f "$body" 2>/dev/null
    body=""
  done
  [ -n "$body" ] || return 1
  # The state directory copy first. A signal handler takes that copy as proof
  # that this run set the tripwire, and adds to it instead of replacing it.
  write_file_atomic "$state/$(basename "$TRIPWIRE_REL")" "$body" && ok=0
  write_vault_copy "$1" "$1/$TRIPWIRE_REL" "$body" && ok=0
  rm -f "$body"
  return "$ok"
}

# tripwire_text <root> <state-dir> <runner> <reason> <quarantine-dir> <handled-list> [<errors-list> [stop|unverified|uncontained]]
# Prints the text of the tripwire that write_tripwire writes. The unverified
# shape is for a pass whose runner could not trust its own folder: nothing was
# moved or restored, and <quarantine-dir> names that folder, kept for review.
# The uncontained shape is for a pass that ended before containment ran (a
# signal, or a marker a dead pass left): nothing was moved or restored either,
# and <quarantine-dir> is not shown. Both print LOG_MOVED_NOTE when it is set.
tripwire_text() {
  local state="$2" runner="$3" reason="$4" qdir="$5" handled="$6" errors="${7:-}" shape="${8:-}"
  {
    printf 'TRIPWIRE set by %s at %s\n\n' "$runner" "$(ts)"
    printf 'Reason: %s\n\n' "$reason"
    if [ "$shape" = stop ]; then
      printf 'What the stop found:\n'
      sed 's/^/  /' "$handled"
      if [ "${KILL_FAILED_LOCKED:-0}" -eq 1 ]; then
        printf '\nThe run lock %s is marked KILL_FAILED as well, so no runner starts until it\n' "$RUN_LOCK_DIR"
        printf 'is deleted.\n'
      else
        printf '\nThe run lock could not be marked KILL_FAILED, so only this file holds later\n'
        printf 'passes back. Do not delete a run lock folder, which may belong to a running pass.\n'
      fi
      if [ -s "$state/inflight-backup.tar" ]; then
        printf 'The pre-pass backup of the steering surfaces is kept at\n%s.\n' "$state/inflight-backup.tar"
        printf "End the process, review the vault against that backup and 'git status', then\n"
      else
        printf 'No pre-pass backup of the steering surfaces was made to review against.\n'
        printf "End the process, review the vault with 'git status', then\n"
      fi
      if [ "${KILL_FAILED_LOCKED:-0}" -eq 1 ]; then
        printf 'delete this file and the lock folder.\n'
      else
        printf 'delete this file.\n'
      fi
    elif [ "$shape" = unverified ] || [ "$shape" = uncontained ]; then
      # Nothing was put back, so git config, git hooks and Obsidian plugins the
      # pass may have planted are still in place: git runs the first two (a
      # core.fsmonitor command at the first git status, a pager at git reflog),
      # Obsidian loads the third.
      if [ "$shape" = unverified ]; then
        printf 'Nothing was moved or restored, because the runner could not tell what the\n'
        printf 'pass changed.\n'
      else
        printf 'Nothing was moved or restored, because containment did not run.\n'
      fi
      printf 'Until the vault is reviewed, do not open it in Obsidian or an agent session,\n'
      printf 'and run no git command in it before the steering surfaces have been checked:\n'
      printf 'the pass may have changed .git/config or .git/hooks, which git runs, or\n'
      printf '.obsidian/, which Obsidian loads. That includes git that starts on its own,\n'
      printf 'in a shell prompt that shows git state or an editor with git integration.\n'
      if [ -s "$state/inflight-backup.tar" ]; then
        printf 'Compare the steering surfaces, those three among them, with the pre-pass\n'
        printf 'backup of them at\n%s\n' "$state/inflight-backup.tar"
        printf '(copy it first, because the next pass replaces it), without git: unpack the\n'
        printf 'copy into an empty folder with tar -xf, compare that folder with the vault\n'
        printf 'with diff -r (with --no-dereference where your diff has it, so a link is\n'
        printf 'compared rather than followed), and put back what differs.\n'
      else
        printf 'No pre-pass backup of the steering surfaces is there to compare against, so\n'
        printf 'check those three by hand.\n'
      fi
      printf 'Where .git is a file, the git folder it names is outside the vault and outside\n'
      printf 'the backup: check its config and hooks by hand as well.\n'
      printf 'A .git deeper in the vault is a steering surface too, and diff -r shows a new\n'
      printf 'one only as a new folder above it: list every .git with find . -name .git, and\n'
      printf 'check the config and hooks of any you did not make.\n'
      printf 'A link in .claude/logs, or .claude itself as a link, is in neither the backup\n'
      printf 'nor git: list them with find .claude -type l, and remove any you did not make\n'
      printf 'once you have checked what it names.\n'
      printf 'Then review the rest of the vault. Where it is a git repository, start with\n'
      printf 'git -c core.fsmonitor=false --no-pager status --ignore-submodules=all, which\n'
      printf 'starts no fsmonitor command or pager and stays out of repositories nested in it.\n'
      if [ "$shape" = unverified ]; then
        printf "The runner's folder for the pass is kept, for the review, at\n%s.\n" "$qdir"
      fi
      if [ -n "${LOG_MOVED_NOTE:-}" ]; then
        printf '%s\n' "$LOG_MOVED_NOTE"
      fi
    else
      printf 'Changed files were moved to the quarantine and restored from the pre-pass\n'
      printf 'backup where one existed. Git HEAD and refs are never rewritten, so check them\n'
      printf "with 'git reflog'. Anything under .git-common/ is outside the vault and was not\n"
      printf 'restored.\n\n'
      printf 'Quarantine: %s\n\n' "$qdir"
      if [ -s "$handled" ]; then
        printf 'Paths:\n'
        sed 's/^/  /' "$handled"
      fi
    fi
    if [ -n "$errors" ] && [ -s "$errors" ]; then
      printf '\nCONTAINMENT-ERROR (not quarantined, or not restored. Check these first.)\n'
      sed 's/^/  /' "$errors"
    fi
    printf '\nNo runner, and not vault-check.sh, will run while this file exists.\n'
    case "$shape" in
      stop) ;;
      unverified|uncontained) printf 'Review the vault as above, then delete this file. ' ;;
      *) printf 'Review the paths above, then delete this file. ' ;;
    esac
    printf 'The runners also keep a copy\n'
    printf 'at %s. Delete that too.\n' "$state/$(basename "$TRIPWIRE_REL")"
  }
}

# mark_inflight <root> <state-dir> <runner> / clear_inflight <root> <state-dir>
# The marker names the runner and its pid. It is removed only once containment
# has checked the pass, so any death before that leaves it behind. mark_inflight
# fails unless the state-directory copy, which the agent cannot reach, is in
# place, because the runner must not start the agent without it.
mark_inflight() {
  local body rc
  body="$(mktemp 2>/dev/null || mktemp -t inflight)" || return 1
  printf 'runner=%s\npid=%s\nstarted=%s\n' "$3" "$$" "$(ts)" > "$body"
  write_vault_copy "$1" "$1/$INFLIGHT_REL" "$body"
  write_file_atomic "$2/$(basename "$INFLIGHT_REL")" "$body"
  rc=$?
  rm -f "$body"
  return "$rc"
}
clear_inflight() {
  rm -f "$1/$INFLIGHT_REL" "$2/$(basename "$INFLIGHT_REL")" 2>/dev/null
}

# tripwire_check <root> <state-dir> <runner> <log>
# Returns 0 when the vault is clear. Otherwise logs why and returns:
#   78  a tripwire exists, or an in-flight marker from a run that died before
#       containment (turned into a tripwire here)
#   70  an in-flight marker needed a tripwire and none could be written. The
#       marker is kept, so the next run refuses too
#
# Call it while holding the run lock. No other pass can then be running, so any
# in-flight marker belongs to a pass that died, whatever process now has its pid.
tripwire_check() {
  local root="$1" state="$2" runner="$3" log="$4" marker empty wrote tw advice
  if guard_exists "$root" "$state" "$TRIPWIRE_REL"; then
    # The state directory copy is named when it is a file, because the pass
    # cannot write it. The vault's copy is named otherwise, and only when it is
    # there, so the owner is never sent to a path that holds nothing. A pass can
    # write the vault's copy unseen, so its instructions are not vouched for.
    # vault-check.sh names the copy by the same rule.
    # Each path goes through shown_name, because the state directory is the
    # owner's to set and may hold a line break or an escape.
    tw="$state/$(basename "$TRIPWIRE_REL")"
    advice="Read $(shown_name "$tw") and do what it says, then delete it and its copy."
    if [ ! -f "$tw" ] || [ -L "$tw" ]; then
      if [ -e "$root/$TRIPWIRE_REL" ] || [ -L "$root/$TRIPWIRE_REL" ]; then
        advice="Read $(shown_name "$root/$TRIPWIRE_REL"), then delete it and anything at $(shown_name "$tw"). No copy in $(shown_name "$state") is a file, and a pass can write the copy in the vault, so a pass may have written this one. Check its reason against this log before you do anything it says."
      else
        advice="$(shown_name "$tw") is not a file, so it holds no tripwire text. Remove it, then read this log for why the tripwire was set."
      fi
    fi
    printf '[%s] TRIPWIRE: refusing to run. A previous pass changed a steering or execution surface, was interrupted before containment, or may have left a process running. %s\n' \
      "$(ts)" "$advice" >> "$log"
    return 78
  fi
  if guard_exists "$root" "$state" "$INFLIGHT_REL"; then
    # Only the state-directory copy is quoted. The agent cannot reach it, while
    # the copy in the vault is a file a pass, or a process a stop left, could have
    # written, and the tripwire's state copy is the one the owner is told to follow.
    marker="$state/$(basename "$INFLIGHT_REL")"
    if [ -f "$marker" ] && [ ! -L "$marker" ]; then
      marker="$(tr '\n' ' ' < "$marker" 2>/dev/null)"
    else
      marker="Only the copy of the in-flight marker in the vault was there, and a pass can write that copy, so what it says is not quoted."
    fi
    empty="$(mktemp 2>/dev/null || mktemp -t empty)"
    : > "$empty"
    wrote=1
    write_tripwire "$root" "$state" "$runner" \
      "a previous pass ended before containment ran (interrupted, killed, or the machine stopped), so the vault's steering surfaces are unverified. $marker" \
      "(none, because containment did not run. A pre-pass backup may be in the state directory.)" "$empty" "" uncontained && wrote=0
    rm -f "$empty"
    if [ "$wrote" -ne 0 ]; then
      printf '[%s] TRIPWIRE-ERROR: a previous pass never reached containment and no tripwire could be written. Treat the vault as unverified, and run no git command in it before the steering surfaces have been checked. The in-flight marker is kept. Refusing to run.\n' "$(ts)" >> "$log"
      return 70
    fi
    clear_inflight "$root" "$state"
    printf '[%s] TRIPWIRE: a previous pass never reached containment. Tripwire set, refusing to run.\n' "$(ts)" >> "$log"
    return 78
  fi
  return 0
}

# contain_steering_changes <root> <changed-list> <tarball> <quarantine-dir> <handled-out> <errors-out> <before-snapshot> <after-snapshot>
# For each changed steering path: quarantine the current file or symlink, then
# restore the pre-pass copy when one existed and the path is restorable. Writes
# the handled paths and the paths that could not be contained. Returns 0 when at
# least one steering path changed. The snapshots tell steering_filter which
# paths are symlinks.
#
# Every changed path that is a symlink after the pass counts as steering,
# wherever it is. A link the pass made or retargeted, even in an area it may
# write, can point a later session or git at files outside the vault, and a
# folder the pass swapped for a link would carry the quarantine move and the
# restore through it. Those links are handled first, so the paths under them are
# restored into a real folder. After that nothing is moved or restored through a
# symlink unless the link is the same in both snapshots. A link the owner keeps,
# such as a .obsidian shared from elsewhere, is still followed.
contain_steering_changes() {
  local root="$1" changed="$2" tarball="$3" qdir="$4" handled="$5" errors="$6" before="$7" after="$8"
  local rel restore rdirs d skip via
  : > "$handled"
  : > "$errors"
  steering_filter "$before" "$after" < "$changed" > "$handled.direct"
  awk 'phase == 1 { if ($0 ~ /^L/) { p = $0; sub(/^[^ ]* [^ ]* /, "", p); sub(/^\.\//, "", p); link[p] = 1 } next }
    ($0 in link)' phase=1 "$after" phase=2 "$changed" | LC_ALL=C sort -u > "$handled.links"
  {
    cat "$handled.links"
    awk 'phase == 1 { l[$0] = 1; next } !($0 in l)' phase=1 "$handled.links" phase=2 "$handled.direct" | LC_ALL=C sort -u
  } > "$handled"
  rm -f "$handled.direct" "$handled.links"
  [ -s "$handled" ] || return 1
  # The links the pass left as they were, the only ones a path may be reached through.
  LC_ALL=C comm -12 "$before" "$after" | awk '/^L/ { sub(/^[^ ]* [^ ]* /, ""); sub(/^\.\//, ""); print }' > "$handled.kept"

  restore="$(dirname "$tarball")/restore"
  rdirs="$(dirname "$tarball")/restored-dirs"
  rm -rf "$restore"
  mkdir -p "$restore"
  : > "$rdirs"
  # Extract once, never by member name: bsdtar reads member names as patterns.
  if [ -s "$tarball" ] && ! ( cd "$restore" && tar -xf "$tarball" ) 2>/dev/null; then
    printf '(the pre-pass backup could not be extracted, so the paths below may not have been restored)\n' >> "$errors"
  fi

  # Paths are sorted, so a symlink that replaced a whole directory (.git/hooks
  # pointing elsewhere) comes before the files that were under it. Restoring the
  # directory restores those files too; they must not then be quarantined again.
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    is_restorable_path "$rel" || continue
    skip=0
    while IFS= read -r d; do
      case "$rel" in "$d"/*) skip=1 ;; esac
    done < "$rdirs"
    [ "$skip" -eq 1 ] && continue
    # A link still standing above the path, other than one the pass left as it
    # was, is one that could not be quarantined or that appeared after the
    # second snapshot. Following it could move or write files outside the vault.
    via=""
    d="$(dirname "$rel")"
    while [ "$d" != . ] && [ "$d" != / ] && [ -n "$d" ]; do
      if [ -L "$root/$d" ] && ! grep -qxF -- "$d" "$handled.kept"; then via="$d"; fi
      d="$(dirname "$d")"
    done
    if [ -n "$via" ]; then
      printf '%s (the folder %s above it is a symlink the pass made or changed, so it was neither moved nor restored)\n' "$rel" "$via" >> "$errors"
      continue
    fi
    if [ -e "$root/$rel" ] || [ -L "$root/$rel" ]; then
      if ! { mkdir -p "$qdir/$(dirname "$rel")" && mv -f "$root/$rel" "$qdir/$rel"; } 2>/dev/null; then
        if mv -f "$root/$rel" "$root/$rel.runner-quarantined" 2>/dev/null; then
          printf '%s (quarantine unavailable, so renamed in place to %s.runner-quarantined)\n' "$rel" "$rel" >> "$errors"
        else
          printf '%s (could not be moved or renamed, so it is still live)\n' "$rel" >> "$errors"
          continue
        fi
      fi
    fi
    if [ -e "$restore/$rel" ] || [ -L "$restore/$rel" ]; then
      [ -d "$restore/$rel" ] && [ ! -L "$restore/$rel" ] && printf '%s\n' "$rel" >> "$rdirs"
      if ! { mkdir -p "$root/$(dirname "$rel")" && mv -f "$restore/$rel" "$root/$rel"; } 2>/dev/null; then
        printf '%s (pre-pass copy could not be restored)\n' "$rel" >> "$errors"
      fi
    elif grep -qxF -- "$rel" "$tarball.list" 2>/dev/null; then
      printf '%s (backed up before the pass, but missing from the extracted backup, so not restored)\n' "$rel" >> "$errors"
    fi
  done < "$handled"
  rm -f "$handled.kept"
  return 0
}

# ---------------------------------------------------------------------------
# Run lock.
#
# One pass at a time per vault, so two passes never race each other's fences or
# git's index. The lock is the directory run.lock in the state directory,
# outside the vault, because a pass that could rewrite the lock's owner file
# could make every later runner wait, or have one reclaim a live lock. mkdir is
# atomic on every platform the runners support.
#
# A lock is stale only when its runner is gone AND the lock is older than the
# longest run that runner declared. "Gone" means no process has the recorded
# pid, or the process that has it is not that runner, because its command line
# does not name the runner's script. A reused pid therefore does not keep a lock
# alive. A runner that is still alive is never reclaimed, however old its lock,
# because wall-clock age includes time the machine spent asleep.
#
# Every owner field is checked before use. Bash evaluates a variable used in
# arithmetic as an expression, and an expression can run a command.
#
#   RUN_LOCK_WAIT  seconds to wait for a held lock before exiting 75 (default 1800)
#   RUN_LOCK_POLL  seconds between checks (default 30)
#
# Known limits. A runner in another pid namespace, such as a container, or on a
# Linux system that hides other users' /proc entries, reads as gone. Runners
# share a lock only when they resolve the same state directory, so a Git Bash
# runner and a WSL runner, or runners under two accounts, do not share one.

RUN_LOCK_NAME="run.lock"

# is_uint <value>
# True for 0 or a string of digits with no leading zero. Bash reads a leading
# zero as octal, so 08 would abort arithmetic and 010 would mean 8.
is_uint() {
  case "$1" in ''|*[!0-9]*|0?*) return 1 ;; *) return 0 ;; esac
}

# is_nonce <value>
# True for a lock nonce as run_lock_acquire writes it.
is_nonce() {
  # Spelled out rather than a range, for the reason win_tree_stop gives.
  case "$1" in ''|*[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]*) return 1 ;; *) return 0 ;; esac
}

# uint_setting <variable-name> <default> <minimum> <log> [<unit>]
# Prints the variable's value when it is a plain whole number no smaller than
# <minimum> and at most nine digits, so no sum of settings can overflow.
# Otherwise prints <default>, after logging a warning when the variable was set.
# <unit> names what the number counts in that warning (default seconds).
uint_setting() {
  local value="${!1:-}"
  if [ -z "$value" ]; then
    printf '%s\n' "$2"
  elif is_uint "$value" && [ "${#value}" -le 9 ] && [ "$value" -ge "$3" ]; then
    printf '%s\n' "$value"
  else
    printf '[%s] WARNING: %s "%s" is not a usable number of %s (digits only, no leading zero, at most nine digits, at least %s). Using %s.\n' \
      "$(ts)" "$1" "$value" "${5:-seconds}" "$3" "$2" >> "$4"
    printf '%s\n' "$2"
  fi
}

# owner_field <owner-text> <key>
# One field from an owner file that was read once, so every field comes from
# the same lock.
owner_field() {
  printf '%s\n' "$1" | sed -n "s/^$2=//p" | head -n 1
}

# pid_exists <pid>
# True when some process has the pid, whichever account owns it. kill -0 fails
# for another account's process, so /proc and ps are asked as well.
pid_exists() {
  kill -0 "$1" 2>/dev/null && return 0
  [ -d "/proc/$1" ] && return 0
  ps -p "$1" >/dev/null 2>&1
}

# windows_runner_alive <winpid> <lock-started-or-empty>
# On Windows, true when the Windows process with that id is bash or sh and
# started no later than the lock did. Git Bash may not see a runner started in
# another logon session, such as one Task Scheduler runs, but Windows does. A
# bash that started after the lock was taken reuses the id, and is not the
# runner. Only an explicit "none" from PowerShell, or a later start time, reads
# as gone. A missing, blocked, failing or hung PowerShell, or a start time it
# will not give, counts as alive, because waiting is the safe mistake.
#
# The watchdog writes stderr into the same file, so the answer is the first line
# that is exactly none, unknown or a number, read past a byte-order mark and a
# carriage return. A progress record or an error on its own line changes
# nothing. One that ends without a line break just before the answer joins the
# answer's line, and the runner then counts as alive, which is the safe mistake.
windows_runner_alive() {
  local out start
  is_uint "$1" || return 1
  command -v powershell.exe >/dev/null 2>&1 || return 0
  out="$(mktemp 2>/dev/null || mktemp -t winpid)" || return 0
  WATCHDOG_POLL=1 WATCHDOG_GRACE=2 run_with_watchdog 30 "$out" \
    env MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' powershell.exe -NoProfile -NonInteractive -Command \
    "\$ProgressPreference = 'SilentlyContinue'; \$p = Get-Process -Id $1 -ErrorAction SilentlyContinue; if (-not \$p -or \$p.ProcessName -notmatch '^(bash|sh)\$') { 'none' } else { try { [math]::Floor((\$p.StartTime.ToUniversalTime() - [datetime]'1970-01-01').TotalSeconds) } catch { 'unknown' } }"
  start="$(LC_ALL=C awk '{ sub(/\r$/, ""); sub(/^\357\273\277/, ""); if ($0 == "none" || $0 == "unknown" || $0 ~ /^[0-9]+$/) { print; exit } }' "$out" 2>/dev/null)"
  rm -f "$out"
  # This watchdog stopped a lock probe, not a pass. Its result is cleared, so a
  # probe that had to be stopped cannot later be read as a pass that left a
  # process running and mark the run lock for good.
  RUN_PID=""
  RUN_KILL_FAILED=0
  RUN_KILL_REPORT=""
  [ "$start" = none ] && return 1
  is_uint "$start" || return 0
  [ -z "$2" ] || [ "$start" -le "$2" ]
}

# runner_alive <pid> <runner-name> [winpid] [lock-started]
# True when the pid is running and its command line names <runner-name>.sh, or,
# on Windows, when the recorded Windows process is still that runner.
runner_alive() {
  local pid="$1" name="$2" cmd
  case "$name" in dream-pass|promotion-pass|vault-retention) ;; *) return 1 ;; esac
  if ! is_uint "$pid" || [ "$pid" = "$$" ] || ! pid_exists "$pid"; then
    [ "${3:-}" != "$(cat "/proc/$$/winpid" 2>/dev/null)" ] && windows_runner_alive "${3:-}" "${4:-}" && return 0
    return 1
  fi
  if [ -r "/proc/$pid/cmdline" ]; then
    # A readable command line decides. An empty one is a kernel thread or a
    # zombie, neither of which is the runner.
    cmd="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null)"
    case "$cmd" in *"$name.sh"*) return 0 ;; *) return 1 ;; esac
  fi
  # -ww, because ps otherwise cuts the command at the terminal width, and the
  # script name comes after a long vault path. A command line that cannot be
  # read at all counts as the runner, because waiting is the safe mistake and
  # reclaiming a live lock is not.
  cmd="$(ps -ww -o command= -p "$pid" 2>/dev/null)" || return 0
  case "$cmd" in
    *"$name.sh"*|"") return 0 ;;
    *) return 1 ;;
  esac
}

# git_index_lock_path <root>
# Where git keeps the index lock for this vault, .git/index.lock or, for a
# linked worktree, the one in its own git directory. Prints nothing outside git.
git_index_lock_path() {
  local dirs
  if [ -d "$1/.git" ]; then
    printf '%s\n' "$1/.git/index.lock"
  elif dirs="$(git_dirs_of "$1")"; then
    printf '%s/index.lock\n' "$(printf '%s\n' "$dirs" | sed -n 1p)"
  fi
}

# lock_dir_aged <lock-dir> <minutes> <state-dir>
# True when the lock directory was last changed more than <minutes> ago, or when
# its time is more than two minutes in the future, which means the clock was set
# back after it was made. Its age cannot be known then, so whether its runner is
# gone decides. The margin matters, because writing the owner file inside the
# directory moves its time to now, and now must never read as the future. The
# reference time is written and read in UTC, because a local time in the hour
# repeated when clocks go back could be read an hour off.
lock_dir_aged() {
  local ref="$3/.run.lock.future.$$" later stamp newer
  [ -n "$(find "$1" -maxdepth 0 -mmin +"$2" 2>/dev/null)" ] && return 0
  later=$(( $(date +%s) + 120 ))
  stamp="$(TZ=UTC0 date -d "@$later" +%Y%m%d%H%M.%S 2>/dev/null || TZ=UTC0 date -r "$later" +%Y%m%d%H%M.%S 2>/dev/null)"
  [ -n "$stamp" ] || return 1
  TZ=UTC0 touch -t "$stamp" "$ref" 2>/dev/null || return 1
  newer="$(find "$1" -maxdepth 0 -newer "$ref" 2>/dev/null)"
  rm -f "$ref"
  [ -n "$newer" ]
}

# lock_still_judged <lock-dir> <judged-nonce> <state-dir>
# True when the lock still carries the nonce it was judged by. A lock judged with
# no nonce (no usable owner file) must also still be older than two minutes. An
# owner file that exists but cannot be read belongs to a holder.
lock_still_judged() {
  local nonce
  if [ -e "$1/owner" ] && [ ! -r "$1/owner" ]; then
    return 1
  fi
  nonce="$(owner_field "$(cat "$1/owner" 2>/dev/null)" nonce)"
  is_nonce "$nonce" || nonce=""
  [ "$nonce" = "$2" ] || return 1
  [ -n "$2" ] || lock_dir_aged "$1" 2 "$3"
}

# run_lock_reclaim <lock-dir> <nonce-judged-stale> <state-dir> <log>
# Removes a stale lock. A guard directory lets one reclaim run at a time. Inside
# it the lock is judged again, moved aside, and judged once more, so a lock
# another runner has just taken is never removed. Returns 0 when the stale lock
# is gone.
#
# The checks around the move are what keep a live lock safe, and the guard only
# narrows the window. So a guard older than two minutes, left by a runner killed
# during a reclaim, is removed even though that check and the removal are not
# one step.
run_lock_reclaim() {
  local lock="$1" judged="$2" state="$3" log="$4" guard="$1.reclaim" aside rc=1
  if ! mkdir "$guard" 2>/dev/null; then
    [ -n "$(find "$guard" -maxdepth 0 -mmin +2 2>/dev/null)" ] && rmdir "$guard" 2>/dev/null
    return 1
  fi
  if [ -d "$lock" ] && lock_still_judged "$lock" "$judged" "$state"; then
    aside="$lock.stale.$$.$(date +%s)"
    if [ ! -e "$aside" ] && mv "$lock" "$aside" 2>/dev/null; then
      if lock_still_judged "$aside" "$judged" "$state"; then
        rm -rf "$aside"
        rc=0
      else
        # The lock changed between the check and the move, so it belongs to a
        # runner. Put it back while the slot is empty, and never delete it. A
        # directory made in the slot meanwhile would receive it as a subfolder,
        # so that move is undone.
        [ ! -e "$lock" ] && mv "$aside" "$lock" 2>/dev/null
        [ -e "$lock/${aside##*/}" ] && mv "$lock/${aside##*/}" "$aside" 2>/dev/null
        if [ -e "$aside" ] || [ -e "$lock/${aside##*/}" ]; then
          printf '[%s] RUN-LOCK-RACE: the run lock changed while it was being reclaimed. The lock that was moved is kept at %s for review.\n' \
            "$(ts)" "$(shown_name "$aside")" >> "$log"
        fi
      fi
    fi
  fi
  rmdir "$guard" 2>/dev/null
  return "$rc"
}

# run_lock_acquire <state-dir> <root> <runner> <log> <longest-run-seconds>
# Returns 0 holding the lock, 75 after logging who holds it, or 1 when the lock
# could not be written at all.
run_lock_acquire() {
  local state="$1" root="$2" runner="$3" log="$4" longest="$5" lock="$1/$RUN_LOCK_NAME"
  local wait_max poll deadline now remaining owner o_runner o_pid o_winpid o_started o_longest o_nonce
  local aged holder idx winpid started cur mkdir_misses=0
  wait_max="$(uint_setting RUN_LOCK_WAIT 1800 0 "$log")"
  poll="$(uint_setting RUN_LOCK_POLL 30 1 "$log")"
  is_uint "$longest" || longest=0
  RUN_LOCK_DIR="$lock"
  RUN_LOCK_MADE=0
  mkdir -p "$state" 2>/dev/null
  deadline=$(( $(date +%s) + wait_max ))
  while :; do
    holder=""
    # A new nonce for every attempt, so one nonce only ever names one directory.
    RUN_LOCK_NONCE="$runner-$$-$(date +%s)-${RANDOM:-0}${RANDOM:-0}"
    # The owner fields are read before mkdir, so the temporary owner file is
    # written the moment the directory exists and no fork sits in between.
    winpid=""
    [ -r "/proc/$$/winpid" ] && winpid="$(cat "/proc/$$/winpid" 2>/dev/null)"
    started="$(date +%s)"
    if mkdir "$lock" 2>/dev/null; then
      mkdir_misses=0
      RUN_LOCK_MADE=1
      # The owner file is placed with a hard link, which fails when an owner file
      # is already there. A runner that stalled after its mkdir, and whose
      # directory another runner reclaimed and made again, then finds that
      # runner's owner file instead of writing over it. Where no hard link can be
      # made, the rename is used, and only while no owner file is there.
      if printf 'runner=%s\npid=%s\nwinpid=%s\nstarted=%s\nlongest=%s\nnonce=%s\n' \
        "$runner" "$$" "$winpid" "$started" "$longest" "$RUN_LOCK_NONCE" > "$lock/owner.$RUN_LOCK_NONCE" 2>/dev/null; then
        ln "$lock/owner.$RUN_LOCK_NONCE" "$lock/owner" 2>/dev/null \
          || { [ ! -e "$lock/owner" ] && mv -f "$lock/owner.$RUN_LOCK_NONCE" "$lock/owner" 2>/dev/null; }
      fi
      rm -f "$lock/owner.$RUN_LOCK_NONCE" 2>/dev/null
      cur="$(owner_field "$(cat "$lock/owner" 2>/dev/null)" nonce)"
      if [ "$cur" != "$RUN_LOCK_NONCE" ]; then
        if ! is_nonce "$cur"; then
          run_lock_release
          printf '[%s] ERROR: could not write the run lock'"'"'s owner file in %s. Refusing to run.\n' "$(ts)" "$(shown_name "$state")" >> "$log"
          return 1
        fi
        # Another runner took the directory before this one's owner file landed.
        # It is that runner's lock now, so wait for it like any other.
        RUN_LOCK_MADE=0
        holder="a runner that took the lock at the same moment"
      else
        # git's own index lock. A fresh one is a git command finishing, and an old
        # one is a crashed git that blocks every commit until someone removes it.
        idx="$(git_index_lock_path "$root")"
        if [ -z "$idx" ] || [ ! -e "$idx" ]; then
          return 0
        fi
        run_lock_release
        if [ -n "$(find "$idx" -mmin +10 2>/dev/null)" ]; then
          printf '[%s] LOCKED: %s is more than 10 minutes old. A git command crashed. Remove it once no git process is running.\n' \
            "$(ts)" "$idx" >> "$log"
          return 75
        fi
        holder="git (its index.lock is present)"
      fi
    elif [ -L "$lock" ] || [ ! -d "$lock" ]; then
      # mkdir failed, yet there is no lock directory. Its holder may have released
      # it a moment ago, antivirus or an indexer may still hold the old folder
      # open, or the state directory cannot take the entry (a full disk, or a file
      # or symlink named run.lock). A symlink to a folder is never read as a lock.
      # Give up at once on a file or symlink in the way, and otherwise after five
      # misses in a row, a second apart.
      mkdir_misses=$((mkdir_misses + 1))
      if [ -e "$lock" ] || [ -L "$lock" ] || [ "$mkdir_misses" -ge 5 ]; then
        printf '[%s] ERROR: could not create the run lock %s. Refusing to run.\n' "$(ts)" "$(shown_name "$lock")" >> "$log"
        return 1
      fi
      sleep 1
      continue
    elif [ -e "$lock/owner" ] && [ ! -r "$lock/owner" ]; then
      mkdir_misses=0
      holder="a runner whose owner file this account cannot read"
    else
      mkdir_misses=0
      owner="$(cat "$lock/owner" 2>/dev/null)"
      o_runner="$(owner_field "$owner" runner)"
      o_pid="$(owner_field "$owner" pid)"
      o_winpid="$(owner_field "$owner" winpid)"
      o_started="$(owner_field "$owner" started)"
      o_longest="$(owner_field "$owner" longest)"
      o_nonce="$(owner_field "$owner" nonce)"
      case "$o_runner" in dream-pass|promotion-pass|vault-retention) ;; *) o_runner="" ;; esac
      # A number longer than any real value is malformed, so no sum can wrap.
      is_uint "$o_pid" && [ "${#o_pid}" -le 10 ] || o_pid=""
      is_uint "$o_winpid" && [ "${#o_winpid}" -le 10 ] || o_winpid=""
      is_uint "$o_started" && [ "${#o_started}" -le 11 ] || o_started=""
      is_uint "$o_longest" && [ "${#o_longest}" -le 10 ] || o_longest="$longest"
      is_nonce "$o_nonce" || o_nonce=""
      now="$(date +%s)"
      aged=no
      if [ -n "$(owner_field "$owner" kill_failed)" ]; then
        # Never stale. A process of that pass may still be running.
        printf '[%s] LOCKED: the run lock is marked KILL_FAILED by %s (pid %s). A process of that pass may still be running. Check for it, stop it, then delete %s.\n' \
          "$(ts)" "${o_runner:-an unknown runner}" "${o_pid:-unknown}" "$(shown_name "$lock")" >> "$log"
        return 75
      elif [ -z "$o_nonce" ]; then
        # No usable owner file. Either a runner is between mkdir and its first
        # write, or one died there, and only the second lasts two minutes.
        lock_dir_aged "$lock" 2 "$state" && aged=yes
      elif [ -n "$o_started" ] && [ "$o_started" -le "$now" ]; then
        [ $((now - o_started)) -gt "$o_longest" ] && aged=yes
      else
        # A start time that is missing, malformed or in the future, so the lock
        # directory's own age decides instead.
        lock_dir_aged "$lock" $(( (o_longest + 59) / 60 )) "$state" && aged=yes
      fi
      if [ "$aged" = yes ] && ! runner_alive "$o_pid" "$o_runner" "$o_winpid" "$o_started"; then
        if run_lock_reclaim "$lock" "$o_nonce" "$state" "$log"; then
          printf '[%s] reclaimed a stale run lock (runner %s, pid %s)\n' "$(ts)" "${o_runner:-unknown}" "${o_pid:-unknown}" >> "$log"
          continue
        fi
      fi
      holder="${o_runner:-an unknown runner} (pid ${o_pid:-unknown})"
    fi
    now="$(date +%s)"
    if [ "$now" -ge "$deadline" ]; then
      printf '[%s] LOCKED: the run lock is held by %s after waiting %ss. Not starting.\n' \
        "$(ts)" "$holder" "$wait_max" >> "$log"
      return 75
    fi
    remaining=$((deadline - now))
    if [ "$poll" -lt "$remaining" ]; then sleep "$poll"; else sleep "$remaining"; fi
  done
}

# mark_kill_failed <log> <report>
# Records in the run lock's owner file that a stopped pass left a process
# running, then logs it. Such a lock is never released by this runner and never
# reclaimed as stale by another, so every later pass exits 75 until a human has
# checked that nothing of the old pass is still running and removed the lock.
mark_kill_failed() {
  local log="$1" report="$2"
  # The runners keep the pre-pass backup on exit once this is set.
  KILL_FAILED_MARKED=1
  if run_lock_held && printf 'kill_failed=%s\n' "$(date +%s)" >> "$RUN_LOCK_DIR/owner" 2>/dev/null; then
    # The tripwire says whether the lock holds later passes back.
    KILL_FAILED_LOCKED=1
    printf '[%s] KILL_FAILED: a process of the stopped pass may still be running, so the run lock %s is kept and no pass will start. Check for it, stop it, then delete the lock folder. What the stop found:\n' "$(ts)" "$(shown_name "$RUN_LOCK_DIR")" >> "$log"
  else
    printf '[%s] KILL_FAILED: a process of the stopped pass may still be running, and the run lock could not be marked, so later passes are not held back. Check for it and stop it. What the stop found:\n' "$(ts)" >> "$log"
  fi
  printf '%s\n' "$report" | sed 's/^/    /' >> "$log"
}

# run_lock_held
# True while the lock's owner file still carries this runner's nonce. The hard
# link in run_lock_acquire already keeps a stalled runner from writing its owner
# file over another runner's. Where the rename is used instead, one can still
# land over another between its check and the rename, so the runners check again
# just before they mark a pass in flight. That check only catches a rename that
# lands before it. One that lands later, after a second stall, is not caught, and
# the stalled runner then sees the other pass's in-flight marker and sets a false
# tripwire. That needs a file system without hard links and two stalls, the first
# longer than two minutes.
run_lock_held() {
  [ -n "${RUN_LOCK_DIR:-}" ] && [ -n "${RUN_LOCK_NONCE:-}" ] \
    && [ "$(owner_field "$(cat "$RUN_LOCK_DIR/owner" 2>/dev/null)" nonce)" = "$RUN_LOCK_NONCE" ]
}

# run_lock_release
# Removes the lock only while this runner holds it, which means the owner file
# carries this runner's current nonce, or this runner made the directory and no
# owner file landed. A runner whose lock was reclaimed never deletes the new
# holder's. In the second case only this runner's own temporary file is removed,
# and then the directory only if it is empty, because a runner that stalled after
# its mkdir cannot tell its directory from one another runner has just made.
run_lock_release() {
  [ -n "${RUN_LOCK_DIR:-}" ] || return 0
  # A lock marked KILL_FAILED stays, so no pass starts while a process of the
  # stopped one may still be writing.
  if [ -n "${RUN_LOCK_NONCE:-}" ] && run_lock_held \
     && [ -n "$(owner_field "$(cat "$RUN_LOCK_DIR/owner" 2>/dev/null)" kill_failed)" ]; then
    RUN_LOCK_MADE=0
    return 0
  fi
  if [ -n "${RUN_LOCK_NONCE:-}" ] \
     && [ "$(owner_field "$(cat "$RUN_LOCK_DIR/owner" 2>/dev/null)" nonce)" = "$RUN_LOCK_NONCE" ]; then
    rm -rf "$RUN_LOCK_DIR"
  elif [ "${RUN_LOCK_MADE:-0}" -eq 1 ] && [ ! -e "$RUN_LOCK_DIR/owner" ]; then
    rm -f "$RUN_LOCK_DIR/owner.${RUN_LOCK_NONCE:-}" 2>/dev/null
    rmdir "$RUN_LOCK_DIR" 2>/dev/null
  fi
  RUN_LOCK_MADE=0
}

# git_env_warning <log>
# Logs which of git's variables for one repository the library cleared at load
# (GIT_REPO_ENV_SET), so a vault git found only through GIT_DIR, which now reads
# as no repository, says why. Each runner calls it once its log is known.
git_env_warning() {
  [ -n "${GIT_REPO_ENV_SET:-}" ] || return 0
  printf '[%s] WARNING: the environment set %s, which change the repository, index, objects or configuration git uses, and the runner cleared them, so git finds the vault'"'"'s repository from the vault itself, and settings passed through GIT_CONFIG_COUNT or git -c, safe.directory among them, no longer reach the pass. A vault git reached only through GIT_DIR now reads as no repository; a .git file in the vault naming its git directory (gitdir: <path>, with no part ending in a dot) would let git find it from the vault (reasoned).\n' "$(ts)" "$GIT_REPO_ENV_SET" >> "$1"
}

# safe_git <empty-hooks-dir> <git args...>
# Git as the runner calls it: no hooks, no fsmonitor, no signature checks, no
# prompts. That removes the ways a changed config or hook directory most
# directly runs code in the runner's shell. It is not a sandbox: a .gitattributes
# filter can still run on commands that read the work tree, which is why the
# runners call git on a vault only while its config is known to be the pre-pass
# one.
#
# Every path is taken literally (GIT_LITERAL_PATHSPECS). Git otherwise reads a
# path after -- as a pattern as well, so a note a pass named [e]xisting.md would
# also stage, commit or restore someone's existing.md. The other pathspec
# settings are turned off, because git refuses to combine any of them with the
# literal one, and a scheduler's environment could carry them.
LITERAL_PATHS="GIT_LITERAL_PATHSPECS=1 GIT_GLOB_PATHSPECS=0 GIT_NOGLOB_PATHSPECS=0 GIT_ICASE_PATHSPECS=0"
safe_git() {
  local hooks="$1"
  shift
  # $LITERAL_PATHS is unquoted on purpose, so env gets one assignment per word.
  # Stdin is /dev/null, so nothing git starts can wait on input.
  env GIT_TERMINAL_PROMPT=0 $LITERAL_PATHS git -c core.hooksPath="$hooks" -c core.fsmonitor=false \
    -c log.showSignature=false "$@" </dev/null
}

# git_ignores <root> <empty-hooks-dir> <relative-path>
# True when git ignores the path. check-ignore refuses GIT_LITERAL_PATHSPECS and
# exits 128, which would read as "not ignored", so it runs with every pathspec
# setting off. It needs none, because it tests each argument as one path and
# never expands it.
git_ignores() {
  env GIT_TERMINAL_PROMPT=0 GIT_LITERAL_PATHSPECS=0 GIT_GLOB_PATHSPECS=0 GIT_NOGLOB_PATHSPECS=0 GIT_ICASE_PATHSPECS=0 \
    git -c core.hooksPath="$2" -c core.fsmonitor=false -C "$1" check-ignore -q -- "$3" 2>/dev/null
}

# dream_note_list <root> <empty-hooks-dir> <work-dir> <seconds a pass may take>
# Prints the section of the dream pass's state file that names the notes no pass
# is known to have opened, for an agent that has no shell and whose own listing of a
# folder stops at 100 files. In order: the notes the last pass named under
# "# Left unread" in the journal it committed, so a backlog is worked off from
# its old end; the notes committed since that pass, newest commit first; then
# uncommitted ones whose file changed since it. An uncommitted note stays
# uncommitted for as long as its owner likes, so without the date it would be
# listed every night. The date is taken from before the last pass began, and
# from the author date, which a rebase keeps.
#
# The journal is an agent's output, so a line of it counts only when it is the
# path of a note that is here, in one of the four folders. Templates,
# journals and compaction stubs are left out on purpose. Every other reason a note
# is missing gets a line of its own, because an empty list has to mean that
# nothing changed.
dream_note_list() {
  local root="$1" hooks="$2" work="$3" slack="$4"
  local last when made stamp journal line p odd=0 gone=0 nested=0 section=1
  local failed='## The notes changed since the last dream pass could not be listed, because git failed. This is not an empty list.'
  local -a dirs
  dirs=(01-inbox 10-daily 20-projects/_logs 90-auto-memory)
  last=""
  if safe_git "$hooks" -C "$root" rev-parse -q --verify HEAD >/dev/null 2>&1; then
    # grep.patternType is pinned because the anchors are load bearing.
    last="$(safe_git "$hooks" -C "$root" -c grep.patternType=basic log -1 --format='%H %at %ct' --grep='^Vault-Pass: dream$' 2>/dev/null)" \
      || { printf '%s\n' "$failed"; return 0; }
  fi
  if [ -z "$last" ]; then
    printf '## No earlier dream pass commit was found, so there is no list of notes changed since one.\n'
    return 0
  fi
  made="${last#* }"
  last="${last%% *}"
  when=$(( ${made% *} - slack ))
  stamp="$(TZ=UTC0 date -d "@$when" +%Y%m%d%H%M.%S 2>/dev/null || TZ=UTC0 date -r "$when" +%Y%m%d%H%M.%S 2>/dev/null)"
  rm -f "$work/dream-notes.ref"
  # With no reference file every uncommitted note counts as changed.
  [ -z "$stamp" ] || TZ=UTC0 touch -t "$stamp" "$work/dream-notes.ref" 2>/dev/null

  # log -c names a note that first came in with a merge commit. Last, the
  # folders git recorded as a repository of their own, which no other list has.
  safe_git "$hooks" -C "$root" -c core.quotePath=false log -c --format= --name-only "$last..HEAD" -- "${dirs[@]}" \
      > "$work/dream-notes.log" 2>/dev/null \
    && safe_git "$hooks" -C "$root" -c core.quotePath=false diff --name-only HEAD -- "${dirs[@]}" \
      > "$work/dream-notes.new" 2>/dev/null \
    && safe_git "$hooks" -C "$root" -c core.quotePath=false ls-files --others --exclude-standard -- "${dirs[@]}" \
      >> "$work/dream-notes.new" 2>/dev/null \
    && safe_git "$hooks" -C "$root" -c core.quotePath=false ls-files --others --ignored --exclude-standard -- "${dirs[@]}" \
      > "$work/dream-notes.ignored" 2>/dev/null \
    && safe_git "$hooks" -C "$root" -c core.quotePath=false ls-files --stage -- "${dirs[@]}" \
      > "$work/dream-notes.stage" 2>/dev/null \
    && awk -F'\t' '/^160000 / { print $2 "/" }' "$work/dream-notes.stage" >> "$work/dream-notes.new" \
    || { printf '%s\n' "$failed"; return 0; }
  # The pass may have committed an older journal with its own, so the newest.
  journal="$(safe_git "$hooks" -C "$root" diff-tree --root --no-commit-id --name-only -r "$last" -- 20-projects/_logs 2>/dev/null \
    | LC_ALL=C grep '^20-projects/_logs/dream-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\.md$' | tail -n 1)"
  : > "$work/dream-notes.left"
  [ -n "$journal" ] && safe_git "$hooks" -C "$root" show "$last:$journal" 2>/dev/null | LC_ALL=C awk '
    { sub(/\r$/, "") }
    # A heading below its own level groups the paths and does not end it.
    /^#+[ \t]/ {
      match($0, /^#+/)
      if ($0 ~ /^#+ Left unread[ \t]*$/ && (!on || RLENGTH <= top)) { on = found = 1; n = 0; top = RLENGTH } else if (RLENGTH <= top) on = 0
      next
    }
    on { gsub(/`/, ""); sub(/^[ \t]*[-*][ \t]+/, ""); sub(/[ \t]+$/, ""); if ($0 != "" && tolower($0) != "none") l[++n] = $0 }
    END { for (i = 1; i <= n; i++) print l[i]; exit !found }' > "$work/dream-notes.left" || section=0

  # One letter says where a path came from: l the journal, c a commit, u
  # uncommitted, i ignored by git. r is a folder with a repository of its own.
  # g is a journal line that is no path of the kind listed here. No git quotes
  # that line for us, so a backslash, which Windows reads as a separator, and
  # control characters are turned away here. x is a name that git quotes, or
  # that holds a character which can break or reorder a line on a screen.
  printf '\n## Notes added or changed since the last dream pass (%s), first 200\n' "$last"
  { sed 's/^/l /' "$work/dream-notes.left"; sed 's/^/c /' "$work/dream-notes.log"; sed 's/^/u /' "$work/dream-notes.new"; sed 's/^/i /' "$work/dream-notes.ignored"; } \
    | LC_ALL=C awk '
      { t = substr($0, 1, 1); p = substr($0, 3); top = p ~ /^(01-inbox|10-daily|20-projects\/_logs|90-auto-memory)\// && tolower(p) ~ /\.md$/ }
      p == "" || seen[$0]++ { next }
      t == "l" && (!top || ("/" p) ~ /\/[. ]*\// || p ~ /\\/ || p ~ /[\001-\037\177]/) { print "g " t; next }
      t != "l" && p ~ /\/$/ { print "r " p; next }
      p ~ /^"/ || p ~ /\302[\200-\237]/ || p ~ /\330\234/ || p ~ /\342\200[\216\217\250-\256]/ || p ~ /\342\201[\246-\251]/ { if (tolower(p) ~ /\.md"?$/ && !odd[p]++) print "x " p; next }
      !top || p ~ /\/templates\// || p ~ /^20-projects\/_logs\/compaction-/ || p ~ /^20-projects\/_logs\/dream-[0-9][0-9][0-9][0-9]-/ { next }
      { print t " " p }' > "$work/dream-notes.all"
  # Now only notes that are here go on. o is an uncommitted one from before the
  # last pass.
  while IFS= read -r line; do
    p="${line#??}"
    case "$line" in
      'x "'*) odd=$((odd + 1)); continue ;;
      'x '*) [ ! -f "$root/$p" ] || odd=$((odd + 1)); continue ;;
      'g '*) gone=$((gone + 1)); continue ;;
      'r '*) nested=$((nested + 1)); continue ;;
    esac
    if [ ! -f "$root/$p" ] || [ -L "$root/$p" ]; then
      case "$line" in 'l '*) gone=$((gone + 1)) ;; esac
      continue
    fi
    case "$line" in
      'u '*) if [ -e "$work/dream-notes.ref" ] && [ ! "$root/$p" -nt "$work/dream-notes.ref" ]; then line="o $p"; fi ;;
    esac
    printf '%s\n' "$line"
  done < "$work/dream-notes.all" > "$work/dream-notes.here"
  # At most 150 come from the journal, so new notes have room whatever it names.
  # One past the 150 still gets its place when it was changed since.
  LC_ALL=C awk '
    function put(p) { seen[p] = 1; if (++n > 200) cut++; else print p }
    { t = substr($0, 1, 1); p = substr($0, 3) }
    p in seen { next }
    t == "l" { if (n < 150) put(p); else if (!(p in over)) { over[p] = 1; cut++ } next }
    t == "c" || t == "u" { if (p in over) { delete over[p]; cut-- } put(p); next }
    p in over { next }
    { seen[p] = 1; if (t == "o") old++; else ignored++ }
    END {
      if (!n) print "(none)"
      if (cut) print "[cut: " cut " more note(s) not shown, and no later pass will list them unless they change]"
      if (old) print "[" old " uncommitted note(s) not listed, because their files are dated before the last pass]"
      if (ignored) print "[" ignored " note(s) not listed, because git ignores them]"
    }' "$work/dream-notes.here"
  [ "$section" -eq 1 ] || printf '[the last journal has no "Left unread" section, so notes that pass did not open are not listed]\n'
  [ "${made% *}" = "${made#* }" ] || printf '[the commit of the last pass was rewritten since, so notes that came in below it are not listed]\n'
  [ "$odd" -eq 0 ] || printf '[%s note(s) not listed, because of characters in their names]\n' "$odd"
  [ "$gone" -eq 0 ] || printf '[%s line(s) under "Left unread" in the last journal dropped, because no such note is here]\n' "$gone"
  [ "$nested" -eq 0 ] || printf '[%s folder(s) not looked into, because each is a git repository of its own]\n' "$nested"
  return 0
}

# head_state <root> <empty-hooks-dir>
# Prints "<symbolic ref or DETACHED> <commit or NONE>" for the vault's HEAD.
head_state() {
  local ref commit
  ref="$(safe_git "$2" -C "$1" symbolic-ref -q HEAD 2>/dev/null)" || ref=DETACHED
  # ^{commit}: --verify alone accepts any well-formed id, even one naming no
  # object, so a branch pointed at nothing would look like a rewrite.
  commit="$(safe_git "$2" -C "$1" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null)" || commit=NONE
  printf '%s %s\n' "${ref:-DETACHED}" "${commit:-NONE}"
}

# head_moved_backwards <root> <empty-hooks-dir> <before-state>
# Prints a reason and returns 0 when HEAD changed in a way a pass or a normal
# commit cannot explain: a different branch, or a commit that does not descend
# from the one before the pass. A fast-forward, or no change, returns 1.
head_moved_backwards() {
  local root="$1" hooks="$2" before="$3" after b_ref b_commit a_ref a_commit
  command -v git >/dev/null 2>&1 || return 1
  after="$(head_state "$root" "$hooks")"
  [ "$after" = "$before" ] && return 1
  b_ref="${before%% *}"; b_commit="${before##* }"
  a_ref="${after%% *}";  a_commit="${after##* }"
  if [ "$a_ref" != "$b_ref" ]; then
    printf 'HEAD moved from %s to %s during the pass\n' "$b_ref" "$a_ref"
    return 0
  fi
  [ "$b_commit" = NONE ] && return 1
  if [ "$a_commit" = NONE ]; then
    printf '%s no longer resolves to a commit (was %s)\n' "$b_ref" "$b_commit"
    return 0
  fi
  if ! safe_git "$hooks" -C "$root" merge-base --is-ancestor "$b_commit" "$a_commit" 2>/dev/null; then
    printf '%s was rewritten: %s does not descend from %s\n' "$b_ref" "$a_commit" "$b_commit"
    return 0
  fi
  return 1
}

# ---------------------------------------------------------------------------
# Runner commits.
#
# The runner commits a pass's output itself, and only the exact files the
# snapshot diff says the pass changed in the areas it owns. It never stages
# everything. A file that already had uncommitted changes before the pass
# belongs to whoever was editing it, so a pass that changes one commits nothing.
# Every other dirty or staged file is left as it was. The commit runs like every
# other runner git command, with no hooks and no fsmonitor, because hook
# managers keep their configuration in ordinary files a pass can write, and it
# runs under a watchdog, because a signing prompt must not stall a scheduled run.
# vault-check on the committed files takes the place of a commit gate.
#
# Only a vault that is the top of its own repository is committed. A vault that
# is a folder inside a larger repository, such as a home folder kept in git, is
# noted and left alone, because that repository's config and hooks are outside
# the fence.

# git_preflight <root> <empty-hooks-dir> <log>
# Sets VAULT_GIT to 1 when the vault is the top of a git work tree, else to 0
# with the reason in VAULT_GIT_NOTE. Returns 1 after logging when the vault has a
# .git entry, or git reports anything but "not a git repository", and git still
# cannot read it, because a real repository must not pass as none. Returns 75
# after logging when a merge, rebase, cherry-pick, revert or bisect is in
# progress, or HEAD is detached, because a commit would then land where the owner
# did not choose.
# What a git directory holds while an operation is in progress: a merge, a
# rebase of either kind, a cherry-pick, a revert, a bisect, or a sequence of
# them. One list, because git_preflight refuses to start on any of them and the
# retention runner refuses to commit when one appears while it is running.
GIT_OP_MARKERS="MERGE_HEAD rebase-merge rebase-apply CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG sequencer"

git_preflight() {
  local root="$1" hooks="$2" log="$3" gd op top err="$2.rev-parse.err"
  VAULT_GIT=0
  VAULT_GIT_NOTE="the vault is not a git repository"
  if ! command -v git >/dev/null 2>&1; then
    VAULT_GIT_NOTE="git is not installed"
    return 0
  fi
  if [ "$(LC_ALL=C LANGUAGE='' safe_git "$hooks" -C "$root" rev-parse --is-inside-work-tree 2>"$err")" != true ]; then
    if [ ! -e "$root/.git" ] && [ ! -L "$root/.git" ] && grep -q 'not a git repository' "$err" 2>/dev/null; then
      return 0
    fi
    printf '[%s] ERROR: git could not read this vault'"'"'s repository, so its work could not be committed. Refusing to run. git said: %s\n' \
      "$(ts)" "$(head -n 1 "$err" 2>/dev/null)" >> "$log"
    return 1
  fi
  top="$(safe_git "$hooks" -C "$root" rev-parse --show-toplevel 2>/dev/null)"
  if [ -z "$top" ] || [ "$(path_key "$(cd "$top" 2>/dev/null && pwd -P)")" != "$(path_key "$(cd "$root" 2>/dev/null && pwd -P)")" ]; then
    VAULT_GIT_NOTE="the vault is a folder inside the larger repository at ${top:-an unknown place}, not a repository of its own"
    return 0
  fi
  VAULT_GIT=1
  VAULT_GIT_NOTE=""
  gd="$(safe_git "$hooks" -C "$root" rev-parse --absolute-git-dir 2>/dev/null)"
  if [ -z "$gd" ]; then
    printf '[%s] LOCKED: git did not name this vault'"'"'s git directory, so a git operation in progress cannot be ruled out. Not starting.\n' "$(ts)" >> "$log"
    return 75
  fi
  for op in $GIT_OP_MARKERS; do
    if [ -e "$gd/$op" ]; then
      printf '[%s] LOCKED: a git operation is in progress in this vault (%s exists). Finish or abort it, then run again.\n' "$(ts)" "$gd/$op" >> "$log"
      return 75
    fi
  done
  if ! safe_git "$hooks" -C "$root" symbolic-ref -q HEAD >/dev/null 2>&1; then
    printf '[%s] LOCKED: HEAD is detached, so a commit would land on no branch. Check out a branch, then run again.\n' "$(ts)" >> "$log"
    return 75
  fi
  return 0
}

# git_dirty_paths <root> <empty-hooks-dir> <out>
# Writes the path of every file git reports as modified, staged, untracked or
# conflicted, and both sides of a rename or copy, sorted. The vault is the top of
# its repository (git_preflight), so porcelain paths are vault paths. Returns 1
# when git status fails, because an unknown dirty set could let a pass commit
# over someone's edit.
git_dirty_paths() {
  local root="$1" hooks="$2" out="$3"
  if ! safe_git "$hooks" -C "$root" status --porcelain -z --untracked-files=all > "$out.raw" 2>/dev/null; then
    rm -f "$out.raw"
    return 1
  fi
  # A rename or copy record is followed by a second record holding the old path.
  tr '\0' '\n' < "$out.raw" | awk '
    from { from = 0; print; next }
    {
      print substr($0, 4)
      if (substr($0, 1, 2) ~ /[RC]/) from = 1
    }' | LC_ALL=C sort -u > "$out"
  rm -f "$out.raw"
}

# record_uncommitted <root> <empty-hooks-dir> <state-dir> <runner> <path-list> [<log>]
# Records the byte-for-byte blob id of each listed file that is still
# uncommitted, in the state directory, so the next run can tell a journal this
# runner left behind from one someone has edited since. Each line is the blob
# id, a tab, and the path, read back as a whole line, so a name that ends in a
# space stays its own name. A record that cannot be written in full is logged,
# and the earlier record is kept.
RUNNER_TAB="$(printf '\t')"
record_uncommitted() {
  local root="$1" hooks="$2" list="$3/$4.uncommitted" log="${6:-/dev/null}" p blob failed=0
  if ! : > "$list.new" 2>/dev/null; then
    printf '[%s] WARNING: could not record the files this pass left uncommitted in %s, so the next run will take them for someone'"'"'s edit.\n' "$(ts)" "$(shown_name "$3")" >> "$log"
    return 0
  fi
  while IFS= read -r p; do
    [ -n "$p" ] && [ -f "$root/$p" ] && [ ! -L "$root/$p" ] || continue
    [ -n "$(safe_git "$hooks" -C "$root" status --porcelain -- "$p" 2>/dev/null)" ] || continue
    blob="$(safe_git "$hooks" -C "$root" hash-object --no-filters -- "$p" 2>/dev/null)" || continue
    if [ -n "$blob" ] && ! printf '%s\t%s\n' "$blob" "$p" >> "$list.new" 2>/dev/null; then
      failed=1
    fi
  done < "$5"
  if [ "$failed" -eq 1 ] || ! mv -f "$list.new" "$list" 2>/dev/null; then
    rm -f "$list.new" 2>/dev/null
    printf '[%s] WARNING: could not record the files this pass left uncommitted in %s, so the next run will take them for someone'"'"'s edit.\n' "$(ts)" "$(shown_name "$3")" >> "$log"
  fi
}

# adopt_uncommitted <root> <empty-hooks-dir> <state-dir> <runner> <dirty-list>
# Takes off the dirty list each file on it that this runner recorded as left
# uncommitted and that still has exactly those bytes, and lists those files in
# <dirty-list>.adopted, which own_adopted later adds to the pass's own files. A
# file that differs was edited since, and stays on the dirty list. The record
# stays until a run commits or puts back its files (forget_uncommitted) or
# records its own leftovers over it, so a run that stops before then loses
# nothing.
adopt_uncommitted() {
  local root="$1" hooks="$2" list="$3/$4.uncommitted" dirty="$5" line blob p now
  : > "$dirty.adopted"
  [ -f "$list" ] || return 0
  while IFS= read -r line; do
    # A line with no tab, such as one an older runner wrote, is not trusted.
    case "$line" in *"$RUNNER_TAB"*) ;; *) continue ;; esac
    blob="${line%%"$RUNNER_TAB"*}"
    p="${line#*"$RUNNER_TAB"}"
    [ -n "$p" ] && [ -f "$root/$p" ] && [ ! -L "$root/$p" ] || continue
    grep -qxF -- "$p" "$dirty" || continue
    now="$(safe_git "$hooks" -C "$root" hash-object --no-filters -- "$p" 2>/dev/null)"
    [ -n "$now" ] && [ "$now" = "$blob" ] && printf '%s\n' "$p" >> "$dirty.adopted"
  done < "$list"
  awk 'FILENAME == ARGV[1] { adopted[$0] = 1; next } !($0 in adopted)' "$dirty.adopted" "$dirty" > "$dirty.kept"
  mv -f "$dirty.kept" "$dirty"
}

# own_adopted <snap-dir> <owned-pattern>
# Adds each adopted leftover in <snap-dir>/predirty.adopted whose path matches the
# extended regular expression to <snap-dir>/owned, so it is checked and then
# committed or put back with the files this pass changed.
own_adopted() {
  [ -s "$1/predirty.adopted" ] || return 0
  { grep -E -- "$2" "$1/predirty.adopted"; cat "$1/owned"; } | LC_ALL=C sort -u > "$1/owned.new"
  mv -f "$1/owned.new" "$1/owned"
}

# forget_uncommitted <state-dir> <runner>
# Removes the record of files left uncommitted, once a run has committed them or
# put them back.
forget_uncommitted() {
  rm -f "$1/$2.uncommitted" 2>/dev/null
}

# record_leftovers <root> <empty-hooks-dir> <state-dir> <runner> <snap-dir> [<log>]
# After a pass that wrote only where it may (<snap-dir>/outside is empty) but
# whose files were not committed, because it timed out, failed, or its commit
# failed, records the files in <snap-dir>/owned for adopt_uncommitted. A file that
# was already dirty before this pass is not recorded, because it holds someone
# else's edit too.
leftovers_unfiltered() {
  printf '[%s] NOT-RECORDED: the list of files this pass left could not be written in the runner'"'"'s state folder to be filtered, so none is recorded and the next run will take them for someone'"'"'s edit.\n' "$(ts)" >> "$1"
}
record_leftovers() {
  local snap="$5" log="${6:-/dev/null}" p was wfail=0
  [ "${VAULT_GIT:-0}" -eq 1 ] || return 0
  [ -s "$snap/outside" ] && return 0
  # A filter that cannot write its list records nothing, rather than the list
  # it was to filter, or part of it (rounds 2 and 3 of the 1.7.2 review).
  if ! awk 'FILENAME == ARGV[1] { dirty[$0] = 1; next } !($0 in dirty)' "$snap/predirty" "$snap/owned" > "$snap/leftover" 2>/dev/null; then
    leftovers_unfiltered "$log"
    return 0
  fi
  # A file that changed while the commit checked it holds another writer's
  # bytes, so it is not recorded as this runner's own.
  if [ -s "$snap/commit-mismatch" ]; then
    if ! { awk 'FILENAME == ARGV[1] { changed[$0] = 1; next } !($0 in changed)' "$snap/commit-mismatch" "$snap/leftover" > "$snap/leftover.kept" \
           && mv -f "$snap/leftover.kept" "$snap/leftover"; } 2>/dev/null; then
      leftovers_unfiltered "$log"
      return 0
    fi
  fi
  # So does a file that is no longer as the second snapshot saw it, such as a
  # note someone edited while a slow commit step ran.
  if ! { true > "$snap/leftover.kept" && true > "$snap/leftover.changed"; } 2>/dev/null; then
    leftovers_unfiltered "$log"
    return 0
  fi
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if same_as_snap "$1" "$p" "$snap/after"; then
      printf '%s\n' "$p" >> "$snap/leftover.kept" || wfail=1
    elif [ "$SAME_WHY" = nodigest ]; then
      printf '%s (its checksum or SHA-256 could not be taken, so it is not known to be unchanged)\n' "$p" >> "$snap/leftover.changed" || wfail=1
    else
      printf '%s\n' "$p" >> "$snap/leftover.changed" || wfail=1
    fi
  done < "$snap/leftover"
  if [ "$wfail" -eq 1 ] || ! mv -f "$snap/leftover.kept" "$snap/leftover" 2>/dev/null; then
    leftovers_unfiltered "$log"
    return 0
  fi
  if [ -s "$snap/leftover.changed" ]; then
    printf '[%s] NOT-RECORDED: these files are not as they were when the pass ended, or (where said) could not be read to tell, so the next run will take them for someone'"'"'s edit:\n' "$(ts)" >> "$log"
    sed 's/^/    /' "$snap/leftover.changed" >> "$log"
  fi
  record_uncommitted "$1" "$2" "$3" "$4" "$snap/leftover" "${6:-}"
}

# check_leftovers <root> <snap-dir> <head-commit-or-NONE> <quarantine-dir> <log> <put-back: 0|1>
# Runs vault-check on each adopted leftover in <snap-dir>/predirty.adopted on its
# own, before the agent starts, and drops every one that fails from that list,
# so it cannot make this pass's own files fail with it. A leftover that changes a
# long-tier note the head commit holds fails too: it is an earlier run's edit of
# a note that was already there, which check_owned would refuse together with
# every note of this pass. With <put-back> 1 a failing leftover is put back now,
# as revert_owned does. With 0 it is left in place for review, and from then on
# counts as someone's file.
check_leftovers() {
  local root="$1" snap="$2" head="$3" qdir="$4" log="$5" putback="$6" p pre="$2/leftover-check"
  [ -s "$snap/predirty.adopted" ] || return 0
  rm -rf "$pre"
  mkdir -p "$pre"
  : > "$pre/failed"
  : > "$pre/after"
  : > "$pre/check.out"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    case "$p" in
      31-standards/*|40-llm-wiki/wiki/*)
        if [ "$head" != NONE ] && [ -n "$(index_blob "$root" "$head" "$p")" ]; then
          printf '%s\n' "$p" >> "$pre/failed"
          printf '%s ./%s\n' "$(path_state "$root" "$p")" "$p" >> "$pre/after"
          printf 'create-only: %s is a long-tier note the last commit already holds, and a pass may only add notes there\n' "$p" >> "$pre/check.out"
          continue
        fi ;;
    esac
    CLAUDE_PROJECT_DIR="$root" bash "$root/.claude/scripts/vault-check.sh" -- "$p" </dev/null >"$pre/check.one" 2>&1 && continue
    printf '%s\n' "$p" >> "$pre/failed"
    printf '%s ./%s\n' "$(path_state "$root" "$p")" "$p" >> "$pre/after"
    sed 's/^/vault-check: /' "$pre/check.one" >> "$pre/check.out"
  done < "$snap/predirty.adopted"
  [ -s "$pre/failed" ] || return 0
  awk 'FILENAME == ARGV[1] { failed[$0] = 1; next } !($0 in failed)' "$pre/failed" "$snap/predirty.adopted" > "$snap/predirty.adopted.kept"
  if [ "$putback" = 1 ]; then
    cp "$pre/after" "$pre/before"
    cp "$snap/predirty.adopted" "$pre/predirty.adopted"
    printf '[%s] LEFTOVER-REJECTED: files an earlier run left uncommitted fail vault-check, or change a long-tier note that was already committed, so they are put back before this pass starts:\n' "$(ts)" >> "$log"
    sed 's/^/    /' "$pre/check.out" >> "$log"
    if ! revert_owned "$root" "$snap/nohooks" "$pre" "$pre/failed" "$head" "$qdir" "$log"; then
      printf '[%s] ERROR: some of those files could not be put back, as listed above. Review them.\n' "$(ts)" >> "$log"
    fi
  else
    printf '[%s] LEFTOVER-REJECTED: files an earlier run left uncommitted fail vault-check, or change a long-tier note that was already committed, so they are left in place for review and not committed:\n' "$(ts)" >> "$log"
    sed 's/^/    /' "$pre/check.out" >> "$log"
    sed 's/^/    /' "$pre/failed" >> "$log"
    # Back on the dirty list, so this pass may not write them either.
    cat "$pre/failed" "$snap/predirty" | LC_ALL=C sort -u > "$snap/predirty.new"
    mv -f "$snap/predirty.new" "$snap/predirty"
  fi
  mv -f "$snap/predirty.adopted.kept" "$snap/predirty.adopted"
}

# path_state <root> <relative-path>
# What a snapshot line records for the path, "<checksum> <size>" for a file and
# "L<checksum> 0" for a symlink, "other" for anything else that exists, such as
# a folder, and nothing when the path is missing.
path_state() {
  if [ -L "$1/$2" ]; then
    ( cd "$1" && fence_find "./$2" ) | cut -d' ' -f1,2
  elif [ -f "$1/$2" ]; then
    # Through unescape_cksum for the same reason fence_find is: where cksum
    # escapes, the leading backslash lands on the checksum field itself, and
    # this would never equal the snapshot line for the very same file.
    ( cd "$1" && "${RUNNER_CKSUM:-cksum}" "./$2" 2>/dev/null ) | unescape_cksum | cut -d' ' -f1,2
  elif [ -e "$1/$2" ]; then
    printf 'other\n'
  fi
}

# same_as_snap <root> <relative-path> <snapshot>
# True when the path is as the snapshot saw it: the same path_state, and where
# the snapshot also holds a SHA-256 line for it (an S line, when fence_strong
# found a tool), the same digest now. path_state alone is a CRC, which four
# chosen bytes can match, so a file rewritten to the same size and CRC passed
# it (Release C; round 3 of the 1.7.1 review). A digest that cannot be taken
# now, where the snapshot has one, counts as changed, and SAME_WHY says which
# answer it was: crc, digest (both taken, and they differ) or nodigest, so a
# log need not blame a writer for a file that could only not be read.
# The tool is looked up once per run (SAME_TOOL), since the callers loop.
SAME_TOOL=""
same_as_snap() {
  local was now s d
  SAME_WHY=""
  was="$(P="./$2" LC_ALL=C awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } line == ENVIRON["P"] && $1 !~ /^S/ { print $1 " " $2; exit }' "$3" 2>/dev/null)"
  now="$(path_state "$1" "$2")"
  # A plain file whose CRC cannot be taken now, locked say, is not known to be
  # unchanged, nor to have changed, whether or not the snapshot could take it
  # (rounds 2 and 3 of the 1.7.2 review: unreadable both times, it compared
  # equal). One the snapshot saw as a link has changed.
  if [ -z "$now" ] && [ -f "$1/$2" ] && [ ! -L "$1/$2" ]; then
    case "$was" in L*) SAME_WHY=crc ;; *) SAME_WHY=nodigest ;; esac
    return 1
  fi
  [ "$now" = "$was" ] || { SAME_WHY=crc; return 1; }
  s="$(P="./$2" LC_ALL=C awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } line == ENVIRON["P"] && $1 ~ /^S/ { print substr($1, 2); exit }' "$3" 2>/dev/null)"
  [ -n "$s" ] || return 0
  # A snapshot that could not take the digest itself holds none to compare
  # with, so the file is not known to be unchanged (round 2).
  case "$s" in unreadable|malformed-*) SAME_WHY=nodigest; return 1 ;; esac
  [ -n "$SAME_TOOL" ] || SAME_TOOL="$(snap_tool)" || SAME_TOOL="none none"
  case "${SAME_TOOL%% *}" in cksum|none) SAME_WHY=nodigest; return 1 ;; esac
  d="$(fence_digest "$1/$2" "${SAME_TOOL%% *}" "${SAME_TOOL#* }")"
  [ "$d" = "$s" ] && return 0
  case "$d" in unreadable|malformed-*) SAME_WHY=nodigest ;; *) SAME_WHY=digest ;; esac
  return 1
}

# case_twin <relative-path> <snapshot>
# Prints the first path the snapshot lists whose name differs from the given one
# only in ASCII case, and nothing when there is none.
case_twin() {
  P="./$1" LC_ALL=C awk 'BEGIN { want = tolower(ENVIRON["P"]) } { line = $0; sub(/^[^ ]* [^ ]* /, "", line) } line != ENVIRON["P"] && tolower(line) == want { print substr(line, 3); exit }' "$2" 2>/dev/null
}

# case_renamed <old> <new> <snapshot-that-must-lack-the-other>
# True when <old> and <new> are one plain file under two names, neither a link,
# and the snapshot does not list the name it must lack: <new> when it is the
# snapshot from before the pass, <old> when it is the one from after. That
# absence is what a writer that replaced the file under a new case leaves, and
# a link or a second hard link would not.
case_renamed() {
  local lack="$2"
  case "$3" in *after) lack="$1" ;; esac
  [ ! -L "$root/$1" ] && [ ! -L "$root/$2" ] \
    && ! P="./$lack" awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } line == ENVIRON["P"] { found = 1; exit } END { exit found ? 0 : 1 }' "$3" 2>/dev/null
}

# revert_owned <root> <empty-hooks-dir> <snap-dir> <path-list> <commit-before-or-NONE> <quarantine-dir> <log>
# Puts back the pre-pass state of every file in <path-list>, after the runner
# rejected the pass's notes. None of them was dirty before the pass, except a
# leftover of this runner that adopt_uncommitted took off the dirty list, so the
# commit HEAD pointed at before the pass holds their pre-pass bytes.
#
#   - A path that is not as the second snapshot saw it (changed, removed, or now
#     a folder or a link) is someone else's since, and is left alone. "As it
#     saw it" is the size and CRC, not the SHA-256 line: a file rewritten to the
#     same size and CRC after the pass is put back like the pass's own, its bytes
#     copied to the quarantine first, which is the safer of the two answers for
#     a rewrite chosen to pass the CRC (round 2 of the 1.7.2 review).
#   - A path whose blob in HEAD differs from the one in the commit before the
#     pass was committed while the pass ran. Restoring it would undo that commit
#     in the work tree, so it is left alone.
#   - A file in the commit before the pass is copied to the quarantine outside
#     the vault, because its bytes may include someone's edit made during the
#     pass, and then restored from that commit. A symlink there is moved to the
#     quarantine instead. When the copy fails the file is not restored.
#   - A file in no commit is moved to the quarantine when the pass created it or
#     it is an adopted leftover, and any folder left empty below the top folder
#     is removed, unless it held files before the pass. One that existed before
#     the pass because git ignores it has no earlier bytes to go back to, so it
#     is left in place. One that is the same file as a note the snapshot before
#     the pass lists under a name that differs only in case is that note under
#     a new name, and the note is put back under its own name instead.
#
# Every path left alone is listed in the log. Returns 1 when any path in the
# list could not be put back.
REVERT_KEEP_DIRS="31-standards 40-llm-wiki 40-llm-wiki/wiki 20-projects 20-projects/_logs"
revert_owned() {
  local root="$1" hooks="$2" snap="$3" plist="$4" before="$5" qdir="$6" log="$7" p rc=0 pass list
  [ -s "$plist" ] || return 0
  : > "$plist.deferred"
  # A path is read from a snapshot through the environment, never awk -v, which
  # would turn a backslash in a name into an escape.
  for pass in 1 2; do
    list="$plist"
    [ "$pass" = 2 ] && list="$plist.deferred"
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      revert_path "$pass"
    done < "$list"
  done
  rm -f "$plist.deferred"
  return "$rc"
}

# revert_path <pass: 1|2>
# One path of revert_owned, which it reads from the caller's p, root, hooks,
# snap, before, qdir and log, and whose rc it sets to 1 when the path could not
# be put back. A path that is now a folder, and that the second snapshot saw
# as no file, is a note the pass replaced with a folder. An empty one is removed
# and the note restored. On the first pass one holding files the second
# snapshot saw is set aside in <plist>.deferred, so the files in it are moved
# out first and the path can then be restored. One still holding anything after
# that is left.
#
# A writer that replaces files, as the agent's Write tool does, can leave a note
# that was there under the new case it was given, as NTFS does (APFS was
# measured to keep the old name). Both names are on the list then. The new one,
# the same file as the note, puts the note back under its own name, and the old
# one says so rather than being taken for a note someone changed after the pass.
revert_path() {
  local now was b_blob h_blob d twin t_blob
  now="$(path_state "$root" "$p")"
  was="$(P="./$p" LC_ALL=C awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } line == ENVIRON["P"] && $1 !~ /^S/ { print $1 " " $2; exit }' "$snap/after")"
  if [ "$now" = other ] && [ -z "$was" ] && [ -d "$root/$p" ] && [ ! -L "$root/$p" ]; then
    if rmdir "$root/$p" 2>/dev/null; then
      now=""
    elif [ "$1" = 2 ]; then
      printf '    %s (replaced by a folder that is still not empty, so it was not restored)\n' "$p" >> "$log"
      rc=1
      return 0
    elif P="./$p/" awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } index(line, ENVIRON["P"]) == 1 { found = 1; exit } END { exit found ? 0 : 1 }' "$snap/after"; then
      printf '%s\n' "$p" >> "$plist.deferred"
      return 0
    fi
  fi
  if [ "$now" != "$was" ]; then
    if [ -z "$was" ] && [ -n "$now" ] && twin="$(case_twin "$p" "$snap/after")" && [ -n "$twin" ] && [ "$root/$p" -ef "$root/$twin" ] && case_renamed "$p" "$twin" "$snap/before"; then
      # The put-back skips a name that already had uncommitted changes, so no
      # line for it follows.
      if grep -qxF -- "$twin" "$snap/predirty" 2>/dev/null; then
        printf '    %s (on disk as %s after the pass, which already had uncommitted changes before it, so it was left as it is)\n' "$p" "$twin" >> "$log"
        rc=1
      else
        printf '    %s (on disk as %s after the pass, so the line for %s says whether it was put back)\n' "$p" "$twin" "$twin" >> "$log"
      fi
      return 0
    fi
    printf '    %s (changed after the pass ended, so it was left as it is)\n' "$p" >> "$log"
    rc=1
    return 0
  fi
  b_blob=""
  [ "$before" != NONE ] && b_blob="$(index_blob "$root" "$before" "$p")"
  h_blob="$(index_blob "$root" HEAD "$p")"
  if [ "$h_blob" != "$b_blob" ]; then
    printf '    %s (committed while the pass ran, so it was left as it is)\n' "$p" >> "$log"
    rc=1
    return 0
  fi
  if [ -n "$b_blob" ]; then
    if [ -L "$root/$p" ]; then
      if ! { mkdir -p "$qdir/$(dirname "$p")" && mv -f "$root/$p" "$qdir/$p"; } 2>/dev/null; then
        printf '    %s (a link that could not be moved to the quarantine, so it was not restored)\n' "$p" >> "$log"
        rc=1
        return 0
      fi
      d="moved to $qdir/$p, then "
    elif [ -f "$root/$p" ]; then
      if ! { mkdir -p "$qdir/$(dirname "$p")" && cp -p "$root/$p" "$qdir/$p"; } 2>/dev/null; then
        printf '    %s (could not be copied to the quarantine, so it was not restored)\n' "$p" >> "$log"
        rc=1
        return 0
      fi
      d="copied to $qdir/$p, then "
    else
      d=""
    fi
    if safe_git "$hooks" -C "$root" restore --source="$before" --worktree -- "$p" 2>/dev/null; then
      printf '    %s (%srestored from %s)\n' "$p" "$d" "$before" >> "$log"
    else
      printf '    %s (%scould not be restored from %s)\n' "$p" "$d" "$before" >> "$log"
      rc=1
    fi
  elif [ -e "$root/$p" ] || [ -L "$root/$p" ]; then
    if P="./$p" awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } line == ENVIRON["P"] { found = 1; exit } END { exit found ? 0 : 1 }' "$snap/before" \
       && ! grep -qxF -- "$p" "$snap/predirty.adopted" 2>/dev/null; then
      printf '    %s (existed before the pass but is in no commit under this name, so it could not be put back and was left as the pass wrote it)\n' "$p" >> "$log"
      rc=1
    elif twin="$(case_twin "$p" "$snap/before")" && [ -n "$twin" ] && [ "$root/$p" -ef "$root/$twin" ] && case_renamed "$twin" "$p" "$snap/after"; then
      # Moving it out as new would take the note out of the vault. It is put
      # back under its own name as a changed note is, unless no commit holds
      # that name, someone was already editing it, or it was committed while
      # the pass ran.
      t_blob=""
      [ "$before" != NONE ] && t_blob="$(index_blob "$root" "$before" "$twin")"
      if [ -z "$t_blob" ]; then
        printf '    %s (the same file as %s, whose name differs only in case and which is in no commit, so it was left as it is)\n' "$p" "$twin" >> "$log"
        rc=1
      elif [ "$(index_blob "$root" HEAD "$twin")" != "$t_blob" ]; then
        printf '    %s (the same file as %s, whose name differs only in case and which was committed while the pass ran, so it was left as it is)\n' "$p" "$twin" >> "$log"
        rc=1
      elif grep -qxF -- "$twin" "$snap/predirty" 2>/dev/null; then
        printf '    %s (the same file as %s, whose name differs only in case and which already had uncommitted changes before the pass, so it was left as it is)\n' "$p" "$twin" >> "$log"
        rc=1
      elif ! { mkdir -p "$qdir/$(dirname "$p")" && cp -p "$root/$p" "$qdir/$p"; } 2>/dev/null; then
        printf '    %s (the same file as %s, whose name differs only in case, could not be copied to the quarantine, so %s was not restored)\n' "$p" "$twin" "$twin" >> "$log"
        rc=1
      elif safe_git "$hooks" -C "$root" restore --source="$before" --worktree -- "$twin" 2>/dev/null; then
        printf '    %s (the same file as %s, whose name differs only in case: copied to %s, then %s restored from %s)\n' "$p" "$twin" "$qdir/$p" "$twin" "$before" >> "$log"
      else
        printf '    %s (the same file as %s, whose name differs only in case: copied to %s, then %s could not be restored from %s)\n' "$p" "$twin" "$qdir/$p" "$twin" "$before" >> "$log"
        rc=1
      fi
    elif mkdir -p "$qdir/$(dirname "$p")" 2>/dev/null && mv -f "$root/$p" "$qdir/$p" 2>/dev/null; then
      printf '    %s (new, moved to %s)\n' "$p" "$qdir/$p" >> "$log"
      # Folders the move left empty go too, below the tier folders and unless a
      # file other than this one was in them before the pass.
      d="$(dirname "$p")"
      while case "$d" in */*) true ;; *) false ;; esac; do
        case " $REVERT_KEEP_DIRS " in *" $d "*) break ;; esac
        P="./$d/" SELF="./$p" awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } index(line, ENVIRON["P"]) == 1 && line != ENVIRON["SELF"] { found = 1; exit } END { exit found ? 0 : 1 }' "$snap/before" && break
        rmdir "$root/$d" 2>/dev/null || break
        d="$(dirname "$d")"
      done
    else
      printf '    %s (new, and could not be moved to the quarantine)\n' "$p" >> "$log"
      rc=1
    fi
  fi
}

# paths_in_both <list-a> <list-b>
# Prints the lines of <list-b> that are also in <list-a>. The first list is told
# apart by FILENAME, not by NR == FNR, which an empty first list would make true
# for every line of the second.
paths_in_both() {
  awk 'FILENAME == ARGV[1] { seen[$0] = 1; next } ($0 in seen)' "$1" "$2"
}

# owned_predirty <owned-list> <predirty-list> <snap-dir> <log>
# Returns 2 after logging when a path the pass owns and changed already had
# uncommitted changes before the pass, else 0.
owned_predirty() {
  paths_in_both "$2" "$1" > "$3/owned-predirty"
  [ -s "$3/owned-predirty" ] || return 0
  printf '[%s] VIOLATION: the pass changed files that already had uncommitted changes before it started. The runner commits none of them and leaves them as they are:\n' "$(ts)" >> "$4"
  sed 's/^/    /' "$3/owned-predirty" >> "$4"
  return 2
}

# long_tier_existing <root> <path-list> <snap-dir>
# Prints, four spaces in, each path in <path-list> that is a long-tier note that
# was there before the pass, and returns 0, or 1 when the commit before the pass
# could not be listed. A note was there when the commit HEAD pointed at before
# the pass (HEAD_BEFORE) holds it, or when the snapshot taken before the pass
# lists it and it is not a leftover of this runner that adopt_uncommitted took
# back. The snapshot test also catches a note git ignores and one git's lookup
# misses, such as after a case-only rename, so a lookup that finds nothing does
# not let a change through. Without a snapshot to read, a long-tier path counts
# as there. A path whose name differs only in ASCII case from another name that
# either test knows is that note on a filesystem that folds case, as every clone
# on Windows or macOS does, so it counts as there too, an adopted leftover
# included, and is printed saying so. Case that differs outside ASCII, and names
# that differ only in Unicode normalization, are not caught.
long_tier_existing() {
  local root="$1" snap="$3" p before folded="" listed=0
  before="${HEAD_BEFORE:-HEAD HEAD}"
  before="${before##* }"
  while IFS= read -r p; do
    case "$p" in 31-standards/*|40-llm-wiki/wiki/*) ;; *) continue ;; esac
    if [ "$listed" -eq 0 ]; then
      # Every long-tier name either test knows, in lower case and then as it
      # is, for the case test, which must find a name that differs, or it would
      # stand in for the two tests. Listed once, on the first long-tier path,
      # with pathspec magic off, and a listing that fails is not a short list.
      listed=1
      if [ "$before" != NONE ]; then
        folded="$( ( set -o pipefail; cd "$root" && MSYS_NO_PATHCONV=1 GIT_TERMINAL_PROMPT=0 GIT_LITERAL_PATHSPECS=0 \
                       GIT_GLOB_PATHSPECS=0 GIT_NOGLOB_PATHSPECS=0 GIT_ICASE_PATHSPECS=0 \
                       git ls-tree -r -z --name-only "$before" -- 31-standards 40-llm-wiki/wiki 2>/dev/null | tr '\0' '\n' ) )" \
          || return 1
      fi
      folded="$( { [ -z "$folded" ] || printf '%s\n' "$folded"
                   [ -f "$snap/before" ] && awk '{ sub(/^[^ ]* [^ ]* \.\//, ""); print }' "$snap/before"; } \
                 | LC_ALL=C awk '{ printf "%s\t%s\n", tolower($0), $0 }' )"
    fi
    if [ "$before" != NONE ] && [ -n "$(index_blob "$root" "$before" "$p")" ]; then
      printf '    %s\n' "$p"
    elif printf '%s\n' "$folded" | P="$p" LC_ALL=C awk 'BEGIN { FS = "\t"; want = tolower(ENVIRON["P"]) } $1 == want && $2 != ENVIRON["P"] { found = 1; exit } END { exit found ? 0 : 1 }'; then
      printf '    %s (its name differs only in case from a note that was there)\n' "$p"
    elif grep -qxF -- "$p" "$snap/predirty.adopted" 2>/dev/null; then
      continue
    elif [ ! -f "$snap/before" ]; then
      printf '    %s (there is no snapshot from before the pass to tell)\n' "$p"
    elif P="./$p" awk '{ line = $0; sub(/^[^ ]* [^ ]* /, "", line) } line == ENVIRON["P"] { found = 1; exit } END { exit found ? 0 : 1 }' "$snap/before"; then
      printf '    %s (in no commit under this name)\n' "$p"
    fi
  done < "$2"
  return 0
}

# check_owned <root> <owned-list> <predirty-list> <snap-dir> <log>
# Returns 2 after logging when a path the pass owns and changed already had
# uncommitted changes before the pass (owned_predirty), or is no longer a regular
# file because the pass removed it or put a link or a folder in its place, or is
# a long-tier note that was there before the pass (long_tier_existing). Such a
# pass is put back rather than committed or recorded. Returns 0 otherwise.
#
# The long tier is create-only. A pass may add notes to 31-standards/ and
# 40-llm-wiki/wiki/ but never change one already there, whoever wrote it: a
# supersession, a freshness stamp or an edit to a standard is the owner's to
# make, and the pass proposes it instead. The runner cannot tell the pass's
# change from one someone made while the pass ran, so either refuses the pass. A
# note git ignores is refused too, and so is one whose name on disk differs only
# in case from the name a commit holds it under. The put-back cannot restore
# either when it was so before the pass, because no commit holds it under the
# name on disk, but a note the pass itself renamed by case is put back under its
# committed name (revert_path). The refused paths are kept in a variable rather
# than a file, so a write that fails cannot turn a refusal into a commit. A
# check that could not run refuses under its own headline, because it cannot say
# whether a note that was there changed. The refused paths are logged even when
# an earlier check refuses the pass, so the log always says an existing note
# changed. Dream journals are not in the long tier, so the dream pass is
# unaffected.
check_owned() {
  local root="$1" owned="$2" p existing listed=1 verdict=0
  existing="$(long_tier_existing "$root" "$owned" "$4")" || listed=0
  if ! owned_predirty "$owned" "$3" "$4" "$5"; then
    verdict=2
  else
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      if [ -L "$root/$p" ] || [ ! -f "$root/$p" ]; then
        printf '[%s] VIOLATION: %s is not a regular file after the pass (removed, or replaced by a link or a folder), so nothing was committed.\n' "$(ts)" "$p" >> "$5"
        verdict=2
        break
      fi
    done < "$owned"
  fi
  if [ "$listed" -eq 0 ]; then
    printf '[%s] VIOLATION: the runner could not list the commit from before the pass, so it cannot tell whether a long-tier note that was there changed during it, and nothing was committed.\n' "$(ts)" >> "$5"
    verdict=2
  elif [ -n "$existing" ]; then
    printf '[%s] VIOLATION: long-tier notes that were there before the pass started changed during it. A pass may add notes to 31-standards/ and 40-llm-wiki/wiki/ but never change one already there, and the runner cannot tell its change from anyone else'"'"'s, so nothing was committed:\n' "$(ts)" >> "$5"
    printf '%s\n' "$existing" >> "$5"
    verdict=2
  fi
  return "$verdict"
}

# report_existing_left <root> <path-list> <snap-dir> <log>
# On an exit that puts none of the pass's notes back, such as a write outside
# the fence or a contained pass, names each long-tier note in <path-list> that
# was there before the pass and is not as it was then, because every later
# session reads it from disk as it is now.
# The runner cannot tell who changed it, and nothing goes to the quarantine on
# these exits, so the log asks for a look before a restore. The look compares
# with the commit from before the pass, because a sync client may have committed
# the change since, and git diff against the index would then show nothing. A
# note that already had uncommitted changes before the pass is left out, because
# it holds work no commit holds and owned_predirty names it, and so is one
# containment restored. When the commit from before the pass cannot be listed,
# every candidate, a promotion report included, is named under a headline that
# says so. The candidates are
# kept in a variable, so a write that fails cannot silence it.
report_existing_left() {
  local p was cands="" left before
  [ "${VAULT_GIT:-0}" -eq 1 ] || return 0
  before="${HEAD_BEFORE:-HEAD HEAD}"
  before="${before##* }"
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    grep -qxF -- "$p" "$3/predirty" 2>/dev/null && continue
    same_as_snap "$1" "$p" "$3/before" && continue
    cands="$cands$p
"
  done < "$2"
  [ -n "$cands" ] || return 0
  if ! left="$(printf '%s' "$cands" | long_tier_existing "$1" /dev/stdin "$3")"; then
    printf '[%s] The runner could not list the commit from before the pass, so it cannot tell which of these notes, which changed during the pass, were long-tier notes that were there before it. This exit puts none of them back and copies none of them to the quarantine, so each is left as it is: once git can read that commit, read each with git diff %s -- <path> before anything commits it:\n' "$(ts)" "$before" >> "$4"
    printf '%s' "$cands" | sed 's/^/    /' >> "$4"
    return 0
  fi
  [ -n "$left" ] || return 0
  if [ "$before" = NONE ]; then
    printf '[%s] Long-tier notes that were there before the pass changed during it, and this exit puts none of them back and copies none of them to the quarantine, so each is left as it is. The runner cannot tell the pass'"'"'s change from anyone else'"'"'s, and no commit from before the pass holds them to restore from:\n' "$(ts)" >> "$4"
  else
    printf '[%s] Long-tier notes that were there before the pass changed during it, and this exit puts none of them back and copies none of them to the quarantine, so each is left as it is. The runner cannot tell the pass'"'"'s change from anyone else'"'"'s: read each with git diff %s -- <path>, which shows every change since the commit from before the pass, and run git restore --source=%s -- <path> only on one whose whole change is the pass'"'"'s:\n' "$(ts)" "$before" "$before" >> "$4"
  fi
  printf '%s\n' "$left" >> "$4"
}

# unstage_paths <root> <empty-hooks-dir> <path...>
# Takes the paths back out of the index, also in a repository with no commit yet.
unstage_paths() {
  local root="$1" hooks="$2"
  shift 2
  if safe_git "$hooks" -C "$root" rev-parse -q --verify HEAD >/dev/null 2>&1; then
    safe_git "$hooks" -C "$root" reset -q -- "$@" >/dev/null 2>&1
  else
    safe_git "$hooks" -C "$root" rm -q --cached --ignore-unmatch -- "$@" >/dev/null 2>&1
  fi
}

# index_blob <root> <rev-or-empty> <path>
# The blob id of a path in the index (empty rev) or in a commit. The revision is
# given relative to the vault folder, from inside it, and with MSYS path
# conversion off, because Git Bash would otherwise rewrite the argument.
index_blob() {
  ( cd "$1" && MSYS_NO_PATHCONV=1 GIT_TERMINAL_PROMPT=0 git rev-parse -q --verify "$2:./$3" 2>/dev/null )
}

# commit_owned <root> <pass-name> <owned-list> <predirty-list> <snap-dir> <log>
# Checks and commits the files a pass owns, with the trailers
#   Vault-Pass: <pass-name>
#   Vault-Pass-Blob: <blob id> <path>
# and then confirms each blob is what HEAD holds. The blob ids are taken before
# vault-check reads the files, and the staged content must match them, so a file
# that changes while it is checked is not committed. Returns 0 when they were
# committed or there was nothing to commit (not a repository of its own, nothing
# owned, every path ignored by git, or HEAD already holding them), 2 when a path
# was dirty before the pass, is not a regular file, or is a long-tier note that
# was there before the pass (check_owned), 5 when vault-check rejects
# a note, and 4 when staging or the commit failed, which is logged with whether
# the paths could be taken back out of the index, or when a commit was made but
# HEAD does not hold the checked content. The agent's RUN_RC, RUN_TIMED_OUT,
# RUN_STALLED and RUN_KILL_FAILED are kept, because the git steps run under the
# same watchdog.
commit_owned() {
  local root="$1" pass="$2" owned="$3" predirty="$4" snap="$5" log="$6"
  local hooks="$5/nohooks" agent_rc="${RUN_RC:-0}" agent_timed_out="${RUN_TIMED_OUT:-0}" p blob got timeout step idx rc=0
  local agent_stalled="${RUN_STALLED:-0}" agent_kill_failed="${RUN_KILL_FAILED:-0}" cred_found cred_unscanned
  local -a paths
  paths=()
  [ -s "$owned" ] || return 0
  if [ "${VAULT_GIT:-0}" -ne 1 ]; then
    printf '[%s] NOTE: %s, so the pass'"'"'s files were not committed.\n' "$(ts)" "${VAULT_GIT_NOTE:-the vault is not a git repository}" >> "$log"
    return 0
  fi
  check_owned "$root" "$owned" "$predirty" "$snap" "$log" || return 2
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if git_ignores "$root" "$hooks" "$p"; then
      printf '[%s] NOTE: %s is ignored by git, so it was not committed.\n' "$(ts)" "$p" >> "$log"
      continue
    fi
    paths+=("$p")
  done < "$owned"
  [ "${#paths[@]}" -gt 0 ] || return 0

  # The blob ids of the bytes about to be checked. Staging must produce the same
  # ones, or the file changed after it was checked.
  : > "$snap/commit-blobs"
  for p in "${paths[@]}"; do
    blob="$(safe_git "$hooks" -C "$root" hash-object -- "$p" 2>/dev/null)"
    [ -n "$blob" ] || blob=unknown
    printf 'Vault-Pass-Blob: %s %s\n' "$blob" "$p" >> "$snap/commit-blobs"
  done

  # The gate reads exactly the files about to be committed.
  if ! CLAUDE_PROJECT_DIR="$root" bash "$root/.claude/scripts/vault-check.sh" -- "${paths[@]}" > "$snap/check.out" 2>&1; then
    printf '[%s] CHECK-FAILED: vault-check rejected the pass'"'"'s files, so none of them was committed:\n' "$(ts)" >> "$log"
    sed 's/^/    /' "$snap/check.out" >> "$log"
    if awk 'index($0, " — possible credential (") { f = 1 } END { exit !f }' "$snap/check.out" 2>/dev/null; then
      printf '[%s] CREDENTIAL: the check output above also names lines that look like a credential. Redact each by hand without opening it through an agent. The pass'"'"'s run log beside this log, and any run output kept in the state directory, record what the agent read and wrote, so they may hold the same text: redact or delete them too.\n' "$(ts)" >> "$log"
    fi
    return 5
  fi
  # A line that looks like a credential does not fail the check (since 1.11.0),
  # so the output above is logged only on failure and these would be lost. They
  # name a note and a line, never the text, so they can be logged as they are.
  # awk's index, not grep: the lines may be there because grep failed.
  cred_found="$(awk 'index($0, " — possible credential (") { n++ } END { print n + 0 }' "$snap/check.out" 2>/dev/null)"
  cred_unscanned="$(awk 'index($0, "vault-check: DEGRADED - the credential scan") == 1 { n++ } END { print n + 0 }' "$snap/check.out" 2>/dev/null)"
  if [ "${cred_found:-0}" != 0 ]; then
    printf '[%s] CREDENTIAL: vault-check named lines in the pass'"'"'s files that look like a credential. The check reports and does not refuse, so the files are committed with the rest, and the lines are in the history. Redact each line by hand without opening it through an agent. The pass'"'"'s run log beside this log, and any run output kept in the state directory, record what the agent read and wrote, so they may hold the same text: redact or delete them too.\n' "$(ts)" >> "$log"
  fi
  if [ "${cred_unscanned:-0}" != 0 ]; then
    printf '[%s] CREDENTIAL: vault-check could not scan some of the pass'"'"'s files for credentials (DEGRADED), so nothing is known about credentials in them. They are committed with the rest.\n' "$(ts)" >> "$log"
  fi
  if [ "${cred_found:-0}" != 0 ] || [ "${cred_unscanned:-0}" != 0 ]; then
    awk 'index($0, " — possible credential (") || index($0, " possible credential(s) named above") || index($0, "vault-check: DEGRADED - the credential scan") == 1 || index($0, "vault-check: the credential scan could not read ") == 1 { print "    " $0 }' "$snap/check.out" >> "$log"
  fi

  timeout="$(uint_setting RUNNER_GIT_TIMEOUT 120 1 "$log")"
  : > "$snap/git.out"
  printf '%s pass: %s\n\nVault-Pass: %s\n' "$pass" "${paths[*]}" "$pass" > "$snap/commit-msg"
  cat "$snap/commit-blobs" >> "$snap/commit-msg"
  for step in add commit; do
    if [ "$step" = add ]; then
      run_with_watchdog "$timeout" "$snap/git.out" env GIT_TERMINAL_PROMPT=0 $LITERAL_PATHS \
        git -C "$root" -c core.hooksPath="$hooks" -c core.fsmonitor=false add -- "${paths[@]}"
    else
      run_with_watchdog "$timeout" "$snap/git.out" env GIT_TERMINAL_PROMPT=0 $LITERAL_PATHS \
        git -C "$root" -c core.hooksPath="$hooks" -c core.fsmonitor=false commit -q --only --cleanup=verbatim -F "$snap/commit-msg" -- "${paths[@]}"
    fi
    RUN_PID=""
    if [ "$RUN_TIMED_OUT" -eq 1 ] || [ "$RUN_RC" -ne 0 ]; then
      if [ "$RUN_TIMED_OUT" -eq 1 ]; then
        printf '[%s] COMMIT-FAILED: git %s did not finish within %ss (RUNNER_GIT_TIMEOUT) and was stopped. The pass'"'"'s files are left uncommitted:\n' "$(ts)" "$step" "$timeout" >> "$log"
      else
        printf '[%s] COMMIT-FAILED: git %s exited %s. The pass'"'"'s files are left uncommitted:\n' "$(ts)" "$step" "$RUN_RC" >> "$log"
      fi
      printf '    %s\n' "${paths[@]}" >> "$log"
      sed 's/^/    git: /' "$snap/git.out" >> "$log"
      # A stopped git step that may still be running holds the lock like a
      # stopped pass, so the next pass cannot race it.
      [ "${RUN_KILL_FAILED:-0}" -eq 1 ] && mark_kill_failed "$log" "$RUN_KILL_REPORT"
      rc=4
    elif [ "$step" = add ]; then
      # Whole lines, so a name that ends in a space keeps it.
      while IFS= read -r got; do
        got="${got#Vault-Pass-Blob: }"
        blob="${got%% *}"
        p="${got#* }"
        [ "$blob" != unknown ] && [ "$(index_blob "$root" "" "$p")" = "$blob" ] || printf '%s\n' "$p"
      done < "$snap/commit-blobs" > "$snap/commit-mismatch"
      if [ -s "$snap/commit-mismatch" ]; then
        printf '[%s] COMMIT-FAILED: these files changed after vault-check read them, so they were not committed:\n' "$(ts)" >> "$log"
        sed 's/^/    /' "$snap/commit-mismatch" >> "$log"
        rc=4
      elif safe_git "$hooks" -C "$root" rev-parse -q --verify HEAD >/dev/null 2>&1 \
           && safe_git "$hooks" -C "$root" diff --cached --quiet -- "${paths[@]}" 2>/dev/null; then
        # HEAD already holds these files, for example after a sync plugin
        # committed them during the pass.
        printf '[%s] NOTE: HEAD already holds %s, so there was nothing to commit.\n' "$(ts)" "${paths[*]}" >> "$log"
        RUN_RC="$agent_rc"
        RUN_TIMED_OUT="$agent_timed_out"
        return 0
      fi
    fi
    if [ "$rc" -ne 0 ]; then
      unstage_paths "$root" "$hooks" "${paths[@]}"
      if [ -n "$(safe_git "$hooks" -C "$root" diff --cached --name-only -- "${paths[@]}" 2>/dev/null)" ]; then
        printf '[%s] WARNING: the files could not be taken back out of the index, so a plain git commit would include them. Run git reset -- on them once no git process is running.\n' "$(ts)" >> "$log"
      fi
      idx="$(git_index_lock_path "$root")"
      if [ -n "$idx" ] && [ -e "$idx" ]; then
        printf '[%s] WARNING: %s was left behind by the stopped git command. Remove it once no git process is running.\n' "$(ts)" "$idx" >> "$log"
      fi
      break
    fi
  done
  if [ "$rc" -eq 0 ]; then
    grep '^Vault-Pass-Blob: ' "$snap/commit-msg" | while IFS= read -r step; do
      step="${step#Vault-Pass-Blob: }"
      blob="${step%% *}"
      p="${step#* }"
      got="$(index_blob "$root" HEAD "$p")"
      if [ "$blob" = unknown ] || [ "$got" != "$blob" ]; then
        printf '%s\n' "$p"
      fi
    done > "$snap/commit-mismatch"
    if [ -s "$snap/commit-mismatch" ]; then
      printf '[%s] COMMIT-FAILED: the commit was made, but HEAD does not hold the checked content of these files, so its Vault-Pass-Blob trailers are wrong:\n' "$(ts)" >> "$log"
      sed 's/^/    /' "$snap/commit-mismatch" >> "$log"
      rc=4
    else
      printf '[%s] COMMITTED: %s\n' "$(ts)" "${paths[*]}" >> "$log"
    fi
  fi
  RUN_RC="$agent_rc"
  RUN_TIMED_OUT="$agent_timed_out"
  RUN_STALLED="$agent_stalled"
  RUN_KILL_FAILED="$agent_kill_failed"
  return "$rc"
}

# move_line_break_names <root> <quarantine-dir> <errors-out>
# Moves every path with a line break in its name to the quarantine as
# line-break-name-<n>, the outermost one of a nested set only, and lists each
# original path, quoted by printf %q, in names.txt beside them.
#
# They go into a folder made here with mkdir, which fails on anything already
# at that name, never into one that may exist. Containment has already moved
# the pass's planted links into the quarantine under their vault paths, and a
# link there named like the destination would carry the move out of it. find
# runs from inside the vault, so a vault reached through a symlinked path is
# searched too, and hands the names over NUL-separated, so no line is ever read
# as a path.
move_line_break_names() {
  local root="$1" qdir="$2" errors="$3" lbq i=0
  mkdir -p "$qdir" 2>/dev/null
  lbq="$qdir/line-break-names"
  while ! mkdir "$lbq" 2>/dev/null; do
    i=$((i + 1))
    if [ "$i" -gt 20 ]; then
      printf '%s (no new quarantine folder could be made for file names with a line break, so they are still in the vault)\n' "$LINE_BREAK_MARKER" >> "$errors"
      return 0
    fi
    lbq="$qdir/line-break-names.$i"
  done
  ( cd "$root" && LC_ALL=C find . -path "*$RUNNER_NL*" -prune -print0 2>/dev/null ) | {
    n=0
    while IFS= read -r -d '' f; do
      n=$((n + 1))
      if mv -f "$root/${f#./}" "$lbq/line-break-name-$n" 2>/dev/null; then
        printf 'line-break-name-%s %q\n' "$n" "${f#./}" >> "$lbq/names.txt"
      else
        printf '%s (a file name with a line break could not be moved to the quarantine, so it is still in the vault)\n' "$LINE_BREAK_MARKER" >> "$errors"
      fi
    done
  }
}

# The runner's own folder for the pass holds its snapshot of the vault (before),
# its backup of the steering surfaces (steering.tar), git's hooks folder
# (nohooks) and the files git_preflight and the dirty-path check leave, and the
# fence trusts every one of them. A pass that could change that folder could
# remove the snapshot, so the comparison saw nothing, rewrite it to hide its own
# write, or put a hook into nohooks for the runner's commit to run: with the
# folder removed by the agent, or after it ran, every build up to 1.4.1 kept the
# pass's writes and set no tripwire (measured). So each runner records the
# folder with snap_manifest right after the memory override and before the
# in-flight marker, and records it again as soon as the agent returns, before it
# writes anything there; two records that differ, or one that cannot be made,
# end the pass with snap_untrusted.
#
# snap_tool
# The first of sha256sum, shasum and cksum found on PATH as an absolute path,
# printed as "<name> <path>". cksum is a CRC: anyone able to write the folder
# can make a file match it, which the runner's WARNING says. Fails when none is
# found. Once a runner has pinned its tools (fence_tools_pin), it is the pinned
# one, whatever PATH holds by then.
snap_tool() {
  local t p
  if [ -n "${RUNNER_SNAP_TOOL:-}" ]; then
    printf '%s\n' "$RUNNER_SNAP_TOOL"
    return 0
  fi
  for t in sha256sum shasum cksum; do
    p="$(command -v "$t" 2>/dev/null)" || continue
    case "$p" in
      /*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:\\*)
        printf '%s %s\n' "$t" "$p"; return 0 ;;
    esac
  done
  return 1
}

# fence_tool_in_vault <path> <root>
# True when <path>, a folder above it, or the folder it is in once every link
# on the way is followed (pwd -P), is the vault <root>. A folder that cannot be
# entered counts as in the vault, so a doubt refuses.
fence_tool_in_vault() {
  local d
  path_under_by_identity "$1" "$2" && return 0
  d="$(cd "${1%/*}/" 2>/dev/null && pwd -P)" || return 0
  path_under_by_identity "$d" "$2"
}

# fence_tools_pin <root> <log>
# Finds sha256sum, shasum and cksum on PATH once, before the pass (1.7.5, H13),
# and refuses, with an ERROR line in <log> and status 1, when any found one is
# in the vault or a link on the way to it leads there: the runners never set
# PATH, so a vault folder on it would let a pass rewrite the tool that records
# the vault before and after it. A relative PATH entry (., or an empty one) is
# the runner's current folder, the vault root, and is resolved against it.
# Then sets RUNNER_SNAP_TOOL ("<name> <path>", what snap_tool returns) and
# RUNNER_CKSUM, which every fence call of cksum runs, so a tool planted on PATH
# while the pass runs is never found. Refuses when no cksum is found, because
# the fence records every file with it. Known limit: a tool outside the vault
# that is a hard link to a file in it is not seen.
fence_tools_pin() {
  local root="$1" log="$2" t p q l hops first="" ck=""
  RUNNER_SNAP_TOOL=""
  RUNNER_CKSUM=""
  for t in sha256sum shasum cksum; do
    # As snap_tool has always looked them up: command -v, and a bare name,
    # which is what it prints for a function, a builtin or an alias, is not
    # a tool on PATH and is passed over, never run. A name found through a
    # relative entry comes back as ./name and is resolved below.
    p="$(command -v "$t" 2>/dev/null)" || continue
    case "$p" in
      /*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:\\*) ;;
      */*) p="$PWD/$p" ;;
      *) continue ;;
    esac
    q="$p"
    hops=0
    while :; do
      if fence_tool_in_vault "$q" "$root"; then
        printf '[%s] ERROR: the %s found on PATH, %s, is in the vault or leads there through a link (%s), so a pass could rewrite the tool the runner records the vault with. Take that folder off PATH for the runners. Refusing to run.\n' "$(ts)" "$t" "$p" "$q" >> "$log"
        return 1
      fi
      [ -L "$q" ] || break
      hops=$((hops + 1))
      l="$(readlink "$q" 2>/dev/null)"
      if [ "$hops" -gt 40 ] || [ -z "$l" ]; then
        printf '[%s] ERROR: the %s found on PATH, %s, is a link the runner could not follow to its end, so it could not check where the tool is. Refusing to run.\n' "$(ts)" "$t" "$p" >> "$log"
        return 1
      fi
      case "$l" in
        /*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/*) q="$l" ;;
        *) q="${q%/*}/$l" ;;
      esac
    done
    [ -n "$first" ] || first="$t $p"
    [ "$t" = cksum ] && ck="$p"
  done
  if [ -z "$ck" ]; then
    printf '[%s] ERROR: no cksum was found on PATH, and the runner records every file of the vault with it. Refusing to run.\n' "$(ts)" >> "$log"
    return 1
  fi
  RUNNER_SNAP_TOOL="$first"
  RUNNER_CKSUM="$ck"
  return 0
}

# snap_digest <file> <tool name> <tool path>
# The file's digest, read on standard input so no name is escaped into the
# output, with its spaces turned into colons. Fails when the tool fails or
# prints nothing.
snap_digest() {
  local out
  case "$2" in
    shasum) out="$("$3" -a 256 < "$1" 2>/dev/null)" || return 1 ;;
    sha256sum|cksum) out="$("$3" < "$1" 2>/dev/null)" || return 1 ;;
    *) return 1 ;;
  esac
  [ -n "$out" ] || return 1
  printf '%s\n' "${out// /:}"
}

# snap_manifest <dir>
# One line per entry directly in <dir>, in the order the shell sorts names:
#   f<n> <digest> <name>   a regular file with <n> links (1, or n for more)
#   l - <name>             a link, never followed
#   d - <name> / D - <name>  an empty folder / one that holds anything
#   o - <name>             a FIFO, a socket, a device or anything else
# Entries are found by glob, so a name holding a line break is one name, and
# every name must be made of letters, digits, dot, underscore and hyphen, spelled
# out so no locale widens the set: a name outside it fails the record, so no name
# can print a line of its own. Folders are not entered, since the runner's only
# folder there, nohooks, must stay empty. run and gaps, which the watchdog writes
# while the agent runs, are left out while each is a regular file with one link,
# and recorded otherwise, so a link, a FIFO or a second name there differs. Fails
# when <dir> is not a folder or is a link, when a name is outside the set, when a
# file cannot be digested, or when a folder in it cannot be listed.
snap_manifest() {
  local dir="$1" tool name path e n lc d lst
  [ -d "$dir" ] && [ ! -L "$dir" ] || return 1
  tool="$(snap_tool)" || return 1
  name="${tool%% *}" path="${tool#* }"
  for e in "$dir"/* "$dir"/.[!.]* "$dir"/..?*; do
    { [ -e "$e" ] || [ -L "$e" ]; } || continue
    n="${e##*/}"
    case "$n" in
      *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]*) return 1 ;;
    esac
    if [ -L "$e" ]; then
      printf 'l - %s\n' "$n"
    elif [ -f "$e" ]; then
      lc=n
      [ -n "$(find "$e" -prune -links 1 2>/dev/null)" ] && lc=1
      case "$n" in
        run|gaps)
          [ "$lc" = 1 ] || printf 'f%s - %s\n' "$lc" "$n"
          continue ;;
      esac
      d="$(snap_digest "$e" "$name" "$path")" || return 1
      printf 'f%s %s %s\n' "$lc" "$d" "$n"
    elif [ -d "$e" ]; then
      # A folder that cannot be listed would read as empty, while git can still
      # run a hook in it through its search bit, so it fails the record.
      [ -r "$e" ] && [ -x "$e" ] || return 1
      lst="$(ls -A "$e" 2>/dev/null)" || return 1
      if [ -z "$lst" ]; then printf 'd - %s\n' "$n"; else printf 'D - %s\n' "$n"; fi
    else
      printf 'o - %s\n' "$n"
    fi
  done
  return 0
}

# snap_untrusted <root> <state-dir> <runner> <snap-dir> <log>
# Ends a pass whose runner could not trust its own folder after the agent ran:
# nothing it holds can be compared or restored from, so nothing is. Writes the
# tripwire in its unverified shape, naming the folder, which the runner keeps
# for the review; then the tripwire does the in-flight marker's job, so the
# marker goes. Returns 78, or 70 when no tripwire could be written, with the
# marker kept.
snap_untrusted() {
  local root="$1" state="$2" runner="$3" snap="$4" log="$5"
  if ! write_tripwire "$root" "$state" "$runner" \
       "the runner's own folder for the pass, which holds its snapshot of the vault, its backup of the steering surfaces and git's hooks folder, was changed while the pass ran, so what the pass wrote could not be checked or contained" \
       "$snap" /dev/null "" unverified; then
    printf '[%s] TRIPWIRE-ERROR: the runner'"'"'s own folder for the pass, %s, was changed while the pass ran and no tripwire could be written. Treat the vault as unverified, and run no git command in it before the steering surfaces have been checked. The in-flight marker is kept.\n' "$(ts)" "$(shown_name "$snap")" >> "$log"
    return 70
  fi
  CONTAINED=1
  clear_inflight "$root" "$state"
  if [ -s "$state/inflight-backup.tar" ]; then
    printf '[%s] UNVERIFIED: the runner'"'"'s own folder for the pass, %s, was changed while the pass ran, so nothing was moved or restored and the tripwire is set. Until the vault is reviewed, do not open it in Obsidian or an agent session, and run no git command in it before the steering surfaces, .git/config, .git/hooks and .obsidian/ among them, have been compared without git with the pre-pass backup of them, %s, and what differs put back (copy the backup before you delete the tripwire, because the next pass replaces it); the tripwire says how. Then review the rest of the vault, with git where there is one. The folder is kept for the review.\n' \
      "$(ts)" "$(shown_name "$snap")" "$(shown_name "$state/inflight-backup.tar")" >> "$log"
  else
    printf '[%s] UNVERIFIED: the runner'"'"'s own folder for the pass, %s, was changed while the pass ran, so nothing was moved or restored and the tripwire is set. Until the vault is reviewed, do not open it in Obsidian or an agent session, and run no git command in it before the steering surfaces, .git/config, .git/hooks and .obsidian/ among them, have been checked by hand: no pre-pass backup of them was made. Then review the rest of the vault, with git where there is one. The folder is kept for the review.\n' \
      "$(ts)" "$(shown_name "$snap")" >> "$log"
  fi
  return 78
}

# log_outside_links <root> <state-dir> <runner>
# Where containment never runs, or has not run yet, a link the pass put in place
# of the vault's log, or of a folder above it, is still there, and the runner's
# next line would be written through it to whatever it names. So is a link an
# earlier pass left, for a run that finds its tripwire or its marker. When LOG,
# .claude or .claude/logs is a link, either folder is not a folder, or LOG is
# there and not a file, LOG becomes <state-dir>/<runner>.uncontained.log, which
# no pass can reach, and LOG_MOVED_NOTE says so, for that log and for the
# tripwire. Changes nothing otherwise, or once LOG has been moved. It sets
# globals, so call it directly, never in $(...).
log_outside_links() {
  local root="$1" state="$2" runner="$3" was="$LOG"
  [ -n "${LOG_MOVED_NOTE:-}" ] && return 0
  if [ ! -L "$root/.claude" ] && [ -d "$root/.claude/logs" ] && [ ! -L "$root/.claude/logs" ] \
     && [ ! -L "$LOG" ] && { [ ! -e "$LOG" ] || [ -f "$LOG" ]; }; then
    return 0
  fi
  LOG="$state/$runner.uncontained.log"
  LOG_MOVED_NOTE="The vault's log, $(shown_name "$was"), or a folder above it, was a link or not a file, which a pass may have made, so the runner wrote the rest of this run's lines to $(shown_name "$LOG") instead."
  printf '[%s] WARNING: %s\n' "$(ts)" "$LOG_MOVED_NOTE" >> "$LOG"
}

# contain_pass <root> <state-dir> <runner> <snap-dir> <log> <head-before>
# The whole post-agent sequence, in the only safe order: contain the fenced
# steering surfaces with no git involved, then, if git's own config was not
# changed outside the vault, ask git whether HEAD was rewound. Sets
# CONTAINED=1 when a tripwire was written. Returns 70 when containment was
# needed but no tripwire could be written, else 0.
contain_pass() {
  local root="$1" state="$2" runner="$3" snap="$4" log="$5" head_before="$6" qdir reason moved
  CONTAINED=0
  qdir="$state/quarantine/$(date +%Y%m%dT%H%M%S)-$runner-$$"
  reason="an unattended pass changed a steering or execution surface"
  if ! contain_steering_changes "$root" "$snap/changed" "$snap/steering.tar" "$qdir" "$snap/contained" "$snap/contain-errors" \
       "$snap/before" "$snap/after"; then
    : > "$snap/contained"
  fi
  if grep -qxF "$LINE_BREAK_MARKER" "$snap/contained" 2>/dev/null; then
    move_line_break_names "$root" "$qdir" "$snap/contain-errors"
    reason="$reason, including a file name with a line break"
  fi
  # Git runs only when its own config and hooks are known to be the pre-pass
  # ones: nothing changed under .git-common/ (never restored), and every .git/
  # path that changed was restored without error.
  if ! grep -q '^\.git-common' "$snap/contained" 2>/dev/null \
     && ! grep -q '^\.git' "$snap/contain-errors" 2>/dev/null \
     && moved="$(head_moved_backwards "$root" "$snap/nohooks" "$head_before")"; then
    printf '%s\n' "$moved" >> "$snap/contained"
    reason="$reason, or git history was rewritten"
  fi
  [ -s "$snap/contained" ] || return 0

  if ! write_tripwire "$root" "$state" "$runner" "$reason" "$qdir" "$snap/contained" "$snap/contain-errors"; then
    printf '[%s] TRIPWIRE-ERROR: containment ran but no tripwire could be written. Treat the vault as unverified. The contained paths follow.\n' "$(ts)" >> "$log"
    sed 's/^/    /' "$snap/contained" >> "$log"
    return 70
  fi
  CONTAINED=1
  printf '[%s] VIOLATION: steering or execution surfaces changed during the run. They were contained (quarantine %s) and the tripwire is set. The paths follow.\n' "$(ts)" "$(shown_name "$qdir")" >> "$log"
  sed 's/^/    /' "$snap/contained" >> "$log"
  if [ -s "$snap/contain-errors" ]; then
    printf '[%s] CONTAINMENT-ERROR:\n' "$(ts)" >> "$log"
    sed 's/^/    /' "$snap/contain-errors" >> "$log"
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Which harness runs the agent.
#
#   VAULT_AGENT=claude   (default) The Claude Code CLI, CLAUDE_BIN or `claude`.
#                        The agent definition's `tools:` allowlist is enforced
#                        by Claude Code itself, so the dream-agent really has no
#                        shell.
#   VAULT_AGENT=command  VAULT_AGENT_CMD, an executable you write around any
#                        other harness. It is called from the vault root with
#                        ONE argument: the relative path of a prompt file that
#                        holds the agent's instructions and this run's task.
#                        A stop reaches the wrapper's children too (stop_tree),
#                        but `exec` the harness anyway. On Windows a harness
#                        that starts its own detached processes is found only
#                        when they carry VAULT_RUN_NONCE on their command line.
#
# A wrapper cannot be made to honour a `tools:` allowlist, and the snapshot
# fence below sees only files changed inside the vault - not a shell command,
# not network traffic, not a write outside the vault. So command mode refuses
# to start unless VAULT_ALLOW_UNENFORCED_TOOLS=1 says the wrapper's own sandbox
# was set up to take the allowlist's place. A warning in an unattended log is
# not degrading loudly; a refusal is.

# agent_preflight <log-file>
#
# Sets AGENT_KIND and AGENT_BIN. Returns 0 when the run may start, otherwise
# the status the runner should exit with, after logging why:
#   3    REFUSED  command mode without VAULT_ALLOW_UNENFORCED_TOOLS=1
#   64   VAULT_AGENT is neither claude nor command
#   127  the claude binary or the VAULT_AGENT_CMD wrapper was not found
agent_preflight() {
  local log="$1"
  AGENT_KIND="${VAULT_AGENT:-claude}"
  AGENT_BIN=""
  case "$AGENT_KIND" in
    claude)
      AGENT_BIN="${CLAUDE_BIN:-claude}"
      if ! command -v "$AGENT_BIN" >/dev/null 2>&1; then
        printf '[%s] ERROR: claude binary not found (tried "%s"). Set CLAUDE_BIN, or set VAULT_AGENT=command to use another harness.\n' \
          "$(ts)" "$AGENT_BIN" >> "$log"
        return 127
      fi
      ;;
    command)
      if [ "${VAULT_ALLOW_UNENFORCED_TOOLS:-}" != "1" ]; then
        printf '[%s] REFUSED: VAULT_AGENT=command cannot enforce the agent'"'"'s tool allowlist. Sandbox the wrapper (no shell, no network), then set VAULT_ALLOW_UNENFORCED_TOOLS=1.\n' \
          "$(ts)" >> "$log"
        return 3
      fi
      AGENT_BIN="${VAULT_AGENT_CMD:-}"
      if [ -z "$AGENT_BIN" ] || ! command -v "$AGENT_BIN" >/dev/null 2>&1; then
        printf '[%s] ERROR: VAULT_AGENT=command but VAULT_AGENT_CMD is unset or not an executable (got "%s").\n' \
          "$(ts)" "$AGENT_BIN" >> "$log"
        return 127
      fi
      printf '[%s] WARNING: command mode (%s). The tool allowlist is NOT enforced by this runner, which relies on the wrapper'"'"'s sandbox and the snapshot fence.\n' \
        "$(ts)" "$AGENT_BIN" >> "$log"
      ;;
    *)
      printf '[%s] ERROR: unknown VAULT_AGENT "%s" (expected claude or command).\n' \
        "$(ts)" "$AGENT_KIND" >> "$log"
      return 64
      ;;
  esac
  return 0
}

# write_agent_prompt <agent-definition> <task> <output-file>
#
# The agent's instructions - its definition file minus the frontmatter, which
# only Claude Code reads - followed by this run's task. A file rather than a
# command-line argument: the prompt is kilobytes of Markdown full of quotes and
# backticks, which a .cmd or .bat wrapper would mangle, and stdin is not
# available because run_with_watchdog pins it to /dev/null.
write_agent_prompt() {
  local def="$1" task="$2" out="$3"
  {
    awk 'NR==1&&/^---[ \t\r]*$/{f=1;next} f==1&&/^---[ \t\r]*$/{f=2;next} f!=1{print}' "$def" \
      && printf '\n## Task for this run\n\n%s\n' "$task"
  } > "$out"
}

# ---------------------------------------------------------------------------
# Progress watchdog.
#
# A pass that hangs without exiting holds the run lock until its wall-clock
# timeout, which is hours. In claude mode the agent streams one JSON event per
# line, so a pass that is working keeps its output growing, and one whose output
# stops growing for the stall threshold is stopped early with exit 125.
#
# The threshold is the floor (RUNNER_STALL_FLOOR, 10 minutes) until the runner
# has measured at least STALL_MIN_RUNS passes that ended OK. From then on it is
# 1.5 times the 99th percentile of those passes' longest silent stretches, and
# never below the floor. Each start logs the threshold and where it came from.
# RUNNER_STALL_SECONDS sets it outright, and 0 turns stall detection off. In
# command mode the harness's output is unknown, so stall detection is off unless
# RUNNER_STALL_SECONDS is set.

STALL_MIN_RUNS=3

# stall_plan <state-dir> <runner> <log> [<timeout>]
# Sets AGENT_STALL_SECONDS and AGENT_STALL_NOTE, the threshold and a phrase
# saying where it came from. With <timeout>, each recorded pass counts for at
# most the timeout, and a threshold measured from the record is held to three
# quarters of it, or to the floor where that is higher (stall_capped).
stall_plan() {
  local state="$1" runner="$2" log="$3" cap="${4:-}" floor file runs n p99 t
  floor="$(uint_setting RUNNER_STALL_FLOOR 600 1 "$log")"
  if [ -n "${RUNNER_STALL_SECONDS:-}" ]; then
    if AGENT_STALL_SECONDS="$(uint_setting RUNNER_STALL_SECONDS "" 0 /dev/null)" && [ -n "$AGENT_STALL_SECONDS" ]; then
      AGENT_STALL_NOTE="set by RUNNER_STALL_SECONDS"
      [ "$AGENT_STALL_SECONDS" -eq 0 ] && AGENT_STALL_NOTE="off, because RUNNER_STALL_SECONDS is 0"
      return 0
    fi
    # A value that is not a whole number counts as unset, so command mode stays
    # off and claude mode keeps its measured threshold.
    printf '[%s] WARNING: RUNNER_STALL_SECONDS="%s" is not digits only, with no leading zero and at most nine digits, so it is ignored.\n' "$(ts)" "$RUNNER_STALL_SECONDS" >> "$log"
  fi
  if [ "${AGENT_KIND:-claude}" != claude ]; then
    AGENT_STALL_SECONDS=0
    AGENT_STALL_NOTE="off in command mode unless RUNNER_STALL_SECONDS is set"
    return 0
  fi
  file="$state/$runner.stream-gaps"
  runs="$(awk '$1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ { seen[$1] = 1 } END { n = 0; for (k in seen) n++; print n }' "$file" 2>/dev/null)"
  is_uint "${runs:-}" || runs=0
  if [ "$runs" -lt "$STALL_MIN_RUNS" ]; then
    AGENT_STALL_SECONDS="$floor"
    AGENT_STALL_NOTE="the floor, because $runs of the $STALL_MIN_RUNS passes needed to measure one are recorded"
    return 0
  fi
  # Each pass counts once, by its longest silence, so the many short gaps of a
  # streaming pass cannot hide the long ones. An older record with a line per
  # gap reduces to the same thing.
  # A pass's silence is held to the pass's timeout, when one is given: the
  # watchdog records at most about the timeout (its silence plus one poll), so
  # a larger value was written by something else, and one such value would
  # otherwise set the threshold for every pass while the record is short.
  awk -v cap="$cap" '$1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ && length($2) <= 9 { v = $2 + 0; if (cap ~ /^[0-9]+$/ && cap + 0 > 0 && v > cap + 0) v = cap + 0; if (!($1 in m) || v > m[$1] + 0) m[$1] = v }
    END { for (r in m) print m[r] }' "$file" | LC_ALL=C sort -n > "$file.longest.$$" 2>/dev/null
  n="$(awk 'END { print NR }' "$file.longest.$$" 2>/dev/null)"
  p99="$(awk -v n="${n:-0}" 'BEGIN { k = int((n * 99 + 99) / 100); if (k < 1) k = 1 } NR == k { print; exit }' "$file.longest.$$" 2>/dev/null)"
  rm -f "$file.longest.$$"
  is_uint "${p99:-}" && [ "${#p99}" -le 9 ] || p99=0
  t=$(( (p99 * 3 + 1) / 2 ))
  if [ "$t" -lt "$floor" ]; then
    AGENT_STALL_SECONDS="$floor"
    AGENT_STALL_NOTE="the floor, above 1.5 times the p99 of each pass's longest silence, ${p99}s over $runs recorded passes"
  else
    AGENT_STALL_SECONDS="$t"
    AGENT_STALL_NOTE="1.5 times the p99 of each pass's longest silence, ${p99}s over $runs recorded passes"
    stall_capped "$cap" "$floor"
  fi
}

# stall_capped <timeout> <floor>
# The record is not sealed, so a forged value could raise a threshold measured
# from it to where it fires only just before the timeout, or never: the watchdog
# checks the timeout before the stall, in steps of its poll interval. Such a
# threshold is held to three quarters of the pass's timeout (at least 1 second),
# or to the floor where that is higher, and the note says so; one at or below
# that is left as it is, so the cap never lowers a threshold below the floor
# and a slower history keeps a threshold that rises with it up to the cap. The
# floor is a setting, not a measurement, and is never changed here: one at or
# above the timeout leaves stall detection off, as it always has. So are
# RUNNER_STALL_SECONDS and command mode. Does nothing without a timeout.
stall_capped() {
  local c
  is_uint "${1:-}" && [ "$1" -gt 0 ] || return 0
  c=$(( $1 * 3 / 4 ))
  [ "$c" -ge 1 ] || c=1
  if is_uint "${2:-}" && [ "$2" -gt "$c" ]; then c="$2"; fi
  [ "$AGENT_STALL_SECONDS" -gt "$c" ] || return 0
  AGENT_STALL_SECONDS="$c"
  AGENT_STALL_NOTE="$AGENT_STALL_NOTE, capped at three quarters of the pass's timeout, or the floor where that is higher, since a forged record could raise it to where it would not fire before the timeout"
}

# record_stream_gaps <state-dir> <runner> <gaps-file> [<timeout>]
# Adds the longest silent stretch of a pass that ended OK to the runner's record,
# one line per pass, which keeps the latest 5000 passes. With <timeout>, a
# stretch longer than the pass's timeout is recorded as the timeout: the
# watchdog records at most about the timeout (its silence plus one poll), and
# the gaps file is not sealed.
record_stream_gaps() {
  local file="$1/$2.stream-gaps" cap="${4:-}" run longest
  [ -s "$3" ] || return 0
  longest="$(awk '/^[0-9]+$/ && length($0) <= 9 { if ($0 + 0 > m + 0) m = $0 } END { if (m != "") print m }' "$3")"
  is_uint "${longest:-}" || return 0
  if is_uint "$cap" && [ "$cap" -gt 0 ] && [ "$longest" -gt "$cap" ]; then longest="$cap"; fi
  run="$(date +%s)"
  printf '%s %s\n' "$run" "$longest" >> "$file" 2>/dev/null || return 0
  tail -n 5000 "$file" > "$file.new" 2>/dev/null && mv -f "$file.new" "$file" 2>/dev/null
}

# record_runner_session <state-dir> <runner> <output-file> <offset> <session-id> <log>
# Appends "<time> <runner> <session id> <confirmed|unconfirmed|differs:<id>>",
# tab-separated, to runner-sessions.tsv in the state directory, so a later
# capture of Claude Code sessions can leave out the runners' own. The id is the
# one the runner chose, and the stream's init event after <offset> bytes of the
# output confirms it. A missing or different id is logged.
record_runner_session() {
  local state="$1" runner="$2" out="$3" offset="$4" id="$5" log="$6" seen status
  is_uint "$offset" || offset=0
  seen="$(tail -c +"$((offset + 1))" "$out" 2>/dev/null | grep '"subtype":"init"' | grep '"type":"system"' \
    | sed -n 's/.*"session_id":"\([0-9A-Fa-f-]*\)".*/\1/p' | head -n 1)"
  if [ -z "$seen" ]; then
    status=unconfirmed
    printf '[%s] WARNING: the stream has no init event naming the session, so session %s is recorded unconfirmed.\n' "$(ts)" "$id" >> "$log"
  elif [ "$seen" = "$id" ]; then
    status=confirmed
  else
    status="differs:$seen"
    printf '[%s] WARNING: the stream names session %s, not the %s the runner chose. Both are recorded.\n' "$(ts)" "$seen" "$id" >> "$log"
  fi
  printf '%s\t%s\t%s\t%s\n' "$(ts)" "$runner" "$id" "$status" >> "$state/runner-sessions.tsv" 2>/dev/null \
    || printf '[%s] WARNING: could not record session %s in %s.\n' "$(ts)" "$id" "$(shown_name "$state/runner-sessions.tsv")" >> "$log"
}

# cap_copy <file> <dest> <max-bytes>
# Writes the last <max-bytes> of <file> to <dest> from the start of a line. One
# byte more is read and its first line dropped, so a line that starts exactly at
# the cut is kept. A last line longer than the cap has no line start in it, so
# its end is written instead of nothing.
cap_copy() {
  tail -c "$(($3 + 1))" "$1" 2>/dev/null | sed 1d > "$2" 2>/dev/null && [ -s "$2" ] && return 0
  tail -c "$3" "$1" > "$2" 2>/dev/null
}

# file_mode <file>
# Prints the permission bits of <file> in octal, as chmod takes them, or nothing.
file_mode() {
  ls -ln "$1" 2>/dev/null | awk 'NR == 1 { m = 0; for (i = 2; i <= 10; i++) m = m * 2 + (substr($1, i, 1) ~ /[rwxst]/); printf "%o\n", m }'
}

# append_run_log <run-file> <run-log> <log>
# Adds a pass's output, which the runner kept outside the vault while the pass
# ran, to the pass's run log in .claude/logs. Called after containment, because
# the pass may have put a link or something other than a file where the run log
# was. The new log is built in a temporary file beside it and renamed into
# place, and a link at the run-log path is removed first, so the output is never
# written through a symbolic or hard link, or moved into a folder a link names.
# A regular file with another name linked to it is not read and starts again.
# The log keeps its mode, and a new one gets the umask's. A log larger than
# RUNNER_RUN_LOG_MAX_BYTES (default 10000000) keeps its newest part from the
# start of a line, because the stream holds every event of every pass. Returns 1,
# with a WARNING in <log>, when the output did not reach the run log, so the
# runner keeps it elsewhere.
append_run_log() {
  local run="$1" out="$2" log="$3" max="" tmp="" part="" old="" mode=""
  # A runner stopped in the middle of an append leaves its temporary files. Their
  # names have a part of their own, so no other file beside the log matches.
  rm -f "$out".runner-tmp.?????? 2>/dev/null
  if [ -L "$out" ] && { ! rm -f "$out" 2>/dev/null || [ -L "$out" ]; }; then
    printf '[%s] WARNING: %s is a link that could not be removed, so the run output was not added to it.\n' "$(ts)" "$out" >> "$log"
    return 1
  fi
  if [ -e "$out" ] && [ ! -f "$out" ]; then
    printf '[%s] WARNING: %s is not a file, so the run output was not added to it.\n' "$(ts)" "$(shown_name "$out")" >> "$log"
    return 1
  fi
  if [ -f "$out" ]; then
    if [ -n "$(find "$out" -links 1 2>/dev/null)" ]; then
      old="$out"
      mode="$(file_mode "$out")"
    else
      printf '[%s] WARNING: %s has another name linked to it, so it was started again instead of added to.\n' "$(ts)" "$out" >> "$log"
    fi
  fi
  [ -n "$mode" ] || mode="$(printf '%o' $((0666 & ~0$(umask))))"
  max="$(uint_setting RUNNER_RUN_LOG_MAX_BYTES 10000000 1000 "$log" bytes)"
  if [ -n "$old" ] && [ ! -r "$old" ]; then
    printf '[%s] WARNING: %s could not be read, so it was left as it was and the run output was not added to it.\n' "$(ts)" "$out" >> "$log"
    return 1
  fi
  if ! tmp="$(mktemp "$out.runner-tmp.XXXXXX" 2>/dev/null)"; then
    printf '[%s] WARNING: no temporary file could be made beside %s, so the run output was not added to it.\n' "$(ts)" "$(shown_name "$out")" >> "$log"
    return 1
  fi
  if [ -n "$old" ] && ! cat "$old" > "$tmp" 2>/dev/null; then
    printf '[%s] WARNING: %s could not be copied beside it, for example on a full disk, so it was left as it was and the run output was not added to it.\n' "$(ts)" "$out" >> "$log"
    rm -f "$tmp"
    return 1
  fi
  # An old log cut off mid-line would glue its last line to this pass's first.
  [ -s "$tmp" ] && [ -n "$(tail -c 1 "$tmp")" ] && printf '\n' >> "$tmp"
  if ! cat "$run" >> "$tmp" 2>/dev/null; then
    printf '[%s] WARNING: the run output could not be written beside %s, so it was not added to it.\n' "$(ts)" "$out" >> "$log"
    rm -f "$tmp"
    return 1
  fi
  if [ "$(file_size "$tmp")" -gt "$max" ]; then
    if part="$(mktemp "$out.runner-tmp.XXXXXX" 2>/dev/null)" && cap_copy "$tmp" "$part" "$max" && mv -f "$part" "$tmp" 2>/dev/null; then
      :
    else
      printf '[%s] WARNING: %s could not be cut to %s bytes, so it is kept whole this time.\n' "$(ts)" "$(shown_name "$out")" "$max" >> "$log"
      [ -n "$part" ] && rm -f "$part" 2>/dev/null
    fi
  fi
  chmod "$mode" "$tmp" 2>/dev/null
  # Checked again, because a process left by the pass can put a link or a folder
  # there while the log is built.
  if [ -L "$out" ] || { [ -e "$out" ] && [ ! -f "$out" ]; } || ! mv -f "$tmp" "$out" 2>/dev/null; then
    printf '[%s] WARNING: the run output could not be renamed into place as %s.\n' "$(ts)" "$out" >> "$log"
    rm -f "$tmp"
    return 1
  fi
  return 0
}

# keep_run_output <run-file> <state-dir> <runner> <log>
# Keeps the output of a pass that did not reach its run log in the vault, because
# the pass ended before containment or the run log could not be written, in the
# state directory. It is cut like the run log. The runner's temporary directory
# goes when it exits, so this copy is the only one left, and it is never lost to
# something in the way of its name.
keep_run_output() {
  local run="$1" dest="$2/$3.interrupted.run" max="" tmp="" in_way="" alt="" note=""
  [ -s "$run" ] || return 0
  max="$(uint_setting RUNNER_RUN_LOG_MAX_BYTES 10000000 1000 "$4" bytes)"
  # Written beside the earlier kept output and renamed over it, so a failed copy
  # leaves that one in place.
  tmp="$dest.tmp.$$"
  if [ "$(file_size "$run")" -gt "$max" ]; then
    cap_copy "$run" "$tmp" "$max"
  else
    cat "$run" > "$tmp" 2>/dev/null
  fi || {
    rm -f "$tmp" 2>/dev/null
    if [ -f "$dest" ] && [ ! -L "$dest" ]; then
      note=" Anything left at that path is from an earlier run."
    elif [ -e "$dest" ] || [ -L "$dest" ]; then
      note=" What is at that path is not a regular file, and holds no output a run kept."
    fi
    printf '[%s] WARNING: the output of the pass could not be kept at %s, so it is lost.%s\n' "$(ts)" "$(shown_name "$dest")" "$note" >> "$4"
    return 1
  }
  # A link at the path would send the rename wherever it points, and a folder
  # there would take the file inside it. A link is removed, so the rename replaces
  # the name, and an empty folder is removed. A fifo or any other file is simply
  # renamed over. Checked just before the rename, after the copy.
  [ -L "$dest" ] && rm -f "$dest" 2>/dev/null
  [ -d "$dest" ] && [ ! -L "$dest" ] && rmdir "$dest" 2>/dev/null
  if [ -L "$dest" ]; then
    in_way="a link that could not be removed"
  elif [ -d "$dest" ] && [ -n "$(ls -A "$dest" 2>/dev/null)" ]; then
    in_way="a folder that is not empty"
  elif [ -d "$dest" ]; then
    in_way="a folder that could not be removed"
  fi
  if [ -z "$in_way" ] && mv -f "$tmp" "$dest" 2>/dev/null; then
    if [ -f "$dest" ] && [ ! -L "$dest" ]; then
      printf '[%s] The output of the pass is kept at %s.\n' "$(ts)" "$(shown_name "$dest")" >> "$4"
      return 0
    fi
    # Something took the path between the check and the rename, and the rename
    # moved the output into it.
    printf '[%s] WARNING: something took the place of %s while the output of the pass was being kept, so the output may be inside it as %s.\n' \
      "$(ts)" "$(shown_name "$dest")" "${tmp##*/}" >> "$4"
    return 1
  fi
  # What is in the way stays as it is for the owner to look at, and the output is
  # kept under a new name beside it.
  [ -n "$in_way" ] || in_way="a path the output could not be renamed to"
  alt="$(mktemp "$dest.XXXXXX" 2>/dev/null)"
  if [ -n "$alt" ] && mv -f "$tmp" "$alt" 2>/dev/null && [ -f "$alt" ] && [ ! -L "$alt" ]; then
    printf '[%s] WARNING: %s is %s, so the output of the pass is kept at %s instead.\n' "$(ts)" "$(shown_name "$dest")" "$in_way" "$(shown_name "$alt")" >> "$4"
    return 0
  fi
  rm -f "$tmp" 2>/dev/null
  [ -n "$alt" ] && [ ! -s "$alt" ] && rm -f "$alt" 2>/dev/null
  printf '[%s] WARNING: the output of the pass could not be kept at %s, which is %s, or beside it, so it is lost.\n' "$(ts)" "$(shown_name "$dest")" "$in_way" >> "$4"
  return 1
}

# report_stop <log> <what> <root> <state-dir> <runner>
# After the watchdog stopped a pass, logs a leftover index.lock. When a process
# of the pass may still be running, it marks the run lock and sets the tripwire,
# because that process can write after containment has checked the vault. It
# clears STOP_REPORT_PENDING, which a runner's signal handler reads to finish a
# report a signal cut short or came before.
report_stop() {
  local log="$1" what="$2" root="$3" state="$4" runner="$5" idx="" list="" lock="" backup="" writes=""
  idx="$(git_index_lock_path "$root")"
  if [ -n "$idx" ] && [ -e "$idx" ]; then
    printf '[%s] WARNING: %s was left behind by the stopped %s. Remove it once no git process is running.\n' "$(ts)" "$idx" "$what" >> "$log"
  fi
  if [ "${RUN_KILL_FAILED:-0}" -eq 1 ]; then
    mark_kill_failed "$log" "$RUN_KILL_REPORT"
    # The list lives in the state directory when no temporary file can be made
    # or written, because the tripwire must not depend on TMPDIR.
    for list in "$(mktemp 2>/dev/null || mktemp -t killfailed 2>/dev/null)" "$state/kill-report.$$"; do
      [ -n "$list" ] || continue
      printf '%s\n' "$RUN_KILL_REPORT" 2>/dev/null > "$list" && break
      rm -f "$list" 2>/dev/null
      list=""
    done
    if [ -z "$list" ]; then
      printf '[%s] TRIPWIRE-ERROR: no tripwire could be written for the KILL_FAILED stop, because its report could not be saved.\n' "$(ts)" >> "$log"
      STOP_REPORT_PENDING=0
      return 0
    fi
    if [ "${KILL_FAILED_LOCKED:-0}" -eq 1 ]; then
      lock='The run lock is marked KILL_FAILED too.'
    else
      lock='The run lock could not be marked KILL_FAILED, so only this file holds later passes back.'
    fi
    if [ -s "$state/inflight-backup.tar" ]; then
      backup="The pre-pass backup is kept at $state/inflight-backup.tar."
    else
      backup='No pre-pass backup was made to review against.'
    fi
    # Before a runner has recorded that containment ran (its signal handler, or a
    # containment error), the wording leaves containment out.
    if [ "${CONTAINMENT_CHECKED:-1}" -eq 0 ]; then
      writes="$what may still be running, so what it writes is unchecked"
    else
      writes="$what may still be running, so what it writes after containment is unchecked"
    fi
    # The tripwire counts as this run's only when containment set it, or its copy
    # is in the state directory, where the pass cannot write. Otherwise a tripwire
    # found only in the vault was written by the pass, and is replaced, and so is
    # a tripwire of which no copy is a regular file.
    if { [ "${CONTAINED:-0}" -eq 1 ] || [ -f "$state/$(basename "$TRIPWIRE_REL")" ]; } \
       && note_tripwire "$root" "$state" "$log" "Also, a process of the stopped $writes. $lock $backup End it, then review the vault. What the stop found:
$(sed 's/^/  /' "$list")"; then
      :
    elif ! write_tripwire "$root" "$state" "$runner" "a process of the stopped $writes" \
         "(none moved)" "$list" "" stop; then
      printf '[%s] TRIPWIRE-ERROR: no tripwire could be written for the KILL_FAILED stop.\n' "$(ts)" >> "$log"
    fi
    rm -f "$list"
    STOP_REPORT_PENDING=0
  fi
}

# note_tripwire <root> <state-dir> <log> <text>
# Adds <text> as a paragraph to each copy of the tripwire that is a regular file,
# then writes a missing copy from the one that is there. Returns 1 when neither
# copy is a regular file, so the caller writes a whole tripwire instead. The
# vault's copy is left alone while vault_logs_linked holds.
note_tripwire() {
  local root="$1" state="$2" log="$3" text="$4" f="" found=1 vault="$1/$TRIPWIRE_REL" kept="$2/$(basename "$TRIPWIRE_REL")"
  for f in "$vault" "$kept"; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    [ "$f" = "$vault" ] && vault_logs_linked "$root" && continue
    found=0
    printf '\n%s\n' "$text" >> "$f" 2>/dev/null \
      || printf '[%s] TRIPWIRE-ERROR: a note could not be added to %s, which is still set.\n' "$(ts)" "$(shown_name "$f")" >> "$log"
  done
  [ "$found" -eq 0 ] || return 1
  if [ ! -f "$kept" ] || [ -L "$kept" ]; then
    write_file_atomic "$kept" "$vault" \
      || printf '[%s] WARNING: the tripwire could not be copied to the state directory %s.\n' "$(ts)" "$(shown_name "$state")" >> "$log"
  elif [ ! -f "$vault" ] || [ -L "$vault" ]; then
    write_vault_copy "$root" "$vault" "$kept" \
      || printf '[%s] WARNING: the tripwire could not be copied to %s.\n' "$(ts)" "$(shown_name "$vault")" >> "$log"
  fi
  return 0
}

# shown_name <path>
# Prints <path> with each C0 control character, DEL and C1 control character
# (U+0080 to U+009F, in its UTF-8 encoding) in it shown as ?, for a log line, so
# a name holding a line break, an escape or a CSI cannot split a line or forge
# one. Under the runners' C locale [:cntrl:] matches C0 and DEL only, so the C1
# characters are mapped by their bytes. A raw byte 0x80 to 0x9F that is not part
# of such an encoding, U+2028, U+2029 and the bidirectional controls are printed
# as they are.
shown_name() {
  local c1
  case "$1" in
    *[[:cntrl:]]*|*$'\302'*)
      c1="$(printf '\302[\200-\237]')"
      printf '%s' "$1" | LC_ALL=C tr '[:cntrl:]' '?' | LC_ALL=C sed "s/$c1/?/g" ;;
    *) printf '%s' "$1" ;;
  esac
}

# temp_dir_spelling_ok <folder> <log>
#
# On Windows git.exe reads a folder as TMPDIR spells it, and Win32 reads that
# spelling as text: it takes a .. back past a link or junction to the folder
# above the link, and drops the dot from a part that ends in one, where mktemp
# and the runners' own checks follow the junction in Git Bash's /c/ spelling,
# and keep the dot in either spelling. With a .. after a junction git took its
# hooks folder from a folder of the textual name and ran a hook there at the
# pass's first git status, and with a part such as x. it looked for its hooks
# in the folder x, in the /c/ and the C:/ spelling alike (all measured in Git
# Bash), folders an account able to make folders there could supply. In the
# C:/ spelling Win32 reduces the .. for mktemp too, and the two agreed
# (measured); it is refused all the same.
# Each runner calls this right after it makes the temporary folder whose path
# git is given (the retention runner first makes a folder for its own copies of
# the run's log, whose path no git call is given), before any git call, in every
# mode, and memory_override calls it again for any other caller. On Windows,
# decided as memory_override decides it (the platform, or a cygpath found), a
# folder spelled with a part that ends in a dot, other than
# . alone, is refused, with / or \ as the separator. Elsewhere it does nothing:
# git there reaches the folder as mktemp did (measured on Linux with a .. after
# a link). Returns 1, with the reason in <log>, when the run must not go on.
temp_dir_spelling_ok() {
  case "$RUNNER_UNAME" in
    MINGW*|MSYS*|CYGWIN*) ;;
    *) command -v cygpath >/dev/null 2>&1 || return 0 ;;
  esac
  case "/$1/" in
    *[!/\\]./*|*[!/\\].\\*) ;;
    *) return 0 ;;
  esac
  printf '[%s] ERROR: the runner'"'"'s temporary folder, %s, is spelled with .. or with a part that ends in a dot, and on Windows git reads that spelling as text, so it can take its hooks folder, and the commit message, from another folder than the one the runner made (measured in Git Bash, for a .. in its /c/ spelling and for a part ending in a dot in either spelling). Point TMPDIR at the folder itself, with no part ending in a dot, or leave it unset and schedule the task as your own account. Refusing to run.\n' "$(ts)" "$(shown_name "$1")" >> "$2"
  return 1
}

# vault_root_spelling_ok <root> <log>
#
# git.exe reads the vault's folder as the runner spells it, and Win32 reads that
# spelling as text. It drops the dot from a part that ends in one, so with a
# folder v beside the vault v. git read the repository in v, in either spelling
# and from inside v. (measured in Git Bash). It reads a colon after a part's name
# as a stream of that folder, and drops a space that ends the last part (both
# reasoned). Each runner calls this once its log is known, before the state
# directory, the run lock or any git call, in every mode. Decided as
# temp_dir_spelling_ok decides it: on Windows, or wherever a cygpath is found;
# elsewhere it does nothing. Returns 1, with the reason in <log>, when the run
# must not go on.
vault_root_spelling_ok() {
  local rest="$1"
  case "$RUNNER_UNAME" in
    MINGW*|MSYS*|CYGWIN*) ;;
    *) command -v cygpath >/dev/null 2>&1 || return 0 ;;
  esac
  case "$rest" in [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:*) rest="${rest#??}" ;; esac
  case "/$1/" in
    *[!/\\]./*|*[!/\\].\\*) ;;
    *)
      case "$rest" in
        *:*|*' ') ;;
        *) return 0 ;;
      esac ;;
  esac
  printf '[%s] ERROR: the vault, %s, is spelled with a part that ends in a dot, a colon that is not a drive letter'"'"'s, or a last part that ends in a space, and Windows reads such a spelling as another folder: with a folder v beside a vault named v., git reads the repository in v (measured in Git Bash), a part such as x::$INDEX_ALLOCATION names the folder x, and a space that ends the last part is dropped (both reasoned). Rename the folder, or reach the vault through a path with none of these. Refusing to run.\n' "$(ts)" "$(shown_name "$1")" >> "$2"
  return 1
}

# runner_folder_ok <folder> <log>
#
# The runner's folder for the pass must be an absolute path. mktemp returns a
# relative one when TMPDIR is relative or starts with ~ (measured in Git Bash and
# on Linux), and the runners have moved into the vault by then, so the folder is
# made inside it; git, handed its nohooks folder as core.hooksPath, resolves a
# relative one against the top of the repository and expands a leading ~ to the
# home folder, neither of them the folder the runner made. A drive path (C:/ or
# C:\) counts as absolute only under Git Bash, MSYS or Cygwin; elsewhere it is a
# relative one. On Windows, or wherever a cygpath is found, a colon other than a
# leading drive letter's is refused too: NTFS reads a part such as
# x::$INDEX_ALLOCATION as the folder x (the mechanism of CVE-2019-1352), and MSYS
# leaves a path holding a colon unconverted, so git could read another folder
# (reasoned, not staged: staging it needs a folder at a drive root). The runners
# call this right after temp_dir_spelling_ok, before any git call, in every mode;
# memory_override does not, so its own callers may hand it a relative folder.
# Returns 1, with the reason in <log>, when the run must not go on.
runner_folder_ok() {
  local win=0 rest="$1"
  case "$RUNNER_UNAME" in MINGW*|MSYS*|CYGWIN*) win=1 ;; esac
  case "$1" in
    /*) ;;
    [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:\\*)
      [ "$win" = 1 ] || rest= ;;
    *) rest= ;;
  esac
  if [ -z "$rest" ]; then
    printf '[%s] ERROR: the runner'"'"'s temporary folder, %s, is not an absolute path, so it was made inside the vault, where the pass could write its snapshot, its backup and git'"'"'s hooks folder (mktemp returns such a path when TMPDIR is relative or starts with ~, measured in Git Bash and on Linux; for one starting with ~, git would also take its hooks from the home folder, reasoned). Point TMPDIR at an absolute folder outside the vault, or leave it unset. Refusing to run.\n' "$(ts)" "$(shown_name "$1")" >> "$2"
    return 1
  fi
  [ "$win" = 1 ] || command -v cygpath >/dev/null 2>&1 || return 0
  case "$rest" in [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:*) rest="${rest#??}" ;; esac
  case "$rest" in
    *:*)
      printf '[%s] ERROR: the runner'"'"'s temporary folder, %s, is spelled with a colon that is not a drive letter'"'"'s, and on Windows a part such as x::$INDEX_ALLOCATION names the folder x while MSYS leaves a path holding a colon unconverted, so git could read another folder than the one the runner made (reasoned, not staged). Point TMPDIR at a folder with no colon but the drive letter'"'"'s, or leave it unset. Refusing to run.\n' "$(ts)" "$(shown_name "$1")" >> "$2"
      return 1 ;;
  esac
  return 0
}

# work_dir_resolve <root> <state-dir> <work-dir> <log>
#
# memory_override's resolution of the folder for the pass, lifted out unchanged
# (see the comment in memory_override): the folder above <work-dir> resolved
# physically and its own name kept. Sets WORK_DIR_GIVEN (<work-dir>),
# WORK_DIR_REAL (the path the checks use), WORK_DIR_ABOVE (the folder above as
# given) and WORK_DIR_UNREACHED (set when that folder could not be entered), by
# plain assignment, after clearing all four. Writes nothing.
work_dir_resolve() {
  local work="$3" p pd tp=/ pu=
  WORK_DIR_GIVEN= WORK_DIR_REAL= WORK_DIR_ABOVE= WORK_DIR_UNREACHED=
  p="$work"
  while :; do case "$p" in ?*/) p="${p%/}" ;; *) break ;; esac; done
  if [ -n "$p" ]; then
    case "$p" in */*) pd="${p%/*}"; [ -n "$pd" ] || pd=/ ;; *) pd=. ;; esac
    case "$pd" in /*|[ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:*) ;; *) pd="./$pd" ;; esac
    tp="$pd"
    if pd="$(CDPATH= cd -P -- "$pd" 2>/dev/null && pwd -P)" && [ -n "$pd" ]; then
      work="${pd%/}/${p##*/}"
    else
      pu=1
    fi
  fi
  WORK_DIR_GIVEN="$3" WORK_DIR_REAL="$work" WORK_DIR_ABOVE="$tp" WORK_DIR_UNREACHED="$pu"
}

# work_dir_checks <root> <state-dir> <work-dir> <log> <for> <win> <drive-dir>
#
# memory_override's checks of the folder for the pass, lifted out unchanged
# (see the comment in memory_override), on the path work_dir_resolve gave for the
# same <work-dir>. <for> is settings (memory_override: its lines exactly as
# before) or runner (runner_folder_checked: four lines name what the runner
# keeps there instead of the settings file). <win> is 1 where the folder is also
# walked as a drive path, <drive-dir> being that spelling. The first check, that
# work_dir_resolve was given this <work-dir>, is a programming guard no control
# holds: on Linux the spelled and resolved paths are equal. Returns 1, with the
# reason in <log>, when the pass must not start.
work_dir_checks() {
  local root="$1" log="$4" for="$5" win="$6" arg="$7/x" work="${WORK_DIR_REAL-}" tp="${WORK_DIR_ABOVE-}" pu="${WORK_DIR_UNREACHED-}" p q up nm nw
  if [ "${WORK_DIR_GIVEN-}" != "$3" ]; then
    printf '[%s] ERROR: the folder for the pass, %s, was checked without being resolved first (a programming error no control holds). Refusing to run.\n' "$(ts)" "$(shown_name "$3")" >> "$log"
    return 1
  fi
  # The lines below name the folder as the runner made it (nm) or as the checks
  # see it (nw), with each C0 control character and DEL in its name shown as ?.
  nm="$(shown_name "$3")"
  nw="$(shown_name "$work")"
  # A spelling with .. or a part ending in a dot, which git on Windows can read
  # as another folder: the runners refuse it before their first git call, and
  # this refuses it for any other caller.
  temp_dir_spelling_ok "$3" "$log" || return 1
  # The file can name hooks Claude Code runs, so its folder must pass the state
  # directory's checks. On Windows they run under a UTF-8 locale, as the
  # conversions above do: under C, cygpath cut the vault's path and the folder's
  # at a folder above both named outside the ANSI code page, a profile folder
  # among them, and the folder looked as if it lay inside the vault. The check
  # never makes the folder: the runner made it before the "before" snapshot,
  # which it holds, so a folder that is not there now may have taken the
  # snapshot with it, and the fence would compare the pass with nothing.
  case "$RUNNER_UNAME" in
    MINGW*|MSYS*|CYGWIN*) up="$( LC_ALL=C.UTF-8; export LC_ALL; state_dir_ready "$work" "$root" nocreate )" ;;
    *) up="$(state_dir_ready "$work" "$root" nocreate)" ;;
  esac
  p=$?
  # Code 9 says the folder is not there as the checks spell it, which is so for
  # three causes, and each gets its own line, naming the folder as the runner
  # made it. Where the folder above is not there, or, off Windows, could not be
  # entered, the checks cannot see the folder at all.
  if [ "$p" -eq 9 ] && [ -n "$pu" ]; then
    [ "$for" = runner ] && { printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, cannot be reached: this account cannot enter the folder above it, or that folder is not there, so the checks cannot see the folder the runner made. Give this account back its access to that folder, or point TMPDIR at a folder outside the vault that this account can enter and only it can change (on Windows, leave it unset and schedule the task as your own account). Refusing to run.\n' "$(ts)" "$nm" >> "$log"; return 1; }
    printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, cannot be reached: this account cannot enter the folder above it, or that folder is not there, so the checks cannot see the folder the runner made. If that folder was removed, the pass'"'"'s snapshot went with it: find what removed it. Otherwise give this account back its access to that folder, or point TMPDIR at a folder outside the vault that this account can enter and only it can change (on Windows, leave it unset and schedule the task as your own account). Refusing to run.\n' "$(ts)" "$nm" >> "$log"
    return 1
  fi
  # The folder above was resolved above, where it could be entered, and the
  # folder's own name kept, so the path that check resolves it to must be the
  # same, or the folder is a link, or one above it changed in between, and the
  # file would go through another folder.
  [ "$p" -eq 0 ] && [ "$up" != "$work" ] && p=8
  # And the path the checks looked at must be the folder as given, compared by
  # file identity: where the folder as given is there and that path is not, or
  # where the checks answered for a path that is not it, whether they passed it
  # or refused it for a cause of its own, resolving the folder above led
  # elsewhere (a link above it changed between cd -P and pwd -P, or a folder's
  # name ends in a line break, which $(...) drops), and the file would go to
  # another folder, one someone else may have made, or the refusal would name it.
  # A refusal for a cause of its own keeps its own line where the folder above,
  # as resolved, is the folder above as given (tp): the two paths then name the
  # same entry, and -ef fails only where nothing is there to compare (a dangling
  # link, say). Where the checks passed (p=0) the line is the backstop's either
  # way, for a folder replaced in between, a race no control can stage. A folder
  # above at / is compared as /., not //., which Git Bash reads as a network path.
  if { [ "$p" -eq 9 ] && [ -d "$3" ]; } \
     || { [ "$p" -ne 9 ] && [ "$p" -ne 10 ] && ! [ "$work" -ef "$3" ] \
          && { [ "$p" -eq 0 ] || ! [ "${work%/*}/." -ef "${tp%/}/." ]; }; }; then
    [ "$for" = runner ] && { printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, is not the folder that resolving the folder above it led to: a folder above it changed while it was resolved, or a folder'"'"'s name ends in a line break, which the resolution drops, so the snapshots, the backup and git'"'"'s hooks folder would go to another folder. Refusing to run.\n' "$(ts)" "$nm" >> "$log"; return 1; }
    printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, is not the folder that resolving the folder above it led to: a folder above it changed while it was resolved, or a folder'"'"'s name ends in a line break, which the resolution drops, so the settings file would go to another folder. Refusing to run.\n' "$(ts)" "$nm" >> "$log"
    return 1
  fi
  if [ "$p" -eq 9 ]; then
    [ "$for" = runner ] && { printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, is not there as a folder, though the runner made it a moment ago, so the pass'"'"'s snapshot could not be kept there. Refusing to run.\n' "$(ts)" "$nm" >> "$log"; return 1; }
    printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, is not there as a folder, though the runner made it before the pass'"'"'s snapshot and keeps the snapshot in it, so the fence could not see what the pass changes. Refusing to run.\n' "$(ts)" "$nm" >> "$log"
    return 1
  fi
  if [ "$p" -eq 10 ]; then
    printf '[%s] ERROR: the vault, %s, cannot be resolved (this account cannot enter it, or it is not there), so whether the runner'"'"'s folder for the pass lies inside it cannot be checked. Refusing to run.\n' "$(ts)" "$(shown_name "$root")" >> "$log"
    return 1
  fi
  # The state directory's check of the vault compares the two paths by name, and
  # on Windows and macOS a letter outside ASCII in another case or an 8.3 name
  # spells the same folder another way, and on every platform path_key gives a
  # vault at a drive or file-system root a trailing slash the name never
  # matches, so neither the folder nor any folder above it may be the vault
  # itself, walked as Git Bash spells it and, on Windows, as a drive path, since
  # a folder under Git Bash's /tmp mount, where pwd -P keeps that spelling,
  # walks up to / and not to the drive. A subst or mapped drive, or a mount,
  # whose root lies inside the vault is not seen (reasoned). A walk answers 0
  # (under) or 1 (not under); any other status is no answer, so it refuses
  # rather than pass as "not under".
  if [ "$p" -eq 0 ]; then
    path_under_by_identity "$work" "$root"
    q=$?
    if [ "$q" -eq 1 ] && [ "$win" = 1 ]; then
      path_under_by_identity "${arg%/*}" "$root"
      q=$?
    fi
    case "$q" in
      0) p=4 ;;
      1) ;;
      *)
        printf '[%s] ERROR: the walk that checks whether the runner'"'"'s folder for the pass, %s, lies inside the vault ended with status %s, which is not an answer, so the folder cannot be shown to lie outside the vault. Refusing to run.\n' "$(ts)" "$nw" "$q" >> "$log"
        return 1 ;;
    esac
  fi
  if [ "$p" -ne 0 ]; then
    [ "$for" = runner ] && { printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, %s, and the runner keeps the pass'"'"'s snapshots, its backup and git'"'"'s hooks folder there. Point TMPDIR at a folder outside the vault that only this account can change (on macOS Apple'"'"'s mktemp does not take TMPDIR), or, on Windows, leave it unset and schedule the task as your own account; if the vault holds the default temporary folder, as one at a drive root does, move the vault into a folder of its own, or point TMPDIR outside it. Refusing to run.\n' "$(ts)" "$nw" "$(state_dir_problem "$p")" >> "$log"; return 1; }
    printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, %s, and the memory override'"'"'s settings file there can name hooks Claude Code runs. Point TMPDIR at a folder outside the vault that only this account can change (on macOS Apple'"'"'s mktemp does not take TMPDIR), or, on Windows, leave it unset and schedule the task as your own account; if the vault holds the default temporary folder, as one at a drive root does, move the vault into a folder of its own, or point TMPDIR outside it. Refusing to run.\n' "$(ts)" "$nw" "$(state_dir_problem "$p")" >> "$log"
    return 1
  fi
  return 0
}

# runner_folder_checked <root> <state-dir> <folder> <log>
#
# The runner's own check of the folder mktemp -d made for the pass, in every
# runner and mode, right after runner_folder_ok and before the first git call:
# the same resolution and checks memory_override runs on it in claude mode
# (work_dir_resolve, work_dir_checks), so its owner, its permissions, that it is
# the folder mktemp made and that it lies outside the vault are checked whatever
# the mode, on the path git, the snapshots, the backup and the settings file then
# use. On Windows (the platform, or wherever a cygpath is found) the folder is
# also converted to a drive path, which must map back to it, and walked as one.
# Off Windows it must also be open to no other account (mode 0700, which mktemp
# -d gives it, measured on Linux and macOS), which the state directory's checks do not
# ask, since they accept a folder its group can write. On success
# RUNNER_FOLDER is the resolved path, which the runner uses from then on; the
# runner keeps its own spelling until then, so a refusal removes the folder by
# the name mktemp gave. Returns 1, with the reason in <log>, when the pass must
# not start.
runner_folder_checked() {
  local log="$4" win=0 dw= p nm nw
  unset RUNNER_FOLDER
  work_dir_resolve "$@"
  nm="$(shown_name "$3")"
  case "$RUNNER_UNAME" in MINGW*|MSYS*|CYGWIN*) win=1 ;; esac
  command -v cygpath >/dev/null 2>&1 && win=1
  if [ "$win" = 1 ]; then
    if ! dw="$(LC_ALL=C.UTF-8 cygpath -m "$WORK_DIR_REAL" 2>/dev/null)" || [ -z "$dw" ]; then
      printf '[%s] ERROR: cygpath could not convert the runner'"'"'s temporary folder, %s, to a drive path, so git could be handed another folder for its hooks. Refusing to run.\n' "$(ts)" "$nm" >> "$log"
      return 1
    fi
    case "$dw" in
      [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/*) ;;
      *)
        printf '[%s] ERROR: cygpath gave %s for the runner'"'"'s temporary folder, which is not a Windows drive path, so git could read it as another folder. Keep the temporary folder on a drive. Refusing to run.\n' "$(ts)" "$(shown_name "$dw")" >> "$log"
        return 1 ;;
    esac
    if ! [ "$(LC_ALL=C.UTF-8 cygpath -u "$dw" 2>/dev/null)" -ef "$WORK_DIR_REAL" ]; then
      printf '[%s] ERROR: cygpath turned the runner'"'"'s temporary folder, %s, into %s, which is not the same folder, so git could be handed another folder for its hooks. Refusing to run.\n' "$(ts)" "$nm" "$(shown_name "$dw")" >> "$log"
      return 1
    fi
  fi
  work_dir_checks "$1" "$2" "$3" "$4" runner "$win" "${dw:-$WORK_DIR_REAL}" || return 1
  case "$RUNNER_UNAME" in
    MINGW*|MSYS*|CYGWIN*) ;;
    *)
      nw="$(shown_name "$WORK_DIR_REAL")"
      if ! p="$(find "$WORK_DIR_REAL" -maxdepth 0 \( -perm -0001 -o -perm -0002 -o -perm -0004 -o -perm -0010 -o -perm -0020 -o -perm -0040 \) -print 2>/dev/null)"; then
        printf '[%s] ERROR: the check of the runner'"'"'s folder for the pass, %s, for permissions open to other accounts could not run (find failed), so the folder cannot be shown to be this account'"'"'s alone. Refusing to run.\n' "$(ts)" "$nw" >> "$log"
        return 1
      fi
      if [ -n "$p" ]; then
        printf '[%s] ERROR: the runner'"'"'s folder for the pass, %s, is open to other accounts (its mode is not 0700), and the runner keeps the pass'"'"'s snapshots, its backup and git'"'"'s hooks folder there. mktemp -d makes it 0700, so something changed it. Point TMPDIR at a folder outside the vault that only this account can change, or leave it unset. Refusing to run.\n' "$(ts)" "$nw" >> "$log"
        return 1
      fi ;;
  esac
  RUNNER_FOLDER="$WORK_DIR_REAL"
  return 0
}

# memory_override <root> <state-dir> <work-dir> <log>
#
# Claude mode only. Claude Code grants the agent's Write and Edit tools its
# memory folder: the one a settings file names as autoMemoryDirectory, or by
# default one under ~/.claude/projects. The default folder lies outside the
# vault, and so may a named one, so a write there would be outside the fence,
# and CLAUDE_CODE_DISABLE_AUTO_MEMORY does not withdraw the grant. The runner's
# own settings file, passed with --settings, points the memory folder at
# 90-auto-memory/.pass-agent/ inside the vault instead, where the fence sees a
# write. With it, a Write to a named folder (Claude Code 2.1.284, 2.1.285,
# 2.1.287, 2.1.289, 2.1.292, 2.1.295 and 2.1.296) and one to the default folder
# (2.1.285, 2.1.287, 2.1.289, 2.1.292, 2.1.295 and 2.1.296) were measured
# refused, on Windows only, for a vault on a drive path; other versions are
# unmeasured.
#
# The same file turns every hook off for the pass (disableAllHooks): those in
# the account's settings, those of enabled plugins and the vault's own, which
# otherwise run inside an unattended pass as the account, with a shell the
# agent's allowlist never sees. With the file, Claude Code 2.1.301 ran neither
# a probe folder's own hooks nor the plugins' and still loaded the instructions
# (without it, both ran, and a plugin's hook wrote a file outside the folder);
# hooks from managed settings are not turned off (measured 2026-09-15), and MCP
# servers and the commands settings name outside hooks still start.
#
# On Windows both paths are converted with cygpath under a UTF-8 locale: under
# the runners' LC_ALL=C it cuts a path at its first character outside the ANSI
# code page, which made the file name a folder outside the vault. Each converted
# path must be a drive path and name, converted back, the very folder or file it
# came from. A network path is refused: for a vault reached as //localhost/c$
# (the host's own administrative share) or //wsl.localhost, Claude Code 2.1.289
# and 2.1.292 ignored the file and kept granting the default folder; a share on
# another server is unmeasured.
#
# The checks refuse a pass the file would not protect: outside Git Bash where
# no cygpath is found, an agent binary that is a Windows program, which would
# read the POSIX paths as other folders; a converted path that names something
# else; a vault path the JSON would have to escape; a vault or settings-file
# path that does not come back unchanged from UTF-8 to UTF-16LE and back, which
# Claude Code could read as another folder; a 90-auto-memory or .pass-agent that
# is a link (the fence sees a folder link that was there before the pass only as
# a link, so writes through it would not be seen) or is not a folder; and a
# .pass-agent holding anything but a regular .DS_Store file with no other hard
# link, since anything else could be read into the pass as memory or let a write
# leave the vault; on Windows a <work-dir> spelled with .. or with a part that
# ends in a dot, which git there reads as text (temp_dir_spelling_ok, which the
# runners call first); a <work-dir> that is not there as a folder, that cannot be
# reached because a folder above it is not there or, off Windows, cannot be
# entered, that is not the folder resolving the folder above it led to, that
# fails the state directory's checks
# (state_dir_ready, under a UTF-8 locale on Windows), whose walk up gives no
# answer, or that lies inside the vault by file identity, walked as Git Bash
# spells it and, on Windows, as a drive path (a subst or mapped drive, or a
# mount, whose root lies inside the vault is not seen, reasoned); a vault that
# cannot be resolved; and a pass-settings.json, pass-settings.new or
# pass-settings.json.tmp.<pid> already in <work-dir>, which the write would go
# through (only names there at the check: one planted after it is still written
# through). The runner makes <work-dir> before the pass's "before" snapshot and
# keeps the snapshot there, so one that is not there may have taken the
# snapshot with it: it is refused, never made again. mktemp -d never makes a
# link, so a <work-dir> that is a link itself was put in its place: its own name
# is never resolved here, so the state directory's checks see whatever is there
# when they resolve it, and a link there, or one put above it after that folder
# was resolved, is not the path it resolves to (the comparison below; off
# Windows one in a folder every account can write is refused as such). So is a
# last part pwd -P spells another way (. or .., and on Windows an 8.3 name, which
# pwd -P expands; a letter in another case it keeps, so that spelling of the
# same folder passes, measured in Git Bash), which no runner passes. A link
# above it that is there all along is resolved and accepted (from 1.5.0 the
# runners resolve and check the folder themselves first, runner_folder_checked,
# and hand memory_override the resolved path, which the snapshots, the backup
# and git's hooks folder use too). A folder emptied,
# or removed and made again, by another process of this account, by root, or on
# Windows by any account
# that can change the temporary folder, is not seen: it is checked like the
# runner's own (off Windows a folder another account owns fails the owner
# check), nor, off Windows, is another folder of this account's moved into its
# place by an account that can rename entries in TMPDIR, nor one replaced once
# the checks have resolved it and before Claude Code has read the file, which is
# then written into, or read from, whatever took its place. Apart from removing
# the copy of the file an earlier build left in the state directory (below), the
# checks write nothing. They must run after that snapshot, so that anything
# planted after them is still a change the fence sees. <work-dir> is taken as
# the physical path (cd -P, then pwd -P) of the folder above it, as mktemp -d
# resolved it, and its own name, and must still be the folder as given, by file
# identity, so the conversions, the UTF-8 check, these checks and the write all
# see the folder mktemp made. Then the file is written as pass-settings.json in
# <work-dir>, the runner's own folder for the pass, and must read back byte for
# byte, because Claude Code reads an empty or invalid settings file as if there
# were none. The read-back,
# and the check that the converted settings path names that file, need the
# file, so a refusal at either leaves it in <work-dir>, which the runner removes
# with the folder. The state directory may be shared or take its parent's
# permissions, so a copy an earlier build left there is removed. On POSIX hosts
# the file is readable by this account only, in the folder mktemp -d made, which
# only it can enter; on Windows the temporary folder's permissions decide.
# AGENT_SETTINGS_FILE names it as Claude Code reads a path.
# .pass-agent itself is never created here. Returns 1, with the reason in <log>,
# when the pass must not start.
memory_override() {
  local root="$1" state="$2" work="$3" log="$4" vault="$1" file="$3/pass-settings.json" arg="$3/pass-settings.json"
  local dir="$1/90-auto-memory/.pass-agent" list line p h= up win=0 exe=0 pd pu= q nm nw tp=/
  # Set only on success below, so no value from the environment can stand in.
  unset AGENT_SETTINGS_FILE
  # The file is written, checked and handed to Claude Code through the folder's
  # resolved path, so a link, a .. or a relative part in TMPDIR's spelling cannot
  # be pointed at another folder after the checks below. Only the folder above it
  # is resolved here, and its own name kept, so a link put in its place before
  # the state directory's checks resolve it is refused there (code 8, or off
  # Windows code 5 in a folder every account can write). It is resolved
  # physically (cd -P), as mktemp -d resolved it when it made the folder: a
  # logical cd takes a .. after a link as text, and so named a folder mktemp
  # never made, or one of the same name someone else had made. A relative folder
  # above it is spelled ./ first, so one named - is not taken for $OLDPWD. A
  # folder above that cannot be entered leaves the path as given. Off Windows the
  # checks below then refuse it, with a line of their own; on Windows, where an
  # account may by default pass through a folder it cannot enter, they reach the
  # folder mktemp made and accept it (measured in Git Bash for a folder spelled
  # with no link).
  work_dir_resolve "$@"
  work="$WORK_DIR_REAL" tp="$WORK_DIR_ABOVE" pu="$WORK_DIR_UNREACHED"
  file="$work/pass-settings.json" arg="$work/pass-settings.json"
  # On Windows a path left in Git Bash form is read by Claude Code as a folder
  # under the drive root, so either the platform or cygpath picks this branch.
  # A stray cygpath elsewhere must then give paths that pass the checks below.
  case "$RUNNER_UNAME" in MINGW*|MSYS*|CYGWIN*) win=1 ;; esac
  command -v cygpath >/dev/null 2>&1 && win=1
  if [ "$win" = 0 ]; then
    # A Windows Claude Code started from WSL would read POSIX paths the same way.
    # WSL starts a Windows program by its header whatever it is called, so the
    # name is looked up as the runner will start it, and the file it resolves to,
    # through any link, is read: a Windows program starts with MZ. A name that
    # resolves to no file (a function, say) cannot be checked, and neither can a
    # file whose first bytes cannot be read, one this account may only start for
    # instance, which could still be started by its header, so both refuse. A
    # wrapper script that starts a Windows program is not recognised.
    p="$(command -v "${AGENT_BIN:-}" 2>/dev/null)" || p=
    case "$p" in */*) ;; *) p= ;; esac
    if [ -f "$p" ] && ! h="$(LC_ALL=C dd if="$p" bs=2 count=1 2>/dev/null)"; then p=; fi
    if [ -z "$p" ]; then
      printf '[%s] ERROR: Claude Code here (%s) is not a file the runner can check, so it could be a Windows program that would read the memory override'"'"'s paths as other folders. Refusing to run.\n' "$(ts)" "$(shown_name "${AGENT_BIN:-}")" >> "$log"
      return 1
    fi
    case "$p" in *.[eE][xX][eE]) exe=1 ;; esac
    if [ -f "$p" ] && [ "$h" = MZ ]; then exe=1; fi
    if [ "$exe" = 1 ]; then
      printf '[%s] ERROR: Claude Code here (%s) looks like a Windows program, but this runner is not running under Git Bash, so Claude Code would read the memory override'"'"'s paths as other folders. Run the .cmd runner on Windows instead. Refusing to run.\n' "$(ts)" "$(shown_name "$p")" >> "$log"
      return 1
    fi
  fi
  if [ "$win" = 1 ]; then
    vault="$(LC_ALL=C.UTF-8 cygpath -m "$root" 2>/dev/null)" && [ -n "$vault" ] \
      && arg="$(LC_ALL=C.UTF-8 cygpath -m "$file" 2>/dev/null)" && [ -n "$arg" ] || {
      printf '[%s] ERROR: cygpath could not convert a path for the memory override. Refusing to run.\n' "$(ts)" >> "$log"
      return 1
    }
    for p in "$vault" "$arg"; do
      case "$p" in
        [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz]:/*) ;;
        *)
          printf '[%s] ERROR: cygpath gave %s for a path of the memory override, which is not a Windows drive path, so Claude Code would read it as another folder, or ignore the override, as it does for a vault on a network path. Keep the vault and the temporary folder on a drive. Refusing to run.\n' "$(ts)" "$(shown_name "$p")" >> "$log"
          return 1 ;;
      esac
    done
    if ! [ "$(LC_ALL=C.UTF-8 cygpath -u "$vault" 2>/dev/null)" -ef "$root" ]; then
      printf '[%s] ERROR: cygpath turned %s into %s, which is not the same folder or file, so the memory override would name a path outside the vault. Refusing to run.\n' "$(ts)" "$(shown_name "$root")" "$(shown_name "$vault")" >> "$log"
      return 1
    fi
  fi
  case "$vault" in
    *'"'*|*\\*|*[[:cntrl:]]*)
      printf '[%s] ERROR: the vault'"'"'s path holds a character the settings file cannot carry (a double quote, a backslash or a control character), so Claude Code'"'"'s memory cannot be kept inside the vault. Rename the folder. Refusing to run.\n' "$(ts)" >> "$log"
      return 1 ;;
  esac
  # Only a path with a byte outside printable ASCII needs iconv to vouch for it.
  # The paths go to UTF-16LE and back and must come back byte for byte: glibc's
  # iconv passes code points above U+10FFFF and 5- and 6-byte forms through to
  # UTF-8 (2.43, measured), and macOS's takes them to UTF-16LE without an error
  # under the C locale the runners set (measured on CI). Valid UTF-8 always comes
  # back as it went in.
  case "$vault$arg" in
    *[![:print:]]*)
      p="$(printf '%s\n%s\n' "$vault" "$arg" | iconv -f UTF-8 -t UTF-16LE 2>/dev/null | iconv -f UTF-16LE -t UTF-8 2>/dev/null; printf x)"
      if [ "$p" != "$(printf '%s\n%s\nx' "$vault" "$arg")" ]; then
        printf '[%s] ERROR: the vault'"'"'s path or the settings file'"'"'s path in the temporary folder is not valid UTF-8, or iconv could not check it, so Claude Code could read the memory override as naming another folder. Rename the folder, or point TMPDIR at one with a plain name. Refusing to run.\n' "$(ts)" >> "$log"
        return 1
      fi ;;
  esac
  if [ -L "$root/90-auto-memory" ] || [ -L "$dir" ]; then
    printf '[%s] ERROR: the memory override folder is a link, so writes through it would leave the fence. 90-auto-memory and 90-auto-memory/.pass-agent must be plain folders, not symlinks or junctions. Refusing to run.\n' "$(ts)" >> "$log"
    return 1
  fi
  if { [ -e "$root/90-auto-memory" ] && [ ! -d "$root/90-auto-memory" ]; } || { [ -e "$dir" ] && [ ! -d "$dir" ]; }; then
    printf '[%s] ERROR: 90-auto-memory or 90-auto-memory/.pass-agent is not a folder, so the memory override folder cannot be made there. Make both plain folders. Refusing to run.\n' "$(ts)" >> "$log"
    return 1
  fi
  if [ -e "$dir" ]; then
    if ! list="$(ls -A "$dir" 2>/dev/null)" \
       || { [ -n "$list" ] && { [ "$list" != .DS_Store ] || [ ! -f "$dir/.DS_Store" ] || [ -L "$dir/.DS_Store" ] \
            || [ -z "$(find "$dir/.DS_Store" -links 1 2>/dev/null)" ]; }; }; then
      printf '[%s] ERROR: the memory override folder already held a file, or could not be listed. 90-auto-memory/.pass-agent/ must be empty, apart from a plain .DS_Store file (not a link, no other hard link), because what it holds could be read into the pass as memory. Remove it. Refusing to run.\n' "$(ts)" >> "$log"
      return 1
    fi
  fi
  work_dir_checks "$1" "$2" "$3" "$4" settings "$win" "${arg%/*}" || return 1
  # Nothing reads a copy an earlier build left in the state directory.
  rm -f "$state/pass-settings.json" 2>/dev/null
  # The file is written through these names, and none of them is in the folder
  # the runner made for the pass before this write, so one already there was put
  # there by another process: a link would carry the write elsewhere, a folder
  # would take it in, and a FIFO would hold the pass. Only names there now are
  # seen; one planted after this check is still written through.
  for p in "$file" "$work/pass-settings.new" "$file.tmp.$$"; do
    if [ -e "$p" ] || [ -L "$p" ]; then
      printf '[%s] ERROR: %s was already there, and the memory override is written through it, so the write could go elsewhere or never end. Refusing to run.\n' "$(ts)" "$(shown_name "$p")" >> "$log"
      return 1
    fi
  done
  line="{\"autoMemoryDirectory\":\"$vault/90-auto-memory/.pass-agent\",\"disableAllHooks\":true}"
  # Readable by this account only on POSIX hosts, whatever the umask, because
  # Claude Code runs the hooks a settings file names.
  if ! ( umask 077 && printf '%s\n' "$line" > "$work/pass-settings.new" ) \
     || ! write_file_atomic "$file" "$work/pass-settings.new"; then
    printf '[%s] ERROR: could not write the memory override %s. Refusing to run.\n' "$(ts)" "$(shown_name "$file")" >> "$log"
    return 1
  fi
  if [ "$win" = 1 ] && ! [ "$(LC_ALL=C.UTF-8 cygpath -u "$arg" 2>/dev/null)" -ef "$file" ]; then
    printf '[%s] ERROR: cygpath turned %s into %s, which is not the same folder or file, so Claude Code would be handed another settings file. Refusing to run.\n' "$(ts)" "$(shown_name "$file")" "$(shown_name "$arg")" >> "$log"
    return 1
  fi
  if ! printf '%s\n' "$line" | cmp -s - "$file"; then
    printf '[%s] ERROR: the memory override %s does not hold what was written to it, or cmp could not compare it, and Claude Code reads an empty or invalid settings file as if there were none. Refusing to run.\n' "$(ts)" "$(shown_name "$file")" >> "$log"
    return 1
  fi
  AGENT_SETTINGS_FILE="$arg"
  return 0
}

# run_agent <timeout> <output-file> <agent-name> <task> <prompt-file-relative>
#
# Starts the agent chosen by agent_preflight under the watchdog, with
# AGENT_STALL_SECONDS as its stall threshold, AGENT_GAPS_FILE collecting its
# silent stretches, and AGENT_SESSION_ID as its session id and kill nonce. The
# prompt file path is RELATIVE to the vault root, which is the working
# directory: an absolute Git Bash path such as /c/Users/... would reach a
# Windows wrapper only if MSYS path conversion happened to rewrite it.
run_agent() {
  local timeout="$1" out="$2" agent="$3" task="$4" prompt_rel="$5"
  local stall="${AGENT_STALL_SECONDS:-0}" gaps="${AGENT_GAPS_FILE:-}" nonce="${AGENT_SESSION_ID:-}"
  # Set to 1 only once the agent was started, so RUN_RC is the agent's own
  # status. The refusals below set RUN_RC themselves, and agent_status_exit
  # must never remap a code the library chose.
  AGENT_RAN=0
  # Whether the agent cannot start at all: the binary is not there, or its #!
  # interpreter is missing. Decided here, before it starts, because after the
  # pass the wrapper could be a file the pass rewrote or deleted, and a pass
  # that deleted its wrapper and left with 127 would read as never found.
  # agent_status_exit reads it.
  AGENT_CANNOT_START=0
  if ! command -v -- "${AGENT_BIN:-}" >/dev/null 2>&1 || agent_interpreter_missing "${AGENT_BIN:-}"; then
    AGENT_CANNOT_START=1
  fi
  [ -n "$nonce" ] || nonce="$(new_uuid)"
  AGENT_SESSION_ID="$nonce"
  # Only a runner sets SNAP_SEALS, from snap_manifest, and one from an earlier
  # release never does, so it could not check its folder when the agent returns.
  # Such a pass, in either mode, fails here with a status and the reason in the
  # run output, before the agent starts.
  if [ -z "${SNAP_SEALS:-}" ]; then
    printf '[%s] ERROR: no record of the runner'"'"'s folder for the pass was taken before the agent started, so this runner and lib/runner-common.sh come from different releases. Take runner-common.sh, dream-pass.sh, promotion-pass.sh and vault-retention.sh together. Refusing to start the agent.\n' "$(ts)" >> "$out"
    RUN_RC=1
    RUN_TIMED_OUT=0
    RUN_STALLED=0
    RUN_KILL_FAILED=0
    RUN_KILL_REPORT=""
    return 0
  fi
  case "$AGENT_KIND" in
    claude)
      # Only memory_override sets AGENT_SETTINGS_FILE, and a runner from an earlier
      # release never calls it. Such a pass fails here with a status and the
      # reason in the run output, rather than under set -u after the in-flight
      # marker, which would leave the next pass a tripwire.
      if [ -z "${AGENT_SETTINGS_FILE:-}" ]; then
        printf '[%s] ERROR: no memory override was written for this pass, so this runner and lib/runner-common.sh come from different releases. Take runner-common.sh, dream-pass.sh and promotion-pass.sh together. Refusing to start Claude Code.\n' "$(ts)" >> "$out"
        RUN_RC=1
        RUN_TIMED_OUT=0
        RUN_STALLED=0
        RUN_KILL_FAILED=0
        RUN_KILL_REPORT=""
        return 0
      fi
      # -p is REQUIRED. Without it, `claude --agent X` starts an INTERACTIVE
      # session; under a scheduler there is no TTY, so it either reads EOF and
      # exits 0 having done nothing, or waits on input that never arrives. Both
      # look like success to the scheduler, which is why each runner asserts an
      # artifact afterwards.
      #
      # Auto memory is switched off for the pass, so Claude Code does not write
      # memory files of its own. That does not withdraw the agent's tools' grant
      # to a memory folder outside the vault. The --settings file memory_override
      # wrote does, by pointing the memory folder inside the fence (measured for
      # Write, on Windows only), and it turns every hook but managed ones off.
      #
      # Neither agent's allowlist names a tool that runs commands. --disallowedTools
      # denies Bash, PowerShell (which Claude Code offers on Windows) and Monitor
      # (which runs a command in the background) again on the command line, so a
      # definition edited to add one still gets no shell. Claude Code accepts a
      # name it does not offer, so the same list works on every platform. It
      # comes last because it takes a list, which would otherwise swallow the
      # prompt.
      #
      # The stream flags make progress visible to the watchdog. Claude Code
      # 2.1.272 refuses stream-json under -p without --verbose. The session id is
      # chosen here, so it is known even when the stream never names it, and it
      # is on the command line where the Windows stop can find the process.
      export CLAUDE_CODE_DISABLE_AUTO_MEMORY=1
      RUN_STALL_SECONDS="$stall" RUN_GAPS_FILE="$gaps" RUN_NONCE="$nonce" run_with_watchdog "$timeout" "$out" \
        "$AGENT_BIN" -p "$task" --agent "$agent" --permission-mode acceptEdits \
        --output-format stream-json --verbose --include-partial-messages --session-id "$nonce" \
        --settings "$AGENT_SETTINGS_FILE" --disallowedTools Bash PowerShell Monitor
      AGENT_RAN=1
      ;;
    command)
      # The wrapper gets the nonce in its environment. Only a process that puts
      # it on its own command line can be found by the Windows sweep.
      VAULT_RUN_NONCE="$nonce" RUN_STALL_SECONDS="$stall" RUN_GAPS_FILE="$gaps" RUN_NONCE="$nonce" \
        run_with_watchdog "$timeout" "$out" "$AGENT_BIN" "$prompt_rel"
      AGENT_RAN=1
      ;;
    *)
      # agent_preflight rejects any other kind first. Set the globals anyway,
      # so a future caller that skips it fails with a status, not set -u.
      RUN_RC=64
      RUN_TIMED_OUT=0
      RUN_STALLED=0
      RUN_KILL_FAILED=0
      RUN_KILL_REPORT=""
      ;;
  esac
}

# The codes the dream and promotion runners return for themselves, from the
# exit-code table in each one's header. An agent or wrapper that left with one
# of them would read as the runner saying that thing (78 a tripwire nobody set,
# 75 a lock nobody held), so agent_status_exit sends it out as 79. 1 is left out
# on purpose: claude -p and most wrappers leave with 1 for any failure, so
# mapping it would change the code of the commonest failed pass, and the log's
# "exited with code" line already says the status was the agent's. 79 itself is
# in the list, so an agent that leaves with 79 gets the same AGENT-STATUS line
# and cannot pass for a remapped code.
AGENT_RESERVED_STATUSES="2 3 4 5 64 70 75 78 79 124 125 126 127 129 130 143"

# agent_interpreter_missing <bin>
# Returns 0 only when <bin> cannot start because its #! line names something
# that is not there, in one of two shapes: an absolute interpreter that is not
# an executable file, or /usr/bin/env or /bin/env followed by a plain command
# name that is not on PATH. bash 5.2 gives 127 for the first ("cannot execute: required
# file not found"; 5.3 and 3.2 give 126) and env gives 127 for the second, and
# neither code means the agent ran. Returns 1 for everything else, including
# what it cannot read or parse (a relative interpreter, an env other than
# /usr/bin/env or /bin/env, an env option such as -S, an assignment, a path, a
# line of 127 bytes or more, which kernels before Linux 5.1 cut there, and a
# line holding a NUL, which read drops where the kernel stops), so a 127 it
# cannot explain stays the agent's. A line holding a CR is never taken as
# proof: Git Bash strips the CR and starts the wrapper, where Linux and macOS
# do not. type -P rather than command -v, so a shell function of this
# library's does not count as the command env would look for. Read just
# before the launch, so an interpreter that appears in between is the one
# race left, and a pass cannot make it happen.
agent_interpreter_missing() {
  local p line interp word nul
  p="$(command -v -- "$1" 2>/dev/null)" || return 1
  case "$p" in /*) ;; *) return 1 ;; esac
  [ -f "$p" ] && [ -r "$p" ] || return 1
  line=''
  IFS= read -r -n 256 line 2>/dev/null < "$p"
  # Bytes, as the kernel counts them, under the runners' LC_ALL=C.
  [ "${#line}" -lt 127 ] || return 1
  case "$line" in '#!'*) ;; *) return 1 ;; esac
  case "$line" in *$'\r'*) return 1 ;; esac
  nul="$(head -c 256 -- "$p" 2>/dev/null | head -n 1 | tr -dc '\000' | wc -c | tr -d ' ')"
  [ "$nul" = 0 ] || return 1
  line="${line#??}"
  line="${line#"${line%%[! 	]*}"}"
  interp="${line%%[ 	]*}"
  case "$interp" in /*) ;; *) return 1 ;; esac
  [ -f "$interp" ] && [ -x "$interp" ] || return 0
  case "$interp" in /usr/bin/env|/bin/env) ;; *) return 1 ;; esac
  line="${line#"$interp"}"
  line="${line#"${line%%[! 	]*}"}"
  word="${line%%[ 	]*}"
  case "$word" in ''|-*|*=*|*/*) return 1 ;; esac
  type -P "$word" >/dev/null 2>&1 && return 1
  return 0
}

# agent_status_exit <agent-name> <log>
# Returns the code a runner leaves with when the agent returned RUN_RC, which
# is not 0: 79, with an AGENT-STATUS line in <log>, when RUN_RC is a reserved
# code and the agent really ran (AGENT_RAN, set by run_agent), and RUN_RC
# otherwise. A status run_agent set itself, before any agent started, is never
# remapped.
agent_status_exit() {
  local agent="$1" log="$2" c
  # 127 from a binary that was gone when run_agent came to start it, or from
  # one whose #! interpreter is missing (run_agent's AGENT_CANNOT_START), is the
  # shell's or env's, not the agent's, and keeps its own meaning: not found.
  # 126 from one that cannot be started (a file without its exec bit, a folder,
  # an interpreter that is missing or not executable; each of them, measured on
  # WSL bash 5.3.9 and Git Bash 5.3.15, sets AGENT_CANNOT_START) keeps its own
  # meaning the same way: cannot execute. Any other 126 or 127 is the agent's
  # and is remapped below (126 from 1.7.5). Known limit: a binary built for
  # another machine passes command -v and gives 126 (exec format error), so it
  # reads as the agent's own 126; the run log keeps the shell's message.
  if { [ "$RUN_RC" = 127 ] || [ "$RUN_RC" = 126 ]; } && [ "${AGENT_CANNOT_START:-0}" = 1 ]; then
    return "$RUN_RC"
  fi
  if [ "${AGENT_RAN:-0}" = 1 ]; then
    for c in $AGENT_RESERVED_STATUSES; do
      if [ "$RUN_RC" = "$c" ]; then
        printf '[%s] AGENT-STATUS: %s left with %s, a code this runner uses for itself, so the pass exits 79 instead. The line above with its own status is the one to read.\n' "$(ts)" "$agent" "$RUN_RC" >> "$log"
        return 79
      fi
    done
  fi
  return "$RUN_RC"
}

# The dream and promotion runners' exit and signal handlers (1.7.5; until then
# each runner held its own copy, identical but for the agent's name). They read
# the runner's state from its globals (CONTAINMENT_CHECKED, INFLIGHT, SNAP_DIR,
# SNAP_KEEP, ...) and RUNNER_AGENT, the agent's name. The names are new, so an
# older runner that sources this library keeps its own on_exit and on_signal,
# and a runner that finds these missing refuses to run (its library is older).
# The retention runner keeps its own handlers: no agent, no containment.

# record_result_usage <stream-file> <log>
# Logs how a claude-mode pass ended and what it used, from the stream's last
# result event: the subtype, the turns, the cost and the tokens by billing
# class. error_max_turns is what a --max-turns cap gives; an agent file's
# maxTurns does not cap a pass started with -p --agent (measured on Claude Code
# 2.1.336). The stream holds what the pass wrote, so each value keeps at most 40
# digits, dots, lower case letters and underscores, and cannot add a line.
# subtype and num_turns are read where they last occur, because in that version
# permission_denials comes before them and can hold a denied call's own keys. A
# version that moved them in front would let such a key log a wrong value.
record_result_usage() {
  local line
  line="$(LC_ALL=C awk '
    function val(s, key,    i, r) {
      i = index(s, "\"" key "\":")
      if (!i) return "?"
      r = substr(s, i + length(key) + 3)
      sub(/^"/, "", r)
      if (!match(r, /^[abcdefghijklmnopqrstuvwxyz0123456789_.]+/)) return "?"
      return substr(r, 1, RLENGTH > 40 ? 40 : RLENGTH)
    }
    function last_val(s, key,    i, v) {
      v = "?"
      while ((i = index(s, "\"" key "\":")) > 0) {
        s = substr(s, i)
        v = val(s, key)
        s = substr(s, length(key) + 4)
      }
      return v
    }
    index($0, "\"type\":\"result\"") { last = $0 }
    END {
      if (last == "") { print "no result event in the stream"; exit }
      i = index(last, "\"usage\":{")
      u = i ? substr(last, i) : ""
      printf "subtype=%s turns=%s cost_usd=%s input=%s cache_write=%s cache_read=%s output=%s\n", \
        last_val(last, "subtype"), last_val(last, "num_turns"), val(last, "total_cost_usd"), \
        val(u, "input_tokens"), val(u, "cache_creation_input_tokens"), \
        val(u, "cache_read_input_tokens"), val(u, "output_tokens")
    }' "$1" 2>/dev/null)"
  [ -n "$line" ] || line="could not read the stream"
  printf '[%s] USAGE: %s\n' "$(ts)" "$line" >> "$2"
}

# runner_record_session_once
# Records a claude-mode pass's session, once, however the pass ended, so a later
# capture of Claude Code sessions never takes a runner's pass for a person's
# work. The stream is read from the runner's private copy. What the pass used is
# logged with it, except while a signal handler runs, because that handler has a
# tripwire to write first and reading a long stream would hold it back.
runner_record_session_once() {
  [ "$SESSION_RECORDED" -eq 0 ] && [ -n "$AGENT_SESSION_ID" ] && [ "${AGENT_KIND:-}" = claude ] \
    && [ -n "$SNAP_DIR" ] && [ -f "$SNAP_DIR/run" ] || return 0
  SESSION_RECORDED=1
  record_runner_session "$STATE" "$RUNNER" "$SNAP_DIR/run" 0 "$AGENT_SESSION_ID" "$LOG"
  [ "${IN_ON_SIGNAL:-0}" -eq 1 ] || record_result_usage "$SNAP_DIR/run" "$LOG"
}

# On any exit: clear the in-flight marker only once containment has checked the
# pass, then remove the temporary directory. The pre-pass backup goes with the
# marker, unless a stop left a process that may have written after containment,
# because the owner needs the backup to review what it wrote.
runner_on_exit() {
  if [ "$CONTAINMENT_CHECKED" -eq 1 ]; then
    clear_inflight "$ROOT" "$STATE"
    if [ "$KILL_FAILED_MARKED" -eq 0 ]; then
      rm -f "$STATE/inflight-backup.tar" 2>/dev/null
    elif [ -s "$STATE/inflight-backup.tar" ]; then
      printf '[%s] The pre-pass backup is kept at %s for the review after KILL_FAILED.\n' "$(ts)" "$(shown_name "$STATE/inflight-backup.tar")" >> "$LOG"
    else
      printf '[%s] WARNING: there is no pre-pass backup at %s to review against after KILL_FAILED.\n' "$(ts)" "$(shown_name "$STATE/inflight-backup.tar")" >> "$LOG"
    fi
  fi
  # What a tripwire or stop report left when a signal cut it short.
  [ -n "${STATE:-}" ] && rm -f "$STATE/tripwire-body.$$" "$STATE/kill-report.$$" "$STATE/runner-tripwire.tmp.$$" "$STATE/$RUNNER.interrupted.run.tmp.$$" "$STATE/signal-stop.$$" "$STATE/signal-stop.$$.powershell" 2>/dev/null
  [ -n "${ROOT:-}" ] && rm -f "$ROOT/$TRIPWIRE_REL.tmp.$$" "$ROOT/$TRIPWIRE_REL.tmp.$$".* "$ROOT/$INFLIGHT_REL.tmp.$$".* 2>/dev/null
  [ -n "$SNAP_DIR" ] && [ "$SNAP_KEEP" -eq 0 ] && rm -rf "$SNAP_DIR"
  run_lock_release
}

# On INT, TERM or HUP: stop the agent, and if it had started, containment cannot be
# trusted to have run, so set the tripwire now rather than leave the vault to the
# next pass's baseline.
runner_on_signal() {
  # Bash runs a trap again when a second signal lands while the first one's
  # handler is running (measured), and the nested call would exit from inside
  # this one, part way through its tripwire. A hangup makes that routine: the
  # terminal and the shell that owned it can each send one. So a nested call
  # returns, and the first handler finishes with its own code. A flag rather
  # than trap '', because an ignored signal is inherited by every child started
  # after it.
  [ "${IN_ON_SIGNAL:-0}" -eq 1 ] && return 0
  IN_ON_SIGNAL=1
  local report=""
  # The whole tree, so a child of the agent or of a git step cannot keep writing
  # after the exit. RUN_PID is set while such a command runs, and while the
  # watchdog finishes stopping one that has ended (RUN_REAPED=1). It runs once the
  # private temporary directory has been made, whether or not it is still there,
  # and is recorded in the state directory, because a pass can remove that
  # directory or put a link in its place. A stop that may have left a
  # process marks the run lock. Before containment the tripwire below is set, so
  # the stop's report goes into it as well.
  if [ -n "${RUN_PID:-}" ] && [ -n "$SNAP_DIR" ]; then
    stop_tree "$RUN_PID" 2 "$STATE/signal-stop.$$" "${AGENT_SESSION_ID:-}" 1
    if grep -qE '^(alive|unknown)' "$STATE/signal-stop.$$" 2>/dev/null; then
      if [ "$INFLIGHT" -eq 1 ] && [ "$CONTAINMENT_CHECKED" -eq 0 ]; then
        report="$(cat "$STATE/signal-stop.$$")"
      else
        mark_kill_failed "$LOG" "$(cat "$STATE/signal-stop.$$")"
      fi
    fi
  fi
  # Before containment the pass may have put a link in place of the vault's log,
  # so the lines below go to the state directory then (log_outside_links). The
  # log is checked once the tree is stopped, so a pass cannot put the link there
  # after the check.
  if [ "$INFLIGHT" -eq 1 ] && [ "$CONTAINMENT_CHECKED" -eq 0 ]; then
    log_outside_links "$ROOT" "$STATE" "$RUNNER"
  fi
  runner_record_session_once
  # Before its output reached the run log, the pass's stream would go with the
  # temporary directory, so it is kept in the state directory, unless run or the
  # folder is a link, which the copy would follow to whatever it names.
  if [ "$RUN_LOG_APPENDED" -eq 0 ] && [ -n "$SNAP_DIR" ] && [ -f "$SNAP_DIR/run" ] \
     && [ ! -L "$SNAP_DIR/run" ] && [ ! -L "$SNAP_DIR" ]; then
    keep_run_output "$SNAP_DIR/run" "$STATE" "$RUNNER" "$LOG"
  fi
  if [ "$INFLIGHT" -eq 1 ] && [ "$CONTAINMENT_CHECKED" -eq 0 ]; then
    # A tripwire this run already set, by containment or by a stop's report,
    # stays as it is, with a note. tripwire_check made sure neither copy existed
    # when the run started, and the pass cannot write the state directory copy.
    if { [ "${CONTAINED:-0}" -eq 1 ] || [ -f "$STATE/$(basename "$TRIPWIRE_REL")" ]; } \
       && note_tripwire "$ROOT" "$STATE" "$LOG" "The runner was then interrupted by a signal, so its log may lack some of what is above."; then
      clear_inflight "$ROOT" "$STATE"
      printf '[%s] INTERRUPTED after the tripwire was set. The tripwire is kept.\n' "$(ts)" >> "$LOG"
    elif write_tripwire "$ROOT" "$STATE" "$RUNNER" \
         "the pass was interrupted by a signal before containment ran, so the vault's steering surfaces are unverified (the pre-pass backup is $STATE/inflight-backup.tar)" \
         "(none, because containment did not run)" /dev/null "" uncontained; then
      clear_inflight "$ROOT" "$STATE"
      printf '[%s] INTERRUPTED before containment. Tripwire set.\n' "$(ts)" >> "$LOG"
    else
      # With no tripwire the marker stays, so the next run still refuses.
      printf '[%s] TRIPWIRE-ERROR: interrupted before containment and no tripwire could be written. Treat the vault as unverified, and run no git command in it before the steering surfaces have been checked. The in-flight marker is kept.\n' "$(ts)" >> "$LOG"
    fi
  fi
  # A stop by the watchdog that may have left a process, and that the runner had
  # not reported yet, is reported now, so the lock is marked and the tripwire says
  # so. Before the run log is written that includes a result the watchdog has set
  # while run_agent had not returned, which is why the result is read only while
  # the agent's own run owns it, which AGENT_RUNNING records.
  if [ "$STOP_REPORT_PENDING" -eq 1 ]; then
    report="$AGENT_KILL_REPORT${report:+
$report}"
  elif [ "$AGENT_RUNNING" -eq 1 ] && [ "$RUN_LOG_APPENDED" -eq 0 ] && [ "${RUN_KILL_FAILED:-0}" -eq 1 ] && [ "$KILL_FAILED_MARKED" -eq 0 ]; then
    report="${RUN_KILL_REPORT:-}${report:+
$report}"
  fi
  if [ -n "$report" ]; then
    RUN_KILL_FAILED=1
    RUN_KILL_REPORT="$report"
    report_stop "$LOG" "$RUNNER_AGENT" "$ROOT" "$STATE" "$RUNNER"
  fi
  exit "$1"
}
