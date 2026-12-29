# CLAUDE.md

## Before you change anything

- **Work in your own worktree, never in the main folder and never on `dev-NN`:**
  `git worktree add --no-track -b worktree-<name> .claude/worktrees/<name> origin/<active dev-NN>`
- This overrides any skill or prompt that says to commit to the current branch.
- Push only your worktree branch, and open the pull request into the active `dev-NN`, never into `main`.
- `main` and `dev-NN` are Bertan's to push. Merging, tags and releases are Bertan's too.

The full rules are agent-guards' [`docs/agent-rules.md`](docs/agent-rules.md). Read them before you start.

## Working on the guards

These are the rules for changing a guard, its check suite or its mutation registry.

- **Guard code has its own standard of care, apart from product and eval code.**
  A defect in it corrupts no measurement, but it can permit an act that closes every open pull request.
  Its evidence is the check suite, and a green suite is evidence only about the cases it names.
- **No fix lands without a check that fails without the fix.**
- **The suite:** run `bash hooks/check-hooks.sh`, the driver.
  A new issue's checks go in an issue file of their own, `hooks/checks/AG-<n>.sh`.
- **A new requirement is declared in that issue file,** as `AG-<n>` or `AG-<n>.<m>`, with `requirement`.
  Pin its shape there with `shape_pin`, and its `variants` keyword with `variants_pin`
  if it is in the invariance families' scope, which `hooks/requirements.md` defines.
  Until issue AG-265 closes, the suite counts no `AG-` entry as in that scope: give a new one no `variants` and no `variants_pin`.
  With the entry declared and pinned, `bash hooks/generate-requirements.sh` writes its file under `hooks/requirements/`; never edit that file by hand.
- **`GH-<n>` is frozen:** add no new one. In the suite's text a bare `#<n>` is a clause-and-effect issue;
  write an agent-guards issue as `AG-<n>`.
- **The mutation harness,** `hooks/mutate-hooks.sh`, breaks one registered rule at a time in a copy of the hooks.
  A mutation counts as caught only when *every* requirement its row names has a failing check.
- **Run the rows you add or touch before you open the pull request.** `.github/workflows/mutations.yml` runs
  on its own only for pull requests into `main`, so one into `dev-NN` gets no mutation run. Either:
  - locally: `bash hooks/mutate-hooks.sh <row-id>...`
  - in CI, once the branch is pushed: `gh workflow run mutations.yml --ref <branch> -f rows="<row-id> ..."`
- **Write no count of the registry, and no cost of a pass, in a comment or in prose:** nothing goes red when it becomes wrong.
  `bash hooks/mutate-hooks.sh --list` gives both. A literal in a check is different, and deliberate:
  a new row turns the suite's pinned row counts red, and you update them once you have confirmed the change is the one you meant.
- **Before you rename a `cs_*` function, or call one from another hook,** read THE LOAD CONTRACT in
  `hooks/lib/command-scan.sh`. The suite derives which hooks use the library, so keep no list or count of them in this file (`CLAUDE.md`).
