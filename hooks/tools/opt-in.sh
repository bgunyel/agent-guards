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
#      object whose `worktree`, if set, is an object, when .github or
#      .github/workflows is there and is not a real folder, a symbolic link
#      included (AG-257), when the workflow it would write is there and is not
#      a regular file, when git ignores
#      .claude/settings.json, when git ignores that workflow and no other
#      workflow calls config-check.yml, when git cannot tell whether it ignores
#      a path it is asked about, another workflow that names the call included,
#      or when a clone would not have the settings in .claude (AG-255), because
#        - .claude, or the folder it leads to, is not a folder, or is in a
#          submodule, a nested repository or .git; or
#        - a symbolic link on the way there, .claude itself or a later one, is
#          ignored, is in another repository, is absolute, leaves the
#          repository, coming back or not, goes round in a loop or is the
#          41st (Linux follows 40), or passes through a folder git would commit
#          nothing in;
#   2. runs `claude plugin marketplace add bgunyel/agent-guards --scope
#      project` and `claude plugin install agent-guards@agent-guards --scope
#      project`, which write the marketplace and the enabled plugin into
#      .claude/settings.json, and stops when either fails or leaves either
#      key unwritten;
#   3. sets `worktree.baseRef` to "fresh" when it is not;
#   4. writes .github/workflows/guards.yml, calling config-check.yml and
#      server-check.yml pinned to the release this file ships in (AG_VERSION
#      below), unless that file is already there or another workflow already
#      calls config-check.yml; then, when no workflow calls server-check.yml,
#      says so and shows the job to add (AG-283);
#   5. says which files it changed, and what is left for a person to do: to
#      commit .claude/settings.json and the workflow, or, where .claude is a
#      symbolic link, a list of what to commit in their place (AG-262): every
#      link followed, the settings file at the path they lead to, the workflow,
#      and what keeps each folder the path only passes through, naming a tracked
#      file or repository that does, where there is one.
#
# Those, without step 4's call of server-check.yml, are the four things
# config-check requires of .claude/settings.json and of the repository's CI. The
# README's install gave two of them, so a repository that followed it failed its
# own config check on the first run.
#
# AN EXISTING WORKFLOW IS NEVER CHANGED, the server check's job included
# (AG-283). A repository that opted in before it is shown the job, and adds it
# by hand. A call of server-check.yml is read as one of config-check.yml is,
# but no refusal hangs on it: a workflow git ignores, or cannot tell about, is
# no call, and the job is shown.
#
# WHAT CALLS config-check.yml (AG-256): a workflow that names it outside a
# comment and, for one of the other workflows, that git does not ignore
# (AG-261). A `#` opens a comment at the start of a line or after whitespace.
# The search of the other workflows and the line about an existing guards.yml
# both read the text with `calls_in`. It reads lines and no YAML: a quoted ` #`
# in front of a call on the same line hides it. In another workflow that ends in
# a second guards.yml, or a refusal when git ignores that one; in guards.yml
# itself, in being told it does not call config-check.yml. A call that is only
# text, in a `run:` step, or in a job that never runs, counts. A workflow file
# that is a symbolic link is no caller, whatever it links to (AG-257).
#
# WHY A LINK IS REFUSED (AG-257). GitHub runs no workflow through one, so an
# opt-in that counted it left a repository with no config check, and said
# nothing. Seen on github.com, 2026-12-22, on `push` and `pull_request`: with
# .github or .github/workflows a link, no run; with a workflow file that is a
# link, a run that failed as invalid on `push` and none on `pull_request`. Other
# events were not tried. A linked folder is refused outright, and first: the
# search would follow it, and finding a caller there skips the question to git
# that fails beyond a link. A linked file is only left out of the search, so a
# real caller beside it still counts.
#
# WHY AN IGNORED FILE IS REFUSED (AG-253). An ignored file never reaches a
# commit, so the opt-in would report success and the repository would not have
# it: config-check fails without the settings file, and never runs without the
# workflow. `git check-ignore -q` decides, by its exit status: 0 is ignored, 1
# is not, and anything else is git failing to tell, which is refused and never
# read as "not ignored". `-v` only words the message: it also reports a negated
# pattern, and exits 0 on one.
#
# AN IGNORED CALLER IS PASSED OVER, NOT REFUSED (AG-261): a call that never
# reaches a commit never runs, so it does not stand in for guards.yml. One git
# cannot tell about is refused and not passed over, or guards.yml would be
# written beside a caller that may be in every clone.
#
# IT IS ASKED TWICE, BECAUSE ITS 1 CAN BE ABOUT ANOTHER PATH (AG-255). A file
# git tracks is not ignored, whatever pattern matches it, and check-ignore
# looks that up by reading the path as a pathspec: s[a] is "tracked" when sa
# is, and a link .claude when the index still holds .claude/settings.json. So
# a 1 stands only when the index has an entry at exactly that path, which
# `rev-parse :<stage>:<path>` reads as no pathspec, at stage 0 or, in a merge's
# conflict, at another; otherwise --no-index decides, which looks nothing up.
# It is not asked first or alone: it calls a path in a submodule not ignored,
# where the first query fails. `./` stands before a name that opens with `:`,
# which would be read as pathspec magic and dropped. --literal-pathspecs would
# say all of this, and check-ignore dies on it.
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
SERVER_CALL="bgunyel/agent-guards/.github/workflows/server-check.yml@"

