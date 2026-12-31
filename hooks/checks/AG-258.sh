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
# latter with a stand-in `gh` that fails, in throwaway repositories: a pair that
# holds each of the dev branches in each kind of checkout, and others for the
# base a refusal names and for branch names at the edges of `dev-<digits>`.
# Nothing here reaches a network: the remote-tracking refs are written with
# update-ref.
#
# WHAT IT TAKES FROM ELSEWHERE: $FIXTURES, $HOOKS and $SUITE_DIR from the
# driver, and from its prelude $DEV_DERIVATION, $CANONICAL_DIR, $PAIRING,
# $ARGUMENT and $POINTER, which the unsplit file holds the other copies to.

section "=== issue AG-258: no commit on a dev-NN branch ==="

needs DEV_DERIVATION CANONICAL_DIR PAIRING POINTER ARGUMENT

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
  they cover `commit`, whatever branch is checked out. The wrapper rule is a
  loose match on raw text that asks for `git` in front of the verb, anywhere in
  a word, with git's own options between the two: so a wrapped read that only
  names a verb is refused too, and prose holding those words with no `git` in
  front of them is permitted beside a wrapper.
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
  and wrapper refusals send it to its worktree branch, and no refusal reads as
  leave to commit on a `dev-NN` branch, each being pinned whole. For a pull of
  the agent's own that stopped on a conflict the `git commit` refusal names
  `git merge --abort` and no continuation. Every command a refusal names passes
  every registered Bash hook. The active dev branch is read only when the hook
  refuses.
- from: AG-258
- kind: defect-refusing
- status: active
REQ
requirement AG-258.5 <<'REQ'
- text: `report-stale-branches.sh` prints one line with the worktree command,
  its base the active dev branch, when the session stands in the main checkout
  of the project's repository, at its root, below it or through a symlink.
  Where it stands is the `cwd` of the hook's input, or, with none to read, the
  directory the report runs in; the project directory does not say it. It
  prints no such line in a linked worktree, in another repository or outside
  one, nor where no active dev branch can be read.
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
requirement AG-258.7 <<'REQ'
- text: `no-commit-to-main.sh` asks nothing of a fragment that does not open
  with `git`, and of a `git` command that writes no commit as many questions as
  it asked before the other writers were added. A hook that outruns its
  timeout permits, so what it costs per command is part of what it refuses.
- from: AG-258
- kind: defect-permitting
- status: active
- direction: static: it counts the processes the hook starts
REQ
shape_pin 'AG-258.1 AG-258.2 AG-258.3 AG-258.4 AG-258.5:static AG-258.6:static AG-258.7:static'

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

