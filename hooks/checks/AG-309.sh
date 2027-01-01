#!/bin/bash
# THE ISSUE FILE OF AG-309: `check-hooks.sh --only <file>...` runs only the
# chosen check files, and its output can never be taken for a whole run's.
#
# WHAT IS DRIVEN, in two ways. The driver itself, as a process, over a copy of
# it whose check files are stubs: the real check-hooks.sh, checks/library.sh,
# lib/ and fixtures/, and under checks/ a file for each thing asked, so that a
# run costs the driver's prelude and nothing else. And the real suite twice,
# with a real file chosen, for what only the real end-of-run file says: once as
# it stands, and once a copy of it with a violation planted for each check that
# reads the run's own state, each of which has to be red there.
#
# WHAT IS NOT HERE. The fixtures for the matrix and the findings of a partial
# run are in the end-of-run file, which defines the reader they are asked of and
# is sourced after this one.

section "=== issue AG-309: a partial run runs the chosen files, and never passes for a whole run ==="

requirement AG-309.1 <<'REQ'
- text: `check-hooks.sh --only <file>...` sources the chosen files of `checks/`
  and then `end-of-run.sh`. A file is named by its bare name on the list the
  driver derives, `unsplit.sh` included, and the chosen files run in the order
  of that list, not in the order given. The option works with `--matrix`, in
  either order, and with `CHECK_HOOKS_DIR`. A run without the option sources
  every file and says `ALL CHECKS PASSED` or `SOME CHECKS FAILED`, and nothing
  about a partial run.
- from: AG-309
- kind: defect-permitting
- status: active
- direction: static: it runs the driver and reads what it ran and printed
- note: That each chosen file gives what it gives in a whole run is AG-310's.
REQ
requirement AG-309.2 <<'REQ'
- text: `--only` with no name, with a name that is not on the list, with a name
  given twice, or naming `library.sh` or `end-of-run.sh`, is a usage error: the
  driver exits 64, names the problem on stderr, sources no check file, and
  prints no verdict and no matrix. So is `--only` given twice, an argument
  that begins with `--only` and is not exactly it, and any other argument
  beside `--only` that is neither `--matrix` nor a name after it.
- from: AG-309
- kind: defect-permitting
- status: active
- direction: static: it runs the driver with each and reads its status and its streams
REQ
requirement AG-309.3 <<'REQ'
- text: The first line a partial run prints says that it is partial and names
  the files it runs, and so does the last, which begins `PARTIAL RUN PASSED`
  with exit status 0 or `PARTIAL RUN FAILED` with another. It prints neither
  `ALL CHECKS PASSED` nor `SOME CHECKS FAILED`, also when every file is named.
  With `--matrix` both lines are on the stdout the matrix is on. No line a
  partial run adds opens with a file name or a requirement ID, and none looks
  like a result row. A check file that changes what says which kind of run
  this is, the variable or the copy the last lines read, by assigning it or by
  declaring it, fails the run, which names that file and puts the value back,
  so that a partial run's lines still say partial.
- from: AG-309
- kind: defect-permitting
- status: active
- direction: static: it runs the driver and reads what it printed
- note: A line that opens with a name of the grammar of a requirement ID is
  read by `mutate-hooks.sh` as a requirement heading of the matrix.
REQ
requirement AG-309.4 <<'REQ'
- text: In a partial run every guard against a file that stops early stays on
  for each chosen file and for `end-of-run.sh`: a file that returns before its
  last line, exits before it with status 0, or does not end with
  `sourced_to_end` makes the run fail. A file under `checks/` that is on no list
  still fails a partial run, and a file on the list that was not chosen does
  not.
- from: AG-309
- kind: defect-permitting
- status: active
- direction: static: it runs the driver over files built to do each
REQ
requirement AG-309.5 <<'REQ'
- text: The matrix of a partial run says in its heading that it is partial and
  gives no covered count. An active requirement with no result reads `not asked
  in this partial run`; one with results shows its counts and its rows and
  never says `covered`, since a file that was not chosen may ask about it too.
  A gap, a retired and a superseded entry read as they do in a whole run. It
  holds a heading for every requirement, as a whole run's matrix does.
- from: AG-309
- kind: defect-permitting
- status: active
- direction: static: it reads the matrix of a fixture and of a partial run
REQ
requirement AG-309.6 <<'REQ'
- text: A check of `end-of-run.sh` that a partial run cannot answer is left out
  and named in the output, with and without `--matrix`, or narrowed to the
  chosen files; every other check there runs unchanged, on definitions a
  partial run has too, and reads every requirement entry as in a whole run.
  Left out: the two
  GH-144.4 readings of the judged record, the GH-205.1 question for a file
  nothing declares and its guard that an entry was declared, the GH-205.3
  comparison of the families' scope with the pins, the FR-46 coverage finding,
  the FR-45 shape finding, both GH-148 checks, the list of every verdict
  fixture row, and GH-279.3's reading of the marks of the two blocks of
  verdict fixtures, which GH-279.sh makes about the whole run (AG-310), and
  AG-311.2's comparison of the tags with the record (AG-311).
  Narrowed: GH-205.1 still holds each entry a chosen file declares
  to its file and each legacy entry to a hand-written one, and GH-205.2 holds
  the entries `generate-requirements.sh --check` lists for the chosen files to
  the ones they declared, in both directions.
