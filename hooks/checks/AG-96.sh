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
  `--emulate sh`), any number of them, each with at most one value.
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
  The heredoc stands behind the shell, and the word written against `<<` holds no
  quoted blank, `;` or `|`: the other forms are AG-96.6's.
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
  in `c`, `--norc`, is not the `-c` flag. Nor does a redirection make one: its
  target is no option, and the script behind it still ends the run.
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
  `&&`, which does not end the run since `2>&1` holds the same character, and so
  an `&&` with no blank in front of it, a syntax check, `bash -n -c` or
  `bash -n <<EOF`, which runs nothing, and any single-dash word holding a `c`,
  which is read as the flag: `-exclude` behind a script that reads as a value,
  `-norc`, and an argument of a script on standard input, `bash -s -- -c x`; and
  a line that opens with `<` or `>` and one word in front of a shell, as a
  markdown quote or a diff does, `> Use bash -c here`, the word reading as the
  target of a redirection. Each on a line that also holds what the hook guards. The two env-guard hooks read
  the same anchor and take the same refusals.
- from: AG-96
- kind: defect-refusing
- status: active
- direction: refuse-only: it names the refusals the widening buys
- note: Measured on this machine's session corpus on 2027-01-02, and recorded
  beside CS_WRAPPER_RE in lib/command-scan.sh.
REQ
requirement AG-96.5 <<'REQ'
- text: A redirection does not hide a shell from the four boundary hooks where
  it is written as a word of its own in front of the command word
  (`2>&1 bash -c`), between the shell and its flag or `<<`, with an option in
  front of it or none (`bash >log -c`, `bash -euo pipefail 2>&1 <<EOF`), or
  after the arguments that follow `-s`; nor against the shell word
  (`bash>log -c`) or against the `<<` (`bash 2>&1<<EOF`). Its target is a word,
  and written apart from `<<` it may hold a quoted blank (`>"a b"`). Other ways
  bash takes a redirection are AG-96.6's.
- from: AG-96
- kind: defect-permitting
- status: active
REQ
requirement AG-96.6 <<'REQ'
- text: These run a payload and are at no wrapper position for any boundary hook:
  a quoted or escaped flag or option, or one held in a variable (`bash "-c"`,
  `bash "-l" -c`, `bash $OPTS -c`), a redirection written against `-s` with two
  words or more behind it (`-s>log a b`), one in front of `eval` (`>log eval`), a
  descriptor on the heredoc (`bash 0<<EOF`), a
  process substitution as an option's value (`--rcfile <(echo x)`), a quoted `|`
  or `;` in the word written against `<<`, a digit in the bundle (`zsh -f3c`), a
  redirection whose target is a process substitution (`> >(tee log)`), a named
  descriptor (`{fd}>log`), two redirections written against each other
  (`</dev/null>log`), a quoted blank in the word written against `<<`
  (`>"my log"<<EOF`), the heredoc in front of the shell (`<<EOF bash`), a
  redirection against an option's value with its target apart
  (`-o pipefail> log`) or behind a control word with no blank (`then>log`), one
  that spends a prefix word's three tokens (`sudo 2>/dev/null -u root -g wheel`)
  and a bundle that takes two values (`-oo errexit pipefail`).
- from: AG-96
- kind: defect-permitting
- status: gap → AG-326
- note: None is a verdict this requirement wants. Each is pinned at the verdict it
  has, so that closing one turns its row red.
REQ
requirement AG-96.7 <<'REQ'
- text: Every list and expression lib/command-scan.sh defines is the same string
  under bash 4.2 as under the bash that runs the suite, so a redirection is read
  there too.
- from: AG-96
- kind: defect-permitting
- status: active
- direction: static: it compares what the library builds
- note: Up to bash 4.2 the quotes around the replacement of a pattern
  substitution stay in it inside double quotes. BASH_COMPAT stands for that
  bash here. The review of AG-96's pull request ran no-pr-decisions.sh under a
  bash 4.2.53; no other hook has been run under one.
REQ
requirement AG-96.8 <<'REQ'
- text: `eval` is a wrapper behind assignments, control words and prefix words,
  and no redirection is stepped over in front of it: a line of prose with `eval`
  one word behind a `<` or `>` is none.
