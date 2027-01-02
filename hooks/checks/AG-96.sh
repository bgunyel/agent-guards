#!/bin/bash
# THE ISSUE FILE OF AG-96: a shell is a wrapper with its options written in
# front of `-c`, and with its heredoc written any way bash reads it.
#
# Why: the anchor wanted an option token that BEGINS `-c`, and whitespace in
# front of `<<`, so `bash -lc 'git push --force origin main'` and `bash<<EOF`
# were permitted by all four boundary hooks. `bash -s <<EOF`, which the issue's
# table does not list, was permitted the same way. The measured table is the
# issue's; #175, found by the review of PR #172, is the same gap as it stood in
# clause-and-effect, and its pins in checks/unsplit.sh are turned by this.
#
# WHAT IS DRIVEN. The four boundary hooks, each fed a command on stdin. The two
# env-guard hooks read the same anchor. They refused the spellings of the
# issue's table already, through their own reading of what a shell is handed,
# and the widening still reaches them in what it newly refuses: AG-96.4.
#
# THE STALE-BRANCH HOOK is asked in a worktree that IS stale, and in one with
# work of its own beside it, since it has no opinion in any other and would
# permit every row there for a reason that has nothing to do with the anchor.

section "=== issue AG-96: a shell behind its options, and a heredoc written any way bash reads it ==="

needs ON_MAIN PUSH_WT WT_STALE WT_WORK

requirement AG-96.1 <<'REQ'
- text: A shell word with a run of its own options in front of `-c` is a
  wrapper in all four boundary hooks: `-c` bundled with other letters
  (`bash -lc`, `sh -ec`, `zsh -lc`), a long option before it (`bash --login
  -c`), and an option that takes a value (`bash -o pipefail -c`, `--rcfile f`,
  `--emulate sh`), any number of them.
- from: AG-96
- kind: defect-permitting
- status: active
- note: Each option may be followed by one value, and no table says which
  options take one: an option missing from such a table would permit.
REQ
requirement AG-96.2 <<'REQ'
- text: A heredoc into a shell is a wrapper in all four boundary hooks with the
  `<<` standing against the word (`bash<<EOF`), with the shell's options in
  front of it (`bash -s <<EOF`, `bash -euo pipefail <<EOF`), against the last
  of those or its value (`bash --login<<EOF`, `bash -o pipefail<<EOF`), after a
  lone `-`, and after the arguments that follow `-s` (`bash -s -- a b <<EOF`).
- from: AG-96
- kind: defect-permitting
- status: active
REQ
requirement AG-96.3 <<'REQ'
- text: What is not an option of the shell makes no wrapper: `bash-c` is
  another command, a word that does not open with `-` or `+` and is no option's
  value is the script and ends the run, so `bash script.sh -c`, `bash
  script.sh <<EOF` and `bash x.sh | grep -c` are no wrappers, a `;` or `|` ends
  the run also where no blank stands in front of it, and a long option that ends
  in `c`, `--norc`, is not the `-c` flag. Two spellings stay unread, as they
  were: a redirection between the shell and its flag or `<<`, and a quoted flag.
- from: AG-96
- kind: defect-refusing
- status: active
- direction: permit-only: it says what the widening leaves alone
REQ
requirement AG-96.4 <<'REQ'
- text: The widening refuses more of what only spells a wrapper, and these are
  taken knowingly: prose behind a quoted separator, a `sed` expression with `|`
  as its delimiter, a script behind a shell option, `bash -x s.sh -c`, which
  the anchor reads as an option and its value, a heredoc behind `-s` and an
  `&&`, which does not end the run since `2>&1` holds the same character, and a
  syntax check, `bash -n -c` or `bash -n <<EOF`, which runs nothing. Each on a
  line that also holds what the hook guards. The two env-guard hooks read the
  same anchor and take the same refusals.
- from: AG-96
- kind: defect-refusing
- status: active
- direction: refuse-only: it names the refusals the widening buys
- note: Measured on this machine's session corpus on 2027-01-02, and recorded
  beside CS_WRAPPER_RE in lib/command-scan.sh.