- from: AG-309
- kind: defect-permitting
- status: active
- direction: static: it drives the narrowed pieces against fixtures and reads one partial run
- note: The list of what is left out is the same in every partial run, also when
  `unsplit.sh` is chosen. What a partial run does not answer, the whole suite
  does, and CI runs the whole suite.
REQ
shape_pin 'AG-309.1:static AG-309.2:static AG-309.3:static AG-309.4:static AG-309.5:static AG-309.6:static'

# --- the choosing of names, asked of the function ------------------------------
AG309="$FIXTURES/ag309"
mkdir -p "$AG309"
AG309_LIST=$'unsplit.sh\nGH-2.sh\nGH-10.sh\nAG-1.sh'

req AG-309.1
tok 'the chosen names come out in the order of the list, not the order given' \
  'status 0: unsplit.sh GH-10.sh AG-1.sh' \
  "$(out=$(chosen_checks "$AG309_LIST" AG-1.sh unsplit.sh GH-10.sh); printf 'status %s: %s' "$?" "$out")"
req AG-309.2
tok 'no name, an unknown one, one given twice and the two files that are not chosen are each refused, naming the problem' \
"status 1: --only names no file
status 1: GH-3.sh is not a check file of this suite
status 1: checks/GH-2.sh is not a check file of this suite
status 1: GH-2.sh GH-10.sh is not a check file of this suite
status 1: GH-2.sh is named twice
status 1: library.sh cannot be chosen: it is the helper library, which every run loads
status 1: end-of-run.sh cannot be chosen: every run sources it, after the last chosen file" \
  "$(for names in '' GH-3.sh checks/GH-2.sh 'GH-2.sh GH-10.sh' 'GH-2.sh|GH-2.sh' library.sh end-of-run.sh; do
       IFS='|' read -r -a ag309_args <<< "$names"
       out=$(chosen_checks "$AG309_LIST" ${ag309_args[@]+"${ag309_args[@]}"}); printf 'status %s: %s\n' "$?" "$out"
     done)"

# --- the driver, over stub check files ----------------------------------------
# AG309_SUITE is the driver and what it needs, with stubs under checks/. Each
# stub writes its name to $AG309_LOG, which says what ran and in which order.
# Each run is a process of its own with a log and outputs of its own, and only
# reads its folder, so they are all started first and read afterwards: each
# costs the driver's prelude, and one after another they would add up.
AG309_SUITE="$AG309/suite"
ag309_stub() {  # ag309_stub <suite> <name> [line]... -- checks/<name>, ending in its marker
  local f="$1/checks/$2" name=$2
  shift 2
  { printf 'section "=== stub %s ==="\n' "$name"
    printf 'req AG-309.1\nprintf "%%s\\n" %q >> "$AG309_LOG"\n' "$name"
    printf 'pass static "%%s" %q\n' "the stub $name ran"
    [ "$#" = 0 ] || printf '%s\n' "$@"
    printf 'sourced_to_end\n'
  } > "$f"
}
ag309_suite() {  # ag309_suite <folder> -- the driver over four stubs and a stub end-of-run file
  suite_copy "$1"
  local f
  for f in unsplit.sh GH-2.sh GH-10.sh AG-1.sh; do ag309_stub "$1" "$f"; done
  # With --matrix the real end-of-run file prints the matrix on fd 3.
  ag309_stub "$1" end-of-run.sh 'if [ -n "$MATRIX" ]; then exec >&3; echo "the stub matrix"; fi'
}
declare -A AG309_PID=()
# The override is taken out of each run's environment, so that a run of this
# suite under one judges the fixture's own hooks, unless the check names one.
ag309_start() {  # ag309_start <run> <override or ''> <suite> <argument>...
  local run=$1 override=$2 s=$3
  shift 3
  : > "$AG309/$run.log"
  env -u CHECK_HOOKS_DIR ${override:+"CHECK_HOOKS_DIR=$override"} AG309_LOG="$AG309/$run.log" \
    bash "$s/check-hooks.sh" "$@" > "$AG309/$run.out" 2> "$AG309/$run.err" < /dev/null &
  AG309_PID[$run]=$!
}
AG309_OUT= AG309_ERR= AG309_ST= AG309_RAN=
ag309_take() {  # ag309_take <run> -- wait for it; AG309_OUT, _ERR, _ST, and what ran
  wait "${AG309_PID[$1]}"
  AG309_ST=$?
  AG309_OUT=$(< "$AG309/$1.out")
  AG309_ERR=$(< "$AG309/$1.err")
  AG309_RAN=$(tr '\n' ' ' < "$AG309/$1.log"); AG309_RAN=${AG309_RAN% }
}
ag309_first() { printf '%s' "${AG309_OUT%%$'\n'*}"; }  # ag309_first -- the first line printed
ag309_last() { printf '%s' "${AG309_OUT##*$'\n'}"; }   # ag309_last -- the last line printed
# The lines a run's output holds that open as a requirement heading does.
ag309_headings() { grep -E '^[A-Z]+-[0-9]' <<< "$AG309_OUT"; }

AG309_OPEN='PARTIAL RUN, not a run of the whole suite. The check files it runs, in order:'

