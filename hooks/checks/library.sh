#!/bin/bash
# THE HELPER LIBRARY of the hook check suite. check-hooks.sh sources it, from
# its own directory and never from one CHECK_HOOKS_DIR names: this is part of
# the suite that runs, not of the hooks it judges.
#
# WHAT BELONGS HERE: a function with callers in more than one file of the
# suite. It counts calling files, not sections: each issue file is one caller
# and so is the end-of-run file, and so is the driver's prelude. While a caller
# is still in the unsplit file, each section of that file counts as a caller of
# its own, which is what gives the rule a meaning before any issue file holds
# the section that calls. A call made from inside a function here counts for
# every caller of that function, so `record` is here because `pass` is. A
# helper with one caller stays beside that caller, and comes here when a second
# one appears; two sections of one issue file are one caller, because only one
# issue's work edits them. The #204 section in the unsplit file derives the set
# from the code and fails on a function on the wrong side, in either
# direction. Why it counts files and not sections is
# docs/adr/0004-check-suite-split-by-issue.md.
#
# WHAT IT DOES: it defines functions and nothing else. Sourcing it runs no
# check, prints nothing and records nothing; the variables its functions read
# -- $LEDGER, $REQ, $RAN, $HOOKS, $FIXTURES, $SUITE_DIR, $SUITE_DECLARED,
# $SUITE_PINNED, $SUITE_SLICES, $SUITE_LIBRARY, $SUITE_LAST, $SUITE_UNCHOSEN, $SUITE_PARTIAL, $SUITE_PARTIAL_AT_HEAD and the
# cheap shared inputs -- are set by check-hooks.sh, before the call that reads
# them. A shared fixture that is built, rather than set, is built by a
# `build_` function here, when a file asks for it with `needs` (AG-310).
#
# THE COMMENTS MOVED HERE WITH THEIR FUNCTIONS, and they kept the positional
# words they were written with. "Above", "below", "the foot of this suite" and
# "this file" in a function's comment mean the suite as one text, its files in
# the order the driver sources them, around where that function stood.

# EVERY RESULT IS RECORDED, WITH THE REQUIREMENTS IT ESTABLISHES. Issue #104.
# Nothing connected the requirements in requirements.md to the checks meant to
# verify them, so "is this requirement verified?" had no answer short of reading
# this file, and a requirement no check names was invisible. Each check now
# carries the IDs it establishes, and the suite reads them back at its foot: an
# active requirement with no covering check fails it, and --matrix prints every
# ID with its checks and their results.
#
# A tag is the value of REQ when a check prints its result, set by `req` and
# cleared by `section`, so a new section cannot inherit the tags of the one above
# it: a check written under a fresh heading with no `req` is untagged, and an
# untagged check fails. The association is made at runtime, by the one call that
# prints the result, rather than by a comment nothing reads (#103 Q2).
#
# `pass` and `fail` are that call, and nothing else prints a result: the #104
# section derives that from this suite's text. Each takes the direction of the check,
# which requirements.md defines -- refuse for a BLOCK or a refusal's message,
# permit for an ALLOW, static for a check that reads no verdict -- because a
# requirement is covered by a refusing and a permitting check, not by a count.
#
# A result printed by a subshell is not recorded. The #98 self-test drives each
# helper inside one, against hooks built to crash, and what it asserts is the
# helper's own result, which is recorded where it prints; the helper's inner
# line is about a fixture and establishes nothing. The limit, named: a real check
# run inside a subshell would print and go uncounted, so it would neither cover
# its tags nor be refused for having none.
record() {  # record <refuse|permit|static> <ok|FAIL> <label>
  [ -n "$LEDGER" ] && [ "$BASHPID" = "$$" ] || return 0
  printf '%s\t%s\t%s\t%s\n' "$REQ" "$1" "$2" "${3//$'\t'/ }" >> "$LEDGER"
}
pass() {  # pass <refuse|permit|static> <format> [arguments...] -- an ok line, recorded
  local dir="$1" fmt="$2" line
  shift 2
  printf -v line "$fmt" "$@"
  printf '  ok   %s\n' "$line"
  record "$dir" ok "${line%%$'\n'*}"
}
# A FAIL LINE MARKS ITS OWN DETAIL (#224). Every line of the message after the
# first is printed with `indent`, seven spaces, the width of `  FAIL `,
# whatever the line already starts with: a line at column 0 gets them, one that
# opens with spaces gets them added to its own, and a blank line is printed as
# the seven spaces alone. A message embeds a hook's stderr verbatim, and before
# #224 a line of it stood wherever the hook put it, so the log did not say which
# lines were a row's. The `check-hooks` job summary guessed, and took a
# library's stray stderr at column 0 as the detail of the failing row above it,
# and cut a stderr short at a blank line or at one opening `---`.
# .github/scripts/check_hooks_ci.py takes a failing row's detail by these seven
# spaces, as DETAIL_INDENT, and tests/test_check_hooks_ci.py runs this function
# into that parser, so the two spellings cannot drift apart with the tests
# green. The ledger records the first line, which the indent never reaches.
#
# LINEAR IN THE MESSAGE, AND WHY NO LINE OF IT IS CUT BY A PATTERN (#293). The
# indent was first written as `${line//$'\n'/$'\n'$indent}`, and under a UTF-8
# locale bash's substitution grows with the square of the message: one `fail`
# over a 10,000-line message of 580 KB took 6.8 s, against 0.06 s before #224.
# The second form cut the first line off with `${line%%$'\n'*}` and the rest
# with `${line#*$'\n'}`, and both strips grow with the square of the FIRST
# line, however few lines follow it: 887 ms of CPU for a 40,000-byte first
# line, against 55 ms at 10,000 (review of PR #285, round 3). So the whole
# message is read into an array by `mapfile`, element 0 is the first line and
# the rest are given the indent, which is linear in both shapes: 13 ms for a
# 40,000-byte first line and 15 ms at 160,000; 70 ms for 10,000 lines of 58
# bytes and 299 ms for 40,000. The here-string adds one newline and
# `mapfile -t` takes one off, so a message ending in a newline still ends in an
# indent-only line, and an empty message is one empty element, printed as
# `  FAIL ` alone, as the substitution printed both. `record`'s own tab
# substitution is #300's.
fail() {  # fail <refuse|permit|static> <format> [arguments...] -- a FAIL line, recorded
  local dir="$1" fmt="$2" line first indent='       '
  local -a rest
  shift 2
  printf -v line "$fmt" "$@"
  mapfile -t rest <<< "$line"
  first=${rest[0]}
  unset 'rest[0]'
  printf '  FAIL %s\n' "$first"
  if (( ${#rest[@]} )); then
    printf '%s\n' "${rest[@]/#/$indent}"
  fi
  FAILED=1
  record "$dir" FAIL "$first"
}
req() {  # req <ID>... -- the requirements the checks after this establish
  # Joined on a space whatever IFS the caller has: "$*" joins on its first
  # character, and a tag list joined on a colon is one tag no entry has (#223).
  local IFS=' '
  REQ="$*"
}
section() {  # section <heading> -- print it, and let no tag carry across it
  REQ=
  printf '%s\n' "$1"
  heading_mark "$1"
}
# Where a hook is, given what a check names: a bare filename is one of this
# repository's, an absolute path is a fixture copy of one. Written once because
# three helpers below asked it, and they answered it in three identical `case`
# statements until the load-contract section gave `says` its first fixture; five
# ask it now, `feed` and `feed_says` having come with #95.
#
# It resolves and nothing else. Which hook a check ran is recorded by `ran`
# below, and the two were one function until review of PR #169 separated them;
# see there for why resolving is not running.
hook_path() {  # hook_path <script|/absolute/hook>
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) printf '%s\n' "$HOOKS/$1" ;;
  esac
}
# ran <script|/absolute/hook> <exit status> -- a tagged check ran it, and it ran.
# #109's configuration section reads the record back and requires every hook
# settings.json registers to have been run by at least one tagged check.
#
# IT IS CALLED AFTER THE STATUS IS READ, never at path resolution, and review of
# PR #169 is why. `hook_path` recorded it, and a hook that is not there or is not
# executable resolves exactly as one that is: the path is built by string
# concatenation, nothing tests it, and bash reports 127 having run nothing. So a
# deleted or chmod-ed hook that every check still named would have printed
# `derived <hook> was run N times under a tag` -- a green row, under GH-109.4's
# tag, for a file that never started. The other checks of that hook would each
# have gone red, loudly, by the exit-status contract below; this row would have
# been the one place the suite said the opposite.
#
# So the status is the evidence, and only a status the hook itself can have
# produced counts: 0 or 2, the two that contract accepts as a verdict. Every
# other status FAILs the check that read it, and leaves this row saying the hook
# was never run, which is what happened. THE LIMIT: 0 and 2 are what a running
# hook exits with, not proof that one did -- 0 is also `true`, and a bash syntax
# error exits 2, the case the contract below already names. This says a tagged
# check ran the hook and got a verdict out of it, not that any check of it can
# fail. That is mutation's question.
#
# AND THE RUN HAS TO BE A CHECK'S, not the registration's. `every_hook` runs
# every hook settings.json registers under Bash, so its runs say nothing about
# whether anyone wrote a check for one; it is the only caller that does not
# record, and it says why where it runs them. Everything else here is named by
# the check that runs it.
#
# An absolute path is a fixture copy -- a hook with its library taken away, or
# one built to crash -- and is not the registered hook, so it is not recorded.
# The one exception is the session report, which reads the repository it sits in
# and so is only ever run as a copy placed in a fixture directory: `report_says`
# records a copy as the report only when `cmp -s` finds it byte-identical to
# $HOOKS/report-stale-branches.sh, so a modified copy is not recorded, under
# the report's name or any other (#187; until then the name was the whole
# test). `anc_report` runs a copy too and records nothing; see there for why.
#
# Written from a subshell as often as not -- `cap_timed` is called inside $( ),
# and the #98 self-test runs every helper in one -- so it appends to a file
# rather than setting a variable. An untagged run is not recorded: the #104
# section already fails the check, and it would cover nothing here either.

ran() {
  case "$1" in /*) return 0 ;; esac
  [ -n "$RAN" ] && [ -n "$REQ" ] || return 0
  [ "$2" = 0 ] || [ "$2" = 2 ] || return 0
  printf '%s\t%s\n' "$REQ" "$1" >> "$RAN"
}
# What a hook's exit status means, answered once for every helper that runs a
# hook and reads one: exit 0 is ALLOW, exit 2 is BLOCK, and anything else FAILs
# the check whatever it expected. The helpers that read a message -- `says` and
# its siblings, `feed_says` and `env_says` -- ask only for 2, because
# every one of their claims is about a refusal.
#
# Until #98 each helper read the status as one bit -- 2 was BLOCK and everything
# else ALLOW -- and `says_not` did not read it at all. So a hook that did not run
# passed every ALLOW-expecting check it was given, and every message a crashed
# hook's stderr happened not to contain: 127 for a hook, interpreter or tool that
# is not there, 1 for a `cd` into a fixture that is not there. Several fixture
# guards below carry their own account of one of those causes; this is the class.
# The #103 audit found every committed hook exiting only 0 or 2, and tightening
# the reading turned no check here red.
#
# The failure line carries the exit status and what the hook wrote to stderr,
# because FAIL alone names no cause and a crash is the case where the cause is the
# whole finding. The self-test at the foot of this suite drives every such helper
# with a hook that exits 1 and one that exits 127.
#
# One case this does not close, measured rather than reasoned: a bash syntax
# error exits 2, not 1, so a hook that does not parse reads as BLOCK and passes
# every BLOCK-expecting `check` against it. `says` is what separates the two,
# where a check has one beside it.
verdict() {  # verdict <want> <exit status> <stderr> <label>
  local want="$1" rc="$2" err="$3" label="$4" got dir
  case "$rc" in 0) got=ALLOW ;; 2) got=BLOCK ;; *) got=FAIL ;; esac
  case "$want" in BLOCK) dir=refuse ;; ALLOW) dir=permit ;; *) dir=static ;; esac
  if [ "$got" = "$want" ]; then
    pass "$dir" '%-5s %s' "$got" "$label"
  else
    fail "$dir" 'want=%s got=%s exit=%s  %s\n         stderr |%s|' \
      "$want" "$got" "$rc" "$label" "$err"
  fi
}
check() {  # check <script|/absolute/hook> <want> <label> <cmd>, run in $SUITE_DIR
  local script="$1" want="$2" label="$3" cmd="$4" rc err hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' | "$hook" 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  verdict "$want" "$rc" "$err" "$label"
}

# check, with the hook's working directory named rather than inherited. The
# hook is invoked by absolute path because it sources lib/ relative to $0.
check_in() {  # check_in <dir> <script|/absolute/hook> <want> <label> <cmd>
  local dir="$1" script="$2" want="$3" label="$4" cmd="$5" rc err hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
    | ( cd "$dir" && "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  verdict "$want" "$rc" "$err" "$label"
}

# A check whose verdict the #43 migration changed. Both verdicts are literals:
# `was` is what the file returned before it, `want` what it returns after, and
# the run prints both so the flip is visible rather than inferred. Reverting
# the migration fails exactly these, reporting got=<was>.
flip() {  # flip <dir> <script> <was> <want> <label> <cmd>
  check_in "$1" "$2" "$4" "$5 (was $3)" "$6"
}

# A check whose verdict is WRONG today, and whose right verdict is written down
# beside it. Issue #106's invariance families generate variants faster than the
# defects they find can be fixed, and #103's Q18 says what to do with one: file
# it, write the check at the correct verdict, and mark it a gap -- never declare
# it an exception, which is what silencing it would look like.
#
# Both verdicts are literals, as `flip`'s are, and the difference between the
# two helpers is which way the arrow points. `flip` records a verdict a change
# deliberately moved, correct on both sides of it. `gap` records one that is
# wrong now: `right` is what the hook should return and `today` what it does, so
# the run asserts `today` and says in its own line that it is not the answer. The
# issue closing turns exactly these red, with got equal to `right`, and the fix
# rewrites them as ordinary checks. That is the intended outcome and not a
# regression, in the manner of the accepted-gap sections above.
#
# It covers nothing. A gap's tags are the requirement its issue owns, which its
# entry marks `gap → #<n>`, so the #104 coverage check does not ask
# about it; and the direction it records is the one it actually reads, which is
# today's verdict, because a matrix saying a permitted command is refused
# somewhere would be this file lying in the permitting direction.
gap() {  # gap <dir> <script> <right> <today> <label> <cmd>
  check_in "$1" "$2" "$4" "$5 [gap: $3 is the right verdict, $4 is today's]" "$6"
}

# Which refusal fired, not just that one did. no-commit-to-main.sh is kept
# beside a hook that would refuse most of the same commands only because its
# message names main and says why main is closed; nothing above can tell the
# three messages apart, so a change routing every path through one of them
# would leave the suite green and the file pointless.
# Both take a fixture path through hook_path, as check_in does: the load-contract
# section at the foot of this suite drives copies of a hook that sit outside
# $HOOKS, and which refusal one of those gives is the claim there. says_not has no
# such caller today and resolves one anyway, because the pair diverging is how the
# next reader learns the wrong rule about which of the two can be pointed at a
# fixture.
# Both FAIL unless the hook refused, with exit 2: see `verdict`. A crashed hook's
# stderr is not a refusal, and it passed `says_not` whenever it lacked the fragment.
says() {  # says <dir> <script|/absolute/hook> <fragment> <label> <cmd>
  local dir="$1" script="$2" want="$3" label="$4" cmd="$5" err rc hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
        | ( cd "$dir" && "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  if [ "$rc" != 2 ]; then
    fail refuse '%s\n         wanted a refusal saying |%s|, got exit=%s\n         stderr |%s|' \
      "$label" "$want" "$rc" "$err"
    return
  fi
  case "$err" in
    *"$want"*) pass refuse 'says  %s' "$label" ;;
    *) fail refuse '%s\n         wanted the refusal to say |%s|\n         it said |%s|' \
         "$label" "$want" "$err" ;;
  esac
}

# The other half of says: a refusal that must not say something. The fallback
# detector cannot tell a merged branch from one cut before the dev branch moved,
# so a message claiming a merge there would be a claim the hook cannot support.
# Nothing above can catch a message saying too much.
# The third of the family: a refusal that must BEGIN with something. `says` and
# `says_not` both ask about containment, which is the right question for a tail
# -- an arm's own sentence can sit anywhere in its message and still be the thing
# that tells the arm from its neighbours. It is the wrong question for an
# opening. Sixteen rows below are labelled "opens with the rule", and until the
# third review of PR #169 every one of them passed for a message carrying the
# rule ANYWHERE, including appended after the arm's tail -- which is the order
# #154 is filed about, at the other constant. The mutation behind them deletes
# the constant, so it proved the deletion and never the order its own id claims.
#
# Position is all that separates this from `says`, so it reads the exit status
# the same way and is driven by the same self-test list.
says_first() {  # says_first <dir> <script|/absolute/hook> <opening> <label> <cmd>
  local dir="$1" script="$2" want="$3" label="$4" cmd="$5" err rc hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
        | ( cd "$dir" && "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  if [ "$rc" != 2 ]; then
    fail refuse '%s\n         wanted a refusal opening with |%s|, got exit=%s\n         stderr |%s|' \
      "$label" "$want" "$rc" "$err"
    return
  fi
  case "$err" in
    "$want"*) pass refuse 'says  %s' "$label" ;;
    *"$want"*) fail refuse '%s\n         the refusal says |%s| but does not open with it\n         it said |%s|' \
         "$label" "$want" "$err" ;;
    *) fail refuse '%s\n         wanted the refusal to open with |%s|\n         it said |%s|' \
         "$label" "$want" "$err" ;;
  esac
}
says_not() {  # says_not <dir> <script|/absolute/hook> <fragment> <label> <cmd>
  local dir="$1" script="$2" unwanted="$3" label="$4" cmd="$5" err rc hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
        | ( cd "$dir" && "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  if [ "$rc" != 2 ]; then
    fail refuse '%s\n         wanted a refusal not saying |%s|, got exit=%s\n         stderr |%s|' \
      "$label" "$unwanted" "$rc" "$err"
    return
  fi
  case "$err" in
    *"$unwanted"*) fail refuse '%s\n         the refusal must not say |%s|\n         it said |%s|' \
         "$label" "$unwanted" "$err" ;;
    *) pass refuse 'says  %s' "$label" ;;
  esac
}
# The fourth: a refusal that is <message> and nothing else, compared for
# equality. `says`, `says_first` and `says_not` ask about a fragment, and no
# pair of them can say "nothing else": #164's first version pinned a message as
# `says_first` on it plus `says_not` on it with a space after, and a second
# `echo >&2` after the arm's own -- a newline, not a space -- passed both,
# carrying a push remedy back into the message those rows called whole. Found
# by review of PR #291, with that mutant. Hook stderr captured through $( )
# loses its trailing newlines and nothing else, so equality needs no allowance.
says_exactly() {  # says_exactly <dir> <script|/absolute/hook> <message> <label> <cmd>
  local dir="$1" script="$2" want="$3" label="$4" cmd="$5" err rc hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
        | ( cd "$dir" && "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  if [ "$rc" != 2 ]; then
    fail refuse '%s\n         wanted a refusal saying exactly |%s|, got exit=%s\n         stderr |%s|' \
      "$label" "$want" "$rc" "$err"
    return
  fi
  case "$err" in
    "$want") pass refuse 'says  %s' "$label" ;;
    "$want"*) fail refuse '%s\n         the refusal says |%s| and then more\n         it said |%s|' \
         "$label" "$want" "$err" ;;
    *) fail refuse '%s\n         wanted the refusal to say exactly |%s|\n         it said |%s|' \
         "$label" "$want" "$err" ;;
  esac
}

# A property of a file rather than of a process. See the arming section at the
# foot of this suite for why one file in .claude/ needs this and the others do
# not. Fixed strings, not patterns: the expectation is the line as written.
# Comments are stripped before the search, and that is the whole point rather
# than a detail: `grep -qF` over raw file text matches a literal that has been
# commented OUT, so every one of these stayed green while the line it names did
# nothing. Found by review of PR #64, not by this suite. Comment-out-and-leave
# is how a shell script ordinarily gets edited, not a constructed evasion, so
# this is the permitting-direction defect these checks exist to catch, in the
# checks themselves. None of the literals below contains a `#`, so stripping
# from the first one is safe for them.
# THE FILE HAS TO BE NAMED ABSOLUTELY, asked of all three of these helpers by the
# one below. A relative name -- a bare `no-git-push.sh`, or a `$hook` holding
# one -- is read from this process's working directory, which is $SUITE_DIR, so
# under a $CHECK_HOOKS_DIR override the check reads this repository's own hooks
# and says nothing whatever about the copy under judgment. Sixty-nine calls were
# spelled that way, among them every pin that a hook does not source the library
# unguarded: a copy with the guard deleted printed ok for all of them, which is
# #84's defect with nothing at all watching for it. Bertan's review of PR #142.
#
# Asked here, at the moment the file is read, because that is the only question
# no spelling can hide from: the derivation in the #107 section reads this suite's
# text and cannot see through a variable, and it was a variable holding a bare
# name that the first version of this fix left behind.
absolute_or_fail() {  # absolute_or_fail <label> <file> -- 0 when absolute
  case "$2" in
    /*) return 0 ;;
    *) fail static '%s\n         %s is not an absolute path, so it is read from this suite'"'"'s own directory and not from the hooks under judgment' \
         "$1" "$2"
       return 1 ;;
  esac
}

armed() {  # armed <label> <file> <literal>
  absolute_or_fail "$1" "$2" || return
  if sed 's/[[:space:]]*#.*$//' "$2" 2>/dev/null | grep -qF -- "$3"; then
    pass static 'armed %s' "$1"
  else
    fail static '%s\n         expected %s to contain |%s|' "$1" "$2" "$3"
  fi
}

# A fixture guard rather than a check, and it stops the suite rather than
# failing one line. An unmade worktree makes ( cd "$dir" && hook ) return 1,
# which `verdict` FAILs; this names the cause once, where a column of FAILs would
# each blame its own check. Said once here rather than three times below.
need_worktree() {  # need_worktree <dir> <fixture name>
  [ -d "$1" ] && return 0
  echo "the $2 worktree was not created; the checks against it prove nothing" >&2
  exit 1
}

# `armed` strips a shell comment before it looks, so that commenting a line out
# can no longer satisfy a pin. That makes it a pin on code, and its header says
# so: none of its literals carries a `#`. Two kinds of file here are not code.
# Prose in a comment is the whole of what some pins assert -- an argument the
# other file points at, which lives nowhere but a comment -- and a markdown
# fixture opens its headings with the same character, so stripping erases the
# line rather than a trailing remark. Routed through `armed`, such a pin cannot
# pass: measured, not reasoned, on the boundary-section check that dev-05 is
# red on today. This reads the file as written, and the name says which.
#
# A COUNT ONLY FROM A FILE THAT WAS READ, for the reason `unarmed` gives below
# (#219). On a directory grep prints `0` and exits 2, so a `tok ... '0'` over
# this read an unread directory as a phrase said nowhere. So grep's status is
# asked: 0 and 1 are counts -- `grep -c` exits 1 when the count is zero, and
# that `0` is a real one -- and any other status prints a line naming it and
# the file, which no count equals. On a zero-byte file grep prints `0` and
# exits 1, and that `0` is a real count too, for the reason `unarmed` gives for
# passing one (#256).
prose_count() {  # prose_count <file> <literal> -- how many lines say it
  local n grep_status
  n=$(grep -cF -- "$2" "$1" 2>/dev/null)
  grep_status=$?
  case $grep_status in
    0|1) printf '%s\n' "$n" ;;
    *) printf 'unread: grep exited %s on %s\n' "$grep_status" "$1" ;;
  esac
}

written() {  # written <label> <file> <literal> -- the file as written, # and all
  absolute_or_fail "$1" "$2" || return
  if grep -qF -- "$3" "$2" 2>/dev/null; then
    pass static 'written %s' "$1"
  else
    fail static '%s\n         expected %s to still say |%s|' "$1" "$2" "$3"
  fi
}

# The absence has to be an absence IN a file that was read, so grep's exit
# status is what decides: 0 is the literal found, 1 is the file read and the
# literal not in it, and anything else is a file grep could not read, which
# fails and names the status and the file. Only 1 passes.
#
# AND 1 PASSES ON A ZERO-BYTE FILE, deliberately (#256). An empty file is read,
# and nothing is in it, so the absence is true; a `[ -s ]` question after the
# status would refuse that true absence. What it tells apart is a file with
# bytes from one without -- grep exits 1 on both when the literal is not there
# -- and whether a file has bytes is not what an absence pin asks (review of
# #256's branch). A file emptied by a failed write is a presence question, and
# a pin that must not read a truncation as evidence pairs its `unarmed` with a
# presence check. `lacks` is handed text and not a file, which is why it
# refuses an empty one and this does not.
#
# THE PRESENCE CHECKS, listed here and pointed to from elsewhere, so the list
# is written once: over a file, an `armed` or a `written` over the same file,
# which goes red, or a fixture guard that stops the suite when the file does
# not say what it must -- the report fixture's in unsplit.sh, ahead of its
# `unarmed` pins, is one; over text, a `holds` over the same text.
#
# It was an `else` after the grep, and that is the defect twice over. First a
# file that is not there: grep exits 2, which fell into the else arm and
# reported ok -- so every pin below would have passed for a file renamed or
# deleted away, which is the permitting direction and the same shape as the
# #84 defect these were added for. Found by review of that change, not by this
# suite. Its fix was a `[ ! -r ]` arm in front of the grep, and `[ -r ]` is
# true of a directory: grep exits 2 on one, `Is a directory`, the else arm
# read that as absent too, and a pin aimed at `$HOOKS/lib`, or at a directory
# spelled with a trailing `/`, printed ok having read nothing (#219, found by
# review of PR #216). So there is no readability test in front of the grep now:
# a test is a guess at what grep will manage, and the status is what it did.
#
# THE STATUS IS grep_status AND NOT rc, here and in `prose_count`, because the
# #98 self-test derives its list of hook-status readers from `rc=$?` and would
# then ask to drive these two against hooks that crash. They run no hook; what
# they read is grep's status, and #219's issue file drives them against a
# directory, a file that is not there and a readable file instead.
unarmed() {  # unarmed <label> <file> <literal>
  absolute_or_fail "$1" "$2" || return
  local grep_status
  grep -qF -- "$3" "$2" 2>/dev/null
  grep_status=$?
  case $grep_status in
    0) fail static '%s\n         %s must not contain |%s|' "$1" "$2" "$3" ;;
    1) pass static 'armed %s' "$1" ;;
    *) fail static '%s\n         grep exited %s on %s, so it was not read and the absence of |%s| is evidence of nothing' \
         "$1" "$grep_status" "$2" "$3" ;;
  esac
}

tok() {  # tok <label> <expected> <actual>
  if [ "$3" = "$2" ]; then
    pass static '%s' "$1"
  else
    fail static '%s\n         want |%s|\n         got  |%s|' "$1" "$2" "$3"
  fi
}

check_file() {  # check_file <script|/absolute/hook> <want> <label> <path relative to the repo>
  local script="$1" want="$2" label="$3" path="$4" rc err hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$path" | jq -Rs '{tool_name:"Edit",tool_input:{file_path:.}}' \
    | CLAUDE_PROJECT_DIR="$REPO_ROOT" "$hook" 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  verdict "$want" "$rc" "$err" "$label"
}

# feed and feed_says: a hook handed raw stdin rather than a command. Every
# helper above builds its payload with jq from a string, so none of them can hand
# a hook a tool call that is not JSON, or one whose field is not a string --
# which is the seam issue #95 is about, and its section at the foot of this suite
# is where these are mostly driven. The hook runs in $ON_DEV with
# CLAUDE_PROJECT_DIR naming this repository, so one helper serves the Bash hooks
# and the Edit hook alike, and PATH is an argument so that jq can be taken off it.
#
# Both read the exit status as every helper above does since #98, `feed` through
# `verdict` and `feed_says` as `says` does. That matters more here than anywhere.
# A hook that dies on malformed input exits 1 or 127, the harness treats that as a
# non-blocking error and runs the command, and a helper reading "not 2" as ALLOW
# would pass it as a permit nobody looks at twice.
#
# They were written for #95 with a reading of their own, and merged with #98's
# beside it rather than under it (#124): `feed` mapped the status itself and threw
# the hook's stderr away, so its failure line named no cause, and `feed_says` did
# not read the status at all, so a hook that crashed printing the fragment passed.
# That second shape is the one #98 removed from `says`.
feed() {  # feed <PATH> <script|/absolute/hook> <ALLOW|BLOCK> <label> <raw stdin>
  local path="$1" script="$2" want="$3" label="$4" payload="$5" rc err hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$payload" \
        | ( cd "$ON_DEV" && PATH="$path" CLAUDE_PROJECT_DIR="$REPO_ROOT" "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  verdict "$want" "$rc" "$err" "$label"
}
feed_says() {  # feed_says <PATH> <script|/absolute/hook> <fragment> <label> <raw stdin>
  local path="$1" script="$2" want="$3" label="$4" payload="$5" err rc hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$payload" \
        | ( cd "$ON_DEV" && PATH="$path" CLAUDE_PROJECT_DIR="$REPO_ROOT" "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  if [ "$rc" != 2 ]; then
    fail refuse '%s\n         wanted a refusal saying |%s|, got exit=%s\n         stderr |%s|' \
      "$label" "$want" "$rc" "$err"
    return
  fi
  case "$err" in
    *"$want"*) pass refuse 'says  %s' "$label" ;;
    *) fail refuse '%s\n         wanted the refusal to say |%s|\n         it said |%s|' \
         "$label" "$want" "$err" ;;
  esac
}

# env_feed, env_cmd, env_says and report_says: issue #108, where a hook's verdict
# is read against an ENVIRONMENT this suite built -- git off PATH, a directory
# that is no repository, a detached HEAD, no origin, no dev-NN ref or two. Every
# helper above fixes one half of that and leaves the other to the invoker:
# check_in names a directory and takes the suite's PATH, feed names a PATH and
# runs in $ON_DEV. These name both, which is what each row of #108's table needs.
# They were defined beside the others rather than in that section because the
# #98 self-test drives every helper that reads a hook's exit status, and a
# function defined after it had not been defined when it ran. Here, every one of
# them is defined before any section runs.
env_feed() {  # env_feed <dir> <PATH> <script|/absolute/hook> <ALLOW|BLOCK> <label> <raw stdin>
  local dir="$1" path="$2" script="$3" want="$4" label="$5" payload="$6" rc err hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$payload" \
        | ( cd "$dir" && PATH="$path" CLAUDE_PROJECT_DIR="$REPO_ROOT" "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  verdict "$want" "$rc" "$err" "$label"
}
# A lifecycle repository for the #108 dev-ref fixtures: a stale worktree branch
# at base and a merged one whose upstream is gone, under the origin/dev-NN refs
# given, each at base or at the tip. The unsplit file's #108 section says why
# the refs are placed so; here since #144's issue file built a fixture with it.
env_lifecycle() {  # env_lifecycle <dir> <ref at base>... -- with <ref at tip> last
  input_held "${BASH_SOURCE[1]##*/}" GE
  local dir="$1" base tip r
  git init -q -b main "$dir"
  git -C "$dir" remote add origin "$FIXTURES/unreachable-remote.git"
  git -C "$dir" $GE commit -q --allow-empty -m base
  base=$(git -C "$dir" rev-parse HEAD)
  git -C "$dir" $GE commit -q --allow-empty -m advance
  tip=$(git -C "$dir" rev-parse HEAD)
  shift
  for r in "$@"; do
    case "$r" in
      *:tip) git -C "$dir" update-ref "refs/remotes/origin/${r%:tip}" "$tip" ;;
      *) git -C "$dir" update-ref "refs/remotes/origin/${r%:base}" "$base" ;;
    esac
  done
  # ahead == 0, behind == 1 against any ref at the tip: the fallback detector's case.
  git -C "$dir" branch stale-branch "$base"
  git -C "$dir" worktree add -q "$dir/wt-stale" stale-branch
  # upstream configured, remote-tracking ref absent: the gone detector's case,
  # placed at the tip so the fallback cannot fire here and a refusal is the gone
  # detector's alone.
  git -C "$dir" branch gone-branch "$tip"
  git -C "$dir" config -f "$dir/.git/config" branch.gone-branch.remote origin
  git -C "$dir" config -f "$dir/.git/config" branch.gone-branch.merge refs/heads/gone-branch
  git -C "$dir" worktree add -q "$dir/wt-gone" gone-branch
}
# Here since #144's issue file became its second caller, beside the one it
# delegates to; a command where env_feed takes raw stdin.
env_cmd() {  # env_cmd <dir> <PATH> <script|/absolute/hook> <ALLOW|BLOCK> <label> <command>
  local dir="$1" path="$2" script="$3" want="$4" label="$5" cmd="$6"
  env_feed "$dir" "$path" "$script" "$want" "$label" \
    "$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}')"
}

