#!/bin/bash
# THE ISSUE FILE OF AG-13: the version check, check-version.sh, which answers
# whether a merge into `main` raises the plugin's version by exactly one step.
#
# Why: every dev-NN merge into `main` is a release (decided 2026-12-03). The
# whole repository is the plugin, and installed copies are cached by version,
# so a merge that keeps the version ships different code under the old number
# and never reaches the copies already installed. The rule itself is the
# header of check-version.sh.
#
# WHAT IS DRIVEN is check-version.sh, against fixture repositories: a git
# repository holding a .claude-plugin/ like agent-guards' own, with the
# version and the release tags each case needs.

section "=== issue AG-13: the version check holds every merge into main to one step above the latest release ==="

requirement AG-13.1 <<'REQ'
- text: `tools/check-version.sh <repository>` requires
  `.claude-plugin/plugin.json`, when it is there (since AG-15 the version
  may be in pyproject.toml instead, or in both), to be one JSON object with a `name` and a
  `version` of the form x.y.z (digits, no leading zero), and, when
  `.claude-plugin/marketplace.json` is there, that it lists the plugin by
  that name once and gives it no other version. It reads the release tags
  from the repository's git, and a directory that is not a git repository,
  or a shallow clone, is a FAIL row rather than a first release. It exits 0
  when no row FAILs, 1 when one does, and 2, with a usage line, when it is
  not given one directory.
- from: AG-13
- kind: defect-permitting
- status: active
- direction: static: it drives check-version.sh against fixture
  repositories and reads its rows
- note: A shallow clone FAILs because a missing tag would make every version
  look like a first release, and the check would pass a merge that does not
  raise the version.
REQ
requirement AG-13.2 <<'REQ'
- text: `check-version.sh` compares the version with the highest release tag
  `<name>--vx.y.z` in the repository and passes it only when it is one step
  above: the next z, the next y with z zero, or the next x with y and z
  zero. A version already released, a lower one, one more than a step up,
  or one that raises a part without zeroing those to its right is a FAIL row
  naming the three versions allowed. A tag under the prefix that is not
  x.y.z is a `note` row and is left out. With no release tag, any x.y.z is
  a `note` row saying it is the first release, and no FAIL.
- from: AG-13
- kind: defect-permitting
- status: active
- direction: static: it drives check-version.sh against fixture
  repositories and reads its rows
- note: Which of the three steps a merge takes is a person's judgment (z:
  nothing can stop working for a user; y: something may; x: the promise of
  stability). The check holds only that it is one of them.
REQ
shape_pin 'AG-13.1:static AG-13.2:static'

AG13="$FIXTURES/ag13"
mkdir -p "$AG13"
# A git repository with agent-guards' .claude-plugin/ at the version given,
# committed, so that a clone of it carries the files, and the tags given on
# its one commit.
ag13_repo() {  # ag13_repo <name> <version> [tag ...]
  local d="$AG13/$1" v=$2 t
  shift 2
  rm -rf -- "$d"
  mkdir -p "$d/.claude-plugin"
  printf '{\n  "name": "agent-guards",\n  "version": "%s"\n}\n' "$v" > "$d/.claude-plugin/plugin.json"
  printf '{\n  "name": "agent-guards",\n  "plugins": [{"name": "agent-guards", "source": "./"}]\n}\n' \
    > "$d/.claude-plugin/marketplace.json"
  git -C "$d" init -q -b main
  git -C "$d" add .claude-plugin
  git -C "$d" -c user.name=fixture -c user.email=fixture@example.invalid \
    commit -q -m fixture
  for t in "$@"; do git -C "$d" tag "$t"; done
}
# What the check printed, with the fixture's path taken out, and its status.
ag13_run() {  # ag13_run <repository>
  local out st
  out=$(bash "$HOOKS/tools/check-version.sh" "$1" 2>&1); st=$?
  printf '%s\nexit %s' "${out//"$1"/<repo>}" "$st"
}
# The FAIL rows alone and the status, joined by |.
ag13_fails() {  # ag13_fails <repository>
  ag13_run "$1" | sed -n -e 's/^FAIL  //p' -e '/^exit /p' | paste -sd '|' -
}

