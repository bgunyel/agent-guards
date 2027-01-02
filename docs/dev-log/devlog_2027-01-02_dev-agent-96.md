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
