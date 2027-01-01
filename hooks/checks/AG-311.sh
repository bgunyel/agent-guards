#!/bin/bash
# THE ISSUE FILE OF AG-311: `mutate-hooks.sh` runs each row against the check
# files that hold the requirements the row names, and only after the same files
# passed on an unmutated copy.
#
# Why: a row paid a whole suite run, and almost every row needs one check file.
# Run alone, a file may be red on healthy hooks -- GH-181.sh was -- and then a
# requirement it names is red whatever the mutation did, so the row would read
# `caught` having established nothing. Healthy first is what refuses that.
#
# WHAT IS DRIVEN. The harness itself, as a process, against fixtures: a copy of
# it whose registry is fixture rows, beside check files that hold nothing but
# their tags and a stub check-hooks.sh that prints the matrix each file would,
# so that a pass over them runs no check of the real suite. The stub writes down the
# arguments of every run, beside the copy and not in it, which is how "no suite runs for it" and "one healthy
# run for one set of files" are asked. And the reader of the tags, and the
# comparison of the tags with the record that the end-of-run file makes, each
# against fixtures of its own.
#
# WHAT IS NOT HERE. That the real tags agree with the real record is the
# end-of-run file's, which has the whole record; that every file passes alone
# is AG-310's.
#
# NO FIXTURE LINE BELOW OPENS WITH `req`. The harness reads the tags of a file
# off the lines that do, so a fixture written with a heredoc would be read as a
# tag of this file. The fixtures' files are written with printf.

section "=== issue AG-311: a mutation row runs its own check files, after they passed on a healthy copy ==="

requirement AG-311.1 <<'REQ'
- text: The check files of a mutation row are the files of `checks/` that hold
  a tag for any requirement the row names: a line that opens with `req`, or
  the tag column of the seed table `INV_SEEDS`. The library and the
  end-of-run file are never among them. `mutate-hooks.sh --tags` prints what
  it reads, and runs the row with `--only` those files.
- from: AG-311
- kind: defect-permitting
- status: active
- direction: static: it drives the harness's reader and a pass against fixtures
- note: The tags are read without a run, because `--list` runs no suite and the
  suite itself calls `--list`.
REQ
requirement AG-311.2 <<'REQ'
- text: A whole run of the suite is red when, for a requirement a mutation row
  names, the files the harness reads from the tags are not the files that
  recorded a result for it, in either direction, the end-of-run file left out
  of both. It asks in every whole run, whether or not a record was asked for,
  and a partial run leaves it out and says so. There is no list of exceptions.
- from: AG-311
- kind: defect-permitting
- status: active
- direction: static: it drives the comparison over fixtures, and the
  end-of-run file asks it of the run itself
REQ
requirement AG-311.3 <<'REQ'
- text: Before the first row that needs a set of files, the same set runs on
  the unmutated copy, once per distinct set in an invocation, and the whole of
  that partial run has to pass. When it does not, every row with that set is
  the error `healthy-red`, also when its requirement fails under the mutation,
  and the rows with other sets are judged. A row whose edit does not apply
  needs no healthy run.
- from: AG-311
- kind: defect-permitting
- status: active
- direction: static: it drives a pass against fixtures and reads which runs it made
REQ
requirement AG-311.4 <<'REQ'
- text: By default, a row naming a requirement that no check file is tagged
  with is the error `not-asked`, found before any run, and no suite runs for
  it. So is a
  row naming a requirement the matrix of its healthy run reads as `not asked in
  this partial run`, or does not hold, whatever the tags said.
- from: AG-311
- kind: defect-permitting
- status: active
- direction: static: it drives a pass against fixtures and reads which runs it made
- note: Known limit: a requirement the end-of-run file records, `GH-205.1`,
  `GH-205.2` and `GH-223.2`, reads as asked in every partial run. For those the
  tags and AG-311.2 are the guard.
REQ
requirement AG-311.5 <<'REQ'
- text: `healthy-red` and `not-asked` make the harness exit non-zero, neither
  is reported as `caught` or `survived`, and no row may declare them. A row
  whose run stops early is `did-not-complete`, and `caught` still needs a
  failing check for every requirement the row names.
- from: AG-311
- kind: defect-permitting
- status: active
- direction: static: it drives a pass against fixtures and reads its lines and status
REQ
requirement AG-311.6 <<'REQ'
- text: The log of a pass names the check files of each row it judges, and of
  each row it refuses for its requirements or its edit, or says that the row
  runs the whole suite. A row refused for how the registry spells it names
  none.
