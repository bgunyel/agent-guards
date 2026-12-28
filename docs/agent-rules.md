# What an unattended agent may do to a repository

These are the rules for a coding agent working in a repository that has
agent-guards installed. They are written once, here: a repository's own
`CLAUDE.md` points to this file rather than restating them, and what a
repository adds is its own values, in `.claude/agent-guards.json` (see
[configuration.md](configuration.md)).

Some of these rules are enforced by the hooks and some are not. Where a hook
enforces a rule, this file names it; where nothing does, it says so. Of the
working policy, one part is enforced: `no-commit-to-main.sh` refuses the
commands listed under *Working policy* on a `dev-NN` branch. The rest of it, and
where a worktree branch starts, are enforced by nothing, so an agent learns
them only by reading this file.

Issue numbers written `clause-and-effect#<n>` are from the repository these
guards were built in, where most of the reasoning below was argued.

## Working policy

* **Unless otherwise stated, an agent shall create a dedicated worktree for its work.**
* **Unless otherwise stated, an agent shall not work on a worktree created by someone else.**
* **If an agent finds out that a worktree already exists, it shall ask the user for permission to work in that worktree.**
* **When an agent finishes its work in its worktree, it will commit and push to its corresponding worktree branch.**
* **When an agent is going to wait for a long run of a test/check suite, a review or something else, it will commit and push to its corresponding worktree branch before it hands off its work.**
* **Unless otherwise stated, an agent should NOT wait for human approval to commit or push to its dedicated worktree branch.**
* **Unless otherwise stated, an agent should NOT wait for human approval to post a comment on an issue related to the work it's working.**

"Unless otherwise stated" does not lift the one refusal among these. With a
`dev-NN` branch checked out, the active one or a superseded one, in the main
checkout or in a linked worktree, `no-commit-to-main.sh` refuses `git commit`,
`merge`, `cherry-pick`, `revert`, `rebase` and `am`, whatever an agent has been
told. A person who wants a commit there makes it from their own terminal, or
with `!` in the session, which no hook sees. It does not refuse `git pull`,
which can write a merge commit, and it does not make a session work in a
worktree of its own: in the main checkout, a commit on a branch that is neither
`main` nor `dev-NN` passes.

## The boundary

An agent may push the branch of the linked worktree it is working in —
non-forced, and naming that branch in the command, because a bare `git push`
takes its destination from configuration an agent can itself change: write
`git push origin <branch>`. That is the whole of what it may push. It may open a
pull request into the active dev branch — naming that base in the command, for
the reason a push names its branch: with no base given a pull request goes to
the repository's default branch, which is `main`. Write
`gh pr create --base dev-NN`, and the same base in whichever of the four
spellings is used, `gh pr edit --base` and the two `gh api` forms included. It
may comment on one, edit one without moving its base, and read one, through
`gh pr view` or through a `gh api` request that does not write. It may not merge
one, review one with a verdict, close or reopen one, or make any write to a
release; it may read one, through `gh release list`, `view`, `download`, `verify`
or `verify-asset`, and through a `gh api` request that does not write. A
worktree branch lives as long as its pull request, and work moves to a new one
once that has merged. `main` and `dev-NN` are a person's to push; on GitHub,
`main` can additionally be protected server-side by a ruleset that requires a
pull request, which no ruleset can do for `dev-NN` while an agent acts with that
person's credentials, since the server cannot tell the two apart. Enforced by
`no-git-push.sh`, `no-pr-decisions.sh`, `no-commit-to-main.sh` and
`no-work-on-stale-branch.sh`, all four built on `lib/command-scan.sh`, three of
them — `no-pr-decisions.sh` for the branch a pull request's base is judged
against, `no-work-on-stale-branch.sh` for the branch a commit is measured
against, and `no-commit-to-main.sh` for the base its refusal names — reading
refs that `report-stale-branches.sh` prunes for them each session, so that each
is only as current as that session's fetch;
agent-guards' suite, `hooks/check-hooks.sh`, checks the boundary in both
directions, and that this paragraph names every hook that carries it. These
hooks see only the Bash tool, so a person's own terminal is not subject to any
of this.

