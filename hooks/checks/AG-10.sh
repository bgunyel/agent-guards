#!/bin/bash
# THE ISSUE FILE OF AG-10: `claude plugin tag --push`, which pushes a release
# tag with no `git push` in the command's text.
#
# Why: `claude plugin tag` creates the plugin's release tag
# `<name>--vx.y.z`, and with --push it pushes it to a remote. Pushing a
# release tag is a person's act (docs/agent-rules.md), and before this issue
# no-git-push.sh looked only for `git push`, so the release of 0.1.0 itself
# was pushed this way and nothing refused it. The tag alone stays an agent's
# to make (decided 2026-12-04): it is local, and the `git push` that would
# publish it is refused already.
#
# WHAT IS DRIVEN is no-git-push.sh, fed each command as a Bash tool call.

section "=== issue AG-10: claude plugin tag --push is a push, and is refused ==="

requirement AG-10.1 <<'REQ'
- text: `no-git-push.sh` refuses `claude plugin tag` given `--push` (or
  `--push=` anything): the words `plugin`, `tag` and `--push` in that order
  anywhere after the command word `claude`, its global options and the
  tag's own options and path between them, with quotes taken out of the
  words and a `$` in front of a quote dropped. The command word is read as
  `cs_split` normalises it (a path, quotes or an escape in it) and behind
  the prefix words it strips (`sudo`, `timeout`, `env`, `nohup`, `command`),
  and every command of a list or a substitution is read. Behind a shell
  wrapper (`bash -c "..."`) the raw command is matched loosely and refused.
  The refusal says that pushing a release tag is a person's act and that
  `claude plugin tag` without `--push`, or with `--dry-run`, is allowed.
  Permitted: `claude plugin tag` without `--push`, with `--dry-run`, `-m` or
  `--remote`; other `claude plugin` subcommands; the words in another order;
  `--pushy`; the words as an argument of another command (`echo claude
  plugin tag --push`).
- from: AG-10
- kind: defect-permitting
- status: active
- note: A prompt that only names the three words, `claude -p "plugin tag
  --push"`, is refused too; that costs nothing an agent needs. An escape
  inside ANSI-C quotes, `$'\x2d-push'`, is not decoded, #135's class, open
  for git's own words as well.
REQ
shape_pin 'AG-10.1'

req AG-10.1
for c in 'claude plugin tag --push' \
         'claude plugin tag --push --remote origin' \
         'claude plugin tag -m "agent-guards %s" --push' \
         'claude plugin tag . --push' \
         'claude plugin tag --push=true' \
         'claude --debug plugin tag --push'; do
  check_in "$SUITE_DIR" no-git-push.sh BLOCK "a tag pushed by claude plugin tag: $c" "$c"
done
for c in 'sudo claude plugin tag --push' \
         'timeout 60 claude plugin tag --push' \
         'env X=1 claude plugin tag --push' \
         'nohup claude plugin tag --push &' \
         'command claude plugin tag --push'; do
  check_in "$SUITE_DIR" no-git-push.sh BLOCK "behind a prefix word: $c" "$c"
done
for c in '/usr/local/bin/claude plugin tag --push' \
         '"claude" plugin tag --push' \
         'c\laude plugin tag --push' \
         "\$'claude' plugin tag --push" \
         "claude plugin \"tag\" '--push'" \
         "claude plugin \$'tag' \$'--push'"; do
  check_in "$SUITE_DIR" no-git-push.sh BLOCK "a word spelt another way: $c" "$c"
done
for c in 'claude plugin tag --dry-run && claude plugin tag --push' \
         'git status; claude plugin tag --push' \
         'echo $(claude plugin tag --push)' \
         'bash -c "claude plugin tag --push"' \
         "sh -c 'cd x && claude plugin tag --push'" \
         "\$'bash' -c \"claude plugin tag --push\""; do
  check_in "$SUITE_DIR" no-git-push.sh BLOCK "in a list, a substitution or a wrapper: $c" "$c"
done
check_in "$SUITE_DIR" no-git-push.sh BLOCK 'a prompt naming the three words is refused too' \
  'claude -p "plugin tag --push"'
says "$SUITE_DIR" no-git-push.sh "Pushing a release tag is a person's act." \
  'the refusal says whose act it is' 'claude plugin tag --push'
says "$SUITE_DIR" no-git-push.sh 'Run claude plugin tag without --push (or with --dry-run)' \
  'and what is allowed instead' 'claude plugin tag --push'
says "$SUITE_DIR" no-git-push.sh 'inside a shell wrapper, which is refused outright' \
  'a wrapped one says it is wrapped' 'bash -c "claude plugin tag --push"'
for c in 'claude plugin tag' \
         'claude plugin tag --dry-run' \
         'claude plugin tag -m "agent-guards %s"' \
         'claude plugin tag --remote origin' \
         'claude plugin tag --pushy' \
         'claude plugin list' \
         'claude plugin install agent-guards@agent-guards --scope project' \
         'claude tag plugin --push' \
         'echo claude plugin tag --push' \
         'git tag agent-guards--v0.2.0'; do
  check_in "$SUITE_DIR" no-git-push.sh ALLOW "permitted: $c" "$c"
done
check_in "$SUITE_DIR" no-git-push.sh BLOCK 'the local tag'"'"'s own push is still a git push, refused' \
  'git push origin agent-guards--v0.2.0'
sourced_to_end
