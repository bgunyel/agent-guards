#!/bin/bash
# THE ISSUE FILE OF AG-15: the version check reads pyproject.toml too, so the
# versioning rule can be held in a repository that is a Python package or tool
# (ai-common, text-to-sql-eval), or both a tool and a plugin
# (supply-chain-guards), through the reusable version-check.yml.
#
# WHAT IS DRIVEN is check-version.sh, against fixture repositories like
# AG-13's, holding a pyproject.toml, a .claude-plugin/, or both. The reusable
# workflow itself is exercised in CI: version.yml calls it on every pull
# request into main.

section "=== issue AG-15: the version check reads a Python project's version from pyproject.toml ==="

requirement AG-15.1 <<'REQ'
- text: `check-version.sh` reads the version from pyproject.toml's
  `[project]` table when there is one: its `name` and a static `version`
  of the form x.y.z, as a string in double or single quotes, read between
  the `[project]` header and the next table's, so a key of another table
  is never read. With no plugin.json, that name and version are the
  repository's, and the release tags are `<name>--vx.y.z` with the name
  as written. A pyproject.toml without a `[project]` table is no version
  source. A `[project]` with no name, a version that is dynamic, or a
  version that is not x.y.z is a FAIL row; neither plugin.json nor a
  `[project]` table is a FAIL row.
- from: AG-15
- kind: defect-permitting
- status: active
- direction: static: it drives check-version.sh against fixture
  repositories and reads its rows
- note: pyproject.toml is read with awk, not parsed as TOML; a static name
  and version in `[project]` are all the check needs, and a form it does
  not read (a multi-line string, say) FAILs as a missing or malformed
  version rather than passing.
REQ
requirement AG-15.2 <<'REQ'
- text: When a repository has both a plugin.json and a pyproject.toml with
  a `[project]` table, `check-version.sh` passes it only when the two give
  one name, compared as Python normalises a project name (case, and runs of
  `-`, `_` and `.` alike), and the same version string; either difference
  is a FAIL row. The release tags then take plugin.json's name.
- from: AG-15
- kind: defect-permitting
- status: active
- direction: static: it drives check-version.sh against fixture
  repositories and reads its rows
- note: One release, one version, one tag: a tool installed from the tag
  and the plugin installed from the marketplace must not disagree about
  which release they are.
REQ
shape_pin 'AG-15.1:static AG-15.2:static'

AG15="$FIXTURES/ag15"
mkdir -p "$AG15"
# A git repository holding the pyproject.toml given (from stdin; none when
# stdin is empty), with a plugin.json and marketplace.json for the plugin
# name given unless it is '-', committed, with the tags given.
ag15_repo() {  # ag15_repo <dir> <plugin name|-> <plugin version> [tag ...] <<< pyproject
  local d="$AG15/$1" pn=$2 pv=$3 t py
  shift 3
  rm -rf -- "$d"
  mkdir -p "$d"
  py=$(cat)
  [ -n "$py" ] && printf '%s\n' "$py" > "$d/pyproject.toml"
  if [ "$pn" != - ]; then
    mkdir -p "$d/.claude-plugin"
    printf '{"name": "%s", "version": "%s"}\n' "$pn" "$pv" > "$d/.claude-plugin/plugin.json"
    printf '{"name": "%s", "plugins": [{"name": "%s", "source": "./"}]}\n' "$pn" "$pn" \
      > "$d/.claude-plugin/marketplace.json"
  fi
  git -C "$d" init -q -b main
  git -C "$d" add -A
  git -C "$d" -c user.name=fixture -c user.email=fixture@example.invalid \
    commit -q --allow-empty -m fixture
  for t in "$@"; do git -C "$d" tag "$t"; done
}
ag15_run() {  # ag15_run <dir>: what the check printed, its path taken out, and its status
  local out st
  out=$(bash "$HOOKS/tools/check-version.sh" "$AG15/$1" 2>&1); st=$?
  printf '%s\nexit %s' "${out//"$AG15/$1"/<repo>}" "$st"
}
ag15_fails() {  # ag15_fails <dir>: the FAIL rows alone and the status, joined by |
  ag15_run "$1" | sed -n -e 's/^FAIL  //p' -e '/^exit /p' | paste -sd '|' -
}

