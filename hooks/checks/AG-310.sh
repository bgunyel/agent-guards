#!/bin/bash
# THE ISSUE FILE OF AG-310: every issue file gives the same results alone, under
# `--only`, as in the whole suite, and a CI job keeps it so.
#
# Why: 12 of the 45 issue files read what only the unsplit file set. In the
# whole suite it ran first, so nobody saw it; run alone, one stopped, others
# failed rows or recorded fewer, and GH-144.sh made `/pr-base` in the root of
# the disk out of an empty $ENV_REPOS. The shared setup is in the driver's
# prelude or in the library's builders, each file names what it reads with
# `needs`, a partial run hears of a variable nobody set, and
# .github/scripts/files-alone.sh compares every file alone with the whole run.
#
# WHAT IS DRIVEN. The driver, as a process, over copies of it whose check files
# are stubs, or, for the two inputs a missing builder is shown on, the real
# GH-144.sh and GH-193.sh. The comparison, over records written here by hand and
# over records a stub suite wrote. And two derivations over this suite's own
# files: what each issue file reads and does not name, and who calls a builder.
#
# WHAT IS NOT HERE. That every real issue file gives the same results alone is
# the comparison's own question, asked by CI of each commit: asking it here
# would run the whole suite inside the whole suite.

section "=== issue AG-310: every issue file gives the same results alone as in the whole suite ==="

needs MUT_ROWS

requirement AG-310.1 <<'REQ'
- text: A check file names with `needs`, at the start of a line and before it
  reads it, every shared input it reads, itself or through a library function
  that holds one, that it does not assign itself. The fixtures of the driver's
  prelude that `cap_dir` holds are not among them.
  Only the library builds a shared fixture, through `needs`.
- from: AG-310
- kind: defect-permitting
- status: active
- direction: static: it reads the text of every issue file and of the suite
- note: What it reads is the text: a name read through `${!x}`, or in a string
  later evaluated, is not seen. The comparison of each file alone with the
  whole run, in CI, is what sees what the file does.
REQ
requirement AG-310.2 <<'REQ'
- text: An input a file names that is unset or empty, that names a file or
  directory that is not there, that names a fixture outside the fixtures
  directory, or that the suite does not know, stops the run before the file
  makes anything, with a message naming the file and the input, and the run
  fails. So does an input one of the library's functions reads, called in a
  $( ). `every_hook` stops on a list that is unset, and fails its row on an
  empty one (GH-186).
- from: AG-310
- kind: defect-permitting
- status: active
- direction: static: it runs the driver over check files built to miss one
REQ
requirement AG-310.3 <<'REQ'
- text: In a partial run each chosen issue file is sourced under `set -u`, and
  any message bash wrote for an unbound variable while it ran fails the run,
  also where every result is green. The unsplit file, the end-of-run file and a
  whole run are not.
- from: AG-310
- kind: defect-permitting
- status: active
- direction: static: it runs the driver over check files that read an unset name
- note: What it does not see is written beside `strict_after` in the library.
REQ
requirement AG-310.4 <<'REQ'
- text: Each built input is built at most once in a run, and not at all in a
  partial run whose files name none of what it gives.
- from: AG-310
- kind: defect-refusing
- status: active
- direction: static: it runs the driver over a library that writes down each build
REQ
requirement AG-310.5 <<'REQ'
- text: With `CHECK_HOOKS_RECORD=<dir>`, a run writes under <dir>, a directory
  per check file sourced, the results, declarations and pins that file
  recorded, the list of the files, the run's commit and fixtures directory, and
  its exit status once it has printed its verdict. Its output and status are as
  without it, no run it starts inherits it, and a <dir> that is not empty is
  refused.
- from: AG-310
- kind: defect-permitting
- status: active
- direction: static: it runs the driver with and without it and reads both
REQ
requirement AG-310.6 <<'REQ'
- text: `files-alone.sh compare` is red for a result missing from a file alone,
  one too many, a changed verdict, a changed label, a changed declaration or
  pin, a file or a record that is missing, a run that did not finish, a file's
  run alone that failed, and a run of another commit. The whole run's own failure is `check-hooks`'s,
  and the script's exit status with no argument. It is green where only a time or a temporary path
  differs, and lets a row be missing that the partial run names as left out,
  and no other. With no argument, the script runs the whole suite, every issue
  file alone, and the comparison.
- from: AG-310
- kind: defect-permitting
- status: active
- direction: static: it runs the comparison over records written by hand and by a stub suite
REQ
requirement AG-310.7 <<'REQ'
- text: The one row a partial run leaves out of an issue file is GH-279.3's
  reading of the marks of the verdict blocks, which the end-of-run file names by
  that row's own label, and no mutation row names GH-279.3.
