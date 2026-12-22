#!/usr/bin/env bash
# Opt a repository in to agent-guards (AG-250). Run by a person, from the
# repository's top folder, from a clone of agent-guards:
#
#   bash <agent-guards>/hooks/tools/opt-in.sh
#
# or straight from a release, without a clone:
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/bgunyel/agent-guards/agent-guards--v<version>/hooks/tools/opt-in.sh)
#
# WHAT IT DOES, in this order, and nothing else:
#   1. refuses, changing nothing and running no `claude`, when it is not run
#      from the top folder of a git working tree, when `git`, `jq` or `claude`
#      is not on PATH, when .claude/settings.json is there and is not one JSON
#      object whose `worktree`, if set, is an object, when the workflow it
#      would write is there and is not a regular file, when git ignores
#      .claude/settings.json (or, where .claude is a symbolic link, the link or
#      the file it leads to), when git ignores that workflow and no other
#      workflow calls config-check.yml, or when git cannot tell;
#   2. runs `claude plugin marketplace add bgunyel/agent-guards --scope
#      project` and `claude plugin install agent-guards@agent-guards --scope
#      project`, which write the marketplace and the enabled plugin into
#      .claude/settings.json, and stops when either fails or leaves either
#      key unwritten;
#   3. sets `worktree.baseRef` to "fresh" when it is not;
#   4. writes .github/workflows/guards.yml, calling config-check.yml pinned to
#      the release this file ships in (AG_VERSION below), unless that file is
#      already there or another workflow already calls config-check.yml;
#   5. says which files it changed, and what is left for a person to do.
#
# Those are the four things config-check requires of .claude/settings.json and
# of the repository's CI. The README's install gave two of them, so a
# repository that followed it failed its own config check on the first run.
#
# WHY AN IGNORED FILE IS REFUSED (AG-253). An ignored file never reaches a
# commit, so the opt-in would report success and the repository would not have
# it: config-check fails without the settings file, and never runs without the
# workflow. `git check-ignore -q` decides, by its exit status: 0 is ignored, 1
# is not, and anything else is git failing to tell, which is refused and never
# read as "not ignored". `-v` only words the message: it also reports a negated
# pattern, and exits 0 on one. Neither is given --no-index, so a file git
# already tracks is not ignored, whatever pattern matches it.
#
# RUN TWICE, IT CHANGES NOTHING THE SECOND TIME. Both `claude plugin` commands
# exit 0 on a repository already set up and leave .claude/settings.json byte for
# byte as it was (seen 2026-12-14, Claude Code 2.1.346); baseRef is written only
# when it is not "fresh"; and an existing workflow is never rewritten. The last
# line says whether anything changed.
#
# WHY A SCRIPT A PERSON RUNS, AND NOT A SKILL. The guards refuse an agent's
# edit of .claude/agent-guards.json, creating it included (AG-1). An installer
# run in a Claude session would be stopped by the plugin it had just installed
# as soon as it reached that file. So this writes no agent-guards.json: which
# folders are protected, and which uv groups are pinned, stay a person's edit,
# as the README's "Configure" says. No file means nothing is protected, and the
# branch guards work either way.
#
# THE PIN IS A LITERAL, because a copy run through `bash <(curl …)` has no tree
# beside it to read a version from. The suite holds AG_VERSION equal to
# .claude-plugin/plugin.json's version, so a release that raises one raises the
# other.
#
# Exit: 0 when done, 1 when refused or stopped, 2 when given an argument.

set -u
AG_VERSION=0.2.2
AG_TAG="agent-guards--v$AG_VERSION"
SETTINGS=.claude/settings.json
WORKFLOW=.github/workflows/guards.yml
CALL="bgunyel/agent-guards/.github/workflows/config-check.yml@"

say()     { printf 'opt-in: %s\n' "$*"; }
refuse()  { printf 'opt-in: refused: %s\nopt-in: nothing was changed.\n' "$*" >&2; exit 1; }
stopped() { printf 'opt-in: stopped: %s\n' "$*" >&2; exit 1; }