env_says() {  # env_says <dir> <PATH> <script|/absolute/hook> <fragment> <label> <command>
  local dir="$1" path="$2" script="$3" want="$4" label="$5" cmd="$6" rc err hook
  hook=$(hook_path "$script")
  err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
        | ( cd "$dir" && PATH="$path" CLAUDE_PROJECT_DIR="$REPO_ROOT" "$hook" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  if [ "$rc" != 2 ]; then
    fail refuse '%s\n         wanted a refusal saying |%s|, got exit=%s\n         stderr |%s|' \
      "$label" "$want" "$rc" "$err"
    return
  fi
  case "$err" in
    *"$want"*) pass refuse 'says  %s' "$label" ;;
    *) fail refuse '%s\n         wanted the refusal to say |%s|\n         it said |%s|' \
         "$label" "$want" "$err" ;;
  esac
}
# The one helper here that runs no hook: report-stale-branches.sh is a
# SessionStart report, so what is asked of it is that it exited 0 AND said a
# literal -- #108's GH-108.9, where the failure it pins was a silent exit 0. Both
# halves are in one helper because either alone passes the thing the other
# catches: a report that says the right sentence and then exits 1 stops the
# session, and one that exits 0 having said nothing is the defect itself. The
# script is a parameter so that the #98 self-test can point it at a fixture; the
# section that uses it passes a copy of the file outside any repository. Its
# argument order is the family's -- the environment first, then what is run, then
# what is expected of it, then the label -- so that a reader moving between these
# helpers does not have to check.
#
# THE PROJECT IT IS HANDED is the script's grandparent: every copy the suite runs
# stands at <project>/.claude/hooks/, as clause-and-effect's file did, and is
# handed that project as CLAUDE_PROJECT_DIR, as Claude Code hands it. The file
# reads the project from that variable and not from where it stands (AG-1.6), so
# a caller may hand another: REPORT_PROJECT set names it, and set empty leaves
# the variable unset. The working directory stays the script's own directory,
# which is not the project, so a report that read it would be read wrong.
report_says() {  # report_says <PATH> <script> <literal> <label>
  local path="$1" script="$2" want="$3" label="$4" out rc project
  if [ "${REPORT_PROJECT+set}" = set ]; then
    project=$REPORT_PROJECT
  else
    project=$(cd "$(dirname "$script")/../.." && pwd)
  fi
  out=$( cd "$(dirname "$script")" \
         && if [ -n "$project" ]; then export CLAUDE_PROJECT_DIR="$project"; else unset CLAUDE_PROJECT_DIR; fi \
         && PATH="$path" bash "$script" 2>&1 )
  rc=$?
  # Recorded after the run, and under the registered name, since this helper
  # runs the script itself and does not call `hook_path`. See `ran`.
  #
  # THE BYTES ARE THE TEST, and not the name (#187). `ran` refuses an absolute
  # path because a fixture copy is not the registered hook; this steps around
  # that rule only for a script `cmp -s` finds byte-identical to
  # $HOOKS/report-stale-branches.sh. Until #187 the name alone was the test, on
  # an invariant nothing enforced; checks/GH-187.sh says what that cost, and why
  # no name test is kept beside the bytes.
  cmp -s "$script" "$HOOKS/report-stale-branches.sh" && ran report-stale-branches.sh "$rc"
  if [ "$rc" != 0 ]; then
    fail static '%s\n         a SessionStart report must exit=%s, got exit=%s\n         output |%s|' \
      "$label" 0 "$rc" "$out"
  elif [ "${out#*"$want"}" = "$out" ]; then
    fail static '%s\n         wanted the report to say |%s|\n         it said |%s|' "$label" "$want" "$out"
  else
    pass static 'report %s' "$label"
  fi
}

# every_hook: issue #109. One command through every hook named in $XH_HOOKS, in
# that order -- in #109's section the Bash hooks settings.json registers, and in
# the self-tests of #98 and #186 their fixtures -- and a pass only if the list
# names at least one and every one exits exactly 0, which is how the harness
# decides whether a command runs at all. Every helper above runs one hook; this is the
# one question none of them can ask. The #98 self-test drives it, and runs before
# #109's section does, which is why it was defined with the others.
#
# The failure line names every hook that did not exit 0, each with its status and
# its stderr in the spelling `verdict` uses, since the case it exists for is a
# second hook refusing what the first permits and the name is the whole finding.
# IT FAILS WHEN IT RUNS NO HOOK, which is #186. Without that, a list the loop
# consumed nothing from would leave `refused` empty and print `ok ALLOW by all`
# for a command no hook had judged -- recording permit-direction coverage for
# six requirements on nothing. The count is of the names the loop consumed and
# not a test of the string, because a list of blanks, whether spaces, tabs or
# newlines, is not empty and gives the loop no name all the same, which #186's
# triage measured. A name that is no hook is counted, and fails on its exit
# status instead, 127 for a path that is not there. It is a failing verdict and
# not an abort: one caller's empty list is that check's defect, not the run's.
# And it is in here, the consumer, because the guard that first answered it
# stood beside one producer, the derivation that reads settings.json, while
# `drive_helper` and `every_hook_of` set `XH_HOOKS` from elsewhere -- the first
# review of PR #169's finding at a second call site, filed by the sixth. That
# guard stays, naming its own cause.
every_hook() {  # every_hook <dir> <label> <cmd> -- permit, by every hook in $XH_HOOKS, of at least one
  local - dir="$1" label="$2" cmd="$3" hook rc err refused= runs=0 IFS=$' \t\n'
  # Set, and not held as `needs` holds it: an empty list is this function's own
  # failing verdict, below, which GH-186 drives.
  [[ -n ${XH_HOOKS+set} ]] || input_missing "${BASH_SOURCE[1]##*/}" XH_HOOKS 'is not set'
  # The list split on blanks, and not globbed, whatever the caller left (#223).
  set -f
  for hook in $XH_HOOKS; do
    runs=$((runs + 1))
    err=$(printf '%s' "$cmd" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
          | ( cd "$dir" && CLAUDE_PROJECT_DIR="$dir" "$(hook_path "$hook")" ) 2>&1 >/dev/null)
    rc=$?
    # IT DOES NOT RECORD, and the third review of PR #169 is why. This loop runs
    # whatever settings.json registers under Bash, so a run of it is derived from
    # the registration and not from anyone having written a check. Feeding the
    # GH-109.4 record from here made that row self-satisfying for the seven Bash
    # hooks: register one, write no checks for it, and the row printed `was run
    # 41 times under a tag` -- which is the case the audit filed it for, "a
    # registered hook with zero checks passes", passing. The same shape the first
    # review found one level down, where `ran` was fed from `hook_path` and a
    # resolution counted as a run. A record has to come from something other than
    # the fact it attests.
    [ "$rc" = 0 ] || refused="$refused
         ${hook##*/} exit=$rc stderr |$err|"
  done
  if [ "$runs" = 0 ]; then
    fail permit '%s\n         no hooks to run it through' "$label"
  elif [ -z "$refused" ]; then
    pass permit 'ALLOW by all  %s' "$label"
  else
    fail permit '%s\n         wanted every Bash hook to exit 0; these did not:%s' "$label" "$refused"
  fi
}

holds() {  # holds <label> <text> <literal>
  case "$2" in
    *"$3"*) pass static 'holds %s' "$1" ;;
    *) fail static '%s\n         expected |%s|\n         in |%s|' "$1" "$3" "$2" ;;
  esac
}
# The absence has to be an absence in something that was read -- the rule
# `unarmed` applies too, asked of different evidence (#256). `lacks` is handed a
# STRING, and a read that failed or was deleted prints an empty line, which is
# also what an empty file reads as: once they are text the two cannot be told
# apart, so an empty string is refused as nothing read. `unarmed` and
# `prose_count` are handed a PATH, and grep's status already tells an unread
# file (2) from a read one with nothing in it (1), so an empty FILE is a read
# file there and its absences are real ones. A truncated file is a presence
# question, for the presence checks `unarmed`'s header lists.
# `prose_occurrences` is handed a path and still takes this side, because it
# reads through `prose`, which writes nothing for a reflow with no word in it,
# so grep finds no file and it prints `unread`.
lacks() {  # lacks <label> <text> <literal>
  if [ -z "$2" ]; then
    fail static '%s\n         nothing was read, so the absence of |%s| is evidence of nothing' "$1" "$3"
  else
    case "$2" in
      *"$3"*) fail static '%s\n         must not contain |%s|\n         in |%s|' "$1" "$3" "$2" ;;
      *) pass static 'lacks %s' "$1" ;;
    esac
  fi
}

# A third helper, because the two above read a file and this asks about a list
# this suite has computed. One membership convention, written once: the spaces
# belong to the pattern, so no literal carries its own.
present() {  # present <label> <needle> <space-separated haystack>
  case " $3 " in
    *" $2 "*) pass static '%s' "$1" ;;
    *) fail static '%s' "$1" ;;
  esac
}

# Written once, because this suite's own header is audited the same way below.
first_comment_block() {  # first_comment_block <file> -- after the shebang, up to the first bare #
  awk 'NR == 1 { next } /^#$/ { exit } /^#/ { print; next } { exit }' "$1" 2>/dev/null
}

# GH IN THE FARM, the host's or one synthesised here (#155). The farm is the
# invoker's PATH, so what it holds depends on the machine -- and the #108 section
# below builds its `gh`-less environment as THIS FARM MINUS `gh`, which on a
# machine with no `gh` was the farm minus nothing. The first guard there demanded
# a one-name difference and aborted the whole suite on such a machine; the fix
# that followed tolerated a no-difference copy, and bought the machine-
# independence by leaving the GH-108.6 checks no `gh` to be evidence about on
# exactly the machines that had none. Giving the farm one here removes the
# choice: the difference is always one name, the guard requires it
# unconditionally, and those checks are evidence about `gh` wherever they run.
#
# A STUB IS RIGHT FOR GH AND WRONG FOR GIT, and the difference is whether the
# SUITE needs the tool or only its name. `gh` is a dependency of no hook, and
# report-stale-branches.sh is the only file in .claude/hooks/ that calls it at
# all -- but what the stub rests on is not that no check drives that file, it is
# that no run of it ever executes a `gh`, and those are not the same sentence.
# Of the four PATHs it is driven under below, two carry no `gh` of the farm's to
# run and one stops at the not-a-repository guard before it would; the fourth is
# the farm minus `git`, which does carry the farm's `gh`, and stops at the
# `command -v git` guard standing above the first call. That last one is a
# property of report-stale-branches.sh and not of this farm -- an edit there
# reading `gh` before `git` would have this stub answering for a real one -- so
# it is checked beside that run, under GH-155.1, rather than asserted here. A
# name is then the whole of what the fixture wants from it.
#
# `git` is a dependency of this suite: every repository fixture above was built
# with it, so a farm without a `git` is a machine this suite cannot run on rather
# than a gap to synthesise over, and a fake `git` would be answering the very
# questions the hooks' verdicts are read off. `git` is therefore never stubbed --
# the farm's entry for it is the host's or the suite has already failed -- and
# the guard in #108 says so where it treats the two alike.
#
# SO THE STUB EXISTS TO BE A NAME AND NOT A PROGRAM, and it says so when run
# rather than pretending to be `gh`. A stub that exited 0 in silence would let a
# later check read its silence as gh's answer, which is #108's own failure shape
# arriving through the fixture instead of through a hook.
#
# A NAME IN THE FARM IS A FILE IN A DIRECTORY, and `command -v` answers a
# different question. It resolves shell FUNCTIONS ahead of PATH, and bash imports
# exported ones -- `BASH_FUNC_gh%%` in the environment -- into a non-interactive
# script like this one. So on a host whose environment exports a `gh` wrapper,
# `PATH=<farm>; command -v gh` says yes where the farm holds nothing: the
# synthesis returns having written no stub, and the guard in #108, unconditional
# as of this branch, aborts the whole suite before #104's coverage derivations
# are reached. That is the abort-on-some-machines failure #155 exists to remove,
# arriving by a rarer route -- found by review of PR #161 and not by a machine.
# Every question this suite asks of a farm is asked of the directory from here
# on, the guard below included, because the two are one rule read twice and a
# `command -v` left in either is that abort.
farm_has() {  # farm_has <dir> <name> -- is that name in the farm? asked of the directory
  [ -x "$1/$2" ]
}

farm_stub_gh() {  # farm_stub_gh <farm dir> -- give it a gh if the host gave none
  local dir="$1"
  input_held "${BASH_SOURCE[1]##*/}" FARM_STUB_SAYS
  farm_has "$dir" gh && return 0
  # THE UNLINK IS NOT REDUNDANT WITH THE RETURN ABOVE, and this is the one line
  # here that could have damaged the invoker's machine. Every other entry in the
  # farm is a SYMLINK to a host binary, so `>` on one of them writes THROUGH the
  # link and truncates the file it points at -- the host's own `gh`. The return
  # above means the entry is normally not there at all, but a dangling link
  # reaches this line too, and so would any later edit that moved the return.
  # Found by mutation rather than by reading: with the return taken out, this line
  # tried to write /usr/bin/gh and was refused only because that file is root's.
  #
  # NO CHECK COVERS THIS LINE, and taking it out is a mutation that survives --
  # measured, not assumed. It can only be reached when the return above is wrong,
  # so a suite in which the return is right cannot tell the two spellings apart.
  # What the pair of mutations says is the whole of what is known: with the return
  # gone and this line present, the host's gh is left alone and the check below
  # names the defect; with both gone, the suite aborts at the fixture guard having
  # tried to truncate a file it does not own.
  rm -f "$dir/gh"
  printf '#!/bin/bash\necho "%s" >&2\nexit 1\n' "$FARM_STUB_SAYS" > "$dir/gh" || return 1
  chmod +x "$dir/gh"
}

# Where each hook holds an opinion, and one short command it refuses on its
# content. Literals per hook, so that an at-the-cap refusal can be told apart
# from the cap's; a hook added to settings.json with no row here fails below
# rather than going unasked.
cap_dir() {  # cap_dir <hook>
  case "$1" in
    no-commit-to-main.sh) input_held "${BASH_SOURCE[1]##*/}" ON_MAIN
      printf '%s\n' "$ON_MAIN" ;;
    no-work-on-stale-branch.sh) input_held "${BASH_SOURCE[1]##*/}" WT_STALE
      printf '%s\n' "$WT_STALE" ;;
    # Every no-git-push.sh check runs in the push fixture #94 built, so that
    # where the command runs is a named directory and not the suite's own.
    no-git-push.sh) input_held "${BASH_SOURCE[1]##*/}" PUSH_WT
      printf '%s\n' "$PUSH_WT" ;;
    *) input_held "${BASH_SOURCE[1]##*/}" ON_DEV
      printf '%s\n' "$ON_DEV" ;;
  esac
}
# The gh guard says nothing on a computer where the env guard was never set up,
# so its rows are asked on the one `build_env_guard_home` builds (AG-284).
cap_home() {  # cap_home <hook> -- sets HOME for the rows of <hook>
  input_held "${BASH_SOURCE[1]##*/}" ENV_GUARD_HOME SUITE_HOME
  case "$1" in
    no-env-value-in-gh.sh) export HOME="$ENV_GUARD_HOME" ;;
    *) export HOME="$SUITE_HOME" ;;
  esac
}
cap_refused() {  # cap_refused <hook>
  case "$1" in
    no-env-value-in-gh.sh) printf '%s' 'gh issue comment 5 --body "$TEXT"' ;;
    no-git-hook-off.sh) printf '%s' 'git commit -n -m wip' ;;
    no-git-push.sh) printf '%s' 'git push --force origin main' ;;
    no-pr-decisions.sh) printf '%s' 'gh pr merge 5' ;;
    no-commit-to-main.sh|no-work-on-stale-branch.sh) printf '%s' 'git commit -m wip' ;;
    pytest-via-uv-group.sh) printf '%s' 'pytest tests/' ;;
    alembic-via-uv-group.sh) printf '%s' 'alembic upgrade head' ;;
    append-only-docs.sh) printf '%s' 'rm -rf docs/dev-log' ;;
  esac
}

# check_in, encoding the command with --rawfile rather than -Rs, and used only by
# the two wide checks below. jq 1.7's -Rs -- which every other helper here
# encodes with -- splits a multibyte character near its read-buffer boundary into
# two U+FFFD: measured, the 16384-byte wide line reached the hook as 16392 bytes,
# over the cap, and was refused for that. Aligning the characters to an even
# offset did not avoid it, and --rawfile and --arg both hand it over intact. The
# hooks' own `jq -r` decodes the harness's JSON intact too, so the defect is in
# this suite's encode alone, and no check before this section carries a multibyte
# command long enough to meet it.
#
# It reads the status through `verdict`, as check_in does. Its first version read
# it as one bit, the #98 defect itself: a crashed hook passed the wide ALLOW.
# Found by review of PR #123 once #98 was merged in, not by this suite.
check_rawfile_in() {  # check_rawfile_in <dir> <script> <want> <label> <cmd>
  local dir="$1" script="$2" want="$3" label="$4" cmd="$5" rc err
  printf '%s' "$cmd" > "$FIXTURES/rawfile.txt"
  err=$(jq -n --rawfile c "$FIXTURES/rawfile.txt" '{tool_name:"Bash",tool_input:{command:$c}}' \
    | ( cd "$dir" && "$(hook_path "$script")" ) 2>&1 >/dev/null)
  rc=$?
  ran "$script" "$rc"
  verdict "$want" "$rc" "$err" "$label"
}

cap_guard() {  # cap_guard <fixture> <want> <got>
  [ "$2" = "$3" ] && return 0
  echo "the $1 fixture measures $3 where it was built to be $2; the checks using it prove nothing" >&2
  exit 1
}

# The fastest of three runs, stopping at the first one under the bound, since
# the fastest is then under it too. Only a run that refused is timed: a hook
# that dies before reading anything is fast as well, so a time with no verdict
# beside it would pass for a hook that is not there.
cap_timed() {  # cap_timed <dir> <hook|/absolute/hook> <cmd> -- "<ms>", or "exit <rc>" for a run that did not refuse
  local i s e ms rc best=
  printf '%s' "$3" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' > "$FIXTURES/timed.json"
  for i in 1 2 3; do
    s=$(date +%s%N)
    ( cd "$1" && "$(hook_path "$2")" ) < "$FIXTURES/timed.json" >/dev/null 2>&1
    rc=$?
    e=$(date +%s%N)
    # After the end timestamp, not before it: this is the one helper whose claim
    # is a duration, and a record written between the run and the read would be
    # measured as the hook's.
    ran "$2" "$rc"
    [ $rc -eq 2 ] || { printf 'exit %s\n' "$rc"; return; }
    ms=$(( (e - s) / 1000000 ))
    if [ -z "$best" ] || [ "$ms" -lt "$best" ]; then best=$ms; fi
    [ "$best" -lt 1000 ] && break
  done
  printf '%s\n' "$best"
}
under_a_second() {  # under_a_second <label> <cap_timed output>
  case "$2" in
    exit*) fail static '%s\n         the timed command was not refused (%s), so its time is not the judged path' "$1" "$2" ;;
    *) if [ "$2" -lt 1000 ]; then
         pass static 'timed %s: fastest %s ms' "$1" "$2"
       else
         fail static '%s\n         fastest of three was %s ms; the bound is 1000' "$1" "$2"
       fi ;;
  esac
}

