# Mutation pass at `761b56e`

The whole registry of `hooks/mutate-hooks.sh` (191 rows) run against
`761b56e`, the first commit at which the suite passes in agent-guards with
nothing read from outside it (8,510 checks). This is the comparison with
clause-and-effect, where the hooks were copied from at `e59a02d`: each row
declares the outcome it is expected to have, so a row that reports it agrees
with clause-and-effect's registry, and one that does not is a disagreement to
explain. Procedure: [README.md](README.md).

## Result

**The carry is proven: no row reports differently in agent-guards than in
clause-and-effect at `e59a02d`.** 189 rows report what the registry declares;
the two that do not were each run in clause-and-effect at `e59a02d` and report
the same there. For the 189, clause-and-effect's result is the registry's
declaration, not a run of its own: the hooks and the registry here are
unchanged copies of `e59a02d`, so only the suite's inputs (the fixture host,
`hooks.json`) differ, and a row they broke would have stopped reporting what it
declares. The pass ran 2026-11-25 10:00 to
2026-11-26 22:44, the subset and 26 chunks, stopped once overnight (chunk 13,
re-run whole).

| | Rows |
|---|---|
| Report what the registry declares: `caught` | 187 |
| Report what the registry declares: the two self-tests (`did-not-apply`, `survived`) | 2 |
| Do not, and do not in clause-and-effect either: `did-not-complete` where `caught` is declared | 2 |
| Report differently from clause-and-effect | **0** |

Every baseline was green over 278 requirements, and the hooks were
byte-identical after every chunk. The two rows that do not match the registry
are one inherited defect, described under Disagreements, to fix after the
carry.

## How a chunk is judged

Two questions, because they can answer differently:

- **Matches the registry**: every row in the chunk reported the outcome the
  registry declares for it, almost always `caught` (the planted defect turned
  the suite red). This is the harness's own verdict, the line
  `EVERY MUTATION REPORTED WHAT THE REGISTRY EXPECTS`, and what
  `out/mutation/summary.txt` records as `agrees` or `DISAGREES`.
- **Matches clause-and-effect**: every row reported what it reports in
  clause-and-effect at `e59a02d`. A chunk that matches the registry matches
  clause-and-effect too. Each row of a chunk that does not is run again in a
  throwaway clone of clause-and-effect at `e59a02d`, and the chunk matches if
  each reports the same there.

The carry is proven when every chunk **matches clause-and-effect**. Each row
that matches clause-and-effect but not the registry is a defect agent-guards
inherited, listed under Disagreements, and fixed after the carry, while the
guards are frozen.

## Chunks

| Chunk | Rows | Run (2026-11-25 unless stated) | Matches the registry | Matches clause-and-effect |
|---|---|---|---|---|
| subset | 11 (the rows on `append-only-docs-edit.sh` and `report-stale-branches.sh`) | 10:00 → 11:31 | yes: all 11 caught | yes |
| 00 | 7 | 11:42 → 12:31 | no: 6 caught; `bracket-opens-a-collating-element` did not complete | yes: that row does not complete there either |
| 01 | 7 | 12:31 → 13:24 | yes: all 7 caught | yes |
| 02 | 7 | 13:24 → 14:23 | no: 6 caught; `pr-read-refused` did not complete | yes: that row does not complete there either |
| 03 | 7 | 14:23 → 15:19 | yes: all 7 caught | yes |
| 04 | 7 | 15:19 → 16:12 | yes: all 7 caught | yes |
| 05 | 7 | 16:12 → 17:05 | yes: all 7 caught | yes |
| 06 | 7 | 17:05 → 18:01 | yes: all 7 caught | yes |
| 07 | 7 | 18:01 → 18:58 | yes: all 7 caught | yes |
| 08 | 7 | 18:58 → 19:56 | yes: all 7 caught | yes |
| 09 | 7 | 19:56 → 20:59 | yes: all 7 caught | yes |
| 10 | 7 | 20:59 → 22:12 | yes: all 7 caught | yes |
| 11 | 7 | 22:12 → 23:05 | yes: all 7 caught | yes |
| 12 | 7 | 23:05 → 00:02 (11-26) | yes: all 7 caught | yes |
| 13 | 7 | 11-26 10:54 → 12:00 (first try stopped 00:15, laptop off) | yes: all 7 caught | yes |
| 14 | 7 | 12:00 → 13:05 | yes: all 7 caught | yes |
| 15 | 7 | 13:05 → 14:13 | yes: all 7 caught | yes |
| 16 | 7 | 14:13 → 15:29 | yes: all 7 caught | yes |
| 17 | 7 | 15:29 → 16:37 | yes: all 7 caught | yes |
| 18 | 7 | 16:37 → 17:34 | yes: all 7 caught | yes |
| 19 | 7 | 17:34 → 18:38 | yes: all 7 caught | yes |
| 20 | 7 | 18:38 → 19:41 | yes: all 7 caught | yes |
| 21 | 7 | 19:41 → 20:20 | yes: all 7 caught | yes |
| 22 | 7 | 20:20 → 21:00 | yes: all 7 caught | yes |
| 23 | 7 | 21:00 → 21:40 | yes: all 7 caught | yes |
| 24 | 7 | 21:40 → 22:19 | yes: all 7 caught | yes |
| 25 | 5 | 22:19 → 22:44 | yes: 3 caught, and the two self-tests as declared (`did-not-apply`, `survived`) | yes |