refuse_if_ignored() {  # refuse_if_ignored <path> -- refuse when git ignores it, or cannot tell
  local said rule
  said=$(git check-ignore -q -- "$1" 2>&1)
  case $? in
    1) return ;;
    0) rule=$(git check-ignore -v -- "$1")
       refuse "git ignores $1, so it would never reach a commit; the rule is ${rule%%$'\t'*} (file:line:pattern)." \
              "Narrow that pattern so that it leaves this file out, for example" \
              "from .claude/ to .claude/settings.local.json and .claude/worktrees/" ;;
    *) refuse "git could not tell whether it ignores $1: $said" ;;
  esac
}

if [ "$#" -ne 0 ]; then
  echo "usage: bash ${0##*/}   (from the repository's top folder; it takes no arguments)" >&2
  exit 2
fi

# --- 1. refuse before changing anything ----------------------------------------
for tool in git jq claude; do
  command -v "$tool" >/dev/null 2>&1 || refuse "$tool is not on PATH, and opting in needs it"
done
top=$(git rev-parse --show-toplevel 2>/dev/null) || refuse "$PWD is not inside a git working tree"
[ "$(pwd -P)" = "$(cd "$top" && pwd -P)" ] \
  || refuse "run it from the repository's top folder, $top, not from $PWD"
if [ -L "$SETTINGS" ]; then
  refuse "$SETTINGS is a symbolic link; make it a file first"
elif [ -e "$SETTINGS" ]; then
  [ -f "$SETTINGS" ] && jq -se 'length == 1 and (.[0] | type == "object")' "$SETTINGS" >/dev/null 2>&1 \
    || refuse "$SETTINGS is not one JSON object; fix it first"
  jq -e '.worktree == null or (.worktree | type == "object")' "$SETTINGS" >/dev/null \
    || refuse "$SETTINGS sets \"worktree\" to something that is not an object; fix it first"
fi
if [ -L "$WORKFLOW" ] || { [ -e "$WORKFLOW" ] && [ ! -f "$WORKFLOW" ]; }; then
  refuse "$WORKFLOW is there and is not a regular file"