## Values from `.env` files

Nothing from an `.env` file leaves the computer, except the values on a list of
exceptions that only the computer's owner edits. A git hook the owner installs
once per computer holds commits and pushes to that (the README says how), and in
an agent's session with this plugin two more things are refused.

**A `gh` command whose text holds any part of an `.env` value**
(`no-env-value-in-gh.sh`): the title or text of a pull request, issue, comment,
review, release, discussion, issue artifact or agent task, closing comments and
`gh api` writes included, and the files those options name. It is compared with
the `.env` files of the configured folders, and of the repository the command
starts in and of each one it moves to; after a `cd` whose target cannot be told it is
refused. Text the guard cannot read is refused, so write it to a file
and name the file: a variable, the output of a command, piped input, an editor,
a path the command changes folder before, or a file the same command writes or
may write, its target a variable or a pattern. An array, `"$@"` or an unquoted
variable that could carry an option is refused too; quote a number held in one.
The file's path is written out, not held in a variable. A computer where the git
hook was never installed has nothing to compare with, and the guard permits;
the session-start report says so.

**Switching the git hook off** (`no-git-hook-off.sh` and, for `Edit` and
`Write`, `no-git-hook-off-edit.sh`): `--no-verify`, `git commit -n` and
`git am -n`; any change to `core.hooksPath`, on the command line, through
`git config` or the environment; an edit of a git config file; a change to
`~/.agent-guards` through `Edit`, `Write`, `rm`, `mv`, `cp`, `truncate`, `tee`,
`sed -i`, `perl -i` or a `>` redirect; `git clone -c core.hooksPath=…`, which
the new repository keeps; and running the installer. Reading the configuration and
setting other keys are permitted. A person does the rest from their own
terminal. This applies whether or not the computer is set up.

**The limits.** Only an agent's commands in a session with the plugin are
covered: not text typed on github.com, not `curl`, not another tool that writes
to GitHub, and not a person's own terminal. A gist, a repository's description
or a label's, a project's title and readme, a repository variable, the inputs of
`gh workflow run` and the contents of a release asset are not compared. A
command handed on by `trap` or `su -c`, or piped into a shell, is not read.
`find` on the settings folder with `-exec` or `-delete` is not refused. A program
in front of the command that the guards do not know as a wrapper hides it (`exec
gh …`, `uv run gh …`, `watch git commit -n`), and so does a `gh` alias (`gh
alias set c 'issue comment'`, then `gh c 5 --body …`). The guard on the git hook
follows a variable the command assigns outright, not one set by `local`, `for`
or `read`; the `gh` guard does not follow one to the command, so `GH=gh; $GH
issue comment 5 --body …` passes it.
`include.path`, which makes git read further config, `git pull --no-verify`, a
git alias (`git ci -n` where `ci` is `commit`, `git config alias.ci 'commit -n'`)
and a wrapper that changes the environment itself (`sudo -i`, `sudo -H`, `su`)
are not refused. In the
settings folder, `>>` is permitted, as it is onto a protected history file, and
so is any command outside the list above, `chmod`, `ln`, `find -delete` and `dd`
among them. A git config file is guarded against `Edit` and `Write` and the `git
config` command, not against a shell command that rewrites it. A program that
writes a file without the command naming it is not seen. As with the other
guards, these stop mistakes, not adversaries.

## Where a worktree branch starts

A new worktree branch starts at the active dev branch's tip, which is
`origin/dev-NN` and never the local `dev-NN` — the *active dev branch* entry
under Terms says why — and its fork point is set when the worktree is created,
by one of two routes:

- `git worktree add --no-track -b <branch> <path> origin/dev-NN`. Without
  `--no-track` git makes `origin/dev-NN` the branch's upstream, which reads
  `[gone]` once the dev branch is deleted, and the stale-branch guard then calls
  a branch merged that was not.
