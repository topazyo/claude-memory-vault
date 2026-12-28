# Adds up the parts of a sharded control suite run, for ci.yml. POSIX awk only.
#
#   REQUIRED='<ids>' SECTIONS='<sections>' awk -f suite-parts.awk
#
# Reads one line per part, as the Control suite step writes it:
#   <i>/<n> <passed> <closing> <section,section,...> [<required id that ran> ...]
# <closing> counts the checks every part repeats, which are added once. Exits 1,
# naming what is wrong, unless all n parts are there once each, they hold every
# section once and no other, and every id in REQUIRED ran in one of them.
function wrong(msg) { print "::error title=The parts of the control suite do not add up::" msg; bad = 1 }
/^[ \t\r]*$/ { next }
{
  sub(/\r$/, "")
  if ($1 !~ /^[1-9][0-9]*\/[1-9][0-9]*$/ || $2 !~ /^[1-9][0-9]*$/ || $3 !~ /^[0-9]+$/ || $4 !~ /^[a-z-]+(,[a-z-]+)*$/) {
    wrong("unreadable part: " substr($0, 1, 120)); next
  }
  split($1, p, "/")
  if (n && p[2] != n) wrong("part " $1 " is not one of " n)
  n = p[2]
  if ($1 in seen) wrong("part " $1 " is there twice")
  seen[$1] = 1
  total += $2 - $3; closing = $3
  k = split($4, s, ",")
  for (i = 1; i <= k; i++) held[s[i]]++
  for (i = 5; i <= NF; i++) ran[$i] = 1
}
END {
  if (!n) wrong("no part reported anything")
  for (i = 1; i <= n; i++) if (!((i "/" n) in seen)) wrong("part " i "/" n " reported nothing")
  k = split(ENVIRON["SECTIONS"], want, " ")
  if (!k) wrong("the list of sections could not be read from run-tests.sh")
  for (i = 1; i <= k; i++) {
    if (held[want[i]] != 1) wrong("section " want[i] " ran in " held[want[i]] + 0 " parts, not one")
    delete held[want[i]]
  }
  for (x in held) wrong("a part ran " x ", which is not a section of the suite")
  r = split(ENVIRON["REQUIRED"], id, " ")
  for (i = 1; i <= r; i++) if (!(id[i] in ran)) wrong("required control " id[i] " ran in no part")
  if (bad) exit 1
  print total + closing " passed, 0 failed in " n " parts, over " k " sections, with " r " required control(s) run"
}