req AG-15.1
# The [project] pattern goes to awk through -v, which processes escapes
# first: gawk turned \[ into a plain [, making [project] a set of letters,
# while mawk kept the backslash. The suite runs under whichever awk the
# machine has (mawk here, gawk in CI), so the pattern is held to the one
# spelling every awk reads alike: no backslash at all.
tok 'the [project] pattern carries no backslash, which an awk -v value may drop' \
  "^[[:space:]]*[[]project[]][[:space:]]*(#.*)?\$|0" \
  "$(sed -n "s/^PROJECT_HEADER='\(.*\)'\$/\1/p" "$HOOKS/tools/check-version.sh")|$(grep '^PROJECT_HEADER=' "$HOOKS/tools/check-version.sh" | tr -cd '\\' | wc -c)"
ag15_repo py-first - - <<'PY'
[project]
name = "ai-common"
version = "0.1.0"
PY
tok 'pyproject.toml alone: its name and version, and the first release' \
'ok    pyproject.toml: ai-common 0.1.0
note  no release tag ai-common--vx.y.z yet: 0.1.0 is the first release
version check of <repo>: 1 ok, 0 FAIL
exit 0' "$(ag15_run py-first)"
ag15_repo py-step - - ai-common--v0.1.0 <<'PY'
[project]
name = "ai-common"
version = "0.1.1"
PY
tok 'pyproject.toml alone: its tags are <name>--vx.y.z, one step held' \
'ok    pyproject.toml: ai-common 0.1.1
ok    0.1.1 is one step above the latest release, ai-common--v0.1.0: z raised
version check of <repo>: 2 ok, 0 FAIL
exit 0' "$(ag15_run py-step)"
ag15_repo py-released - - ai-common--v0.1.0 <<'PY'
[project]
name = "ai-common"
version = "0.1.0"
PY
tok 'pyproject.toml alone: a released version FAILs as plugin.json'"'"'s does' \
  '0.1.0 is already released as ai-common--v0.1.0: raise the version|exit 1' "$(ag15_fails py-released)"
ag15_repo py-quotes - - <<'PY'
[project]  # the package
  name='single-quoted'
  version = '2.3.4'   # comment
PY
tok 'single quotes, indentation, and comments after the header and the value are read' \
  'ok    pyproject.toml: single-quoted 2.3.4' "$(ag15_run py-quotes | head -n 1)"
ag15_repo py-other-tables - - <<'PY'
[tool.poetry]
name = "not-this"
version = "9.9.9"

[project]
description = "the one"
name = "this-one"
version = "0.3.0"

[project.urls]
version = "8.8.8"

[tool.other]
name = "nor-this"
PY
tok 'keys of other tables, before [project] and after it, are not read' \
  'ok    pyproject.toml: this-one 0.3.0' "$(ag15_run py-other-tables | head -n 1)"
ag15_repo py-later-version - - <<'PY'
[project]
name = "late"

[tool.x]
version = "1.0.0"
PY
tok 'a version only in a later table is no version: FAIL' \
  "pyproject.toml's version \"\" is not x.y.z|exit 1" "$(ag15_fails py-later-version)"
ag15_repo py-dynamic - - <<'PY'
[project]
name = "built"
dynamic = ["version"]
PY
tok 'a dynamic version FAILs, saying why' \
  "pyproject.toml's version is dynamic, set when the package is built, so it cannot be read here: give [project] a static version|exit 1" \
  "$(ag15_fails py-dynamic)"
ag15_repo py-dynamic-lines - - <<'PY'
[project]
name = "built"
dynamic = [
  "readme",
  'version',
]
PY
tok 'a dynamic version over several lines FAILs too' \
  "pyproject.toml's version is dynamic, set when the package is built, so it cannot be read here: give [project] a static version|exit 1" \
  "$(ag15_fails py-dynamic-lines)"