# One helper for every library timing below. It prints "<ms> <exit>" for the
# fastest of three runs, leaves the last run's output in the named file, and
# cuts a run off at 20 s. The exit status is printed because a time with no
# verdict beside it would pass for a function that is not there: renamed away,
# a call fails in a few milliseconds at every size, and the first version of the
# scaling checks below reported that as linear. Found by review, not by this
# suite.
lib_run() {  # lib_run <input> <out> <call> -- "<ms> <exit>", fastest of three
  local i s e ms rc best= bestrc=
  for i in 1 2 3; do
    s=$(date +%s%N)
    timeout 20 bash -c ". '$HOOKS/lib/command-scan.sh' && $3" < "$1" > "$2" 2>/dev/null
    rc=$?
    e=$(date +%s%N)
    ms=$(( (e - s) / 1000000 ))
    if [ -z "$best" ] || [ "$ms" -lt "$best" ]; then best=$ms bestrc=$rc; fi
  done
  printf '%s %s\n' "$best" "$bestrc"
}
library_under_a_second() {  # library_under_a_second <label> <call> <out>
  local r
  input_held "${BASH_SOURCE[1]##*/}" LIB_LONG
  r=$(lib_run "$LIB_LONG" "$3" "$2")
  if [ "${r#* }" != 0 ]; then
    fail static '%s\n         %s exited %s, so its time is not the time of the pass' "$1" "$2" "${r#* }"
  else
    under_a_second "$1" "${r% *}"
  fi
}

# WHERE THE `GH-` ENTRIES ARE, answered once (#200). They are not in
# requirements.md: each is a file of its own under requirements/ beside it, named
# by its ID, because every review loop appended to one section of one file and
# every pair of concurrent branches conflicted there. Every reader in this suite
# reads the union, and every one of them asks this function for the second half
# of it, so that there is one answer to which files and in which order.
#
# THE SPLIT SET IS FOUND BESIDE THE requirements.md IT IS GIVEN, never at a
# fixed path. That is what lets a fixture carry a split set of its own, and what
# makes a mutated copy under CHECK_HOOKS_DIR -- where mutate-hooks.sh edits a
# `GH-` file -- the one that is read, with no caller having to pass a second
# path and no caller able to forget to.
#
# VERSION ORDER ON THE ID, which is `sort -V`: numeric by issue and then by
# sub-ID, a bare `GH-<n>` before its `GH-<n>.1`, and `GH-108.10` after
# `GH-108.9`. The file system's order is the byte order of the names, which puts
# `GH-100` before `GH-43.1`, and the order the entries used to have was the
# order they were appended in -- neither is a stated sort. The matrix presents
# the entries in the order this prints them, and the #200 checks hold it to that.
#
# EVERY NAME IN THE DIRECTORY, not every `GH-*.md`, so that a file misnamed out
# of the pattern is read and found malformed rather than never read at all -- a
# narrower glob fails silent, in the permitting direction. Dotfiles are left
# out, because vim's swap file is one and is not an entry. An editor's backup
# that is not a dotfile -- emacs's `GH-5.md~` -- is read, and turns the suite red
# for as long as it is there, which is the failing direction and is taken.
#
# REGULAR FILES ONLY, AND THE REST NAMED BY requirements_split_other. A name
# that is not a regular file -- a directory, a dangling link -- was handed to
# awk with the rest, on the argument that the canonical reader reports a file
# it cannot read. Under mawk, which is the awk here and on the CI runner, it
# does not: `getline` on a directory aborts the program ("read error (Is a
# directory)"), so the suite went red with seven findings and none of them named
# the directory (rev-agent-200, round 4 of PR #210, measured on mawk 1.3.4). So
# no reader is given one, and the canonical reader names each one instead.
requirements_split() {  # requirements_split <requirements.md> -- the split set beside it, one path a line
  local dir
  dir="$(dirname -- "$1")/requirements"
  [ -d "$dir" ] || return 0
  # The path is printed here, by the shell, and never handed to `awk -v`, which
  # reads a backslash in it as an escape; requirements_read takes the list
  # through the environment for the same reason.
  #
  # Globbing on in the subshell, whatever the caller left it: this file turns it
  # off around its splits, and under `set -f` the `*` below is the one name `*`,
  # which is no file, so the split set would be read as empty. No caller does so
  # today (rev-agent-200 logged every call over a whole run: none under `-f`),
  # and that is a reason this has not bitten rather than a guard.
  ( set +f; cd -- "$dir" && for f in *; do
      [ -f "$f" ] && printf '%s\t%s\n' "${f%.md}" "$dir/$f"
    done ) | LC_ALL=C sort -t "$(printf '\t')" -k1,1V | cut -f2-
}

# A RANGE OF THE SUITE'S OWN TEXT, from one sed address to the next, into the
# named variable -- the way every check here reads part of this suite rather
# than all of it, beside $SUITE_TEXT, which is all of it. A range is read where
# a literal asserted of the whole text would match the check's own argument, so
# it is read from where the code it pins stands.
#
# IT FAILS ON A RANGE THAT MATCHED NOTHING. `sed -n '/a/,/b/p'` whose first
# address has moved prints nothing and exits 0, and what is asked of an empty
# range afterwards is mostly an absence, which an empty text satisfies. So the
# empty range is a FAIL here, whatever is asked of it next. It is called in the
# main shell and not inside $( ), so that the FAIL is recorded and counted.
suite_range() {  # suite_range <variable> <sed address> <sed address> -- 1 on an empty range
  printf -v "$1" '%s' "$(sed -n "$2,$3p" "$SUITE_TEXT" 2>/dev/null)"
  [ -n "${!1}" ] && return 0
  fail static 'the suite text from %s to %s is empty, so what is asked of it is asked of nothing' \
    "$2" "$3"
  return 1
}
# What sourcing <file> alone defines, with an empty environment, written to
# <out> as NUL-separated name/definition pairs by `record_dump` below, from
# the listings the program in $LOADED_CHILD dumps beside <out>, and the status
# sourcing returned, which the child writes to <out>.sourced. 1 if it defined
# nothing; 2 if the child did not finish -- it wrote no status, as a file that
# runs `exit` leaves it, or it exited non-zero, was killed, or dumped
# something `record_dump` refuses -- and <out> is then left empty; 3 if
# sourcing returned non-zero and still defined something.
# Why, in words, on stdout, for 2 and 3, and for 1 when sourcing returned
# non-zero. The three are apart because the head treats them apart (#279): see
# `record_loaded` below. The #204 section drives it with an exported function
# kept out and a file that defines nothing refused, and #279's issue file with
# each of the other outcomes.
record_of() {  # record_of <file> <out> -- 1 defined nothing, 2 the child did not finish, 3 sourcing returned non-zero; why on stdout
  local child_status sourced why
  : > "$2"
  env -i PATH="$PATH" "$BASH" -c "$LOADED_CHILD" _ "$1" > /dev/null 3> "$2.sourced" 4> "$2.before" \
    5> "$2.names" 6> "$2.functions" 7> "$2.variables"
  child_status=$?
  sourced=$(< "$2.sourced")
  if [ -z "$sourced" ]; then
    printf 'the child that records it wrote no status for it: it ended before sourcing it returned, or could not write one'
    return 2
  elif [ "$child_status" != 0 ]; then
    printf 'the child that records it exited %s' "$child_status"
    return 2
  elif [[ ! $sourced =~ ^[0-9]+$ ]]; then
    printf 'the child that records it wrote a status that is not one'
    return 2
  elif ! why=$(record_dump "$2"); then
    printf 'the dump of its %s is not whole, or holds text the child did not write there' "$why"
    return 2
  elif [ "$sourced" != 0 ]; then
    printf 'sourcing it returned %s' "$sourced"
    [ -s "$2" ] || return 1
    return 3
  fi
  [ -s "$2" ]
}
# Whether the last line of one function of the dump closes it: `}`, or `}`
# and the redirections the function was written with, `} > /dev/null`, as
# `declare -f` prints them (round 4 of the review of PR #330, which measured
# the first version refusing both).
record_closed() {  # record_closed <chunk> -- 0 when its last line closes a function
  local last=${1##*$'\n'}
  [[ $1 == *$'\n'* ]] && [[ $last == '}' || $last == '} '?* ]]
}
# One function of the dump, cut at its header, written to <out>.part unless
# the child started with it; 1 when it does not end on its closing line.
record_chunk() {  # record_chunk <out> <name> <chunk> <started-with> -- 1 when <chunk> is not closed
  record_closed "$3" || return 1
  [ -n "$4" ] || printf '%s\0%s\0' "$2" "$3" >> "$1.part"
}
# THE RECORD, MADE IN THIS SHELL FROM WHAT THE CHILD DUMPED (#279, round 3 of
# the review of PR #330). The child does no more after the source than write
# bash's own listings, each to a descriptor of its own, so that nothing the
# file left in its shell has a program to act on; the reading is done here,
# where the file never ran. Every line of every dump has to be accounted for,
# or the record is not made and <out> is left empty: the names the child
# started with are its functions, each a line `declare -f<flags> <name>`, and
# its variables, each a line `<name>` as `compgen -v` lists it, each listing
# ended by `e:`; each function name is a line `declare -f<flags> <name>`; the
# functions are cut at each name's header, `<name> () `, in the order the names
# came, and each has to end on its closing line, `}` or `}` and its
# redirections, which a line `declare -f<flags> <name>` may follow for the
# function it closes; and each variable is a line
# `declare -<flags> <name>[=<value>]`, one a line because bash quotes a newline
# in a value, ending in `e:`. So text the file got into a dump that is not in
# bash's shape is refused rather than read as a name; a line in bash's shape is
# read as bash's, which is the forgery limit the driver names beside
# $LOADED_CHILD. Written to <out> as the child before this wrote it: `<name>`
# and `$<name>`, each with its definition, NUL after each; a name the child
# started with, `_`, `BASH_*` and a variable declared with no value left out,
# the last as `compgen -v` left it out for that child (round 5 of the review of
# PR #330). The two sides of that are read by one rule each, and they agree: a
# variable a file sets has a value, which is what `compgen -v` lists, and the
# variables `declare -p` prints with no value while `compgen -v` lists them --
# SECONDS, RANDOM, COMP_WORDBREAKS and bash's other dynamic ones -- are in
# every child's starting names, so the `=` rule never meets them; so is
# PIPESTATUS, which `compgen -v` lists only once a command has run, and the
# child's lists after two (round 6, which found OLDPWD left out while the
# starting names were `declare -p`'s, as the driver says beside $LOADED_CHILD).
# What it does not reach, named: a function whose body holds a heredoc line
# that is the next function's header and a `}` line before it, which cuts
# there; and a variable whose value holds a newline, should a bash print one
# unquoted. Prints which dump, and returns 1, when one is not whole, and then
# leaves <out> as it found it and no <out>.part beside it: the record is
# written to <out>.part by `record_read` below, and moved over <out> only once
# every dump has been read.
record_dump() {  # record_dump <out> -- <out> from the dumps the child wrote beside it; 1 and which dump on stdout when one is not whole
  record_read "$1" || { rm -f -- "$1.part"; return 1; }
  mv -f -- "$1.part" "$1"
}
# The reading `record_dump` does, into <out>.part, which it moves over <out>
# or removes, so that neither a refused record nor its part is left beside
# <out> (round 5 of the review of PR #330).
record_read() {  # record_read <out> -- <out>.part from the dumps beside <out>; 1 and which dump on stdout when one is not whole
  local line name chunk listing=functions k=-1 fn_re='^declare -f[a-z]* (.+)$' trailer_re='^declare -f[a-z]+ (.+)$' name_re='^[A-Za-z_][A-Za-z0-9_]*$' var_re='^declare -[a-zA-Z-]+ ([A-Za-z_][A-Za-z0-9_]*)(=|$)'
  local -a lines=() names=()
  local -A was_f=() was_v=()
  : > "$1.part"
  mapfile -t lines < "$1.before"
  [ "${#lines[@]}" -gt 0 ] && [ "${lines[-1]}" = e: ] || { printf 'starting names'; return 1; }
  unset 'lines[-1]'
  for line in "${lines[@]}"; do
    if [ "$listing" = variables ]; then
      [[ $line =~ $name_re ]] || { printf 'starting names'; return 1; }
      was_v[$line]=1
    elif [ "$line" = e: ]; then
      listing=variables
    else
      [[ $line =~ $fn_re ]] || { printf 'starting names'; return 1; }
      was_f[${BASH_REMATCH[1]}]=1
    fi
  done
  [ "$listing" = variables ] || { printf 'starting names'; return 1; }
  mapfile -t lines < "$1.names"
  for line in "${lines[@]}"; do
    [[ $line =~ $fn_re ]] || { printf 'function names'; return 1; }
    names+=("${BASH_REMATCH[1]}")
  done
  mapfile -t lines < "$1.functions"
  for line in "${lines[@]}"; do
    if [ $((k + 1)) -lt "${#names[@]}" ] && [ "$line" = "${names[k + 1]} () " ]; then
      if [ "$k" -ge 0 ]; then
        record_chunk "$1" "${names[k]}" "$chunk" "${was_f[${names[k]}]-}" || { printf 'functions'; return 1; }
      fi
      k=$((k + 1))
      chunk=$line
    elif [ "$k" -lt 0 ]; then
      printf 'functions'; return 1
    elif [[ $line =~ $trailer_re && ${BASH_REMATCH[1]} == "${names[k]}" ]] && record_closed "$chunk"; then
      continue
    else
      chunk+=$'\n'$line
    fi
  done
  [ $((k + 1)) = "${#names[@]}" ] || { printf 'functions'; return 1; }
  if [ "$k" -ge 0 ]; then
    record_chunk "$1" "${names[k]}" "$chunk" "${was_f[${names[k]}]-}" || { printf 'functions'; return 1; }
  fi
  mapfile -t lines < "$1.variables"
  [ "${#lines[@]}" -gt 0 ] && [ "${lines[-1]}" = e: ] || { printf 'variables'; return 1; }
  unset 'lines[-1]'
  for line in "${lines[@]}"; do
    [[ $line =~ $var_re ]] || { printf 'variables'; return 1; }
    name=${BASH_REMATCH[1]}
    [ "${BASH_REMATCH[2]}" = = ] || continue
    [[ -n ${was_v[$name]-} || $name == BASH_* || $name == _ ]] && continue
    printf '$%s\0%s\0' "$name" "${line#declare -* }" >> "$1.part"
  done
}
# THE HEAD'S RECORD OF ONE FILE (#279): `record_of`, and what the head does
# with each outcome. A file whose sourcing defined nothing gives the foot
# nothing to compare, so it stops the run, as `052cc89` decided, saying why --
# the status too, when sourcing returned non-zero. Any other outcome is
# recorded as it stands and the run goes on: a file that sourced non-zero, or
# a child that did not finish, is a FAIL row here, under GH-279.1, naming the
# file and why, and not an abort. A file that sourced non-zero leaves a record
# of what it defined before it failed, which is compared, while a name it did
# not get to define is in no record; a child that did not finish leaves none,
# so nothing of that file is compared at the foot. The row says which, and it
# fails the run (rounds 4 and 5 of the review of PR #330: the one text the two
# shared said the second was compared in part, and the first text written for
# the first then dropped its caveat). Written to LOADED_BODY and LOADED_FROM,
# which the driver declares, and the outcome to LOADED_STATUS, keyed by the
# file, so that a check can read what the head found rather than record the
# file again (round 1 of the review of PR #330). The FAIL row is tagged through
# a `local` REQ, so a caller's tag is the same after it as before. Called by
# the driver's prelude, and by #279's issue file in a subshell of its own for
# each outcome.
record_loaded() {  # record_loaded <file> <out> -- record it into LOADED_BODY, LOADED_FROM and LOADED_STATUS; 1 if it defined nothing
  local why record_status k v
  why=$(record_of "$1" "$2")
  record_status=$?
  case $record_status in
    0) ;;
    1) printf 'sourcing %s alone defined nothing%s, so nothing of it can be compared at the foot; nothing was judged\n' \
         "$1" "${why:+ ($why)}" >&2
       return 1 ;;
    3) local REQ=GH-279.1
       fail static 'the record of %s holds what sourcing it defined, but %s; that is compared at the foot, and a name it did not get to define is not' \
         "$1" "$why" ;;
    *) local REQ=GH-279.1
       fail static 'the record of %s was not made: %s; nothing of it is compared at the foot' \
         "$1" "$why" ;;
  esac
  LOADED_STATUS[$1]=$record_status
  while IFS= read -r -d '' k && IFS= read -r -d '' v; do
    LOADED_BODY[$k]=$v
    LOADED_FROM[$k]=$1
  done < "$2"
}

# THE ROWS THAT END THE LEDGER (#279). The end-of-run file's last check before
# the matrix asks that the ledger ends on the heading question's row and on a
# row for each clause of the final verdict that writes one, each under its own
# tags and its own label. That was `tail -n 4` and a literal of four tags with
# one label, so a verdict row replaced by another of the same tag read green,
# and so did a clause added to the verdict with no row. So the rows are derived
# from the verdict code the driver ends on: every evaluation of a
# `<NAME>_VERDICT_CODE` on a line of the driver that is not a comment, braces
# or none, in order, and for each the clauses of that code. The names are read
# off the driver's text and the code off this shell, `${!name}`: the two are
# one only because the driver defines each verdict's code before it takes it,
# and a fixture that hands in another driver's text is asking about this
# shell's code under that driver's names.
#
# WHICH CLAUSES WRITE A ROW is the one thing written here and not derived, and
# it is written as the table below, keyed by the clause's condition as the
# verdict code spells it. FOOT_VERDICT_CODE writes one row per clause, in
# clause order: the end-of-run file asks the same condition just before, as a
# row. SOURCED_VERDICT_CODE writes none to the tail: its row is the driver's,
# after the last file, and it prints only when it fails, so a green run has no
# such row at all. LEDGER_VERDICT_CODE writes none by design: it reads the
# rows, and there is no question of its own a row could answer. Each of those
# two is held to the one clause it has. A verdict variable the table does not
# know, a clause it does not know, and a line of FOOT_VERDICT_CODE naming
# FAILED beyond one per clause of the `if <condition>; then` form are each a
# line in place of a row, which no ledger ends on, so the check goes red until
# the table says what the new clause writes. A clause is counted by the lines
# that name FAILED, however the assignment is spelt -- `FAILED=1`,
# `(( FAILED = 1 ))`, `let` or `printf -v` -- because counting `FAILED=` let
# the others by (review of #279's first round). What it does not see, named: a
# clause that sets the failure without naming FAILED on its line, through
# another variable or text it evaluates.
verdict_tail_want() {  # verdict_tail_want <driver> -- "<tags> TAB <label>" of each row the ledger ends on, or a line for what has none
  local name code cond clauses
  printf 'GH-204.8\t%s\n' 'every heading section wrote down has at least one row under it'
  for name in $(grep -v '^[[:space:]]*#' "$1" | grep -oE 'eval "\$\{?[A-Za-z0-9_]+_VERDICT_CODE\}?"' \
                 | sed -E 's/^eval "\$\{?([A-Za-z0-9_]+)\}?"$/\1/'); do
    code=${!name-}
    clauses=$(grep -c 'FAILED' <<< "$code")
    case $name in
      SOURCED_VERDICT_CODE|LEDGER_VERDICT_CODE)
        [ "$clauses" = 1 ] \
          || printf '%s names FAILED on %s lines, and one clause is all it is known to write no row for\n' "$name" "$clauses"
        continue ;;
      FOOT_VERDICT_CODE) ;;
      *) printf '%s is taken at the end of the driver, and which rows it writes is not known\n' "$name"
         continue ;;
    esac
    [ "$clauses" = "$(grep -c '^if .*; then$' <<< "$code")" ] \
      || printf '%s names FAILED on %s lines, and not each in a clause of its own\n' "$name" "$clauses"
    while IFS= read -r cond; do
      case $cond in
        '[[ -n $LOADED_CHANGED ]]')
          printf 'GH-204.1\t%s\n' 'every function and tokeniser variable this run started with is the one it ended with' ;;
        '[[ -s $NOT_FOUND ]]')
          printf 'GH-204.5\t%s\n' 'no command this suite called was missing, in this shell or in any subshell of it' ;;
        '[[ $NOT_FOUND != "$NOT_FOUND_AT_HEAD" ]]')
          printf 'GH-204.5\t%s\n' 'the not-found record is where the head put it, so what the handler wrote is what the verdict reads' ;;
        *) printf '%s has a clause with no row known for it: if %s\n' "$name" "$cond" ;;
      esac
    done < <(sed -n 's/^if \(.*\); then$/\1/p' <<< "$code")
  done
}
# Each row's tags are read, and its label when it passed. The table knows the
# label a clause writes when it passes and not the one it writes when it
# fails, which carries the failure's own detail, so a verdict row that failed
# made this row fail too, under requirements that did nothing wrong (round 6
# of the review of PR #330). A FAIL row's label is not read: the run is red on
# that row already, so not reading it permits nothing, and a FAIL row standing
# in for another of its tag is the one thing it lets by.
verdict_tail_read() {  # verdict_tail_read <driver> <ledger> -- nothing when the ledger ends on the rows derived, else both
  local want got i tags result label
  local -a wants=() rows=()
  want=$(verdict_tail_want "$1")
  mapfile -t wants <<< "$want"
  mapfile -t rows < <(tail -n "${#wants[@]}" "$2" | cut -f1,3,4)
  got=$(tail -n "${#wants[@]}" "$2" | cut -f1,4)
  for i in "${!wants[@]}"; do
    IFS=$'\t' read -r tags result label <<< "${rows[i]}"
    [ "$tags" = "${wants[i]%%$'\t'*}" ] && { [ "$result" = FAIL ] || [ "$label" = "${wants[i]#*$'\t'}" ]; } \
      || { printf 'derived:\n%s\nthe ledger ends:\n%s' "$want" "$got"; return; }
  done
}