- from: AG-311
- kind: doc-claim
- status: active
- direction: static: it reads the log of a pass over fixtures
REQ
requirement AG-311.7 <<'REQ'
- text: `mutate-hooks.sh --whole-suite` runs the unmutated copy once against
  the whole suite and stops when that is not green, and then runs each row
  against the whole suite. The default runs each row against its own files.
- from: AG-311
- kind: defect-permitting
- status: active
- direction: static: it drives a pass against fixtures and reads which runs it made
REQ
requirement AG-311.8 <<'REQ'
- text: `mutate-hooks.sh --list` counts the row runs and the healthy runs of a
  whole-registry pass in one invocation, says that this is the case it counts,
  and gives a time that follows from a dated table of seconds per check file
  inside the harness, with start-up and the end-of-run file counted once per
  run. A check file with no time in the table gets a cautious default and is
  named; an entry for a file that is not there is named on stderr and `--list`
  exits non-zero. It runs no suite.
- from: AG-311
- kind: doc-claim
- status: active
- direction: static: it drives `--list` against fixtures and holds each figure
  to a literal
- note: A new check file does not have to be added to the table, since a line
  every branch appends to makes pull requests conflict.
REQ
shape_pin 'AG-311.1:static AG-311.2:static AG-311.3:static AG-311.4:static AG-311.5:static AG-311.6:static AG-311.7:static AG-311.8:static'

needs MUT
AG311="$FIXTURES/ag311"
mkdir -p "$AG311"

# --- the reader of the tags --------------------------------------------------
# A checks/ directory holding one of each shape of line: a tag, an indented
# one, one with a comment and one before a `;`, a tag held in a variable, a
# mention in a comment and one inside a string, the seed table with its tag
# column, and files the harness must not read.
req AG-311.1
AG311_READ="$AG311/read"
harness_fixture "$AG311_READ" ''
mkdir -p "$AG311_READ/checks"
: > "$AG311_READ/check-hooks.sh"
printf '%s\n' 'req GH-1 GH-2.1' '  req GH-3 # GH-4' 'req AG-5; true' 'req GH-1' > "$AG311_READ/checks/GH-7.sh"
printf '%s\n' '# req GH-8' 'echo "req GH-9"' 'req $TAGS' 'req ${a:-GH-10}' 'requirement GH-11' \
  'INV_SEEDS=$(cat <<'"'"'SEEDS'"'" 'push|hook.sh|BLOCK|FR-3 GH-12|key|git push x' 'SEEDS' ')' \
  'OTHER=$(cat <<'"'"'SEEDS'"'" 'push|hook.sh|BLOCK|GH-13|key|cmd' 'SEEDS' ')' \
  > "$AG311_READ/checks/unsplit.sh"
printf 'req AG-14\n' > "$AG311_READ/checks/AG-14.sh"
for f in end-of-run.sh library.sh notes.sh GH-15a.sh GH-16.sh.orig; do
  printf 'req GH-99\n' > "$AG311_READ/checks/$f"
done
tok 'the tags read from the check files, each with its file, and from no other file' \
'AG-14 AG-14.sh
AG-5 GH-7.sh
FR-3 unsplit.sh
GH-1 GH-7.sh
GH-12 unsplit.sh
GH-2.1 GH-7.sh
GH-3 GH-7.sh' "$(bash "$AG311_READ/mutate-hooks.sh" --tags 2>&1)"
tok 'and the real reader reads some' 'yes' \
    "$([ "$(bash "$MUT" --tags | grep -c .)" -gt 100 ] && echo yes)"

# --- the tags against the record ---------------------------------------------
# The comparison the end-of-run file makes, over a record of its own: a tag
# with no result, a result with no tag, a requirement no row names, and a
# result and a tag of the end-of-run file, which are left out on both sides.
req AG-311.2
AG311_CMP="$AG311/compare"
mkdir -p "$AG311_CMP"
printf '%s\n' 'GH-1 GH-1.sh' 'GH-2 GH-1.sh' 'GH-2 unsplit.sh' 'GH-2 end-of-run.sh' 'GH-4 GH-9.sh' > "$AG311_CMP/tags"
printf '%s\t%s\t%s\n' unsplit.sh 1 2 GH-1.sh 2 4 GH-3.sh 4 5 end-of-run.sh 5 6 > "$AG311_CMP/slices"
printf '%s\tstatic\tok\t%s\n' 'GH-1' 'before any file' 'GH-2' 'row two' 'GH-1' 'row three' \
  'GH-2' 'row four' 'GH-3 GH-5' 'row five' 'GH-1 GH-3' 'row six' > "$AG311_CMP/ledger"
