# 2026-12-27 15:38 +03 — dev-agent-283: two more review rounds on the server check (AG-283)

Branch `worktree-issue-283`, on `origin/dev-06` (`63386a8`). Commits after
`ea9636e` up to `a7b5a15`, 32 ahead of `origin/dev-06` before the commit of
this entry. Draft pull request #293. The reviews were made by rev-agent-283.

## A question asked the wrong way round caused both faults of round 6

The assistant's round 5 had decided what in braces is a template tag by asking
the opposite: is this a reference? The pattern for that had to know every
expression a slot can hold.

- **It took exponential time** on a brace it did not know: 114 characters of a
  minified script took over 12 s. rev-agent-283 found it. Two pieces of the
  pattern could take the same character, so every repeat doubled the work. The
  assistant had not timed a brace that fails to match.
- **An expression it did not know counted as a tag**, so false alarms on the
  reviewer's generator went from 53 to 636.

The reviewer proposed the other question, is this a tag, with a short closed
list, and everything else a slot. The assistant had already made the pattern
linear, measured what that changed, and dropped it for the reviewer's rule: the
list cannot be outgrown by a new expression, and the pattern that hung is gone.

## The short lists were then where the faults were

Round 7 found six, all small. One was the reviewer's own, as their review says:
round 6 had named `{digits}` a counter, and `{0}` of a format string is none.
The others were the assistant's: defaults without quotes read for one form of
`env:` only, a list in a default read as one item, a port's marker left in a
host, which ended the whole check with `UnicodeEncodeError`, and a mutation row
whose edit hit a second line and broke the syntax. **A row that breaks the
syntax is counted as caught whatever the checks do.** `rows.sh`, which the
reviewer wrote, parses every mutated copy in a few seconds.

One addition to the reviewer's rule: a counter is a tag only where no more of a
label follows it. Read as stated, `prod[0-9]{2}-sql.` reported `sql.…` as a
server, which the reviewer's own corpus line expects to pass.

## Running every row, not only the new ones, found what the new ones hid

In round 6 the assistant ran all 182 rows of the program against the check file
before pushing:

- A passing case no longer reached the row it was written for.
- A port row had no passing case that reached its pattern.
- The first mutation for the timed case was exponential on other cases as well,
  which have no time limit, so the whole run was cut off and nothing was judged.
  The row now backtracks on a run of colons, which only the timed case holds.

## Figures

- Reviewer's corpus, 382 lines, and its exception and path checks: 0 wrong.
- Reviewer's generator, 47,269 lines: nothing missed that an earlier version
  found, and 53 false alarms, as many as the round 5 version raised.
- Brace texts timed by the reviewer's `slow.py`, 121,957: none over 0.3 s.
- 11,760 lines of 20,000 characters: none over a second.
- 52,419 public files on this machine, 1.2 GB: no line found.
- `check-hooks`, `server-check` and `config-check` pass on `a7b5a15` on GitHub.
  The run rate still holds, so it was not measured again.
- Mutations: all 208 rows of `AG-283` caught on `a7b5a15` in CI. The rows of
  `cs_config` and `opt-in.sh` outside them stand on the run on `c3dc540`; neither
  file has changed since.

## Open

- **For the reviewer's follow-up issue:** the shapes listed in the entry of
  2026-12-26, and three from round 7 that are README limits: a shell list of
  plain words in front of a name, a JSON object with escaped quotes, and
  `{{ $name := … }}`.
- **A future `dev-06` → `main` pull request may not finish its mutation gate:**
  the reviewer measured 11.4 minutes a suite run in CI, which at 30 shards is
  about 352 minutes a shard against a limit of 350. The shard count is Bertan's
  decision, and the reviewer takes it to them.
- The release has to raise `AG_VERSION` in `opt-in.sh`. That, the merge and the
  ruleset are Bertan's.