# THE VERDICT FIXTURES, ENUMERATED BY WHERE THEY STAND (#279). The rows that
# drive the final verdict's code are read back from the ledger with their tags,
# because a row under the wrong `req` covers the wrong requirement and nothing
# else says so. The read chose them by label -- a label beginning `the final
# verdict `, or `and says why on stderr` -- so a fixture row with any other
# label was never read; and it ran before GH-204.7's fixtures, so theirs were
# never read either. Now each block of them is opened with
# `verdict_fixtures begin` and closed with `verdict_fixtures end`, which write
# down how many rows the ledger held, and every row between the two is read,
# whatever it says; the end-of-run file reads them once every block has run.
# A mark written from a subshell is not written, as a row printed there is not
# recorded. A fixture evaluated outside any block is what this cannot see by
# itself, so `verdict_evals_outside` reads the check files for one.
verdict_fixtures() {  # verdict_fixtures <begin|end> -- write down where a block of verdict fixtures begins or ends
  [ -n "$VERDICT_MARKS" ] && [ -n "$LEDGER" ] && [ "$BASHPID" = "$$" ] || return 0
  printf '%s\t%s\t%s\n' "$1" "$(wc -l < "$LEDGER")" "${BASH_SOURCE[1]#"$SUITE_DIR"/}" >> "$VERDICT_MARKS"
}
# Each row inside a block, as `<tags> | <label>`, and a line for a mark out of
# place: an `end` with no `begin` open in its file, a `begin` inside a block,
# and a block never ended.
verdict_fixture_rows() {  # verdict_fixture_rows <marks> <ledger> -- each row inside a block, and a line for each mark out of place
  awk -F'\t' '
    FILENAME == ARGV[1] {
      if ($1 == "begin" && open == "") { open = $3; from = $2 }
      else if ($1 == "end" && open == $3) { for (i = from + 1; i <= $2; i++) row[i] = 1; open = "" }
      else printf "a %s mark in %s out of place, after row %s\n", $1, $3, $2
      next
    }
    FNR in row { print $1 " | " $4 }
    END { if (open != "") printf "a block begun in %s after row %s and never ended\n", open, from }' "$1" "$2"
}
# Every line of the named files that evaluates a verdict's code -- `eval
# "$<NAME>_VERDICT_CODE"`, braces or none -- outside a block, as <file>:<line>;
# a block opens and closes at a `verdict_fixtures` call starting a line, after
# any indentation.
# Read as text, so a spelling through another variable, or an `eval` of text
# built some other way, is not seen; the fixtures written so far are all this
# one spelling.
verdict_evals_outside() {  # verdict_evals_outside <file>... -- <file>:<line> of each verdict evaluated outside a block
  local out awk_status
  [ "$#" -gt 0 ] || { echo 'unread: no file was named'; return; }
  out=$(awk '
    FNR == 1 { inside = 0 }
    /^[[:space:]]*verdict_fixtures begin([[:space:]]|$)/ { inside = 1 }
    /^[[:space:]]*verdict_fixtures end([[:space:]]|$)/ { inside = 0 }
    !inside && /eval "\$\{?[A-Za-z0-9_]+_VERDICT_CODE\}?"/ { print FILENAME ":" FNR }' "$@" 2>/dev/null)
  awk_status=$?
  if [ "$awk_status" = 0 ]; then printf '%s' "$out"; else echo "unread: awk exited $awk_status"; fi
}

# THE SOURCING ROUTINE (#204). check-hooks.sh sources every file of checks/ but
# this one through it, once, in the order of one list the driver derives (#295,
# `suite_checks` below). It asks
# five things, failing the run on each, in this order. First, once: that every
# file under the directory is on the list or is this library, so an issue file
# added and not listed is a FAIL rather than a file whose checks never ran. Then
# for each file, which it opens by clearing REQ: that the file is there; that
# its last line is `sourced_to_end`; and, once it has recorded a start marker,
# sourced the file into this shell and cleared REQ again, that the file left the
# shell's options, working directory, umask and traps as it found them, and
# that it ran to its last line in this shell. And of each file, under AG-309,
# that it changed neither SUITE_PARTIAL, which says what kind of run this is,
# nor SUITE_PARTIAL_AT_HEAD, the copy the last lines and the EXIT trap read.
# One that did is named and the value put back, so that the rest of the run, and
# its last line, are still those of the kind of run it is. Asked here and not by
# the driver: a `declare` at a file's top level makes the variable local to this
# routine (below), which the end-of-run file reads and a comparison made after
# this returns never sees.
#
# REQ IS CLEARED AT EVERY FILE BOUNDARY, as `section` clears it at a heading:
# a file that ended inside a `req` would otherwise tag the first rows of the
# next one with requirements they do not establish (#212's class, closed here
# at the boundary only).
#
# THE END MARKER IS WRITTEN BY THE FILE, not by this routine: every file's last
# line is `sourced_to_end`. Bash returns from `.` the same way whether the file
# reached its end or ran a `return` halfway through it -- measured, bash 5.2:
# the status and everything after the `.` are the same -- so a marker written
# here after the `.` would say a file that returned early had run whole. The
# marker carries the line it was written from, and what is asked is that the
# last marker recorded is the file's own, written from its last line. A marker
# asked only for its presence would pass a file that wrote one early and then
# returned (round 1 of the review of PR #220). Counting the lines that read
# `sourced_to_end` would not close that: `sourced_to_end; return 0` is not such
# a line, and it returns early all the same. The line the call was made from is
# what the marker is meant to attest, so it is the thing asked. An `exit` ends the run before anything here can ask, so the driver's
# EXIT trap asks it (SUITE_EXIT_CODE). A file sourced outside this shell --
# inside a ( ) or a $( ) -- writes no marker, because `sourced_mark` writes only
# from $SOURCED_SHELL, the shell the driver runs in, as `record` does; so its
# checks, which would print and go uncounted, are a FAIL instead.
#
# The names it keeps are prefixed, because a file it sources shares them: a
# check file assigning `f` at its top level, as several do, would otherwise
# change which file this routine asks about next. What a file does to this
# routine's positional parameters it does to its own: `.` hands the file this
# function's, so a check file reads no `$1` at its top level. And a `declare`
# at a file's top level declares a variable local to this routine, not a global:
# the #106 section's `declare -A INV_DEP` and its three siblings are such, and
# they work because every reader of them runs inside this call. A variable
# read after the last file has run -- by the driver's verdict, say -- has to be
# declared in the driver or with `declare -g`.
source_checks() {  # source_checks <dir> <file>... -- source each file of <dir>, in order, into this shell
  local sc_dir=$1 sc_file sc_partial sc_held sc_name sc_value sc_strict
  shift
  [ -n "$SOURCED" ] || { sourcing_fail 'there is no sourcing record, so nothing can say what ran'; return 1; }
  while IFS= read -r sc_file; do
    # A file on the list that this partial run did not choose is not a stray.
    case " $* $SUITE_LIBRARY ${SUITE_UNCHOSEN-} " in *" $sc_file "*) continue ;; esac
    sourcing_fail '%s is under %s and on no list the driver sources, so no check in it runs' \
      "$sc_file" "$sc_dir"
  done < <(cd -- "$sc_dir" 2>/dev/null && find . ! -type d | sed 's|^\./||' | LC_ALL=C sort)
  for sc_file; do
    REQ=
    if [ ! -f "$sc_dir/$sc_file" ]; then
      sourcing_fail '%s is on the list the driver sources and is not a file in %s, so no check in it ran' \
        "$sc_file" "$sc_dir"
      continue
    fi
    [ "$(tail -n 1 -- "$sc_dir/$sc_file")" = sourced_to_end ] \
      || sourcing_fail '%s does not end with the line sourced_to_end, so nothing can say it ran to its end' \
           "$sc_file"
    # A chosen issue file of a partial run is sourced under `set -u`, with its
    # stderr kept; see `strict_after`. The option is on around both readings of
    # the shell's state, so that a file which turns it off is still a change.
    sc_strict=
    case $sc_file in
      GH-*.sh|AG-*.sh)
        [ -z "${SUITE_PARTIAL-}" ] || [ "$BASHPID" != "$$" ] || sc_strict=1 ;;
    esac
    record_before
    [ -z "$sc_strict" ] || { : > "$SUITE_STRICT_ERR"; set -u; }
    shell_state "$SOURCED.before"
    sc_partial=${SUITE_PARTIAL-} sc_held=${SUITE_PARTIAL_AT_HEAD-}
    sourced_mark start "$sc_dir/$sc_file"
    if [ -n "$sc_strict" ]; then
      SUITE_STRICT_FILE=$sc_file
      . "$sc_dir/$sc_file" 2>> "$SUITE_STRICT_ERR"
    else
      . "$sc_dir/$sc_file"
    fi
    REQ=
    shell_state "$SOURCED.after"
    [ -z "$sc_strict" ] || { set +u; strict_after "$sc_file"; }
    cmp -s "$SOURCED.before" "$SOURCED.after" \
      || sourcing_fail '%s left the shell changed:\n%s' "$sc_file" \
           "$(diff "$SOURCED.before" "$SOURCED.after" | sed -n 's/^< /         was: /p; s/^> /         now: /p')"
    [ "$(tail -n 1 -- "$SOURCED" 2>/dev/null)" = "end $sc_dir/$sc_file $(sed -n '$=' -- "$sc_dir/$sc_file")" ] \
      || sourcing_fail '%s did not run to its last line in this shell: it returned early, or was sourced in a subshell, and the last marker recorded is not its end marker written from its last line' \
           "$sc_file"
    # Against the values before this file, so that the file that changed one is
    # the one named. Each is put back where this routine sees it.
    for sc_name in "SUITE_PARTIAL=$sc_partial" "SUITE_PARTIAL_AT_HEAD=$sc_held"; do
      sc_value=${sc_name#*=}
      sc_name=${sc_name%%=*}
      [ "${!sc_name-}" != "$sc_value" ] || continue
      REQ=AG-309.3
      fail static '%s changed %s, which says what kind of run this is, from "%s" to "%s"' \
        "$sc_file" "$sc_name" "$sc_value" "${!sc_name-}"
      REQ=
      printf -v "$sc_name" '%s' "$sc_value"
    done
    record_after "$sc_file"
  done
}
# A FAIL of the routine's, under its own requirement and no other, which it
# leaves untagged after -- the file after it opens untagged anyway.
sourcing_fail() {  # sourcing_fail <format> [arguments...]
  REQ=GH-204.6
  fail static "$@"
  REQ=
}
# What a file the routine sources must leave as it found it, a line each:
# every `set -o` and `shopt` option, the working directory, the umask and every
# trap. The driver's `trap ... EXIT` is in it before every file and after, so it
# is expected state and not a change. Written to a file by this shell, in a
# group and not through a $( ): a command substitution reads errexit as off
# whatever this shell has it set to (measured, bash 5.2; a ( ) subshell keeps
# it), so a `set -e` left behind would not show.
shell_state() {  # shell_state <out> -- `set +o`, `shopt -p`, the directory, the umask and `trap -p`
  { set +o; shopt -p; printf 'directory %s\n' "$PWD"; umask; trap -p; } > "$1"
}
# The sourcing record, $SOURCED: "start <file>" and "end <file> <line>", a line
# each, written from $SOURCED_SHELL and from no subshell of it.
sourced_mark() {  # sourced_mark <start|end> <file>
  [ -n "$SOURCED" ] && [ "$BASHPID" = "$SOURCED_SHELL" ] || return 0
  printf '%s %s\n' "$1" "$2" >> "$SOURCED"
}
# THE LAST LINE OF EVERY FILE source_checks SOURCES, and nothing else: the file
# that calls it, and the line it was called from, which is that file's last
# only if the file reached its end. BASH_LINENO[0] is the line in the sourced
# file, not in the driver (measured, bash 5.2).
sourced_to_end() {  # sourced_to_end -- the end marker of the file that calls it
  sourced_mark end "${BASH_SOURCE[1]} ${BASH_LINENO[0]}"
}
# THE ROUTINE, DRIVEN AGAINST FIXTURES (#204's, here since #295's issue file
# became its second caller). Each fixture runs `source_checks` in a subshell of
# its own, with a record of its own, and names that subshell as the one that
# records -- the driver's $SOURCED_SHELL is this shell -- so what it writes is
# its own, and a FAIL it
# prints is the one asserted and is not recorded, as in the #98 self-test. The
# FAIL prefix is rewritten on the way out, because the #104 section reads this
# suite for a quoted line opening with a result word.
sourcing_run() {  # sourcing_run <dir> <file>... -- what source_checks printed, REQ after it, and its record
  ( cd -- "$(dirname -- "$1")" || exit 1
    umask 022
    # A trap of its own, because a subshell shows its parent's traps only until
    # it sets one, and then drops them all from `trap -p` (measured, bash 5.2):
    # the first trap a fixture set would otherwise read as every other removed.
    trap ':' EXIT
    SOURCED="$1.record"; : > "$SOURCED"; SOURCED_SHELL=$BASHPID; SUITE_LIBRARY=library.sh
    # A fixture's directory holds none of the files a partial run left unchosen.
    SUITE_UNCHOSEN=
    # Entered with a tag already set, as a driver that left one would: the first
    # file must open without it, which only the clear before each file gives --
    # the one after each file cannot reach the first.
    REQ=GH-0
    source_checks "$@" > "$1.out"
    sed 's/^  FAIL /FAIL: /' "$1.out"
    printf 'REQ=[%s] after the last file\n' "$REQ"
    sed 's/^/record: /' "$SOURCED" )
}

# THE LIST THE DRIVER HANDS source_checks, derived and never written (#295): the
# unsplit file, then every issue file of <dir> -- `GH-<n>.sh`, <n> digits with
# no leading zero -- in ascending numeric order of <n>, a name a line. The
# end-of-run file is not on it; the driver names that one after it. Nothing else
# in <dir> is: a merge's `GH-166.sh.orig`, an editor's swap file, `GH-12a.sh`,
# `GH-012.sh` and `notes.sh` are left off, so `source_checks` fails the run on
# each as a file on no list and never sources it. That refusal is the guard; a
# glob handed straight to the routine would have sourced whatever lay there.
#
# It was a line of the driver's, SUITE_CHECKS, that every branch adding an issue
# file appended to, so any two such branches conflicted on it. Sorted by number
# the order is one nobody chose, which is why ADR 0004 had rejected a listing;
# it is fixed, though, so a file that depends on it is red on the pull request
# that adds it and never a flake, and before it was taken the whole suite ran in
# the list's order, ascending and descending, and agreed row for row (ADR 0006).
#
# A directory it cannot list returns 1 and prints nothing, so the driver can
# stop rather than source the unsplit file alone: `source_checks` lists the
# same directory to find strays, and would find none there either. So does a
# stage of the pipeline that fails, which pipefail -- local to this function
# through `local -` -- turns into the function's status rather than a list cut
# short (review of this change).
#
# WHAT IT GIVES UP, named. The hand-written list failed the run on an issue
# file it named that was not there; a derived list cannot name a file that is
# gone, so deleting an issue file is silent here. What is left to see it is
# the #205 check that every generated entry is declared by a file the run
# sourced, which reaches only a file that declared one -- and the old list was
# silent too whenever the deletion took the name off the list with it. And a
# symlink or other non-directory named `GH-<n>.sh` is sourced like a file.
# TWO FAMILIES OF ISSUE FILE SINCE AG-2: `GH-<n>.sh`, clause-and-effect's
# issues, carried and closed, and then `AG-<n>.sh`, agent-guards' own, each
# family in ascending order of <n>. Every carried file comes first, so a file
# of agent-guards' runs after every check it was carried beside, and adding
# one moves no carried file's place.
suite_checks() {  # suite_checks <dir> -- the unsplit file, then every issue file of <dir>, GH- then AG-, each by number
  local - sc_names sc_issues sc_fam sc_list
  set -o pipefail
  sc_names=$(cd -- "$1" 2>/dev/null && find . -mindepth 1 -maxdepth 1 ! -type d \( -name 'GH-*.sh' -o -name 'AG-*.sh' \)) || return 1
  sc_list=
  for sc_fam in GH AG; do
    sc_issues=$(printf '%s\n' "$sc_names" | sed -n "s|^\./$sc_fam-\([1-9][0-9]*\)\.sh\$|\1|p" \
                  | LC_ALL=C sort -n | sed "s|.*|$sc_fam-&.sh|") || return 1
    [ -z "$sc_issues" ] || sc_list="$sc_list$sc_issues"$'\n'
  done
  printf '%s\n' unsplit.sh
  [ -z "$sc_list" ] || printf '%s' "$sc_list"
}

# THE NAMES `--only` GAVE, held to the list of check files (AG-309): printed in
# the list's order whatever order they were given in, space-separated, with
# status 0; or what is wrong with them, with status 1. A name is compared whole
# with one name of the list, so an argument holding two is neither.
chosen_checks() {  # chosen_checks <list> <name>...
  local - list=$1 name listed found out= IFS=$' \t\n'
  local -A seen=()
  set -f
  shift
  [ "$#" -gt 0 ] || { printf -- '--only names no file'; return 1; }
  for name; do
    case $name in
      "$SUITE_LIBRARY") printf '%s cannot be chosen: it is the helper library, which every run loads' "$name"; return 1 ;;
      "$SUITE_LAST") printf '%s cannot be chosen: every run sources it, after the last chosen file' "$name"; return 1 ;;
    esac
    found=
    for listed in $list; do [ "$name" != "$listed" ] || found=1; done
    [ -n "$found" ] || { printf '%s is not a check file of this suite' "$name"; return 1; }
    [ -z "${seen[$name]+set}" ] || { printf '%s is named twice' "$name"; return 1; }
    seen[$name]=1
  done
  for listed in $list; do
    [ -z "${seen[$listed]+set}" ] || out="$out${out:+ }$listed"
  done
  printf '%s' "$out"
}
# WHAT `generate-requirements.sh --check` LISTED, KEPT TO THE CHOSEN FILES
# (AG-309). The script reads every issue file, and a partial run sourced only
# some, so the IDs it lists are held to the declared ones only where the ID's
# issue file was chosen: `GH-205.1` is `GH-205.sh`'s. Takes the script's output
# with its `exit <n>` line, and prints `exit 0: <ids>`; an output that is not
# the report of a clean check is printed whole, so that the comparison shows it.
chosen_listed() {  # chosen_listed <--check output> <chosen file>...
  local - out=$1 id file ids= kept= tail=$'\nexit 0' IFS=$' \t\n'
  local head='generate-requirements.sh: every generated entry is its declaration: '
  set -f
  shift
  case $out in
    "generate-requirements.sh: no issue file declares an entry$tail") ;;
    "$head"*"$tail") ids=${out#"$head"}; ids=${ids%"$tail"} ;;
    *) printf '%s' "$out"; return ;;
  esac
  [[ $ids != *$'\n'* ]] || { printf '%s' "$out"; return; }
  for id in $ids; do
    for file; do [[ $file != "${id%%.*}.sh" ]] || kept="$kept${kept:+ }$id"; done
  done
  printf 'exit 0: %s' "$kept"
}

# EVERY SECTION HEADING HAS A ROW UNDER IT. `section` writes each heading down
# with the number of rows the ledger held when it was printed, and a heading
# the next one follows with no row recorded between them -- or that the ledger
# ends on -- is a heading of nothing. A `---` subheading is printed with `echo`
# and is not written down, so its rows count for the `===` heading above it.
heading_mark() {  # heading_mark <heading>
  [ -n "$HEADINGS" ] && [ -n "$LEDGER" ] && [ "$BASHPID" = "$$" ] || return 0
  printf '%s\t%s\n' "$(wc -l < "$LEDGER")" "$1" >> "$HEADINGS"
}
sections_without_rows() {  # sections_without_rows <headings record> <ledger> -- each heading with no row under it
  awk -F'\t' -v total="$(wc -l < "$2")" '
    { at[NR] = $1; name[NR] = $2 }
    END { for (i = 1; i <= NR; i++) if (((i < NR) ? at[i + 1] : total) == at[i]) print name[i] }' "$1"
}

