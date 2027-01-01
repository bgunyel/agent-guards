#!/bin/bash
# EVERY ISSUE FILE ALONE, AGAINST THE WHOLE RUN (AG-310). An issue file of
# hooks/checks/ that reads what another file set is green in the whole suite,
# where the other one ran first, and not under `--only`. This runs each issue
# file alone and compares what it recorded with what the same file recorded in
# the whole run, so that a new dependency turns a pull request red.
#
#   files-alone.sh
#       on a computer: the whole suite, then every issue file alone, then the
#       comparison. It takes about twice the whole suite's time.
#   files-alone.sh run <dir>
#       every issue file alone, one after another, a record of each under
#       <dir>, which has to be empty or not there.
#   files-alone.sh compare <whole> <alone>
#       <whole> is the record a whole run wrote under CHECK_HOOKS_RECORD, and
#       <alone> the directory `run` wrote.
#   files-alone.sh left-out
#       prints the rows a partial run may leave out of an issue file.
#
# Exit status: 0 where every run finished and nothing differs, 1 where one
# did not or something does, 64 for a usage error.
#
# WHAT IS COMPARED, per issue file: every result -- requirement, direction, ok
# or FAIL, and label, in order -- every declaration, and every shape and
# variants pin. Times and temporary paths are not: see `plain`. A row of
# LEFT_OUT, where the partial run says it left it out, may be missing, and
# nothing else may. The end-of-run file's own results are not compared, since a partial
# run asks fewer of them; that its run passed is.
#
# FILES_ALONE_SUITE names another directory holding check-hooks.sh and checks/,
# which the fixtures of hooks/checks/AG-310.sh use.
set -u -o pipefail
USAGE='usage: files-alone.sh [run <dir> | compare <whole record> <records of the files alone> | left-out]'
# THE ONE ROW A PARTIAL RUN MAY LEAVE OUT OF AN ISSUE FILE, `<file> TAB <label>`
# a line: GH-279.3's, which asks about the whole run. The list a record names is
# written by the run being judged, so it is held to this one, and a row excused
# by a second pair, or by a file writing the record itself, is red (AG-310.7).
LEFT_OUT=$'GH-279.sh\tthis run marked the unsplit file\'s two blocks of verdict fixtures, each begun and ended'
SUITE=${FILES_ALONE_SUITE:-$(cd -- "$(dirname -- "$0")/../../hooks" && pwd)}