- from: AG-96
- kind: defect-refusing
- status: active
REQ
shape_pin 'AG-96.1 AG-96.2 AG-96.3:permit-only AG-96.4:refuse-only AG-96.5 AG-96.6:gap AG-96.7:static AG-96.8'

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
  'sudo -u root bash -lc' '/usr/bin/bash --noprofile --norc -c' \
  'bash -o errexit -o nounset -o pipefail -o xtrace -c' 'bash -e -u -x -v -c' \
  'bash -euxvc' 'bash  -lc'; do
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
  'bash -es -- "a b" c<<EOF' 'bash -s 2>&1 <<EOF' 'bash +x<<EOF' 'bash -se -- a b <<EOF' \
  'bash -seuxv a b <<EOF' 'bash -euxvs a b <<EOF' 'bash -s a b c d <<EOF' 'bash -s a production<<EOF' \
  'bash -  <<EOF'; do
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
# A word written against a heredoc ends at a `;` or a `|`: the heredoc is the
# next command's.
for AG96_W in 'bash --version;cat<<EOF' 'bash --version|cat<<EOF' \
  'bash -s x;cat<<EOF' 'bash -s x|cat<<EOF' 'bash >log;cat<<EOF' 'bash >log|cat<<EOF' \
  'bash>log;cat<<EOF' 'bash>log|cat<<EOF'; do
  check no-pr-decisions.sh ALLOW "$AG96_W: the heredoc is not the shell its own" \
    "$AG96_W"$'\ngh pr view 5\nEOF'
done
check no-pr-decisions.sh ALLOW 'a redirection makes no option of the script behind it' \
  'bash >log s.sh -c x && gh pr view 5'
check no-pr-decisions.sh ALLOW 'nor of the script in front of it' 'bash s.sh > log -c x && gh pr view 5'
check no-pr-decisions.sh ALLOW 'a heredoc of a script behind a redirection is its data' \
  $'bash > log s.sh <<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'a ; against a target ends the run' \
  'bash > out.log; grep -c x f && gh pr view 5'
check no-pr-decisions.sh ALLOW 'and so does a | behind a redirection' 'bash 2>&1 | grep -c x && gh pr view 5'
check no-pr-decisions.sh ALLOW 'a shell word that is a target is not run' '> bash -c x && gh pr view 5'
check no-pr-decisions.sh ALLOW 'a ; written against a target ends it' 'bash >out.log;grep -c x f && gh pr view 5'
check no-pr-decisions.sh ALLOW 'and so does a |' 'bash 2>&1|grep -c x && gh pr view 5'
check no-pr-decisions.sh ALLOW 'a tag is no redirection in front of a shell' '<pre> bash -c x && gh pr view 5'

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
check no-pr-decisions.sh BLOCK 'nor an && with no blank in front of it (was ALLOW)' \
  'bash --version&& grep -c x f && gh pr view 5'
check no-pr-decisions.sh BLOCK 'a long word holding a c behind a script, read as the flag (was ALLOW)' \
  'bash -x s.sh -exclude foo && gh pr view 5'
check no-pr-decisions.sh BLOCK 'and a long option written with one dash (was ALLOW)' \
  'bash -norc s.sh && gh pr view 5'
check no-pr-decisions.sh BLOCK 'and an argument of a script on standard input (was ALLOW)' \
  'curl -s https://example.com/i.sh | bash -s -- -c stable && gh pr view 5'
check no-pr-decisions.sh BLOCK 'a line of a markdown quote, its first word read as a target (was ALLOW)' \
  $'cat > n.md <<\'EOF\'\n> Use bash -c here\nEOF\ngh pr view 5'
check no-pr-decisions.sh BLOCK 'and a quoted item of a list (was ALLOW)' \
  $'cat > n.md <<\'EOF\'\n> - bash -c x\nEOF\ngh pr view 5'
check no-git-hook-off.sh BLOCK 'the env guard reads the same expression, and refuses the syntax check (was ALLOW)' \
  'bash -n -c "git commit -n -m x"'
written 'the paragraph beside the anchor says when its cost was measured' \
  "$HOOKS/lib/command-scan.sh" 'MEASURED ON 2027-01-02'

# REDIRECTIONS. Each hook is asked about three, one in front of the command word,
# one behind an option and one against a heredoc; the rest of the spellings are
# the shared expression's and are asked of one hook.
req AG-96.5
ag96_wrapped '2>&1 bash -c'
ag96_wrapped 'bash -o pipefail 2>&1 -c'
ag96_heredoc 'bash -euo pipefail 2>&1 <<EOF'
for AG96_W in '>log bash -c' '> log bash -c' '2>/dev/null bash -c' '</dev/null bash -c' \
  '&>log bash -c' 'make test; >log bash -c' '>log sudo bash -lc' 'A=1 >log bash -c' \
  'bash -e 2>/dev/null -c' 'bash -l >log 2>&1 -c' 'bash >log -c' 'bash < input -c' \
  'bash &>log -c' 'bash >| log -c' 'bash <> tty -c' 'bash <&3 -c' 'bash >& log -c' \
  'bash >"a b" -c' 'bash>log -c' 'bash 10>&1 -c' 'bash <& 3 -c' 'bash >  log -c'; do
  check no-pr-decisions.sh BLOCK "$AG96_W in front of a merge" "$AG96_W 'gh pr merge 5'"