- `git reset --hard origin/dev-NN` as the first act in a worktree
  `EnterWorktree` has just created — never in one it entered, where the reset
  discards that worktree's commits.

A worktree branch is never cut from another worktree branch's unmerged work: its
pull request targets the active dev branch and would carry the parent's commits.
A subagent that needs a parent's state runs without `isolation: "worktree"`.

Nothing enforces this rule. A branch that skipped it starts where
`worktree.baseRef` in the repository's `.claude/settings.json` puts it, which
under `"fresh"`, the value the config check requires, is `origin/main` unless a
machine's own `settings.local.json` says otherwise. The stale-branch guard
refuses its first commit only while `origin/main` is an ancestor of the active
dev branch — which the SessionStart report reads every session, as its
`main ancestry` line, and argues beside that read.

## Deliberately left open

These stop mistakes, not adversaries: they read the text of a command, so a
caller that means to evade them can. Nine consequences are accepted rather than
fixed, and they are numbered because the count is the part that went stale
last time.

1. **A wrapped command is refused outright rather than assessed**, because
   nothing at all can be read out of a quoted payload — not a destination, not
   a subcommand, not an HTTP method. So `bash -c "git push origin <branch>"`
   is refused though it names the one branch an agent may push, and
   `sh -c "gh pr create --base dev-NN"` though it names the right base, and
   `bash -c "gh pr view 5"` though the boundary paragraph grants that read in
   as many words. Only what a hook guards is refused, so `bash -c "gh issue
   list"` and `bash -c "make test"` are untouched. Run it unwrapped.

2. **The refusal reaches an unwrapped command that merely shares a line with a
   wrapper**, in either order: `bash -c "make test" && gh pr view 5` and
   `gh pr view 5 && bash -c "make test"` are both refused. Each hook asks two
   questions of the whole line — is a wrapper in a command position, and does
   the line carry anywhere on it the thing this hook guards — and never asks
   whether the two are the same command, because telling them apart would mean
   reading inside the quotes, which is the thing that cannot be done. Only the
   second question is the loose one: a wrapper named in passing sits in no
   command position, so `echo "run bash -c later" && gh pr view 5` is
   untouched.

   The two halves are that one shape with a different second question, and the
   width of that question is the whole difference between them.
   `no-git-push.sh` asks for a push, so an ordinary `git status` beside a
   wrapper is untouched. `no-pr-decisions.sh` asks for every surface that
   decides a pull request or a release: the `pr|release|api` group after a
   `gh`, and the REST and graphql spellings of the same decisions, which name
   no `gh` at all. So it never reaches the verb of a wrapped `gh pr` — every
   read of that surface is refused with its writes — while
   `bash -c "make test" && echo state=closed` is refused on the bare word, and
   so is a `gh issue` command whose body text merely carries `pr`, `release` or
   `api`, quoted text having no argument structure to say whether a word is a
   subcommand or prose. `no-pr-decisions.sh` sets that trade out under *The
   trade, taken knowingly, in three parts*, and `check-hooks.sh` pins each.

3. **A quoted multi-line string whose continuation line begins with one of
   these commands is refused although it is only prose** — a blocked comment is
   visible and one edit away, a silently permitted push is neither.

4. **A base written after a command substitution is not seen as that
   command's**, because the tokeniser cuts on its parens; name the base first.