# THE GENERATED ENTRIES (#205). A `GH-` entry outside the legacy set is declared
# by `requirement` in an issue file, and its file under requirements/ is written
# from that declaration by generate-requirements.sh. These two read the record
# the run kept of what it declared and pinned -- $SUITE_DECLARED, a record per
# `requirement` call, `<ID> TAB <issue file> TAB <body>` ended by a NUL, and
# $SUITE_PINNED, a line per `shape_pin` or `variants_pin` call, `<shape|variants> TAB
# <issue file> TAB <tokens>` -- and print what does not hold, a line each,
# sorted, and nothing when all of it does. Each is driven against a fixture in
# the #205 issue file, and against this repository at the end of the run.
#
# Each file is held to the declaration as BASH read it when the suite ran the
# issue file, not as the generator reads the text, so the generator's reading
# is not the expectation its output is held to; the generator's own check,
# beside this one, is where the two readings meet.
# The grammar of a generated entry's ID, for the two helpers below; the
# generator's awk spells it again, since it is a program of its own (#223). A
# function and not a variable, since the library defines functions and nothing
# else.
generated_id() {  # generated_id <ID> -- true when it is GH-<n>, GH-<n>.<m>, AG-<n> or AG-<n>.<m>
  local re='^(GH|AG)-[1-9][0-9]*([.][1-9][0-9]*)?$'
  [[ $1 =~ $re ]]
}
# THE CLOSED SET (AG-2), the fourth argument: a `GH-` ID outside it is refused
# wherever it is declared, since `GH-` is clause-and-effect's numbering. Given
# as empty, no `GH-` ID is refused for it, which is how the fixtures written
# before AG-2 still ask what they asked.
# A PARTIAL RUN (AG-309), the fifth argument given as anything: the files it did
# not choose declared nothing it saw, so a file outside the legacy set that
# nothing declares is not asked about. Everything else is.
generated_bad() {  # generated_bad <declared record> <requirements dir> <legacy literal> [<closed GH- literal> [<partial>]]
  local - rec id file body want seen=' ' legacy closed f n fam label partial=${5-} IFS=$' \t\n'
  set -f
  legacy=" $(printf '%s ' $3)"
  closed=" $(printf '%s ' ${4-})"
  {
    while IFS= read -r -d '' rec; do
      id=${rec%%$'\t'*}; rec=${rec#*$'\t'}
      file=${rec%%$'\t'*}; body=${rec#*$'\t'}
      if ! generated_id "$id"; then
        printf '%s: declared in %s, and not an ID of the grammar GH-<n>, GH-<n>.<m>, AG-<n> or AG-<n>.<m>\n' "$id" "$file"; continue
      fi
      case "$seen" in *" $id "*) printf '%s: declared a second time, in %s\n' "$id" "$file"; continue ;; esac
      # An empty body is what `requirement` records when it is called with no
      # heredoc, since the driver's stdin is /dev/null (#223); named as what it
      # is, and not as a file that is not its declaration. Empty and not "no
      # field", which would be a copy of the field grammar GH-223.2 counts.
      if [[ -z $body ]]; then
        printf '%s: declared in %s with no fields\n' "$id" "$file"; seen="$seen$id "; continue
      fi
      seen="$seen$id "
      case "$legacy" in *" $id "*) printf '%s: declared in %s, and a legacy entry, which stays hand-written\n' "$id" "$file"; continue ;; esac
      if [[ -n ${4-} && $id == GH-* && $closed != *" $id "* ]]; then
        printf '%s: declared in %s, and a GH- ID outside the closed set; GH- is clause-and-effect'"'"'s numbering, and a new entry is AG-<n>\n' "$id" "$file"; continue
      fi
      # An entry of #<n> is declared in #<n>'s issue file and in no other, which
      # is what "its issue file" means (review of PR #222, round 5). An AG-
      # entry's issue is named AG-<n>, since `#<n>` in this suite is
      # clause-and-effect's.
      fam=${id%%-*}; n=${id#*-}; n=${n%%.*}
      if [[ $fam == GH ]]; then label="#$n"; else label="$fam-$n"; fi
      if [[ $file != "checks/$fam-$n.sh" ]]; then
        printf '%s: declared in %s, where an entry of %s is declared in checks/%s-%s.sh\n' "$id" "$file" "$label" "$fam" "$n"; continue
      fi
      want="### $id"$'\n'"$body- generated: $file"$'\n'
      # Compared with cmp and not in a command substitution, which drops a NUL:
      # a file with one inserted read as its declaration (review of PR #222,
      # round 5).
      if [ ! -f "$2/$id.md" ]; then
        printf 'requirements/%s.md: declared in %s, and not written\n' "$id" "$file"
      elif ! cmp -s -- "$2/$id.md" <(printf '%s' "$want"); then
        printf 'requirements/%s.md: not, byte for byte, its declaration in %s\n' "$id" "$file"
      fi
    done < "$1"
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      id=${f%.md}
      case "$legacy" in
        *" $id "*) grep -q '^- generated:' -- "$2/$f" \
                     && printf 'requirements/%s: a legacy entry carrying a generated field, which only a declared entry'"'"'s file carries\n' "$f" ;;
        *) case "$seen" in
             *" $id "*) ;;
             *) [[ -n $partial ]] \
                  || printf 'requirements/%s: outside the legacy set, and no issue file the suite ran declares it\n' "$f" ;;
           esac ;;
      esac
    done < <(set +f; cd -- "$2" 2>/dev/null && for f in GH-*.md AG-*.md; do [ -f "$f" ] && printf '%s\n' "$f"; done)
    for id in $3; do
      [ -f "$2/$id.md" ] || printf '%s: a legacy entry with no file, where an ID is never deleted\n' "$id"
    done
  } | LC_ALL=C sort
}
# THE CHECKSUM LITERALS (#200's, here since #223's issue file became its
# second caller). Each token that the split set beside <dir> does not bear out,
# as ` ID:absent` or ` ID:changed(now ID:<cksum>:<length>)`. A changed entry
# says the token it has now, so that the red says how to move it (rev-agent-200,
# round 4 of PR #210); whether the change was meant is the reviewer's to say,
# not this line's. A function so that a fixture can ask it that, which a loop
# over this repository's own entries -- none of them changed -- never could.
# The literal is split on blanks and not globbed, whatever the caller left
# (#223); it turned globbing back on at its end whatever it found until then.
split_moved_bad() {  # split_moved_bad <requirements dir> <literal>
  local - tok id now bad= IFS=$' \t\n'
  set -f
  for tok in $2; do
    id=${tok%%:*}
    if [ ! -f "$1/$id.md" ]; then
      bad="$bad $id:absent"
    else
      now=$(cksum < "$1/$id.md" | awk '{ print $1 ":" $2 }')
      [ "$now" = "${tok#*:}" ] || bad="$bad $id:changed(now $id:$now)"
    fi
  done
  printf '%s' "$bad"
}
# What the pins get wrong: a generated entry in either shared literal, which is
# the hunk every loop edited until the pins (#211); a pin naming an entry no
# issue file declares, or one another issue file declares; an entry pinned twice
# of one kind; and a declared entry with no shape pin. Whether the pinned tokens
# are what the entries say is the comparison each shared literal already had,
# which the end of the run hands them to.
pins_bad() {  # pins_bad <declared record> <pinned record> <shape literal> <scope literal> <legacy literal>
  local - rec id file kind tok legacy IFS=$' \t\n'
  local -A declared=() pinned=()
  set -f
  legacy=" $(printf '%s ' $5)"
  {
    # A declaration whose ID is out of grammar is skipped, since
    # `generated_bad` names it and no pin can make it right. The empty ID among
    # them has to be: made a subscript it is `bad array subscript`, which ends
    # this group before it has printed a line, so every finding below goes
    # unprinted and the run reads it as none.
    while IFS= read -r -d '' rec; do
      id=${rec%%$'\t'*}; rec=${rec#*$'\t'}
      generated_id "$id" || continue
      [[ -n ${declared[$id]+set} ]] || declared[$id]=${rec%%$'\t'*}
    done < "$1"
    for tok in $3; do
      id=${tok%%:*}
      [[ $id == GH-* && $legacy != *" $id "* ]] \
        && printf '%s: in REQUIREMENT_SHAPE, which holds the legacy entries; a generated entry'"'"'s shape is pinned in the issue file that declares it\n' "$id"
    done
    for tok in $4; do
      id=${tok%%:*}
      [[ $id == GH-* && $legacy != *" $id "* ]] \
        && printf '%s: in INV_SCOPE, which holds the legacy entries; a generated entry'"'"'s variants are pinned in the issue file that declares it\n' "$id"
    done
    while IFS=$'\t' read -r kind file rec; do
      for tok in $rec; do
        id=${tok%%:*}
        if [[ -z $id ]]; then
          printf '%s: a pin with no ID, in %s\n' "$tok" "$file"; continue
        fi
        if [[ -z ${declared[$id]+set} ]]; then
          printf '%s: its %s pinned in %s, and no issue file declares it\n' "$id" "$kind" "$file"
        elif [[ ${declared[$id]} != "$file" ]]; then
          printf '%s: its %s pinned in %s, and declared in %s, where its pin belongs\n' "$id" "$kind" "$file" "${declared[$id]}"
        fi
        if [[ -n ${pinned[$kind:$id]+set} ]]; then
          printf '%s: its %s pinned a second time, in %s\n' "$id" "$kind" "$file"
        fi
        pinned[$kind:$id]=1
      done
    done < "$2"
    for id in "${!declared[@]}"; do
      [[ $legacy == *" $id "* || -n ${pinned[shape:$id]+set} ]] \
        || printf '%s: declared in %s, and its shape pinned nowhere\n' "$id" "${declared[$id]}"
    done
  } | LC_ALL=C sort
}
# The tokens of a shape or scope literal whose ID is in the legacy set, or is
# not, sorted and a space after each: how the #141 comparison keeps to the
# legacy entries and the end of the run to the generated ones, since the
# derivation reads both.
legacy_tokens() {  # legacy_tokens <in|out> <legacy literal> <tokens>
  local - tok legacy IFS=$' \t\n'
  set -f
  legacy=" $(printf '%s ' $2)"
  for tok in $3; do
    if [[ $legacy == *" ${tok%%:*} "* ]]; then
      [ "$1" = in ] && printf '%s\n' "$tok"
    else
      [ "$1" = out ] && printf '%s\n' "$tok"
    fi
  done | LC_ALL=C sort | tr '\n' ' '
}
# The directory generate-requirements.sh is run over when it is held to this
# suite: the issue files from the suite's side and requirements/ from the
# judged side, each a symbolic link. The script reads both out of one hooks
# directory, and the two sides are one directory until an override parts them.
# Under CHECK_HOOKS_DIR the issue files are the tooling, whose text is read off
# $SUITE_DIR and never off the copy, and they are what this run sourced and
# declared. Reading the copy's instead asks the copy for a checks/ directory
# the override guard does not require, and a copy without one turned the
# GH-205.2 row red for that reason alone (review of PR #222, round 3). And
# check-hooks.sh from the suite's side too, since #223: the script reads the
# legacy set out of it, and the driver is the tooling as the issue files are.
# Prints the directory.
generator_view() {  # generator_view <suite dir> <hooks dir> <into>
  rm -rf -- "$3" && mkdir -p -- "$3" \
    && ln -s -- "$1/checks" "$3/checks" && ln -s -- "$1/check-hooks.sh" "$3/check-hooks.sh" \
    && ln -s -- "$2/requirements" "$3/requirements" \
    && printf '%s' "$3"
}
# THE HOST'S CONFIGURATION IN A FIXTURE PROJECT OF ITS OWN (AG-1). The hooks
# read the protected folders from the project's .claude/agent-guards.json, so
# a check that hands a hook a project directory other than the host's -- a main
# checkout and a linked worktree of its own, an ancestor, a heading fixture --
# hands it clause-and-effect's three folders only if that directory holds the
# same file. Copied from fixtures/host/, read off $SUITE_DIR and never $HOOKS,
# for THE HOST IS A FIXTURE's reason; a linked worktree needs its own copy,
# since no fixture commits it.
host_config() {  # host_config <project dir>... -- each gets the host's .claude/agent-guards.json
  local d
  for d in "$@"; do
    mkdir -p -- "$d/.claude" && cp -- "$SUITE_DIR/fixtures/host/.claude/agent-guards.json" "$d/.claude/" || {
      echo "the host's configuration was not copied into $d; the checks against it would prove nothing" >&2
      exit 1
    }
  done
}
# GENERATOR FIXTURES, for the issue files that drive generate-requirements.sh
# against a hooks directory of their own: #205's, and #223's, which made them
# library functions as their second caller. A fixture's declarations are
# written with an `@` in front of the word, taken off as the file is made, so
# that no line of the calling file opens a declaration it does not mean.
issue_fixture() {  # issue_fixture <file> -- stdin, with the @ taken off each @requirement
  mkdir -p "$(dirname -- "$1")"
  sed 's/@requirement/requirement/' > "$1"
}
generator_run() {  # generator_run [--check] <dir> -- what the script printed, and its status
  bash "$HOOKS/generate-requirements.sh" "$@" 2>&1; printf 'exit %s' "$?"
}
# The legacy set the script reads, by name, out of the check-hooks.sh beside
# checks/ (#223), written the one way the driver writes it. A fixture that
# means a malformed literal writes its own.
legacy_fixture() {  # legacy_fixture <dir> <legacy IDs> -- <dir>/check-hooks.sh, holding only the literal
  printf "REQUIREMENTS_LEGACY='\n%s\n'\n" "$2" > "$1/check-hooks.sh"
}
# WHERE THE TAGS AND THE RECORD DIFFER (AG-311), a line for each, over the
# requirements named: <tags> is what `mutate-hooks.sh --tags` printed, <slices>
# which rows of <ledger> each file recorded, as record_after writes them. The
# end-of-run file is left out on both sides: it runs with every partial run, so
# no row needs it. A requirement that neither side holds is named too, so that
# nothing read does not compare as agreement.
tags_against_record() {  # tags_against_record <tags file> <named IDs> <slices file> <ledger file>
  awk -v named="$2" -v tags="$1" -v slices="$3" -v ledger="$4" '
    BEGIN {
      n = split(named, w, /[ \t\n]+/)
      for (i = 1; i <= n; i++) if (w[i] != "") want[w[i]] = 1
      while ((getline line < tags) > 0) {
        split(line, t, " ")
        if ((t[1] in want) && t[2] != "end-of-run.sh") tagged[t[1] SUBSEP t[2]] = 1
      }
      while ((getline line < slices) > 0) {
        split(line, t, "\t")
        for (r = t[2] + 1; r <= t[3]; r++) of[r] = t[1]
      }
      r = 0
      while ((getline line < ledger) > 0) {
        r++
        if (!(r in of) || of[r] == "end-of-run.sh") continue
        split(line, t, "\t")
        m = split(t[1], id, " ")
        for (i = 1; i <= m; i++) if (id[i] in want) recorded[id[i] SUBSEP of[r]] = 1
      }
      for (k in tagged) {
        split(k, t, SUBSEP); held[t[1]] = 1
        if (!(k in recorded)) print t[1] ": tagged in " t[2] ", which recorded no result for it"
      }
      for (k in recorded) {
        split(k, t, SUBSEP); held[t[1]] = 1
        if (!(k in tagged)) print t[1] ": " t[2] " recorded a result for it and holds no tag for it"
      }
      for (k in want)
        if (!(k in held)) print k ": no check file is tagged with it and none recorded a result for it"
    }' | LC_ALL=C sort
}
# A COPY OF THE MUTATION HARNESS WHOSE REGISTRY IS THE ROWS GIVEN, with an empty
# table of seconds, and nothing else of it changed, for the #193, #272 and
# AG-311 issue files to drive against files of their own (#193). The table is
# emptied because the directory holds none of the files it names, and an entry
# for a file that is not there is an error. The harness reads everything relative to its own directory,
# so a copy in a fixture directory applies its rows to that directory's files and
# runs the check-hooks.sh written beside it. What is beside it is the caller's to
# write. The rows replace the registry heredoc's body whole; a copy that still
# holds a line of the real registry, or none of the rows, would drive the real
# rows or nothing, so the caller holds the copy's registry to its literal before
# reading anything the copy prints.
harness_fixture() {  # harness_fixture <dir> <rows> -- <dir>/mutate-hooks.sh, registering <rows> alone
  mkdir -p "$1" || return 1
  HF_ROWS=$2 awk '
    /^MUTATIONS=\$\(cat <</ { print; print ENVIRON["HF_ROWS"]; body = 1; next }
    /^FILE_SECONDS=\$\(cat <</ { print; table = 1; next }
    body && /^MUTATIONS$/ { body = 0 }
    table && /^TIMES$/ { table = 0 }
    !body && !table' "$SUITE_DIR/mutate-hooks.sh" > "$1/mutate-hooks.sh"
}
# The registry of such a copy, read the way the #107 section reads the real one.
harness_rows() {  # harness_rows <harness> -- the body of its registry heredoc
  awk '/^MUTATIONS=\$\(cat <</ { f = 1; next }
       f && /^MUTATIONS$/ { exit }
       f' "$1"
}
# THE DECLARATION, as bash reads it (#205; here since #215's issue file became
# its second caller). The fields arrive on stdin from a quoted heredoc, so
# nothing in them is expanded, and they are recorded with the issue file that
# declared them -- the path under .claude/hooks/, which is what the `generated`
# field of the file names. BASH_SOURCE[1] is the file the call was made from,
# wherever this function is defined. Nothing is judged here: an ID out of
# grammar or declared twice is recorded all the same, and the end of the run
# says so, with its tag, where a `fail` here would carry whatever tag stood
# before the declaration.
requirement() {  # requirement <ID> -- declare a generated GH- entry; its fields on stdin
  local body=
  # A call with no heredoc reads the stdin the call inherits. Under the driver
  # that is /dev/null, which the driver makes it before any issue file is
  # sourced (#223), so the call records an empty body and the end of the run
  # names the entry as declared with no fields; before that it read whatever
  # the suite was started with -- the rest of the registry, under
  # mutate-hooks.sh -- or waited on a pipe that stayed open. A terminal is still
  # not read, for a caller outside the driver.
  [ -t 0 ] || IFS= read -r -d '' body
  printf '%s\t%s\t%s\0' "$*" "${BASH_SOURCE[1]#"$SUITE_DIR"/}" "$body" >> "$SUITE_DECLARED"
}
# THE PINS, #211's decision: the second copy of an entry's shape, and of its
# variants keyword when it is in the invariance families' scope, written in the
# issue file that declares it rather than in REQUIREMENT_SHAPE and INV_SCOPE,
# which every loop used to edit. The tokens are those literals' own,
# `<ID>[:<keyword>]`, and are recorded one line per call, whitespace folded.
# `variants_pin`, its twin for the variants keyword, came here from the #205
# issue file when #144's issue file became its second caller.
shape_pin() {  # shape_pin '<ID>[:<shape>]...' -- the shape of entries this issue file declares
  local - IFS=$' \t\n'
  set -f
  printf 'shape\t%s\t%s\n' "${BASH_SOURCE[1]#"$SUITE_DIR"/}" "$(printf '%s ' $*)" >> "$SUITE_PINNED"
}
variants_pin() {  # variants_pin '<ID>:<keyword>...' -- the variants of entries this issue file declares
  local - IFS=$' \t\n'
  set -f
  printf 'variants\t%s\t%s\n' "${BASH_SOURCE[1]#"$SUITE_DIR"/}" "$(printf '%s ' $*)" >> "$SUITE_PINNED"
}
# THE READER OF A HEADER'S PROSE (#183's, a function since #215's issue file
# became its second caller). Comment lines on stdin, one line of prose out: the
# `#` and up to three blanks after it taken off each line, the lines joined, and
# every run of spaces squeezed to one. A pin on hand-wrapped prose reads a
# reflow and not the file, because a phrase crosses a line break wherever the
# wrap falls; and every reflow ends in this one function, because a second copy
# of the reader is a second rule of what rewrapping may do. Since #192 a pin on
# prose reads `prose_reflow` below, which normalises blanks and then calls this,
# so what rewrapping may do is this function plus that one line; the readers
# that still pipe into this directly are #323's. #215's first reader took
# `# ?` off and squeezed nothing, so a trailing blank or a deeper indent turned
# its pins red where $MUT_PROSE's stayed green; review of #215's pull request
# measured both.
#
# A WORD BROKEN AT A HYPHEN IS REJOINED. A line that ends in a letter or digit
# and a hyphen, blanks after it allowed, is joined to the next with no blank,
# so `2026-09-` over `26` reads as a date and `byte-` over `identical` as one
# word; the join with a blank split both, a record written that way passed
# GH-215's counts, and a rewrap that broke `DEV-LOG` turned its paragraph pin
# red (review of #215's pull request, fourth round). Only at a line's end, so a
# hyphen followed by a blank inside a line stays as written; and not after a
# hyphen, so ` --` ending a line is still a dash. The trade: a suspended hyphen
# at a line's end, `pre-` over `and post-`, reads as `pre-and`. None stood in
# the harness's header when this was written.
comment_reflow() {  # comment_reflow -- comment lines on stdin, their prose on one line out
  sed -e 's/^#[ \t]\{0,3\}//' \
    | sed -e ':a' -e '/[[:alnum:]]-[ \t]*$/{N;s/-[ \t]*\n[ \t]*/-/;ba' -e '}' \
    | tr '\n' ' ' | tr -s ' '
}

# THE RULE FOR A PIN ON PROSE (#192), stated here once: a pin whose literal
# holds a blank and whose file is prose -- Markdown, or a comment -- reads the
# file through `prose`, while a pin on code reads the lines, and so does a pin
# on prose whose literal needs a line's opening `#`, with a comment saying so.
#
# Why: `written`, `unarmed` and `prose_count` grep a file's lines, so a phrase
# matches only where the wrap happens not to fall inside it. An absence pin
# then reads ok with the phrase standing in the file, the permitting direction
# and silent; a presence pin goes red on a rewrap that changed no word. GH-70.3
# was the instance: `four acts` re-added to the branch-hygiene skill across a
# line break, and the whole suite passed (#192, measured on PR #183's branch at
# d86223b). The suite had found the class three times before and fixed the
# instance each time -- a `flatten` helper beside GH-97.2, $MUT_PROSE, and the
# left-open pins of #184 -- which is why it is a rule here and not a fourth
# fix.
#
# WHAT `prose` READS THAT comment_reflow ALONE DOES NOT. Before the reflow,
# `prose_reflow` turns a tab, a carriage return, a vertical tab and a form feed
# into a blank, and takes the blanks off each line's start. The first is what
# `flatten` did, `tr -s '[:space:]'`, before #192 retired it: comment_reflow
# squeezes only spaces, so a tab inside a wrapped phrase split it, and GH-97.2's
# absence over CONTEXT.md read ok with the phrase standing there (review of
# #192's branch, round 1: red on origin/dev-05, green on the branch). The second
# is what makes an INDENTED comment prose: comment_reflow takes a `#` only at
# column 0, so a phrase wrapped across two comment lines inside a function read
# with a `#` in it, and an absence pin on a hook's prose read ok with the
# phrase re-added there (same review, over report-stale-branches.sh and
# no-work-on-stale-branch.sh). A presence pin may name where today's text sits;
# an absence pin has to read wherever the text can be put back, which is any
# comment. comment_reflow itself is left as it was: #192 keeps its behaviour,
# and its other readers are held to it.
#
# WHAT `prose` CANNOT READ. It takes a `#` off a line opening with one, blanks
# before it or not, so a heading's `##` loses a mark and a pin on it goes red;
# a heading is one line, which is why such a pin stays on the lines. The same
# holds of a `#` a wrap puts at a line's start in the middle of a sentence,
# `pull request` over `#N`, which reads as `pull request N`: a literal holding
# a `#` is found only where no wrap falls just before it, so a presence pin on
# one can go red on a rewrap, and an absence pin on one would read ok. None of
# the latter stood in the suite when this was written.
#
# THE FIXTURE IS WRITTEN ONLY WHEN ITS PROSE HOLDS A WORD, and otherwise
# removed, so `written` and `unarmed` over it find no file: `unarmed` fails
# naming grep's status 2, and `written` fails as it does for a literal not
# found. An extraction that found nothing, a file of blank lines, a
# directory and a path that is not there all reach that arm rather than a
# reflow of blanks, over which `unarmed` would read ok. An empty file, a file
# with no prose in it and a failed extraction all reflow alike, so once
# reflowed the difference is gone; `unarmed` passes a zero-byte file it was
# handed, by design (#256), and so is never handed one from here.
# comment_reflow turns an empty line into one blank, which is why the question
# is a word and not a size (review of #192's branch). The path mirrors the
# source's under $FIXTURES/prose, so a failure names the file it read.
#
# AND ONLY FROM AN ABSOLUTE PATH. `written` and `unarmed` refuse a relative
# name through `absolute_or_fail`, since one is read from this suite's own
# directory and not from the hooks under judgment (#142); behind `prose` they
# are handed the fixture's path, which is always absolute, so the refusal has
# to be made here. A relative source touches nothing and writes nothing, and
# the path printed for it is one nothing writes: under $FIXTURES/prose-refused,
# the name after `relative:` with each `/` spelled `%2F`, so it is one path
# component and never `.` or `..` -- `prose ..` without the prefix printed
# `prose-refused/..`, which stayed unresolved only while nothing had made that
# directory (review of #192's branch, round 5).
# Two earlier shapes were each wrong. The first ran `mkdir` and `rm -f` on the
# mirrored path before asking whether the source was absolute, so `prose
# ../suite-text`, from any directory, deleted $SUITE_TEXT (review of #192's
# branch, round 4, measured). Moving the `rm` inside the absolute arm alone
# would have left the mirrored path standing: a relative `tmp/x` names the
# fixture an earlier `prose /tmp/x` wrote, and `written` would read that.
prose_reflow() {  # prose_reflow -- prose on stdin, one line out: blanks normalised, then comment_reflow
  tr '\t\r\v\f' '    ' | sed -e 's/^ *//' | comment_reflow
}
prose() {  # prose <file> -- the path of <file> as prose_reflow reads it, written under $FIXTURES/prose
  local out
  case "$1" in
    /*) out="$FIXTURES/prose/${1#/}"
        mkdir -p -- "${out%/*}"
        rm -f -- "$out"
        if [ -f "$1" ]; then
          prose_reflow < "$1" > "$out"
          grep -q '[^[:space:]]' "$out" 2>/dev/null || rm -f -- "$out"
        fi ;;
    *) out="$FIXTURES/prose-refused/relative:${1//\//%2F}" ;;
  esac
  printf '%s\n' "$out"
}
# `prose_count` counts LINES, and a reflow is one line, so over `prose` it
# could no longer tell one saying from two. This counts OCCURRENCES of the
# literal in the reflow instead, so a pin that holds a count at 1 still goes
# red on a second copy. A status other than 0 and 1 prints the line
# `prose_count` prints for it, which no count equals.
prose_occurrences() {  # prose_occurrences <file> <literal> -- how many times its prose says it
  local reflowed found grep_status
  reflowed=$(prose "$1")
  found=$(grep -oF -- "$2" "$reflowed" 2>/dev/null)
  grep_status=$?
  case $grep_status in
    0) printf '%s\n' "$found" | grep -c '' ;;
    1) printf '0\n' ;;
    *) printf 'unread: grep exited %s on %s\n' "$grep_status" "$reflowed" ;;
  esac
}

# THE POINTER BESIDE THE DEV-BRANCH DERIVATION, the `for-each-ref` over
# refs/remotes/origin/dev- that the hooks share, read by #62's checks in the
# unsplit file; in the library since #192's issue file drives `beside` too.
#
# The comment block standing immediately above the derivation. `armed` would
# ask only whether a literal is somewhere in a file, and somewhere is not
# beside: a pointer that drifted to the head of either file would still satisfy
# grep while no longer standing where the derivation is read and edited, which
# is the whole of what a pointer is for. A blank line ends the block, so a
# pointer separated from the derivation does not count as beside it.
dev_pointer() {  # dev_pointer <file> -- the comment block above the derivation
  awk '/^#/ { block = block $0 "\n"; next }
       /for-each-ref.*refs\/remotes\/origin\/dev-/ { printf "%s", block; exit }
       { block = "" }' "$1" 2>/dev/null
}

# THE DEV-BRANCH DERIVATION AND canonical_dir, READ AS TEXT; in the library
# since AG-258's issue file, which holds the fourth copy of the one and the
# third of the other, became their second caller.
#
# A property of two files at once, which is what `armed` cannot express: it
# asks whether a file contains a constant, never whether two files agree. These
# two read what a file actually derives, so the copies can be compared with each
# other. Anchored on content rather than on a line range -- a line range goes
# stale the moment either file gains a line above it, and goes stale silently --
# and on what the derivation reads rather than on the name it assigns, so a
# second reader of those refs is counted rather than hidden behind the first.
#
# Two limits, both named because a check is evidence about what it names. The
# count finds readers spelled with for-each-ref, so one written as
# `git branch -r` would read the same refs uncounted -- the permitting
# direction, and the reason the pin below is there too. And it counts matching
# lines anywhere in the file, comments included, so quoting the pipeline in
# either hook's header turns the suite red although nothing has changed: the
# refusing direction, visible and one edit away.
dev_read_count() {  # dev_read_count <file> -- how many lines read the dev refs
  grep -cE 'for-each-ref.*refs/remotes/origin/dev-' "$1" 2>/dev/null
}

dev_derivation() {  # dev_derivation <file> -- the derivation, as written
  awk '/for-each-ref.*refs\/remotes\/origin\/dev-/ { inblock = 1 }
       inblock                                      { print }
       inblock && /tail -1\)/                       { inblock = 0 }' \
      "$1" 2>/dev/null
}

canonical_dir_text() {  # canonical_dir_text <file> -- the function, as written
  awk '/^canonical_dir\(\) \{$/ { f = 1 }
       f                        { print }
       f && /^\}$/              { exit }' "$1" 2>/dev/null
}

# The block is prose, so it is read through prose_reflow, by the rule for a
# pin on prose above: the two literals the unsplit file gives it are clauses of
# a wrapped comment, and each matched only while the wrap fell outside it.
beside() {  # beside <label> <file> <literal>
  if dev_pointer "$2" | prose_reflow | grep -qF -- "$3"; then
    pass static 'beside %s' "$1"
  else
    fail static '%s\n         expected the comment above the derivation in %s\n         to contain |%s|' \
           "$1" "$2" "$3"
  fi
}

# WHETHER A COPY OF THE TOKENISER SOURCES AS ITS ORIGINAL DOES: the status
# sourcing each returns, taken the same way, and the two compared. A fixture
# guard that loads a copy asks this, and not whether sourcing the copy returned
# 0 (#279): the tokeniser under check may itself source non-zero -- the
# registry row tokeniser-sources-non-zero is one that does -- and its copy is
# then a fixture working and not a fixture broken, and its own checks say what
# is wrong with it. Nor only whether a name is defined, which is what the
# two guards asked on this branch until round 1 of the review of PR #330
# measured the cost: a copy its builder broke -- an unterminated `if`
# appended, where every function is defined and sourcing returns 2 -- passed
# every half-library guard, and every check driving one was green. A copy the builder broke into the status its original
# already returns is not told apart from it; that is the limit, named.
copy_sources_as() {  # copy_sources_as <copy> <original> -- 1 and why on stdout when they source with different statuses
  local copy_status original_status
  bash -c '. "$1"' _ "$1" > /dev/null 2>&1
  copy_status=$?
  bash -c '. "$1"' _ "$2" > /dev/null 2>&1
  original_status=$?
  [ "$copy_status" = "$original_status" ] && return 0
  printf 'it sources with status %s, and the tokeniser it was copied from with %s' \
    "$copy_status" "$original_status"
  return 1
}

# The library present and loading, with exactly one function renamed away. Built
# by a call at the top level and named by convention, rather than returned from a
# substitution: an `exit 1` inside `$( )` kills the subshell and leaves the suite
# running, so a fixture guard written that way would report and then be ignored.
#
# Where the fixture goes, derived once. The builder below takes its directory
# from this rather than composing the same path a second time, and that is not
# tidiness: the first version of mk_halflib wrote
# `local hook="$1" fn="$2" dir="$FIXTURES/halflib-$fn-$hook"`, and `local`
# expands all of its arguments before it assigns any of them, so $fn and $hook
# were still empty and every fixture was built in one directory named
# `halflib--`. All four fixture guards passed -- they were asked about the
# directory that had been built, not about the one the checks would drive -- and
# thirteen checks reported ALLOW against a hook that was not there, which
# check_in read as permitted because it was not exit 2 (see `verdict`, where
# those thirteen would each FAIL today). A fixture guard that
# derives its own path proves nothing about the check beside it.
halflib_path() {  # halflib_path <hook> <cs_function> -- where that fixture sits
  printf '%s\n' "$FIXTURES/halflib-$1-$2/$1"
}
mk_halflib() {  # mk_halflib <hook> <cs_function>
  local hook="$1"
  local fn="$2"
  local target dir why
  target=$(halflib_path "$hook" "$fn")
  dir=$(dirname "$target")
  mkdir -p "$dir/lib"
  cp "$HOOKS/$hook" "$dir/"
  sed "s/^$fn()/cs_renamed_away()/" "$HOOKS/lib/command-scan.sh" > "$dir/lib/command-scan.sh"
  # Both directions on the rename, because a sed that matched nothing leaves a
  # complete library behind and the check using it would pass with no guard at
  # all -- which is how these hooks reached dev-05 in the first place.
  grep -q '^cs_renamed_away()' "$dir/lib/command-scan.sh" || {
    echo "the half-library for $hook did not rename $fn away; the check using it proves nothing" >&2
    exit 1
  }
  ! grep -q "^$fn()" "$dir/lib/command-scan.sh" || {
    echo "the half-library for $hook still defines $fn; the check using it proves nothing" >&2
    exit 1
  }
  # And that what is left still loads. A fixture broken some other way would
  # refuse for a reason this section does not name, and would read as evidence
  # for the guard. First, that it sources as the tokeniser it was copied from
  # does -- asked before the load below, so that what it says on a refusal is
  # this guard's line alone. See `copy_sources_as`.
  why=$(copy_sources_as "$dir/lib/command-scan.sh" "$HOOKS/lib/command-scan.sh") || {
    echo "the half-library for $hook does not source as the tokeniser it was copied from: $why; the check using it proves nothing" >&2
    exit 1
  }
  # The one line filtered out of its stderr is the library's own report of a
  # withdrawal (#182's, for a library missing cs_drop_heredocs), which is the
  # fixture working and in a green log reads as a failure. Anything else it
  # says is kept, so a fixture that fails to load for a reason of its own still
  # shows bash's diagnostic; review of #182's pull request found the first
  # version dropping all of it.
  # Loading is judged by what sourcing defined, and its status by the one
  # above, and not by `&&` (#279): asked that way, a tokeniser copy that
  # sources non-zero stopped the run here, unjudged, which is how the registry
  # row tokeniser-sources-non-zero first came back did-not-complete.
  bash -c ". '$dir/lib/command-scan.sh'; command -v cs_renamed_away >/dev/null 2>&1" \
    2> >(grep -vF 'cs_drop_heredocs is not defined, and cs_normalise calls it' >&2) || {
    echo "the half-library for $hook does not load at all; the check using it proves nothing" >&2
    exit 1
  }
  # The last guard asks about the path the checks will actually drive, which is
  # the one the `halflib--` bug got wrong.
  [ -x "$target" ] || {
    echo "the half-library fixture for $hook is not at $target, or is not executable; the check using it proves nothing" >&2
    exit 1
  }
}

# The library present and loading, with both halves of the prefix-word list
# emptied, for every consumer that calls cs_split. The unsplit file's #79
# section says what it is for and drives it; #279's issue file drives the
# builder itself, which is why it is here.
emptylist_path() {  # emptylist_path <hook> -- where the emptied-list copy of it sits
  printf '%s\n' "$FIXTURES/emptylist-$1/$1"
}
mk_emptylist() {  # mk_emptylist <hook>
  local hook="$1"
  local target dir why
  target=$(emptylist_path "$hook")
  dir=$(dirname "$target")
  mkdir -p "$dir/lib"
  cp "$HOOKS/$hook" "$dir/"
  # Emptied IN PLACE. Appending would land after CS_WRAPPER_RE is derived and
  # after the withdrawal has already run against a full list, so the fixture
  # would test nothing the library does on load; the first version of these
  # appended, and was green for that reason.
  sed -E 's/^CS_WRAP_OPTION_WORDS=.*/CS_WRAP_OPTION_WORDS=""/;
          s/^CS_WRAP_OPERAND_WORDS=.*/CS_WRAP_OPERAND_WORDS=""/' \
      "$HOOKS/lib/command-scan.sh" > "$dir/lib/command-scan.sh"
  # Both directions on the edit, as mk_halflib does on its rename: a sed that
  # matched nothing leaves a complete library, and the checks against it pass.
  grep -q '^CS_WRAP_OPTION_WORDS=""$' "$dir/lib/command-scan.sh" \
    && grep -q '^CS_WRAP_OPERAND_WORDS=""$' "$dir/lib/command-scan.sh" || {
    echo "the emptied-list library for $hook did not empty both halves; the checks using it prove nothing" >&2
    exit 1
  }
  ! grep -qE "^CS_WRAP_(OPTION|OPERAND)_WORDS='" "$dir/lib/command-scan.sh" || {
    echo "the emptied-list library for $hook still assigns a full list; the checks using it prove nothing" >&2
    exit 1
  }
  # And that it still loads with every OTHER function defined, so a refusal
  # against it is the list's doing and not a library broken some other way.
  # cs_split is deliberately not asked here: whether it is withdrawn is the
  # mechanism, and a fixture guard exits the suite rather than failing a check,
  # which would report a removed mechanism as an aborted run instead of as red.
  # By what sourcing defined, and a status that is the original's, as
  # mk_halflib asks (#279); see `copy_sources_as` in the library.
  why=$(copy_sources_as "$dir/lib/command-scan.sh" "$HOOKS/lib/command-scan.sh") || {
    echo "the emptied-list library for $hook does not source as the tokeniser it was copied from: $why; the checks using it prove nothing" >&2
    exit 1
  }
  bash -c ". '$dir/lib/command-scan.sh'; command -v cs_normalise && command -v cs_git_args \
           && command -v cs_gh_args && command -v cs_join" >/dev/null 2>&1 || {
    echo "the emptied-list library for $hook does not load with its other functions; the checks using it prove nothing" >&2
    exit 1
  }
  [ -x "$target" ] || {
    echo "the emptied-list fixture for $hook is not at $target, or is not executable; the checks using it prove nothing" >&2
    exit 1
  }
}

# THE REFUSAL-ARM COUNTERS: `arms`, `fn_writes` and `fn_calls`, here since
# #182, whose issue file became their second caller after the #109 section in
# the unsplit file. Their argument -- what each counts and the shapes it cannot
# reach -- stayed in that section, above `STDERR_WRITE`, which it sets and
# `arms` and `fn_writes` read; it is written beside the fixtures and pins it is
# argued with, and moving it would cut it from them.
#
# WHAT ALL THREE READ is `hook_text`, and the order is written there once: a
# whole-line comment blanked, then heredoc bodies dropped by the tokeniser's own
# `cs_drop_heredocs`, then backslash continuations folded. Three copies of that
# pipeline were how the three came to disagree -- #169's review found a fix made
# in one of them and not the one beside it three times -- and the order is the
# half of #182 that could hide an arm: folding first lets a body line ending in
# a backslash carry its terminator away, and dropping first lets a comment
# naming `<<END` open a body. checks/GH-182.sh drives both, and holds each
# counter to reading the hook through this and nothing else.
#
# WHAT THE DROP TAKES IS ALSO A QUESTION, and `hook_dropped` in
# checks/GH-182.sh answers it. The drop is the tokeniser's, and the tokeniser
# does not read quotes: a `<<` inside a string or a trailing comment opens a
# body, and when a line that terminates it does arrive -- the real delimiter
# further down, or for `'<<'`, whose delimiter is empty once its quotes are
# gone, the first blank line -- the real code in between is dropped as a body
# and its arms are never counted. Only a body whose terminator never arrives is
# given back. #289 owns that in the tokeniser; review of #182's pull request
# found it hiding five lines of no-pr-decisions.sh here, and GH-182.3 holds
# what is dropped from each counted hook to a heredoc's shape. So the first two
# stages are helpers of their own, and `hook_dropped` diffs one against the
# other: the text `hook_text` folds is `hook_bodiless`'s, exactly, and not a
# second copy of the pipeline that a counter-side filter or a route round #289
# added to one of them would leave behind. It was a copy in the commit that
# added it, and review of #182's pull request found it. The fold is the only
# stage after it, and GH-182.3 pins `hook_text` as written, so a stage added
# there is a red run and not text the counters read that no row judges.
hook_uncommented() {  # hook_uncommented <file> -- its whole-line comments blanked
  sed 's/^[[:space:]]*#.*$//' "$1"
}
hook_bodiless() {  # hook_bodiless <file> -- that, with heredoc bodies dropped
  hook_uncommented "$1" | cs_drop_heredocs
}
hook_text() {  # hook_text <file> -- a hook's text as the refusal-arm counters read it
  hook_bodiless "$1" \
    | sed ':a;/\\$/{N;s/\\\n//;ba}'
}
# WHICH READS A HELPER MAKES OF ITS FILE, asked by checks/GH-182.sh of the
# three counters and by checks/GH-181.sh of `writer_callers` and `odd_defs`,
# and here since #181 made it two callers. True when the function's
# definition, as bash holds it, passes its file argument to each helper named,
# as `<helper> "$1"` in a command's first word, and with those calls taken out
# names no `$1`, `$@` or `$*`, braced or not, no indirection `${!...}` and no
# `BASH_ARGV`, and no drop or `sed` of its own. GH-182.sh argues the two
# halves #182 asked -- a read through the helper, and nothing else read -- and
# the review of #182's pull request that found their first two versions short.
# What review of #181's pull request added, where the call is read and the two
# further names refused, is argued here, since it is this function's and not
# any one caller's.
#
# THE CALL IS READ WHERE A COMMAND STARTS, NOT BOUNDED BY WHAT MAY NOT STAND
# BESIDE IT, and two rounds of review of #181's pull request are why. The first
# answer bounded the name on the left by `[^A-Za-z0-9_]`, which closed
# `raw_hook_text "$1"` and left `raw-hook_text "$1"` and `./hook_text "$1"`
# passing: a guard against one spelling of a class, exhibiting the class. A list
# of characters barred in front of the name cannot be completed, since `-`,
# `/`, `+` and `:` all build another command word, and no such list refuses
# `cat hook_text "$1"` at all, since what stands in front of the name there is
# a blank and the helper is only an argument. So the call must start a line,
# follow `;`, `|` or `&`, or follow a `(` that opens a command substitution, a
# process substitution or a subshell -- one after `$`, `<`, `>` or a blank --
# with blanks between; and `"$1"` must be a whole word, ending at a blank, `;`
# or `)`. Each call is taken out with what stood before it, and the character
# after it is kept, since that character can be where the next call starts: a
# newline between two calls inside one `$(...)`, which the first version of
# this took out with the first call, refusing the second.
#
# THE LISTS ARE WHAT `declare -f` PRINTS, AND NOTHING WIDER, because a member
# no definition can put beside a call is a member no fixture can hold. It
# spaces `|`, `&` and a redirect off the word before them, so none stands after
# `"$1"`, and a body ends at `}`, never at a call; review of #181's pull
# request, round 3, measured those members changing no verdict. It breaks a
# list onto lines at the top of a body but not inside `$(...)`, `<(...)` or
# `>(...)`, where bash 5.2 prints `x=$(true; hook_text "$1")` on one line, so
# `;` stays before a call: round 3 removed it with the others and round 4
# measured that shape refused. Each member left is the only way at least one
# reader in checks/GH-181.sh passes, and the respacing it rests on was
# measured with bash 5.2 and no older bash. A `(` after `=` is an array, and
# `local -a f=(hook_text "$1")` holds the file's name as data, which is why the
# `(` is asked for its left side.
#
# THE TRADES, two classes and not two lists, since each round of review of
# #181's pull request found another member of each, and each widening of the
# rule here opened a spelling of the second. Neither is closed here: the text
# rule is the wrong tool for a behavioural question, and #362 is filed for the
# probe that answers it -- stub the helpers, point `$1` at a path that is not
# there, and fail on any read of it. checks/GH-181.sh asserts members of each
# class as rows, as examples of it and not as its extent.
#   - REFUSED, a false red, visible and one edit away: a call after any
#     keyword or prefix word the lists do not name -- `if`, `while`, `until`,
#     `elif`, `!`, `time`, `command`, `coproc`, `exec`, an assignment such as
#     `LC_ALL=C`, a `{` group, and whatever else can stand before a command --
#     and a call inside backticks, which `declare -f` prints as written. So is
#     any `${!...}` in the reader, `${!seen[@]}` included, since an
#     indirection is refused wherever it stands.
#   - PASSED, a construction rather than a mistake: any text the rule reads as
#     a command start that bash reads as data -- a string of one line or
#     several, a heredoc body, a separator escaped as `\;` -- so the file's name
#     can be held there and read by something else; and any name the text does
#     not spell, taken from `$_` after the call or rebuilt by `eval`. A filter
#     of the reader's own other than `sed`, a `perl -pe` before its `awk`,
#     passes too: the readers run awk programs of their own, which can rewrite
#     any line they are given, so no list of filter names can say that none
#     was applied, and `sed` is refused because it is the fold's own tool, the
#     one a second fold would be written with.
reads_only_through() {  # reads_only_through <function> <helper>... -- its file argument read through each helper, and nowhere else
  local body rest h re
  body=$(declare -f "$1") || return 1
  rest=$body
  shift
  for h in "$@"; do
    re=$'(\n|[;|&]|[$<>[:space:]]\\()[[:space:]]*'"$h"$' "\\$1"[[:space:];)]'
    [[ $body =~ $re ]] || return 1
    while [[ $rest =~ $re ]]; do
      rest=${rest/"${BASH_REMATCH[0]}"/" ${BASH_REMATCH[0]: -1}"}
    done
  done
  [[ $rest != *cs_drop_heredocs* && $rest != *'sed '* && $rest != *BASH_ARGV* ]] \
    && ! [[ $rest =~ \$\{?(1|[@*]) || $rest =~ \$\{! ]]
}
arms() {  # arms <file> -- in how many places it writes a refusal to stderr
  input_held "${BASH_SOURCE[1]##*/}" STDERR_WRITE
  hook_text "$1" | grep -oE "$STDERR_WRITE" | wc -l | tr -d ' '
}
fn_writes() {  # fn_writes <file> -- "<function> writes|silent" a line, sorted
  input_held "${BASH_SOURCE[1]##*/}" STDERR_WRITE
  hook_text "$1" \
    | awk -v W="$STDERR_WRITE" '
        /^function[[:space:]]+[A-Za-z_][A-Za-z0-9_]*/ || /^[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\)/ {
          fn = $0; sub(/^function[[:space:]]+/, "", fn); sub(/[[:space:](){].*/, "", fn)
          seen[fn] = 1
          if ($0 ~ /;[[:space:]]*\}[[:space:]]*$/) { if ($0 ~ W) w[fn] = 1; fn = ""; next }
          next
        }
        /^\}/ { fn = ""; next }
        fn != "" && $0 ~ W { w[fn] = 1 }
        END { for (f in seen) print f, (f in w ? "writes" : "silent") }' \
    | LC_ALL=C sort
}
fn_calls() {  # fn_calls <file> <function> -- how many times it appears as a call
  hook_text "$1" \
    | grep -vE "^(function[[:space:]]+)?$2[[:space:]]*\(\)" \
    | tr -c 'A-Za-z0-9_$-' '\n' \
    | grep -cxF -- "$2"
}
# THE DUPLICATED DESCRIPTOR, which the three counters above cannot see through,
# so the #109 section in the unsplit file refuses it in both hooks rather than
# counting it; that section argues why. Here since #185, whose issue file became
# its second caller, and widened by it: the pattern reached one spelling, a
# single-digit fd written `N>&2`, of a contract that says any fd but 1.
#
# WHAT IT REACHES, read off the text as three parts. A SOURCE fd written
# explicitly -- a number whose value is not 1, leading zeros read as bash reads
# them, so `02` is fd 2 and `01` is fd 1, or a `{name}`, a subscript allowed
# and one subscript nested in it, each holding a character or more, since bash
# reads an empty one as no name -- or left implicit on an input operator, where
# it is 0. Bash reads digits or a `{name}` in front of an operator as its fd
# only when they are the whole word, so a written source is read only where a
# word starts: after a character of `end`, below, or after a quote, which may
# open a string `eval` or `sh -c` runs -- `eval "3>&2 exec"`, which the pattern
# before #185 reported and round 4 of review hid until the sixth found it -- or
# close one, `"$x"3>&2`, which is then a trade. `a3>&2`, `$sha256>&2` and
# `${msg}>&2` are fd 1, and are not reported; until the fourth review of #185's
# pull request a source was read after anything but a digit or a `$`, `a3>&2`
# and `"$x"3>&2` were recorded as refusing-direction trades, and `$sha256>&2`
# was reported against the requirement's own word that fd 1 never is. After `<`
# or `>` bash reads the digits as that operator's fd and stops on a syntax
# error, so no line tells those two word starts apart; they are read because
# the source reads `end` whole. For the same reason the implicit fd is found
# after anything but `<` and a word of digits alone: `}<&2` and `a1<&2` are fd
# 0, and ` 1<&2` and `` `1<&2 `` are fd 1. The digits after `>&` or `<&` are
# the exception: bash reads them as that operator's target and never as the
# next one's fd, so `>&1<&2` is fd 0; after any other operator they are the fd,
# and `>1<&2` is a syntax error. A TARGET that is fd 2, leading zeros allowed,
# after `>&` or `<&`; or, after `>`, `>>`, `>|`, `<` or `<>`, a path whose last
# component is `stderr` or whose last two are `fd/2` -- which reaches
# `/dev/stderr`, `/dev/fd/2` and every `/proc/.../fd/2` naming this process
# without listing them, and reports `/proc/$PPID/fd/2` too, the parent's, a
# trade GH-185's note lists -- or, after any of those but `<`, which opens it
# read-only, a process substitution, `>(`, whatever the command in it writes to.
# Blanks allowed in front of the target.
#
# WHERE A WORD ENDS is `end`, one set that every part reads: a blank, which is a
# space or a tab as bash's blanks are, one of `;&|()<>`, and a backtick. It read
# `[:space:]` until the sixth review of #185's pull request, which let a form
# feed end a word, so `x=<FF>1<&2`, fd 0 to bash, read as fd 1; every blank in
# the pattern is `[:blank:]` now. That set is where bash ends a word in the text
# alone, and not everywhere: a substitution's closing `)` or backtick ends no
# word, so `$(:)1` is one word, an escaped blank joins one, so `a\ 1` is one,
# and an extglob pattern's close ends none, so `!(x)1` is one; an alias is
# expanded as bash reads the line, into text this one never sees; which a
# character is depends on the state bash is in when it reads it, which the text
# does not carry. GH-185's note names that class and pins its representatives,
# and the fifth review set the line there: named, not reached, since reaching it
# is a lexer. It was three copies until the second review found two of them
# without the backtick, so a path closing a substitution was never bounded. It
# is the tokeniser's BOUND in lib/command-scan.sh, and is not read from there:
# that is a string inside an awk program there, not a value to import, and a
# guard asked of the hooks that shares their tokeniser's text shares its
# defects. The second reading's target word stops at a backtick too, and round 2
# of that review said this could not be observed; round 3 observed it: without
# the stop, ``x=`: >a`$'3'>&2`` has `$'3'` taken out of the quotes of a word
# that is not a target, and reads as fd 3, where bash reads fd 1. Whether that
# word matches an empty run or fails to match one cannot be observed, since
# awk's `substr` gives the same word and the same rest either way.
#
# The implicit fd on an output operator is 1, which is an ordinary refusal and
# is never reported however it is spelled; `<<` and `<<<` are not input
# operators and are stepped over.
#
# EACH LINE IS READ TWICE: as written, and with the quotes, the backslashes and
# the repeated `/` and `./` segments taken out of every redirection's target
# word, so `>&\2`, `>&''2`, `>&$'2'` and `>"/dev/"stderr` read as the bare
# spellings they are. The two readings are joined on one line, split by a `;`
# that ends every part of the pattern, and a line either one matches is
# reported as written. Both readings are needed: a quote taken out can leave
# a word of digits alone in front of the next operator, so `>"1"<&2`, fd 0
# onto stderr, reads as fd 1 without its quotes. What an escape or an
# expansion in a target stands for is not read; GH-185's note names what that
# leaves.
#
# The `;` is also the second reading's start of line, which is why no part of
# the pattern has a `^`: the two readings agree on everything in front of a
# line's first target word, so a source or an implicit fd at the start of a
# line is read after the `;`, and a `^` could never be the reason a line
# matched (the third review found it dead). The second reading finds an
# operator as `<` or `>` and then an `&` or `|` if one follows; `>>` and `<>`
# are two operators to it, and the word after the second is the one it reads,
# so a `>` in that class could not be observed either.
#
# Where the ends are loose, they are loose in the refusing direction: the
# digits after `>&` are a word start to the source, so `>&13>&2`, a target of
# 13 and then fd 1, is reported; the fd target is not bounded on its right, so
# `>&20` is reported; and a path is read by its end in any directory, so a
# log file named `stderr` is reported. GH-185's note lists every trade, and a
# row pins each. A path is bounded on its
# right, since read by its end it would otherwise reach `2>/tmp/stderr.log`.
# The second reading takes quotes out without reading which quote holds which,
# so `3>\&2`, a file named `&2`, is reported.
#
# THE TOOLS READ THE FILE, and until the seventh review of #185's pull request
# they read it by the caller's locale and their own operand rules, not as bash
# does: under a UTF-8 locale GNU grep took a file holding a NUL, or a line with
# a byte that is not UTF-8, as binary and printed nothing, and `[:blank:]` took
# in an EM SPACE; and awk took a file named `x=1.sh` as an assignment and one
# named `-` as stdin, and read stdin instead. The same file was red on one
# machine and green on another. So the whole pipeline runs under `LC_ALL=C`,
# exported to its tools and local to the call, and awk reads the file on stdin,
# never as an operand. The class is the tools' semantics, where every earlier
# class was the pattern's, and checks/GH-185.sh pins a row for each member,
# called under `C.UTF-8`, the locale CI gives the suite, so each tells the fix
# from its absence wherever it runs. The eighth review found one more, in bash
# rather than the tools: bash drops every NUL from the text it reads, so
# `exec 3>&<NUL>2` is `exec 3>&2` to it, and the pipeline read it with the NUL
# kept. `tr` takes each NUL out first, which leaves every line's number as it
# was. grep read with `-a` until then, for a file holding a NUL; under
# `LC_ALL=C` a file with none is never binary to it, so `-a` went, since no
# row could tell it from its absence, and the NUL rows go red without the
# `tr`, since grep then reads the file as binary.
#
# A FILE IT CANNOT READ is reported as `UNREADABLE`, with the reason on stderr,
# and never as the empty string a clean file gives: every row that asks a real
# file would pass on an absent one otherwise. A directory is not a regular
# file, and a row drives that half. The readable half has no row: a file of
# mode 000 is readable by root, so the row would pass or fail by who runs it.
#
# A RUN OF CONTINUED LINES -- each but its last ending in a backslash -- is
# read joined from every line of it to its end, each join under its own first
# line's number, and a join whose first non-blank is `#` is a comment and is
# blanked. Which of those lines starts bash's logical line depends on whether a
# backslash is escaped or inside a trailing comment, which is the state the
# text does not carry, and one of the joins is bash's whichever it is: `: #
# note\`, `3>\`, `/dev/stderr f` is the comment and then `3>/dev/stderr f`,
# reported under its own line, and `: x\` then `#y; exec 3>&2` is one line to
# bash, whose `#` is inside a word. That is the sixth review's fix for the
# family of joins the fold started too early. It replaced three narrower ones:
# until the fourth review the fold blanked comments before it joined and
# continued a comment, and `: # price in $\` then `3>&2 exec` read as the
# parameter `$3`, which the pattern before #185 had reported; the fourth added
# a reading of each continued line alone, and the fifth a rule that a comment
# at a logical line's start continues nothing, and each was one member of the
# family. Reading more joins can only add a report, and the joins bash does not
# make are the refusing-direction trades GH-185's note lists, #315's escaped
# backslash among them. The fold is its own and not `hook_text`'s, for two
# reasons: `hook_text` drops heredoc bodies with the tokeniser's pass, and
# #289's misread `<<` drops real code with them, which is the permitting
# direction here; and its fold joins lines, so the numbers `grep -n` prints
# stop being the file's. Heredoc bodies stay, so a body line naming the shape
# is a red -- the refusing direction. checks/GH-185.sh drives each part against
# a fixture and argues what it does not reach.
dup_stderr() {  # dup_stderr <file> -- any fd but 1 pointed at 2, which a duplication writes
  local end src imp fd path proc sep
  local -x LC_ALL=C
  [ -f "$1" ] && [ -r "$1" ] || {
    echo "dup_stderr: $1 is not a readable file, so nothing in it was asked" >&2
    echo UNREADABLE
    return 1
  }
  end='[:blank:];&|()<>`'
  src="[${end}\"']((0+|0*[2-9]|0*[1-9][0-9]+)|[{][A-Za-z_][A-Za-z0-9_]*([[]([^][]|[[][^][]+[]])+[]])?[}])"
  imp="([^0-9<]|[^${end}0-9][0-9]+|[<>]&[[:blank:]]*[0-9]+)"
  fd='&[[:blank:]]*0*2'
  path="[[:blank:]]*[^${end}]*/(stderr|fd/2)([${end}]|\$)"
  proc='[[:blank:]]*>[(]'
  sep=$(printf ';\001;')
  tr -d '\000' < "$1" \
    | awk -v sep="$sep" -v word="^[^${end}]*" '
        function unquoted(s,   out, w) {
          out = ""
          while (match(s, /[<>][&|]?[[:blank:]]*/)) {
            out = out substr(s, 1, RSTART + RLENGTH - 1); s = substr(s, RSTART + RLENGTH)
            match(s, word); w = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
            gsub(/\$["\047]|["\047\\]/, "", w); gsub(/\/+/, "/", w)
            while (sub(/\/\.\//, "/", w)) ;
            out = out w
          }
          return out s
        }
        function emit(l) { if (l ~ /^[[:blank:]]*#/) l = ""; print l sep unquoted(l) }
        function flush(   k, i, t, l) {
          for (k = 1; k <= n; k++) {
            t = ""
            for (i = k; i <= n; i++) { l = run[i]; sub(/\\$/, "", l); t = t l }
            emit(t)
          }
          n = 0
        }
        { run[++n] = $0; if ($0 ~ /\\$/) next; flush() }
        END { flush() }' \
    | grep -nE "${src}([<>]${fd}|(>|>>|<|<>|>[|])${path}|(>|>>|<>|>[|])${proc})|${imp}(<${fd}|(<|<>)${path}|<>${proc})" \
    | sed "s/${sep}.*//" | tr '\n' ' ' | sed 's/ $//'
}

# THE OPT-IN FIXTURES' HELPERS, what drives tools/opt-in.sh in a fixture
# repository with a stand-in `claude`; in the library since AG-261's issue
# file became their second caller. What they read -- $AG250, the stand-ins and
# the expected strings -- the driver's prelude sets, and says what the
# stand-ins do.
# No git configuration of the developer's reaches a fixture, so an ignore line
# of their own cannot change a result. GIT_CONFIG_GLOBAL alone is not enough:
# with no configuration at all git still reads $XDG_CONFIG_HOME/git/ignore,
# and a system file can set core.excludesFile. LC_ALL=C keeps git's own message
# in the words the checks read; AG250_LOCALE names another locale for a fixture
# that asks what the script does under one (AG-256).
ag250_isolated() {  # ag250_isolated <command>... -- run it with none of the developer's git configuration
  GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$AG250/no-config" LC_ALL="${AG250_LOCALE:-C}" "$@"
}
ag250_commit() {  # ag250_commit <folder> [option]... -- commit what is staged there, as nobody
  local d=$1
  shift
  ag250_isolated git -C "$d" -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m fixture "$@"
}
ag250_repo() {  # ag250_repo <name> -- a fresh git repository with one commit
  local d="$AG250/$1"
  rm -rf -- "$d"
  mkdir -p "$d"
  ag250_isolated git -C "$d" init -q -b main
  ag250_commit "$d" --allow-empty
}
# ag250_run <name> [subdir] [PATH] -- run the script there: its output with the
# fixture path taken out, then `exit <status>`. AG250_LOG is the repository's
# own log, emptied first.
ag250_run() {
  local d="$AG250/$1" out st
  : > "$AG250/$1.log"
  out=$(cd "$d/${2:-.}" && AG250_LOG="$AG250/$1.log" PATH="${3:-$AG250_STUB:$PATH}" \
          ag250_isolated bash "$HOOKS/tools/opt-in.sh" 2>&1 < /dev/null); st=$?
  printf '%s\nexit %s' "${out//"$d"/<repo>}" "$st"
}
ag250_tree() {  # ag250_tree <name> -- every file outside .git, with its checksum
  ( cd "$AG250/$1" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | xargs -r cksum )
}
ag250_calls() {  # ag250_calls <name> -- the stand-in's log, one call a line joined by |
  paste -sd '|' - < "$AG250/$1.log"
}
ag250_rows() {  # ag250_rows <folder> -- what check-config.sh's settings rows say of it
  bash "$HOOKS/tools/check-config.sh" "$1" 2>&1 | grep -E '^(ok|FAIL) +(\.claude/)?settings\.json' | paste -sd '|' -
}
# Each refusal: exit 1, "refused", no call to claude, and no file changed.
ag250_refused() {  # ag250_refused <label> <name> <reason fragment> [subdir] [PATH]
  local label=$1 name=$2 why=$3 before out
  before=$(ag250_tree "$name")
  out=$(ag250_run "$name" "${4:-.}" "${5:-$AG250_STUB:$PATH}")
  tok "$label: exit 1" 'exit 1' "$(printf '%s' "$out" | tail -n 1)"
  holds "$label: it says why" "$out" "opt-in: refused: $why"
  tok "$label: no claude was run" '' "$(ag250_calls "$name")"
  tok "$label: no file changed" "$before" "$(ag250_tree "$name")"
}
ag250_ignored() {  # ag250_ignored <label> <name> <path> <source:line:pattern> -- refused, naming all of them
  ag250_refused "$1" "$2" "git ignores $3, so it would never reach a commit; the rule is $4 "
}
ag250_wrote() {  # ag250_wrote <label> <name> <present|absent> [PATH] -- it exits 0, and whether guards.yml is then there
  local out
  out=$(ag250_run "$2" . "${4:-$AG250_STUB:$PATH}")
  tok "$1" "exit 0, $3" \
    "$(printf '%s' "$out" | tail -n 1), $([ -e "$AG250/$2/.github/workflows/guards.yml" ] && echo present || echo absent)"
}
ag250_untold() {  # ag250_untold <name> <path> <status> -- refused when check-ignore exits <status> for <path>
  AG250_GIT_PATH=$2 AG250_GIT_STATUS=$3 ag250_refused "git check-ignore exiting $3 for $2" "$1" \
    "git could not tell whether it ignores $2: stand-in git: failing as told" . "$AG250_GIT:$AG250_STUB:$PATH"
}
# WHAT A CLONE HAS IS THE RULE (AG-255), so what opts in is then asked of a
# clone: everything is committed as `git add -A` commits it, and the original
# is moved away first, or an absolute link would still lead into it.
ag250_opts_in() {  # ag250_opts_in <label> <name>
  tok "$1: it opts in" 'exit 0' "$(ag250_run "$2" | tail -n 1)"
  tok "$1: both claude commands were run" "$AG250_CALLS" "$(ag250_calls "$2")"
}
ag250_clone() {  # ag250_clone <name> -- commit all of it, clone it to <name>.clone, move the original away
  local d="$AG250/$1"
  rm -rf -- "$d.clone" "$d.gone"
  ag250_isolated git -C "$d" add -A --no-warn-embedded-repo
  ag250_commit "$d"
  ag250_isolated git clone -q "$d" "$d.clone"
  mv -- "$d" "$d.gone"
}
ag250_clones() {  # ag250_clones <label> <name> -- it opts in, and a clone passes the settings rows
  ag250_opts_in "$1" "$2"
  ag250_clone "$2"
  tok "$1: a clone passes the settings rows" "$AG250_ROWS_OK" "$(ag250_rows "$AG250/$2.clone")"
}
ag250_links() {  # ag250_links <name> <link> <target> [<link> <target>]... -- a repository holding a folder, shared, and these links
  local d="$AG250/$1"
  ag250_repo "$1"
  mkdir -p "$d/shared"
  shift
  while [ "$#" -gt 0 ]; do
    case "$1" in */*) mkdir -p "$d/${1%/*}" ;; esac
    ln -s -- "$2" "$d/$1"
    shift 2
  done
}
ag250_submodule() {  # ag250_submodule <name> <path> -- a repository with a submodule there, holding a folder c
  ag250_repo "$1"
  ag250_isolated git -C "$AG250/$1" -c protocol.file.allow=always submodule --quiet add "$AG250/submodule-source" "$2"
}

# THE SHARED INPUTS A CHECK FILE READS (AG-310): every value and fixture that a
# file takes from outside itself and that the driver does not give every file
# unasked. An issue file names what it reads with `needs`, before it reads any
# of it, and the unsplit file what is built, where it used to build it. Cheap
# values are set in the driver's prelude; the rest are built here, by the
# builder below that gives them, the first time a file asks and never again in
# that run, so a partial run pays only for what its files name. There is one
# copy of each.
#
# `needs` then holds each to being there: set, not empty but for SUITE_HOME,
# and where it names a file or a directory, that one existing -- under $FIXTURES
# for a fixture the
# suite builds, so that a path cannot send a check's own writes elsewhere.
# GH-144.sh, run alone before this, made `/pr-base` in the root of the disk
# out of an empty $ENV_REPOS. A missing input stops the run, naming the file
# and the input, before the file has made anything.
needs() {  # needs <input>... -- each shared input the calling file reads: built once if it is built, and held
  local nd_name nd_file=${BASH_SOURCE[1]##*/}
  for nd_name; do
    input_build "$nd_name"
    input_held "$nd_file" "$nd_name"
  done
}
unbuilt() {  # unbuilt <builder> -- true the first time it is asked, and marks it built
  [[ $SUITE_BUILT != *" $1 "* ]] && SUITE_BUILT+="$1 "
}
input_build() {  # input_build <input> -- build what gives it, where a builder does, once a run
  case $1 in
    WT_STALE|WT_GONE|WT_FRESH|WT_WORK|LIFE|LIFE_LINK) unbuilt build_lifecycle && build_lifecycle ;;
    SECTION) unbuilt build_rules_section && build_rules_section ;;
    LEFT_OPEN) unbuilt build_left_open && build_left_open ;;
    REPORT_HEADER) unbuilt build_report_header && build_report_header ;;
    SELF_PARAGRAPH) unbuilt build_self_paragraph && build_self_paragraph ;;
    SELF_WHOLE_HEADER) unbuilt build_self_header && build_self_header ;;
    HK|HK_PLUGIN|HK_BIN|HK_PRS_R|HK_PRS_BASE) unbuilt build_housekeeping && build_housekeeping ;;
    WITH_JQ_BIN|NO_JQ_BIN) unbuilt build_farm && build_farm ;;
    ENV_NO_GIT_BIN|ENV_NO_GH_BIN) unbuilt build_env_bins && build_env_bins ;;
    ENV_REPOS|ENV_NOREPO|ENV_PLAIN|ENV_DETACHED|ENV_NO_ORIGIN|ENV_DEV_NONE|ENV_DEV_TWO)
      unbuilt build_env_repos && build_env_repos ;;
    ENV_REPORT_COPY) unbuilt build_report_copy && build_report_copy ;;
    ENV_OFFLINE_REPORT) unbuilt build_offline_report && build_offline_report ;;
    ENV_GUARD_HOME) unbuilt build_env_guard_home && build_env_guard_home ;;
    LIB_LONG) unbuilt build_long_line && build_long_line ;;
    MUT_ROWS) unbuilt build_mut_rows && build_mut_rows ;;
    MUT_LIST) unbuilt build_mut_list && build_mut_list ;;
  esac
  return 0
}
# WHAT EACH INPUT IS, and so what it is held to. A name that is on no line here
# is refused: a `needs` misspelt would otherwise hold nothing.
input_held() {  # input_held <file> <input>... -- each is there, or the run stops
  local ih_file=$1 ih_name ih_kind ih_value ih_why
  shift
  for ih_name; do
    case $ih_name in
      XH_HOOKS|STDERR_WRITE|FARM_STUB_SAYS|GE|LIB_CONSUMERS|DEV_DERIVATION|CANONICAL_DIR|PAIRING|ARGUMENT|POINTER|LEFT_OPEN|MUT_ROWS|MUT_LIST)
        ih_kind=value ;;
      SETTINGS|MUT) ih_kind=file ;;
      SUITE_HOME) ih_kind=set ;;  # the caller's HOME, put back as it was: empty and no directory are both it
      ON_MAIN|ON_DEV|PUSH_WT) ih_kind=fixture-dir ;;  # the driver's own, held for cap_dir
      REAL_GIT) ih_kind=program ;;
      SECTION|REPORT_HEADER|SELF_PARAGRAPH|SELF_WHOLE_HEADER|HK_PRS_R|HK_PRS_BASE|LIB_LONG|ENV_OFFLINE_REPORT)
        ih_kind=fixture-file ;;
      WT_STALE|WT_GONE|WT_FRESH|WT_WORK|LIFE|LIFE_LINK|HK|HK_PLUGIN|HK_BIN|WITH_JQ_BIN|NO_JQ_BIN|ENV_NO_GIT_BIN|ENV_NO_GH_BIN|ENV_REPOS|ENV_NOREPO|ENV_PLAIN|ENV_DETACHED|ENV_NO_ORIGIN|ENV_DEV_NONE|ENV_DEV_TWO|ENV_REPORT_COPY|ENV_GUARD_HOME)
        ih_kind=fixture-dir ;;
      *) input_missing "$ih_file" "$ih_name" 'is not a shared input this suite knows' ;;
    esac
    ih_value=${!ih_name-}
    ih_why=
    if [[ -z ${!ih_name+set} ]]; then ih_why='is not set'
    elif [[ -z $ih_value && $ih_kind != set ]]; then ih_why='is empty'
    else
      case $ih_kind in
        fixture-*) [[ $ih_value == "$FIXTURES"/* ]] || ih_why="is not under the fixtures directory: $ih_value" ;;
      esac
      if [[ -z $ih_why ]]; then
        case $ih_kind in
          *file) [[ -f $ih_value ]] || ih_why="names no file: $ih_value" ;;
          *dir) [[ -d $ih_value ]] || ih_why="names no directory: $ih_value" ;;
          program) [[ -f $ih_value && -x $ih_value ]] || ih_why="names no program: $ih_value" ;;
        esac
      fi
    fi
    [[ -z $ih_why ]] || input_missing "$ih_file" "$ih_name" "$ih_why"
  done
}
# FROM A SUBSHELL TOO. `cap_dir` and `arms` are called inside $( ), where an
# `exit` ends the substitution and the run goes on with an empty value -- and a
# `cd ""` succeeds. So a subshell signals the suite's shell first, which runs
# its EXIT trap and leaves.
input_missing() {  # input_missing <file> <input> <why> -- say so, and stop the run
  # The suite's own stderr, whatever the caller redirected.
  printf 'check-hooks.sh: %s needs %s, which %s; the run stops here\n' "$1" "$2" "$3" >&"${SUITE_ERR_FD:-2}"
  [[ $BASHPID == "$$" ]] || kill -s TERM "$$"
  exit 1
}

# THE RECORD OF EACH CHECK FILE (AG-310), written when the run was started with
# CHECK_HOOKS_RECORD: under that directory, a directory per file sourced, with
# the ledger rows it added (`results`), the declarations it made (`declared`,
# as $SUITE_DECLARED holds them) and its pins (`pins`), and a line of `files`,
# in the order they ran. `source_checks` takes the slice around each file, so
# what is recorded is what the run recorded, and a joiner can concatenate the
# slices back. A file that ends the run has no slice, and the run no `status`.
record_before() {  # record_before -- note where each record stands, before a file is sourced
  [ "$BASHPID" = "$$" ] || return 0
  SUITE_REC_LEDGER=$(wc -l < "$LEDGER")
  [ -n "${SUITE_RECORD-}" ] || return 0
  SUITE_REC_DECLARED=$(wc -c < "$SUITE_DECLARED_AT_HEAD")
  SUITE_REC_PINNED=$(wc -l < "$SUITE_PINNED_AT_HEAD")
}
record_after() {  # record_after <file> -- write what the records gained while it was sourced
  [ "$BASHPID" = "$$" ] || return 0
  # Which rows of the ledger are this file's, in every run, asked for a record
  # or not: the end-of-run file holds the tags of the check files to it (AG-311).
  [ -z "${SUITE_SLICES-}" ] \
    || printf '%s\t%s\t%s\n' "$1" "$SUITE_REC_LEDGER" "$(wc -l < "$LEDGER")" >> "$SUITE_SLICES"
  [ -n "${SUITE_RECORD-}" ] || return 0
  local ra_dir=$SUITE_RECORD/$1
  mkdir -p -- "$ra_dir" \
    && tail -n "+$(( SUITE_REC_LEDGER + 1 ))" -- "$LEDGER" > "$ra_dir/results" \
    && tail -c "+$(( SUITE_REC_DECLARED + 1 ))" -- "$SUITE_DECLARED_AT_HEAD" > "$ra_dir/declared" \
    && tail -n "+$(( SUITE_REC_PINNED + 1 ))" -- "$SUITE_PINNED_AT_HEAD" > "$ra_dir/pins" \
    && printf '%s\n' "$1" >> "$SUITE_RECORD/files" || {
    echo "the record of $1 could not be written under $SUITE_RECORD; the run stops here" >&2
    exit 1
  }
}

# `set -u` WHILE A CHOSEN ISSUE FILE RUNS IN A PARTIAL RUN (AG-310), so that a
# variable the file reads and nothing gave it is heard of even where every
# result came out green: GH-174.sh, GH-181.sh and AG-284.sh ran to their last
# line in spite of one. What the file wrote to stderr is kept, passed on, and
# searched for bash's own message; a subshell that met one ended alone, and
# this shell goes on. In this shell it ends the run, and the EXIT trap passes
# on what was kept. The unsplit file and the end-of-run file do not run so.
#
# WHAT IT DOES NOT SEE, named. A variable that is set but empty; one read with
# a default, `${X:-}`; a file missing on disk whose error is discarded; a
# message the code itself discards or captures; and what a child process reads.
strict_after() {  # strict_after <file> -- pass on what it wrote to stderr, and fail on an unbound variable
  local sa_found
  cat -- "$SUITE_STRICT_ERR" >&2
  sa_found=$(awk -v tail=": $SUITE_UNBOUND" 'substr($0, length($0) - length(tail) + 1) == tail' "$SUITE_STRICT_ERR") \
    || sa_found='and what it wrote to stderr could not be searched'
  SUITE_STRICT_FILE=
  [ -n "$sa_found" ] || return 0
  REQ=AG-310.3
  fail static '%s read a variable that nothing had set, which a file run alone does not get from another:\n%s' \
    "$1" "$sa_found"
  REQ=
}

# A COPY OF THE DRIVER AND WHAT IT LOADS, with no check file under checks/ but
# the library, for a fixture to put stubs there (AG-309's, here since AG-310's
# issue file became its second caller). A run of it costs the driver's prelude.
suite_copy() {  # suite_copy <folder> -- the driver, library, lib/ and fixtures/, in a folder made anew
  rm -rf -- "$1"
  mkdir -p "$1/checks"
  cp -- "${SUITE_FILES[0]}" "$1/" \
    && cp -R -- "$SUITE_DIR/lib" "$SUITE_DIR/fixtures" "$1/" \
    && cp -- "$SUITE_DIR/checks/library.sh" "$1/checks/" || {
    echo "the driver was not copied into $1; the checks against that copy prove nothing" >&2
    exit 1
  }
}

# The two byte-counted fixtures `build_long_line` shares with the #96 section.
cap_pad() {  # cap_pad <bytes> -- that many a's
  head -c "$1" /dev/zero | tr '\0' a
}
cap_line() {  # cap_line <bytes> [tail] -- `echo git `, padding, tail: exactly <bytes> bytes
  printf 'echo git %s%s' "$(cap_pad $(( $1 - 9 - $(printf '%s' "${2:-}" | wc -c) )))" "${2:-}"
}

# A SCANNER OF SHELL TEXT, as awk functions, shared by `lib_callers` in the
# unsplit file (#204) and the derivation of AG-310's issue file, which read the
# suite's own text. `code(line)` returns the line with quoted text and heredoc
# openers blanked and the comment cut off, column for column, and keeps the
# quote, `$( )`, arithmetic and heredoc state across lines; `in_body(line)`
# says whether the line is a heredoc's, and sets `body_quoted` where its
# delimiter was quoted, so that nothing in it expands. It followed single,
# double and $'...' quotes and a `$( )` inside double quotes as `lib_callers`
# wrote it; since AG-310 it also reads no `<<` inside `(( ))` as a heredoc,
# takes a heredoc's delimiter as the whole word, `R181_EOF` and not `R`, and
# reads `<<\X` as quoted. A caller asks `scan_open()` at the end of a file: a
# file that ends inside anything was not read as bash reads it.
#
# WHAT IT DOES NOT READ, as before: a `case` arm's `)` inside a `$( )` closes it
# early, and a delimiter quoted in part, `<<E'O'F`, is read up to the quote.
shell_scan_awk() {  # shell_scan_awk -- the awk functions, for `awk "$(shell_scan_awk)"'...'`
  cat <<'AWK'
    function top() { return substr(st, length(st), 1) }
    function push(c) { st = st c }
    function pop() { if (length(st) > 1) st = substr(st, 1, length(st) - 1) }
    function scan_reset() { st = "C"; npend = 0; inhd = 0; body_quoted = 0 }
    function scan_open() { return inhd ? "a heredoc" : top() == "M" ? "arithmetic" : st != "C" ? "a quote" : "" }
    function in_body(l,   cand) {
      if (!inhd) return 0
      cand = l; if (hstrip[inhd]) sub(/^\t+/, "", cand)
      body_quoted = hquoted[inhd]
      if (cand == hterm[inhd]) { inhd = (inhd < npend) ? inhd + 1 : 0; if (!inhd) npend = 0 }
      return 1
    }
    function code(raw,   out, i, n, c, t, rest, m, q) {
      out = ""; n = length(raw); i = 1
      while (i <= n) {
        c = substr(raw, i, 1); t = top()
        if (t == "S") { if (c == "'") pop(); out = out " "; i++; continue }
        if (t == "A") {
          if (c == "\\") { out = out "  "; i += 2; continue }
          if (c == "'") pop(); out = out " "; i++; continue
        }
        if (t == "D") {
          if (c == "\\") { out = out "  "; i += 2; continue }
          if (c == "\"") { pop(); out = out " "; i++; continue }
          if (substr(raw, i, 2) == "$(" && substr(raw, i, 3) != "$((") { push("P"); out = out "$("; i += 2; continue }
          out = out " "; i++; continue
        }
        if (c == "\\") { out = out "  "; i += 2; continue }
        if (substr(raw, i, 2) == "$'") { push("A"); out = out "  "; i += 2; continue }
        if (c == "'") { push("S"); out = out " "; i++; continue }
        if (c == "\"") { push("D"); out = out " "; i++; continue }
        # ARITHMETIC, where `<<` shifts: two levels, closed by the two `)`.
        if (substr(raw, i, 3) == "$((") { push("M"); push("M"); out = out "$(("; i += 3; continue }
        if (t != "M" && substr(raw, i, 2) == "((" && (i == 1 || substr(raw, i - 1, 1) ~ /[ \t;|&!]/)) {
          push("M"); push("M"); out = out "(("; i += 2; continue }
        if (t == "M") {
          if (substr(raw, i, 2) == "$(") { push("P"); out = out "$("; i += 2; continue }
          if (c == "(") push("M")
          if (c == ")") pop()
          out = out c; i++; continue
        }
        if (c == "#" && (i == 1 || substr(raw, i - 1, 1) ~ /[ \t;(|&]/)) break
        if (substr(raw, i, 2) == "$(") { push("P"); out = out "$("; i += 2; continue }
        if (c == "(" && t == "P") { push("P"); out = out c; i++; continue }
        if (c == ")" && t == "P") { pop(); out = out c; i++; continue }
        if (substr(raw, i, 3) == "<<<") { out = out "<<<"; i += 3; continue }
        if (substr(raw, i, 2) == "<<") {
          rest = substr(raw, i + 2)
          q = 0
          if (match(rest, /^-?[ \t]*'[^']*'/) || match(rest, /^-?[ \t]*"[^"]*"/)) q = 1
          else if (match(rest, /^-?[ \t]*\\?[A-Za-z_][^ \t;&|<>()'"\\`]*/)) q = 0
          else RLENGTH = 0
          if (RLENGTH > 0) {
            m = substr(rest, 1, RLENGTH)
            hstrip[++npend] = (substr(m, 1, 1) == "-")
            sub(/^-?[ \t]*/, "", m)
            if (substr(m, 1, 1) == "\\") { q = 1; m = substr(m, 2) }
            else if (q) m = substr(m, 2, length(m) - 2)
            hterm[npend] = m; hquoted[npend] = q
            out = out sprintf("%" (RLENGTH + 2) "s", ""); i += RLENGTH + 2; continue
          }
        }
        out = out c; i++
      }
      if (npend && !inhd) inhd = 1
      return out
    }