## Disagreements

### `bracket-opens-a-collating-element` (chunk 00)

- Declared: `caught` (GH-134). Got: `did-not-complete`. The suite exited 1
  before printing a matrix, with `lib/command-scan.sh`'s load-time message
  "CS_WRAPPER_RE does not compile, …".
- The row edits `CS_SEPARATORS` so the bracket expression built from it does
  not compile. The harness's own notes record the last run of this row on
  2026-09-20, when the guard GH-134.1 added withdrew `cs_split` and the suite
  completed with 1,564 checks red. Today the same guard stops the suite at
  load, and a run that prints no matrix is never read as `caught`.
- **clause-and-effect at `e59a02d` reports the same** (checked 2026-11-25,
  12:33 → 12:42, a throwaway clone, the row alone): baseline green over 278
  requirements, then `did-not-complete` with the same message. So the row's
  declared outcome went stale in clause-and-effect, after its last run, and
  agent-guards carried it faithfully. It is not a defect of the move.
- The guards are frozen during the carry, so the row is not changed here. To
  fix after it: decide what the row should declare now that the guard stops
  the suite at load (and whether "the suite refuses to run" should count as
  the defect being caught), and re-run it.

### `pr-read-refused` (chunk 02)

- Declared: `caught`. Got: `did-not-complete`. The suite exited 1 before
  printing a matrix, with `lib/command-scan.sh`'s load-time message
  "CS_WRAP_OPTION_WORDS is empty; CS_WRAP_OPERAND_WORDS is empty. cs_split is
  withdrawn, …". The same kind as the bracket row: the edit trips the library's
  load-time validity guard, which now stops the suite at load.
- **clause-and-effect at `e59a02d` reports the same** (checked 2026-11-25,
  15:56 → 16:05, a throwaway clone, the row alone): baseline green over 278
  requirements, then `did-not-complete` with the same message. Inherited, not
  a defect of the move.
- With the bracket row this is a class, not one row: a mutation that trips the
  library's load-time validity guard now stops the suite at load, and the
  harness never reads that as `caught`. The fix after the carry is one decision
  for the class (what such rows declare, or whether a refusal to load counts as
  the defect being caught), then a sweep of the registry for every row of it,
  not a row-by-row repair.

## Correction (2026-12-02)

Both diagnoses above are wrong about where the suite stopped. The message each
quotes is the first line of the run's standard error, which is the one line
the harness prints for a `did-not-complete` row. Load-time messages like it
also appear in every green run, from the fixtures that are built with a
broken library on purpose. The library's load-time guard does not stop the
suite.

Both rows stopped at the same place: the guard on the #202 failing-mode
fixture in `hooks/checks/GH-202.sh`, which ended the run with `exit 1`. That
fixture is a copy of `no-pr-decisions.sh` and of the library. With
`pr-read-refused` the hook refuses the guard's ordinary read, `gh pr view 5`.
With `bracket-opens-a-collating-element` the library withdraws `cs_split`, and
the hook refuses everything. So this was one class after all, but the class
is "a fixture guard that exits", not "a library that refuses to load".

The guard now records a FAIL and the run continues (agent-guards issues AG-6
and AG-7, the same convention as step 3g). Measured 2026-12-02 with the change,
`bracket-opens-a-collating-element` was run by hand the way the harness runs
it, under `env -i` and `LANG=C.UTF-8`. The suite printed a matrix with 14
failing checks under GH-134, so the harness reads the row as `caught`. The
pull-request gate's runs record what both rows return now.