tok 'where the tags and the record agree, nothing is said' '' \
    "$(tags_against_record "$AG311_CMP/tags" 'GH-1 GH-2' "$AG311_CMP/slices" "$AG311_CMP/ledger")"
tok 'a tag with no result, and a result with no tag, are each named, for the named requirements alone' \
'GH-3: GH-3.sh recorded a result for it and holds no tag for it
GH-4: tagged in GH-9.sh, which recorded no result for it' \
    "$(tags_against_record "$AG311_CMP/tags" 'GH-1 GH-2 GH-3 GH-4' "$AG311_CMP/slices" "$AG311_CMP/ledger")"
tok 'and a requirement neither side holds is named too' \
    'GH-6: no check file is tagged with it and none recorded a result for it' \
    "$(tags_against_record "$AG311_CMP/tags" 'GH-6' "$AG311_CMP/slices" "$AG311_CMP/ledger")"
# The slices are written by `source_checks` whether or not a record was asked
# for. A copy of the driver over two stub files, run without one: the second
# reads what was noted of the first. The rows of this run would not do, since a
# run of this file alone has sourced no file before it.
suite_copy "$AG311/driver"
printf '%s\n' 'section "=== stub one ==="' 'req AG-311.2' 'pass static "a row"' \
  'pass static "another"' 'sourced_to_end' > "$AG311/driver/checks/GH-1.sh"
printf '%s\n' 'section "=== stub two ==="' 'printf "%s\n" "$(< "$SUITE_SLICES")" > "$AG311_SEEN"' \
  'req AG-311.2' 'pass static "a row"' 'sourced_to_end' > "$AG311/driver/checks/GH-2.sh"
for f in unsplit.sh end-of-run.sh; do printf '%s\n' 'sourced_to_end' > "$AG311/driver/checks/$f"; done
env -u CHECK_HOOKS_DIR -u CHECK_HOOKS_RECORD AG311_SEEN="$AG311/seen" \
  bash "$AG311/driver/check-hooks.sh" --only GH-1.sh GH-2.sh > "$AG311/driver.out" 2>&1 < /dev/null
tok 'a run with no record notes which rows of the ledger each file recorded' \
    "$(printf 'GH-1.sh\t0\t2')" "$(cat "$AG311/seen" 2>&1)"

