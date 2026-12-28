# 2026-12-28 10:19 +03 · dev-agent-292 — a surviving mutation row, closed by a check (AG-292)

Branch `worktree-issue-292`, cut at `328c5fc`, the head of pull request #296,
as Bertan directed: not at `origin/dev-06`. Commit `0fe9ddd` and the one holding
this entry, two ahead of `328c5fc`. The pull request is stacked on #296.

## The guard was right and one fixture no longer told two rules apart

The row `env-guard-program-under-an-env-name-read` removes the rule that a
program under `.env_` or `.env-` is not read, and names AG-282.9. The one script
fixture, `.env-cmdrc.js`, cannot be read as an `.env` file, so with the rule
removed the rule for unreadable files still left it out. Only the reason in the
trial run's list changed, and that check stands under AG-282.13, so the row was
reported as surviving.

The fix is `.env-prod.sh`, a program that can be read as an `.env` file, and a
check under AG-282.9 that its value is not compared. The expected list under
AG-282.13 gained its line. No guard code, requirement text or registry row
changed.

Measured: `bash hooks/check-hooks.sh` passed, and
`bash hooks/mutate-hooks.sh env-guard-program-under-an-env-name-read` reported
the row as `caught`.

## The check stands in AG-282's file

`CLAUDE.md` asks that a new issue's checks go in a file of their own. The
assistant kept this one in `hooks/checks/AG-282.sh`, as the issue's brief says:
it establishes AG-282.9, uses that file's made-up computer, and the list it
changes is there. A two-axis review of `0fe9ddd` raised this and nothing else
against the diff.

## Open

The trial run lists `.env-prod.sh` as `not in the .env form`, though its
contents are in that form: the reason is given by name alone. Nothing was filed.
#296 merges first.