ag309_suite "$AG309_SUITE"
ag309_suite "$AG309/override"
ag309_suite "$AG309/red"
ag309_stub "$AG309/red" GH-2.sh 'fail static "a row that fails"'
# One folder for the three guards of source_checks, each named by its own FAIL.
ag309_suite "$AG309/broken"
ag309_stub "$AG309/broken" GH-2.sh 'return 0'
printf 'printf "%%s\\n" GH-10.sh >> "$AG309_LOG"\n' > "$AG309/broken/checks/GH-10.sh"
printf 'sourced_to_end\n' > "$AG309/broken/checks/notes.sh"
ag309_suite "$AG309/end-returns"
ag309_stub "$AG309/end-returns" end-of-run.sh 'return 0'
ag309_suite "$AG309/exit-0"
ag309_stub "$AG309/exit-0" GH-2.sh 'exit 0'
ag309_suite "$AG309/exit-3"
ag309_stub "$AG309/exit-3" GH-2.sh 'exit 3'
ag309_suite "$AG309/moved"
ag309_stub "$AG309/moved" GH-2.sh 'SUITE_PARTIAL='
ag309_stub "$AG309/moved" GH-10.sh 'SUITE_PARTIAL=x'
ag309_suite "$AG309/declared-kind"
ag309_stub "$AG309/declared-kind" GH-2.sh 'declare SUITE_PARTIAL='
ag309_stub "$AG309/declared-kind" GH-10.sh 'declare SUITE_PARTIAL=x'
ag309_suite "$AG309/moved-copy"
ag309_stub "$AG309/moved-copy" GH-2.sh 'SUITE_PARTIAL_AT_HEAD='
ag309_stub "$AG309/moved-copy" GH-10.sh 'SUITE_PARTIAL_AT_HEAD=x'
ag309_suite "$AG309/declared-copy"
ag309_stub "$AG309/declared-copy" GH-2.sh 'declare SUITE_PARTIAL_AT_HEAD='
ag309_stub "$AG309/declared-copy" GH-10.sh 'declare SUITE_PARTIAL_AT_HEAD=x'
# In these four the end-of-run file says what it was left to read.
for ag309_folder in moved declared-kind moved-copy declared-copy; do
  ag309_stub "$AG309/$ag309_folder" end-of-run.sh 'printf "the stub reads [%s]\n" "$SUITE_PARTIAL"'
done
ag309_suite "$AG309/silent"
printf 'chosen_checks() { return 1; }\n' >> "$AG309/silent/checks/library.sh"

# THE COPY WITH VIOLATIONS PLANTED, a whole copy of the suite with a repository
# of its own, which the GH-144.4 readers need. Three edits to what the narrowed
# checks and `pins_bad` read, and lines at the foot of a chosen file, one for
# each check of the end-of-run file that reads the run's own state. The result
# prefix and the verdict's `eval` are split here, so that this file is not what
# the two checks that read every check file find.
AG309_PLANTED="$AG309/planted"
rm -rf -- "$AG309_PLANTED"
cp -R -- "$SUITE_DIR" "$AG309_PLANTED" && git init -q "$AG309_PLANTED" || {
  echo "the AG-309 copy to plant violations in was not made at $AG309_PLANTED; the checks against it prove nothing" >&2
  exit 1
}
ag309_plant() {  # ag309_plant <sed script> <file>... -- and it has to have changed one of them
  local script=$1 f changed=
  shift
  for f; do
    cp -- "$AG309_PLANTED/$f" "$AG309/unplanted" && sed -i -e "$script" "$AG309_PLANTED/$f" \
      && { cmp -s "$AG309/unplanted" "$AG309_PLANTED/$f" || changed=1; }
  done
  [ -n "$changed" ] || {
    echo "the AG-309 plant $script changed none of $*; the checks against it prove nothing" >&2
    exit 1
  }
}
{ printf '%s\n' \
    "REQ=; pass static 'planted, with no tag'" \
    'req AG-309.6' \
    "if false; then echo '  o""k   planted'; eval \"\$FOOT_VERDICT""_CODE\"; fi" \
    'planted-command-that-is-not-there' \
    'cp "$NOT_FOUND" "$NOT_FOUND.moved"; NOT_FOUND="$NOT_FOUND.moved"' \
    'cp "$SUITE_PINNED" "$SUITE_PINNED.moved"; SUITE_PINNED="$SUITE_PINNED.moved"' \
    'arms() { :; }' \
    "section '=== planted: a heading with no row under it ==='"
} > "$AG309/planted-lines"
ag309_plant 's/^- from: #205$/- from: #205, edited by hand/' requirements/GH-205.1.md
ag309_plant '$a- generated: checks/GH-61.sh' requirements/GH-61.md
ag309_plant 's/^GH-156:transformation$/GH-156:transformation GH-205.1:none/' check-hooks.sh checks/unsplit.sh
ag309_plant "/^sourced_to_end\$/e cat '$AG309/planted-lines'" checks/GH-205.sh

