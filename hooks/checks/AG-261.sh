#!/bin/bash
# THE ISSUE FILE OF AG-261: opt-in.sh counts no workflow git ignores as a
# caller of config-check.yml.
#
# Why: the search of the other workflows read their text and never asked git
# about the file. Beside an ignored one that made the call, the script wrote no
# guards.yml, or opted in with an ignored one, and reported success, so no clone
# had a config check.
#
# WHAT IS DRIVEN is tools/opt-in.sh, in fixture repositories, by the fixtures
# of the driver's prelude and the helpers of the library that AG-250 wrote for
# it. No requirement is declared here: each check extends AG-250.1 or AG-250.2,
# which AG-250's file declares.

section "=== issue AG-261: an ignored workflow is no caller of config-check.yml ==="

# ag261_repo <name> [<workflow>]... -- a repository where each of those
# workflows, under .github/workflows, calls config-check.yml
ag261_repo() {
  local d="$AG250/$1" name
  ag250_repo "$1"
  mkdir -p "$d/.github/workflows"
  shift
  for name in "$@"; do
    printf "$AG250_CALLER" > "$d/.github/workflows/$name"
  done
}
# The workflows of a folder that name a call, one a line joined by |.
ag261_callers() {  # ag261_callers <folder>
  ( cd "$1" && grep -l 'config-check\.yml@' .github/workflows/* 2>/dev/null | LC_ALL=C sort | paste -sd '|' - )
}
ag261_clones() {  # ag261_clones <label> <name> <callers> -- it opts in, and a clone has the settings and these callers
  ag250_clones "$1" "$2"
  tok "$1: the callers a clone has" "$3" "$(ag261_callers "$AG250/$2.clone")"
}
AG261_WF_DIR=.github/workflows

req AG-250.1
ag261_repo ignored-gitignore local.yml
echo 'local.yml' > "$AG250/ignored-gitignore/.gitignore"
ag261_clones 'the one caller ignored by .gitignore' ignored-gitignore "$AG250_WF"
ag261_repo ignored-exclude local.yaml
mkdir -p "$AG250/ignored-exclude/.git/info"
echo 'local.yaml' > "$AG250/ignored-exclude/.git/info/exclude"
ag261_clones 'the one caller ignored by .git/info/exclude' ignored-exclude "$AG250_WF"
# The ignored one sorts first, so it would be the one named if it counted.
ag261_repo ignored-beside-real a.yml z.yml
echo 'a.yml' > "$AG250/ignored-beside-real/.gitignore"
AG261_OUT=$(ag250_run ignored-beside-real)
tok 'an ignored caller beside a real one: the message names the real one' \
  "opt-in: $AG261_WF_DIR/z.yml already calls config-check.yml, so $AG250_WF was not written" \
  "$(printf '%s' "$AG261_OUT" | grep 'already calls')"
ag261_clones 'an ignored caller beside a real one' ignored-beside-real "$AG261_WF_DIR/z.yml"

# And what still counts: a tracked file is not ignored, whatever matches it.
ag261_repo staged-matched local.yml
ag250_isolated git -C "$AG250/staged-matched" add "$AG261_WF_DIR/local.yml"
echo 'local.yml' > "$AG250/staged-matched/.gitignore"
ag261_clones 'a staged caller that an ignore line matches' staged-matched "$AG261_WF_DIR/local.yml"

# TRACKED MEANS AN ENTRY AT EXACTLY THAT PATH. git reads a path it is asked
# about as a pattern, where c[i].yml is ci.yml, so beside a tracked ci.yml a
# bare `git check-ignore -q` calls the ignored c[i].yml not ignored.
ag261_repo pattern-name 'c[i].yml'
echo 'name: ci' > "$AG250/pattern-name/$AG261_WF_DIR/ci.yml"
ag250_isolated git -C "$AG250/pattern-name" add "$AG261_WF_DIR/ci.yml"
echo 'c\[i\].yml' > "$AG250/pattern-name/.gitignore"
ag261_clones 'an ignored caller c[i].yml beside a tracked ci.yml that makes no call' pattern-name "$AG250_WF"

req AG-250.2
ag261_repo both-ignored local.yml
printf 'local.yml\nguards.yml\n' > "$AG250/both-ignored/.gitignore"
ag250_ignored 'the one caller ignored, and guards.yml ignored and not there' \
  both-ignored "$AG250_WF" .gitignore:2:guards.yml
ag261_repo both-ignored-there local.yml guards.yml
printf 'local.yml\nguards.yml\n' > "$AG250/both-ignored-there/.gitignore"
ag250_ignored 'the one caller ignored, and guards.yml ignored and on disk' \
  both-ignored-there "$AG250_WF" .gitignore:2:guards.yml

# GIT CANNOT TELL about a caller: it is refused, never counted and never passed
# over. The stand-in git fails for that one path, so the query about guards.yml
# cannot be what refuses.
ag261_repo untold-caller a.yml
for st in 128 129; do
  ag250_untold untold-caller "$AG261_WF_DIR/a.yml" "$st"
done
AG250_GIT_FORM=--no-index ag250_untold untold-caller "$AG261_WF_DIR/a.yml" 128
# Beside a real caller, whichever of the two the search reaches first.
ag261_repo untold-beside a.yml z.yml
ag250_untold untold-beside "$AG261_WF_DIR/a.yml" 128
ag250_untold untold-beside "$AG261_WF_DIR/z.yml" 128
# Only a workflow that makes the call is asked about.
ag261_repo untold-other
echo 'name: build' > "$AG250/untold-other/$AG261_WF_DIR/build.yml"
AG261_OUT=$(AG250_GIT_PATH="$AG261_WF_DIR/build.yml" AG250_GIT_STATUS=128 \
  ag250_run untold-other . "$AG250_GIT:$AG250_STUB:$PATH")
tok 'git failing for a workflow that does not make the call: it opts in, and writes guards.yml' 'exit 0, present' \
  "$(printf '%s' "$AG261_OUT" | tail -n 1), $([ -e "$AG250/untold-other/$AG250_WF" ] && echo present || echo absent)"

# A SUBMODULE NOT INITIALISED, at either folder, with a caller put in its empty
# folder. Only check-ignore's first query fails there: --no-index calls the file
# not ignored.
for folder in .github .github/workflows; do
  name="submodule-empty-${folder##*/}"
  ag250_submodule "$name" "$folder"
  rm -rf -- "${AG250:?}/$name/$folder"
  mkdir -p "$AG250/$name/$AG261_WF_DIR"
  printf "$AG250_CALLER" > "$AG250/$name/$AG261_WF_DIR/ci.yml"
  ag250_refused "a caller in a submodule at $folder that is not initialised" "$name" \
    "git could not tell whether it ignores $AG261_WF_DIR/ci.yml: fatal: Pathspec '$AG261_WF_DIR/ci.yml' is in submodule '$folder'"
done

# THE LINE THE `through-caller` FIXTURE OF AG-250 HELD: where another workflow
# makes the call, guards.yml is not written, so it does not keep the folder a
# .claude link only passes through. The caller here is one git calls not
# ignored and commits nothing of: it is in a nested repository with no commit.
ag250_links through-nested-caller .claude .github/workflows/../../shared
ag250_isolated git init -q "$AG250/through-nested-caller/$AG261_WF_DIR"
printf "$AG250_CALLER" > "$AG250/through-nested-caller/$AG261_WF_DIR/ci.yml"
ag250_refused 'a link through the workflows folder, a nested repository with no commit that holds a caller' \
  through-nested-caller \
  ".claude links to .github/workflows/../../shared, which goes through $AG261_WF_DIR, and git would commit nothing in that folder"
sourced_to_end
