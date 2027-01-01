#!/bin/bash
# THE ISSUE FILE OF AG-312: `mutate-hooks.sh --costs` says what each row takes,
# which is what .github/workflows/mutations.yml deals the rows into jobs by.
#
# Why: the rows were dealt by their number, which was right while each ran the
# whole suite. Since AG-311 a row runs its own check files, and what one takes
# differs by the files it needs.
#
# WHAT IS DRIVEN. The harness, as a process, on a copy whose registry and table
# of seconds are the fixture's own, beside check files that hold nothing but
# their tags and a stub check-hooks.sh that writes down that it was run.
#
# WHAT IS NOT HERE. The dealing itself, and the workflow that calls it, are not
# hooks: tests/test_mutations_workflow.py asks about those.
#
# NO FIXTURE LINE BELOW OPENS WITH `req`, for the reason AG-311.sh gives.

section "=== issue AG-312: the harness says what each mutation row takes, for the rows to be dealt by ==="

requirement AG-312.1 <<'REQ'
- text: `mutate-hooks.sh --costs` prints, for a program to read, one line for
  every row of the registry in its order: `row`, the row's ID, the seconds one
  run of its check files takes by the table of seconds, and those files, the
  four fields split by tabs. A row that runs nothing -- its edit leaves the file
  as it was, the registry's reading refuses it, or no check file is tagged with
  a requirement it names -- has 0 seconds and `-` for its files, and is printed
  all the same. Nothing else is on stdout, and no suite runs.
- from: AG-312
- kind: defect-permitting
- status: active
- direction: static: it drives `--costs` against fixtures and reads its lines
- note: The workflow deals the rows these lines name, so a row left out of them
  is a row the gate never runs.
REQ
requirement AG-312.2 <<'REQ'
- text: A file a row needs with no time in the table is counted at the default,
  and `--costs` names it in a line of its own: `untimed`, the file and the
  seconds it was counted at, split by tabs. Neither that nor an entry for a file
  that is not there stops `--costs`, which exits 0 and prints every row.
- from: AG-312
- kind: defect-permitting
- status: active
- direction: static: it drives `--costs` against fixtures
- note: '`--list` and the suite still refuse an entry for a file that is gone
  (AG-311.8). The run that deals the rows is not the place to stop for it.'
REQ
requirement AG-312.3 <<'REQ'
- text: The seconds a check file with no time is counted at are no fewer than
  those of the slowest issue file in the table, `unsplit.sh` not counted.
- from: AG-312
- kind: defect-permitting
- status: active
- direction: static: it reads the table and the default out of the harness
REQ
requirement AG-312.4 <<'REQ'
- text: '`mutate-hooks.sh --costs` is refused beside `--whole-suite`, and prints
  nothing on stdout: what a row takes with its own files says nothing about a
  run of the whole suite.'
- from: AG-312
- kind: defect-permitting
- status: active
- direction: static: it runs the harness with both and reads its status
REQ
shape_pin 'AG-312.1:static AG-312.2:static AG-312.3:static AG-312.4:static'

needs MUT
AG312="$FIXTURES/ag312"
mkdir -p "$AG312"