AWK
}

# --- the builders of the shared inputs -----------------------------------------
# Each is the text that built its fixture in the unsplit file, moved, with its
# comments. `input_build` calls each at most once in a run. None records a
# result, changes the working directory or sets an option.
# The lifecycle repository of the no-work-on-stale-branch.sh checks.
build_lifecycle() {
  LIFE="$FIXTURES/lifecycle"
  git init -q -b main "$LIFE"
  GL="git -C $LIFE -c user.email=checks@example.invalid -c user.name=checks"
  # A remote named origin has to exist for git to resolve an upstream at all --
  # without one, `%(upstream:track)` is empty rather than `[gone]` and the first
  # detector cannot fire. Nothing here ever reaches the URL; the fetch refspec it
  # brings is what maps refs/heads/x to refs/remotes/origin/x.
  $GL remote add origin "$FIXTURES/unreachable-remote.git"
  $GL commit -q --allow-empty -m base
  LIFE_BASE=$($GL rev-parse HEAD)
  $GL commit -q --allow-empty -m advance
  LIFE_TIP=$($GL rev-parse HEAD)
  # The active dev branch, one commit ahead of base. Two decoys stand beside it:
  # origin/dev-foo would win a lexical sort of the glob, and origin/dev-4 would
  # win one against dev-05 unless the sort is a version sort.
  $GL update-ref refs/remotes/origin/dev-05 "$LIFE_TIP"
  $GL update-ref refs/remotes/origin/dev-foo "$LIFE_BASE"
  $GL update-ref refs/remotes/origin/dev-4 "$LIFE_BASE"
  # A local dev-05 at the same commit, which is the state a checkout-and-pull
  # leaves. Without it the short-spelling and refs/heads/ catch-up checks below
  # were green for the wrong reason: the hook compared two strings against a ref
  # that did not exist here at all, and `git merge dev-05` run for real in this
  # fixture fails in git. The sibling fixtures hold the other two states.
  $GL branch dev-05 "$LIFE_TIP"

  # ahead == 0, behind == 1. The fallback detector's case, and nothing else: this
  # branch has no upstream configured, so `[gone]` cannot be what refuses it.
  $GL branch stale-branch "$LIFE_BASE"
  $GL worktree add -q "$LIFE/wt-stale" stale-branch

  # upstream configured, remote-tracking ref absent -- what a pruning fetch leaves
  # behind after delete_branch_on_merge removes the branch. Placed at the dev tip
  # so ahead == 0 and behind == 0: the fallback cannot fire here, and a refusal is
  # the gone detector's alone.
  $GL branch gone-branch "$LIFE_TIP"
  $GL config -f "$LIFE/.git/config" branch.gone-branch.remote origin
  $GL config -f "$LIFE/.git/config" branch.gone-branch.merge refs/heads/gone-branch
  $GL worktree add -q "$LIFE/wt-gone" gone-branch

  # A fresh worktree branch at the dev tip: ahead == 0, behind == 0.
  $GL branch fresh-branch "$LIFE_TIP"
  $GL worktree add -q "$LIFE/wt-fresh" fresh-branch

  # A worktree branch carrying work of its own: ahead == 1.
  $GL branch work-branch "$LIFE_TIP"
  $GL worktree add -q "$LIFE/wt-work" work-branch
  git -C "$LIFE/wt-work" -c user.email=checks@example.invalid -c user.name=checks \
    commit -q --allow-empty -m own

  # The main checkout is moved to the same commit as the stale worktree branch, so
  # the two differ in exactly one thing: where the command runs. An identical
  # command is BLOCK in one and ALLOW in the other, which is the keying claim
  # stated as a check rather than as a sentence in a header.
  $GL update-ref refs/heads/main "$LIFE_BASE"

  WT_STALE="$LIFE/wt-stale"
  WT_GONE="$LIFE/wt-gone"
  WT_FRESH="$LIFE/wt-fresh"
  WT_WORK="$LIFE/wt-work"
  # Two levels below the root of the main checkout and of the stale worktree, for
  # issue #94: below the root is where git stops printing --git-dir and
  # --git-common-dir in the same form.
  mkdir -p "$LIFE/src/deep" "$WT_STALE/src/deep"
  LIFE_LINK="$FIXTURES/lifecycle-link"
  ln -s "$LIFE" "$LIFE_LINK"

  [ -d "$WT_STALE" ] && [ -d "$WT_GONE" ] && [ -d "$WT_WORK" ] && [ -d "$WT_FRESH" ] \
    && [ -d "$LIFE/src/deep" ] && [ -d "$WT_STALE/src/deep" ] && [ -d "$LIFE_LINK/src/deep" ] \
    && [ -d "$LIFE_LINK/wt-stale/src/deep" ] || {
    echo "the lifecycle worktrees were not created; every check below would pass without running the hook" >&2
    exit 1
  }
}
# docs/agent-rules.md from its title, which the boundary checks read.
build_rules_section() {
  AGENT_RULES="$SUITE_DIR/../docs/agent-rules.md"
  SECTION="$FIXTURES/boundary-section.md"
  # The whole document, from its title: every section of it is about the
  # boundary. awk from the title rather than a copy, so a renamed title is an
  # empty extraction and a red row below, not a silent read of whatever is there.
  awk '/^# What an unattended agent may do to a repository$/ {f=1} f' \
    "$AGENT_RULES" > "$SECTION"
}
# Its "Deliberately left open" list.
build_left_open() {
  needs SECTION
  LEFT_OPEN=$(awk '/^## Deliberately left open$/ {f=1; print; next} f && /^## / {exit} f' "$SECTION")
}
# report-stale-branches.sh's header.
build_report_header() {
  REPORT_HEADER="$FIXTURES/report-header.txt"
  awk 'NR == 1 { next } /^#/ { print; next } { exit }' \
      "$HOOKS/report-stale-branches.sh" > "$REPORT_HEADER"
}
# The plugin layout, repositories and stand-in gh of the housekeeping checks.
build_housekeeping() {
  # The generator and the real report are copied into a plugin layout of their
  # own, outside every fixture repository, as the plugin installs them (AG-1.7):
  # the generator is handed the repository as CLAUDE_PROJECT_DIR and run from /.
  # The repository's origin is a bare repository beside it, as the #100 section
  # does. gh is a
  # stand-in answering the report's read and the generator's read from separate
  # files, dispatched on the fields asked for. The --jq filters are not run by it
  # and are pinned as literals at the end.
  HK_GEN="$SUITE_DIR/../skills/housekeeping/housekeeping-commands.sh"
  HK_PLUGIN="$FIXTURES/hk-plugin"
  mkdir -p "$HK_PLUGIN/hooks" "$HK_PLUGIN/skills/housekeeping"
  cp "$HOOKS/report-stale-branches.sh" "$HK_PLUGIN/hooks/"
  cp "$HK_GEN" "$HK_PLUGIN/skills/housekeeping/"
  HK="$FIXTURES/hk"
  HK_ORIGIN="$FIXTURES/hk-origin.git"
  HK_BIN="$FIXTURES/hk-bin"
  HK_DIR="$FIXTURES/hk worktrees"
  mkdir -p "$HK_BIN" "$HK_DIR"
  git init -q -b main "$HK"
  HG="git -C $HK -c user.email=checks@example.invalid -c user.name=checks"
  $HG commit -q --allow-empty -m base
  HK_BASE=$($HG rev-parse HEAD)
  hk_commit() { $HG commit-tree -p "$2" -m "$1" "$HK_BASE^{tree}"; }
  # dev-02, dev-03 and dev-05 are in main; dev-01 and dev-04 each carry a commit
  # main does not. dev-04 is cut from dev-03, as each dev branch is cut after the
  # one before it merged: the plan's `git branch -d dev-03` runs from a checkout
  # standing on dev-04, and `-d` refuses a branch its HEAD does not contain.
  HK_DEV01=$(hk_commit dev-01 "$HK_BASE")
  HK_DEV02=$(hk_commit dev-02 "$HK_BASE")
  HK_DEV03=$(hk_commit dev-03 "$HK_BASE")
  HK_DEV04=$(hk_commit dev-04 "$HK_DEV03")
  HK_DEV05=$(hk_commit dev-05 "$HK_BASE")
  HK_MAIN=$($HG commit-tree -p "$HK_BASE" -p "$HK_DEV02" -p "$HK_DEV03" -p "$HK_DEV05" \
    -m "merge dev-02, dev-03 and dev-05" "$HK_BASE^{tree}")
  $HG update-ref refs/heads/main "$HK_MAIN"
  $HG branch dev-01 "$HK_DEV01"
  $HG branch dev-02 "$HK_DEV02"
  $HG branch dev-03 "$HK_DEV03"
  $HG branch dev-04 "$HK_DEV04"
  $HG branch dev-05 "$HK_DEV05"
  for b in hk-merged hk-dirty hk-broken hk-live hk-plain hk-gone hk-gone-unclassified \
      hk-gone-open hk-closed; do
    $HG branch "$b" "$HK_BASE"
  done
  git clone -q --bare "$HK" "$HK_ORIGIN"
  $HG remote add origin "$HK_ORIGIN"
  $HG fetch -q origin
  # The main checkout stands on dev-04, the shape of the #126 repro.
  $HG checkout -q dev-04
  for b in hk-merged hk-dirty hk-broken hk-live hk-gone hk-gone-unclassified hk-gone-open dev-02; do
    $HG worktree add -q "$HK_DIR/$b" "$b"
  done
  $HG worktree add -q --detach "$HK_DIR/detached" "$HK_BASE"
  for d in hk-merged hk-dirty hk-broken hk-live hk-gone hk-gone-unclassified hk-gone-open \
      dev-02 detached; do
    need_worktree "$HK_DIR/$d" "housekeeping $d"
  done
  HK_DIR=$(cd -P "$HK_DIR" && pwd)
  # Paths as the generator prints them: %q, and the only character in these that
  # it escapes is the space.
  HK_Q=${HK_DIR// /\\ }
  touch "$HK_DIR/hk-dirty/untracked"
  # A worktree whose status cannot be read: its .git file points nowhere, so
  # `git -C <it> status` fails, and empty output from a failed read is not a clean
  # tree. The first version read it as one.
  echo 'gitdir: /nonexistent/hk-broken' > "$HK_DIR/hk-broken/.git"
  # Live: this suite's own process and its real start time. Stale: the same pid
  # with a start time it never had, which is a pid handed to something else; and a
  # pid above any pid_max, which is a process that is gone.
  HK_SELF_START=$(awk '{ sub(/^.*\) /, ""); print $20 }' "/proc/$$/stat" 2>/dev/null)
  $HG worktree lock --reason "claude session live (pid $$ start $HK_SELF_START)" "$HK_DIR/hk-live"
  $HG worktree lock --reason "claude session reused (pid $$ start 1)" "$HK_DIR/hk-merged"
  # hk-gone-open is the case the report cannot help with: a branch with an open
  # pull request is clear, so the report never names it, and only the generator's
  # own test for a branch keeps its worktree's lock. A mutation that dropped that
  # test passed the suite until this row was added; the unclassified row is named
  # by the report and skipped before the test is reached.
  for d in hk-gone hk-gone-unclassified hk-gone-open detached; do
    $HG worktree lock --reason "claude session gone (pid 4194399 start 1)" "$HK_DIR/$d"
    rm -rf "${HK_DIR:?}/$d"
  done

  cat > "$HK_BIN/gh" <<'GH'
#!/bin/bash
# The settings as required; the report's pull request read from HK_PRS_REPORT
# and the generator's from HK_PRS_GEN, told apart by the one field only the
# generator asks for. An unset file is a failed read.
case "$1" in
  api) printf 'false\tfalse\ttrue\n' ;;
  pr)
    case "$*" in
      *baseRefName*) [ -n "$HK_PRS_GEN" ] && cat "$HK_PRS_GEN" ;;
      *)             [ -n "$HK_PRS_REPORT" ] && cat "$HK_PRS_REPORT" ;;
    esac ;;
  *) exit 1 ;;