5. **Nothing guards `.claude/settings.json` or the hook files themselves.** Of
   the two `Edit|Write` hooks, `no-git-hook-off-edit.sh` guards git config files
   and the env guard's settings folder (see *Values from `.env` files*), and
   `append-only-docs-edit.sh` guards the folders
   `.claude/agent-guards.json` declares — wherever they stand in a path, a
   linked worktree's under `.claude/worktrees/` among them — and that file
   itself, which an agent may not edit or create
   ([configuration.md](configuration.md#the-file-guards-itself)); it guards
   nothing else under `.claude/`. So `settings.json`, which switches the plugin
   on, is not covered by the boundary it switches on, and neither are the hook
   files, which sit in Claude Code's plugin cache outside the repository, where
   no hook looks. Whether an edit to either prompts at all is left to the
   harness's own permission settings, which are configuration rather than a
   rule of these guards. A repository that calls the config check in CI sees
   one such edit after the fact: a `settings.json` that no longer enables the
   plugin fails `config-check`. The gap is open by the same standard that
   decides the rest — an agent does not *mistakenly* rewrite the hook that just
   refused it — and closing it would make every change to a guard a two-person
   procedure for no gain against the threat actually named.

6. **A command word that is a parameter or a command substitution is not
   resolved**, because no amount of reading the text says what it expands to.
   So `$(command -v gh) pr merge 5`, `` `command -v gh` pr merge 5 `` and
   `$GH pr merge 5` are permitted, and so are the `git` spellings of each.
   Raised as recommendation 4 of clause-and-effect#117's triage, which called
   it a judgement call to settle before implementing; it was settled by
   measuring, against 75,346 Bash commands taken from 661 local session
   transcripts.

   **The close was written first and rejected on its own numbers.** Adding a
   `$(` alternative to `CS_WRAPPER_RE` closes none of the four shapes above.
   The wrapper block is an *and* — is a wrapper in a command position, and does
   the line carry what this hook guards — and the second question is answered
   by patterns that want the tool's name followed by whitespace. A command
   substitution eats that boundary: the line reads `gh)`, not `gh `. Measured,
   the alternative left `$(command -v gh) pr merge 5` and
   `$(command -v git) push origin main` permitted, flipped only
   `$(command -v gh) api -X PUT repos/o/r/pulls/5/merge` — which matches on the
   `/pulls/…/merge` literal and needs no `gh` at all — and refused **9**
   commands that should pass, 8 of them lines of `check-hooks.sh` being edited,
   such as `"$(printf 'sudo git commit -m "git push --all origin"\n' |
   cs_split)"`. Closing it for real would mean widening the second question so
   that `gh)` counts as `gh`, which is consequence 2's loose question widened
   across all prose.

   **The three shapes are not one shape, and the counts are why.** In command
   position, as `CS_WRAPPER_RE` reads one: `$(…)` 88 lines, `` `…` `` 2,469,
   `$VAR` 377. Backticks are overwhelmingly markdown inline code inside a
   heredoc — and that is not a measurement artifact, because these rules read
   raw text too, so a backtick rule would refuse `cat > notes.md <<'EOF'`
   whenever the prose says `` `git push` ``. That is consequence 3's accepted
   class widened by three orders of magnitude. `$VAR` is an agent being *more*
   careful about which binary it runs — `$PYTHON -m pytest` — and refusing it
   punishes the care.

   **A variable is only unresolved while it is the whole word.** `"$VENV/bin/gh"`
   is refused, because the reduction in `cs_split` resets at each `/` and the
   basename it is left with is `gh`, which is the name it spells whatever the
   directory part expands to. So the permitted shape is the one where the word
   is a variable and nothing else, and the refused shape is a path whose last
   component is written out. That is the line this consequence draws, and it was
   drawn by a review of the branch that wrote it: the example here said
   `"$VENV/bin/gh"` was permitted, and the same commit refused it.

   The standing rule these hooks are held to is that a newly found evasion
   earns a fix only if it is a shape an agent would plausibly write, and none
   of the three is: every occurrence measured was prose, an assignment, or a
   deliberate probe. `check-hooks.sh` pins all three as permitted, so the
   decision is a check and not only this paragraph.

7. **Prose is refused when a separator and then a control word or a `)` stand
   in front of a wrapper word**, on a line that also carries a guarded
   command. Since clause-and-effect#134 the anchor opens a command position
   after every character `cs_split` cuts on and after every word it strips, and
   that class is still quote-blind — consequence 2's loose question, one list
   wider. So
   `gh pr comment 5 --body "if true; then bash -c y; fi is now refused"` is
   refused, a comment describing the change that refuses it; so is
   `grep -nE "(ba|z)sh -c" notes.md && gh pr view 5`, the grep a session
   working on these hooks writes, though the same grep alone is untouched. It
   costs refusals and never permissions, and each shape is a check.

   Consequence 2 above still holds of a wrapper merely named in passing, with
   nothing in front of it: `echo "run bash -c later" && gh pr view 5` sits in
   no command position and is untouched. What changed is that a separator or a
   `)` inside the quotes now makes one, and reading whether those quotes are
   prose is the thing a raw-text rule cannot do.

8. **A pull request into another repository is judged against the active dev
   branch of the repository the session runs in.** Since
   clause-and-effect#144, `no-pr-decisions.sh` reads the refs of the directory
   its process runs in, which is the session's, and nothing on the command line
   moves that: `-R other/repo`, `--repo`, `GH_REPO=` and an earlier `cd` all
   reach the same read. So `gh pr create -R other/repo --base dev-04` is
   refused, naming the session repository's active branch, whenever that is not
   `dev-04`, and no base both passes there and names the other repository's
   real one unless the two happen to agree. The way through is `--web` with no
   base, where a person picks it. This is the one consequence here that comes
   from reading refs rather than the text of a command. It is left open under
   the stopping rule, because opening a pull request into another repository
   is not a shape an agent working in one repository writes by accident.
   GH-144.6 pins it as verdicts.

9. **An option written in front of a `gh` subcommand makes the command
   unreadable, and it is refused, reads included.** gh resolves a subcommand
   at the first word that is not an option, and an option it does not know,
   longhand or shorthand, or one taking a value, eats the next word as that
   value — so the verb a hook reads is not the verb gh runs, and
   `gh pr -t view merge 5` is a merge. Since clause-and-effect#118,
   `no-pr-decisions.sh` refuses any option but `-R`, `--repo`, `--hostname`
   and `--help` in front of a word of a guarded path, and `--version` too in
   front of the group, which refuses `gh pr --json title view 5` although the
   boundary paragraph grants reading a pull request through `gh pr view`. In
   front of the group itself it refuses whatever group follows, since with the
   group eaten which group it was is what cannot be read:
   `gh --paginate issue list` is refused although consequence 2 names only the
   `pr|release|api` group. The correction is one edit, the option after the
   subcommand — `gh pr view 5 --json title` — and `gh --version` and
   `gh --help` stay permitted. `lib/command-scan.sh` states the rule once, as
   THE UNREADABLE GH SHAPE, with the search behind the trade, and GH-118's
   checks pin each of these as a verdict.

## Terms

**Active dev branch**:
The single `dev-NN` branch that work lands on today. A worktree branch is
proposed into it by pull request; it reaches `main` only through a pull request
a person merges. There is exactly one at a time, and advancing it on the remote
is a reserved act — `no-git-push.sh` refuses a push of `main` or of any
`dev-<digits>` branch from anywhere.

Its tip is `origin/dev-NN` as the last fetch left it. The local `dev-NN`
is a working copy, not the branch: it is usually checked out in a person's main
checkout with edits in progress, and it can sit behind the remote or ahead of it
with commits nobody has pushed. A worktree branch is therefore never cut from
it. Bringing it up to date is not an agent's to do either — moving it is a
reserved act, below — so the tip an agent reads is the remote-tracking ref, which
the SessionStart fetch in `report-stale-branches.sh` refreshes.

*Which* `dev-NN` is active is read the same way everywhere: the highest
`refs/remotes/origin/dev-[0-9]+` by version sort. Four files derive it from that
one pipeline — the report above, `no-work-on-stale-branch.sh`, since
clause-and-effect#144 `no-pr-decisions.sh`, which judges a pull request's base
against it, and since AG-258 `no-commit-to-main.sh`, which names it as the base
in the worktree command of a refusal. So a session that has not fetched since a rotation reads the
superseded branch as active, and that costs a wrong verdict in BOTH directions:
`--base dev-05` is permitted after the rotation to `dev-06`, which lands a pull
request on the branch on its way out, and `--base dev-06` — the correct base —
is refused. Measured in a fixture holding only the superseded ref. Only where no
`dev-NN` ref can be read at all does the rule fall back to accepting any of them.
A refusal of `no-commit-to-main.sh` read then names the superseded branch as the
base of the worktree it sends an agent to.
_Avoid_: development branch, current branch

**Reserved act**:
An act that belongs to a person and not to an agent: advancing the active dev
branch on the remote — or moving that same remote ref any way other than
advancing it, or deleting that ref — merging any pull request, rotating the dev
branch, removing a worktree or deleting a worktree branch, any write to a
release, and moving a local `main` or `dev-NN`, its ref or the working tree of
the checkout it is checked out in.
Reserved is not a synonym for refused. The hooks refuse the ordinary spellings
of some of these and they stop mistakes, not adversaries; others nothing refuses
at all. `git worktree remove`, the whole of the sweep, and `git branch -d`,
which both the sweep and a rotation end with, pass every hook and are reserved
all the same. So do `git branch -f`, `git fetch origin dev-NN:dev-NN` and
`git pull --ff-only` in the main checkout, each of which moves a local branch a
person owns. Git refuses the first two while that branch is checked out
anywhere, so they reach one that is not; the pull reaches the checked-out one,
and rewrites files with edits in progress. `git merge --ff-only`, the other
spelling of that fast-forward, is refused on a `dev-NN` branch by
`no-commit-to-main.sh`.

Nothing refuses a remote force-move or deletion of the active dev branch's ref
at all, and the wording of this entry was one clause short of naming either
until clause-and-effect#143 measured it. Both pass every registered Bash
hook whenever they are spelled through `gh api` rather than as a push, and
`dev-NN` carries no ruleset to refuse them afterwards the way a protected
`main` does. So does a write to `origin`'s contents that advances the same ref,
and so does a REST merge of any branch into it — an endpoint no hook names at
all, whose effect is the first act this entry reserves. How many such spellings
there are is not recorded here. The sentence that counted them was wrong about
the paragraph it stood in, which already named a further one, and review of the
commit that added it found another still; a count is the part that goes stale,
and a measured set is only ever as wide as the spellings someone thought to
try. The lesson generalises past this entry: an act is reserved by its effect,
and a rule written against one command's spelling guards one spelling.

Where nothing enforces, an agent reports what it found and stops.
_Avoid_: forbidden act, blocked act

**Worktree branch**:
The branch an agent works on, checked out in a linked worktree and proposed into
the active dev branch by pull request. It is the only branch an agent may push,
and only from that worktree.

The permission keys on **where the command runs**, deliberately not on what the
branch is called: `no-git-push.sh` compares `git rev-parse --git-dir` with
`--git-common-dir`, and its header carries the mechanism. A naming rule was
available and is wrong twice over. Worktrees are made two ways — `EnterWorktree`,
which prefixes the branch `worktree-`, and `git worktree add -b`, which does
not — so a prefix rule would disagree between them; and a branch in the main
checkout can be given whatever name the rule looks for, which would carry the
exception to the one place it is meant not to reach. Do not "fix" this into a
rule about the name.

A worktree branch exists for exactly one pull request. When that pull request
merges into the active dev branch the branch is finished: on the remote
GitHub's `delete_branch_on_merge`, where the repository sets it, removes it,
and locally the sweep in the
`branch-hygiene` skill does — one of the acts the *reserved act* entry above
names, so an agent reports a branch whose work is over and removes nothing. The
next unit of work is cut from the active dev branch's tip onto a new branch in
a new worktree; the worktree that produced the merged branch is not reused. That
clause is the operative half. A worktree outliving its branch is precisely how
work gets committed onto a branch whose pull request has already merged, which
happened twice before anything refused it and is what
`no-work-on-stale-branch.sh` now refuses; that file's header names both
occasions.
_Avoid_: feature branch, agent branch
