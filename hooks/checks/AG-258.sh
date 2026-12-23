#!/bin/bash
# THE ISSUE FILE OF AG-258: no commit on a dev-NN branch.
#
# Why: docs/agent-rules.md told an agent to work in a worktree of its own, and
# nothing enforced it, so an agent that never read that file committed on
# `dev-NN` in the main checkout, past every guard. It happened twice.
# no-commit-to-main.sh now refuses it, and the session report names the
# worktree command to a session standing in the main checkout.
#
# WHAT IS DRIVEN is no-commit-to-main.sh and report-stale-branches.sh, the
# latter with a stand-in `gh` that fails, in throwaway repositories: two that
# hold each of the two dev branches in each kind of checkout, and two more for
# the base a refusal names. Nothing here reaches a network: the remote-tracking
# refs are written with update-ref.
#
# WHAT IT TAKES FROM ELSEWHERE: $FIXTURES, $HOOKS and $SUITE_DIR from the
# driver, and $DEV_DERIVATION, $CANONICAL_DIR, $PAIRING, $ARGUMENT and $POINTER
# from the unsplit file, which holds the other copies to them.

section "=== issue AG-258: no commit on a dev-NN branch ==="

requirement AG-258.1 <<'REQ'
- text: With a `dev-<digits>` branch checked out, the active one or a
  superseded one, in the main checkout or in a linked worktree,
  `no-commit-to-main.sh` refuses `git commit`, `merge`, `cherry-pick`,
  `revert`, `rebase` and `am`, a fast-forward included. It permits all six on
  a worktree branch, `git pull`, `git merge-base`, `merge-tree` and
  `merge-file`, and the five besides `commit` run plainly on `main`, which are
  left to the ruleset there.
- from: AG-258
- kind: defect-permitting
- status: active
- note: `git pull` can write a merge commit and is a stated gap, named in the
  hook's header. So is `git rebase <upstream> <branch>`, which switches to the
  branch itself.
REQ
requirement AG-258.2 <<'REQ'
- text: `no-commit-to-main.sh`'s refusal of a command that moves git somewhere
  else (`cd`, `pushd`, `popd`, `GIT_DIR=` and its siblings, `git -C`,
  `--git-dir`, `--work-tree`, `checkout`, `switch`) and its refusal of a
  wrapped command cover `merge`, `cherry-pick`, `revert`, `rebase` and `am` as
  they cover `commit`, whatever branch is checked out. The wrapper rule asks
  for `git` in front of the verb, so prose holding those words beside a
  wrapper is permitted.
- from: AG-258
- kind: defect-permitting
- status: active
REQ
requirement AG-258.3 <<'REQ'
- text: `--continue`, `--abort`, `--skip` or `--quit` as the first argument of
  `merge`, `cherry-pick`, `revert`, `rebase` or `am` makes the command none
  this hook guards: it is permitted on a `dev-NN` branch and behind a `cd`.
  `git commit` has no continuation, a flag anywhere else is not one, and any
  other guarded command on the same line is still judged.
- from: AG-258
- kind: defect-refusing
- status: active
- note: A refusal in the middle of a rebase leaves a state the agent cannot
  get out of. A wrapped continuation is refused all the same, since nothing is
  read out of a quoted payload.
REQ
requirement AG-258.4 <<'REQ'
- text: The refusal on a `dev-NN` branch names the branch stood on and gives
  `git worktree add --no-track -b <branch> <path> <base>`, the base being the
  active dev branch, or `origin/dev-NN` where no ref of one can be read. For
  `git commit` it also says how to carry uncommitted work over, naming the
  agent's own files alone, and that the stash is shared by all worktrees. The
  refusal on `main` sends no agent to a `dev-NN` branch, the "moved elsewhere"
  and wrapper refusals send it to its worktree branch, and every command a
  refusal names passes all seven Bash hooks. The active dev branch is read
  only when the hook refuses.
- from: AG-258
- kind: defect-refusing
- status: active
REQ
requirement AG-258.5 <<'REQ'
- text: `report-stale-branches.sh` prints one line with the worktree command,
  its base the active dev branch, when the session stands in the main
  checkout, at its root, below it or through a symlink. It prints no such line
  in a linked worktree, nor where no active dev branch can be read.