say()     { printf 'opt-in: %s\n' "$*"; }
refuse()  { printf 'opt-in: refused: %s\nopt-in: nothing was changed.\n' "$*" >&2; exit 1; }
stopped() { printf 'opt-in: stopped: %s\n' "$*" >&2; exit 1; }

# calls_in <workflow> [<call>] -- each call of config-check.yml, or of the one
# named, outside a comment, one a line, as it is written there. Exit 1 when
# there is none. A lone CR ends a line,
# as in YAML; a byte order mark is no part of the first one; and -a, or grep
# answers that a file holding a NUL matches, and prints no call. It reads bytes,
# whatever the caller's locale: under a UTF-8 one, `.` stops at a byte that is
# not UTF-8, so `#.*` would leave a commented-out call behind one.
calls_in() {
  local -x LC_ALL=C
  local bom=$'\xef\xbb\xbf' call=${2:-$CALL}
  tr '\r' '\n' < "$1" \
    | sed -E "1s/^$bom//; s/(^|[[:space:]])#.*//" \
    | grep -a -o -- "${call//./[.]}[^[:space:]]*"
}

# is_ignored <path> -- 0 when git ignores it, 1 when it does not, and anything
# else when git cannot tell. It leaves git's words in $said, and the path as git
# was asked about it in $asked. It refuses nothing, so each caller decides.
is_ignored() {
  local rc stage
  asked=$1
  case "$1" in :*) asked=./$1 ;; esac
  said=$(git check-ignore -q -- "$asked" 2>&1); rc=$?
  if [ "$rc" -eq 1 ]; then
    for stage in 0 1 2 3; do
      git rev-parse -q --verify ":$stage:$1" >/dev/null 2>&1 && return 1
    done
    said=$(git check-ignore --no-index -q -- "$asked" 2>&1); rc=$?
  fi
  return "$rc"
}

refuse_if_ignored() {  # refuse_if_ignored <path> -- refuse when git ignores it, or cannot tell
  local rule
  is_ignored "$1"
  case $? in
    1) return ;;
    0) rule=$(git check-ignore --no-index -v -- "$asked")
       refuse "git ignores $1, so it would never reach a commit; the rule is ${rule%%$'\t'*} (file:line:pattern)." \
              "Narrow that pattern so that it leaves this file out, for example" \
              "from .claude/ to .claude/settings.local.json and .claude/worktrees/" ;;
    *) refuse "git could not tell whether it ignores $1: $said" ;;
  esac
}