ag15_repo py-no-name - - <<'PY'
[project]
version = "0.1.0"
PY
tok 'a [project] without a name FAILs' "pyproject.toml's [project] gives no name|exit 1" "$(ag15_fails py-no-name)"
ag15_repo py-empty-name - - <<'PY'
[project]
name = ""
version = "0.1.0"
PY
tok 'an empty name FAILs' "pyproject.toml's [project] gives no name|exit 1" "$(ag15_fails py-empty-name)"
for v in '"0.1"' '"1.0.0rc1"' '"v1.0.0"' '"01.0.0"' '1' '["1.0.0"]'; do
  ag15_repo "py-version-$v" - - <<PY
[project]
name = "odd"
version = $v
PY
  want=${v//\"/}
  case "$v" in \"*) ;; *) want='' ;; esac
  tok "a version $v is not x.y.z: FAIL" \
    "pyproject.toml's version \"$want\" is not x.y.z|exit 1" "$(ag15_fails "py-version-$v")"
done
ag15_repo py-tools-only - - <<'PY'
[tool.ruff]
line-length = 100
PY
tok 'a pyproject.toml with no [project] table, and no plugin.json: no version to check' \
  'neither .claude-plugin/plugin.json nor a pyproject.toml with a [project] table is there, so there is no version to check|exit 1' \
  "$(ag15_fails py-tools-only)"
ag15_repo plugin-and-tools agent-guards 0.1.1 agent-guards--v0.1.0 <<'PY'
[tool.ruff]
line-length = 100
PY
tok 'beside a plugin.json, a pyproject.toml with no [project] table is not read' \
'ok    plugin.json: agent-guards 0.1.1
ok    marketplace.json lists agent-guards and does not contradict its version
ok    0.1.1 is one step above the latest release, agent-guards--v0.1.0: z raised
version check of <repo>: 3 ok, 0 FAIL
exit 0' "$(ag15_run plugin-and-tools)"
ag15_repo nothing - - </dev/null
tok 'neither file: one FAIL' \
  'neither .claude-plugin/plugin.json nor a pyproject.toml with a [project] table is there, so there is no version to check|exit 1' \
  "$(ag15_fails nothing)"

req AG-15.2
ag15_repo both supply-chain-guards 0.1.1 supply-chain-guards--v0.1.0 <<'PY'
[project]
name = "supply-chain-guards"
version = "0.1.1"
PY
tok 'both, agreeing: a row each, a row that they agree, and the step' \
'ok    plugin.json: supply-chain-guards 0.1.1
ok    marketplace.json lists supply-chain-guards and does not contradict its version
ok    pyproject.toml: supply-chain-guards 0.1.1
ok    pyproject.toml and plugin.json agree: supply-chain-guards 0.1.1
ok    0.1.1 is one step above the latest release, supply-chain-guards--v0.1.0: z raised
version check of <repo>: 5 ok, 0 FAIL
exit 0' "$(ag15_run both)"
ag15_repo both-versions supply-chain-guards 0.1.1 supply-chain-guards--v0.1.0 <<'PY'
[project]
name = "supply-chain-guards"
version = "0.1.0"
PY
tok 'both, with two versions: FAIL' \
  'pyproject.toml gives version 0.1.0, and plugin.json 0.1.1: one release has one version|exit 1' \
  "$(ag15_fails both-versions)"
ag15_repo both-names supply-chain-guards 0.1.1 supply-chain-guards--v0.1.0 <<'PY'
[project]
name = "supply-chain-tools"
version = "0.1.1"
PY
tok 'both, with two names: FAIL' \
  'pyproject.toml names supply-chain-tools, and plugin.json supply-chain-guards: one release is tagged under one name|exit 1' \
  "$(ag15_fails both-names)"
ag15_repo both-spellings supply-chain-guards 0.1.1 supply-chain-guards--v0.1.0 <<'PY'
[project]
name = "Supply_Chain.guards"
version = "0.1.1"
PY
tok 'both, one name spelt two ways: they agree, and the tag takes plugin.json'"'"'s name' \
  'ok    pyproject.toml and plugin.json agree: supply-chain-guards 0.1.1|ok    0.1.1 is one step above the latest release, supply-chain-guards--v0.1.0: z raised|exit 0' \
  "$(ag15_run both-spellings | grep -e 'agree' -e 'step above' -e '^exit ' | paste -sd '|' -)"
sourced_to_end