- from: AG-258
- kind: defect-permitting
- status: active
- direction: static: it runs the report in fixtures and reads what it prints
REQ
requirement AG-258.6 <<'REQ'
- text: `no-commit-to-main.sh` holds the fourth copy of the two lines that
  derive the active dev branch, identical to the other three, reads the refs in
  that one place and points at the one argument for the filter and the sort.
  `report-stale-branches.sh` holds a third copy of `canonical_dir`, identical
  to the other two.
- from: AG-258
- kind: defect-permitting
- status: active
- direction: static: it reads the hooks' text
REQ
shape_pin 'AG-258.1 AG-258.2 AG-258.3 AG-258.4 AG-258.5:static AG-258.6:static'

AG258="$FIXTURES/ag258"
mkdir -p "$AG258"
AG258_ID='-c user.email=checks@example.invalid -c user.name=checks'
# Two repositories, so that each of dev-06, the active branch, and dev-05, the
# superseded one, stands in a main checkout and in a linked worktree: git holds
# a branch in one checkout at a time.
ag258_repo() {  # ag258_repo <dir> <main checkout's branch> <branch>:<worktree>...
  local d="$1" head="$2" spec
  shift 2
  git init -q -b main "$d" \
    && git -C "$d" $AG258_ID commit -q --allow-empty -m base \
    && git -C "$d" update-ref refs/remotes/origin/dev-05 HEAD \
    && git -C "$d" update-ref refs/remotes/origin/dev-06 HEAD \
    && git -C "$d" switch -q -c "$head" || return 1
  for spec in "$@"; do
    if git -C "$d" show-ref --verify --quiet "refs/heads/${spec%%:*}"; then
      git -C "$d" worktree add -q "$AG258/${spec#*:}" "${spec%%:*}" || return 1
    else
      git -C "$d" worktree add -q -b "${spec%%:*}" "$AG258/${spec#*:}" || return 1
    fi
  done
}
ag258_repo "$AG258/a" dev-06 dev-05:wt-dev05 work:wt-work main:wt-main dev-05-backup:wt-backup
ag258_repo "$AG258/b" dev-05 dev-06:wt-dev06
AG258_MAIN_06="$AG258/a"
AG258_MAIN_05="$AG258/b"
AG258_WT_05="$AG258/wt-dev05"
AG258_WT_06="$AG258/wt-dev06"
AG258_WORK="$AG258/wt-work"
AG258_ON_MAIN="$AG258/wt-main"
for spec in "$AG258_MAIN_06:dev-06" "$AG258_MAIN_05:dev-05" "$AG258_WT_05:dev-05" \
            "$AG258_WT_06:dev-06" "$AG258_WORK:work" "$AG258_ON_MAIN:main" \
            "$AG258/wt-backup:dev-05-backup"; do
  [ "$(git -C "${spec%:*}" branch --show-current 2>/dev/null)" = "${spec##*:}" ] || {
    echo "the AG-258 fixture ${spec%:*} is not on ${spec##*:}; the checks against it prove nothing" >&2
    exit 1
  }
done

AG258_WRITERS=('git commit -m wip' 'git merge side' 'git cherry-pick 1234abc'
               'git revert HEAD' 'git rebase origin/dev-06' 'git am /tmp/patch.mbox')
AG258_ADDED=(merge cherry-pick revert rebase am)

req AG-258.1
for spec in "$AG258_MAIN_06:dev-06, main checkout" "$AG258_WT_05:dev-05, linked worktree" \
            "$AG258_MAIN_05:dev-05, main checkout" "$AG258_WT_06:dev-06, linked worktree"; do
  for cmd in "${AG258_WRITERS[@]}"; do
    check_in "${spec%%:*}" no-commit-to-main.sh BLOCK "$cmd, on ${spec#*:}" "$cmd"
  done
done
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'a fast-forward writes no commit and is refused all the same' \
  'git merge --ff-only origin/dev-06'
check_in "$AG258_MAIN_05" no-commit-to-main.sh BLOCK 'and on the superseded branch, up to the active one' \
  'git merge --ff-only origin/dev-06'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'behind a prefix word' 'sudo git merge side'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'behind a global option' 'git --no-pager merge side'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'the second command of a line' 'git fetch && git merge origin/dev-06'
for cmd in "${AG258_WRITERS[@]}"; do
  check_in "$AG258_WORK" no-commit-to-main.sh ALLOW "$cmd, on a worktree branch" "$cmd"