# THE REAL SUITE, TWICE, started first since these are the longest, for what
# only the real end-of-run file says: a partial run with --matrix over a file
# that declares no entry and defines nothing the end-of-run file reads, and one
# without it over the copy with violations planted, whose chosen file declares
# entries, for the narrowed checks to have something to ask. Neither holds a
# file that would run this again.
ag309_start real '' "$SUITE_DIR" --only AG-261.sh --matrix
ag309_start planted '' "$AG309_PLANTED" --only GH-205.sh
ag309_start order '' "$AG309_SUITE" --only AG-1.sh GH-2.sh
ag309_start all '' "$AG309_SUITE" --only unsplit.sh GH-2.sh GH-10.sh AG-1.sh
ag309_start whole '' "$AG309_SUITE"
ag309_start matrix-after '' "$AG309_SUITE" --only GH-10.sh --matrix
ag309_start matrix-before '' "$AG309_SUITE" --matrix --only GH-10.sh
ag309_start override "$AG309/override" "$AG309_SUITE" --only GH-2.sh
ag309_start red '' "$AG309/red" --only GH-2.sh
ag309_start broken '' "$AG309/broken" --only GH-2.sh GH-10.sh
ag309_start end-returns '' "$AG309/end-returns" --only GH-2.sh
ag309_start exit-0 '' "$AG309/exit-0" --only GH-2.sh
ag309_start exit-0-matrix '' "$AG309/exit-0" --only GH-2.sh --matrix
ag309_start exit-0-whole '' "$AG309/exit-0"
ag309_start exit-3 '' "$AG309/exit-3" --only GH-2.sh
ag309_start cleared '' "$AG309/moved" --only GH-2.sh
ag309_start set '' "$AG309/moved"
ag309_start cleared-local '' "$AG309/declared-kind" --only GH-2.sh
ag309_start set-local '' "$AG309/declared-kind"
ag309_start cleared-copy '' "$AG309/moved-copy" --only GH-2.sh
ag309_start set-copy '' "$AG309/moved-copy"
ag309_start cleared-copy-local '' "$AG309/declared-copy" --only GH-2.sh
ag309_start set-copy-local '' "$AG309/declared-copy"

ag309_take order
req AG-309.1
tok 'the chosen files run in the order of the list, and the end-of-run file after them' \
  'GH-2.sh AG-1.sh end-of-run.sh' "$AG309_RAN"
req AG-309.3
tok 'the first line says the run is partial and names what it runs' \
  "$AG309_OPEN GH-2.sh AG-1.sh end-of-run.sh" "$(ag309_first)"
tok 'the last line says it passed as a partial run, and names what it ran, with status 0' \
  'status 0: PARTIAL RUN PASSED: GH-2.sh AG-1.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"
lacks 'and it does not say that all checks passed' "$AG309_OUT" 'ALL CHECKS'
tok 'and no line of it opens as a requirement heading does' '' "$(ag309_headings)"

ag309_take all
tok 'naming every file is still a partial run' \
  'status 0: PARTIAL RUN PASSED: unsplit.sh GH-2.sh GH-10.sh AG-1.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"
lacks 'and does not say that all checks passed' "$AG309_OUT" 'ALL CHECKS'

ag309_take whole
req AG-309.1
tok 'without the option every file runs, and the run says all checks passed' \
  'status 0: unsplit.sh GH-2.sh GH-10.sh AG-1.sh end-of-run.sh: ALL CHECKS PASSED' \
  "status $AG309_ST: $AG309_RAN: $(ag309_last)"
lacks 'and says nothing of a partial run' "$AG309_OUT$AG309_ERR" 'PARTIAL'

AG309_MATRIX="$AG309_OPEN GH-10.sh end-of-run.sh
the stub matrix

PARTIAL RUN PASSED: GH-10.sh end-of-run.sh"
ag309_take matrix-after
req AG-309.1 AG-309.3
tok 'with --matrix after it, the matrix stands between the two lines, on one stdout' \
  "status 0: $AG309_MATRIX" "status $AG309_ST: $AG309_OUT"
ag309_take matrix-before
tok 'and with --matrix before it, the same' "status 0: $AG309_MATRIX" "status $AG309_ST: $AG309_OUT"

ag309_take override
req AG-309.1
tok 'and under CHECK_HOOKS_DIR the chosen file runs and the run is partial' \
  'status 0: GH-2.sh end-of-run.sh: PARTIAL RUN PASSED: GH-2.sh end-of-run.sh' \
  "status $AG309_ST: $AG309_RAN: $(ag309_last)"

# --- the usage errors, asked of the driver ------------------------------------
# Each prints nothing on stdout, so no verdict and no matrix, runs no check file
# and names the problem. $AG309_USAGE_WANT is what every one of them says after
# its problem.
AG309_USAGE_WANT='usage: bash .claude/hooks/check-hooks.sh [--matrix] [--only <file>...]'
ag309_refused() {  # ag309_refused <problem> <argument>...
  local problem=$1
  shift
  ag309_start usage '' "$AG309_SUITE" "$@"
  ag309_take usage
  tok "a usage error: $*" \
    "status 64|ran |out |err check-hooks.sh: $problem; nothing was judged
$AG309_USAGE_WANT" "status $AG309_ST|ran $AG309_RAN|out $AG309_OUT|err $AG309_ERR"
}
req AG-309.2
ag309_refused '--only names no file' --only
ag309_refused '--only names no file' --matrix --only
ag309_refused '--only names no file' --only --matrix
ag309_refused 'GH-3.sh is not a check file of this suite' --only GH-2.sh GH-3.sh
ag309_refused 'GH-3.sh is not a check file of this suite' --matrix --only GH-3.sh
ag309_refused 'GH-2.sh is named twice' --only GH-2.sh GH-2.sh
ag309_refused 'library.sh cannot be chosen: it is the helper library, which every run loads' --only library.sh
ag309_refused 'end-of-run.sh cannot be chosen: every run sources it, after the last chosen file' --only end-of-run.sh
ag309_refused '--only is given twice' --only GH-2.sh --only AG-1.sh
ag309_refused '--bogus is not an option' --only GH-2.sh --bogus
ag309_refused 'GH-10.sh does not follow --only or one of its names' --only GH-2.sh --matrix GH-10.sh
ag309_refused 'GH-2.sh does not follow --only or one of its names' GH-2.sh --only AG-1.sh
# The option misspelt, in either place: none of them runs the whole suite.
ag309_refused '--only GH-2.sh is not an option' '--only GH-2.sh'
ag309_refused '--only GH-2.sh is not an option' --matrix '--only GH-2.sh'
ag309_refused '--only=GH-2.sh is not an option' --matrix --only=GH-2.sh
ag309_refused '--onlyGH-2.sh is not an option' --onlyGH-2.sh
# And a choosing that fails without saying why still refuses, rather than
# leaving the list to run.
ag309_start usage '' "$AG309/silent" --only GH-2.sh
ag309_take usage
tok 'a choosing of names that fails silently is a usage error too' \
  "status 64|ran |out |err check-hooks.sh: the names could not be held to the list; nothing was judged