- from: AG-310
- kind: defect-permitting
- status: active
- direction: static: it reads the two files and the mutation registry
REQ
shape_pin 'AG-310.1:static AG-310.2:static AG-310.3:static AG-310.4:static AG-310.5:static AG-310.6:static AG-310.7:static'

AG310="$FIXTURES/ag310"
mkdir -p "$AG310"

# --- AG-310.1: what each issue file reads, against what it names --------------
# The names are those `input_held` knows, read off the library, but for the
# fixtures of the driver's prelude, which every file has and `input_held` knows
# only for `cap_dir`. What a library function reads is read off the library too:
# the inputs its body holds, joined with `+` so that the expected literal below
# is not itself read as calls. A heredoc body and a comment line read nothing.
AG310_INPUTS=$(sed -n '/^input_held() {/,/^}/{/the driver.s own/d;s/^      \([A-Z_|][A-Z_|]*\)).*/\1/p}' "$SUITE_DIR/checks/library.sh" | tr '|' '\n' | tr '\n' ' ')
AG310_FUNCTIONS=$(awk '
  /^[a-z_0-9]+\(\) \{/ { fn = $0; sub(/\(.*/, "", fn) }
  fn != "needs" && fn != "input_held" {
    line = $0
    while (match(line, /input_(held|missing) "\$\{BASH_SOURCE\[1\]##\*\/\}"( [A-Z][A-Z0-9_]+)+/)) {
      m = substr(line, RSTART, RLENGTH); line = substr(line, RSTART + RLENGTH)
      sub(/^[^}]*\}"/, "", m)
      n = split(m, w, " "); for (i = 1; i <= n; i++) if (!((fn, w[i]) in seen)) { seen[fn, w[i]] = 1; got[fn] = got[fn] " " w[i] }
    }
  }
  END { for (f in got) print f got[f] }' "$SUITE_DIR/checks/library.sh" | LC_ALL=C sort | tr '\n' '+')
ag310_undeclared() {  # ag310_undeclared <check file> -- "<name>" of each input read and not named before, a line each
  awk -v inputs="$AG310_INPUTS" -v functions="$AG310_FUNCTIONS" '
    BEGIN {
      n = split(inputs, a, " "); for (i = 1; i <= n; i++) is[a[i]] = 1
      n = split(functions, a, "+")
      for (i = 1; i <= n; i++) if (a[i] != "") { f = a[i]; sub(/ .*/, "", f); r = a[i]; sub(/^[^ ]* /, "", r); if (f != "input_build") reads[f] = r }
    }
    function use(name) { if (!(name in named) && !(name in mine) && !(name in said)) { said[name] = 1; print name } }
    term != "" { if ($0 == term) term = ""; next }
    /^[ \t]*#/ { next }
    {
      line = $0
      if (match(line, /<<-?[ \t]*['"'"'"]?[A-Za-z_]+/) && !index(line, "<<<")) {
        term = substr(line, RSTART, RLENGTH); sub(/^<<-?[ \t]*['"'"'"]?/, "", term)
      }
      if (line ~ /^needs /) { n = split(line, w, /[ \t]+/); for (i = 2; i <= n; i++) named[w[i]] = 1; next }
      s = line
      while (match(s, /(^|[ \t;&|({])[A-Z][A-Z0-9_]+\+?=/)) {
        m = substr(s, RSTART, RLENGTH); sub(/^[ \t;&|({]/, "", m); sub(/\+?=$/, "", m); mine[m] = 1
        s = substr(s, RSTART + RLENGTH)
      }
      s = line
      while (match(s, /\$\{?[#!]?[A-Z][A-Z0-9_]+/)) {
        m = substr(s, RSTART, RLENGTH); sub(/^\$\{?[#!]?/, "", m); s = substr(s, RSTART + RLENGTH)
        if (m in is) use(m)
      }
      for (f in reads)
        if (line ~ ("(^[ \t]*|[$][(]|[;&|][ \t]*)(XH_HOOKS=\"[^\"]*\"[ \t]+)?" f "[ \t]")) {
          n = split(reads[f], w, " "); for (i = 1; i <= n; i++) if (w[i] in is) use(w[i])
        }
    }' "$1"
}
# Driven first, against a text of its own: read before it is named, read through
# a function, named, assigned by the file, in a comment and in a heredoc.
# Written as a heredoc, so that the derivation does not read it as this file's.
cat > "$AG310/reads.sh" <<'READS'
# $WT_GONE
echo "$WT_STALE"
needs ENV_REPOS WT_STALE
echo "$ENV_REPOS"
x=$(arms "$f")
  every_hook "$d" l ls
SETTINGS=mine
echo "$SETTINGS"
cat <<'X'
$LIB_LONG
X
cap_dir h >/dev/null
READS
req AG-310.1
tok 'an input read before it is named, or through a function, is named by the derivation, and no other' \
  'WT_STALE STDERR_WRITE XH_HOOKS ' "$(ag310_undeclared "$AG310/reads.sh" | tr '\n' ' ')"
present 'the inputs derived from the library hold those of the fixtures and the functions' \
  MUT_LIST "$AG310_INPUTS"
present 'and ENV_REPOS' ENV_REPOS "$AG310_INPUTS"
for f in SETTINGS MUT SUITE_HOME REAL_GIT; do
  present "and $f, whose line holds its kind too" "$f" "$AG310_INPUTS"
done
tok 'and the library functions are read with what each holds' \
  'arms STDERR_WRITE+cap_dir ON_MAIN WT_STALE PUSH_WT ON_DEV+cap_home ENV_GUARD_HOME SUITE_HOME+env_lifecycle GE+every_hook XH_HOOKS+farm_stub_gh FARM_STUB_SAYS+fn_writes STDERR_WRITE+library_under_a_second LIB_LONG+' \
  "$AG310_FUNCTIONS"
tok 'every issue file names each shared input it reads, before it reads it' '' \
  "$(for f in "${SUITE_FILES[@]}"; do
       case ${f##*/} in
         GH-*.sh|AG-*.sh)
           ag310_undeclared "$f" | sed "s/^/${f##*/}: /" ;;
       esac
     done)"
tok 'and no file but the library calls a builder, which only needs does' '' \
  "$(for f in "${SUITE_FILES[@]}"; do
       [ "${f##*/}" = library.sh ] || grep -nE '^[[:space:]]*build_[a-z_]+([[:space:];]|$)' "$f" | sed "s|^|${f##*/}:|"
     done)"

# --- the driver over stub check files -----------------------------------------
# A copy of the driver with its own unsplit and end-of-run files, and one or
# more issue files. Every run is a process of its own with a folder of its own;
# they are started first and read afterwards, as AG-309's are.
ag310_file() {  # ag310_file <suite> <name> [line]... -- checks/<name>, ending in its marker
  local f="$1/checks/$2" name=$2
  shift 2
  { printf 'section "=== stub %s ==="\n' "$name"
    printf 'req AG-310.1\npass static %q\n' "the stub $name ran"
    [ "$#" = 0 ] || printf '%s\n' "$@"
    printf 'sourced_to_end\n'
  } > "$f"
}
ag310_suite() {  # ag310_suite <folder> -- a copy of the driver over a stub unsplit and end-of-run file
  suite_copy "$1"
  ag310_file "$1" unsplit.sh
  ag310_file "$1" end-of-run.sh
}
declare -A AG310_PID=()
# The override and the record are taken out of each run's environment, so that a
# run of this suite under either does not reach into the stub's.
ag310_start() {  # ag310_start <run> <suite> <argument>...
  local run=$1 s=$2
  shift 2
  env -u CHECK_HOOKS_DIR -u CHECK_HOOKS_RECORD AG310_MADE="$AG310/$run.made" AG310_BUILDS="$AG310/$run.builds" \
    bash "$s/check-hooks.sh" "$@" > "$AG310/$run.out" 2> "$AG310/$run.err" < /dev/null &
  AG310_PID[$run]=$!
}
AG310_OUT= AG310_ERR= AG310_ST=
ag310_take() {  # ag310_take <run> -- wait for it; AG310_OUT, _ERR and _ST
  wait "${AG310_PID[$1]}"
  AG310_ST=$?
  AG310_OUT=$(< "$AG310/$1.out")
  AG310_ERR=$(< "$AG310/$1.err")
}
ag310_last() { printf '%s' "${AG310_OUT##*$'\n'}"; }  # ag310_last -- the last line printed
ag310_made() { [ -e "$AG310/$1.made" ] && echo made || echo nothing; }  # ag310_made <run> -- whether its stub made anything

# --- AG-310.2: a missing input stops the file before it makes anything ---------
# Each stub marks a builder as done, so that the input is what the stub leaves
# it, then names it and would make something.
ag310_missing() {  # ag310_missing <run> <line>... -- GH-2.sh of a suite of its own holds these, then makes a file
  local run=$1
  shift
  ag310_suite "$AG310/$run"
  ag310_file "$AG310/$run" GH-2.sh "$@" ': > "$AG310_MADE"'
  ag310_start "$run" "$AG310/$run" --only GH-2.sh
}
ag310_missing unset-path 'SUITE_BUILT+="build_env_repos "' 'needs ENV_REPOS'
ag310_missing empty-path 'SUITE_BUILT+="build_env_repos "' 'ENV_REPOS=' 'needs ENV_REPOS'
ag310_missing unset-value 'SUITE_BUILT+="build_mut_list "' 'needs MUT_LIST'
ag310_missing empty-value 'SUITE_BUILT+="build_mut_list "' 'MUT_LIST=' 'needs MUT_LIST'
ag310_missing no-directory 'SUITE_BUILT+="build_env_repos "' 'ENV_REPOS="$FIXTURES/nowhere"' 'needs ENV_REPOS'
ag310_missing outside 'SUITE_BUILT+="build_env_repos "' 'ENV_REPOS=/' 'needs ENV_REPOS'
ag310_missing unknown 'needs NOT_AN_INPUT'
ag310_missing in-subshell 'AG310_DIR=$(cap''_dir no-work-on-stale-branch.sh)'
ag310_missing function 'STDERR_WRITE=' 'arms "$AG310_MADE" >/dev/null'
ag310_missing no-list 'unset XH_HOOKS' 'every_hook "$FIXTURES" label ls'

ag310_stopped() {  # ag310_stopped <run> <label> <input> <why> -- it stopped on that, naming file and input, making nothing
  ag310_take "$1"
  holds "$2: the message names the file and the input" "$AG310_ERR" \
    "check-hooks.sh: GH-2.sh needs $3, which $4"
  tok "$2: nothing was made" 'nothing' "$(ag310_made "$1")"
  tok "$2: the run fails, and says it was partial" \
    'failed PARTIAL RUN FAILED: it ended before its verdict; chosen to run: GH-2.sh end-of-run.sh' \
    "$([ "$AG310_ST" != 0 ] && echo failed) $(ag310_last)"
}
req AG-310.2
ag310_stopped unset-path 'a path unset' ENV_REPOS 'is not set'
ag310_stopped empty-path 'a path empty' ENV_REPOS 'is empty'
ag310_stopped unset-value 'a value that is no path unset' MUT_LIST 'is not set'
ag310_stopped empty-value 'a value that is no path empty' MUT_LIST 'is empty'
ag310_stopped no-directory 'a fixture directory that is not there' ENV_REPOS 'names no directory'
ag310_stopped outside 'a fixture that is outside the fixtures directory' ENV_REPOS 'is not under the fixtures directory: /'
ag310_stopped unknown 'a name no input has' NOT_AN_INPUT 'is not a shared input this suite knows'
ag310_stopped in-subshell 'an input cap_dir reads, in a $( )' WT_STALE 'is not set'
ag310_stopped function 'an input arms reads, empty' STDERR_WRITE 'is empty'
ag310_stopped no-list 'a list every_hook reads, unset' XH_HOOKS 'is not set'

# AND WITH THE REAL FILES, a builder that gives nothing: GH-144.sh, whose
# fixtures are paths it writes under, and GH-193.sh, whose list is read for the
# rows it marks -- with an empty one there is no row to mark, and the check was
# green alone.
ag310_real() {  # ag310_real <run> <file> <builder> <assignment> -- the real file, over a builder that only assigns
  suite_copy "$AG310/$1"
  cp -- "$SUITE_DIR/mutate-hooks.sh" "$SUITE_DIR/hooks.json" "$SUITE_DIR/report-stale-branches.sh" "$AG310/$1/" \
    && cp -- "$SUITE_DIR/checks/$2" "$AG310/$1/checks/" \
    && sed -i "/^$3() {\$/a\\  $4; return 0" "$AG310/$1/checks/library.sh" \
    && grep -A1 "^$3() {\$" "$AG310/$1/checks/library.sh" | grep -qF -- "$4; return 0" || {
    echo "the AG-310 copy with $3 emptied was not made; the checks against it prove nothing" >&2
    exit 1
  }
  ag310_file "$AG310/$1" unsplit.sh
  ag310_file "$AG310/$1" end-of-run.sh
  ag310_start "$1" "$AG310/$1" --only "$2"
}
ag310_real real-repos GH-144.sh build_env_repos 'ENV_REPOS='
ag310_real real-list GH-193.sh build_mut_list 'MUT_LIST='
ag310_take real-repos
tok 'GH-144.sh with no environment fixtures stops, naming itself and ENV_REPOS' \
  'stopped' "$([ "$AG310_ST" != 0 ] && grep -qF 'check-hooks.sh: GH-144.sh needs ENV_REPOS, which is empty' <<< "$AG310_ERR" && echo stopped)"
lacks 'and it tried to make nothing: mkdir was never refused' "$AG310_ERR" 'mkdir'
ag310_take real-list
tok 'GH-193.sh with an empty list stops, naming itself and MUT_LIST' \
  'stopped' "$([ "$AG310_ST" != 0 ] && grep -qF 'check-hooks.sh: GH-193.sh needs MUT_LIST, which is empty' <<< "$AG310_ERR" && echo stopped)"

# --- AG-310.3: set -u while a chosen issue file runs ---------------------------
ag310_suite "$AG310/unbound"
ag310_file "$AG310/unbound" GH-2.sh '( : "$AG310_NOT_SET_HERE" )' 'pass static %q and-it-went-on'
ag310_file "$AG310/unbound" GH-10.sh ': "${AG310_NOT_SET_HERE-read with a default}"'
ag310_suite "$AG310/unbound-main"
ag310_file "$AG310/unbound-main" GH-2.sh ': "$AG310_NOT_SET_HERE"' ': > "$AG310_MADE"'
ag310_suite "$AG310/unbound-unsplit"
ag310_file "$AG310/unbound-unsplit" unsplit.sh '( : "$AG310_NOT_SET_HERE" ) 2>/dev/null' ': "$AG310_NOT_SET_HERE"'
ag310_file "$AG310/unbound-unsplit" GH-2.sh
ag310_start subshell "$AG310/unbound" --only GH-2.sh
ag310_start default "$AG310/unbound" --only GH-10.sh
ag310_start whole-unbound "$AG310/unbound"
ag310_start main "$AG310/unbound-main" --only GH-2.sh
ag310_start not-unsplit "$AG310/unbound-unsplit" --only unsplit.sh GH-2.sh

req AG-310.3
ag310_take subshell
tok 'a chosen file that reads an unset name in a subshell fails the partial run, its rows green' \
  'status 1: PARTIAL RUN FAILED: GH-2.sh end-of-run.sh' "status $AG310_ST: $(ag310_last)"
holds 'and the row names the file' "$AG310_OUT" 'FAIL GH-2.sh read a variable that nothing had set'
holds 'and holds what bash said' "$AG310_OUT" 'AG310_NOT_SET_HERE'
holds 'and its stderr is passed on' "$AG310_ERR" 'AG310_NOT_SET_HERE'
holds 'and the file went on' "$AG310_OUT" 'ok   and-it-went-on'
ag310_take default
tok 'one that reads it with a default passes' \
  'status 0: PARTIAL RUN PASSED: GH-10.sh end-of-run.sh' "status $AG310_ST: $(ag310_last)"
ag310_take whole-unbound
tok 'and a whole run of the same files does not run them so' \
  'status 0: ALL CHECKS PASSED' "status $AG310_ST: $(ag310_last)"
ag310_take main
tok 'one that reads it in the suite'"'"'s own shell ends the run, which fails' \
  'failed PARTIAL RUN FAILED: it ended before its verdict; chosen to run: GH-2.sh end-of-run.sh' \
  "$([ "$AG310_ST" != 0 ] && echo failed) $(ag310_last)"
holds 'and what bash said of it is on stderr, not left in the file kept of it' "$AG310_ERR" 'AG310_NOT_SET_HERE'
holds 'with the file it ended in' "$AG310_ERR" 'check-hooks.sh: the run ended inside GH-2.sh'
tok 'and nothing after it was run' 'nothing' "$(ag310_made main)"
ag310_take not-unsplit
tok 'the unsplit file, chosen, does not run under it' \
  'status 0: PARTIAL RUN PASSED: unsplit.sh GH-2.sh end-of-run.sh' "status $AG310_ST: $(ag310_last)"

# --- AG-310.4: built at most once, and only when named ------------------------
# The library of this copy writes down each builder as it starts.
ag310_suite "$AG310/builds"
sed -i 's/^\(build_[a-z_]*\)() {$/&\n  printf "%s\\n" \1 >> "$AG310_BUILDS"/' "$AG310/builds/checks/library.sh"
grep -qF 'printf "%s\n" build_long_line >> "$AG310_BUILDS"' "$AG310/builds/checks/library.sh" || {
  echo "the AG-310 copy that writes down each build was not made; the checks against it prove nothing" >&2
  exit 1
}
ag310_file "$AG310/builds" unsplit.sh 'needs LIB_LONG WT_STALE'
ag310_file "$AG310/builds" GH-2.sh 'needs LIB_LONG LIB_LONG' 'needs WT_STALE WT_GONE'
ag310_file "$AG310/builds" GH-10.sh 'needs LIB_LONG'
ag310_file "$AG310/builds" AG-1.sh
ag310_start builds-whole "$AG310/builds"
ag310_start builds-named "$AG310/builds" --only GH-10.sh
ag310_start builds-none "$AG310/builds" --only AG-1.sh
ag310_builds() { sort "$AG310/$1.builds" 2>/dev/null | tr '\n' ' '; }  # ag310_builds <run> -- what it built, sorted
req AG-310.4
ag310_take builds-whole
tok 'a whole run whose files name them again and again builds each once' \
  '0: build_lifecycle build_long_line ' "$AG310_ST: $(ag310_builds builds-whole)"
ag310_take builds-named
tok 'a partial run builds what its file names' '0: build_long_line ' "$AG310_ST: $(ag310_builds builds-named)"
ag310_take builds-none
tok 'and nothing for a file that names none' '0: ' "$AG310_ST: $(ag310_builds builds-none)"

# --- AG-310.5: the record ------------------------------------------------------
ag310_suite "$AG310/record"
ag310_file "$AG310/record" GH-2.sh 'req AG-310.2' "pass refuse 'a second row'" \
  "requirement GH-9.1 <<'F'" '- text: one' 'F' "shape_pin 'GH-9.1:static'"
ag310_file "$AG310/record" GH-10.sh '[ -z "${CHECK_HOOKS_RECORD-}" ] || fail static inherited'
AG310_RECORD="$AG310/record-of"
( export CHECK_HOOKS_RECORD="$AG310_RECORD"
  env -u CHECK_HOOKS_DIR bash "$AG310/record/check-hooks.sh" > "$AG310/with.out" 2>&1 < /dev/null )
AG310_WITH=$?
env -u CHECK_HOOKS_DIR -u CHECK_HOOKS_RECORD bash "$AG310/record/check-hooks.sh" > "$AG310/without.out" 2>&1 < /dev/null
AG310_WITHOUT=$?
env -u CHECK_HOOKS_DIR CHECK_HOOKS_RECORD="$AG310_RECORD" bash "$AG310/record/check-hooks.sh" \
  > "$AG310/again.out" 2>&1 < /dev/null
AG310_AGAIN=$?
req AG-310.5
tok 'with the record the output and the status are as without it' \
  "0 0 $(< "$AG310/without.out")" "$AG310_WITH $AG310_WITHOUT $(< "$AG310/with.out")"
tok 'it lists the files in the order they ran' 'unsplit.sh GH-2.sh GH-10.sh end-of-run.sh ' \
  "$(tr '\n' ' ' < "$AG310_RECORD/files")"
tok 'each file'"'"'s results are its own, with their tags' \
  "$(printf '%s\t%s\t%s\t%s\n' AG-310.1 static ok 'the stub GH-2.sh ran' AG-310.2 refuse ok 'a second row')" \
  "$(cat "$AG310_RECORD/GH-2.sh/results")"
tok 'and its declarations and pins' "$(printf 'GH-9.1\tchecks/GH-2.sh\t- text: one|shape\tchecks/GH-2.sh\tGH-9.1:static ')" \
  "$(tr -d '\0' < "$AG310_RECORD/GH-2.sh/declared")|$(cat "$AG310_RECORD/GH-2.sh/pins")"
tok 'and a file with none has empty ones' 'empty empty' \
  "$([ -f "$AG310_RECORD/GH-10.sh/declared" ] && [ ! -s "$AG310_RECORD/GH-10.sh/declared" ] && echo empty) $([ -f "$AG310_RECORD/GH-10.sh/pins" ] && [ ! -s "$AG310_RECORD/GH-10.sh/pins" ] && echo empty)"
tok 'and the exit status, once the verdict is out' '0' "$(cat "$AG310_RECORD/status")"
tok 'and the fixtures directory and the commit' 'both' \
  "$([ -s "$AG310_RECORD/fixtures" ] && [ -s "$AG310_RECORD/commit" ] && echo both)"
# A file that runs the exit trap in a subshell, as AG-309's does, and then ends
# the run: the subshell's writes no status, or an unfinished run would read as a
# finished one.
ag310_suite "$AG310/trap"
ag310_file "$AG310/trap" GH-2.sh '( SUITE_SAID=1 FIXTURES="$FIXTURES/trap-scratch"; trap "$SUITE_EXIT_CODE" EXIT; exit 0 ) 2>/dev/null' 'exit 3'
env -u CHECK_HOOKS_DIR CHECK_HOOKS_RECORD="$AG310/trap-record" bash "$AG310/trap/check-hooks.sh" \
  > /dev/null 2>&1 < /dev/null
tok 'a run that ends early has no status in its record, though a subshell of it ran the trap' \
  '3 none' "$? $([ -e "$AG310/trap-record/status" ] && echo status || echo none)"
tok 'a directory that holds a record is refused, and nothing judged' \
  "1 CHECK_HOOKS_RECORD=$AG310_RECORD is not an empty directory this run can write; nothing was judged" \
  "$AG310_AGAIN $(< "$AG310/again.out")"

# --- AG-310.6: the comparison -------------------------------------------------
# Records written by hand: a whole run's, and the two files alone, each as
# `files-alone.sh run` writes them. A temporary path and a time stand in a
# label, different on each side.
AG310_SH="$SUITE_DIR/../.github/scripts/files-alone.sh"
ag310_part() {  # ag310_part <record> <file> <fixtures> <ms> -- that file's record under <record>
  mkdir -p "$1/$2"
  printf '%s\t%s\t%s\t%s\n' \
    AG-1.1 permit ok "a row in $3/x took $4 ms" \
    AG-1.2 refuse ok 'a second row' \
    AG-1.3 static FAIL "a third in /var/tmp.${3##*.}" > "$1/$2/results"
  printf 'GH-9.1\tchecks/%s\t- text: one\n\0' "$2" > "$1/$2/declared"
  printf 'shape\tchecks/%s\tGH-9.1:static \n' "$2" > "$1/$2/pins"
}
ag310_head() {  # ag310_head <record> <fixtures> <file>... -- what stands beside the files of a record
  local r=$1 fixtures=$2
  shift 2
  printf '%s\n' "$fixtures" > "$r/fixtures"
  printf '0\n' > "$r/status"
  printf 'abc123\n' > "$r/commit"
  printf '%s\n' "$@" > "$r/files"
}
ag310_records() {  # ag310_records <folder> -- a whole record and the two files alone, matching
  local d=$1 f
  rm -rf -- "$d"
  for f in unsplit.sh GH-2.sh AG-1.sh end-of-run.sh; do ag310_part "$d/whole" "$f" /tmp/tmp.WholeRun01 12; done
  ag310_head "$d/whole" /tmp/tmp.WholeRun01 unsplit.sh GH-2.sh AG-1.sh end-of-run.sh
  for f in GH-2.sh AG-1.sh; do
    ag310_part "$d/alone/$f" "$f" /elsewhere/tmp.AloneRun02 845
    ag310_head "$d/alone/$f" /elsewhere/tmp.AloneRun02 "$f" end-of-run.sh
  done
}
ag310_compare() {  # ag310_compare <folder> -- the comparison's status and what it printed
  local out
  out=$(bash "$AG310_SH" compare "$1/whole" "$1/alone" 2>&1)
  printf '%s %s' "$?" "$out"
}
ag310_red() {  # ag310_red <label> <line it must print> <command>... -- after the change, red and saying so
  local label=$1 want=$2 got
  shift 2
  ag310_records "$AG310/cmp"
  (cd "$AG310/cmp" && "$@") || {
    echo "the AG-310 change '$label' could not be made to the records; the check against it proves nothing" >&2
    exit 1
  }
  got=$(ag310_compare "$AG310/cmp")
  case $got in
    "1 "*"$want"*) pass static '%s' "the comparison is red for $label" ;;
    *) fail static 'the comparison is red for %s\n         want status 1 and |%s|\n         got |%s|' "$label" "$want" "$got" ;;
  esac
}
req AG-310.6
ag310_records "$AG310/cmp"
tok 'records that differ only in a time and a temporary path are the same' \
  '0 files-alone.sh: 2 issue files give the same results and declarations alone as in the whole run' \
  "$(ag310_compare "$AG310/cmp")"
ag310_red 'a missing result' 'GH-2.sh: its results alone differ' sed -i 2d alone/GH-2.sh/GH-2.sh/results
ag310_red 'an extra result' 'GH-2.sh: its results alone differ' sed -i 2p alone/GH-2.sh/GH-2.sh/results
ag310_red 'a changed verdict' 'GH-2.sh: its results alone differ' sed -i '2s/\tok\t/\tFAIL\t/' alone/GH-2.sh/GH-2.sh/results
ag310_red 'a changed label' 'AG-1.sh: its results alone differ' sed -i '2s/second/other/' alone/AG-1.sh/AG-1.sh/results
ag310_red 'a changed tag' 'AG-1.sh: its results alone differ' sed -i '2s/AG-1.2/AG-1.4/' alone/AG-1.sh/AG-1.sh/results
ag310_red 'a missing declaration' 'GH-2.sh: its declarations alone differ' truncate -s 0 alone/GH-2.sh/GH-2.sh/declared
ag310_red 'a changed pin' 'GH-2.sh: its pins alone differ' sed -i 's/static/refuse/' alone/GH-2.sh/GH-2.sh/pins
ag310_red 'a missing file' 'AG-1.sh: no record of a finished run of it alone' rm -r alone/AG-1.sh
ag310_red 'a run that did not finish' 'AG-1.sh: no record of a finished run of it alone' rm alone/AG-1.sh/status
ag310_red 'a run that failed' 'AG-1.sh: its run alone failed, with exit status 1' sed -i s/0/1/ alone/AG-1.sh/status
ag310_red 'a missing part of a record' 'AG-1.sh: missing from the records: pins' rm alone/AG-1.sh/AG-1.sh/pins
ag310_red 'a missing record of the whole run' 'the whole run: no status' rm -r whole
ag310_red 'a whole run that did not finish' 'the whole run: no status' rm whole/status
ag310_red 'no record of any file alone' 'GH-2.sh: no record of a finished run of it alone' rm -r alone
ag310_red 'a file recorded alone and not in the whole run' 'GH-7.sh: recorded alone, and not in the record' \
  cp -r alone/AG-1.sh alone/GH-7.sh
ag310_red 'a run of another commit' 'AG-1.sh: run alone at commit def456, and the whole run at abc123' \
  sed -i s/abc123/def456/ alone/AG-1.sh/commit
# What a partial run names as left out may be missing, and that alone.
ag310_records "$AG310/cmp"
sed -i 2d "$AG310/cmp/alone/GH-2.sh/GH-2.sh/results"
printf 'GH-2.sh\ta second row\n' > "$AG310/cmp/alone/GH-2.sh/left-out"
tok 'a row the partial run names as left out of that file may be missing' '0' "$(ag310_compare "$AG310/cmp" | cut -c1)"
ag310_red 'a row left out of another file' 'GH-2.sh: its results alone differ' \
  eval "sed -i 2d alone/GH-2.sh/GH-2.sh/results && printf 'AG-1.sh\ta second row\n' > alone/GH-2.sh/left-out"
ag310_red 'a row named left out that was recorded all the same' 'GH-2.sh: its results alone differ' \
  eval "printf 'GH-2.sh\ta second row\n' > alone/GH-2.sh/left-out"

# AND END TO END, over a stub suite: the three steps as `files-alone.sh` runs
# them with no argument. GH-2.sh of the second reads what only the unsplit file
# set, with a default, so that nothing but the comparison can see it.
ag310_suite "$AG310/alone-same"
ag310_suite "$AG310/alone-differs"
for f in "$AG310/alone-same" "$AG310/alone-differs"; do
  ag310_file "$f" unsplit.sh 'AG310_SHARED=shared'
  ag310_file "$f" AG-1.sh
done
ag310_file "$AG310/alone-same" GH-2.sh
ag310_file "$AG310/alone-differs" GH-2.sh 'pass static "it reads %s" "${AG310_SHARED-nothing}"'
ag310_all() {  # ag310_all <suite> -- files-alone.sh with no argument, over it
  env -u CHECK_HOOKS_DIR -u CHECK_HOOKS_RECORD FILES_ALONE_SUITE="$1" TMPDIR="$AG310/tmp" \
    bash "$AG310_SH" < /dev/null 2>&1
  printf 'status %s' "$?"
}
# Its own temporary directory, so that what it leaves goes with the fixtures.
mkdir -p "$AG310/tmp"
AG310_SAME=$(ag310_all "$AG310/alone-same")
AG310_DIFFERS=$(ag310_all "$AG310/alone-differs")
holds 'a stub suite whose files are independent is green, file by file' "$AG310_SAME" \
  'files-alone.sh: 2 issue files give the same results and declarations alone as in the whole run'
holds 'and the command exits 0' "$AG310_SAME" 'status 0'
holds 'one with a new dependency is red, naming the file' "$AG310_DIFFERS" 'GH-2.sh: its results alone differ'
holds 'and the two labels' "$AG310_DIFFERS" 'it reads nothing'
holds 'and the command exits 1' "$AG310_DIFFERS" 'status 1'

# --- AG-310.7: the one row left out of an issue file --------------------------
req AG-310.7
AG310_MARKS_LABEL="this run marked the unsplit file's two blocks of verdict fixtures, each begun and ended"
written 'the end-of-run file names the row by its label' "$SUITE_DIR/checks/end-of-run.sh" \
  "GH-279.sh \"$AG310_MARKS_LABEL\""
holds 'and GH-279.sh records it under that label' \
  "$(sed -n "s/^tok '\(this run marked.*\)' \\\\\$/\1/p" "$SUITE_DIR/checks/GH-279.sh" | sed "s/'\"'\"'/'/g")" \
  "$AG310_MARKS_LABEL"
holds 'and asks it only where the run is not partial' \
  "$(sed -n '/^if \[ -z "\$SUITE_PARTIAL" \]; then$/,/^fi$/p' "$SUITE_DIR/checks/GH-279.sh")" \
  'this run marked the unsplit file'
tok 'no mutation row names GH-279.3, so none rests on a row a partial run leaves out' '' \
  "$(awk -F'%' '{ n = split($4, ids, " "); for (i = 1; i <= n; i++) if (ids[i] == "GH-279.3") print $1 }' <<< "$MUT_ROWS")"

sourced_to_end