esac
GH
  chmod +x "$HK_BIN/gh"
  # The report's columns: head, state, number, head commit.
  HK_PRS_R="$FIXTURES/hk-prs-report.tsv"
  printf '%s\t%s\t%s\t%s\n' \
    hk-merged MERGED 1 "$HK_BASE" \
    hk-dirty MERGED 2 "$HK_BASE" \
    hk-live MERGED 3 "$HK_BASE" \
    hk-plain MERGED 4 "$HK_BASE" \
    hk-gone MERGED 5 "$HK_BASE" \
    hk-closed CLOSED 6 "$HK_BASE" \
    hk-broken MERGED 11 "$HK_BASE" \
    hk-gone-open OPEN 13 "$HK_BASE" > "$HK_PRS_R"
  # The generator's columns: number, head, base, state. dev-04 is the #126 repro:
  # its pull request into main open, and another open against it. dev-01's merged,
  # and it carries a commit since that main does not have. dev-02 and dev-03 are
  # merged and contained; dev-02 alone is checked out somewhere.
  HK_PRS_BASE="$FIXTURES/hk-prs-gen-base.tsv"
  printf '%s\t%s\t%s\t%s\n' \
    12 dev-01 main MERGED \
    7 dev-02 main MERGED \
    8 dev-03 main MERGED \
    9 dev-04 main OPEN \
    10 hk-on-dev-04 dev-04 OPEN > "$HK_PRS_BASE"
  HK_PRS_HELD="$FIXTURES/hk-prs-gen-held.tsv"
  HK_PRS_DUE="$FIXTURES/hk-prs-gen-due.tsv"
  cp "$HK_PRS_BASE" "$HK_PRS_HELD"
  printf '20\tdev-05\tmain\tMERGED\n21\thk-in-flight\tdev-05\tOPEN\n' >> "$HK_PRS_HELD"
  cp "$HK_PRS_BASE" "$HK_PRS_DUE"
  printf '20\tdev-05\tmain\tMERGED\n' >> "$HK_PRS_DUE"
}
# The first paragraph of this suite's header.
build_self_paragraph() {
  SELF_PARAGRAPH="$FIXTURES/check-hooks-first-paragraph.txt"
  first_comment_block "$SUITE_TEXT" > "$SELF_PARAGRAPH"
}
# The whole of this suite's header.
build_self_header() {
  SELF_WHOLE_HEADER="$FIXTURES/check-hooks-header.txt"
  awk 'NR == 1 { next } /^#/ { print; next } { exit }' "$SUITE_TEXT" > "$SELF_WHOLE_HEADER"
}
# The PATH of symlinks, and its twin without jq.
build_farm() {
  # jq off PATH, built here rather than assumed about the machine: a directory of
  # symlinks to every executable on this suite's own PATH -- plus a `gh`, which GH
  # IN THE FARM below synthesises if the host gave none -- and a copy of it with
  # jq removed. Every tool, not the ones a hook is known to call today -- a list of
  # those would be a claim, and the next hook to call a new tool would refuse
  # without jq for a reason no check names.
  #
  # The with-jq twin is the control that makes the other one evidence. A hook that
  # refuses under the jq-less PATH might be refusing because the fixture is broken
  # -- a tool missing, a link dangling -- and that refusal would read as the fix. So
  # every jq-less BLOCK below stands beside the same payload under the twin, which
  # must ALLOW, and the guard asserts the two directories differ by jq and nothing
  # else.
  WITH_JQ_BIN="$FIXTURES/path-with-jq"
  NO_JQ_BIN="$FIXTURES/path-without-jq"
  mkdir -p "$WITH_JQ_BIN"
  IFS=: read -ra SUITE_PATH_DIRS <<< "$PATH"
  for d in "${SUITE_PATH_DIRS[@]}"; do
    [ -d "$d" ] || continue
    # ln -t without -f keeps the first of two same-named tools, which is the one
    # PATH lookup would have found; the "File exists" for the second is expected.
    find "$d" -maxdepth 1 \( -type f -o -type l \) -perm -u+x \
      -exec ln -s -t "$WITH_JQ_BIN" {} + 2>/dev/null
  done

  farm_stub_gh "$WITH_JQ_BIN" || {
    echo "no gh could be synthesised into the symlink farm; the #108 fixtures below prove nothing" >&2
    exit 1
  }

  cp -a "$WITH_JQ_BIN" "$NO_JQ_BIN"
  rm -f "$NO_JQ_BIN/jq"
  # Whether each farm holds a `jq` is asked of the directory, through `farm_has`,
  # and never of the calling shell, for the reason GH IN THE FARM gives: a `jq`
  # function exported by the invoker's profile resolves ahead of PATH, under the
  # jq-less PATH too, and this guard read it as a `jq` the copy still held and
  # aborted the whole run on that host (#174). The issue file of #174 drives this
  # guard's text under a shell that defines `jq`.
  farm_has "$WITH_JQ_BIN" jq \
    && ! farm_has "$NO_JQ_BIN" jq \
    && [ "$(diff <(ls -A "$WITH_JQ_BIN") <(ls -A "$NO_JQ_BIN") | grep -c '^[<>]')" = 1 ] \
    && [ "$(diff <(ls -A "$WITH_JQ_BIN") <(ls -A "$NO_JQ_BIN") | grep '^[<>]')" = '< jq' ] || {
    echo "the jq-less PATH fixture is not the with-jq one minus jq; the checks using it prove nothing" >&2
    exit 1
  }
}
# The farm without git, and without gh.
build_env_bins() {
  needs WITH_JQ_BIN
  ENV_NO_GIT_BIN="$FIXTURES/path-without-git"
  ENV_NO_GH_BIN="$FIXTURES/path-without-gh"
  cp -a "$WITH_JQ_BIN" "$ENV_NO_GIT_BIN"
  cp -a "$WITH_JQ_BIN" "$ENV_NO_GH_BIN"
  rm -f "$ENV_NO_GIT_BIN/git"
  rm -f "$ENV_NO_GH_BIN/gh"
  # The same guard #95 puts on its jq-less twin, for the same reason: a hook that
  # refuses under one of these might be refusing because the fixture is broken, and
  # that refusal would read as the property being checked. What has to be true is
  # that the tool cannot be found under $dir, and that $dir is otherwise the farm.
  #
  # HOW IT GOT THAT WAY USED TO DEPEND ON THE MACHINE, and no longer does. With the
  # tool installed, the farm holds it, `rm` took it out, and the two directories
  # differ by exactly that one name. WITHOUT it, the farm never held it, `rm -f`
  # removed nothing, and the two were identical -- so the first version of this
  # guard, demanding a one-name difference, aborted the whole suite on any machine
  # with no `gh`, at this section, skipping every section below it including #104's
  # coverage derivations. That is a dependence on the invoker's machine, which is
  # the one thing #103's Q21 and this section's own preamble say there must not be,
  # and the abort blamed the fixture for what was true of the machine. Found by
  # Bertan's review of PR #150; reproduced by building a farm with no `gh` in it.
  #
  # The fix that answered that review tolerated the no-difference copy instead, and
  # said so in a paragraph here. It ran everywhere, and it paid for that in the one
  # currency this section deals in: on a machine with no `gh` the `gh`-less
  # environment WAS the ordinary environment, so the GH-108.6 checks below asserted
  # their verdicts twice rather than once and were evidence about `gh` on no such
  # machine. #155 took the tolerance back out by removing what it tolerated. The
  # farm is given a `gh` where it is built -- the host's, or a stub -- so the
  # difference here is one name on every machine and this guard requires it
  # unconditionally.
  #
  # WHICH TOOL MAY BE SYNTHESISED AND WHICH MAY NOT is argued in full where the stub
  # is made, under GH IN THE FARM in the #95 section above; the short of it is that
  # `gh` is a dependency of no hook, so a name is all the fixture wants of it, while
  # `git` is a dependency of this suite, so a farm with no `git` is a machine this
  # suite cannot run on and a fake one would answer the questions the hooks are
  # judged on. `report-stale-branches.sh` is the only file in .claude/hooks/ that
  # calls `gh` at all, and it degrades to `no gh on PATH` by design, which GH-108.10
  # drives. The loop below is written for both tools because the RULE is the same --
  # the farm minus exactly this one name -- and not because `git` could be stubbed
  # to satisfy it.
  for pair in "git:$ENV_NO_GIT_BIN" "gh:$ENV_NO_GH_BIN"; do
    tool=${pair%%:*}; dir=${pair#*:}
    # Asked separately from the difference below, because the two have different
    # causes and one message for both would misname either: a farm holding no `git`
    # is a machine without git, and a farm holding no `gh` is a stub that was not
    # made. Neither is the fixture being the wrong shape, which is what the second
    # message says.
    farm_has "$WITH_JQ_BIN" "$tool" || {
      echo "the symlink farm holds no $tool at all, so the $tool-less fixture is not it minus one name; the checks using it prove nothing" >&2
      exit 1
    }
    ! farm_has "$dir" "$tool" \
      && [ "$(diff <(ls -A "$WITH_JQ_BIN") <(ls -A "$dir") | grep '^[<>]')" = "< $tool" ] || {
      echo "the $tool-less PATH fixture is not the symlink farm minus $tool; the checks using it prove nothing" >&2
      exit 1
    }
  done
}
# The #108 environments a hook can stand in.
build_env_repos() {
  needs GE
  ENV_REPOS="$FIXTURES/env"
  mkdir -p "$ENV_REPOS"
  # A directory that is no repository. Nothing is created in it on purpose: the
  # absence is the fixture.
  ENV_NOREPO="$ENV_REPOS/not-a-repository"
  mkdir -p "$ENV_NOREPO"
  # The control. An ordinary branch, an origin, one commit -- the environment the
  # other five differ from in one named way each.
  ENV_PLAIN="$ENV_REPOS/plain"
  git init -q -b feature-x "$ENV_PLAIN"
  git -C "$ENV_PLAIN" remote add origin "$FIXTURES/unreachable-remote.git"
  git -C "$ENV_PLAIN" $GE commit -q --allow-empty -m base
  # A detached HEAD: two commits, so detaching leaves a real one checked out.
  ENV_DETACHED="$ENV_REPOS/detached-head"
  git init -q -b feature-x "$ENV_DETACHED"
  git -C "$ENV_DETACHED" remote add origin "$FIXTURES/unreachable-remote.git"
  git -C "$ENV_DETACHED" $GE commit -q --allow-empty -m base
  git -C "$ENV_DETACHED" $GE commit -q --allow-empty -m second
  git -C "$ENV_DETACHED" checkout -q --detach HEAD
  # No remote at all.
  ENV_NO_ORIGIN="$ENV_REPOS/no-origin"
  git init -q -b feature-x "$ENV_NO_ORIGIN"
  git -C "$ENV_NO_ORIGIN" $GE commit -q --allow-empty -m base

  # THE TWO DEV-REF FIXTURES, each a lifecycle repository in the shape the
  # no-work-on-stale-branch.sh section builds: a stale worktree branch at base and
  # a merged one whose upstream is gone. They differ from that one in how many
  # origin/dev-NN refs stand over them -- none, and two -- which is the pair of
  # cells #103's audit left unpinned.
  #
  # In the two-ref fixture dev-05 sits at base and dev-06 at the tip, so the two
  # refs disagree about the stale branch: against dev-06 it is behind and stale,
  # against dev-05 it is level and clear. A refusal there is evidence that the
  # HIGHEST was taken, and the message names which. A fixture with both refs at the
  # tip would refuse whichever was chosen and would be evidence about neither.
  # env_lifecycle, which builds each of them, is in the library since the #144
  # issue file built a third with it.
  ENV_DEV_NONE="$ENV_REPOS/no-dev-ref"
  ENV_DEV_TWO="$ENV_REPOS/two-dev-refs"
  env_lifecycle "$ENV_DEV_NONE"
  env_lifecycle "$ENV_DEV_TWO" dev-05:base dev-06:tip

  # Each fixture asserted to be the thing its name claims, because every verdict
  # below is read as evidence about that one difference. An unbuilt worktree or a
  # HEAD that is still on a branch would leave a column of permits that read as the
  # hooks abstaining when what abstained was the fixture.
  [ -d "$ENV_PLAIN/.git" ] && [ -d "$ENV_NO_ORIGIN/.git" ] \
    && [ ! -e "$ENV_NOREPO/.git" ] \
    && [ -z "$(git -C "$ENV_DETACHED" branch --show-current)" ] \
    && [ "$(git -C "$ENV_PLAIN" branch --show-current)" = feature-x ] \
    && [ -z "$(git -C "$ENV_NO_ORIGIN" remote)" ] \
    && [ "$(git -C "$ENV_PLAIN" remote)" = origin ] \
    && [ -z "$(git -C "$ENV_DEV_NONE" for-each-ref --format='%(refname:short)' 'refs/remotes/origin/dev-*')" ] \
    && [ "$(git -C "$ENV_DEV_TWO" for-each-ref --format='%(refname:short)' 'refs/remotes/origin/dev-*' | sort -V | tr '\n' ' ')" = 'origin/dev-05 origin/dev-06 ' ] \
    && [ -d "$ENV_DEV_NONE/wt-stale" ] && [ -d "$ENV_DEV_NONE/wt-gone" ] \
    && [ -d "$ENV_DEV_TWO/wt-stale" ] && [ -d "$ENV_DEV_TWO/wt-gone" ] || {
    echo "the #108 environment fixtures are not what they claim; every verdict below would be evidence about the fixture" >&2
    exit 1
  }
  # AND THAT THE TWO REFS DISAGREE, asked separately because it is the whole of
  # what makes a two-ref verdict evidence about WHICH ref was chosen rather than
  # about there being one. dev-05 stands level with the stale branch and dev-06 one
  # commit ahead of it, so a hook reading the lower ref calls that branch clear and
  # one reading the higher calls it stale. With both at the tip the branch is stale
  # either way, every check below still passes, and the mutation registered against
  # this fixture -- sort -V | tail -1 replaced by sort | head -1 -- survives.
  [ "$(git -C "$ENV_DEV_TWO" rev-parse refs/remotes/origin/dev-05)" \
    = "$(git -C "$ENV_DEV_TWO" rev-parse refs/heads/stale-branch)" ] \
    && [ "$(git -C "$ENV_DEV_TWO" rev-parse refs/remotes/origin/dev-06)" \
         != "$(git -C "$ENV_DEV_TWO" rev-parse refs/heads/stale-branch)" ] || {
    echo "the two dev refs do not disagree about the stale branch, so no verdict below says which was taken" >&2
    exit 1
  }
  # AND THAT THE NO-REF FIXTURE'S STALE BRANCH IS ACTUALLY BEHIND. Its permit is
  # read as the fallback detector abstaining for want of a dev ref; a branch level
  # with the tip would be permitted by a hook reading every ref there is, and the
  # check could not tell the two apart. Asked of the branches rather than of the
  # refs, because there are no refs over there to ask.
  [ "$(GIT_DIR="$ENV_DEV_NONE/.git" git rev-list --count refs/heads/stale-branch..refs/heads/gone-branch)" = 1 ] || {
    echo "the no-dev-ref fixture's stale branch is not one commit behind, so its permit would not be the abstention it is read as" >&2
    exit 1
  }
}
# A copy of the report in a tree that is not a repository.
build_report_copy() {
  needs ENV_REPOS
  ENV_REPORT_COPY="$ENV_REPOS/report-copy/.claude/hooks"
  mkdir -p "$ENV_REPORT_COPY"
  cp "$HOOKS/report-stale-branches.sh" "$ENV_REPORT_COPY/"
  [ -s "$ENV_REPORT_COPY/report-stale-branches.sh" ] || {
    echo "the report copy was not made; the checks against it would prove nothing" >&2
    exit 1
  }
}
# A copy of the report in a repository whose origin is not there.
build_offline_report() {
  needs ENV_REPOS GE
  ENV_OFFLINE="$ENV_REPOS/offline"
  mkdir -p "$ENV_OFFLINE/.claude/hooks"
  git init -q -b feature-x "$ENV_OFFLINE"
  git -C "$ENV_OFFLINE" $GE commit -q --allow-empty -m base
  git -C "$ENV_OFFLINE" remote add origin "$ENV_REPOS/there-is-no-remote-here.git"
  cp "$HOOKS/report-stale-branches.sh" "$ENV_OFFLINE/.claude/hooks/"
  [ -s "$ENV_OFFLINE/.claude/hooks/report-stale-branches.sh" ] \
    && [ ! -e "$ENV_REPOS/there-is-no-remote-here.git" ] \
    && [ "$(git -C "$ENV_OFFLINE" remote)" = origin ] || {
    echo "the offline report fixture is not a repository with an unreachable origin; the checks against it would prove nothing" >&2
    exit 1
  }
  ENV_OFFLINE_REPORT="$ENV_OFFLINE/.claude/hooks/report-stale-branches.sh"
}
# A computer where the env guard is set up.
build_env_guard_home() {
  ENV_GUARD_HOME="$FIXTURES/env-guard-home"
  mkdir -p "$ENV_GUARD_HOME/src/app"
  env -i HOME="$ENV_GUARD_HOME" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 git -C "$ENV_GUARD_HOME/src/app" init -q
  printf 'A_SETTING=zz-made-up-suite-value-zz\n' > "$ENV_GUARD_HOME/src/app/.env"
  env -i HOME="$ENV_GUARD_HOME" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 \
    python3 "$HOOKS/env-guard/install.py" --folder "$ENV_GUARD_HOME/src" --apply >/dev/null 2>&1
  [ -r "$ENV_GUARD_HOME/.agent-guards/settings.json" ] || {
    echo "the set-up env guard fixture was not installed; the gh guard's rows below would prove nothing" >&2
    exit 1
  }
}
# One line of 512 KB, for the library timings.
build_long_line() {
  LIB_LONG="$FIXTURES/line-512k.txt"
  { cap_line 524288 '; git push --force origin main'; printf '\n'; } > "$LIB_LONG"
  cap_guard '512 KB library line' 524289 "$(wc -c < "$LIB_LONG" | tr -d ' ')"
}
# mutate-hooks.sh's registry rows.
build_mut_rows() {
  MUT_ROWS=$(awk '/^MUTATIONS=\$\(cat <</ { f = 1; next }
                  f && /^MUTATIONS$/ { exit }
                  f' "$MUT")
  [ -n "$MUT_ROWS" ] || {
    echo "no mutation rows were read out of mutate-hooks.sh; the checks below prove nothing" >&2
    exit 1
  }
}
# What `mutate-hooks.sh --list` prints.
build_mut_list() {
  MUT_LIST_ERR="$FIXTURES/mutate-hooks-list.err"
  MUT_LIST=$(bash "$MUT" --list 2>"$MUT_LIST_ERR")
  MUT_LIST_STATUS=$?
  if [ -z "$MUT_LIST" ] || [ "$MUT_LIST_STATUS" != 0 ]; then
    echo "mutate-hooks.sh --list exited $MUT_LIST_STATUS and printed $(printf '%s' "$MUT_LIST" | grep -c .) lines, so the #148 checks below prove nothing" >&2
    sed 's/^/       /' "$MUT_LIST_ERR" >&2
    exit 1
  fi
}