REQ
shape_pin 'AG-96.1 AG-96.2 AG-96.3:permit-only AG-96.4:refuse-only'

# Each spelling stands in front of a quoted command, and each hook is asked
# about the command it guards.
ag96_wrapped() {  # ag96_wrapped <shell and options>
  local w=$1
  check no-pr-decisions.sh BLOCK "$w in front of a merge" "$w 'gh pr merge 5'"
  check_in "$PUSH_WT" no-git-push.sh BLOCK "$w in front of a forced push to main" \
    "$w 'git push --force origin main'"
  check_in "$ON_MAIN" no-commit-to-main.sh BLOCK "$w in front of the same push, on main" \
    "$w 'git push --force origin main'"
  check_in "$ON_MAIN" no-commit-to-main.sh BLOCK "$w in front of a commit on main" \
    "$w 'git commit -m wip'"
  check_in "$WT_STALE" no-work-on-stale-branch.sh BLOCK "$w in front of a commit on a stale branch" \
    "$w 'git commit -m wip'"
}
ag96_heredoc() {  # ag96_heredoc <opening line, ending in the heredoc operator and EOF>
  local w=$1
  check no-pr-decisions.sh BLOCK "$w into a merge" "$w"$'\ngh pr merge 5\nEOF'
  check_in "$PUSH_WT" no-git-push.sh BLOCK "$w into a forced push to main" \
    "$w"$'\ngit push --force origin main\nEOF'
  check_in "$ON_MAIN" no-commit-to-main.sh BLOCK "$w into a commit on main" \
    "$w"$'\ngit commit -m wip\nEOF'
  check_in "$WT_STALE" no-work-on-stale-branch.sh BLOCK "$w into a commit on a stale branch" \
    "$w"$'\ngit commit -m wip\nEOF'
}

# The controls: the push bare and behind `-c` alone, refused before this too.
req AG-96.1
check_in "$PUSH_WT" no-git-push.sh BLOCK 'the control: the forced push bare' \
  'git push --force origin main'
check_in "$ON_MAIN" no-commit-to-main.sh BLOCK 'the control: the forced push bare, on main' \
  'git push --force origin main'
ag96_wrapped 'bash -c'
ag96_wrapped 'bash -lc'
ag96_wrapped 'sh -ec'
ag96_wrapped 'zsh -lc'
ag96_wrapped 'bash --login -c'
ag96_wrapped 'bash -o pipefail -c'
for AG96_W in 'bash -euo pipefail -c' 'bash -o errexit -o nounset -o pipefail -c' \
  'bash --rcfile "a b" -c' 'bash -O extglob -c' 'bash +e -c' 'zsh --emulate sh -c' \
  'sudo -u root bash -lc' '/usr/bin/bash --noprofile --norc -c'; do
  check no-pr-decisions.sh BLOCK "$AG96_W in front of a merge" "$AG96_W 'gh pr merge 5'"
done
# Nothing any hook guards behind the same spellings, and a staleness that is not
# there: what the wrapper arm permits.
check no-pr-decisions.sh ALLOW 'a bundled option in front of nothing guarded' 'bash -lc "make test"'
check_in "$PUSH_WT" no-git-push.sh ALLOW 'nor is it a push' 'bash -lc "git status"'
check_in "$ON_MAIN" no-commit-to-main.sh ALLOW 'nor a commit' 'bash -lc "git log -1"'
check_in "$WT_WORK" no-work-on-stale-branch.sh ALLOW 'a wrapped commit on a branch with work of its own' \
  "bash -lc 'git commit -m wip'"