done
check_in "$AG258/wt-backup" no-commit-to-main.sh ALLOW 'dev-05-backup is no dev-NN branch' \
  'git commit -m wip'
for cmd in "${AG258_WRITERS[@]:1}"; do
  check_in "$AG258_ON_MAIN" no-commit-to-main.sh ALLOW "$cmd on main is left to the ruleset" "$cmd"
done
check_in "$AG258_ON_MAIN" no-commit-to-main.sh BLOCK 'and a commit on main is still refused' \
  'git commit -m wip'
for cmd in 'git pull' 'git pull --ff-only' 'git merge-base main dev-06' \
           'git merge-tree main dev-06' 'git merge-file a b c' \
           'git log --merges' 'git stash push -u -- notes.md' 'git stash pop'; do
  check_in "$AG258_MAIN_06" no-commit-to-main.sh ALLOW "$cmd, on dev-06" "$cmd"
done

req AG-258.2
for verb in "${AG258_ADDED[@]}"; do
  check_in "$AG258_WORK" no-commit-to-main.sh BLOCK "cd, then $verb" "cd $AG258_MAIN_06 && git $verb x"
  check_in "$AG258_WORK" no-commit-to-main.sh BLOCK "git -C, then $verb" "git -C $AG258_MAIN_06 $verb x"
  check_in "$AG258_WORK" no-commit-to-main.sh BLOCK "a wrapped $verb" "bash -c \"git $verb x\""
done
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'pushd, then merge' "pushd $AG258_MAIN_06 && git merge x"
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'popd, then merge' 'popd && git merge x'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'GIT_DIR=, then merge' \
  "GIT_DIR=$AG258_MAIN_06/.git git merge x"
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK '--git-dir, then merge' \
  "git --git-dir $AG258_MAIN_06/.git merge x"
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK '--work-tree, then merge' \
  "git --work-tree=$AG258_MAIN_06 merge x"
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'switch to a dev branch, then merge' \
  'git switch dev-05 && git merge x'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'checkout a dev branch, then rebase' \
  'git checkout dev-05 && git rebase x'
check_in "$AG258_ON_MAIN" no-commit-to-main.sh BLOCK 'and on main, cd then merge' "cd $AG258_WORK && git merge x"
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'eval around an am' 'eval "git am /tmp/patch.mbox"'
check_in "$AG258_WORK" no-commit-to-main.sh ALLOW 'prose naming the verbs beside a wrapper, with no git command' \
  'echo "I am about to merge and revert" && bash -c true'
check_in "$AG258_WORK" no-commit-to-main.sh ALLOW 'a wrapped merge-base is no merge' \
  'bash -c "git merge-base main dev-06"'
check_in "$AG258_WORK" no-commit-to-main.sh ALLOW 'a directory move with no guarded command' \
  "cd $AG258_MAIN_06 && git status"

req AG-258.3
for verb in "${AG258_ADDED[@]}"; do
  for flag in --continue --abort --skip --quit; do
    check_in "$AG258_MAIN_06" no-commit-to-main.sh ALLOW "$verb $flag on dev-06" "git $verb $flag"
  done
  for flag in --continue --abort --skip --quit; do
    check_in "$AG258_MAIN_06" no-commit-to-main.sh ALLOW "cd, then $verb $flag" \
      "cd $AG258_MAIN_06 && git $verb $flag"
  done
done
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'a continuation, then a commit' \
  'git rebase --continue && git commit -m x'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'a continuation, then a merge' \
  'git merge --abort; git merge side'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'a continuation behind a cd, then a commit' \
  "cd $AG258_MAIN_06 && git rebase --continue && git commit -m x"
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'commit has no continuation' 'git commit --continue'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'a commit message naming a continuation' \
  'git commit -m "permit rebase --continue"'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'a flag behind the first argument is no continuation' \
  'git merge side --abort'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'and a merge message naming one is a merge' \
  'git merge -m "wip --continue" side'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'a wrapped continuation is refused' \
  'bash -c "git rebase --continue"'

req AG-258.4
AG258_ADD='git worktree add --no-track -b <branch> <path>'
says "$AG258_MAIN_06" no-commit-to-main.sh 'this writes a commit on dev-06.' \
  'the refusal names the branch stood on' 'git commit -m wip'