# git_from <folder> <argument>... -- ask git from that folder, of the repository
# the folder is in, whatever the environment says. A git alias exports GIT_DIR
# in a linked worktree, and under one git answers for that repository from any
# folder. And git finds a repository by looking upward: a ceiling, or a folder
# that is its own mount, would end that before it reaches this one's top.
git_from() {
  (unset GIT_DIR GIT_WORK_TREE GIT_CEILING_DIRECTORIES
   export GIT_DISCOVERY_ACROSS_FILESYSTEM=1
   git -C "${1:-.}" "${@:2}")
}
# whose <folder> -- the top folder of the working tree it is in, on stdout, and
# git's reason for there being none on stderr. The two are never read as one:
# under GIT_TRACE stderr holds more than the reason, and never the same twice.
whose() { git_from "$1" rev-parse --show-toplevel; }
refuse_if_foreign() {  # refuse_if_foreign <folder> -- refuse when it is not in this repository's own working tree
  local top
  top=$(whose "$1" 2>/dev/null)
  [ "$top" != "$(whose . 2>/dev/null)" ] || return 0
  refuse "$1 is not in this repository's own working tree ($([ -n "$top" ] && echo "it is in $top" || whose "$1" 2>&1)), so a commit made here cannot be relied on to hold $SETTINGS"
}

# comes_with_a_commit <folder> -- whether git add -A and a commit would hold
# something in it: something untracked that git would add, or something tracked
# that it would keep. The disk is not asked whether a tracked entry is still
# there, because `[ -f ]` and git differ: on a link in the place of a parent, on
# a folder in the place of a file, on a submodule. diff-files says it, by a mode
# of 000000 for what add -A would drop; --diff-filter=D would miss an entry in a
# merge's conflict that has no stage 2. An untracked name ending in `/` is a
# repository, which git can add only when it has a commit. git failing is a no.
#
# It leaves what has to be named to keep the folder (AG-262). What git tracks
# comes first, so that nobody is told to commit what they need not: in $one a
# tracked file, or else in $keeper a tracked repository. Only where nothing
# tracked keeps the folder is what is untracked looked at, and then no file is
# named, $keeper and $one both empty, where a file would do: the one git lists
# first may be a secrets file, and which to commit is the person's choice. Where
# only repositories would do, one is in $keeper, the folder itself where it is
# one. Of the tracked entries it keeps, one that is a folder on disk is a
# repository: a submodule, or one that stands where a file was. An entry that is
# only meant to be added (git add -N, which diff-files marks A) is in the index
# and in no commit, so it is looked at with what is untracked.
# What add -A would drop is looked up by name, not by a walk over the list of it,
# whose time grows with the square of the files deleted.
keeper= one=
comes_with_a_commit() {
  local file modes answered=
  local -A dropped=() intended=()
  keeper=
  while IFS= read -r -d '' modes; do
    if [ "$modes" = answered ]; then answered=1; break; fi
    IFS= read -r -d '' file
    case "$modes" in
      :??????' 000000 '*) dropped["$file"]=1 ;;
      ':000000 '*' A') intended["$file"]=1 ;;
    esac
  done < <(git --literal-pathspecs diff-files -z --raw --ignore-submodules=dirty -- "$1" && printf 'answered\0')
  if [ -n "$answered" ]; then
    while IFS= read -r -d '' file; do
      [ -z "${dropped["$file"]+x}" ] || continue
      [ -z "${intended["$file"]+x}" ] || continue
      [ -d "$file" ] && [ ! -L "$file" ] || { keeper= one=$file; return 0; }
      keeper=$file
    done < <(git --literal-pathspecs ls-files -z -c -- "$1")
  fi
  [ -z "$keeper" ] || return 0
  while IFS= read -r -d '' file; do
    case "$file" in
      */) git_from "$file" rev-parse -q --verify HEAD >/dev/null 2>&1 && keeper=${file%/} ;;
      *) keeper= one=; return 0 ;;
    esac
  done < <(git --literal-pathspecs ls-files -z -o --exclude-standard -- "$1"
           # Written as ls-files -o writes one: a repository ends in /.
           for file in "${!intended[@]}"; do
             [ -d "$file" ] && [ ! -L "$file" ] && file+=/
             printf '%s\0' "$file"
           done)
  [ -n "$keeper" ]
}