req AG-96.2
ag96_heredoc 'bash <<EOF'
ag96_heredoc 'bash<<EOF'
ag96_heredoc 'bash -s <<EOF'
for AG96_W in "bash<<'EOF'" 'sh<<EOF' 'bash -s<<EOF' 'bash -e <<EOF' \
  'bash -euo pipefail <<EOF' 'bash --login <<EOF' 'zsh -s<<EOF' \
  'bash --login<<EOF' 'bash --norc<<EOF' 'bash -o pipefail<<EOF' 'bash -euo pipefail<<EOF' \
  'bash - <<EOF' 'bash -<<EOF' 'bash -- <<EOF' 'bash -s -- a b <<EOF' 'bash -s prod eu <<EOF' \
  'bash -es -- "a b" c<<EOF' 'bash -s 2>&1 <<EOF'; do
  check no-pr-decisions.sh BLOCK "$AG96_W into a merge" "$AG96_W"$'\ngh pr merge 5\nEOF'
done
check no-pr-decisions.sh ALLOW 'a heredoc into a shell holding nothing guarded' $'bash -s <<EOF\nmake test\nEOF'
check_in "$WT_WORK" no-work-on-stale-branch.sh ALLOW 'a commit fed to a shell on a branch with work of its own' \
  $'bash<<EOF\ngit commit -m wip\nEOF'

req AG-96.3
check no-pr-decisions.sh ALLOW 'bash-c is another command' "bash-c 'gh pr merge 5'"
check_in "$PUSH_WT" no-git-push.sh ALLOW 'and another in front of a push' \
  "bash-c 'git push --force origin main'"
check no-pr-decisions.sh ALLOW 'the script ends the run of options' 'bash s.sh -c x && gh pr view 5'
check no-pr-decisions.sh ALLOW 'a heredoc that feeds a script is its data' \
  $'bash s.sh <<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'a count after a script is not the flag of the shell' \
  'bash s.sh | grep -c FAIL && gh pr view 5'
check no-pr-decisions.sh ALLOW 'a long option ending in c is not the flag' 'bash --norc s.sh && gh pr view 5'
check no-pr-decisions.sh ALLOW 'nor is a syntax check followed by a count' \
  'bash -n s.sh && grep -c x f && gh pr view 5'
check no-pr-decisions.sh ALLOW 'ssh is no shell word' "ssh -tc aes host 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'a ; against an option ends the run' \
  'bash --version; grep -c x f && gh pr view 5'
check no-pr-decisions.sh ALLOW 'and so does a | against a script' \
  'bash -x s.sh|grep -c FAIL; gh pr view 5'
check no-pr-decisions.sh ALLOW 'a heredoc of the command after a ; is not the shell its own' \
  $'zsh --version; cat <<EOF\ngh pr view 5\nEOF'
check no-pr-decisions.sh ALLOW 'a script with its heredoc against it' $'bash s.sh<<EOF\ngh pr merge 5\nEOF'
# NOT READ, and was not before: pinned, so that neither can move in silence.
check no-pr-decisions.sh ALLOW 'not read: a redirection in front of the flag' "bash >log -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a quoted flag' "bash \"-c\" 'gh pr merge 5'"

req AG-96.4
check no-pr-decisions.sh BLOCK 'a bundled option in prose behind a separator (was ALLOW)' \
  'echo "x; bash -lc y" && gh pr view 5'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'and inside a sed expression with | as its delimiter (was ALLOW)' \
  "sed -i 's|sh -ec git push --all|X|' f.sh"
check no-pr-decisions.sh BLOCK 'a script behind a shell option, read as its value (was ALLOW)' \
  'bash -x s.sh -c x && gh pr view 5'
check no-pr-decisions.sh BLOCK 'and its heredoc the same way (was ALLOW)' \
  $'bash -x s.sh <<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh BLOCK 'a syntax check of a payload, which runs nothing (was ALLOW)' \
  'bash -n -c "gh pr merge 5"'
check_in "$PUSH_WT" no-git-push.sh BLOCK 'and of a script fed to it (was ALLOW)' \
  $'bash -n <<EOF\ngit push --all origin\nEOF'
check no-pr-decisions.sh BLOCK 'an && does not end the run behind -s (was ALLOW)' \
  $'bash -s x && cat <<EOF\nEOF\ngh pr view 5'
written 'the paragraph beside the anchor says when its cost was measured' \
  "$HOOKS/lib/command-scan.sh" 'MEASURED ON 2027-01-02'
sourced_to_end