$AG309_USAGE_WANT" "status $AG309_ST|ran $AG309_RAN|out $AG309_OUT|err $AG309_ERR"

# --- the variable that says what kind of run it is ----------------------------
req AG-309.3
# Each file is one assignment or one `declare`, which is local to
# `source_checks` and gone before the driver's last lines, of the variable or of
# the copy of it.
AG309_CHANGED='which says what kind of run this is'
for ag309_run in cleared cleared-local cleared-copy cleared-copy-local; do
  ag309_take "$ag309_run"
  case $ag309_run in *copy*) ag309_name=SUITE_PARTIAL_AT_HEAD ;; *) ag309_name=SUITE_PARTIAL ;; esac
  tok "a chosen file that clears it fails the run, whose last line still says partial: $ag309_run" \
    'status 1: PARTIAL RUN FAILED: GH-2.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"
  holds "and the run names that file and what it changed: $ag309_run" \
    "$AG309_OUT" "FAIL GH-2.sh changed $ag309_name, $AG309_CHANGED"
  holds "and the end-of-run file still reads a partial run: $ag309_run" \
    "$AG309_OUT" 'the stub reads [GH-2.sh end-of-run.sh]'
done
for ag309_run in set set-local set-copy set-copy-local; do
  ag309_take "$ag309_run"
  case $ag309_run in *copy*) ag309_name=SUITE_PARTIAL_AT_HEAD ;; *) ag309_name=SUITE_PARTIAL ;; esac
  tok "a file that sets it in a whole run fails that run: $ag309_run" \
    'status 1: SOME CHECKS FAILED' "status $AG309_ST: $(ag309_last)"
  holds "and the run names that file and what it changed: $ag309_run" \
    "$AG309_OUT" "FAIL GH-10.sh changed $ag309_name, $AG309_CHANGED"
  holds "and the end-of-run file still reads a whole run: $ag309_run" "$AG309_OUT" 'the stub reads []'
  lacks "and no file sourced after it is named: $ag309_run" "$AG309_OUT" "FAIL AG-1.sh changed"
done

# --- the guards against a file that stops early -------------------------------
req AG-309.4
ag309_take red
tok 'a failing row of a chosen file fails the partial run' \
  'status 1: PARTIAL RUN FAILED: GH-2.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"
lacks 'which does not say that some checks failed' "$AG309_OUT" 'SOME CHECKS'

ag309_take broken
tok 'a chosen file that returns early or lacks its end marker, and a file on no list, fail the partial run' \
  'status 1: PARTIAL RUN FAILED: GH-2.sh GH-10.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"
holds 'the one that returns early is named' "$AG309_OUT" 'FAIL GH-2.sh did not run to its last line'
holds 'and the one without its marker' "$AG309_OUT" 'FAIL GH-10.sh does not end with the line sourced_to_end'
holds 'and the file on no list' "$AG309_OUT" 'FAIL notes.sh is under'
lacks 'and a listed file that was not chosen is not named as one' "$AG309_OUT" 'AG-1.sh is under'

ag309_take end-returns
tok 'and so does an end-of-run file that returns early' \
  'status 1: PARTIAL RUN FAILED: GH-2.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"

# A file that exits ends the run before any verdict is taken, so the last line
# is the EXIT trap's.
AG309_EARLY='PARTIAL RUN FAILED: it ended before its verdict; chosen to run: GH-2.sh end-of-run.sh'
req AG-309.3 AG-309.4
ag309_take exit-0
tok 'a chosen file that exits 0 early fails the partial run, whose last line says both' \
  "status 1: $AG309_EARLY" "status $AG309_ST: $(ag309_last)"
ag309_take exit-0-matrix
tok 'and with --matrix that line is on stdout too' "status 1: $AG309_EARLY" "status $AG309_ST: $(ag309_last)"
ag309_take exit-3
tok 'one that exits with a failure keeps its status, and says the same' \
  "status 3: $AG309_EARLY" "status $AG309_ST: $(ag309_last)"
