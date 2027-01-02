#!/bin/bash
# THE ISSUE FILE OF AG-199: a command substitution in double quotes, written as
# the value in front of a command, does not hide the command behind it.
#
# Why: a line holding a substitution in double quotes is cut without regard to
# quotes, so that the substitution is read as the command it is. The segment
# behind it then opened with the closing quote of the value, which the readers
# behind the cut took as opening a span to the end of the line, so
# `GH_TOKEN="$(cat t)" gh pr merge 5` was permitted by all four boundary hooks.
# cs_split reads such a command a second time, with the substitution as a bare
# `$`; lib/command-scan.sh argues it under WHAT A CUT LEAVES.
#
# THE `was` OF EVERY FLIP was measured at 1ae6951, the commit this was built on,
# by feeding the command to the hook on stdin in the directory named here. The
# stale-branch rows were measured in the suite's own stale worktree: the triage
# of the issue had no such worktree to ask.

section "=== issue AG-199: a quoted substitution in front of a command does not hide it ==="

needs ON_MAIN PUSH_WT WT_STALE WT_WORK

requirement AG-199.1 <<'REQ'
- text: The four boundary hooks read the command behind a value that holds a
  command substitution in double quotes -- an assignment, an env assignment, or
  the value of a wrapper's option -- as they read it when the value is
  unquoted: `$( )` and backticks, in a value or in a part of one, several
  values, a substitution nested in a substitution, text behind the substitution
  inside the same quotes, a separator among it, and a command that itself stands
  inside a substitution in quotes.
- from: AG-199
- kind: defect-permitting
- status: active
REQ
requirement AG-199.2 <<'REQ'
- text: pytest-via-uv-group.sh and alembic-via-uv-group.sh read the command
  behind such a value too: a bare pytest or alembic behind it is refused, and a
  uv run behind it is asked for its group.
- from: AG-199
- kind: defect-permitting
- status: active
REQ
requirement AG-199.3 <<'REQ'
- text: The second reading adds to what is refused and takes nothing away, and
  it reads the value as a value. A later command is not read against an earlier
  one's value, words behind a value that is another command's argument stay
  that command's arguments, a command permitted with its value
  stays permitted, and what was refused before -- the unquoted spellings, a
  command behind a separator, and prose naming a command behind a separator
  inside a string -- is refused as it was.
- from: AG-199
- kind: defect-refusing
- status: active
REQ
requirement AG-199.4 <<'REQ'
- text: What cs_split prints for the second readings stays linear in the line:
  at most eight of each command, each ending where its command does, eight
  between all the texts read from inside a substitution, and none there past
  where something closes.
- from: AG-199
- kind: defect-permitting
- status: active
- direction: static: it reads what cs_split prints
- note: A hook that runs past its timeout permits, and a hook starts a process
  for each line cs_split prints.
REQ
requirement AG-199.5 <<'REQ'
- text: These are still permitted: a command behind a value that holds a line
  break, one behind eight quoted values and then one that nests a substitution
  holding a blank, one behind a nested substitution that holds a separator and
  opens a quote before it closes, and one inside a substitution behind fifteen
  others that hold a quote.
- from: AG-199
- kind: defect-permitting
- status: active
- direction: permit-only: it pins what is left unread
- note: Quote state is per line, the eight and the fifteen are the bounds of
  AG-199.4, and the nesting is what reading no paren costs. None is a verdict
  anyone wants; closing one turns its row red.
REQ
shape_pin 'AG-199.1 AG-199.2 AG-199.3 AG-199.4:static AG-199.5:permit-only'

# ---- THE ROWS OF THE ISSUE ----
req AG-199.1
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'a token read by a substitution, in front of a merge' \
  'GH_TOKEN="$(cat t)" gh pr merge 5'
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'and read by backticks' \
  'GH_TOKEN="`cat t`" gh pr merge 5'
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'two such values' \
  'GH_TOKEN="$(cat t)" GH_HOST="$(h)" gh pr merge 5'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'an assignment in front of a push of every branch' \
  'A="$(d)" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'and of a push to main' 'A="$(d)" git push origin main'