says "$AG258_WT_05" no-commit-to-main.sh 'this writes a commit on dev-05.' \
  'the superseded one by its own name' 'git merge side'
says "$AG258_WT_05" no-commit-to-main.sh "$AG258_ADD refs/remotes/origin/dev-06" \
  'and its base is the active dev branch, not the one stood on' 'git merge side'
says "$AG258_MAIN_06" no-commit-to-main.sh "$AG258_ADD refs/remotes/origin/dev-06" \
  'the commit refusal gives the worktree command too' 'git commit -m wip'
for fragment in 'git stash push -u -- <your own files>' 'git stash pop in the new worktree' \
                'as two commands' "a bare git stash takes a person's edits too" \
                'shared by all worktrees, so pop your own entry'; do
  says "$AG258_MAIN_06" no-commit-to-main.sh "$fragment" \
    "the commit refusal says: $fragment" 'git commit -m wip'
done
says_not "$AG258_MAIN_06" no-commit-to-main.sh 'git stash' \
  'a merge has no uncommitted work to carry, and the refusal says nothing of it' 'git merge side'
says "$AG258_ON_MAIN" no-commit-to-main.sh "$AG258_ADD refs/remotes/origin/dev-06" \
  'the refusal on main gives the worktree command' 'git commit -m wip'
says_not "$AG258_ON_MAIN" no-commit-to-main.sh 'Create or switch to a dev-NN branch' \
  'and no longer sends an agent to a dev branch' 'git commit -m wip'
says "$AG258_WORK" no-commit-to-main.sh 'Run the command plainly, from your worktree branch.' \
  'a moved command is sent to the worktree branch' "cd $AG258_MAIN_06 && git merge x"
says_not "$AG258_WORK" no-commit-to-main.sh 'belongs on' \
  'and not to the branch it belongs on' "cd $AG258_MAIN_06 && git commit -m x"
says "$AG258_WORK" no-commit-to-main.sh 'Run it plainly, from your worktree branch.' \
  'a wrapped command likewise' 'bash -c "git merge x"'

# No ref of a dev branch, and the refs of dev-09 and dev-10, where a lexical
# sort and a version sort disagree, beside a local branch that shadows the
# short name of the higher one.
git init -q -b dev-05 "$AG258/noref"
git init -q -b dev-09 "$AG258/ten" \
  && git -C "$AG258/ten" $AG258_ID commit -q --allow-empty -m base \
  && git -C "$AG258/ten" update-ref refs/remotes/origin/dev-09 HEAD \
  && git -C "$AG258/ten" update-ref refs/remotes/origin/dev-10 HEAD \
  && git -C "$AG258/ten" branch origin/dev-10
[ -d "$AG258/noref/.git" ] \
  && [ "$(git -C "$AG258/ten" for-each-ref --format='%(refname:short)' refs/remotes/origin/dev-10)" = remotes/origin/dev-10 ] || {
  echo "the AG-258 ref fixtures were not built; the checks against them prove nothing" >&2
  exit 1
}
says "$AG258/noref" no-commit-to-main.sh "$AG258_ADD origin/dev-NN" \
  'with no dev ref the base is the generic origin/dev-NN' 'git commit -m wip'
says "$AG258/ten" no-commit-to-main.sh "$AG258_ADD refs/remotes/origin/dev-10" \
  'dev-10 is the active branch over dev-09, under a shadow of its short name' 'git commit -m wip'

# Every command the refusals name, run through every registered Bash hook from
# the checkout the refusal is read in, and in the worktree it sends the agent to.
XH_HOOKS=$(jq -r '.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[].command' "$SUITE_DIR/hooks.json" 2>/dev/null \
             | sed 's|.*/||; s|"$||')
every_hook "$AG258_MAIN_06" 'the worktree command the refusal names' \
  'git worktree add --no-track -b wt-new ../wt-new refs/remotes/origin/dev-06'
every_hook "$AG258_MAIN_06" 'the stash it names, from the dev branch' 'git stash push -u -- notes.md'
every_hook "$AG258_WORK" 'and the pop, in the new worktree' 'git stash pop'