ag309_take exit-0-whole
lacks 'and a whole run that ends early says nothing of a partial run' "$AG309_OUT$AG309_ERR" 'PARTIAL'
# THE TRAP'S OWN STATUS, where the sourcing record is complete and the last line
# was not printed: no file can leave the run there, so it is asked of the code.
ag309_trap() {  # ag309_trap <partial> <said> -- what SUITE_EXIT_CODE prints and exits with on `exit 0`
  ( FIXTURES="$AG309/trap-scratch"; mkdir -p "$FIXTURES"
    SOURCED="$AG309/trap-record"; printf 'x' > "$SOURCED"; SOURCED_WANT=x
    SUITE_PARTIAL_AT_HEAD=$1 SUITE_SAID=$2 SUITE_OUT_FD=1
    trap "$SUITE_EXIT_CODE" EXIT
    exit 0 ) 2>&1
  printf ' status %s' "$?"
}
tok 'a partial run that leaves with status 0 before its last line leaves with 1' \
  'PARTIAL RUN FAILED: it ended before its verdict; chosen to run: a.sh
 status 1' "$(ag309_trap a.sh '')"
tok 'and one that has printed it, or a whole run, keeps its 0' ' status 0 status 0' \
  "$(ag309_trap a.sh 1; ag309_trap '' '')"

# --- the narrowed checks, asked of their pieces -------------------------------
req AG-309.6
mkdir -p "$AG309/generated/requirements"
{ printf 'GH-7\tchecks/GH-7.sh\t- text: a\n\0'
  printf 'GH-7.1\tchecks/GH-7.sh\t- text: never written\n\0'
} > "$AG309/generated/record"
printf '### GH-7\n- text: edited\n- generated: checks/GH-7.sh\n' > "$AG309/generated/requirements/GH-7.md"
printf '### GH-1\n- text: legacy\n- generated: checks/GH-7.sh\n' > "$AG309/generated/requirements/GH-1.md"
printf '### GH-8\n- text: declared by a file that was not chosen\n' > "$AG309/generated/requirements/GH-8.md"
AG309_NARROWED='GH-2: a legacy entry with no file, where an ID is never deleted
requirements/GH-1.md: a legacy entry carrying a generated field, which only a declared entry'"'"'s file carries
requirements/GH-7.1.md: declared in checks/GH-7.sh, and not written
requirements/GH-7.md: not, byte for byte, its declaration in checks/GH-7.sh'
tok 'generated_bad, told that the run is partial, does not ask for the declaration of a file nothing declared, and asks all else' \
  "$AG309_NARROWED" \
  "$(generated_bad "$AG309/generated/record" "$AG309/generated/requirements" 'GH-1 GH-2' '' 1)"
tok 'and in a whole run asks that too' \
  "$(printf '%s\n' "$AG309_NARROWED" \
       'requirements/GH-8.md: outside the legacy set, and no issue file the suite ran declares it' | LC_ALL=C sort)" \
  "$(generated_bad "$AG309/generated/record" "$AG309/generated/requirements" 'GH-1 GH-2' '' '')"

AG309_SAID='generate-requirements.sh: every generated entry is its declaration: AG-1.1 AG-13.2 GH-205.1 GH-205.2 GH-2050'
tok 'of what --check lists, the entries of the chosen files are kept, by the whole number of their file' \
  'exit 0: AG-1.1 GH-205.1 GH-205.2' \
  "$(chosen_listed "$AG309_SAID"$'\nexit 0' GH-205.sh AG-1.sh unsplit.sh)"
tok 'so an entry a chosen file declared and --check does not list is missing from it' \
  'exit 0: ' "$(chosen_listed "$AG309_SAID"$'\nexit 0' GH-7.sh)"
tok 'where no file declares an entry, none is listed' 'exit 0: ' \
  "$(chosen_listed $'generate-requirements.sh: no issue file declares an entry\nexit 0' GH-205.sh)"
tok 'a report with a line after its list is handed back whole, not read as ending with the list' \
  "$AG309_SAID"$'\nanother line\nexit 0' \
  "$(chosen_listed "$AG309_SAID"$'\nanother line\nexit 0' GH-205.sh)"
tok 'and what is not the report of a clean check is handed back whole' \
  "$AG309_SAID"$'\nexit 1|a refusal\nexit 1' \
  "$(chosen_listed "$AG309_SAID"$'\nexit 1' GH-205.sh; printf '|'; chosen_listed $'a refusal\nexit 1' GH-205.sh)"

# --- the two partial runs of the real suite, started above --------------------
ag309_take real
AG309_REAL=$AG309_OUT
req AG-309.3 AG-309.6
tok 'a partial run of the real suite over a file that declares nothing is green' \
  'status 0: PARTIAL RUN PASSED: AG-261.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"
