# 2026-12-28 11:45 +03 · dev-agent-294 — the mutation run calculates its number of jobs (AG-294)

Branch `worktree-issue-294`, cut at `b0ba917`, the head of pull request #298, as
Bertan directed: not at `origin/dev-06`. Commit `cbbefa5` and the one holding
this entry, two ahead of `b0ba917`. The pull request is stacked on #298.

## A fixed 40 would no longer have fitted

The issue's correction replaced the fixed 40 of its body and brief with a
calculation: as many full sets of 40 jobs as deal no job more than 19 rows,
never more jobs than rows, and an error past 240. A number given by hand is
used, now 1 to 240.

At `b0ba917` the registry holds 1,125 rows. The run started by hand on the
branch without inputs printed `1125 rows into 80 shards`, with 14 or 15 rows a
job, and was cancelled
([run 52257536867](https://github.com/bgunyel/agent-guards/actions/runs/52257536867)).
In 40 jobs the largest would have run its 29 rows and a baseline.

## The calculation is checked by running the step

`tests/test_mutations_workflow.py` takes the `deal` step's script out of
`mutations.yml` and runs it against a stand-in `mutate-hooks.sh`, as
`tests/test_check_hooks_workflow.py` does for that workflow's steps. Against the
unchanged workflow 19 of its tests failed and 3 passed. With the change, the
four CI script test files gave 171 passed, and `bash hooks/check-hooks.sh`
passed. The new file is named in `check-hooks.yml`'s test step, which lists its
files one by one.

No suite requirement, no registry row and no guard changed, so no mutation row
was run.

## Open: the margin under 19 rows is thinner than the decision assumed

The 19 rests on the slowest pace seen being about 15.3 minutes a run. The
`check-hooks` job of #298 at `b0ba917` took 16.8 minutes
([run 52246860053](https://github.com/bgunyel/agent-guards/actions/runs/52246860053));
that is one suite run, not a mutation run. At 16.8 minutes, 20 runs take 336 of
the 350, calculated. A full job stays inside its limit up to 17.5 minutes a run.
The jobs dealt today are 16 runs at most. Nothing goes red when the suite slows.
The value was kept as decided.

## Found and not filed

The assistant's first commit-and-push command was refused by `no-git-push.sh`:
"This names 2>, not worktree-issue-294". The assistant ran the commit and the
push apart, without the redirect. The guard at `b0ba917` refuses the same shape:
a quoted argument over two lines before `git push origin <branch> 2>&1 | tail`.
The same push with no such argument before it is permitted.

The pull request into `main` is what confirms the fallback in use: an agent
cannot open one. #298 merges first.
