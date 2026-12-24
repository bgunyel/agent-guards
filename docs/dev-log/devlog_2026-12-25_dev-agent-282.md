# 2026-12-25 01:34 +03 — dev-agent-282: the `.env` guard, a git hook (AG-282)

Branch `worktree-issue-282`, cut from `origin/dev-06` at `0d08f1e`. Commits `3a4fc0a`, `f32acfb` and `a560501`, three ahead of `origin/dev-06` before the commit of this entry.

## The guard is built and stops at part 1 of the issue

`hooks/env-guard/` holds a git hook installed once per computer: the comparison
program, the git side, the dispatcher installed under every hook name, and the
installer. Bertan asked the assistant to implement AG-282; the agent brief on
the issue had already moved the `gh` guard and the switch-off guard to AG-284.
Nothing was installed on this computer: every run of the installer was against a
made-up home folder.

## Two kinds of defect got past a green suite

**Values that got through.** A review subagent, running experiments, found them
after the assistant's checks were all green: `key=value` connection strings, a
server name followed by a path, `DB_USER=postgres.<ref>` (read as a server
name, so `postgres` was refused everywhere and the project id passed), a `.env`
behind a linked folder, UTF-16 text, a commented-out setting under an open
quote, `--cleanup=` and `core.commentChar=auto`, and tracking refs trusted for a
push address they were not fetched from. All were fixed with a check first.
The assistant's error in most of them was to test the shapes it had designed
for, and not to ask what else an `.env` file holds.

**`git init` broke on a newer git.** The first CI mutation run failed before
judging any row: its unmutated baseline was red. git 2.56 runs
`reference-transaction` from `git init`, before there is a `HEAD` and while
`git rev-parse` finds no repository, and the dispatcher refused. git 2.43, the
version on this computer and the one the brief names, makes no such call. The
assistant reproduced it in an `alpine:edge` container with git 2.56.1. The fix
is to take `GIT_DIR` at its word. **A local green run says nothing about a
newer git**; a container run of one issue file is cheap and found nothing else.

The faster folder lookup that caused it was itself the assistant's answer to a
review finding (a 500-tag fetch took 2.0 s against 0.05 s).

## Mutation rows found three checks that could not fail

Trying each row locally against this issue's checks alone, before CI:

- the merge "that keeps one side" merged a branch already in it, so git made no
  merge commit;
- the check that no value reaches a process's arguments pushed to a remote ref
  whose name held none;
- a scissors-line case typed a line with no comment character.

## Measured

- Full suite at `a560501`: 10,209 checks, none failing.
- An ordinary commit, made-up data (40 `.env` files of 25 settings): 21 ms
  without, 198 ms with, on a 5,000-file work tree; 161 and 470 ms on 100,000.
- Fetch of 500 tags: 51 ms without, 884 ms with.
- Mutation rows: the 146 rows of this guard, run in CI at `a560501` (run 51668576829), all caught.

## Left open

- Behaviour the README states as limits, the sharpest being that after
  `git remote set-url` the old tracking refs still count as what the remote has.
- The session guards refuse `git push` and `git commit` after a `cd`, in
  throwaway repositories too, so the assistant drove its experiments from script
  files, as the check suite drives its fixtures.
- AG-284 is next, and reads `~/.agent-guards/`.