flip "$ON_MAIN" no-commit-to-main.sh ALLOW BLOCK 'the same push to main, on main' \
  'A="$(d)" git push origin main'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'a substitution in the middle of a value' \
  'A="x$(d)y" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'two assignments' 'A="$(d)" B="$(e)" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'a substitution nested in a substitution' \
  'A="$(echo "$(d)")" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'an env assignment' 'env A="$(d)" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'the value of a wrapper option' \
  'sudo -u "$(whoami)" git push --all origin'
flip "$ON_MAIN" no-commit-to-main.sh ALLOW BLOCK 'an author name, in front of a commit on main' \
  'GIT_AUTHOR_NAME="$(id -un)" git commit -m x'
flip "$ON_MAIN" no-commit-to-main.sh ALLOW BLOCK 'and read by backticks' \
  'GIT_AUTHOR_NAME="`id -un`" git commit -m x'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'text behind the substitution inside the quotes' \
  'A="$(d) x" git push --all origin'

# THE STALE BRANCH, which the triage did not measure.
flip "$WT_STALE" no-work-on-stale-branch.sh ALLOW BLOCK 'an author name, in front of a commit on a stale branch' \
  'GIT_AUTHOR_NAME="$(id -un)" git commit -m x'
flip "$WT_STALE" no-work-on-stale-branch.sh ALLOW BLOCK 'and read by backticks' \
  'GIT_AUTHOR_NAME="`id -un`" git commit -m x'
flip "$WT_STALE" no-work-on-stale-branch.sh ALLOW BLOCK 'in front of a cherry-pick' \
  'GIT_AUTHOR_NAME="$(id -un)" git cherry-pick abc'
flip "$WT_STALE" no-work-on-stale-branch.sh ALLOW BLOCK 'and of a rebase' 'A="$(d)" git rebase work'

# WHERE THE SECOND READING IS BUILT FROM. Each row is what one rule of it
# decides, and mutate-hooks.sh breaks them one at a time.
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'a lone quote inside the substitution turns the parity' \
  'GH_TOKEN="$(cat t | tr -d '\''"'\'')" gh pr merge 5'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'an option of the wrapper behind the value' \
  'sudo -u "$(whoami)" -H git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'a | inside a nested substitution' \
  'A="$(echo "$(a | b)")" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'three substitutions one inside another' \
  'A="$(echo "$(echo "$(d)")")" git push --all origin'
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'behind another command whose argument holds one' \
  'echo "$(date)"; GH_TOKEN="$(cat t)" gh pr merge 5'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'a later value whose nesting holds a blank' \
  'A="$(d)" Z="$(echo "$(x y)")" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'and seven values in front of it' \
  'A="$(d)" B="$(d)" C="$(d)" D="$(d)" E="$(d)" F="$(d)" G="$(d)" Z="$(echo "$(x y)")" git push --all origin'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'cuts with no quote behind them are not counted' \
  'A="$(d)$(d)$(d)$(d)$(d)$(d)$(d)$(d)" Z="$(echo "$(x y)")" git push --all origin'

# A SEPARATOR IN THE VALUE, behind the substitution.
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'a ; in the value behind the substitution' \
  'A="$(d);x" git push --all origin'
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'and one that ends the value' \
  'GH_TOKEN="$(cat t);" gh pr merge 5'
flip "$ON_MAIN" no-commit-to-main.sh ALLOW BLOCK 'and an & in it' \
  'GIT_AUTHOR_NAME="$(id -un) & co" git commit -m x'

# INSIDE A SUBSTITUTION IN QUOTES, whose own quotes are counted from its start.
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'a merge inside a substitution in quotes' \
  'x="$(GH_TOKEN="$(cat t)" gh pr merge 5)"'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'and a push, with a command behind the whole' \
  'out="$(A="$(d)" git push --all origin 2>&1)"; echo "$out"'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'and one behind the value of a wrapper option' \
  'out="$(sudo -u "$(whoami)" git push --all origin)"'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'three substitutions deep' \
  'y="$(x="$(echo "$(A="$(d)" git push --all origin)")")"'
flip "$SUITE_DIR" no-pr-decisions.sh ALLOW BLOCK 'inside backticks in quotes' \
  'x="`GH_TOKEN="$(t)" gh pr merge 5`"'