req AG-13.1
ag13_repo good 0.1.1 agent-guards--v0.1.0
tok 'one step above the release: every row ok, exit 0' \
'ok    plugin.json: agent-guards 0.1.1
ok    marketplace.json lists agent-guards and does not contradict its version
ok    0.1.1 is one step above the latest release, agent-guards--v0.1.0: z raised
version check of <repo>: 3 ok, 0 FAIL
exit 0' "$(ag13_run "$AG13/good")"
ag13_repo no-plugin 0.1.1 agent-guards--v0.1.0
rm "$AG13/no-plugin/.claude-plugin/plugin.json"
tok 'no plugin.json, and no pyproject.toml, is one FAIL' \
  'neither .claude-plugin/plugin.json nor a pyproject.toml with a [project] table is there, so there is no version to check|exit 1' "$(ag13_fails "$AG13/no-plugin")"
ag13_repo two-values 0.1.1 agent-guards--v0.1.0
printf '{}\n{}\n' > "$AG13/two-values/.claude-plugin/plugin.json"
tok 'a plugin.json of two JSON values is one FAIL' \
  '.claude-plugin/plugin.json is not one JSON object|exit 1' "$(ag13_fails "$AG13/two-values")"
ag13_repo no-name 0.1.1 agent-guards--v0.1.0
printf '{"version": "0.1.1"}\n' > "$AG13/no-name/.claude-plugin/plugin.json"
tok 'a plugin.json without a name is one FAIL' \
  'plugin.json gives no name|exit 1' "$(ag13_fails "$AG13/no-name")"
for v in 0.1 0.1.1.0 v0.1.1 01.1.1 0.1.1-rc.1 ''; do
  ag13_repo "bad-version-$v" "$v" agent-guards--v0.1.0
  tok "a version \"$v\" is not x.y.z: one FAIL" \
    "plugin.json's version \"$v\" is not x.y.z|exit 1" "$(ag13_fails "$AG13/bad-version-$v")"
done
ag13_repo number-version 0.1.1 agent-guards--v0.1.0
printf '{"name": "agent-guards", "version": 1}\n' > "$AG13/number-version/.claude-plugin/plugin.json"
tok 'a version that is a number, not a string, is not x.y.z' \
  "plugin.json's version \"\" is not x.y.z|exit 1" "$(ag13_fails "$AG13/number-version")"
ag13_repo market-other 0.1.1 agent-guards--v0.1.0
sed -i 's/"name": "agent-guards", "source"/"name": "other", "source"/' "$AG13/market-other/.claude-plugin/marketplace.json"
tok 'a marketplace that does not list the plugin FAILs that row alone' \
  'marketplace.json lists no plugin named agent-guards|exit 1' "$(ag13_fails "$AG13/market-other")"
ag13_repo market-twice 0.1.1 agent-guards--v0.1.0
sed -i 's/"plugins": \[\(.*\)\]/"plugins": [\1, \1]/' "$AG13/market-twice/.claude-plugin/marketplace.json"
tok 'a marketplace that lists it twice FAILs that row alone' \
  'marketplace.json lists agent-guards more than once|exit 1' "$(ag13_fails "$AG13/market-twice")"
ag13_repo market-version 0.1.1 agent-guards--v0.1.0
sed -i 's/"source": "\.\/"/"source": ".\/", "version": "0.1.0"/' "$AG13/market-version/.claude-plugin/marketplace.json"
tok 'a marketplace entry giving another version FAILs that row alone' \
  'marketplace.json gives agent-guards version 0.1.0, and plugin.json 0.1.1|exit 1' "$(ag13_fails "$AG13/market-version")"
ag13_repo market-same 0.1.1 agent-guards--v0.1.0
sed -i 's/"source": "\.\/"/"source": ".\/", "version": "0.1.1"/' "$AG13/market-same/.claude-plugin/marketplace.json"
tok 'a marketplace entry giving the same version passes' 'exit 0' "$(ag13_fails "$AG13/market-same")"
ag13_repo market-broken 0.1.1 agent-guards--v0.1.0
printf '{"plugins": [\n' > "$AG13/market-broken/.claude-plugin/marketplace.json"
tok 'a marketplace.json that does not parse FAILs that row alone' \
  '.claude-plugin/marketplace.json could not be read|exit 1' "$(ag13_fails "$AG13/market-broken")"
ag13_repo no-market 0.1.1 agent-guards--v0.1.0
rm "$AG13/no-market/.claude-plugin/marketplace.json"
tok 'no marketplace.json: no marketplace row, and no FAIL' '0|exit 0' \
  "$(ag13_run "$AG13/no-market" | grep -c marketplace)|$(ag13_fails "$AG13/no-market")"
