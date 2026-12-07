#!/usr/bin/env bash
# The version check (AG-13): does this merge into `main` raise the plugin's
# version by exactly one step? Not a hook: hooks.json does not register it.
# CI runs it on every pull request into `main`, through
# .github/workflows/version.yml, and a person can run it by hand:
#
#   bash <agent-guards>/hooks/tools/check-version.sh <repository>
#
# THE RULE IT HOLDS (decided 2026-12-03). Every merge of a dev-NN branch into
# `main` is a release, and raises `version` in .claude-plugin/plugin.json by
# one step: exactly one of x, y, z goes up by one, and the parts to its right
# go to zero. `z` when nothing can stop working for a user; `y` when something
# that worked may not (a new refusal, a closed bypass, a config key changing
# meaning, a name renamed or removed); `x` once, for the promise of
# stability. Which of the three a merge is, is a person's judgment; that it is
# one of the three is this check. The release is then tagged
# `<name>--vx.y.z` with `claude plugin tag --push`.
#
# WHY. The marketplace lists the plugin as "./", so the whole repository is
# what users install, and an installed copy is cached by its version: a merge
# that keeps the version ships different code under the old number, and
# copies already installed never update to it.
#
# WHAT IT REQUIRES, each a row of its own:
#   - .claude-plugin/plugin.json is one JSON object with a `name` and a
#     `version` of the form x.y.z (digits, no leading zero);
#   - .claude-plugin/marketplace.json, when there, lists the plugin by that
#     name, and a `version` it gives the entry is the same: what
#     `claude plugin tag` checks at tag time, caught before the merge;
#   - the version is one step above the highest release tag
#     `<name>--vx.y.z` in the repository: the next z, the next y with z zero,
#     or the next x with y and z zero. Equal to a released version, lower,
#     or more than one step up FAILs. With no release tag yet, any x.y.z is
#     the first release, and says so.
#
# IT READS AND WRITES NOTHING ELSE: the two files and `git tag`. In CI the
# checkout must carry the tags (fetch-depth 0), or every version would look
# like a first release; a checkout without them is one FAIL, not a pass.
#
# Output: one line per row, `ok`, `FAIL` or `note`, and a count. Exit 0 with no
# FAIL, 1 with one, 2 when it was not asked properly.

set -u
if [ "$#" -ne 1 ] || [ ! -d "$1" ]; then
  echo "usage: bash ${0##*/} <repository directory>" >&2
  exit 2
fi
REPO=$(cd "$1" && pwd) || exit 2

OKS=0 FAILS=0
ok()   { printf 'ok    %s\n' "$*"; OKS=$((OKS + 1)); }
bad()  { printf 'FAIL  %s\n' "$*"; FAILS=$((FAILS + 1)); }
note() { printf 'note  %s\n' "$*"; }
finish() {
  printf 'version check of %s: %s ok, %s FAIL\n' "$REPO" "$OKS" "$FAILS"
  [ "$FAILS" -eq 0 ]
  exit
}

SEMVER='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'

PLUGIN="$REPO/.claude-plugin/plugin.json"
if [ ! -f "$PLUGIN" ]; then
  bad ".claude-plugin/plugin.json is not there, so there is no version to check"
  finish
fi
if [ "$(jq -s 'length == 1 and (.[0] | type) == "object"' "$PLUGIN" 2>/dev/null)" != true ]; then
  bad ".claude-plugin/plugin.json is not one JSON object"
  finish
fi
NAME=$(jq -r '.name | if type == "string" then . else "" end' "$PLUGIN")
VERSION=$(jq -r '.version | if type == "string" then . else "" end' "$PLUGIN")
if [ -z "$NAME" ]; then
  bad "plugin.json gives no name"
  finish
fi
if [[ ! "$VERSION" =~ $SEMVER ]]; then
  bad "plugin.json's version \"$VERSION\" is not x.y.z"
  finish
fi
ok "plugin.json: $NAME $VERSION"

MARKET="$REPO/.claude-plugin/marketplace.json"
if [ -f "$MARKET" ]; then
  entry=$(jq -c --arg n "$NAME" '[.plugins[]? | select(.name == $n)]' "$MARKET" 2>/dev/null)
  case "$entry" in
    '' ) bad ".claude-plugin/marketplace.json could not be read" ;;
    '[]') bad "marketplace.json lists no plugin named $NAME" ;;
    *)
      if [ "$(jq 'length' <<<"$entry")" -ne 1 ]; then
        bad "marketplace.json lists $NAME more than once"
      else
        mv=$(jq -r '.[0].version // empty' <<<"$entry")
        if [ -n "$mv" ] && [ "$mv" != "$VERSION" ]; then
          bad "marketplace.json gives $NAME version $mv, and plugin.json $VERSION"
        else
          ok "marketplace.json lists $NAME and does not contradict its version"
        fi
      fi ;;
  esac
fi

if ! git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
  bad "$REPO is not a git repository, so its release tags cannot be read"
  finish
fi
if [ "$(git -C "$REPO" rev-parse --is-shallow-repository 2>/dev/null)" = true ]; then
  bad "the clone is shallow, so its release tags may be missing; check out with fetch-depth 0"
  finish
fi

PREFIX="$NAME--v"
LATEST=''
while IFS= read -r tag; do
  v=${tag#"$PREFIX"}
  if [[ ! "$v" =~ $SEMVER ]]; then
    note "the tag $tag is not a release tag of the form $PREFIX""x.y.z, and is left out"
    continue
  fi
  if [ -z "$LATEST" ] || [ "$(printf '%s\n%s\n' "$LATEST" "$v" | sort -V | tail -n 1)" = "$v" ]; then
    LATEST=$v
  fi
done < <(git -C "$REPO" tag -l "$PREFIX*")

if [ -z "$LATEST" ]; then
  note "no release tag $PREFIX""x.y.z yet: $VERSION is the first release"
  finish
fi

IFS=. read -r X Y Z <<<"$LATEST"
NEXT_Z="$X.$Y.$((Z + 1))"
NEXT_Y="$X.$((Y + 1)).0"
NEXT_X="$((X + 1)).0.0"
case "$VERSION" in
  "$NEXT_Z") ok "$VERSION is one step above the latest release, $PREFIX$LATEST: z raised" ;;
  "$NEXT_Y") ok "$VERSION is one step above the latest release, $PREFIX$LATEST: y raised, z set to 0" ;;
  "$NEXT_X") ok "$VERSION is one step above the latest release, $PREFIX$LATEST: x raised, y and z set to 0" ;;
  "$LATEST") bad "$VERSION is already released as $PREFIX$LATEST: raise the version" ;;
  *)         bad "$VERSION is not one step above the latest release, $PREFIX$LATEST: the next version is $NEXT_Z, $NEXT_Y or $NEXT_X" ;;
esac
finish