# Branch names at the edges of dev-<digits>, on unborn branches.
for spec in seven:dev-7 hundred:dev-100 slash:feature/dev-05; do
  git init -q -b "${spec#*:}" "$AG258/${spec%%:*}"
  [ "$(git -C "$AG258/${spec%%:*}" branch --show-current 2>/dev/null)" = "${spec#*:}" ] || {
    echo "the AG-258 fixture ${spec%%:*} is not on ${spec#*:}; the checks against it prove nothing" >&2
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
check_in "$AG258/seven" no-commit-to-main.sh BLOCK 'dev-7, of one digit' 'git commit -m wip'
check_in "$AG258/hundred" no-commit-to-main.sh BLOCK 'dev-100, of three' 'git merge side'
check_in "$AG258/slash" no-commit-to-main.sh ALLOW 'feature/dev-05 is no dev-NN branch' \
  'git commit -m wip'
# Every command of a line is judged, not the first that writes or pushes.
check_in "$AG258_ON_MAIN" no-commit-to-main.sh BLOCK 'on main, a commit behind a merge' \
  'git merge side && git commit -m x'
check_in "$AG258_ON_MAIN" no-commit-to-main.sh BLOCK 'and a push of main behind one' \
  'git merge side && git push origin main'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'a push of main behind a rebase' \
  'git rebase side; git push origin main'
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'on dev-06, a commit behind a push' \
  'git push origin work && git commit -m x'
# The fragments that open with no `git` are asked nothing, and a git command
# among them is judged all the same.
AG258_ECHOES=$(printf 'echo %s\n' {1..20})
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'a commit behind twenty commands that are not git' \
  "$AG258_ECHOES
git commit -m wip"
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'and a push of main behind them' \
  "$AG258_ECHOES
git push origin main"
check_in "$AG258_MAIN_06" no-commit-to-main.sh BLOCK 'an indented merge behind a command that is not git' \
  $'echo a\n\t  git merge side'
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
# git's own options between `git` and the verb, inside the wrapper.
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'a wrapped merge behind git -C' \
  'bash -c "git -C ../r merge side"'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'a wrapped commit behind git -C' \
  'bash -c "git -C ../r commit -m x"'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'a wrapped push behind --no-pager' \
  'bash -c "git --no-pager push --all origin"'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'a wrapped am behind git -c' \
  'sh -c "git -c a.b=c am /tmp/patch.mbox"'
# THE COST OF THE LOOSE MATCH, taken knowingly and pinned: a read that names a
# verb, and `git` found inside a longer word.
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'accepted cost: a wrapped read naming a verb' \
  'bash -c "git log --grep merge"'
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'accepted cost: git inside a longer word' \
  'bash -c true && echo "a legit merge"'
# And why no word boundary is asked for in front of `git`: in the raw text of an
# escaped newline the letter `n` stands there.
check_in "$AG258_WORK" no-commit-to-main.sh BLOCK 'a commit behind an escaped newline in a wrapper' \
  "bash -c \$'true\\ngit commit -m x'"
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
check_in "$AG258_MAIN_06" no-commit-to-main.sh ALLOW 'a continuation behind a global option' \
  'git -c core.editor=true rebase --continue'
check_in "$AG258_MAIN_06" no-commit-to-main.sh ALLOW 'behind a valueless one' 'git --no-pager merge --abort'
check_in "$AG258_MAIN_06" no-commit-to-main.sh ALLOW 'and with a redirect behind the flag' \
  'git merge --abort 2>&1'
check_in "$AG258_MAIN_06" no-commit-to-main.sh ALLOW 'and a comment behind it' \
  'git rebase --continue # the conflicts are fixed'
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

# Each refusal whole, so that no sentence added to one or taken from it can read
# as leave to commit on a dev-NN branch without a check going red.
AG258_WORKTREE="$AG258_ADD refs/remotes/origin/dev-06"
AG258_DEV_SAYS="Blocked: this writes a commit on dev-06. An agent commits on no dev-NN branch: it works on a worktree branch of its own, and the work reaches dev-NN by pull request. Make one with: $AG258_WORKTREE"
AG258_CARRY_SAYS="To carry uncommitted work over, run as two commands: git stash push -u -- <your own files>, then git stash pop in the new worktree. Name only your own files, since a bare git stash takes a person's edits too, and the stash is shared by all worktrees, so pop your own entry. If a git pull you ran stopped on a conflict here, git merge --abort undoes it; a stash cannot carry unmerged files."
says_exactly "$AG258_MAIN_06" no-commit-to-main.sh "$AG258_DEV_SAYS" \
  'the dev-NN refusal of a merge, whole' 'git merge side'
says_exactly "$AG258_MAIN_06" no-commit-to-main.sh "$AG258_DEV_SAYS $AG258_CARRY_SAYS" \
  'the dev-NN refusal of a commit, whole' 'git commit -m wip'
says_exactly "$AG258_ON_MAIN" no-commit-to-main.sh \
  "Blocked: committing to main. main is only ever updated by pull request, and an agent commits on no dev-NN branch either. Work on a worktree branch of your own: $AG258_WORKTREE" \
  'the refusal on main, whole' 'git commit -m wip'
says_exactly "$AG258_WORK" no-commit-to-main.sh \
  'Blocked: this command moves git somewhere else before writing a commit or pushing, so whether it lands on main or on a dev-NN branch cannot be judged from here. main is closed to everything but a pull request, and an agent commits on no dev-NN branch. Run the command plainly, from your worktree branch.' \
  'the refusal of a moved command, whole' "cd $AG258_MAIN_06 && git merge x"
says_exactly "$AG258_WORK" no-commit-to-main.sh \
  'Blocked: a git command that writes a commit or pushes is inside a shell wrapper. Which branch it lands on cannot be read through a quoted payload. Run it plainly, from your worktree branch.' \
  'the refusal of a wrapped command, whole' 'bash -c "git merge x"'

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
every_hook "$AG258_MAIN_06" 'the abort it names for a pull that stopped' 'git merge --abort'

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
# <dir> is where the report runs; the project directory is <dir> too unless one
# is named, and the hook input on stdin is empty unless one is given.
ag258_lines() {  # ag258_lines <dir> [<project> [<input>]] -- the report's lines that give the worktree command
  local out
  out=$( cd "$1" && printf '%s' "${3-}" \
         | CLAUDE_PROJECT_DIR="${2:-$1}" PATH="$AG258_BIN:$PATH" bash "$HOOKS/report-stale-branches.sh" 2>&1 )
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
# The project directory is where the session was started, not where it stands.
tok 'in a linked worktree of a session started in the main checkout, no line' \
  '' "$(ag258_lines "$AG258_WORK" "$AG258_MAIN_06")"
tok 'and in the main checkout of one started in a worktree, the line' \
  "$AG258_LINE" "$(ag258_lines "$AG258_MAIN_06" "$AG258_WORK")"
tok 'in another repository, no line' '' "$(ag258_lines "$AG258_MAIN_05" "$AG258_MAIN_06")"
tok 'outside any repository, none' '' "$(ag258_lines "$AG258" "$AG258_MAIN_06")"
# And the input says where the session stands, over the directory the hook runs
# in: the desktop app runs a worktree session's hooks in the main checkout.
ag258_input() {  # ag258_input <cwd> -- a SessionStart input naming it
  jq -cn --arg d "$1" '{hook_event_name:"SessionStart",source:"startup",cwd:$d}'
}
tok 'an input naming a worktree, read in the main checkout: no line' \
  '' "$(ag258_lines "$AG258_MAIN_06" "$AG258_MAIN_06" "$(ag258_input "$AG258_WORK")")"
tok 'an input naming the main checkout, read in a worktree: the line' \
  "$AG258_LINE" "$(ag258_lines "$AG258_WORK" "$AG258_MAIN_06" "$(ag258_input "$AG258_MAIN_06/src/deep")")"
tok 'an input naming a directory that is not there: no line' \
  '' "$(ag258_lines "$AG258_MAIN_06" "$AG258_MAIN_06" "$(ag258_input "$AG258/gone")")"
tok 'an input with no cwd leaves the directory the report runs in' \
  "$AG258_LINE" "$(ag258_lines "$AG258_MAIN_06" "$AG258_MAIN_06" '{}')"
tok 'and so does one that is no JSON' \
  "$AG258_LINE" "$(ag258_lines "$AG258_MAIN_06" "$AG258_MAIN_06" 'not json')"
# A stdin nothing closes: the read is given its budget and no more, so the
# report is printed well inside the six seconds it is allowed here.
tok 'an input that never ends holds the report for its budget only' "$AG258_LINE" "$(
  cd "$AG258_MAIN_06" \
    && CLAUDE_PROJECT_DIR="$AG258_MAIN_06" PATH="$AG258_BIN:$PATH" \
       timeout 6 bash "$HOOKS/report-stale-branches.sh" 2>&1 < <(exec sleep 8 2>/dev/null) \
    | grep -F 'git worktree add')"
# Neither directory resolves: two empty answers are not one checkout. A stand-in
# git answers --git-common-dir with a directory that is not there.
mkdir -p "$AG258/nocommon"
printf '#!/bin/bash\n[[ $* == *--git-common-dir* ]] && { echo /nonexistent/common; exit 0; }\nexec %q "$@"\n' \
  "$(command -v git)" > "$AG258/nocommon/git"
cp "$AG258_BIN/gh" "$AG258/nocommon/gh"
chmod +x "$AG258/nocommon/git"
tok 'where neither git directory resolves, no line' 'report, no line' "$(
  out=$( cd "$AG258" \
         && CLAUDE_PROJECT_DIR="$AG258_MAIN_06" PATH="$AG258/nocommon:$PATH" \
            bash "$HOOKS/report-stale-branches.sh" 2>&1 </dev/null )
  case "$out" in
    *'git worktree add'*) printf '%s' "$out" | grep -F 'git worktree add' ;;
    *'active dev branch: origin/dev-06'*) printf 'report, no line' ;;
    *) printf 'no report: %s' "$out" ;;
  esac)"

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