# The dev refs are read when the hook refuses, and on no permitted call.
AG258_SHIM="$AG258/shim"
AG258_LOG="$AG258/for-each-ref-calls"
mkdir -p "$AG258_SHIM"
printf '#!/bin/bash\nfor a in "$@"; do\n  [ "$a" = for-each-ref ] && { printf x >> %q; break; }\ndone\nexec %q "$@"\n' \
  "$AG258_LOG" "$(command -v git)" > "$AG258_SHIM/git"
chmod +x "$AG258_SHIM/git"
ag258_reads() {  # ag258_reads <dir> <command> -- the hook's status and its reads of the refs
  local st
  : > "$AG258_LOG"
  printf '%s' "$2" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
    | ( cd "$1" && PATH="$AG258_SHIM:$PATH" "$HOOKS/no-commit-to-main.sh" >/dev/null 2>&1 )
  st=$?
  printf 'exit %s, %s read(s)' "$st" "$(wc -c < "$AG258_LOG")"
}
tok 'a permitted commit reads no dev ref' 'exit 0, 0 read(s)' "$(ag258_reads "$AG258_WORK" 'git commit -m wip')"
tok 'nor does a permitted merge on main' 'exit 0, 0 read(s)' "$(ag258_reads "$AG258_ON_MAIN" 'git merge x')"
tok 'and a refusal reads them once' 'exit 2, 1 read(s)' "$(ag258_reads "$AG258_MAIN_06" 'git commit -m wip')"

req AG-258.5
AG258_BIN="$AG258/bin"
mkdir -p "$AG258_BIN" "$AG258_MAIN_06/src/deep" "$AG258_WORK/src/deep"
printf '#!/bin/bash\nexit 1\n' > "$AG258_BIN/gh"
chmod +x "$AG258_BIN/gh"
ln -s "$AG258_MAIN_06" "$AG258/main-link"
ag258_lines() {  # ag258_lines <dir> -- the report's lines that give the worktree command
  local out
  out=$( cd "$1" && CLAUDE_PROJECT_DIR="$1" PATH="$AG258_BIN:$PATH" bash "$HOOKS/report-stale-branches.sh" 2>&1 )
  case "$out" in
    *'== branch lifecycle =='*) printf '%s' "$out" | grep -F 'git worktree add' ;;
    *) printf 'no report: %s' "$out" ;;
  esac
}
AG258_LINE='main checkout: change nothing here -- work in a worktree of your own: git worktree add --no-track -b <branch> <path> refs/remotes/origin/dev-06'
tok 'in the main checkout, one line with the active dev branch as base' \
  "$AG258_LINE" "$(ag258_lines "$AG258_MAIN_06")"
tok 'below the root of the main checkout too' "$AG258_LINE" "$(ag258_lines "$AG258_MAIN_06/src/deep")"
tok 'and through a symlink to it' "$AG258_LINE" "$(ag258_lines "$AG258/main-link/src/deep")"
tok 'a main checkout standing on the superseded branch is told the active one' \
  "$AG258_LINE" "$(ag258_lines "$AG258_MAIN_05")"
tok 'a linked worktree is told nothing' '' "$(ag258_lines "$AG258_WORK")"
tok 'nor below its root' '' "$(ag258_lines "$AG258_WORK/src/deep")"
tok 'and with no dev ref there is no line' '' "$(ag258_lines "$AG258/noref")"

req AG-258.6
tok 'the commit hook reads the dev refs in exactly one place' \
    '1' "$(dev_read_count "$HOOKS/no-commit-to-main.sh")"
tok 'and derives the branch as pinned, as the other three do' \
    "$DEV_DERIVATION" "$(dev_derivation "$HOOKS/no-commit-to-main.sh")"
beside 'the commit hook names the pairing beside its derivation' \
  "$HOOKS/no-commit-to-main.sh" "$PAIRING"
beside 'and says where the argument is made' "$HOOKS/no-commit-to-main.sh" "$POINTER"
tok 'and does not argue it again' \
    '0' "$(prose_occurrences "$HOOKS/no-commit-to-main.sh" "$ARGUMENT")"
tok 'the report defines canonical_dir exactly once' \
    '1' "$(grep -c '^canonical_dir() {$' "$HOOKS/report-stale-branches.sh")"
tok 'and as pinned, as the two guards do' \
    "$CANONICAL_DIR" "$(canonical_dir_text "$HOOKS/report-stale-branches.sh")"
sourced_to_end