# follow <path> [<link it was read from>] -- walk it from $at, one name at a
# time, into every link met on the way, and leave in $at the folder it ends in,
# from the top folder and with no link in it. Refuse a link a clone could not
# follow. $followed holds each link followed, $through each folder stepped back
# out of with `..`, and $through_by, beside it, the link that did so. It sets
# these and may exit, so it never runs in a subshell.
at= links=0 followed=() through=() through_by=()
follow() {
  local rest=$1/ link=${2:-} name here target
  while [ -n "$rest" ]; do
    name=${rest%%/*} rest=${rest#*/}
    case "$name" in
      '' | .) continue ;;
      ..) [ -n "$at" ] \
            || refuse "$link links to ${1%/}, which leaves the repository, so a clone would not find it there; link it to a path that stays inside"
          through+=("$at") through_by+=("$link links to ${1%/}")
          case "$at" in */*) at=${at%/*} ;; *) at= ;; esac
          continue ;;
    esac
    here=${at:+$at/}$name
    if [ -L "$here" ]; then
      links=$((links + 1))
      [ "$links" -le 40 ] || refuse "${SETTINGS%/*} leads through more than 40 symbolic links, or round in a loop of them"
      refuse_if_foreign "$at"
      refuse_if_ignored "$here"
      followed+=("$here")
      # The x keeps a newline that ends the target, which $(...) would drop.
      target=$(readlink -n -- "$here" && printf x) || refuse "the symbolic link $here could not be read"
      target=${target%x}
      case "$target" in
        /*) refuse "$here links to the absolute path $target, which a clone on another machine would not have; link it to a relative path" ;;
      esac
      follow "$target" "$here"
    elif [ -d "$here" ]; then
      at=$here
    else
      refuse "${link:+$link links to ${1%/}, and }$here is not a folder"
    fi
  done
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
for folder in .github .github/workflows; do
  if [ -L "$folder" ]; then
    refuse "$folder is a symbolic link, and GitHub does not run workflows through a link"
  elif [ -e "$folder" ] && [ ! -d "$folder" ]; then
    refuse "$folder is there and is not a folder"
  fi
done
if [ -L "$WORKFLOW" ] || { [ -e "$WORKFLOW" ] && [ ! -f "$WORKFLOW" ]; }; then
  refuse "$WORKFLOW is there and is not a regular file"
fi
# The other workflows that call config-check.yml, one a line. Where there is
# one, $WORKFLOW is never written (step 4), so whether git ignores it does not
# matter. git is asked only about a workflow that makes the call, and here, not
# in $(...), where a refusal would end the subshell and nothing else. One git
# cannot tell about is refused, even beside another that counts.
others=
for file in .github/workflows/*.yml .github/workflows/*.yaml; do
  [ "$file" != "$WORKFLOW" ] && [ ! -L "$file" ] && [ -f "$file" ] && calls_in "$file" >/dev/null 2>&1 || continue
  is_ignored "$file"; rc=$?
  [ "$rc" -eq 0 ] && continue
  [ "$rc" -eq 1 ] || refuse "git could not tell whether it ignores $file: $said"
  others+=$file$'\n'
done
# git answers nothing about a path beyond a symbolic link, so where .claude is
# one, what is asked about is what would be committed: every link on the way,
# and the file at the path they lead to. The folder it is in is asked about
# whether .claude is a link or not: git calls a path in a nested repository not
# ignored, and commits nothing of it here.
committed=$SETTINGS
keeps=()
if [ -e "${SETTINGS%/*}" ] || [ -L "${SETTINGS%/*}" ]; then
  follow "${SETTINGS%/*}"
  refuse_if_foreign "$at"
  committed=${at:+$at/}${SETTINGS##*/}
  # A folder a link only passes through has to be in the clone as well, and git
  # keeps none it commits nothing in. What it holds may be a file this script
  # writes, and .git is in every clone.
  writes=("$committed" .git/HEAD)
  [ -n "$others" ] || writes+=("$WORKFLOW")
  for ((i = 0; i < ${#through[@]}; i++)); do
    for file in "${writes[@]}"; do
      case "$file" in "${through[i]}"/*) continue 2 ;; esac
    done
    comes_with_a_commit "${through[i]}" || {
      refuse_if_ignored "${through[i]}"
      refuse "${through_by[i]}, which goes through ${through[i]}, and git would commit nothing in that folder, so a clone would not have it"
    }
    # What keeps it is listed (step 5), unless a listed link is in it, or a
    # folder further down, which is kept for its own sake; the loop above has
    # left out one that holds the settings file or a guards.yml written here.
    # A folder that holds another workflow's call is listed all the same: "the
    # workflow" does not say which it is.
    for file in "${followed[@]}" "${through[@]}"; do
      case "$file" in "${through[i]}"/*) continue 2 ;; esac
    done
    if [ -n "$keeper" ]; then
      keeps+=("the repository $keeper, to keep the folder ${through[i]}")
    elif [ -n "$one" ]; then
      keeps+=("at least one file in ${through[i]}, such as $one, to keep that folder")
    else
      # In words: git add on a file of a repository there stages nothing.
      keeps+=("at least one file in ${through[i]} that you choose, not one inside a repository there, to keep that folder")
    fi
  done
fi
refuse_if_ignored "$committed"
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
  pin=$(calls_in "$WORKFLOW" | head -n 1)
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
# The guards' checks, from agent-guards (written by its opt-in.sh, $AG_TAG).
#
# config-check: .claude/settings.json enables the plugin, and under
# .claude/agent-guards.json the guards fire: a commit on main is refused, an
# existing entry in each protected folder cannot be edited or removed, and
# pytest and alembic run only through their uv groups. On every pull request
# and every push to a dev-NN branch, since a pull request can change either
# file. It runs the hooks of the release pinned below; moving the pin moves
# them.
#
# server-check: no file of the pull request's head commit, or of the pushed
# commit, names a real-looking database server. A name that has to stay is an
# exception in .claude/agent-guards.json, under server_exceptions.
#
# The checks are named \`agent-guards / config-check\` and
# \`agent-guards-servers / server-check\`; require them on main by those names.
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
  agent-guards-servers:
    uses: ${SERVER_CALL}${AG_TAG}
EOF
  say "wrote $WORKFLOW, calling config-check.yml and server-check.yml at $AG_TAG"
fi

# A call that never reaches a commit never runs, so a workflow git ignores, and
# one it cannot tell about, is none.
calls_server=
for file in .github/workflows/*.yml .github/workflows/*.yaml; do
  [ ! -L "$file" ] && [ -f "$file" ] && calls_in "$file" "$SERVER_CALL" >/dev/null 2>&1 || continue
  is_ignored "$file"
  [ $? -ne 1 ] || calls_server=1
done
[ -n "$calls_server" ] || cat <<EOF
opt-in: no workflow here calls server-check.yml, which fails a pull request whose files name a real
database server. Add this job to one, under \`jobs:\`:
  agent-guards-servers:
    uses: ${SERVER_CALL}${AG_TAG}
EOF

# --- 5. what changed, and what is left -----------------------------------------
changed=
[ "$(sum "$SETTINGS")" = "$SETTINGS_BEFORE" ] || changed="$SETTINGS"
[ "$(sum "$WORKFLOW")" = "$WORKFLOW_BEFORE" ] || changed="${changed:+$changed and }$WORKFLOW"
# git adds nothing beyond a symbolic link, so where .claude is one, what to
# commit is listed (AG-262). A list to read and not a command: a name such as :x
# breaks a pasted `git add` unless it is written ./:x. A link or a folder the
# path passes twice is listed once.
todo="  - Commit $SETTINGS and the workflow."
if [ "${#followed[@]}" -gt 0 ]; then
  todo="  - ${SETTINGS%/*} is a symbolic link, so git cannot add $SETTINGS. Commit these instead:"
  for item in "${followed[@]/#/the link }" "the file $committed" "the workflow" ${keeps[@]+"${keeps[@]}"}; do
    case "$todo"$'\n' in *$'\n'"      $item"$'\n'*) continue ;; esac
    todo+=$'\n'"      $item"
  done
fi
cat <<EOF

Left for you:
$todo
  - After config-check has run once, require \`agent-guards / config-check\` in main's ruleset.
  - After server-check has run once, require \`agent-guards-servers / server-check\` there too.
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