done
for AG96_W in 'bash -euo pipefail >log <<EOF' 'bash -e > log <<EOF' 'bash -e > log 2>&1 <<EOF' \
  'bash > log 2>&1 <<EOF' 'bash 2>&1 <<EOF' 'bash &>> log <<EOF' 'bash >>"$LOG" <<EOF' \
  'bash>log <<EOF' 'bash>log<<EOF' 'bash >log<<EOF' 'bash -e 2>&1<<EOF' 'bash -e >log<<EOF' \
  'bash -o pipefail 2>&1<<EOF' 'bash -s a b > log <<EOF' 'bash -s a b >| log <<EOF' \
  'bash -s -- a 2>&1<<EOF' 'bash>build.log<<EOF'; do
  check no-pr-decisions.sh BLOCK "$AG96_W into a merge" "$AG96_W"$'\ngh pr merge 5\nEOF'
done
check no-pr-decisions.sh ALLOW 'a redirection in front of nothing guarded' '2>&1 bash >log -c "make test"'
check_in "$WT_WORK" no-work-on-stale-branch.sh ALLOW 'a redirected heredoc on a branch with work of its own' \
  $'bash -e 2>&1 <<EOF\ngit commit -m wip\nEOF'

# NOT READ, the gap AG-326 owns: each at the verdict it has and not the one it
# should have.
req AG-96.6
check no-pr-decisions.sh ALLOW 'not read: a quoted flag' "bash \"-c\" 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a descriptor on the heredoc' $'bash 0<<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'not read: a process substitution as a value' \
  "bash --rcfile <(echo x) -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a quoted | against the heredoc' $'bash -s "x|y"<<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'not read: a digit in the bundle' "zsh -f3c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a process substitution as a target' \
  $'bash > >(tee log) <<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'not read: a named descriptor' "bash {fd}>log -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: two redirections against each other' \
  "bash </dev/null>log -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a quoted blank against the heredoc' \
  $'bash >"my log"<<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'not read: the heredoc in front of the shell' $'<<EOF bash\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'not read: a target apart from a redirection against a value' \
  "bash -o pipefail> log -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: no blank behind a control word' \
  "if true; then>log bash -c 'gh pr merge 5'; fi"
check no-pr-decisions.sh ALLOW 'not read: the tokens of a prefix word spent' \
  "sudo 2>/dev/null -u root -g wheel bash -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a bundle that takes two values' \
  "bash -oo errexit pipefail -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a quoted option' "bash \"-l\" -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: an escaped option' "bash \\-l -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: an option held in a variable' "bash \$OPTS -c 'gh pr merge 5'"
check no-pr-decisions.sh ALLOW 'not read: a redirection against -s, two words behind it' \
  $'bash -s>log a b <<EOF\ngh pr merge 5\nEOF'
check no-pr-decisions.sh ALLOW 'not read: a redirection in front of eval' ">log eval 'gh pr merge 5'"

# `eval` IS A NOUN IN PROSE, so it is asked for behind no redirection.
req AG-96.8
for AG96_W in 'eval' 'A=1 eval' 'sudo eval' 'if true; then eval'; do
  check no-pr-decisions.sh BLOCK "$AG96_W in front of a merge" "$AG96_W 'gh pr merge 5'"
done
for AG96_W in '> The eval run failed' '> - eval harness' 'scores (>90 eval runs)' 'and (<5 eval cases)'; do
  check no-pr-decisions.sh ALLOW "prose: $AG96_W" $'cat > n.md <<\'EOF\'\n'"$AG96_W"$'\nEOF\ngh pr view 5'
done

# THE SAME EXPRESSION UNDER BASH 4.2, which the README's "bash 4 or later" takes
# in. BASH_COMPAT gives this bash that quoting, and the first row asks that it
# still does: a bash that ignored it would make every comparison below agree.
req AG-96.7
tok 'BASH_COMPAT=4.2 keeps the quotes of a replacement inside double quotes' "'b'" \
  "$(BASH_COMPAT=4.2 bash -c 'v=a; printf %s "${v/a/'\''b'\''}"')"
ag96_lists() {  # ag96_lists [<compatibility level>] -- every CS_ variable as the library leaves it
  env ${1:+BASH_COMPAT="$1"} bash -c '. "$1" && declare -p ${!CS_*}' _ "$HOOKS/lib/command-scan.sh"
}
tok 'every list and expression of the library is built the same under bash 4.2' \
  "$(ag96_lists)" "$(ag96_lists 4.2)"
holds 'the comparison has the expression in it, and two empty sides would agree too' \
  "$(ag96_lists)" 'CS_WRAPPER_RE='
ag96_status_42() {  # ag96_status_42 <command> -- what no-pr-decisions.sh exits with under bash 4.2
  printf '%s' "$1" | jq -Rs '{tool_name:"Bash",tool_input:{command:.}}' \
    | BASH_COMPAT=4.2 "$HOOKS/no-pr-decisions.sh" >/dev/null 2>&1
  printf %s "$?"
}
tok 'under bash 4.2 a redirection hides no shell' 2 "$(ag96_status_42 "2>&1 bash -c 'gh pr merge 5'")"
tok 'and a command with nothing guarded still passes' 0 "$(ag96_status_42 '2>&1 bash -c "make test"')"
sourced_to_end