ag13_repo not-git 0.1.1
rm -rf "$AG13/not-git/.git"
tok 'a directory that is not a git repository is one FAIL, not a first release' \
  '<repo> is not a git repository, so its release tags cannot be read|exit 1' "$(ag13_fails "$AG13/not-git")"
rm -rf "$AG13/shallow"
git clone -q --depth 1 "file://$AG13/good" "$AG13/shallow" 2>/dev/null
tok 'a shallow clone is one FAIL, not a first release' \
  'the clone is shallow, so its release tags may be missing; check out with fetch-depth 0|exit 1' "$(ag13_fails "$AG13/shallow")"
tok 'no argument, two, or a path that is no directory: a usage line and exit 2' \
  'exit 2|exit 2|exit 2' \
  "$(for a in '' "$AG13/good $AG13/good" "$AG13/good/.claude-plugin/plugin.json"; do
       bash "$HOOKS/tools/check-version.sh" $a >/dev/null 2>"$AG13/.usage"; st=$?
       grep -q '^usage: ' "$AG13/.usage" && printf 'exit %s|' "$st"
     done | sed 's/|$//')"

req AG-13.2
ag13_step() {  # ag13_step <version> <tag ...>: the step row, or the FAIL rows, and the status
  ag13_repo step "$@"
  ag13_run "$AG13/step" | sed -n -e 's/^ok    \(.* step above .*\)$/\1/p' -e 's/^FAIL  //p' -e '/^exit /p' | paste -sd '|' -
}
tok 'the next y, z set to 0, passes' \
  '0.2.0 is one step above the latest release, agent-guards--v0.1.3: y raised, z set to 0|exit 0' \
  "$(ag13_step 0.2.0 agent-guards--v0.1.3)"
tok 'the next x, y and z set to 0, passes' \
  '1.0.0 is one step above the latest release, agent-guards--v0.4.2: x raised, y and z set to 0|exit 0' \
  "$(ag13_step 1.0.0 agent-guards--v0.4.2)"
tok 'the version already released FAILs' \
  '0.1.0 is already released as agent-guards--v0.1.0: raise the version|exit 1' \
  "$(ag13_step 0.1.0 agent-guards--v0.1.0)"
for v in 0.1.2 0.3.0 2.0.0 0.2.1 1.0.1 1.1.0 0.0.9; do
  tok "$v after 0.1.0 is not one step: FAIL naming the three allowed" \
    "$v is not one step above the latest release, agent-guards--v0.1.0: the next version is 0.1.1, 0.2.0 or 1.0.0|exit 1" \
    "$(ag13_step "$v" agent-guards--v0.1.0)"
done
tok 'the highest release counts, by number, not by the order of the tags as text' \
  '0.10.1 is one step above the latest release, agent-guards--v0.10.0: z raised|exit 0' \
  "$(ag13_step 0.10.1 agent-guards--v0.9.0 agent-guards--v0.10.0 agent-guards--v0.2.0)"
tok 'a version one step above an older release, not the highest, FAILs' \
  '0.9.1 is not one step above the latest release, agent-guards--v0.10.0: the next version is 0.10.1, 0.11.0 or 1.0.0|exit 1' \
  "$(ag13_step 0.9.1 agent-guards--v0.9.0 agent-guards--v0.10.0)"
ag13_repo odd-tags 0.1.1 agent-guards--v0.1.0 agent-guards--v0.5 agent-guards--v9.9.9-rc.1 other--v3.0.0 v4.0.0
holds 'a tag under the prefix that is not x.y.z is a note' "$(ag13_run "$AG13/odd-tags")" \
  'note  the tag agent-guards--v0.5 is not a release tag of the form agent-guards--vx.y.z, and is left out'
holds 'a pre-release tag under the prefix is a note too' "$(ag13_run "$AG13/odd-tags")" \
  'note  the tag agent-guards--v9.9.9-rc.1 is not a release tag of the form agent-guards--vx.y.z, and is left out'
tok 'and those, another plugin'"'"'s tags and bare v-tags are left out of the comparison' \
  'exit 0' "$(ag13_fails "$AG13/odd-tags")"
ag13_repo first 0.1.0
tok 'no release tag: a note that this is the first release, and no FAIL' \
'ok    plugin.json: agent-guards 0.1.0
ok    marketplace.json lists agent-guards and does not contradict its version
note  no release tag agent-guards--vx.y.z yet: 0.1.0 is the first release
version check of <repo>: 2 ok, 0 FAIL
exit 0' "$(ag13_run "$AG13/first")"
sourced_to_end