req AG-258.7
# What the hook costs, counted as the awk processes it starts beyond those of a
# plain commit on a worktree branch, where every loop runs to its end.
AG258_AWK_SHIM="$AG258/awk-shim"
AG258_AWK_LOG="$AG258/awk-calls"
mkdir -p "$AG258_AWK_SHIM"
printf '#!/bin/bash\nprintf x >> %q\nexec %q "$@"\n' "$AG258_AWK_LOG" "$(command -v awk)" \
  > "$AG258_AWK_SHIM/awk"
chmod +x "$AG258_AWK_SHIM/awk"
ag258_awks() {  # ag258_awks <command> -- the hook's status and its awk processes
  local st
  : > "$AG258_AWK_LOG"
  printf '%s' "$1" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
    | ( cd "$AG258_WORK" && PATH="$AG258_AWK_SHIM:$PATH" "$HOOKS/no-commit-to-main.sh" >/dev/null 2>&1 )
  st=$?
  printf '%s %s' "$st" "$(wc -c < "$AG258_AWK_LOG")"
}
ag258_more() {  # ag258_more <command> -- the status, and the processes beyond the plain commit's
  local base got
  base=$(ag258_awks 'git commit -m wip')
  got=$(ag258_awks "$1")
  printf 'exit %s, %s more' "${got% *}" "$(( ${got#* } - ${base#* } ))"
}
# A command with no git is spared every question the plain commit is asked.
tok 'a command with no git in it is asked nothing' 'exit 0, -7 more' \
  "$(ag258_more 'echo a')"
tok 'twenty commands that are not git cost it no process' 'exit 0, 0 more' \
  "$(ag258_more "$AG258_ECHOES
git commit -m wip")"
tok 'twenty git commands that write no commit cost it six each' 'exit 0, 120 more' \
  "$(ag258_more "$(printf 'git log %s\n' {1..20})
git commit -m wip")"
sourced_to_end