# A copy of the harness over fixture rows and a fixture table: start-up and the
# end-of-run file are 100 s a run, GH-1.sh 10 s and GH-2.sh 20 s; GH-3.sh and
# GH-5.sh have no time and are counted at 1000 s. No row needs GH-5.sh.
ag312_fixture() {  # ag312_fixture <dir> <rows> <table>
  harness_fixture "$1" "$2" || return 1
  AG312_TABLE=$3 awk '
    /^PARTIAL_SECONDS=/ { print "PARTIAL_SECONDS=100"; next }
    /^NEW_FILE_SECONDS=/ { print "NEW_FILE_SECONDS=1000"; next }
    /^FILE_SECONDS=\$\(cat <</ { print; print ENVIRON["AG312_TABLE"]; body = 1; next }
    body && /^TIMES$/ { body = 0 }
    !body' "$1/mutate-hooks.sh" > "$1/harness" && mv "$1/harness" "$1/mutate-hooks.sh" || return 1
  mkdir -p "$1/checks"
  local n
  for n in 1 2 3 5; do printf 'req GH-%s\n' "$n" > "$1/checks/GH-$n.sh"; done
  printf 'printf "%%s\\n" "$*" >> "${0%%/*}.runs"\n' > "$1/check-hooks.sh"
  printf 'alpha\n' > "$1/hook.sh"
  printf '# A fixture\n\n## Boundary issues\n\n### GH-1\n- status: active\n' > "$1/requirements.md"
  : > "$1.runs"
}
AG312_ROWS='one-file%hook.sh%s/alpha/beta/%GH-1%caught
two-files%hook.sh%s/alpha/beta/%GH-2 GH-1%caught
no-time%hook.sh%s/alpha/beta/%GH-3%caught
edit-does-nothing%hook.sh%s/nothing-matches-this/x/%GH-1%caught
tagged-nowhere%hook.sh%s/alpha/beta/%GH-1 GH-4%caught
refused%hook.sh%s/alpha/beta/%GH-1%no-such-outcome
sed-refuses%hook.sh%s/unterminated%GH-1%caught
selftest-applies-nothing%hook.sh%s/nothing-matches-this/x/%GH-1%did-not-apply'
AG312_WANT=$(printf 'row\t%s\t%s\t%s\n' \
  one-file 110 'GH-1.sh' \
  two-files 130 'GH-1.sh GH-2.sh' \
  no-time 1100 'GH-3.sh' \
  edit-does-nothing 0 - \
  tagged-nowhere 0 - \
  refused 0 - \
  sed-refuses 0 - \
  selftest-applies-nothing 0 -
  printf 'untimed\tGH-3.sh\t1000\n')
ag312_fixture "$AG312/costs" "$AG312_ROWS" 'GH-1.sh 10
GH-2.sh 20'

req AG-312.1
AG312_OUT=$(bash "$AG312/costs/mutate-hooks.sh" --costs 2>"$AG312/costs.err")
tok '--costs exits 0' '0' "$?"
tok 'a line a row in the order of the registry, with what a run of its files takes, and nothing else' \
    "$(grep '^row' <<< "$AG312_WANT")" "$(grep -v '^untimed' <<< "$AG312_OUT")"
tok 'and runs no suite' '' "$(cat "$AG312/costs.runs")"
req AG-312.2
tok 'the file a row needs with no time is named, and the one no row needs is not' \
    "$(grep '^untimed' <<< "$AG312_WANT")" "$(grep '^untimed' <<< "$AG312_OUT")"
ag312_fixture "$AG312/stale" "$AG312_ROWS" 'GH-1.sh 10
GH-2.sh 20
GH-8.sh 20'
AG312_OUT=$(bash "$AG312/stale/mutate-hooks.sh" --costs 2>/dev/null)
tok 'an entry for a file that is not there stops nothing' '0' "$?"
tok 'and every line is printed all the same' "$AG312_WANT" "$AG312_OUT"

req AG-312.4
AG312_OUT=$(bash "$AG312/costs/mutate-hooks.sh" --costs --whole-suite 2>"$AG312/whole.err")
tok '--costs beside --whole-suite is refused' '64' "$?"
tok 'with nothing on stdout' '' "$AG312_OUT"
holds 'saying why' "$(cat "$AG312/whole.err")" "--costs gives what each row takes with its own check files"
AG312_OUT=$(bash "$AG312/costs/mutate-hooks.sh" --whole-suite --costs 2>/dev/null)
tok 'in either order' '64' "$?"

# THE REAL TABLE AND THE REAL DEFAULT, each read out of the harness. A table
# that reads as empty would put nothing above the default, so it is counted.
req AG-312.3
AG312_ENTRIES=$(sed -n '/^FILE_SECONDS=/,/^TIMES$/p' "$MUT" | sed '1d;$d' | grep -E '^(GH|AG)-')
[ "$(grep -c . <<< "$AG312_ENTRIES")" -gt 20 ] \
  || fail static 'too few entries were read out of the table of seconds for the check below to ask anything'
AG312_DEFAULT=$(awk -F= '/^NEW_FILE_SECONDS=/ { print $2; exit }' "$MUT")
[ -n "$AG312_DEFAULT" ] || fail static 'no default was read out of the harness'
tok 'no issue file in the table takes longer than a file with no time is counted at' '' \
    "$(awk -v most="${AG312_DEFAULT:-0}" '$2 + 0 > most + 0 { printf "%s ", $1 }' <<< "$AG312_ENTRIES")"

sourced_to_end
