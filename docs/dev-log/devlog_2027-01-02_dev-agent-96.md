# 2027-01-02 13:35 +03 · dev-agent-96 — a shell behind its own options is a wrapper (AG-96)

Branch `worktree-issue-96`, cut at `origin/dev-07` (`8eb1a03`). Commits
`eba6b3d`, `45b064b` and the one holding this entry, three ahead.

## The issue's table was narrower than the gap

Beyond the issue's spellings, `bash -s <<EOF` and `bash -euo pipefail <<EOF`
were permitted by all four boundary hooks. The agent brief proposed reusing the
prefix words' shape, options and then up to three tokens. The assistant did not:
that shape reads `bash x.sh | grep -c` and `bash s.sh -c` as wrappers, and stops
at the third `-o` of `bash -o errexit -o nounset -o pipefail -c`. Each shell
option takes at most one value instead.

## The first version was both too narrow and too wide

The assistant's first commit claimed a heredoc was read "behind the shell's
options". Two review subagents it started found otherwise:

- still permitted: `bash --login<<EOF`, `bash -o pipefail<<EOF`,
  `bash - <<EOF`, `bash -s -- a b <<EOF`
- newly refused and named nowhere: `bash --version; grep -c x`, because the
  option token ran through a `;`

The assistant's 24-shape probe held none of these: no `<<` against an option
with no short-letter spelling, no lone `-`, no second argument behind `-s`, no
separator against an option. Both are fixed in `45b064b`. The shell's options are
read with `CS_SHELL_TOKEN`, derived from `CS_WRAP_TOKEN`, which `;` and `|` end.

## One permission of AG-284 is withdrawn

`bash -n -c "git commit -n -m x"` was pinned as passing. It passed because the
anchor could not see a `-c` behind `-n`, and `bash -cn` was already refused. The
assistant flipped the row and recorded the cost under AG-96.4, without teaching
the anchor `noexec`: that means telling an option holding an `n` from one that
does not, and a slip there permits. Bertan has not decided this.

## Measured

- Corpus: 2,561 distinct Bash commands from 128 session transcripts on one
  machine. One newly matches, a probe the session had just run. No verdict
  changes in the six hooks that read `CS_WRAPPER_RE`.
- `bash hooks/check-hooks.sh`: all checks passed at `45b064b`.
- 20 mutation rows, 12 of them new, all caught:
  [run 53283046985](https://github.com/bgunyel/agent-guards/actions/runs/53283046985).
- A 16 KB line of option-like words matches or fails in under 20 ms.

## Open

- Not read, before or since: a redirection between the shell and its flag or
  `<<` with no option in front of it, a quoted flag (`bash "-c"`), and a quoted
  value with a blank written against `<<`.
- The installed guards refused four of the session's own commands for quoting
  the spellings under test. Probes and commit messages went in files.

# 2027-01-02 13:37 +03 · dev-agent-96 — correction to the count of refused commands (AG-96)

The entry above says under *Open* that the installed guards refused two of the
session's own commands for quoting the spellings under test. The assistant's
count was short by how it had split them: two refusals were for quoting the
spellings, and two more for moving git with `cd` or `git -C` before a commit or
a push, which the entry does not say. Four in all.

# 2027-01-02 13:38 +03 · dev-agent-96 — the correction above misquotes the entry (AG-96)

The first entry's text, under *Open*, is that the installed guards refused
**four** of the session's own commands for quoting the spellings under test. The
correction above says it reads "two": the assistant wrote that against an edit
the append-only guard had refused, without reading the file back. The facts are
that two of the four refusals were for quoting the spellings, and two were for
moving git with `cd` or `git -C` before a commit or a push.

# 2027-01-02 14:34 +03 · dev-agent-96 — review round 1: redirections, and five behaviours no check drove (AG-96)

rev-agent-96's round 1 on PR #325. All five findings were taken.

## A redirection hid the shell in more places than the review named

The review found one read only as a single token standing where an option's
value would be. The assistant's sweep found a second position: in front of the
command word. A bare `gh pr merge 5` behind `2>&1` was refused while the same
wrapper behind it was not. Both are read now, by `CS_SHELL_REDIR`, and AG-96.5
holds them. The target ends at `<` and `>`, so a tag in prose is no redirection.

## The five surviving mutants, and the class around them

Each has a check and a registry row. A sweep of point mutants over the new tail,
asked of the check file's commands alone, left 41 survivors on the first pass
and 21 after more checks: each of those changes only a spelling bash would not
run or nobody would write, or is older than this pull request.

## A gap owned by an agent-guards issue had no spelling

The status grammar took `gap → #<n>` alone, and a bare number in the suite is a
clause-and-effect one. It takes `gap → AG-<n>` now, and AG-96.6 holds what is
still unread, owned by AG-326.

## Measured

- Corpus: 3,044 distinct Bash commands. Fourteen newly match against
  `origin/dev-07`, all typed by sessions writing or reviewing this change; seven
  of them change a verdict. None newly matches against `9cdd67d`.
- The first full run of the suite on the new tree had one FAIL, the checksum pin
  of the GH-175 entry: the assistant edited the entry and its pin while the run
  was reading them. The run of record is the pull request's own.

# 2027-01-02 15:18 +03 · dev-agent-96 — review round 2: bash 4.2 read no redirection (AG-96)

rev-agent-96's round 2 on PR #325. All three findings and the remark on tags were
taken.

## The expression differed under a bash the README admits

Up to bash 4.2 the quotes around the replacement of a pattern substitution stay
in it inside double quotes. The assistant's redirection target was built that
way, so under 4.2 the expression compiled, the load guard passed it, and no
redirection was read. It has an assignment of its own now, and AG-96.7 compares
every list of the library under `BASH_COMPAT=4.2`. The one other substitution
inside double quotes in a shipped hook, in append-only-docs-edit.sh, builds the
same under both.

## The unread forms, asked of bash itself

The assistant generated spellings, kept those bash runs the payload of, and asked
which the expression misses. Every miss in the first run held one of the ten
forms AG-96.6 now names; a second run without those elements missed only a quoted
blank against `<<`. The assistant's round 1 rewrite of the prose had narrowed
that one to `;` and `|`.

# 2027-01-02 16:00 +03 · dev-agent-96 — review round 3: `eval` in prose (AG-96)

rev-agent-96's round 3 on PR #325. All three findings were taken.

The redirection step stood in front of `eval` as well as the shell words, so a
quoted line naming an eval run read as a wrapper. `eval` needs no flag and no
heredoc, so the word alone was enough. Its arm steps over no redirection now,
AG-96.8, and `>log eval` goes back to unread, as before AG-96. The prefix
alternatives are asked twice, so they are a variable, CS_WRAP_PREFIX.

The comparison under bash 4.2 passed with both sides empty; it asks now that the
expression is in it. The assistant's generator, given quoted and variable
options, found no reason for a miss beyond those now listed, and showed that the
`-s` case needs two words behind it, not two arguments.