issue_files() {  # issue_files -- the issue files the driver would source, a name a line
  local f
  for f in "$SUITE"/checks/GH-*.sh "$SUITE"/checks/AG-*.sh; do
    [[ -f $f && ${f##*/} =~ ^(GH|AG)-[1-9][0-9]*\.sh$ ]] && printf '%s\n' "${f##*/}"
  done
}

run_alone() {  # run_alone <dir>
  local out=$1 f started status bad=0 names
  mkdir -p -- "$out" && [ -z "$(ls -A -- "$out")" ] || {
    echo "files-alone.sh: $out is not an empty directory this run can write" >&2
    return 1
  }
  out=$(cd -- "$out" && pwd) || return 1
  names=$(issue_files)
  [ -n "$names" ] || { echo "files-alone.sh: no issue file under $SUITE/checks" >&2; return 1; }
  for f in $names; do
    started=$(date +%s)
    CHECK_HOOKS_RECORD="$out/$f" bash "$SUITE/check-hooks.sh" --only "$f" > "$out/$f.log" 2>&1 < /dev/null
    status=$?
    printf '%s: exit %s, %s s\n' "$f" "$status" "$(( $(date +%s) - started ))"
    if [ "$status" != 0 ]; then
      bad=1
      # The rows that failed and what was said on the way out, so that the log
      # of a job says why without the artifact.
      grep -A5 -E '^  FAIL |^check-hooks\.sh: |unbound variable' "$out/$f.log" | head -n 40 | sed 's/^/    /'
    fi
  done
  return "$bad"
}

# A RECORD'S TEXT WITH WHAT EVERY RUN MAKES ANEW TAKEN OUT: the run's own
# fixtures directory, any other directory `mktemp -d` named, and a duration in
# milliseconds or seconds. The fixtures directory is taken out as text and never
# as a pattern: it is under $TMPDIR, and a `(` there once made `sed` fail, and
# two empty sides compare equal.
plain() {  # plain <fixtures directory> -- stdin, made comparable
  FILES_ALONE_FIXTURES=$1 awk '
    BEGIN { f = ENVIRON["FILES_ALONE_FIXTURES"] }
    {
      line = $0; out = ""
      while (f != "" && (i = index(line, f)) > 0) { out = out substr(line, 1, i - 1) "<fixtures>"; line = substr(line, i + length(f)) }
      print out line
    }' | sed -E \
    -e 's#(/[^ /|"'"'"'=:]+)*/tmp\.[A-Za-z0-9]{10}#<tmp>#g' \
    -e 's#(^|[^A-Za-z0-9_.-])[0-9]+([.,][0-9]+)? ?(ms|s)($|[^A-Za-z0-9_])#\1<time>\4#g'
}

red() {  # red <line>... -- a difference, said and counted
  printf '%s\n' "$@"
  RED=1
}

compare() {  # compare <whole> <alone>
  local whole=$1 alone=$2 f r names got want left commit status part
  RED=0
  for part in status files fixtures commit; do
    [ -s "$whole/$part" ] || {
      red "the whole run: no $part in its record at $whole, so there is no record of it or it did not finish"
    }
  done
  [ "$RED" = 0 ] || return 1
  commit=$(< "$whole/commit")
  [ "$commit" != unknown ] || { red "the whole run: its record names no commit, so nothing shows the records are of one tree"; return 1; }
  names=$(grep -vxE 'unsplit\.sh|end-of-run\.sh' "$whole/files")
  [ -n "$names" ] || { red "the whole run: its record lists no issue file"; return 1; }
  for r in "$alone"/*/; do
    [ -d "$r" ] || continue
    r=${r%/}
    grep -qxF -- "${r##*/}" <<< "$names" \
      || red "${r##*/}: recorded alone, and not in the record of the whole run"
  done
  for f in $names; do
    r=$alone/$f
    if [ ! -s "$r/status" ]; then
      red "$f: no record of a finished run of it alone"
      continue
    fi
    status=$(< "$r/status")
    [ "$status" = 0 ] || red "$f: its run alone failed, with exit status $status"
    [ "$(cat -- "$r/commit" 2>/dev/null)" = "$commit" ] \
      || red "$f: run alone at commit $(cat -- "$r/commit" 2>/dev/null), and the whole run at $commit"
    got=
    for part in results declared pins; do
      [ -f "$r/$f/$part" ] || got="$got $part"
      [ -f "$whole/$f/$part" ] || got="$got $part (of the whole run)"
    done
    [ -z "$got" ] || { red "$f: missing from the records:$got"; continue; }
    [ -s "$whole/$f/results" ] || [ -s "$whole/$f/declared" ] \
      || red "$f: recorded no result and no declaration in the whole run, so nothing was compared"
    # What the file alone names as left out, held to LEFT_OUT.
    left=
    if [ -f "$r/left-out" ]; then
      left=$(grep -xF -f <(printf '%s\n' "$LEFT_OUT") -- "$r/left-out")
      got=$(grep -vxF -f <(printf '%s\n' "$LEFT_OUT") -- "$r/left-out")
      [ -z "$got" ] || red "$f: a partial run of it names as left out what may not be: $got"
    fi
    # The whole run's rows, without one for each of those that names this file.
    want=$(awk -F'\t' -v file="$f" '
      FILENAME != "-" { if ($1 == file) out[$2]++; next }
      out[$4] > 0 { out[$4]--; next }
      { print }' <(printf '%s\n' "$left") - < "$whole/$f/results" | plain "$(< "$whole/fixtures")") \
      || { red "$f: the whole run's results could not be read"; continue; }
    got=$(plain "$(cat -- "$r/fixtures" 2>/dev/null)" < "$r/$f/results") \
      || { red "$f: its results alone could not be read"; continue; }
    [ "$want" = "$got" ] || red "$f: its results alone differ (< whole run, > alone):" \
      "$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") | grep '^[<>]' | head -n 40)"
    for part in declared pins; do
      cmp -s -- "$whole/$f/$part" "$r/$f/$part" || red "$f: its ${part/declared/declarations} alone differ (< whole run, > alone):" \
        "$(diff <(tr '\0' '\n' < "$whole/$f/$part") <(tr '\0' '\n' < "$r/$f/$part") | grep '^[<>]' | head -n 20)"
    done
  done
  [ "$RED" = 0 ] || return 1
  printf 'files-alone.sh: %s issue files give the same results and declarations alone as in the whole run\n' \
    "$(grep -c . <<< "$names")"
}

case ${1-} in
  left-out)
    [ "$#" = 1 ] || { echo "$USAGE" >&2; exit 64; }
    printf '%s\n' "$LEFT_OUT" ;;
  run)
    [ "$#" = 2 ] || { echo "$USAGE" >&2; exit 64; }
    run_alone "$2" ;;
  compare)
    [ "$#" = 3 ] || { echo "$USAGE" >&2; exit 64; }
    compare "$2" "$3" ;;
  '')
    [ "$#" = 0 ] || { echo "$USAGE" >&2; exit 64; }
    work=$(mktemp -d) || exit 1
    echo "the whole suite, its record and log under $work"
    CHECK_HOOKS_RECORD="$work/whole" bash "$SUITE/check-hooks.sh" > "$work/whole.log" 2>&1 < /dev/null
    whole_status=$?
    echo "the whole suite exited $whole_status"
    echo "every issue file alone, under $work/alone"
    run_alone "$work/alone"
    alone_status=$?
    compare "$work/whole" "$work/alone"
    compare_status=$?
    [ "$whole_status$alone_status$compare_status" = 000 ] ;;
  *)
    echo "$USAGE" >&2
    exit 64 ;;
esac