# A substitution with no quote in it uses none of the fifteen.
AG199_PLAIN=$(printf '"$(d)" %.0s' {1..15})
AG199_QUOTED=$(printf '"$(x "y")" %.0s' {1..14})
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'behind fifteen plain substitutions' \
  "echo $AG199_PLAIN; "'out="$(A="$(d)" git push --all origin)"'
flip "$PUSH_WT" no-git-push.sh ALLOW BLOCK 'and behind fourteen that hold a quote' \
  "echo $AG199_QUOTED; "'out="$(A="$(d)" git push --all origin)"'

# ---- THE CONVENTION HOOKS ----
req AG-199.2
flip "$SUITE_DIR" pytest-via-uv-group.sh ALLOW BLOCK 'a bare pytest behind a value' \
  'PYTHONPATH="$(pwd)" pytest tests/'
flip "$SUITE_DIR" alembic-via-uv-group.sh ALLOW BLOCK 'and a bare alembic' \
  'A="$(d)" alembic upgrade head'
flip "$SUITE_DIR" pytest-via-uv-group.sh ALLOW BLOCK 'a uv run with no group behind a value' \
  'uv run --directory "$(pwd)" pytest'
check pytest-via-uv-group.sh ALLOW 'and one that names its group' \
  'uv run --group test --directory "$(pwd)" pytest'
check alembic-via-uv-group.sh ALLOW 'and the same of alembic' \
  'uv run --group migrations --directory "$(pwd)" alembic upgrade head'

# ---- WHAT KEEPS ITS VERDICT ----
# Permitted, with the value read as the value it is: the permitting side of
# AG-199.1 too, which the two own-branch pushes are.
req AG-199.1 AG-199.3
check_in "$PUSH_WT" no-git-push.sh ALLOW 'an own-branch push behind a value' \
  "A=\"\$(d)\" git push origin $PUSH_BRANCH"
check_in "$PUSH_WT" no-git-push.sh ALLOW 'and behind the value of a wrapper option' \
  "sudo -u \"\$(whoami)\" git push origin $PUSH_BRANCH"
req AG-199.3
check_in "$PUSH_WT" no-git-push.sh ALLOW 'words behind a value that is an argument of echo' \
  'echo "$(date)" git push --all origin'
check pytest-via-uv-group.sh ALLOW 'and of grep' 'grep -rn "$(cat pat)" pytest'
# The substitution is written as `$` and not dropped: dropped, this push would
# name no branch, and on main that is refused.
check_in "$ON_MAIN" no-commit-to-main.sh ALLOW 'a push naming its branch by a substitution' \
  'git push origin "$(git branch --show-current)" --follow-tags'
check no-pr-decisions.sh ALLOW 'a comment whose body a file holds' 'gh pr comment 5 --body "$(cat f)"'
check no-pr-decisions.sh ALLOW 'and an issue with two such texts' \
  'gh issue create --title "$(cat t)" --body "$(cat b)"'
check_in "$WT_WORK" no-work-on-stale-branch.sh ALLOW 'a commit behind a value, on a branch with work of its own' \
  'GIT_AUTHOR_NAME="$(id -un)" git commit -m x'

# A later command is not read against an earlier one's value: a ) in its quoted
# argument reads nothing back.
check no-pr-decisions.sh ALLOW 'a quoted ) in a later command' \
  'x="$(date)"; echo "smile :)" gh pr merge 5'
check_in "$PUSH_WT" no-git-push.sh ALLOW 'the same behind &&' \
  'x="$(date)" && echo "ok :)" git push --all origin'
check pytest-via-uv-group.sh ALLOW 'and a pattern searched for' 'R="$(pwd)"; grep -rn "upgrade()" pytest'
check alembic-via-uv-group.sh ALLOW 'and another' 'x="$(date)"; grep -rn "def upgrade()" alembic migrations'

# The controls of the issue, refused before this.
check no-pr-decisions.sh BLOCK 'the value unquoted' 'GH_TOKEN=$(cat t) gh pr merge 5'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'unquoted in front of a push' 'A=$(d) git push --all origin'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'in single quotes, which is no substitution' \
  "A='\$(d)' git push --all origin"