tok 'and opens by saying it is partial' "$AG309_OPEN AG-261.sh end-of-run.sh" "$(ag309_first)"
req AG-309.6
tok 'it names every check it leaves out' \
'  left out of this partial run: GH-144.4, the run recorded dev-NN payloads judged in $ON_DEV
  left out of this partial run: GH-144.4, no dev-NN payload was judged against this repository'"'"'s refs
  left out of this partial run: GH-205.3, the generated entries in the families'"'"' scope are the ones pinned
  left out of this partial run: FR-46 and FR-33, every active requirement is covered
  left out of this partial run: FR-45 and FR-46, the shape of the requirements
  left out of this partial run: GH-205.1, a file outside the legacy set that no issue file declares, and that one declared an entry
  left out of this partial run: GH-148, the active count agrees with the canonical reader
  left out of this partial run: GH-148, the suite has not outgrown its measurement
  left out of this partial run: GH-204.1, GH-204.5, GH-204.7 and GH-279.3, the list of every verdict fixture row
  left out of this partial run: GH-279.3, the marks of the two blocks of verdict fixtures this run made
  left out of this partial run: AG-311.2, the files tagged with a mutation row'"'"'s requirements are the files that recorded them' \
  "$(grep -F 'left out of this partial run' <<< "$AG309_REAL" | awk '
       /GH-144\.4, the run/ { a[1] = $0 } /GH-144\.4, no dev/ { a[2] = $0 } /GH-205\.3,/ { a[3] = $0 }
       /FR-46 and FR-33/ { a[4] = $0 } /FR-45 and FR-46/ { a[5] = $0 } /GH-205\.1,/ { a[6] = $0 }
       /GH-148, the active/ { a[7] = $0 } /GH-148, the suite/ { a[8] = $0 } /GH-204\.1,/ { a[9] = $0 }
       /GH-279\.3, the marks/ { a[10] = $0 } /AG-311\.2,/ { a[11] = $0 }
       END { for (i = 1; i <= 11; i++) print a[i] }')"
tok 'and no more of them than those eleven' '11' "$(grep -cF 'left out of this partial run' <<< "$AG309_REAL")"
req AG-309.5
lacks 'its matrix calls no requirement uncovered' "$AG309_REAL" 'NOT COVERED'
tok 'and none covered, in a heading or in its counts' '' \
  "$(grep -E '^([A-Z]+-[0-9]|requirements matrix)' <<< "$AG309_REAL" | grep -w covered)"
AG309_ENTRIES=$(( $(grep -cE '^### (US|FR)-[0-9]' "$SUITE_DIR/requirements.md") \
                  + $(ls "$SUITE_DIR/requirements" | grep -c '\.md$') ))
tok 'and it holds one heading for every requirement, and no other line that opens as one' \
  "$AG309_ENTRIES" "$(ag309_headings | grep -c .)"

ag309_take planted
req AG-309.6
tok 'a partial run over a file that declares entries, with violations planted, fails' \
  'status 1: PARTIAL RUN FAILED: GH-205.sh end-of-run.sh' "status $AG309_ST: $(ag309_last)"
tok 'and names the same eleven checks it leaves out' \
  "$(grep -F 'left out of this partial run' <<< "$AG309_REAL" | LC_ALL=C sort)" \
  "$(grep -F 'left out of this partial run' <<< "$AG309_OUT" | LC_ALL=C sort)"
# EVERY ROW THAT IS RED IN IT, by the start of its label, and no other: one of
# GH-205.sh's own, and each check of the end-of-run file that reads the run's
# state, narrowed or unchanged. A check that stopped asking in a partial run is
# missing from this list, and a row red on the unplanted hooks is one too many.
tok 'and every check of the end-of-run file that reads the run is red for what was planted' \
'and each is in the split set with the checksum
every entry a chosen file declares is, byte for
generate-requirements.sh would write nothing, a
REQUIREMENT_SHAPE and INV_SCOPE hold legacy ent
the declared and pinned records are the files t
the only lines that print a check result are th
a check carries no tag: planted, with no tag
and no check file evaluates a verdict'"'"'s code ou
every heading section wrote down has at least o
a function or tokeniser variable this run start
a command this suite called was not found, so e
the not-found record was moved during the run a' \
  "$(sed -n 's/^  F''AIL \(.\{1,47\}\).*/\1/p' <<< "$AG309_OUT" | sed 's/ *$//')"
# AND THE TWO THAT READ AN EDITED INPUT NAME WHAT WAS EDITED, AND NOTHING ELSE:
# the row is red here either way, so a narrowed check that also asked about what
# no chosen file declared would show only in what else it named.
ag309_got() {  # ag309_got <start of a row's label> -- what that FAIL row of the output says it got
  awk -v row="  F""AIL $1" '
    index($0, row) == 1 { want = 1; next }
    want && sub(/^ +got +[|]/, "") { got = 1; want = 0 }
    got { last = sub(/[|]$/, ""); sub(/^ +/, ""); print; if (last) exit }' <<< "$AG309_OUT"
}
tok 'the narrowed GH-205.1 check names the hand edit and the entry marked generated, and nothing else' \
  "requirements/GH-205.1.md: not, byte for byte, its declaration in checks/GH-205.sh
requirements/GH-61.md: a legacy entry carrying a generated field, which only a declared entry's file carries" \
  "$(ag309_got 'every entry a chosen file declares')"
tok 'and pins_bad, whose literal a partial run has, names the entry added to it and nothing else' \
  "GH-205.1: in INV_SCOPE, which holds the legacy entries; a generated entry's variants are pinned in the issue file that declares it" \
  "$(ag309_got 'REQUIREMENT_SHAPE and INV_SCOPE hold legacy')"

# --- what the end-of-run file reads, and where it is told the kind of run -------
# A name only a check file assigns is empty in a partial run that did not choose
# that file, and a check that reads it may pass having asked nothing, as half of
# `pins_bad` did with INV_SCOPE. So of the names the end-of-run file reads, those
# that no run is sure to assign are these, each read only by a check a partial
# run leaves out. What a run is sure to assign is what the driver and the
# end-of-run file do, and what a `needs` at the start of a line of theirs
# builds. The library is not read for it: it defines functions and nothing else
# (GH-204.2), so what it assigns is assigned only when a function is called,
# and a builder's only when a file asks (AG-310). Read with the others, it hid
# $MUT_LIST read with no `needs`, and a check over an empty list was green
# (review of AG-310, round 4). A name assigned only inside a string of one of
# those two files reads as assigned here. A name of two characters is read, as
# HK of the builders is one; `NF`, which only an awk program's text reads, is
# not asked.
ag309_code() { sed 's/^[[:space:]]*#.*$//' "$@"; }  # ag309_code <file>... -- without the comment lines
ag309_unassigned() {  # ag309_unassigned <reader> <file>... -- the names <reader> reads that no <file> assigns
  local reader=$1
  shift
  LC_ALL=C comm -23 \
    <(ag309_code "$reader" | grep -oE '\$\{?[#!]?[A-Z][A-Z0-9_]+' | grep -oE '[A-Z][A-Z0-9_]+' | grep -vx NF | LC_ALL=C sort -u) \
    <(ag309_code "$@" \
        | grep -oE "(^|[;&|({[:space:]])[A-Z][A-Z0-9_]+\+?=|(^|[[:space:]])(read|for|mapfile|declare|local)( +-[a-zA-Z]+( +'')?)*( +[A-Z][A-Z0-9_]+)+|^needs( +[A-Z][A-Z0-9_]+)+" \
        | grep -oE '[A-Z][A-Z0-9_]+' | LC_ALL=C sort -u) \
    | tr '\n' ' ' | sed 's/ $//'
}
ag309_every_run() {  # ag309_every_run <end-of-run file> -- what it reads that no run is sure to assign
  ag309_unassigned "$1" "${SUITE_FILES[0]}" "$1"
}
tok 'the names the end-of-run file reads that no run is sure to assign are those of the left-out checks' \
  'INV_SCOPE_DERIVED REQ_ACTIVE_HERE' \
  "$(ag309_every_run "$SUITE_DIR/checks/end-of-run.sh")"
# AND A BUILT INPUT IS NOT ONE A RUN IS SURE TO ASSIGN, asked of the end-of-run
# file with a line planted that reads every input a builder gives.
AG309_BUILT=$(sed -n '/^input_build() {/,/^}/s/^    \([A-Z_|][A-Z0-9_|]*\)).*/\1/p' "$SUITE_DIR/checks/library.sh" | tr '|\n' '  ')
present 'the inputs the builders give hold the list GH-193.sh was green over, empty' MUT_LIST "$AG309_BUILT"
present 'and the one of two letters' HK "$AG309_BUILT"
{ cat "$SUITE_DIR/checks/end-of-run.sh"; printf 'echo "$%s"\n' $AG309_BUILT; } > "$AG309/end-of-run-reads-built.sh"
tok 'each of them, read there with no needs, is named beside those' \
  "$(printf '%s\n' INV_SCOPE_DERIVED REQ_ACTIVE_HERE $AG309_BUILT | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')" \
  "$(ag309_every_run "$AG309/end-of-run-reads-built.sh")"
# Written as a heredoc, so that AG-310's derivation does not read it as this
# file's.
cat > "$AG309/reads-needs.sh" <<'NEEDS'
needs MUT_ROWS MUT_LIST
echo "$MUT_ROWS $MUT_LIST $WT_STALE"
echo 'needs WT_STALE'
NEEDS
tok 'and one named by a needs at the start of a line is assigned, which the word in a string does not do' \
  'WT_STALE' "$(ag309_every_run "$AG309/reads-needs.sh")"
# AND THE LINES THAT ASK WHAT KIND OF RUN THIS IS, as literals. The planted run
# above holds the checks that read the run; a check over fixtures is green there
# either way, so a new skip of one is caught here, and has to be written down
# with the `left_out` that names it.
tok 'the lines of the end-of-run file that ask what kind of run it is, or which files it chose, are these' \
'if [ -z "$SUITE_PARTIAL" ]; then
if [ -z "$SUITE_PARTIAL" ]; then
'"'"''"'"' "$(generated_bad "$SUITE_DECLARED" "$HOOKS/requirements" "$REQUIREMENTS_LEGACY" "$REQUIREMENTS_GH_CLOSED" "$SUITE_PARTIAL")"
if [ -z "$SUITE_PARTIAL" ]; then
"exit 0: $R205_DECLARED_IDS" "$(chosen_listed "$R205_CHECKED" $SUITE_CHOSEN)"
if [ -z "$SUITE_PARTIAL" ]; then
if [ -z "$SUITE_PARTIAL" ]; then
"$SUITE_TEXT" "$REPO_ROOT" "$HOOKS/runbook.md" "$PROVENANCE_COUNTS" "$REQUIREMENT_SHAPE_HELD" "$SUITE_PARTIAL")
if [ -n "$SUITE_PARTIAL" ]; then
if [ -z "$SUITE_PARTIAL" ]; then
if [ -z "$SUITE_PARTIAL" ]; then
"$REPO_ROOT" "$HOOKS/runbook.md" "$PROVENANCE_COUNTS" "$REQUIREMENT_SHAPE_HELD" "$SUITE_PARTIAL" >&3' \
  "$(ag309_code "$SUITE_DIR/checks/end-of-run.sh" | grep -E 'SUITE_(PARTIAL|CHOSEN|UNCHOSEN|ONLY)' | sed 's/^[[:space:]]*//')"
sourced_to_end
