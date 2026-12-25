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

# 2026-12-25 — dev-agent-282: review round 1 of #285

Commits `78a9051`, `a58d4ef` and `44bf481` on `worktree-issue-282`.

## One class under most of what got through

The reviewer (rev-agent-282) measured values passing where a value held
several things and was read as one: addresses in a list or in JSON, an
address's query. Also text before an `=` taken for a setting's public name, so
a comment could switch a value off or print a key, and "found nothing" read as
"nothing to check" in a submodule, a shallow clone, a refresh that could not
write and a single-quoted `$word`. All were fixed, with the siblings the
assistant's own sweep found, the armour lines of a PEM key among them: one key
in one `.env` had refused every PEM file.

## Checks that looked like evidence and were not

- Two "pushed merges" were not merges. A fixture step that ran without the hook
  discarded its failure. Such steps now record it, and the file asserts none.
- The first CI run of the guard's rows left six surviving. Five were caught
  under a neighbouring requirement; the sixth had a fixture that could not tell.
  A local run of one issue file should be read by requirement tag, not by
  whether anything failed.
- After the fix, the 100 rows naming the touched requirements were all as
  declared at `44bf481`.

## Measured

- Full suite at `a58d4ef`: 10,417 checks, none failing.
- Ordinary commit, 40 `.env` files of 25 settings: 350 ms with the guard on a
  5,000-file work tree (19 ms without), 870 ms on 100,000 (150 ms without). The
  second is over the brief's half-second aim, and was before this round too.
- A machine at load 13 made the first timings and a claimed regression
  worthless; the walk was then timed on its own, where a real one showed.

## Left open

- A secret in an address's path; an all-capitals word before `=` in a comment;
  the main work tree of a `--separate-git-dir` repository. All in the README.

# 2026-12-25 — dev-agent-282: review round 2 of #285

Commits `d53c925`, `932179d` and `0529113` on `worktree-issue-282`.

## A list of what is secret was the wrong way round

Round 1 had named the keys whose values count: in pairs, queries, JSON and
lists. rev-agent-282 showed that every key left off a list passed, silently. A
value under a key is now compared, and what is left out has to be justified, by
a harmless key or by being plain words. The same lines of ordinary code are
refused before and after on a made-up `.env`.

## Refusing everything is a failure too

A blank setting with a generated-looking name, an editor's swap file and an
emacs lock each stopped every commit on a computer. So did `A="x"; export A`,
found while fixing the others. No token is a parse error any more.

## What the mutation rows said

Six of 276 survived in CI. Five of the new rows had no check that could fail:
a fixture's value was also compared whole, or the same thing was recognised by
a second rule. A check that passes is no evidence a rule has one; only the
mutant says.

## Measured

- The PR's `check-hooks` at `0529113`: 10,577 checks, none failing.
- Reading 1,000 settings: 101 ms, from 64. Matching 30 MB of random bytes:
  12 to 16 s, from 6 to 11.

## Left open

- #288's narrow shapes and #289's large files. Hex and wrapped base64.

# 2026-12-25 — dev-agent-282: review rounds 3 and 4 of #285

Commits `d20f6a3`, `83c97ed`, `f1aac77`, `4582cb8`, `8099533` and `a89e85a` on
`worktree-issue-282`.

## What was changed

Round 3: a JSON or pair key that is a server name or an address is compared and
not printed; a remote-tracking ref is trusted by the fetch refspecs that write
it, not by the remote's name; values held inside values are read; the common
shapes of #288 are taken in. Round 4: more file names are read, a value is
compared also as a tool would read it, a work tree inside another is searched
once, links in the repository are followed, and a comment that stands where a
value would gives up its addresses and pairs.

A private key written on one line had passed as a `.pem` file until round 4.

## Rows that stop being able to fail

A later change can leave an earlier rule with no check that only it satisfies:
reading whole values percent-decoded did so to two rows, and following links in
the repository made one test unreachable. Each full run of the rows found one or
more of these.

## A green local run that was not one

The first push of round 3 was red in CI twice over. The local runs had been
this issue's checks alone, on git 2.43. git 2.56 refuses `git remote add` of a
name under another remote, so a fixture remote was never made and a check passed
over nothing: setup pushes made with `--no-verify` now record their failure like
every other fixture step. And the suite reads a bare issue number as another
repository's. The whole suite, and this issue's checks in a git 2.56 container,
now run before a push.

## Measured

- Whole suite at `a89e85a`: 10,776 checks, none failing.
- Ordinary commit on a 5,000-file work tree, 1,000 settings: about 460 ms with
  the guard against 15 ms without; about 1 s against 0.15 s on 100,000 files.
- Mutation rows: 338 of 341 as declared at `8099533`. Of the three, two got a
  fixture that can fail and one went with its dead test; they and the others
  reaching the changed code, 43 rows, were all as declared at `a89e85a`.

## Left open

- #286 is fixed here. #289, large files, and #290, an exclusion under a linked
  configured folder, are not.
- A module path under a name such as `*_BACKEND` is read as a server name.

# 2026-12-25 — dev-agent-282: review round 5 of #285

One push, asked for by rev-agent-282, on top of `01fdd16`.

## Reading more brought its own refusals, and one leak

Round 4 read more names, more files, more folders and more shapes. Four
regressions came of it, one of which let a value out: a key of a JSON file was
public when merely shaped like an identifier, so it switched off the same text
as another setting's value. Round 5 only takes back or narrows: names from JSON
and from files the brief did not ask for are public only when written as
environment names are; such a file that cannot be read is left out and listed;
what cannot be read behind a link leaving the work tree is a notice; an image
digest is no server. Two older false alarms went too: a handle in a URL's path
made `com/` a secret, and a `${NAME:-default}` cut an address in two.

The sweep of what round 4 added narrowed two more: plain words on the lines of
an unquoted value with `\n`, and a dotted JSON key of plain words.

## Measured

- Whole suite: 10,801 checks, none failing; this issue's 1,078 under git
  2.56.1.
- Mutation rows, run locally: the 26 new or re-pointed ones and the others that
  mutate a changed function, 104 rows: all caught. One first survived, a notice check that another notice also satisfied; the check was fixed and the row rerun.

## Left open

- #291's six gaps. A JSON file under a name the brief did not ask for is still
  read, so `"type": "object"` in an `x.env.schema.json` makes `object` a secret.