check_in "$ON_MAIN" no-commit-to-main.sh BLOCK 'unquoted in front of a commit on main' \
  'GIT_AUTHOR_NAME=$(id -un) git commit -m x'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'behind a ; of its own' 'X="$(d)"; git push --all origin'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'behind an && of its own' 'X="$(d)" && git push --all origin'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'behind a cd to a substitution' \
  'cd "$(git rev-parse --show-toplevel)" && git push --all origin'
check no-pr-decisions.sh BLOCK 'and a merge behind the same cd' \
  'cd "$(git rev-parse --show-toplevel)" && gh pr merge 5'
check no-pr-decisions.sh BLOCK 'a merge whose number a substitution reads' \
  'gh pr merge "$(gh pr list --json number -q .[0].number)"'

# The prose controls: refused before this and unchanged, since the second
# reading takes nothing away. Each is the quote-blind cut's own refusal.
check_in "$PUSH_WT" no-git-push.sh BLOCK 'prose: a message naming a push behind a substitution' \
  'git commit -m "note $(date) then git push --all origin"'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'prose: and behind a ; in the message' \
  'git commit -m "x $(d) y; git push --all origin"'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'prose: an echo naming a push behind &&' \
  'echo "a $(d) b && git push --all origin"'
check no-pr-decisions.sh BLOCK 'prose: a comment naming a merge behind a ;' \
  'gh issue comment 5 --body "ran $(x); gh pr merge 5 later"'
check no-pr-decisions.sh BLOCK 'prose: a merge behind backticks in a string' 'echo "`d` && gh pr merge 5"'

# ---- WHAT THE READINGS ADD IS BOUNDED ----
req AG-199.4
tok 'a value is read a second time, the substitution a bare $' \
  $'A=$\nd\n?git?push\ngit push' "$(printf '%s\n' 'A="$(d)" git push' | cs_split)"
# Two hundred commands on one line, each with a value: a reading that ran to the
# end of the line and not of its command would print a hundred times the line.
ag199_within() {  # ag199_within <label> <line> <times> -- cs_split prints at most that many times the line
  local out
  out=$(printf '%s\n' "$2" | cs_split | wc -c)
  tok "$1" yes "$([ "$out" -gt "${#2}" ] && [ "$out" -le $(( ${#2} * $3 )) ] && echo yes || echo "$out bytes of ${#2}")"
}
ag199_repeat() {  # ag199_repeat <count> <text>
  local i out=
  for ((i = 0; i < $1; i++)); do out+=$2; done
  printf '%s' "$out"
}
ag199_within 'a reading ends where its command does' "$(ag199_repeat 200 'x "$(d)" y; ')" 4
ag199_within 'and one command is read a bounded number of times' "x $(ag199_repeat 200 '"$(d)" ')" 12
ag199_within 'and the substitutions read from inside add a bounded number between them' \
  "$(ag199_repeat 200 'x="$(A="$(d)" a)"; ')" 20
# Past where a substitution read from inside closes, its quotes are turned and
# nothing is taken from it: taken, this line would print two lines more.
tok 'nothing is read from inside past where the substitution closes' \
  $'echo "$\ncat "f"\n"\nx=$\ny\ngit push' "$(printf '%s\n' 'echo "$(cat "f")"; x=$(y); z="w" git push' | cs_split)"

# ---- NOT READ ----
req AG-199.5
check_in "$PUSH_WT" no-git-push.sh ALLOW 'not read: a value that holds a line break' \
  $'A="$(\nd\n)" git push --all origin'
check_in "$PUSH_WT" no-git-push.sh ALLOW 'not read: eight values and then a nesting that holds a blank' \
  'A="$(d)" B="$(d)" C="$(d)" D="$(d)" E="$(d)" F="$(d)" G="$(d)" H="$(d)" Z="$(echo "$(x y)")" git push --all origin'
check_in "$PUSH_WT" no-git-push.sh ALLOW 'not read: a nesting with a separator and a quote before it closes' \
  'A="$(a "$(b | grep "c")")" git push --all origin'
check_in "$PUSH_WT" no-git-push.sh ALLOW 'not read: inside a substitution behind fifteen that hold a quote' \
  "echo \"\$(x \"y\")\" $AG199_QUOTED; "'out="$(A="$(d)" git push --all origin)"'

sourced_to_end
