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

needs MUT_ROWS GE

requirement AG-310.1 <<'REQ'
- text: An issue file names with `needs`, at the start of a line and before it
  reads it, every shared input it reads, itself or through a library function
  that holds one, that it does not assign itself. The unsplit file and the
  end-of-run file name so every one that is built, and need not name the values
  the driver's prelude sets, which every run has. The fixtures of the prelude
  that `cap_dir` holds are not among the inputs named. Each file is read to its
  end: one that ends inside a quote or a heredoc, as the reader saw it, is red.
  Only the library builds a shared fixture, through `needs`.
- from: AG-310
- kind: defect-permitting
- status: active
- direction: static: it reads the text of every check file and of the suite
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
  empty one (GH-186). SUITE_HOME, the caller's HOME put back, only has to be
  set, so that a run with no HOME, an empty one or one that names no directory
  is judged as any other.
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
  run alone that failed, a run of another commit, records that name no commit,
  a file that recorded nothing on either side, and records it could not read. The whole run's own failure is `check-hooks`'s,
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
- text: The one row a partial run may leave out of an issue file is GH-279.3's
  reading of the marks of the verdict blocks, which the end-of-run file names by
  that row's own label. The comparison holds that file and label as a literal
  and refuses any other pair a record names, and no mutation row names GH-279.3.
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
ag310_functions() {  # ag310_functions <library> -- "<function> <input>..." of each that holds one, joined with +
  awk '
  /^[a-z_0-9]+\(\) \{/ { fn = $0; sub(/\(.*/, "", fn) }
  fn != "needs" && fn != "input_held" {
    line = $0
    while (match(line, /input_(held|missing) "\$\{BASH_SOURCE\[1\]##\*\/\}"( [A-Z][A-Z0-9_]+)+/)) {
      m = substr(line, RSTART, RLENGTH); line = substr(line, RSTART + RLENGTH)
      sub(/^[^}]*\}"/, "", m)
      n = split(m, w, " "); for (i = 1; i <= n; i++) if (!((fn, w[i]) in seen)) { seen[fn, w[i]] = 1; got[fn] = got[fn] " " w[i] }
    }
    # A hold written any other way would be a function this derivation leaves out.
    if (line !~ /^[ \t]*#/ && fn != "" && fn != "input_missing" && line !~ /^input_(held|missing)\(/ &&
        line ~ /(^|[;&|{][ \t]*|[ \t]&&[ \t]*|[|][|][ \t]*)[ \t]*input_(held|missing)[ \t]/)
      got[fn] = got[fn] " ?unread"
  }
  END { for (f in got) print f got[f] }' "$1" | LC_ALL=C sort | tr '\n' '+'
}
AG310_FUNCTIONS=$(ag310_functions "$SUITE_DIR/checks/library.sh")
# It reads shell as `shell_scan_awk` in the library does, so a `<<` in a quoted
# payload or in `(( ))` opens nothing, and a file that ends inside a quote or a
# heredoc is named: what follows an opener misread is not read, and until review
# round 1 of AG-310 that was silent, in 11 issue files at once. Names are read
# off code, off double- and single-quoted text, and off a heredoc whose
# delimiter is not quoted; a comment and a quoted heredoc read nothing. A `needs`
# line, an assignment and a call are read off code alone. An assignment makes a
# name the file's own only at column 0 and not in front of a command.
ag310_scan() {  # ag310_scan <check file> -- "read <name>", "build <function>" and "open <what>", a line each
  awk -v inputs="$AG310_INPUTS" -v functions="$AG310_FUNCTIONS" "$(shell_scan_awk)"'
    BEGIN {
      scan_reset()
      n = split(inputs, a, " "); for (i = 1; i <= n; i++) is[a[i]] = 1
      n = split(functions, a, "+")
      for (i = 1; i <= n; i++) if (a[i] != "") { f = a[i]; sub(/ .*/, "", f); r = a[i]; sub(/^[^ ]* /, "", r); reads[f] = r }
    }
    function use(name) { if (!(name in named) && !(name in mine) && !(name in said)) { said[name] = 1; print "read " name } }
    function names_in(text,   m) {
      while (match(text, /\$\{?[#!]?[A-Z][A-Z0-9_]+/)) {
        m = substr(text, RSTART, RLENGTH); sub(/^\$\{?[#!]?/, "", m); text = substr(text, RSTART + RLENGTH)
        if (m in is) use(m)
      }
    }
    in_body($0) { if (!body_quoted) names_in($0); next }
    {
      plain = (st == "C"); c = code($0)
      if (plain && c ~ /^needs([ \t]|$)/) { n = split(c, w, /[ \t]+/); for (i = 2; i <= n; i++) named[w[i]] = 1; next }
      names_in(substr($0, 1, length(c)))
      if (plain && match(c, /^[A-Z][A-Z0-9_]+\+?=/)) {
        m = substr(c, 1, RLENGTH); sub(/\+?=$/, "", m); rest = substr(c, RLENGTH + 1)
        if (rest ~ /^\$\(/ || rest ~ /^[^ \t]*[ \t]*([;&|].*)?$/) mine[m] = 1
      }
      t = c; done_to = 0
      while (match(t, /[A-Za-z_][A-Za-z0-9_]*/)) {
        w1 = substr(t, RSTART, RLENGTH)
        before = (RSTART > 1) ? substr(t, RSTART - 1, 1) : ""
        after = substr(t, RSTART + RLENGTH, 1)
        head = substr(c, 1, done_to + RSTART - 1)
        done_to += RSTART + RLENGTH - 1
        t = substr(t, RSTART + RLENGTH)
        if (before ~ /[A-Za-z0-9_$.\/-]/ || after ~ /[A-Za-z0-9_.=\/-]/) continue
        if (w1 ~ /^build_/) print "build " w1
        if (w1 in reads) {
          n = split(reads[w1], got, " ")
          # Given by an assignment in front of this call, on its line.
          for (i = 1; i <= n; i++) if ((got[i] in is) && head !~ (got[i] "=[^ \t]*[ \t]+$")) use(got[i])
        }
      }
    }
    END { if (scan_open() != "") print "open " scan_open() }' "$1"
}
ag310_undeclared() {  # ag310_undeclared <check file> -- each input read and not named before it, and what the file ends inside
  ag310_scan "$1" | sed -n 's/^read //p; s/^open /ends inside /p'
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
  if x; then every_hook "$d" l ls; fi
SETTINGS=mine
echo "$SETTINGS"
cat <<'X'
$LIB_LONG
X
[ -n "$d" ] && cap_dir h >/dev/null
READS
# AND THE SHAPES THAT MUST NOT CUT THE READ SHORT (review round 1 of AG-310):
# a `<<` inside a quoted payload and inside arithmetic, a delimiter that holds a
# digit and one written with a backslash, a heredoc that expands, and text
# after each. Every name below is read, and the one `needs` is inside a string.
cat > "$AG310/shapes.sh" <<'SHAPES'
x='cat <<EOF'
echo "$WT_GONE"
echo "sed <<'E'"
(( y = 1<<n ))
echo $((1<<n)) "$LIB_LONG"
cat <<'R181_EOF'
$MUT_LIST
R181_EOF
cat <<\Y
$MUT_ROWS
Y
cat <<-Z9
	$HK_BIN
	Z9
echo "$HK_PLUGIN"
z="
needs ENV_NOREPO
"
echo "$ENV_NOREPO"
  ENV_PLAIN=x
echo "$ENV_PLAIN"
XH_HOOKS=x some_command
echo "$XH_HOOKS"
y=$(
  cap_home h
)
SHAPES
cat > "$AG310/open.sh" <<'OPEN'
echo a
cat <<'NEVER'
echo "$WT_STALE"
OPEN
printf '%s\n' 'echo "unclosed' > "$AG310/open-quote.sh"
req AG-310.1
tok 'an input read before it is named, or through a function, is named by the derivation, and no other' \
  'WT_STALE STDERR_WRITE XH_HOOKS ' "$(ag310_undeclared "$AG310/reads.sh" | tr '\n' ' ')"
tok 'no quoted or arithmetic `<<`, and no delimiter of any shape, cuts the read short; only code names and assigns' \
  'WT_GONE LIB_LONG HK_BIN HK_PLUGIN ENV_NOREPO ENV_PLAIN XH_HOOKS ENV_GUARD_HOME SUITE_HOME ' \
  "$(ag310_undeclared "$AG310/shapes.sh" | tr '\n' ' ')"
tok 'a file that ends inside a heredoc, or inside a quote, is named as one not read to its end' \
  'ends inside a heredoc|ends inside a quote' \
  "$(ag310_undeclared "$AG310/open.sh" | tail -n 1)|$(ag310_undeclared "$AG310/open-quote.sh")"
# A hold the derivation cannot read is marked, so the literal below would differ.
cat > "$AG310/holds.sh" <<'HOLDS'
read_form() {
  input_held "${BASH_SOURCE[1]##*/}" GE
}
other_form() {
  input_held "$file" GE
}
short_form() {
  [ -n "$1" ] || input_missing other.sh GE 'is not set'
}
HOLDS
tok 'a hold written in another form is marked as one not read' \
  'other_form ?unread+read_form GE+short_form ?unread+' "$(ag310_functions "$AG310/holds.sh")"
present 'the inputs derived from the library hold those of the fixtures and the functions' \
  MUT_LIST "$AG310_INPUTS"
present 'and ENV_REPOS' ENV_REPOS "$AG310_INPUTS"
for f in SETTINGS MUT SUITE_HOME REAL_GIT; do
  present "and $f, whose line holds its kind too" "$f" "$AG310_INPUTS"
done
tok 'and the library functions are read with what each holds' \
  'arms STDERR_WRITE+cap_dir ON_MAIN WT_STALE PUSH_WT ON_DEV+cap_home ENV_GUARD_HOME SUITE_HOME+env_lifecycle GE+every_hook XH_HOOKS+farm_stub_gh FARM_STUB_SAYS+fn_writes STDERR_WRITE+library_under_a_second LIB_LONG+' \
  "$AG310_FUNCTIONS"
AG310_READ=
for f in "${SUITE_FILES[@]}"; do
  case ${f##*/} in GH-*.sh|AG-*.sh) AG310_READ="$AG310_READ ${f##*/}" ;; esac
done
present 'the issue files asked hold the one that wrote under /' GH-144.sh "$AG310_READ"
present 'and this one' AG-310.sh "$AG310_READ"
tok 'every issue file is read to its end, and names each shared input it reads, before it reads it' '' \
  "$(for f in "${SUITE_FILES[@]}"; do
       case ${f##*/} in
         GH-*.sh|AG-*.sh)
           ag310_undeclared "$f" | sed "s/^/${f##*/}: /" ;;
       esac
     done)"
# THE OTHER TWO CHECK FILES, FOR WHAT IS BUILT (review round 4). The unsplit
# file built its fixtures in its own text, and now has to name them: one it read
# first would be empty there, with `set -u` off and no run of it alone to
# compare, and a check over an empty list passes.
AG310_BUILT=$(sed -n '/^input_build() {/,/^}/s/^    \([A-Z_|][A-Z0-9_|]*\)).*/\1/p' "$SUITE_DIR/checks/library.sh" | tr '|\n' '  ')
ag310_built_unnamed() {  # ag310_built_unnamed <check file> -- each built input read before it is named, and what it ends inside
  ag310_undeclared "$1" | grep -xE "ends inside .*$(printf '|%s' $AG310_BUILT)"
}
present 'the built inputs hold the list of mutation rows' MUT_LIST "$AG310_BUILT"
cat > "$AG310/built.sh" <<'BUILT'
echo "$XH_HOOKS $MUT_LIST"
needs MUT_LIST MUT_ROWS
echo "$MUT_ROWS"
cat <<'NEVER'
BUILT
tok 'a built input read before it is named is named here, and so is a file not read to its end, and no prelude value' \
  'MUT_LIST ends inside a heredoc' "$(ag310_built_unnamed "$AG310/built.sh" | tr '\n' ' ' | sed 's/ $//')"
tok 'the unsplit and end-of-run files are read to their ends, and name every built input before they read it' '' \
  "$(for f in unsplit.sh end-of-run.sh; do ag310_built_unnamed "$SUITE_DIR/checks/$f" | sed "s/^/$f: /"; done)"
printf '%s\n' '[ -n "$x" ] && build_farm' 'x=$(build_farm)' 'if build_farm; then :; fi' '{ build_farm; }' \
  'x="$(build_farm)"' 'echo "build_farm"  # build_farm' > "$AG310/calls.sh"
tok 'a builder called anywhere on a line is read as a call, and its name in text or a comment is not' \
  '5' "$(ag310_scan "$AG310/calls.sh" | grep -c '^build build_farm$')"
tok 'and no file but the library calls a builder, which only needs does' '' \
  "$(for f in "${SUITE_FILES[@]}"; do
       [ "${f##*/}" = library.sh ] || ag310_scan "$f" | sed -n "s|^build |${f##*/}: |p"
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
ag310_missing in-subshell 'AG310_DIR=$(cap_dir no-work-on-stale-branch.sh)'
ag310_missing function 'STDERR_WRITE=' 'arms "$AG310_MADE" >/dev/null'
ag310_missing no-list 'unset XH_HOOKS' 'every_hook "$FIXTURES" label ls'
ag310_missing no-file 'SUITE_BUILT+="build_long_line "' 'LIB_LONG="$FIXTURES/nowhere"' 'needs LIB_LONG'
ag310_missing no-setting 'SETTINGS="$FIXTURES/nowhere"' 'needs SETTINGS'
ag310_missing no-program 'REAL_GIT="$FIXTURES/nowhere"' 'needs REAL_GIT'
ag310_missing not-runnable ': > "$FIXTURES/plain-file"' 'REAL_GIT="$FIXTURES/plain-file"' 'needs REAL_GIT'
ag310_missing file-outside 'SUITE_BUILT+="build_long_line "' 'LIB_LONG=/etc/hostname' 'needs LIB_LONG'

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
ag310_stopped no-file 'a fixture file that is not there' LIB_LONG 'names no file'
ag310_stopped no-setting 'a file that is not there' SETTINGS 'names no file'
ag310_stopped no-program 'a program that is not there' REAL_GIT 'names no program'
ag310_stopped not-runnable 'a program that cannot be run' REAL_GIT 'names no program'
ag310_stopped file-outside 'a fixture file outside the fixtures directory' LIB_LONG 'is not under the fixtures directory: /etc/hostname'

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
ag310_real real-repos GH-144.sh 'build_env_repos' 'ENV_REPOS='
ag310_real real-list GH-193.sh 'build_mut_list' 'MUT_LIST='
ag310_take real-repos
tok 'GH-144.sh with no environment fixtures stops, naming itself and ENV_REPOS' \
  'stopped' "$([ "$AG310_ST" != 0 ] && grep -qF 'check-hooks.sh: GH-144.sh needs ENV_REPOS, which is empty' <<< "$AG310_ERR" && echo stopped)"
lacks 'and it tried to make nothing: mkdir was never refused' "$AG310_ERR" 'mkdir'
ag310_take real-list
tok 'GH-193.sh with an empty list stops, naming itself and MUT_LIST' \
  'stopped' "$([ "$AG310_ST" != 0 ] && grep -qF 'check-hooks.sh: GH-193.sh needs MUT_LIST, which is empty' <<< "$AG310_ERR" && echo stopped)"

# AND ONE INPUT THAT ONLY HAS TO BE SET (review round 2). SUITE_HOME is the
# caller's HOME, which `cap_home` puts back and nothing is written under: held
# to naming a directory, it stopped the whole suite partway on a computer with
# no HOME, where the unsplit file had passed before.
ag310_home() {  # ag310_home <run> <env argument>... -- GH-2.sh names SUITE_HOME, in a run with that HOME
  local run=$1
  shift
  ag310_suite "$AG310/$run"
  ag310_file "$AG310/$run" GH-2.sh 'needs SUITE_HOME' ': > "$AG310_MADE"'
  env -u CHECK_HOOKS_DIR -u CHECK_HOOKS_RECORD "$@" AG310_MADE="$AG310/$run.made" \
    bash "$AG310/$run/check-hooks.sh" --only GH-2.sh > "$AG310/$run.out" 2> "$AG310/$run.err" < /dev/null &
  AG310_PID[$run]=$!
}
ag310_judged() {  # ag310_judged <run> <label> -- the run passed and the file went on past its needs
  ag310_take "$1"
  tok "$2" '0 made' "$AG310_ST $(ag310_made "$1")"
}
ag310_home home-unset -u HOME
ag310_home home-empty HOME=
ag310_home home-nowhere HOME="$AG310/no-such-home"
ag310_judged home-unset 'a file that names SUITE_HOME is judged in a run with no HOME'
ag310_judged home-empty 'and with an empty one'
ag310_judged home-nowhere 'and with one that names no directory'
ag310_missing no-suite-home 'unset SUITE_HOME' 'needs SUITE_HOME'
ag310_stopped no-suite-home 'the value itself unset' SUITE_HOME 'is not set'

# --- AG-310.3: set -u while a chosen issue file runs ---------------------------
ag310_suite "$AG310/unbound"
ag310_file "$AG310/unbound" GH-2.sh '( : "$AG310_NOT_SET_HERE" )' 'pass static %q and-it-went-on'
ag310_file "$AG310/unbound" GH-10.sh ': "${AG310_NOT_SET_HERE-read with a default}"'
ag310_suite "$AG310/unbound-main"
ag310_file "$AG310/unbound-main" GH-2.sh ': "$AG310_NOT_SET_HERE"' ': > "$AG310_MADE"'
ag310_suite "$AG310/unbound-unsplit"
ag310_file "$AG310/unbound-unsplit" unsplit.sh '( : "$AG310_NOT_SET_HERE" ) 2>/dev/null' ': "$AG310_NOT_SET_HERE"'
ag310_file "$AG310/unbound-unsplit" GH-2.sh
ag310_suite "$AG310/unbound-own"
ag310_file "$AG310/unbound-own" AG-1.sh '( : "$AG310_NOT_SET_HERE" )'
ag310_suite "$AG310/unbound-end"
ag310_file "$AG310/unbound-end" end-of-run.sh '( : "$AG310_NOT_SET_HERE" ) 2>/dev/null' ': "$AG310_NOT_SET_HERE"'
ag310_file "$AG310/unbound-end" GH-2.sh
ag310_suite "$AG310/unsearched"
ag310_file "$AG310/unsearched" GH-2.sh 'rm -f -- "$SUITE_STRICT_ERR"'
ag310_start unsearched "$AG310/unsearched" --only GH-2.sh
ag310_start own "$AG310/unbound-own" --only AG-1.sh
ag310_start not-end "$AG310/unbound-end" --only GH-2.sh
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
ag310_take unsearched
tok 'a file whose stderr cannot be searched afterwards fails the run' \
  'status 1: PARTIAL RUN FAILED: GH-2.sh end-of-run.sh' "status $AG310_ST: $(ag310_last)"
ag310_take own
tok 'and so does an AG- file, as a GH- one does' \
  'status 1: PARTIAL RUN FAILED: AG-1.sh end-of-run.sh' "status $AG310_ST: $(ag310_last)"
ag310_take not-end
tok 'the end-of-run file does not run under it' \
  'status 0: PARTIAL RUN PASSED: GH-2.sh end-of-run.sh' "status $AG310_ST: $(ag310_last)"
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
ag310_records() {  # ag310_records <folder> [<in the fixtures paths>] -- a whole record and the files alone, matching
  local d=$1 odd=${2-} f
  local w="/tmp/a$odd/tmp.WholeRun01" a="/elsewhere$odd/tmp.AloneRun02"
  rm -rf -- "$d"
  for f in unsplit.sh GH-2.sh AG-1.sh GH-279.sh end-of-run.sh; do ag310_part "$d/whole" "$f" "$w" 12; done
  ag310_head "$d/whole" "$w" unsplit.sh GH-2.sh AG-1.sh GH-279.sh end-of-run.sh
  for f in GH-2.sh AG-1.sh GH-279.sh; do
    ag310_part "$d/alone/$f" "$f" "$a" 845
    ag310_head "$d/alone/$f" "$a" "$f" end-of-run.sh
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
  '0 files-alone.sh: 3 issue files give the same results and declarations alone as in the whole run' \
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
ag310_red 'records that do not know their commit' 'the whole run: its record names no commit' \
  eval 'for c in whole/commit alone/*/commit; do echo unknown > "$c"; done'
ag310_red 'a file that recorded nothing on either side' 'GH-2.sh: recorded no result and no declaration' \
  eval 'for p in whole/GH-2.sh alone/GH-2.sh/GH-2.sh; do : > "$p/results"; : > "$p/declared"; done'
# RECORDS IT CANNOT READ, made so by a reader that fails and not by a file's
# mode: root reads a file of mode 000 all the same, and the row made that way was
# red under root (review round 2). An `awk` of this file's own fails on the side
# whose fixtures directory is named, as the script hands it that directory, and
# the `sed` after it succeeds on nothing: only `pipefail` is left to say so.
mkdir -p "$AG310/awk"
printf '%s\n' '#!/bin/sh' \
  'case ${FILES_ALONE_FIXTURES-} in *"$AG310_UNREAD"*) exit 2 ;; esac' \
  "exec $(printf %q "$(command -v awk)") \"\$@\"" > "$AG310/awk/awk"
chmod +x "$AG310/awk/awk"
[ -x "$AG310/awk/awk" ] || {
  echo "the AG-310 awk that fails on one side was not written; the checks against it prove nothing" >&2
  exit 1
}
ag310_unread() {  # ag310_unread <folder name of the side> -- the comparison, where that side cannot be read
  ag310_records "$AG310/cmp"
  PATH="$AG310/awk:$PATH" AG310_UNREAD=$1 ag310_compare "$AG310/cmp"
}
tok 'with that awk and neither side named, the comparison is green' '0' "$(ag310_unread NeitherSide | cut -c1)"
AG310_UNREAD_ALONE=$(ag310_unread AloneRun)
holds 'records it cannot read of a file alone are red, and said so' "$AG310_UNREAD_ALONE" \
  'GH-2.sh: its results alone could not be read'
tok 'and the command says it failed' '1' "${AG310_UNREAD_ALONE%% *}"
holds 'and so are the whole run'"'"'s' "$(ag310_unread WholeRun)" "GH-2.sh: the whole run's results could not be read"
# A temporary path that holds what a pattern reads as its own: `sed` failed on
# it, both sides came out empty, and empty equals empty.
ag310_records "$AG310/cmp" '(b+c){x}|d?.[e]*^f$'
sed -i '2s/second/other/' "$AG310/cmp/alone/GH-2.sh/GH-2.sh/results"
tok 'a changed label is red where the temporary path holds what a pattern would read' \
  '1 GH-2.sh: its results alone differ (< whole run, > alone):' "$(ag310_compare "$AG310/cmp" | head -n 1)"
ag310_records "$AG310/cmp" '(b+c){x}|d?.[e]*^f$'
tok 'and with that path the same records are the same' '0' "$(ag310_compare "$AG310/cmp" | cut -c1)"
# What a partial run names as left out may be missing, and that alone: the one
# pair the script holds, which no record can add to (AG-310.7).
AG310_MARKS_LABEL="this run marked the unsplit file's two blocks of verdict fixtures, each begun and ended"
AG310_PAIR="GH-279.sh"$'\t'"$AG310_MARKS_LABEL"
ag310_marks() {  # ag310_marks <folder> <what the file alone names> -- the marks row in the whole run and not in it alone
  ag310_records "$1"
  printf 'GH-279.3\tstatic\tok\t%s\n' "$AG310_MARKS_LABEL" >> "$1/whole/GH-279.sh/results"
  printf '%s\n' "$2" > "$1/alone/GH-279.sh/left-out"
}
ag310_marks "$AG310/cmp" "$AG310_PAIR"
tok 'the row a partial run names as left out of GH-279.sh may be missing' '0' "$(ag310_compare "$AG310/cmp" | cut -c1)"
ag310_marks "$AG310/cmp" ''
holds 'missing and not named, it is red' "$(ag310_compare "$AG310/cmp")" 'GH-279.sh: its results alone differ'
# ANY OTHER PAIR, however it came to be written down: a second pair added to a
# `left_out` line, or a file that writes the record itself (review round 1).
ag310_records "$AG310/cmp"
sed -i 2d "$AG310/cmp/alone/GH-2.sh/GH-2.sh/results"
printf 'GH-2.sh\ta second row\n' > "$AG310/cmp/alone/GH-2.sh/left-out"
AG310_OTHER=$(ag310_compare "$AG310/cmp")
holds 'a pair the script does not hold is refused, naming it' "$AG310_OTHER" \
  'GH-2.sh: a partial run of it names as left out what may not be: GH-2.sh'
holds 'and excuses no row' "$AG310_OTHER" 'GH-2.sh: its results alone differ'
ag310_marks "$AG310/cmp" "$AG310_PAIR"$'\n'"GH-2.sh"$'\t'"a second row"
holds 'and so is a second pair beside the one it holds' "$(ag310_compare "$AG310/cmp")" \
  'GH-279.sh: a partial run of it names as left out what may not be: GH-2.sh'
ag310_marks "$AG310/cmp" "$AG310_PAIR"
printf 'GH-279.3\tstatic\tok\t%s\n' "$AG310_MARKS_LABEL" >> "$AG310/cmp/alone/GH-279.sh/GH-279.sh/results"
holds 'a row named left out that was recorded all the same is red' "$(ag310_compare "$AG310/cmp")" \
  'GH-279.sh: its results alone differ'

# A stub suite is given a commit of its own: records that name none cannot be
# compared.
ag310_repo() {  # ag310_repo <folder> -- a repository with one commit over it
  git init -q "$1" && git -C "$1" add -A && git -C "$1" $GE commit -q -m stub || {
    echo "the AG-310 stub suite at $1 was not committed; the checks against it prove nothing" >&2
    exit 1
  }
}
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
ag310_repo "$AG310/alone-same"
ag310_repo "$AG310/alone-differs"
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
# A whole run that fails where every file alone passes and agrees: only the
# command's last test is left to say so.
ag310_suite "$AG310/whole-red"
ag310_file "$AG310/whole-red" end-of-run.sh '[ -n "$SUITE_PARTIAL" ] || fail static "only the whole run fails"'
ag310_file "$AG310/whole-red" GH-2.sh
ag310_repo "$AG310/whole-red"
AG310_WHOLE_RED=$(ag310_all "$AG310/whole-red")
holds 'a whole run that fails, over files that agree alone, compares green' "$AG310_WHOLE_RED" \
  'files-alone.sh: 1 issue files give the same results and declarations alone as in the whole run'
holds 'and the command still exits 1' "$AG310_WHOLE_RED" 'status 1'
mkdir -p "$AG310/not-empty"
: > "$AG310/not-empty/left-over"
AG310_NOT_EMPTY=$(env -u CHECK_HOOKS_DIR -u CHECK_HOOKS_RECORD FILES_ALONE_SUITE="$AG310/alone-same" \
  bash "$AG310_SH" run "$AG310/not-empty" < /dev/null 2>&1; printf ' status %s' "$?")
tok '`run` refuses a folder that holds something, and runs nothing' \
  "files-alone.sh: $AG310/not-empty is not an empty directory this run can write
 status 1" "$AG310_NOT_EMPTY"
holds 'one with a new dependency is red, naming the file' "$AG310_DIFFERS" 'GH-2.sh: its results alone differ'
holds 'and the two labels' "$AG310_DIFFERS" 'it reads nothing'
holds 'and the command exits 1' "$AG310_DIFFERS" 'status 1'

# --- AG-310.7: the one row left out of an issue file --------------------------
req AG-310.7
written 'the end-of-run file names the row by its label' "$SUITE_DIR/checks/end-of-run.sh" \
  "GH-279.sh \"$AG310_MARKS_LABEL\""
tok 'and the comparison lets that pair be missing, and holds no other' \
  "$AG310_PAIR" "$(bash "$AG310_SH" left-out)"
holds 'and GH-279.sh records it under that label' \
  "$(sed -n "s/^tok '\(this run marked.*\)' \\\\\$/\1/p" "$SUITE_DIR/checks/GH-279.sh" | sed "s/'\"'\"'/'/g")" \
  "$AG310_MARKS_LABEL"
holds 'and asks it only where the run is not partial' \
  "$(sed -n '/^if \[ -z "\$SUITE_PARTIAL" \]; then$/,/^fi$/p' "$SUITE_DIR/checks/GH-279.sh")" \
  'this run marked the unsplit file'
tok 'the registry read holds a row that names GH-279.1, so an empty answer below is an answer' \
  'tokeniser-sources-non-zero' \
  "$(awk -F'%' '{ n = split($4, ids, " "); for (i = 1; i <= n; i++) if (ids[i] == "GH-279.1") print $1 }' <<< "$MUT_ROWS" | head -n 1)"
tok 'no mutation row names GH-279.3, so none rests on a row a partial run leaves out' '' \
  "$(awk -F'%' '{ n = split($4, ids, " "); for (i = 1; i <= n; i++) if (ids[i] == "GH-279.3") print $1 }' <<< "$MUT_ROWS")"

sourced_to_end