# --- a pass, against a stub suite ---------------------------------------------
# One requirement a file. The stub says of each chosen file what its matrix
# would: GH-1 fails once hook.sh says beta; GH-2 fails whenever it runs alone,
# mutated or not, as GH-181.sh did; GH-3 reads as not asked; GH-4 is tagged
# nowhere; GH-5 prints no matrix once mutated; GH-6 never fails; GH-7 fails
# under the mutation, beside a GH-8 that fails whenever it runs alone, and the
# file of GH-9 prints no heading for it, only one for GH-90. Without
# `--only` it is the whole suite, where GH-2 fails only under the mutation.
AG311_STUB=$(cat <<'STUB'
#!/bin/bash
here=${0%/*}
printf '%s\n' "$*" >> "$here.runs"
# A mark left in the copy, so that a run on a copy an earlier run was made on
# says so.
[ ! -e "$CHECK_HOOKS_DIR/stub-ran" ] || echo 'on a copy a run was already made on' >> "$here.runs"
: > "$CHECK_HOOKS_DIR/stub-ran"
mutated=
grep -q beta "$CHECK_HOOKS_DIR/hook.sh" && mutated=1
status=0
alone=
if [ "${2-}" = --only ]; then alone=1; shift 2; files=$*; else files='GH-1.sh GH-2.sh GH-6.sh'; fi
result() {  # result <ID> <failing when set>
  if [ -n "$2" ]; then printf '%s  active  asked in part\n    FAIL a check\n' "$1"; status=1
  else printf '%s  active  asked in part\n    ok   a check\n' "$1"; fi
}
for f in $files; do
  case $f in
    GH-1.sh) result GH-1 "$mutated" ;;
    GH-2.sh) result GH-2 "$alone$mutated" ;;
    GH-3.sh) printf 'GH-3  active  not asked in this partial run (0 refusing, 0 permitting, 0 static)\n' ;;
    GH-5.sh) if [ -n "$mutated" ]; then echo 'a fixture guard stopped the run' >&2; exit 7; fi
             result GH-5 '' ;;
    GH-6.sh) result GH-6 '' ;;
    GH-7.sh) result GH-7 "$mutated"; result GH-8 "$alone" ;;
    GH-9.sh) result GH-90 '' ;;
  esac
done
exit $status
STUB
)
ag311_fixture() {  # ag311_fixture <dir> <rows> -- a copy of the harness, its files, the stub and no run yet
  harness_fixture "$1" "$2" || return 1
  mkdir -p "$1/checks"
  local n
  for n in 1 2 3 5 6 7 9; do printf 'req GH-%s\n' "$n" > "$1/checks/GH-$n.sh"; done
  printf '%s\n' "$AG311_STUB" > "$1/check-hooks.sh"
  printf 'alpha\n' > "$1/hook.sh"
  printf '# A fixture\n\n## Boundary issues\n\n### GH-1\n- status: active\n' > "$1/requirements.md"
  : > "$1.runs"
}
AG311_SELFTESTS='selftest-survives%hook.sh%s/alpha/gamma/%GH-1%survived
selftest-applies-nothing%hook.sh%s/nothing-matches-this/x/%GH-1%did-not-apply'
AG311_ROWS="first%hook.sh%s/alpha/beta/%GH-1%caught
second%hook.sh%s/alpha/beta2/%GH-1%caught
red-when-healthy%hook.sh%s/alpha/beta/%GH-2%caught
red-when-healthy-too%hook.sh%s/alpha/beta/%GH-2%caught
not-asked-in-the-matrix%hook.sh%s/alpha/beta/%GH-3%caught
tagged-nowhere%hook.sh%s/alpha/beta/%GH-1 GH-4%caught
stops-early%hook.sh%s/alpha/beta/%GH-5%caught
names-two%hook.sh%s/alpha/beta/%GH-6 GH-1%caught
names-two-reversed%hook.sh%s/alpha/beta/%GH-1 GH-6%caught
second-not-asked%hook.sh%s/alpha/beta/%GH-1 GH-3%caught
edit-sed-refuses%hook.sh%s/unterminated%GH-1%caught
red-beside-the-named%hook.sh%s/alpha/beta/%GH-7%caught
no-heading%hook.sh%s/alpha/beta/%GH-9%caught
blank-requirements%hook.sh%s/alpha/beta/%   %caught
edit-does-nothing%hook.sh%s/nothing-matches-this/x/%GH-6%caught
$AG311_SELFTESTS"
ag311_fixture "$AG311/pass" "$AG311_ROWS"
tok 'the copy of the harness registers the fixture rows and nothing else' \
    "$AG311_ROWS" "$(harness_rows "$AG311/pass/mutate-hooks.sh")"
AG311_OUT=$(bash "$AG311/pass/mutate-hooks.sh" 2>&1)
AG311_ST=$?
# Each row's line and the line naming its files, as one line a row.
ag311_rows() {  # ag311_rows <output> -- "<ok|FAIL> <id> <got> <files line>" a row, in the order printed
  awk '($1 == "ok" || $1 == "FAIL") && ($3 == "caught" || $3 == "survived" || $3 == "did-not-apply" || $3 ~ /^want=/) {
         got = $3; if ($3 ~ /^want=/) { got = $4; sub(/^got=/, "", got) }
         row = $1 " " $2 " " got; next }
       row != "" && /^       files: / { sub(/^ +/, ""); print row " " $0; row = "" }' <<< "$1"
}
req AG-311.3 AG-311.5
tok 'each row of the pass, and the files it names, the rows refused before any run first' \
'FAIL tagged-nowhere not-asked files: GH-1.sh, nothing run
FAIL blank-requirements not-asked files: none, nothing run
ok first caught files: GH-1.sh
ok second caught files: GH-1.sh
FAIL red-when-healthy healthy-red files: GH-2.sh
FAIL red-when-healthy-too healthy-red files: GH-2.sh
FAIL not-asked-in-the-matrix not-asked files: GH-3.sh
FAIL stops-early did-not-complete files: GH-5.sh
FAIL names-two survived files: GH-1.sh GH-6.sh
FAIL names-two-reversed survived files: GH-1.sh GH-6.sh
FAIL second-not-asked not-asked files: GH-1.sh GH-3.sh
FAIL red-beside-the-named healthy-red files: GH-7.sh
FAIL no-heading not-asked files: GH-9.sh
FAIL edit-does-nothing did-not-apply files: GH-6.sh, nothing run
ok selftest-survives survived files: GH-1.sh
ok selftest-applies-nothing did-not-apply files: GH-1.sh, nothing run' \
    "$(ag311_rows "$AG311_OUT")"
req AG-311.3 AG-311.4
tok 'the runs of the suite, in order, each on a fresh copy: one healthy run for a set before the first row that needs it, none for a row with no file or no edit' \
'--matrix --only GH-1.sh
--matrix --only GH-1.sh
--matrix --only GH-1.sh
--matrix --only GH-2.sh
--matrix --only GH-3.sh
--matrix --only GH-5.sh
--matrix --only GH-5.sh
--matrix --only GH-1.sh GH-6.sh
--matrix --only GH-1.sh GH-6.sh
--matrix --only GH-1.sh GH-6.sh
--matrix --only GH-1.sh GH-3.sh
--matrix --only GH-7.sh
--matrix --only GH-9.sh
--matrix --only GH-1.sh' "$(cat "$AG311/pass.runs")"
req AG-311.4
holds 'a requirement tagged nowhere is named' "$AG311_OUT" 'no check file is tagged with GH-4'
holds 'and so is one the healthy matrix does not ask about' "$AG311_OUT" \
  'the healthy run of its files does not ask about GH-3'
holds 'or holds no heading for' "$AG311_OUT" 'the healthy run of its files does not ask about GH-9'
holds 'and a row that names no requirement is refused before any run' "$AG311_OUT" \
  'no check file is tagged with a requirement: the row names none'
req AG-311.5
tok 'and the pass exits non-zero' '1' "$AG311_ST"
lacks 'and never says every row reported what the registry expects' "$AG311_OUT" 'EVERY MUTATION REPORTED'
req AG-311.6
tok 'every row names its files' '17' "$(printf '%s\n' "$AG311_OUT" | grep -c '^       files: ')"

tok 'and so does a row whose edit sed refuses' '       files: GH-1.sh, nothing run' \
    "$(printf '%s\n' "$AG311_OUT" | grep -A1 '^  FAIL edit-sed-refuses: ' | tail -n 1)"

# EACH OUTCOME THAT IS NOT THE DECLARED ONE makes the exit status non-zero and
# keeps back the line the chunk script reads, by itself: a pass of the rows
# named, with how many runs it made, and that line's figures where it is said.
# A row refused before any run is named beside a good one, since alone it leaves
# nothing to run, which exits non-zero whatever the row set.
req AG-311.5
ag311_named() {  # ag311_named <harness dir> [--whole-suite] <id>...
  local dir=$1 out st
  shift
  : > "$dir.runs"
  out=$(bash "$dir/mutate-hooks.sh" "$@" 2>&1); st=$?
  printf 'exit %s, %s runs%s' "$st" "$(grep -c . "$dir.runs")" \
    "$(grep '^EVERY MUTATION' <<< "$out" | sed 's/^[^(]*/, /')"
}
tok 'a caught row alone exits 0, after one healthy run and its own, and says both' \
    'exit 0, 2 runs, (1 rows, 2 runs of check-hooks.sh, the healthy runs included)' \
    "$(ag311_named "$AG311/pass" first)"
tok 'a row whose healthy run is red alone exits non-zero, with no run of the mutated copy' \
    'exit 1, 1 runs' "$(ag311_named "$AG311/pass" red-when-healthy)"
tok 'a row the healthy matrix does not ask about alone exits non-zero' \
    'exit 1, 1 runs' "$(ag311_named "$AG311/pass" not-asked-in-the-matrix)"
tok 'a row naming a requirement with no file exits non-zero beside a caught one, and runs nothing of its own' \
    'exit 1, 2 runs' "$(ag311_named "$AG311/pass" first tagged-nowhere)"
tok 'a survivor alone exits non-zero' \
    'exit 1, 2 runs' "$(ag311_named "$AG311/pass" names-two)"
tok 'a run that did not complete alone exits non-zero' \
    'exit 1, 2 runs' "$(ag311_named "$AG311/pass" stops-early)"
tok 'an edit that does not apply alone exits non-zero, with no run' \
    'exit 1, 0 runs' "$(ag311_named "$AG311/pass" edit-does-nothing)"
ag311_fixture "$AG311/odd" 'good%hook.sh%s/alpha/beta/%GH-1%caught
selftest-is-caught%hook.sh%s/alpha/beta/%GH-1%survived
declares-an-error%hook.sh%s/alpha/beta/%GH-1%healthy-red
nowhere%hook.sh%s/alpha/beta/%GH-4%caught'
tok 'a self-test that is caught, against what it declares, alone exits non-zero' \
    'exit 1, 2 runs' "$(ag311_named "$AG311/odd" selftest-is-caught)"
tok 'a row the registry'"'"'s reading refuses exits non-zero beside a caught one' \
    'exit 1, 2 runs' "$(ag311_named "$AG311/odd" good declares-an-error)"
# Under --whole-suite the tags are not read, so a requirement with no file is
# judged by the suite, as before.
req AG-311.7
tok 'with --whole-suite a requirement tagged nowhere is run and judged' \
    'FAIL nowhere survived files: the whole suite' \
    "$(ag311_rows "$(bash "$AG311/odd/mutate-hooks.sh" --whole-suite nowhere 2>&1)")"
req AG-311.5

ag311_fixture "$AG311/declares" 'one%hook.sh%s/alpha/beta/%GH-2%healthy-red
two%hook.sh%s/alpha/beta/%GH-4%not-asked'
tok 'no row may declare either error' \
'refused one: the expected outcome healthy-red is none of caught, survived and did-not-apply
refused two: the expected outcome not-asked is none of caught, survived and did-not-apply' \
    "$(bash "$AG311/declares/mutate-hooks.sh" one two 2>&1 | sed -n 's/^  FAIL \([a-z]*: \)/refused \1/p')"

# --- the old way --------------------------------------------------------------
req AG-311.7
ag311_fixture "$AG311/whole" "first%hook.sh%s/alpha/beta/%GH-1%caught
red-when-healthy%hook.sh%s/alpha/beta/%GH-2%caught
$AG311_SELFTESTS"
AG311_OUT=$(bash "$AG311/whole/mutate-hooks.sh" --whole-suite 2>&1)
AG311_ST=$?
tok 'with --whole-suite the file red alone is not red, and its row is caught' \
'ok first caught files: the whole suite
ok red-when-healthy caught files: the whole suite
ok selftest-survives survived files: the whole suite
ok selftest-applies-nothing did-not-apply files: the whole suite, nothing run' "$(ag311_rows "$AG311_OUT")"
tok 'after one whole healthy run, each run the whole suite' \
'--matrix
--matrix
--matrix
--matrix' "$(cat "$AG311/whole.runs")"
tok 'and the pass exits 0' '0' "$AG311_ST"
printf 'beta\n' > "$AG311/whole/hook.sh"
: > "$AG311/whole.runs"
AG311_OUT=$(bash "$AG311/whole/mutate-hooks.sh" --whole-suite 2>&1)
tok 'a red whole healthy run stops it before any row' 'exit 1, 1 runs' \
    "exit $?, $(grep -c . "$AG311/whole.runs") runs"
holds 'and says so' "$AG311_OUT" 'the unmutated copy is not green'

# --- what --list says ---------------------------------------------------------
# A table of the fixture's own: GH-1.sh and GH-2.sh have times, the other check
# files have none, and start-up with the end-of-run file is 100 s a run. The
# rows whose edit applies and that have a file are first, second, third, fourth
# and selftest-survives, over three sets of files: {GH-1}, {GH-2} and
# {GH-1, GH-6}.
req AG-311.8
AG311_ROWS_LIST="first%hook.sh%s/alpha/beta/%GH-1%caught
second%hook.sh%s/alpha/beta2/%GH-1%caught
third%hook.sh%s/alpha/beta/%GH-2%caught
fourth%hook.sh%s/alpha/beta/%GH-6 GH-1%caught
tagged-nowhere%hook.sh%s/alpha/beta/%GH-4%caught
$AG311_SELFTESTS"
ag311_table() {  # ag311_table <harness> <table> -- the fixture's times in place of the real ones
  AG311_TABLE=$2 awk '
    /^PARTIAL_SECONDS=/ { print "PARTIAL_SECONDS=100"; next }
    /^NEW_FILE_SECONDS=/ { print "NEW_FILE_SECONDS=1000"; next }
    /^FILE_SECONDS=\$\(cat <</ { print; print ENVIRON["AG311_TABLE"]; body = 1; next }
    body && /^TIMES$/ { body = 0 }
    !body' "$1" > "$1.new" && mv "$1.new" "$1"
}
ag311_fixture "$AG311/list" "$AG311_ROWS_LIST"
ag311_table "$AG311/list/mutate-hooks.sh" 'GH-1.sh 10
GH-2.sh 20'
AG311_LIST=$(bash "$AG311/list/mutate-hooks.sh" --list 2>"$AG311/list.err")
tok '--list exits 0' '0' "$?"
# Row runs: first, second and selftest-survives at 110, third at 120, fourth at
# 1110: 1560. Healthy: 110, 120 and 1110: 1340. 2900 s, 48 minutes rounded.
tok 'it counts the row runs and the healthy runs, and says which case it counts' \
    '8 runs of check-hooks.sh for a whole-registry pass in one invocation: 5 row runs, each of the row'"'"'s own check files, and 3 healthy runs, one per distinct set of files' \
    "$(grep -F 'runs of check-hooks.sh for a whole-registry pass' <<< "$AG311_LIST")"
holds 'with the time those runs take by the table' "$AG311_LIST" 'about 48 minutes for that pass'
holds 'and names the files the table has no time for, and what it counted them at' "$AG311_LIST" \
  'no time in the table for GH-3.sh GH-5.sh GH-6.sh GH-7.sh GH-9.sh, each counted at 1000 s'
holds 'and marks the row naming a requirement with no file' "$AG311_LIST" \
  '    ^ not-asked: no check file is tagged with GH-4'
tok 'and counts the rows it marks so' \
    '1 rows naming a requirement no check file is tagged with; each is marked on its own line above' \
    "$(grep -F 'rows naming a requirement no check file is tagged with' <<< "$AG311_LIST")"
tok 'and runs no suite' '' "$(cat "$AG311/list.runs")"
ag311_table "$AG311/list/mutate-hooks.sh" 'GH-1.sh 10
GH-8.sh 20
AG-9.sh 30'
AG311_LIST=$(bash "$AG311/list/mutate-hooks.sh" --list 2>"$AG311/list.err")
tok 'an entry for a file that is not there makes --list exit non-zero' '1' "$?"
tok 'and names each on stderr' \
    'mutate-hooks.sh: the table of seconds holds an entry for a file that is not in checks/: GH-8.sh AG-9.sh' \
    "$(cat "$AG311/list.err")"
# A figure that is not a number makes bash give up the block --list is in, and
# go on to a pass.
ag311_table "$AG311/list/mutate-hooks.sh" 'GH-1.sh 2.5'
: > "$AG311/list.runs"
AG311_LIST=$(bash "$AG311/list/mutate-hooks.sh" --list 2>&1)
tok 'a figure that is not a number makes --list exit non-zero' '1' "$?"
holds 'saying it stopped' "$AG311_LIST" '--list stopped before its end'
tok 'and it does not go on to a pass' '' "$(cat "$AG311/list.runs")"
# An empty reading of the table would name no missing file, so it is counted.
AG311_ENTRIES=$(sed -n '/^FILE_SECONDS=/,/^TIMES$/p' "$MUT" | sed '1d;$d' | awk '{ print $1 }')
[ "$(grep -c . <<< "$AG311_ENTRIES")" -gt 20 ] \
  || fail static 'too few entries were read out of the table of seconds for the check below to ask anything'
tok 'the real table holds an entry for each file it names' '' \
    "$(while read -r f; do [ -f "$SUITE_DIR/checks/$f" ] || printf '%s ' "$f"; done <<< "$AG311_ENTRIES")"

# THAT THE END-OF-RUN FILE ASKS THE COMPARISON of this run: the function is
# driven above, and nothing there goes red when the call is gone.
req AG-311.2
armed 'the end-of-run file asks the comparison of the run'"'"'s own tags, rows and ledger' \
  "$SUITE_DIR/checks/end-of-run.sh" '"$(tags_against_record "$R311_TAGS" "$R311_NAMED" "$SUITE_SLICES" "$LEDGER")"'

sourced_to_end