fi
# git answers nothing about a path beyond a symbolic link, so where .claude is
# one, what is asked about is what would be committed: the link, and the file
# it leads to. A link out of the repository is left to git, which cannot tell.
committed=$SETTINGS
if [ -L "${SETTINGS%/*}" ]; then
  refuse_if_ignored "${SETTINGS%/*}"
  here=$(pwd -P)
  real=$(cd -P "./${SETTINGS%/*}" 2>/dev/null && pwd -P)/${SETTINGS##*/}
  case "$real" in "$here"/*) committed=${real#"$here"/} ;; esac
fi
refuse_if_ignored "$committed"
# Where another workflow makes the call, $WORKFLOW is never written (step 4),
# so whether git ignores it does not matter.
others=$(grep -lF -- "$CALL" .github/workflows/*.yml .github/workflows/*.yaml 2>/dev/null | grep -vxF -- "$WORKFLOW")
[ -n "$others" ] || refuse_if_ignored "$WORKFLOW"

sum() { if [ -f "$1" ]; then cksum < "$1"; else echo none; fi; }
SETTINGS_BEFORE=$(sum "$SETTINGS")
WORKFLOW_BEFORE=$(sum "$WORKFLOW")

# --- 2. the marketplace and the plugin, through claude itself -----------------
for cmd in "marketplace add bgunyel/agent-guards" "install agent-guards@agent-guards"; do
  say "running: claude plugin $cmd --scope project"
  # shellcheck disable=SC2086  # $cmd is one of the two literals above
  claude plugin $cmd --scope project
  rc=$?
  [ "$rc" -eq 0 ] || stopped "\`claude plugin $cmd --scope project\` exited $rc; $WORKFLOW was not written"
done
jq -e '.extraKnownMarketplaces["agent-guards"].source
       | type == "object" and .source == "github" and .repo == "bgunyel/agent-guards"' "$SETTINGS" >/dev/null 2>&1 \
  || stopped "claude exited 0 but $SETTINGS does not declare the marketplace agent-guards from bgunyel/agent-guards"
jq -e '.enabledPlugins["agent-guards@agent-guards"] == true' "$SETTINGS" >/dev/null 2>&1 \
  || stopped "claude exited 0 but $SETTINGS does not enable agent-guards@agent-guards"

# --- 3. worktree.baseRef --------------------------------------------------------
was=$(jq -r '.worktree.baseRef // empty | tostring' "$SETTINGS") || stopped "$SETTINGS could not be read after claude wrote it"
if [ "$was" = fresh ]; then
  say "$SETTINGS already sets worktree.baseRef to \"fresh\""
else
  tmp=$(mktemp) || stopped "a temporary file could not be made"
  if jq '.worktree.baseRef = "fresh"' "$SETTINGS" > "$tmp"; then
    cat "$tmp" > "$SETTINGS" || { rm -f -- "$tmp"; stopped "$SETTINGS could not be written"; }
  else
    rm -f -- "$tmp"
    stopped "worktree.baseRef could not be set in $SETTINGS"
  fi
  rm -f -- "$tmp"
  say "set worktree.baseRef to \"fresh\" in $SETTINGS${was:+ (it was \"$was\")}"
fi

# --- 4. the CI call of config-check -------------------------------------------
if [ -f "$WORKFLOW" ]; then
  pin=$(grep -o -- "${CALL}[^[:space:]]*" "$WORKFLOW" | head -n 1)
  if [ -n "$pin" ]; then
    say "$WORKFLOW is there already and was left as it is; it calls config-check.yml at ${pin#*@}"
  else
    say "$WORKFLOW is there already and was left as it is; it does not call config-check.yml"
  fi
elif [ -n "$others" ]; then
  say "$(printf '%s' "$others" | head -n 1) already calls config-check.yml, so $WORKFLOW was not written"
else
  mkdir -p "${WORKFLOW%/*}" || stopped "${WORKFLOW%/*} could not be made"
  cat > "$WORKFLOW" <<EOF || stopped "$WORKFLOW could not be written"
# The guards' check, from agent-guards (written by its opt-in.sh, $AG_TAG).
#
# config-check: .claude/settings.json enables the plugin, and under
# .claude/agent-guards.json the guards fire: a commit on main is refused, an
# existing entry in each protected folder cannot be edited or removed, and
# pytest and alembic run only through their uv groups. On every pull request
# and every push to a dev-NN branch, since a pull request can change either
# file. It runs the hooks of the release pinned below; moving the pin moves
# them.
#
# The check is named \`agent-guards / config-check\`; require it on main by
# that name.
name: guards

on:
  pull_request:
    branches: ['dev-*', main]
  push:
    branches: ['dev-*']

permissions:
  contents: read

concurrency:
  group: guards-\${{ github.event.pull_request.number || github.ref }}
  cancel-in-progress: true

jobs:
  agent-guards:
    uses: ${CALL}${AG_TAG}
EOF
  say "wrote $WORKFLOW, calling config-check.yml at $AG_TAG"
fi

# --- 5. what changed, and what is left -----------------------------------------
changed=
[ "$(sum "$SETTINGS")" = "$SETTINGS_BEFORE" ] || changed="$SETTINGS"
[ "$(sum "$WORKFLOW")" = "$WORKFLOW_BEFORE" ] || changed="${changed:+$changed and }$WORKFLOW"
cat <<EOF

Left for you:
  - Commit .claude/settings.json and the workflow.
  - After config-check has run once, require \`agent-guards / config-check\` in main's ruleset.
  - To protect a folder or pin a uv group, write .claude/agent-guards.json yourself:
    https://github.com/bgunyel/agent-guards/blob/$AG_TAG/docs/configuration.md
  - In every other clone, once: claude plugin install agent-guards@agent-guards --scope project

EOF
if [ -n "$changed" ]; then
  say "changed: $changed"
else
  say "nothing changed: this repository was already opted in"
fi
exit 0
