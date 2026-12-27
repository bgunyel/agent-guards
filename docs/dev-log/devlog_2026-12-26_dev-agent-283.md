# 2026-12-26 21:21 +03 — dev-agent-283: the server check, after five review rounds (AG-283)

Branch `worktree-issue-283`, stacked at first on `worktree-issue-282` at
`7e71a87` and fast-forwarded to `origin/dev-06` (`63386a8`) once that merged.
Commits `bf1233e` to `6ad5bcf`, 27 ahead of `origin/dev-06` before the commit of
this entry. Draft pull request #293.

The reviews were made by a second agent, rev-agent-283. The assistant's context
was cleared between rounds 4 and 5, so the account of rounds 1 to 4 here is
taken from the comments on #293 and the commits, not recalled.

## The check is built, and nearly all of the work was in reading a line

`server-check.yml` fails a pull request whose head commit names a real-looking
database server, and prints the file, line and rule, never the name. Git objects,
the configuration key and the three results held from the first version. What
five rounds went on is one question: which text the two rules get to see. A name
is hidden by whatever cuts an address short or reads as a placeholder in front
of it, and both are what code, configuration and templates are full of.

## Every reviewed fix broke something an earlier version got right

The fixes for rounds 1 to 4 each did this, and every time the assistant's own
tests were green.

- **Round 1's fix** decoded a line before reading its structure, so a coded
  quote or blank in a password ended the address: 17 names that had been found
  now passed. The assistant also removed a cut in the `?host=` reading as doing
  nothing, after trying only the shape its own fixture used. Without it one
  repeated line grew with the square.
- **Round 2's fix** settled where an address ends case by case, and each case
  moved another. The reviewer proposed three rules in their place: when an
  authority is whole, where a name ends, and what a pattern in front may take.
  The assistant took them, with two changes it argued for.
- **Round 3's fix** picked one of two readings of an address. When it picked
  wrongly the server was lost: on the reviewer's generator, 341 misses became
  2,282. What holds now is the principle the reviewer stated: where it is not
  sure, both readings are reported.
- **Round 4's fix** widened the brace forms read as slots, and so a template tag
  in front of a hosted name hid it.

Round 5 nearly did it again, and was caught before the commit. The keyword test
for a template tag was written behind an optional blank, so the pattern gave the
blank back and asked the question in front of it: `{{ if .Values.prod }}` was no
tag. The same line's `end\w*` would have made `{endpoint}` one.

**What caught these was never the check file.** It was a corpus and then a
generator that score the same lines against several versions of the program, so
that "found before, missed now" is a number. A suite says only that the cases it
names still pass.

## Round 5 made two older rows unable to fail

The assistant ran only the rows it had added or moved against `AG-283.sh`
before pushing. The CI run of all 262 found two survivors among the others:

- The new fallback reading also finds `${H:-server}`, so removing the older
  default rule changed nothing any case asked. It is still what finds `${H-…}`
  and a bracketed IPv6 default.
- The row for the quote test behind a slot used `%s:%s"`, which the round's port
  change had stopped depending on it. A password that starts like a port does.

Three cases in `6ad5bcf` close both. **A change to the program can blind a row
whose anchor still applies**, and only running it shows that.

## Figures, and how they were taken

- Reviewer's corpus, 346 lines, and its exception and path checks: 0 wrong.
- Reviewer's generator, 43,293 lines: nothing missed that an earlier version
  found, 3 false alarms, and misses by all versions only for `u:p)q@` inside
  `$( )` and a `*.` in front of `postgres.<id>`.
- 52,419 public files on this machine, 1.2 GB: no line found.
- Run rate: 808 s, 782 s and 783 s for three quiet runs at 11,496 results, so
  `MEASURED_SECONDS_PER_RUN` is 808. The rate under load was not taken again.
- Mutations: 262 rows on `c3dc540`, 260 caught; the other two on `6ad5bcf`,
  caught. `check-hooks` and `server-check` pass there on GitHub.

The tree the rate was taken on is three check results smaller than the final one.

## Open

- **For the reviewer's follow-up issue,** all measured on `6ad5bcf`:
  `redis://<server>{path}-v1.2` and `…{path}.` record a wrong name;
  `*.horizon.database.windows.net` passes, shared words being one list for all
  providers; a bracketed IPv6 address first in a bracketed list hides the rest;
  an empty `postgres` address in brackets with a git remote joined to it by a
  comma is a false alarm, met again when this entry first quoted it.
- **Stated as limits in the README:** an ERB `<%= %>` or `printf` default, and
  the shapes of password that are not percent-encoded.
- **The release has to raise `AG_VERSION` in `opt-in.sh`:** the pinned `v0.2.2`
  has no `server-check.yml`. That is Bertan's, as are the merge and the ruleset.
- The five other repositories get the job after that release.
