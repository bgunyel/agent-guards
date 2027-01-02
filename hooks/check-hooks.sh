#!/bin/bash
# Regression checks for the hooks under .claude/hooks/ and what they rest on.
# The boundary hooks: no-git-push.sh, no-pr-decisions.sh, no-commit-to-main.sh
# and no-work-on-stale-branch.sh. The convention hooks: pytest-via-uv-group.sh,
# alembic-via-uv-group.sh, append-only-docs.sh and append-only-docs-edit.sh.
# The hooks of AG-284: no-env-value-in-gh.sh, which compares the text of a gh
# write with the .env values, and no-git-hook-off.sh and
# no-git-hook-off-edit.sh, which keep the env guard's git hook on.
# The session report, report-stale-branches.sh, and the tokeniser most of them
# source, lib/command-scan.sh. And the files that run or describe them: the
# hooks.json that registers them, this repository's settings.json, which
# holds the one setting a plugin cannot carry, and agent-guards' own rules,
# docs/agent-rules.md, and CLAUDE.md, CONTEXT.md and the
# branch-hygiene skill's SKILL.md, and the dev-log's README.md, whose rules
# for naming an entry and appending to one are pinned (#157), and the entries
# beside it, each file's first line read against its name (#162). And the one script
# outside .claude/hooks/ reading the session report, the housekeeping skill's
# housekeeping-commands.sh. And the one file beside this suite that nothing here
# runs, mutate-hooks.sh, which runs THIS suite against a mutated copy of the
# hooks: its registry and its guards are checked as text, in the #107 section,
# and its own runs are the evidence that the checks tagged with the requirements
# its registry names can fail. Not the checks here, which is a larger claim than
# any run of it makes: its header counts what its rows reach and names two kinds
# of rule they cannot reach at all. The unqualified sentence stood here until
# Bertan's review of PR #142, contradicting the harness's own header and
# CLAUDE.md both. And split-requirements.sh, which moves `GH-` entries out of
# requirements.md into a file each and which nothing runs for you either: it is
# run here only against fixtures, in the #200 section. And
# generate-requirements.sh, which writes the `GH-` entries the issue files
# declare into that directory, and which this suite runs with --check against
# fixtures and against this repository (#205). And the plugin's plugin.json,
# whose version the opt-in script's pinned release is held to (AG-250).
# Most checks run a hook as a process and read
# its verdict; the rest read one of these files, and each kind is introduced
# where it begins. Every check carries the IDs of the requirements it
# establishes, which requirements.md and the requirements/ directory beside this
# suite define, and a requirement
# no check reaches points at the section of runbook.md it is verified by (#110).
# And the env guard, the git hook a person installs once per computer: the
# comparison program, the git side, the installer and the dispatcher under
# env-guard/, driven against a made-up computer under the fixtures (AG-282).
# And the server check, that no file of a commit names a real database server:
# the check under tools/ and its program, the workflow that calls it, the
# opt-in script's job for it, and the key it reads as configuration.md gives it
# (AG-283).
# And the comparison of every issue file run alone with the whole run,
# files-alone.sh, which CI runs beside this suite (AG-310).
# The section "this suite's header names every file it checks" holds
# this paragraph to settings.json, to the disk and to what the suite reads.
#
# A hook is a process, so the only way to test its verdict is to run it; what
# the rule against calling the function under test forbids is deriving the
# expectation from it. So every verdict below is written as a literal BLOCK or
# ALLOW, and every check that reads a file instead holds it to a literal
# written here or to another file it must agree with.
#
# Check, not probe: every expected verdict is written out in advance, so this
# suite asserts rather than measures. The measuring is scripts/probe_*.py, whose
# answers are not known until they run. CONTEXT.md holds the distinction.
#
# The heredoc checks exist because an earlier version of these hooks blocked the
# commit that introduced them: grep anchors ^ per line, so a wrapped line of a
# commit message naming a refused command read as a command position. The
# indentation and wrapper checks come from the review on PR #35.
#
# The control-word, here-string, <<- , bare-push and gh api checks come from a
# second review of the same branch, and the quoted-<<, bundled-flag,
# flag-before-subcommand and gh api close/release checks from a third. Between
# them those reviews found eight ways past the boundary that this suite did not
# ask about, and it was green before each round. Worth saying plainly rather
# than counting: the suite passed while `if true; then git push --mirror origin;
# fi` was permitted, and passed again while a commit message mentioning `<<EOF`
# blinded both hooks for the rest of the command.
#
# The redirect checks come from a fourth review, of PR #48, and are the first
# of these to name a defect in the refusing direction rather than the
# permitting one: every redirect on an otherwise permitted push was refused,
# because nothing removed redirections and the operator read as a refspec. It
# survived three rounds of review for that reason -- it refuses too much, and
# the workaround is to drop the redirect -- and was filed anyway, because the
# question it gets wrong is the one lib/command-scan.sh exists to answer once.
#
# The quoted-separator checks come from a fifth review, of dev-05, and are the
# second group to name a defect in the refusing direction. They are also the
# first whose cost lands on the work of editing these files: cs_split cut on a
# separator inside quotes, so an ordinary `sed -i` substitution written with |
# as its delimiter yielded a push that does not exist, and it fired twice in a
# live session against that session's own edits. The pairs matter more than the
# individual verdicts there -- the anchored and unanchored spellings of one
# substitution are pinned side by side, because it was the anchor that decided
# the verdict and that is the part that reads as arbitrary.
#
# Issue #69 brought the first checks here that are not about the boundary at
# all. Four hooks carry a CLAUDE.md convention rather than the agent boundary --
# pytest-via-uv-group.sh, alembic-via-uv-group.sh, append-only-docs.sh and its
# Edit companion -- and three of the four had no coverage whatever. What the
# sweep found in them is the finding this suite keeps making: the reported
# defect was in the refusing direction, and the serious ones were in the other.
#
# The refusing one is that neither uv-group hook sourced lib/command-scan.sh,
# so a name matched as an argument or as prose and an ordinary
# `grep -rn pytest docs/` was refused. Intermittently, which is the part worth
# pinning: the match needed a separator before the name, so a quoted mention
# was permitted or refused according to whether a quote or a space happened to
# sit in front of it. Those pairs are checked side by side.
#
# The permitting ones were in the append-only guarantee. `rm -rf docs/dev-log`
# was permitted while `rm -rf docs/dev-log/`, one character away, was refused;
# truncate and tee overwrote an entry without naming a redirect; and every
# spelling of an entry's path that did not reduce to the one literal prefix the
# Edit companion stripped was permitted on a file that exists. None of the
# three was in the original report of that issue, and none had a check.
#
# So a green run is not a measure of the boundary. A check suite is evidence
# about the cases it names and about nothing else, and every case here was
# named by someone who went looking for one it had missed.
#
# Issue #106 is the first attempt to widen that sentence rather than repeat it.
# Nearly every defect above was a SPELLING of a command already judged correctly
# -- indentation, a flag before the subcommand, a redirect read as a refspec, a
# separator inside quotes, sudo in front of a wrapper -- so the invariance
# families near the foot of this suite take a seed command with a literal verdict,
# rewrite it under a fixed list of transformations, and assert that every variant
# reaches the seed's verdict or one declared beside it with its reason. It is
# still evidence about the cases it names: the transformations are a list someone
# wrote. What it changes is the cost of the next one, which is asked of every seed
# at once rather than of the command whose review found it. Its first run found
# four defects -- #134, #135, #136 and #139, three of them in the permitting
# direction -- and this suite was green before each. Two of the four needed a
# transformation widened before they appeared, which is this section's own
# thesis one level up and is recorded where each widening stands.
#
# The base checks come from issue #40 rather than from a review: all four
# spellings that create or retarget a pull request were permitted, and the
# quietest of them named nothing at all -- with no base given, a pull request
# goes to the repository's default branch, which is main. They are grouped by
# what they establish rather than by spelling, because a rule that held for
# gh pr create and not for gh api would be the defect that ticket was filed
# against. Each was mutation-checked: weakening the dev-NN test, dropping the
# missing-base refusal, dropping either gh api rule, and dropping the wrapper
# rule each turn a named group of them red.
#
# No expectation here depends on where the suite is run. One used to: whether
# pushing "this branch" was permitted was read off the invoker's own checkout,
# held in a variable and announced by a banner, and most no-git-push.sh checks
# ran with the invoker's working directory. Issue #94 is what that cost. Run
# from the main checkout, which normally sits on a reserved branch, every own-branch
# push was refused by the reserved-branch rule as well, so a mutant that
# permitted the main checkout outright left this suite green; and the rules
# behind that refusal were exercised only when someone happened to run the
# suite from a linked worktree, where the issue's mutants turned it red 95
# times against 0 from the main checkout. The banner decided which run had
# happened by comparing `git rev-parse --git-dir` with `--git-common-dir` as
# strings, the very comparison the defect was in.
#
# So every no-git-push.sh check now runs in a named directory of one fixture
# this suite builds -- a main checkout on an ordinary branch and a linked
# worktree, with a subdirectory two levels deep in each, and a symlink to each
# -- which is PUSH_MAIN and PUSH_WT below. no-work-on-stale-branch.sh checks
# already ran in named fixtures of their own, one per lifecycle state, because
# a stale branch, a merged one and a diverged dev branch cannot share one
# repository; #94 adds the subdirectories and the symlink to the lifecycle
# fixture, where the main checkout and the stale worktree stand.
#
# no-commit-to-main.sh is checked in two classes, because issue #43 rebuilt it
# on lib/command-scan.sh and did not preserve its behaviour -- that file's
# behaviour included its defects. The invariant class is written in identical
# literals on both sides of the migration and pins what was preserved, which is
# the file's purpose. The defective class names what it got wrong before, and
# each of those checks carries the verdict it used to return: `ok ALLOW (was
# BLOCK)` is the migration's evidence, and reverting the file turns exactly
# those red with `got` equal to the recorded `was`. An all-green run on both
# sides would have been evidence that the migration changed nothing. Sixteen
# invariants, eighteen flips, and four that name which refusal fired. The two
# that had this file fail closed without its library are no longer in that class
# or in this section: issue #84 found the same question asked of one hook of four
# and one function of three, and moved it to the load-contract section at the foot
# of this suite, which drives six checks for this file alone.
#
# A review of the migration found eight more permitting verdicts of the same
# kind, seven of them shapes an agent writes without meaning anything by them:
# `git push -u origin HEAD` from main, `git checkout main && git commit`,
# `sudo` and `timeout` in front of either, `git --git-dir <path>` in its
# separated spelling, and the file permitting everything when its library was
# not beside it. Four of those were fixed in lib/command-scan.sh rather than
# here, and they were holes in no-git-push.sh too. That is the ninth review
# round on these files to find something the suite did not ask about.
#
# Some of those checks depend on which branch is checked out where the hook
# runs, and one on the difference between that and where the command would run.
# They are run with the hook's working directory inside a throwaway repository
# on main or on a dev branch rather than in this one, because this one is
# neither. `git branch --show-current` reports an unborn branch, so the
# fixtures need no commits.
#
# Issue #98 is about the evidence rather than the hooks: a hook that crashed, or
# was never found, passed every ALLOW-expecting check here. The comments beside
# several fixture guards named that for the one cause each guarded; nothing named
# the class. Every helper that runs a hook now reads its exit status one way --
# exit 0 is ALLOW, exit 2 is BLOCK, anything else FAILs the check whatever it
# expected -- and `verdict`, in checks/library.sh, is where that is answered
# and argued.
#
# THE SUITE IS MORE THAN THIS FILE, which is its driver (#204). Every check is in
# a file under checks/ that this file sources, and this file keeps what they
# share: the arguments, the prelude with its fixtures and cheap values, the list
# of what it sources and in which order, and the final verdict.
# checks/library.sh holds the helpers more than one file calls, and its header
# states which functions belong there. checks/unsplit.sh holds every check
# written before the split. An issue file, checks/GH-<n>.sh, holds the checks
# the work that closed issue <n> wrote. And checks/end-of-run.sh holds the
# checks that read the whole record, and is sourced last. The words are
# CONTEXT.md's, and why the suite is split this way, and what was rejected, is
# docs/adr/0004-check-suite-split-by-issue.md; what follows is only how.
#
# HOW A LOOP ADDS TO THE SUITE, which is the conventions and not the reasons:
#   - A new issue's checks go in a new issue file, named by the issue, which
#     opens with its own section heading, printed with `section`, ends with
#     the line `sourced_to_end` and calls it nowhere else. Its name is all it
#     takes to be sourced: the driver derives $SUITE_CHECKS below from the
#     directory, in ascending order of the issue number, and no line of this
#     file is edited to add one (#295). `source_checks` fails the run on a file
#     under checks/ that is on no list -- one whose name is not `GH-<n>.sh`,
#     `unsplit.sh`, `end-of-run.sh` or the library -- and on one that does not
#     end with that line; the record fails it on a second call. Every heading the file prints,
#     its opening one and any after it, is printed with `section`. Nothing
#     refuses one printed with `echo` or `printf`: it is not written down, so
#     GH-204.8's check counts its rows for the heading before it; and past the
#     file's opening -- where `source_checks` has already cleared REQ -- it
#     does not clear REQ, so the tag before it carries into its rows.
#   - An existing issue's checks move out of the unsplit file only when a loop
#     touches them for its own reasons.
#   - A move keeps the same set of rows, keeps their order within the issue file
#     they move to, and keeps every `says_first` pair in one file.
#   - A move leaves no section heading behind with no rows under it, and none
#     orphaned: the heading is printed by the issue file or by this driver.
#   - SHARED SETUP (AG-310). Every file gives the same results alone, under
#     `--only`, as in the whole suite, so what one file sets no other may read
#     unasked. A cheap value more than one file reads is set in this prelude,
#     those the library's functions read among them, since the library defines
#     functions and nothing else. An expensive one -- repositories, a PATH of
#     symlinks, `mutate-hooks.sh --list` -- is built by a `build_` function in
#     the library, only when a file asks and at most once a run. An issue file
#     names what it reads with `needs` before it reads it, the unsplit file what
#     is built, where it used to build it, and `needs` stops the run when an
#     input is missing. A
#     fixture moves out of the unsplit file only when an issue file or a
#     library function needs it.
#   - A check lives in the file of the issue whose work wrote it, whatever its
#     tags. Coverage is a property of the tags in the ledger, never of which
#     file a check is in, so a check tagged GH-148 is not moved into a GH-148
#     file for its tag.
#   - A new `GH-` entry is declared in the issue file whose checks establish
#     it, with `requirement <ID> <<'REQ'` at the start of a line and its fields
#     as the body, and its shape is pinned there too, with `shape_pin` -- and
#     its `variants` keyword with `variants_pin`, when it is in the invariance
#     families' scope. Its file under requirements/ is written by
#     `bash .claude/hooks/generate-requirements.sh` and never by hand, and no
#     token of it goes into REQUIREMENT_SHAPE or INV_SCOPE, which hold the
#     entries written before #205 (#205). `requirement` and `shape_pin` are
#     in the library, moved there by #215, whose issue file was their second
#     caller, and `variants_pin` is there too, moved by #144 for the same
#     reason.
#
# Run: bash .claude/hooks/check-hooks.sh
#      bash .claude/hooks/check-hooks.sh --matrix   the requirements matrix, issue #104
#      bash .claude/hooks/check-hooks.sh --only <file>...
#          a PARTIAL RUN (AG-309): only the named files of checks/, by bare name
#          and in the order of the list below, and then the end-of-run file.
#          It is not a run of the suite and says so, first and last; what the
#          end-of-run file cannot answer about it is left out and named. Works
#          with --matrix, in either order. A chosen issue file runs under
#          `set -u`, and one that reads what another file defined fails (AG-310).
#      CHECK_HOOKS_RECORD=<dir> bash .claude/hooks/check-hooks.sh
#          also write, under <dir>, which must be empty or not there, what each
#          check file recorded (AG-310); see `record_after` in the library. The
#          output and the exit status are the same.
#      CHECK_HOOKS_DIR=<dir> bash .claude/hooks/check-hooks.sh
#          judge the hooks in <dir> instead of the ones beside this file, which is
#          how mutate-hooks.sh runs this suite against a mutated copy (#107).
#          A relative path is read from where the caller stood, not from here.
#
# WHERE THE CALLER STOOD, kept before the cd below moves this process into
# .claude/hooks/. An override spelled relatively means "relative to me", and
# resolving it after that cd made `CHECK_HOOKS_DIR=lib` name this repository's
# own lib/ -- a directory that is there, so the run would have gone on and
# judged it. Found by Bertan's review of PR #142. mutate-hooks.sh passes an
# absolute path and never saw it, which is the half of this override no harness
# exercises.
INVOKED_FROM=$PWD
cd "$(dirname "$0")" || exit 1
# TWO DIRECTORIES, ONE OF THEM BY DEFAULT THE OTHER. $HOOKS is what is JUDGED:
# the hook files run as processes, the library they source, the text of each,
# and requirements.md and requirements/ beside them. $SUITE_DIR is what they are judged AGAINST and
# where this file itself lives: settings.json, CLAUDE.md, CONTEXT.md, the two
# skills, and this suite's own text. Every path below is one or the other on
# purpose, and the split is what #107's harness needs -- it copies the hooks to
# a temporary directory, breaks one rule there and asks this suite whether
# anything goes red, and the documents that copy is held to have to be this
# repository's rather than copies nobody edits.
#
# Three things stay on the SUITE side that read as though they belong on the
# other, and each would be a check about a file nothing ran:
#   - this file. $HOOKS/check-hooks.sh under an override is a copy that is not
#     the program running, so the self-audits below -- the header naming every
#     file, `pass` and `fail` being the only printers -- would be evidence about
#     text nobody executed.
#   - the working directory a hook is run in. It has to be inside a git
#     repository, because half the verdicts here are read off `git branch
#     --show-current` and the branch state around it; a temporary copy is not
#     one. So `check` and `inv_dir hooks` run in this directory and invoke the
#     hook out of $HOOKS.
#   - $REPO_ROOT and every document derived from it.
SUITE_DIR=$(pwd)
HOOKS=$SUITE_DIR
# THE TOOLING BESIDE THE HOOKS: the files in .claude/hooks/ that are not hooks
# and are not judged as ones. This suite, the files it sources, and the harness
# that runs it against a copy of the rest. One rule, because three questions
# that read it are one fact -- none of them is executed from $HOOKS, whatever an
# override says. None is a tokeniser consumer though each of the two above names
# the library in code; none can be a mutation target, because the copy's text
# would be read and never run; and their text is read off $SUITE_DIR below
# rather than off $HOOKS.
# It was three separate spellings of that one fact before Bertan's review of
# PR #142, and the one it did not have was the middle one: mutate-hooks.sh was
# an accepted mutation target, judged on text nobody executed.
#
# IT IS A RULE AND NOT A LIST (#204): a regular expression over a path relative
# to .claude/hooks/, matching the two files above and every file under checks/,
# where the files this suite sources live. A list is what the next file is not
# on, and a file under checks/ is added by every loop that writes checks, so the
# rule is written for the directory and adding one never touches it.
#
# EVERY FILE UNDER checks/, AT ANY DEPTH, SPELLED PLAINLY. Each segment after
# `checks/` is a name that is not `.` and not `..`: one not opening with a dot,
# or a dot and then something other than a dot, or two dots and then anything
# at all -- so `.a.sh` and `...` are names and `.` and `..` are not. It was
# `checks/.+`, which took `checks/../no-git-push.sh`, a hook, as the tooling:
# a text check spelled `$SUITE_DIR/checks/../no-git-push.sh` was accepted and
# read this repository's hook under an override instead of the copy (review of
# PR #216, round 1). Its first fix was one level with no leading dot, which
# reopened the class from the other side (round 2): `checks/./library.sh`,
# `checks//library.sh` and `checks/sub/x.sh` were then not the tooling, so they
# were judged as hooks, and a hook is accepted when it is read from $HOOKS and
# runnable as a registry row. So the rule is exact, and the spellings it does
# not take are not left to fall through. A consumer that ACCEPTS on it -- the
# text-check rule, which takes a tooling file read off $SUITE_DIR, and the #204
# check that every file the driver sources is the tooling are the ones today --
# refuses an empty, `.` or `..` segment before it asks this, so a looser rule
# there could not accept one; each such refusal is driven by a fixture of its
# own. The harness's `row_fault` and this
# suite's audit of the registry ask this first, and refuse on every branch,
# this one included: their order decides which reason is printed, never
# whether the row runs (review of PR #216, round 3, which found this comment
# saying every consumer asked the segments first; round 4 found the second
# consumer that accepts, which asked none).
#
# It is spelled in bracket expressions rather than with backslashes because awk
# and [[ =~ ]] read it too, and `awk -v` would eat a backslash. mutate-hooks.sh
# spells it identically, and the #204 section holds the two to each other.
TOOLING='^(check-hooks[.]sh|mutate-hooks[.]sh|checks/([^/.][^/]*|[.][^/.][^/]*|[.][.][^/]+)(/([^/.][^/]*|[.][^/.][^/]*|[.][.][^/]+))*)$'
# An override that names a directory missing one of the files beside this suite
# would turn most of this suite red for that reason, and a harness reading the
# result would count every mutation as caught -- its permitting direction. So
# the files are derived off this directory and each one required over there,
# and a missing one stops the run rather than failing a check.
if [ -n "${CHECK_HOOKS_DIR:-}" ]; then
  # CDPATH is cleared for both steps and both are `cd --`: a bare `cd` consults
  # $CDPATH and lands wherever that says, and `cd -` prints $OLDPWD, which would
  # leave $HOOKS a two-line string rather than a path.
  HOOKS=$(CDPATH= cd -- "$INVOKED_FROM" 2>/dev/null \
          && CDPATH= cd -- "$CHECK_HOOKS_DIR" 2>/dev/null && pwd) || {
    echo "CHECK_HOOKS_DIR=$CHECK_HOOKS_DIR is not a directory; nothing was judged" >&2
    exit 1
  }
  for f in "$SUITE_DIR"/*.sh "$SUITE_DIR"/lib/*.sh "$SUITE_DIR"/*.md "$SUITE_DIR"/requirements/*; do
    [ -r "$f" ] || continue
    [ -r "$HOOKS/${f#"$SUITE_DIR"/}" ] || {
      echo "CHECK_HOOKS_DIR=$HOOKS does not hold ${f#"$SUITE_DIR"/}, which is beside this suite; the checks against it would prove nothing" >&2
      exit 1
    }
  done
fi

# THE SUITE READS NO STDIN (#223). Nothing here reads what this run was started
# with, and a check that did would read whatever its caller happened to hand
# it: the rest of the registry under mutate-hooks.sh, which feeds each row's
# run from a here-string, or a pipe that never closes, where the read waits.
# `requirement` called without its heredoc was such a read. So stdin is
# /dev/null from here on, before any file under checks/ is sourced, and a
# heredoc or a pipe still gives a single command its own; a `requirement`
# with no heredoc records an empty body, which the end of the run names.
exec 0</dev/null

FAILED=0
# The ledger, the tag and the record of which hooks ran. What each one is, and
# the functions that write them -- `record`, `pass`, `fail`, `req`, `section`
# and `ran` -- are in the helper library; the variables are set here because
# the library defines functions and nothing else.
LEDGER=
REQ=
RAN=
JUDGED=
# THE HELPER LIBRARY, checks/library.sh: every function this suite calls from
# more than one of its files, and nothing else. Its header states the rule.
#
# THE FILES THIS DRIVER SOURCES, all of them under checks/, in the order it
# sources them: the library first, here, and then the checks, through
# `source_checks` at the end of this prelude -- $SUITE_CHECKS, the unsplit file
# first and then each issue file in ascending order of its issue number, or the
# part of it `--only` named (AG-309), and $SUITE_LAST after them, whatever the
# list says.
#
# DERIVED, AND NOT A GLOB (#295). $SUITE_CHECKS was a line written here, and
# every loop that added an issue file appended its name to it, so any two such
# loops conflicted on it and each merge of one stopped the others' CI until the
# line was resolved by hand. `suite_checks`, in the library, now reads it off
# the directory: the unsplit file, then every `GH-<n>.sh` sorted by <n> as a
# number. It is not a glob handed to the routine, which would source whatever
# lay there: any other file under checks/ -- a merge's `.orig`, an editor's swap
# file, `GH-12a.sh`, `notes.sh` -- is on no list, and `source_checks` fails the
# run on it and never sources it. The order is load-bearing only for the
# unsplit file, first, and the end-of-run file, last, which reads the record
# every check before it wrote. Among the issue files it was measured not to
# be: the whole suite ran with them in the old list's order, ascending and
# descending, and the three agreed row for row. So the order among them is one
# nobody chose, as ADR 0004 said a listing's would be, and it is fixed, so a
# file that comes to depend on it is red on the pull request that adds it and
# never a flake. ADR 0006 records the runs and supersedes 0004's trade.
# $SUITE_SOURCED is all of them, as paths under this directory.
#
# Read off $SUITE_DIR and never off $HOOKS: they are the suite that runs, not
# the hooks it judges, which is the reason given for this file in the
# two-directories paragraph above. A library that did not load would leave
# every check below a `command not found`, which prints no FAIL and sets no
# FAILED -- a green run having asked nothing -- so it stops the run instead.
SUITE_LIBRARY=library.sh
SUITE_LAST=end-of-run.sh
. "$SUITE_DIR/checks/$SUITE_LIBRARY" || {
  echo "checks/$SUITE_LIBRARY did not load; nothing was judged" >&2
  exit 1
}
declare -F record pass fail req section >/dev/null || {
  echo "checks/$SUITE_LIBRARY loaded without the functions every check prints through; nothing was judged" >&2
  exit 1
}
# After the library, whose function derives it. One that could not list the
# directory would leave the unsplit file alone on the list, and `source_checks`,
# listing the same directory for strays, would find none to fail on -- a green
# run without one issue file in it -- so that stops the run. A library without
# `suite_checks` is a `command not found` here, whose status stops it too.
SUITE_CHECKS=$(suite_checks "$SUITE_DIR/checks") || {
  echo "checks/ could not be listed, so the files to source could not be derived; nothing was judged" >&2
  exit 1
}
# THE ARGUMENTS, read after the list is derived, which the names `--only` takes
# are held to (AG-309). Without `--only` they are read as they were before it.
# With it, every argument is `--matrix`, `--only` or a name that follows
# `--only`: one the run cannot place would otherwise be a shorter run than the
# caller asked for. Each usage error exits 64 here, before any check file is
# sourced, so it prints no verdict and no matrix.
SUITE_USAGE='usage: bash .claude/hooks/check-hooks.sh [--matrix] [--only <file>...]'
MATRIX=
SUITE_ONLY=
SUITE_BAD=
SUITE_NAMES=()
# An argument that begins with `--only` and is not exactly it, `--only=x` or a
# quoted `--only x`, is read here as the option misspelt, and refused below:
# asked only of the whole word, it set no option and, after `--matrix`, ran the
# whole suite. A test of the arguments joined also matched a word inside one.
for SUITE_ARG; do case $SUITE_ARG in --only*) SUITE_ONLY=1 ;; esac; done
if [ -n "$SUITE_ONLY" ]; then
  SUITE_TAKING=
  SUITE_GIVEN=
  for SUITE_ARG; do
    case $SUITE_ARG in
      --matrix) MATRIX=1; SUITE_TAKING= ;;
      --only) [ -z "$SUITE_GIVEN" ] || SUITE_BAD=${SUITE_BAD:-'--only is given twice'}
              SUITE_GIVEN=1; SUITE_TAKING=1 ;;
      -*) SUITE_BAD=${SUITE_BAD:-"$SUITE_ARG is not an option"} ;;
      *) if [ -n "$SUITE_TAKING" ]; then SUITE_NAMES+=("$SUITE_ARG")
         else SUITE_BAD=${SUITE_BAD:-"$SUITE_ARG does not follow --only or one of its names"}; fi ;;
    esac
  done
else
  case "${1:-}" in
    '') ;;
    --matrix) MATRIX=1 ;;
    *) echo "$SUITE_USAGE" >&2; exit 64 ;;
  esac
fi
# SUITE_CHOSEN is the check files this run sources before the end-of-run file:
# every one on the list, or those `--only` named. $SUITE_CHECKS stays whole,
# with $SUITE_SOURCED, $SUITE_FILES and $SUITE_TEXT below, since checks read
# them as the text of the whole suite. SUITE_UNCHOSEN is the rest of the list,
# which `source_checks` has to tell from a file that is on no list; and
# SUITE_PARTIAL is empty for a whole run, and for a partial one the files it
# runs, which its first and last lines name.
SUITE_CHOSEN=$SUITE_CHECKS
SUITE_UNCHOSEN=
SUITE_PARTIAL=
if [ -n "$SUITE_ONLY" ]; then
  [ -n "$SUITE_BAD" ] \
    || SUITE_CHOSEN=$(chosen_checks "$SUITE_CHECKS" ${SUITE_NAMES[@]+"${SUITE_NAMES[@]}"}) \
    || SUITE_BAD=${SUITE_CHOSEN:-'the names could not be held to the list'}
  [ -z "$SUITE_BAD" ] || {
    printf 'check-hooks.sh: %s; nothing was judged\n%s\n' "$SUITE_BAD" "$SUITE_USAGE" >&2
    exit 64
  }
  for f in $SUITE_CHECKS; do
    case " $SUITE_CHOSEN " in
      *" $f "*) ;;
      *) SUITE_UNCHOSEN="$SUITE_UNCHOSEN${SUITE_UNCHOSEN:+ }$f" ;;
    esac
  done
  SUITE_PARTIAL="$SUITE_CHOSEN $SUITE_LAST"
fi
# WHERE THE RECORD OF EACH CHECK FILE GOES (AG-310), when the caller named a
# directory. Taken out of the environment, so that a run of this suite started
# by a check of this run does not write into it. It has to be empty or not
# there: a record left from another run would be compared as this one's.
SUITE_RECORD=${CHECK_HOOKS_RECORD-}
unset CHECK_HOOKS_RECORD
if [ -n "$SUITE_RECORD" ]; then
  case $SUITE_RECORD in /*) ;; *) SUITE_RECORD=$INVOKED_FROM/$SUITE_RECORD ;; esac
  mkdir -p -- "$SUITE_RECORD" 2>/dev/null && [ -z "$(ls -A -- "$SUITE_RECORD")" ] || {
    echo "CHECK_HOOKS_RECORD=$SUITE_RECORD is not an empty directory this run can write; nothing was judged" >&2
    exit 1
  }
fi
# AND A COPY OF IT, which the last lines and the EXIT trap read: every check
# file shares this shell, and one that assigned SUITE_PARTIAL would otherwise
# turn a partial run's last line into a whole run's, or have a whole run leave
# out the checks and still say all of them passed. `source_checks` fails the run
# on a file that changes either name, and puts it back.
SUITE_PARTIAL_AT_HEAD=$SUITE_PARTIAL
# With --matrix the check lines go nowhere and the matrix is what is printed, on
# the stdout this line keeps as fd 3. A fixture guard still speaks on stderr.
# SUITE_OUT_FD is that stdout, for what is said of a partial run, and a copy of
# it even without --matrix: a run that ends inside a function whose stdout is
# redirected runs the EXIT trap under that redirection, and the trap's last line
# would go with it (AG-310).
if [ -n "$MATRIX" ]; then exec 3>&1 >/dev/null; SUITE_OUT_FD=3; else exec {SUITE_OUT_FD}>&1; fi
[ -z "$SUITE_PARTIAL" ] \
  || printf 'PARTIAL RUN, not a run of the whole suite. The check files it runs, in order: %s\n' \
       "$SUITE_PARTIAL" >&$SUITE_OUT_FD
SUITE_SOURCED=
for f in $SUITE_LIBRARY $SUITE_CHECKS $SUITE_LAST; do
  SUITE_SOURCED="$SUITE_SOURCED${SUITE_SOURCED:+ }checks/$f"
done
# AND A LIBRARY THAT LOADED WITHOUT ONE OF ITS OTHER FUNCTIONS is the same
# hazard one helper at a time, which the five names above do not ask about: with
# `lacks` deleted from the library the run printed 35 `command not found` lines
# on stderr, 35 fewer results, and ALL CHECKS PASSED. Found by review of PR
# #216. A list of the other names would be what the next helper is not on, so
# the question is asked of every command instead: bash calls this function for
# any command it cannot find, and it writes down which. That is all it can do.
# Bash runs it in an environment of its own -- a fork, even when the missing
# command was called from this shell -- so a FAILED it set would be lost and a
# `fail` it called would go unrecorded, and inside a $( ) anything it printed on
# stdout would become the captured value. So it writes one line, the one bash
# would have printed -- `<file>: line <n>: <command>: command not found`, the
# file as it was run or sourced -- to $NOT_FOUND and to stderr, and returns
# bash's own status, and the foot of this suite fails on anything in that file.
# Measured, both halves: the handler sets nothing a caller can see, and records
# from a $( ), a ( ), this shell and a function alike; and with the handler and
# without it, bash's stderr is byte for byte the same.
#
# WHAT IT DOES NOT REACH, named. $NOT_FOUND is set once the fixtures directory
# exists, so a command missing before then still prints and is not counted. A
# command missing in the --matrix program is counted: it runs after the foot's
# rows but before the final verdict, which reads the record last. And a child
# the suite runs with `bash -c` -- GH-204.2's library-alone
# legs among them -- is another shell, which does not inherit the handler.
# Exporting it is not the answer: the hooks this suite runs are such children
# too, and they would inherit it and change their own stderr (review of PR
# #216, round 2).
NOT_FOUND=
command_not_found_handle() {
  local line
  printf -v line '%s: line %s: %s: command not found' "${BASH_SOURCE[1]}" "${BASH_LINENO[0]}" "$1"
  [ -n "$NOT_FOUND" ] && printf '%s\n' "$line" >> "$NOT_FOUND"
  printf '%s\n' "$line" >&2
  return 127
}
# FOR `set -u` IN A PARTIAL RUN (AG-310); see `strict_after` in the library. A
# stderr of this shell's own, which the EXIT trap writes to when the run ends
# while a chosen file's stderr is being kept; and how this bash, in this locale,
# ends the message it prints for an unbound variable, asked of it rather than
# written here.
exec {SUITE_ERR_FD}>&2
SUITE_UNBOUND=$( (set -u; unset SUITE_NOT_SET; : "$SUITE_NOT_SET") 2>&1 )
SUITE_UNBOUND=${SUITE_UNBOUND##*: }
[ -n "$SUITE_UNBOUND" ] || {
  echo "bash said nothing of an unbound variable under set -u, so a partial run could not hear of one; nothing was judged" >&2
  exit 1
}
SUITE_STRICT_FILE=
# Recorded on the line after its definition, for the reason LOADED_BODY below
# gives: a redefinition of the handler would silence every missing command.
declare -A LOADED_BODY=()
LOADED_BODY[command_not_found_handle]=$(declare -f command_not_found_handle)

# Two throwaway repositories, one on main and one on a dev branch, so that a
# hook reading `git branch --show-current` can be asked both questions from a
# suite that runs on neither. They hold no commits and no remotes: an unborn
# branch is still reported by name, and nothing here reaches a remote.
FIXTURES=$(mktemp -d)
# THE SOURCING RECORD, and what it has to say by the end: every file
# `source_checks` sources, started and run to its last line, in the order it was
# listed, in this shell -- each end marker naming the line it was written from,
# which is the file's last. See `source_checks` in the library for how each marker
# is written, and the checks after the last file for how the two are compared.
SOURCED="$FIXTURES/sourced"
: > "$SOURCED"
SOURCED_SHELL=$$
SOURCED_WANT=$(for f in $SUITE_CHOSEN $SUITE_LAST; do
                 printf 'start %s\nend %s %s\n' "$SUITE_DIR/checks/$f" "$SUITE_DIR/checks/$f" \
                   "$(sed -n '$=' -- "$SUITE_DIR/checks/$f" 2>/dev/null)"
               done)
# Set once the last line has been printed, for the EXIT trap to ask.
SUITE_SAID=
# THE EXIT TRAP, which removes the fixtures and asks on the way out what nothing
# else can: a check file that runs `exit 0` ends the run there, with
# no verdict printed and a status a caller reads as a pass. So a run leaving
# with status 0 and a sourcing record short of what it has to say leaves with 1
# instead, and says why. Any other status is kept: a fixture guard's `exit 1`
# already fails, and a usage error's 64 is set before this trap is. A partial
# run that leaves before its last line was printed says here that it failed,
# so that its last output says it was partial (AG-309). Code in a variable so
# that the #204 checks can drive it.
SUITE_EXIT_CODE='SUITE_STATUS=$?
set +u
if [[ -n ${SUITE_STRICT_FILE-} && $BASHPID == "$$" ]]; then
  cat -- "$SUITE_STRICT_ERR" >&"$SUITE_ERR_FD"
  printf "check-hooks.sh: the run ended inside %s; what it wrote to stderr is above\n" "$SUITE_STRICT_FILE" >&"$SUITE_ERR_FD"
fi
if [[ $SUITE_STATUS == 0 && -n $SOURCED ]] && [[ $(< "$SOURCED") != "$SOURCED_WANT" ]]; then
  printf "%s\n" "the run ended with status 0 before every file it sources had run to its last line; the sourcing record says:" "$(< "$SOURCED")" >&2
  SUITE_STATUS=1
fi
if [[ -n $SUITE_PARTIAL_AT_HEAD && -z $SUITE_SAID ]]; then
  printf "PARTIAL RUN FAILED: it ended before its verdict; chosen to run: %s\n" "$SUITE_PARTIAL_AT_HEAD" >&$SUITE_OUT_FD
  [[ $SUITE_STATUS != 0 ]] || SUITE_STATUS=1
fi
if [[ -n ${SUITE_RECORD-} && -n $SUITE_SAID && $BASHPID == "$$" ]]; then
  printf "%s\n" "$SUITE_STATUS" > "$SUITE_RECORD/status"
fi
rm -rf "$FIXTURES"
exit $SUITE_STATUS'
trap "$SUITE_EXIT_CODE" EXIT
LEDGER="$FIXTURES/ledger"
: > "$LEDGER"
SUITE_STRICT_ERR="$FIXTURES/strict-stderr"
# What the comparison of two records needs beside them: the directory this run's
# temporary paths are under, and the commit whose suite ran.
if [ -n "$SUITE_RECORD" ]; then
  printf '%s\n' "$FIXTURES" > "$SUITE_RECORD/fixtures" \
    && { git -C "$SUITE_DIR" rev-parse HEAD 2>/dev/null || echo unknown; } > "$SUITE_RECORD/commit" || {
    echo "the record could not be written under $SUITE_RECORD; nothing was judged" >&2
    exit 1
  }
fi
RAN="$FIXTURES/ran"
: > "$RAN"
# WHAT no-pr-decisions.sh WAS ASKED, AND WHERE, written by the hook's own
# process rather than by the helper that ran it (#144). Every run of a file named
# no-pr-decisions.sh this suite starts appends one line to $JUDGED: the directory
# the process is in, resolved with `pwd -P`; the path it was started by; and its
# stdin, with newlines, tabs and NULs made spaces so that one run is one line.
# GH-144.4 reads it at the head of the end-of-run file.
#
# THROUGH BASH_ENV, which bash sources before the script whenever it starts one
# non-interactively, so the record does not depend on the route a check takes to
# the hook: a helper, a loop at a file's top level, `bash <hook>`, or a copy of
# the hook in a fixture all start a bash that reads it. It was a `judged` call in
# each helper, and a derivation holding the helpers that call `hook_path` equal
# to the ones that call `judged`. Review of PR #158's round 1 measured that
# route past it three ways -- a hook run outside any function, a helper whose
# name holds a digit, and both lists matching nothing -- and a derivation over
# source text will always have another spelling, which is the reason this record
# was built to replace the text derivations in the first place.
#
# WHAT IT DOES TO THE HOOK: it reads stdin into a file, records it, and hands the
# hook that file as its stdin, byte for byte; the file is unlinked once opened.
# Every tool is an absolute path, resolved here, because many checks run the hook
# under a PATH that holds none of them. It touches no other script, and unsets
# the one variable it sets. What it cannot see, named: a process started with
# BASH_ENV cleared (`env -i`, which this suite uses only to load its own library
# in a child), and a hook that is not bash.
JUDGED="$FIXTURES/judged"
: > "$JUDGED"
JUDGED_ENV="$FIXTURES/judged-env.sh"
{
  printf 'case ${0##*/} in\n  no-pr-decisions.sh)\n'
  printf '    if __judged_in=$(%q %q); then\n' "$(command -v mktemp)" "$FIXTURES/judged-stdin.XXXXXX"
  printf '      %q > "$__judged_in"\n' "$(command -v cat)"
  printf '      printf %q "$(pwd -P)" "$0" "$(%q %q %q < "$__judged_in")" >> %q\n' \
    '%s\t%s\t%s\n' "$(command -v tr)" '\n\t\0' '   ' "$JUDGED"
  printf '      exec 0< "$__judged_in"\n'
  printf '      %q -f -- "$__judged_in"\n' "$(command -v rm)"
  printf '    fi\n    unset __judged_in ;;\nesac\n'
} > "$JUDGED_ENV"
export BASH_ENV="$JUDGED_ENV"
# Every section heading, with the number of rows the ledger held when it was
# printed; see `heading_mark` in the library.
HEADINGS="$FIXTURES/headings"
: > "$HEADINGS"
# Where each block of verdict fixtures begins and ends, as the number of rows
# the ledger held there (#279); see `verdict_fixtures` in the library.
VERDICT_MARKS="$FIXTURES/verdict-marks"
: > "$VERDICT_MARKS"
# What the issue files declared and pinned (#205): a record per `requirement`
# call and a line per `shape_pin` or `variants_pin` call, which the end of the
# run holds the files under requirements/ and the shared literals to. See
# `generated_bad` in the library for what each holds.
#
# NAMED FOR THE SUITE, AND HELD WHERE THEY ARE (#223). They were `DECLARED` and
# `PINNED`, words any check might use for a scratch value, and every file of
# the suite shares this shell: an issue file that assigned either would send
# every later declaration or pin to that value, and the end of the run would
# read that one. So the names carry the suite's prefix, and the end of the run
# fails on either one not being what it is here, as it does for $NOT_FOUND. A
# fixture points them elsewhere for one command, or inside a subshell, and
# that ends where the command or the subshell does.
SUITE_DECLARED="$FIXTURES/declared"
: > "$SUITE_DECLARED"
SUITE_PINNED="$FIXTURES/pinned"
: > "$SUITE_PINNED"
SUITE_DECLARED_AT_HEAD=$SUITE_DECLARED
SUITE_PINNED_AT_HEAD=$SUITE_PINNED
# Which rows of the ledger each file sourced recorded, a line a file, written by
# `record_after` in every run (AG-311).
SUITE_SLICES="$FIXTURES/slices"
: > "$SUITE_SLICES"
NOT_FOUND="$FIXTURES/not-found"
# Where the verdict expects the record to be. The GH-204.5 self-test points
# $NOT_FOUND elsewhere and puts it back. A section that copied that and did not
# put it back would leave the handler and the verdict both on the new file, and
# whatever the handler had written to this one before the move would never be
# read; the verdict fails on the two differing, and says so (round 6 of the
# review of PR #216; this comment had the hazard backwards until round 7).
NOT_FOUND_AT_HEAD=$NOT_FOUND
: > "$NOT_FOUND"
# THE SUITE'S OWN TEXT, which several checks below read: a pinned sentence, a
# derivation over every function, the header. It is more than this file, so no
# check names this file to read it -- a read of check-hooks.sh alone would miss
# whatever is in the library and pass for its absence. They read $SUITE_TEXT,
# every file of the suite in source order, or a range of it through
# `suite_range`, which fails on a range that matched nothing.
#
# SOURCE ORDER is this driver first and then each file in $SUITE_SOURCED in the
# order it is sourced -- the library, the unsplit file, each issue file, the
# end-of-run file -- so the header this suite opens with is still the first
# thing in it. $SUITE_FILES is that list, and the line that sets it is the one
# place code names this file by its path, other than to run it; the #204
# section holds the suite to that. A check that needs to know where one file
# ends and the next begins -- which function is defined where -- reads the
# files it lists.
SUITE_FILES=("$SUITE_DIR/check-hooks.sh")
for f in $SUITE_SOURCED; do
  SUITE_FILES+=("$SUITE_DIR/$f")
done
suite_text() {  # suite_text -- every file of this suite, in source order
  cat -- "${SUITE_FILES[@]}"
}
SUITE_TEXT="$FIXTURES/suite-text"
suite_text > "$SUITE_TEXT" || {
  echo "the suite's own text could not be read; the checks that read it would prove nothing" >&2
  exit 1
}
git init -q -b main "$FIXTURES/on-main"
git init -q -b dev-99 "$FIXTURES/on-dev"
ON_MAIN="$FIXTURES/on-main"
ON_DEV="$FIXTURES/on-dev"
# An unmade fixture makes ( cd "$dir" && hook ) return 1, which `verdict` FAILs
# (see there for when it did not). The guard stays so that it is reported once,
# as what it is, rather than as a column of FAILs each blaming its own check.
# `git init -b` needs git 2.28.
[ -d "$ON_MAIN/.git" ] && [ -d "$ON_DEV/.git" ] || {
  echo "fixtures were not created; git init -b needs git 2.28 or newer" >&2
  exit 1
}

# THE HOST IS A FIXTURE (agent-guards step 2), and it is built here, before
# any check file is sourced (AG-1, step 3c): since the hooks read each
# repository's .claude/agent-guards.json, a hook run before the host exists is
# a hook run in a repository that protects nothing, and every check of the
# append-only rules in front of it read that as a permit. In clause-and-effect the suite
# lived inside the project it guarded and borrowed that project's own files;
# here it is built from fixtures/host/ at every run, one commit, so that
# a check never depends on what some real repository holds that day. The
# repository the suite itself lives in is SUITE_REPO (end-of-run.sh), a
# different directory on purpose. Read off $SUITE_DIR, never $HOOKS: a mutated
# copy of the hooks carries no fixtures.
REPO_ROOT="$FIXTURES/host"
cp -R "$SUITE_DIR/fixtures/host" "$REPO_ROOT" \
  && git init -q -b fixture "$REPO_ROOT" \
  && git -C "$REPO_ROOT" add -A \
  && git -C "$REPO_ROOT" -c user.email=checks@example.invalid -c user.name=checks commit -q -m host || {
  echo "the host fixture was not built from fixtures/host/; the checks against it would prove nothing" >&2
  exit 1
}
# AND IT IS THE PROJECT EVERY HOOK IS HANDED, unless a check names another.
# Claude Code always sets CLAUDE_PROJECT_DIR for a hook, so a hook run with it
# unset is a hook in no session; and since the hooks read the repository's
# configuration through it (AG-1), what that hook would see was whatever the
# caller's environment held -- nothing at all from a terminal, the session's
# own project from inside one. Exported here, once, so every run of this suite
# hands its hooks the same project whoever starts it; a check that means
# another sets it on its own invocation, and one that means none unsets it.
export CLAUDE_PROJECT_DIR="$REPO_ROOT"

# Where no-git-push.sh checks run: issue #94. A main checkout and a linked
# worktree of one repository, each with a subdirectory two levels deep, so that
# the one thing that separates a permitted push from a refused one -- where the
# command runs -- is a named directory rather than wherever the suite was
# started from.
#
# The main checkout is on an ordinary branch and not on main. On main a push is
# refused by the reserved-branch rule as well, so a main checkout mistaken for a
# linked worktree would still be refused and the mistake would not show; on
# feature-x the main-checkout refusal is the only thing standing between the
# command and a permitted push, which is what makes a check of it evidence.
#
# origin exists because the hook requires the first bare argument of a push to
# be a remote of this repository. Nothing here ever reaches its URL. One commit,
# because `git worktree add` needs something to check out.
PUSH_MAIN="$FIXTURES/push-main"
PUSH_WT="$FIXTURES/push-wt"
PUSH_BRANCH=wt-branch
git init -q -b feature-x "$PUSH_MAIN"
GP="git -C $PUSH_MAIN -c user.email=checks@example.invalid -c user.name=checks"
$GP remote add origin "$FIXTURES/unreachable-remote.git"
$GP commit -q --allow-empty -m base
$GP worktree add -q -b "$PUSH_BRANCH" "$PUSH_WT"
mkdir -p "$PUSH_MAIN/src/deep" "$PUSH_WT/src/deep"
# TWO MORE LINKED WORKTREES, STANDING ON THE BRANCHES AN AGENT MAY NOT PUSH.
# Every refusal of main or of a dev branch above comes from the command NAMING a
# branch that is not this worktree's, and none of those worktrees stands on one --
# so the hook's own test of $CURRENT, the two lines that refuse a push from a
# worktree that IS on main or on dev-NN, was reached by no check here. Found by
# registering that rule as a mutation (#107): it survived, with the whole of this
# suite green and 36 checks tagged US-2 among them. Bertan's review of PR #142 is
# why the registry had a row for it to survive.
PUSH_WT_DEV="$FIXTURES/push-wt-dev"
PUSH_WT_MAIN="$FIXTURES/push-wt-main"
$GP branch main
$GP worktree add -q -b dev-05 "$PUSH_WT_DEV"
$GP worktree add -q "$PUSH_WT_MAIN" main
# The same two checkouts reached through a symlink. check_in's `cd` is logical,
# so the hook starts with $PWD naming the link while git reports the real path:
# a canonicalisation that followed $PWD rather than the directory would compare
# the one against the other and read the main checkout as a worktree again.
PUSH_MAIN_LINK="$FIXTURES/push-main-link"
PUSH_WT_LINK="$FIXTURES/push-wt-link"
ln -s "$PUSH_MAIN" "$PUSH_MAIN_LINK"
ln -s "$PUSH_WT" "$PUSH_WT_LINK"
# Every directory guarded: a check against a directory that is not there exits 1
# from the cd, which `verdict` FAILs; this names the directory once, where a
# column of FAILs would each blame its own check. The branch halves are guarded
# too, because a worktree on the wrong branch turns every own-branch ALLOW into a
# refusal for a reason no check names.
for d in "$PUSH_MAIN" "$PUSH_MAIN/src" "$PUSH_MAIN/src/deep" \
         "$PUSH_WT" "$PUSH_WT/src" "$PUSH_WT/src/deep" \
         "$PUSH_MAIN_LINK/src/deep" "$PUSH_WT_LINK/src/deep"; do
  [ -d "$d" ] || {
    echo "the push fixture directory $d was not created; the checks against it prove nothing" >&2
    exit 1
  }
done
# And origin: without it every push is refused as naming no remote, so each
# BLOCK below would pass for that reason rather than the one it names.
[ "$(git -C "$PUSH_MAIN" branch --show-current)" = feature-x ] \
  && [ "$(git -C "$PUSH_WT" branch --show-current)" = "$PUSH_BRANCH" ] \
  && git -C "$PUSH_WT" remote | grep -qx origin || {
  echo "the push fixture is not on feature-x and $PUSH_BRANCH with an origin remote; the checks against it prove nothing" >&2
  exit 1
}
# And the two that stand on the withheld branches. A worktree on the wrong branch
# would turn each refusal below into one for a reason no check names, which is
# the whole shape those checks exist to rule out.
[ "$(git -C "$PUSH_WT_DEV" branch --show-current)" = dev-05 ] \
  && [ "$(git -C "$PUSH_WT_MAIN" branch --show-current)" = main ] || {
  echo "the push fixtures standing on dev-05 and main are not on those branches; the checks against them prove nothing" >&2
  exit 1
}
# The nolib and halflib fixtures are built beside the checks that drive them, at
# the foot of this suite. They were here, and one hook of four was copied into
# them; see the load-contract section for why that question is asked in one place
# now.

# THE OPT-IN FIXTURES, what tools/opt-in.sh is driven with (AG-250); here
# since AG-261's issue file became their second user. The helpers that drive it
# are in the library.
AG250="$FIXTURES/ag250"
AG250_STUB="$AG250/stub"
mkdir -p "$AG250_STUB"
# The stand-in claude. It appends its arguments to $AG250_LOG, one call a line,
# and acts on $AG250_CLAUDE: `ok` does what the real CLI does, `fail` exits 1,
# and `no-marketplace` or `no-install` exits 0 from that command having
# written nothing, so each of the script's two reads after the calls is asked
# alone.
cat > "$AG250_STUB/claude" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "$AG250_LOG"
case "${AG250_CLAUDE:-ok}" in
  fail)   echo "stand-in claude: failing as told" >&2; exit 1 ;;
esac
s=.claude/settings.json
mkdir -p .claude
[ -f "$s" ] || echo '{}' > "$s"
case "$*" in
  'plugin marketplace add bgunyel/agent-guards --scope project')
    [ "${AG250_CLAUDE:-ok}" = no-marketplace ] && exit 0
    jq -e '.extraKnownMarketplaces["agent-guards"]' "$s" >/dev/null && exit 0
    f='.extraKnownMarketplaces["agent-guards"] = {source: {source: "github", repo: "bgunyel/agent-guards"}}' ;;
  'plugin install agent-guards@agent-guards --scope project')
    [ "${AG250_CLAUDE:-ok}" = no-install ] && exit 0
    jq -e '.enabledPlugins["agent-guards@agent-guards"] == true' "$s" >/dev/null && exit 0
    f='.enabledPlugins["agent-guards@agent-guards"] = true' ;;
  *) echo "stand-in claude: not a call opt-in.sh makes: $*" >&2; exit 3 ;;
esac
jq "$f" "$s" > "$s.new" && mv "$s.new" "$s"
EOF
chmod +x "$AG250_STUB/claude"
# The three settings rows check-config.sh prints when all pass.
AG250_ROWS_OK='ok    settings.json declares the marketplace agent-guards, from GitHub, bgunyel/agent-guards|ok    settings.json enables agent-guards@agent-guards|ok    settings.json sets worktree.baseRef to "fresh"'
AG250_CALLS='plugin marketplace add bgunyel/agent-guards --scope project|plugin install agent-guards@agent-guards --scope project'
# A workflow, other than guards.yml or not, that calls config-check.yml.
AG250_CALLER='jobs:\n  ag:\n    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.2.0\n'
AG250_WF=.github/workflows/guards.yml
# The stand-in git fails check-ignore for the path AG250_GIT_PATH names, with
# AG250_GIT_STATUS, and is the real git for everything else. With
# AG250_GIT_FORM it fails only the query whose first option that is, so the
# second of the script's two is failed after the first has answered.
AG250_GIT="$AG250/git-stub"
mkdir -p "$AG250_GIT"
cat > "$AG250_GIT/git" <<EOF
#!/bin/bash
if [ "\$1" = check-ignore ] && [ "\${*: -1}" = "\$AG250_GIT_PATH" ] \\
   && case "\${AG250_GIT_FORM:-any}" in any|"\$2") true ;; *) false ;; esac; then
  echo "stand-in git: failing as told" >&2
  exit "\$AG250_GIT_STATUS"
fi
exec $(printf %q "$(command -v git)") "\$@"
EOF
chmod +x "$AG250_GIT/git"
# A repository for a fixture to add as a submodule, holding a folder c.
ag250_repo submodule-source
mkdir "$AG250/submodule-source/c"
touch "$AG250/submodule-source/c/keep"
ag250_isolated git -C "$AG250/submodule-source" add -A
ag250_commit "$AG250/submodule-source"
# A stand-in that was not written would leave the real claude or git to answer,
# and a source with no commit cannot be added as a submodule.
[ -x "$AG250_STUB/claude" ] && [ -x "$AG250_GIT/git" ] \
  && ag250_isolated git -C "$AG250/submodule-source" rev-parse -q --verify HEAD:c/keep >/dev/null || {
  echo "the opt-in fixtures were not built; the checks against them would prove nothing" >&2
  exit 1
}

# THE CHEAP SHARED INPUTS (AG-310): the values more than one check file, or a
# function of the library, reads. Here, where both kinds of run have them; what
# is built is in the library. An issue file names the ones it reads with
# `needs`, which is where an empty one stops the run, so none is judged here: a
# copy of this driver over stub check files has no hooks.json to derive one
# from.
SUITE_BUILT=' '
# The caller's HOME, which `cap_home` puts back after the gh guard's rows.
SUITE_HOME=${HOME:-}
REAL_GIT=$(command -v git)
# The identity every fixture commit is made under.
GE="-c user.email=checks@example.invalid -c user.name=checks"
# The harness, which this suite reads and runs with --list, and never judges.
MUT="$SUITE_DIR/mutate-hooks.sh"
# The registration, and the hooks it runs on Bash, in registered order.
SETTINGS="$SUITE_DIR/hooks.json"
XH_HOOKS=$(jq -r '.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[].command' "$SETTINGS" 2>/dev/null \
             | sed 's|.*/||; s|"$||')
# What a write of a refusal to stderr looks like, for `arms` and `fn_writes`;
# the #109 section of the unsplit file argues the two spellings.
STDERR_WRITE='>&[[:space:]]*2|>[[:space:]]*/dev/stderr'
# What the farm's stand-in gh says when something runs it; see `farm_stub_gh`.
FARM_STUB_SAYS='gh: check-hooks.sh PATH-fixture stub, a name and not a program (GH-155.1)'
# The hooks that source the library, as a literal the #84 section holds to the
# files.
LIB_CONSUMERS="alembic-via-uv-group.sh append-only-docs-edit.sh append-only-docs.sh no-commit-to-main.sh no-env-value-in-gh.sh no-git-hook-off-edit.sh no-git-hook-off.sh no-git-push.sh no-pr-decisions.sh no-work-on-stale-branch.sh pytest-via-uv-group.sh"
# What the #62 checks of the unsplit file hold the hooks' copies to, and the
# AG-258 issue file holds its own copy to as well.
DEV_DERIVATION=$(cat <<'DERIVATION'
DEV=$(git for-each-ref --format='%(refname:lstrip=2)' 'refs/remotes/origin/dev-*' 2>/dev/null \
      | grep -E '^origin/dev-[0-9]+$' | sort -V | tail -1)
DERIVATION
)
CANONICAL_DIR=$(cat <<'CANONICAL'
canonical_dir() {
  [ -n "$1" ] || return 1
  (CDPATH= cd -- "$1" >/dev/null 2>&1 && pwd -P)
}
CANONICAL
)
PAIRING='check-hooks.sh holds the four equal, so a change here is a change there'
ARGUMENT='sort makes dev-09 beat dev-10, and an unfiltered glob lets origin/dev-foo'
POINTER="no-work-on-stale-branch.sh's header, rather than twice here in different words"

# The library UNDER CHECK, not the one beside this file: the checks below call
# its functions directly, and under #107's override the copy being judged is the
# one they have to call.
. "$HOOKS/lib/command-scan.sh"

# EVERY FUNCTION AND VARIABLE THE LIBRARY AND THE TOKENISER DEFINE, as bash
# holds them. The foot of this suite asks each one again and fails on any that
# was redefined or removed in between, which is how a helper written again in a
# later section -- the library's names are English words -- replaces the
# library's for every check after it without a word; and a tokeniser variable
# such as `CS_WRAPPER_RE` assigned again would change the tokeniser every later
# check asks about. The handler is recorded where it is defined, above.
#
# Read off bash and not off the text, because the text has had to be read three
# times: `name() {` alone, then with `name ()`, `function name` and
# `function name()`, and round 3 of the review of PR #216 found `holds() ( ... )`
# and `holds ( ) { ... }` passing all four. The body of a function is any
# compound command bash takes, so a reader of its text is always one spelling
# behind; `declare -f` is bash's own reading, and a body that changed changed
# whatever it was spelled as.
#
# AND READ OFF THE FILES, NOT OFF THIS SHELL AT SOME LINE. The record was taken
# of this shell once both were loaded, about 200 lines after the library, and a
# redefinition in between became the baseline itself: `holds ( ) { ... }` in the
# prelude survived green (round 4). So each file is sourced alone in a child
# with an empty environment, which defines what the file defines and nothing
# else, and what that child holds is the record -- there is no line of this
# file between the source and the record for anything to stand in. The empty
# environment is also why a function or a `CS_*` variable exported by whoever
# ran this suite is neither added to the record nor dropped from it. A
# variable's attributes are left out of the comparison, so an exported copy of
# one cannot make a false red: its value is what the tokeniser reads. Measured
# before it was relied on: for all 65 names, what the child prints is
# byte-identical to what a shell that sourced the same files prints.
#
# What it does not reach, named: a function the driver defines -- a prelude or
# section helper, not across the file boundary -- other than the handler; a
# redefinition that puts the same body back; and a builtin the comparison uses,
# `declare`, `printf` or `eval`, shadowed by a function of that name.
#
# AND THE CHILD SAYS HOW IT ENDED, apart from what it recorded (#279). It ran
# `. "$1" || exit 1`, and the head asked only whether the record was empty, so
# three different things were read as two. A copy that sourced with a non-zero
# status left an empty record, and the run stopped before any section saying
# the file "defined nothing", which it had not; under mutate-hooks.sh that row
# came back did-not-complete instead of judged. And a child that died partway
# through printing left a partial record that passed as a whole one. So the
# child now records whatever sourcing defined, whatever status it returned,
# and writes that status on fd 3 before it records anything; and `record_of`
# reads the child's own exit status as well. A file that sourced non-zero, and
# a child that did not finish, is a FAIL row at the head, and the run goes on
# to its verdict. A file whose sourcing defined nothing still stops the run.
# See `record_loaded` in the library. Measured before it was relied on,
# against the library and the tokeniser at 0d5829d: the record this child
# writes is byte for byte the one the child before #279 wrote, 30,498 and
# 57,596 bytes.
#
# AND AFTER THE SOURCE THE CHILD RUNS NO PROGRAM, ONLY BASH'S OWN LISTINGS
# (review rounds 1 to 3 of PR #330). The child used to record in a loop, in the
# shell that had just sourced the file, and each round of that review found
# something more the file could leave there to change the record while the
# child called it whole: IFS, nullglob, nocasematch, an EXIT trap, an alias of
# `declare` (round 1); the child's own variables, and builtins disabled with
# `enable -n` (round 2); `exit` aliased to `:` under every guard written
# after the source, and a trace written into the record (round 3). Each fix
# was a guard, and each guard was more program for the next state to reach.
# So the program went instead:
#   - The names the child starts with are `declare -F` and `compgen -v`,
#     written to fd 4 before the source, in a shell nothing has touched. The
#     variables are `compgen -v`'s, the listing the child before #279 took
#     both sides from, and not `declare -p`'s: the two disagree about bash's
#     starting set in both directions. `declare -p` lists OLDPWD, declared and
#     unset, so a file that changed directory had it left out of the record;
#     and it prints SECONDS, RANDOM and COMP_WORDBREAKS with no value, so a
#     rule over its text that dropped OLDPWD let those in (round 6 of the
#     review of PR #330, which measured both).
#   - Everything after the source is on the source's own line, one brace
#     group, which bash parses whole before the file runs: no alias the file
#     defines reaches any of it.
#   - What it runs is the status, to fd 3; `enable declare`; and `declare -F`,
#     `declare -f` and `declare -p`, to fds 5, 6 and 7, then `e:` on fd 7. No
#     loop, no word splitting, no pattern, no variable of the child's own, and
#     nothing on its standard output, which `record_of` sends to /dev/null, so
#     that a trace pointed at fd 1 goes nowhere. Descriptors 3 to 7 are closed
#     while the file is sourced.
#   - Every comparison is made in the suite's shell, by `record_dump`, which
#     refuses a dump that is not whole or holds a line bash would not have
#     written there; see the library.
# What the file can still do to the child, and what comes of it. By mistake:
# disable `declare` and `enable` both, skip every command with a DEBUG trap
# under extdebug, or write text into a dump that is not in bash's shape, and
# the dump or its marker is missing or refused, which is a FAIL row. On
# purpose, it can forge the record, and that is a limit, named and not
# guarded, since these checks stop mistakes and not adversaries: a status and
# a dump in bash's shape, written through the descriptors bash saves 3 to 7 at
# while the file is sourced, from a DEBUG trap that outlives the source, from
# an EXIT trap, or by a function named after a builtin the child calls --
# `declare`, `enable` or `printf`, the shadowed-builtin limit named above --
# is read as bash's own (round 4 of the review of PR #330, which measured each
# on bash 5.2.21).
#
# Measured with each change: the record of the library and of the tokeniser is
# byte for byte the one the child before #279 writes -- 42,534 and 72,227
# bytes on the merge of dev-05 at 1486270, whose tokeniser #202 grew by 427
# lines, and 46,585 and 72,227 at df17124, in round 4 of that review.
LOADED_CHILD='\declare -F >&4 && \printf "e:\n" >&4 && \compgen -v >&4 && \printf "e:\n" >&4 || \exit 3
{ . "$1" 3>&- 4>&- 5>&- 6>&- 7>&- >/dev/null 2>&1; \printf "%s" "$?" >&3; \enable declare; \declare -F >&5 && \declare -f >&6 && \declare -p >&7 && \printf "e:\n" >&7; } 2>/dev/null'
declare -A LOADED_FROM=() LOADED_STATUS=()
for f in "$SUITE_DIR/checks/$SUITE_LIBRARY" "$HOOKS/lib/command-scan.sh"; do
  record_loaded "$f" "$FIXTURES/record" || exit 1
done
# The names sourcing the library defined, which the #204 section holds the
# scanner that reads its text to.
SUITE_LOADED=$(for k in "${!LOADED_FROM[@]}"; do
                 [[ $k != \$* && ${LOADED_FROM[$k]} != "$HOOKS/lib/command-scan.sh" ]] && printf '%s\n' "$k"
               done | LC_ALL=C sort)
# WHICH OF THEM BASH NOW HOLDS DIFFERENTLY, OR NOT AT ALL: a name a line, in no
# order. Code in a variable and not a function, because the foot of this suite
# runs it to decide whether a function was redefined, and a function it called
# could be the one redefined: round 4 of the review replaced `fail` with a
# no-op, and the foot's own verdict went with it. So nothing here calls a
# function. The #204 section runs the same text against a fixture.
LOADED_CHANGED_CODE='for LOADED_K in "${!LOADED_BODY[@]}"; do
  if [[ $LOADED_K == \$* ]]; then
    LOADED_NOW=$(declare -p "${LOADED_K#\$}" 2>/dev/null); LOADED_NOW=${LOADED_NOW#declare -* }
  else
    LOADED_NOW=$(declare -f "$LOADED_K" 2>/dev/null)
  fi
  [[ $LOADED_NOW == "${LOADED_BODY[$LOADED_K]}" ]] || printf "%s\n" "$LOADED_K"
done'
# AND THE VERDICT THOSE QUESTIONS GIVE -- a recorded function or variable
# changed, a command not found, the not-found record moved -- taken after every
# check and every helper, and followed only by LEDGER_VERDICT_CODE below, the
# blank `echo` and the `if` that print the summary line, and the exit. The foot of the #104 section records a row for each, but a row is
# printed and recorded through `pass` and `fail`, and a redefined helper can
# undo whatever FAILED said before it: `fail() { FAILED=0; }` exited 0 with the
# foot red (round 5 of the review). So the verdict is taken again after every
# helper has run, from this text, which calls none; it can set FAILED and cannot
# clear it. Code in a variable so that the #204 section can drive it with a
# fixture for each way it has to fail.
FOOT_VERDICT_CODE='LOADED_CHANGED=$(eval "$LOADED_CHANGED_CODE")
if [[ -n $LOADED_CHANGED ]]; then
  printf "%s\n" "a function or tokeniser variable this run started with was redefined or removed during it:" "$LOADED_CHANGED" >&2
  FAILED=1
fi
if [[ -s $NOT_FOUND ]]; then
  printf "%s\n" "a command this suite called was not found:" "$(< "$NOT_FOUND")" >&2
  FAILED=1
fi
if [[ $NOT_FOUND != "$NOT_FOUND_AT_HEAD" ]]; then
  printf "%s\n" "the not-found record was moved during the run, so what was written to $NOT_FOUND_AT_HEAD was not read:" "$NOT_FOUND" >&2
  FAILED=1
fi'
# AND THE SOURCING RECORD IS WHAT IT HAS TO SAY, asked after every helper has
# run for the reason FOOT_VERDICT_CODE gives, and before it: nothing between
# this and the exit can clear FAILED. Code in a variable, calling no function,
# so that the #204 checks drive it.
SOURCED_VERDICT_CODE='if [[ $(< "$SOURCED") != "$SOURCED_WANT" ]]; then
  printf "%s\n" "the files the driver sources did not each run from start to end, in order, in this shell; the sourcing record says:" "$(< "$SOURCED")" >&2
  FAILED=1
fi'
# AND A FAIL THE LEDGER HOLDS FAILS THE RUN, whatever FAILED says by then: a
# second source for the verdict, independent of the first. The #204 section
# drives the verdict above with a fixture that goes red if it clears a failure
# it was given, but that row can only print a FAIL; a verdict mutated to clear
# FAILED would clear the FAIL it had just caused, and a red run would exit 0 with
# ALL CHECKS PASSED (round 6 of the review of PR #216). Every FAIL printed in
# this shell is recorded, by `fail`, so the ledger is the record of what failed,
# and this reads it with builtins alone.
# A row is `tags TAB direction TAB result TAB label`, and neither the tags, the
# direction nor the label can hold a tab, so a FAIL result is the one row with
# TAB FAIL TAB in it; matched whole, because reading fields with IFS set to a tab
# would collapse an empty tag field and read the wrong column.
LEDGER_VERDICT_CODE='while IFS= read -r LEDGER_ROW; do
  if [[ $LEDGER_ROW == *$'"'"'\t'"'"'FAIL$'"'"'\t'"'"'* ]]; then FAILED=1; fi
done < "$LEDGER"'

# THE SPLIT_MOVED LITERAL, which the #200 checks in checks/end-of-run.sh hold
# the split set to; what it is, and the trade it makes, is written there. It is
# here and not beside them because split-requirements.sh reads each token out
# of check-hooks.sh by name, and tells whoever merges across the split to move
# the token in this file.
SPLIT_MOVED='
GH-43.1:3016071546:230 GH-43.2:3981155595:365 GH-43.3:3296458999:202
GH-43.4:1176774999:332 GH-43.5:2245854857:208 GH-43.6:2896846372:505
GH-44.1:2920400005:350 GH-44.2:685382692:425 GH-44.3:4195638298:507
GH-44.4:883040912:413 GH-44.5:2792005444:377 GH-44.6:2286241849:333
GH-44.7:2281562543:294 GH-47.1:3798972667:325 GH-47.2:3262982810:416
GH-50.1:963858542:304 GH-50.2:2971482831:527 GH-50.3:3158273160:290
GH-51.1:716105133:249 GH-51.2:3449319844:309 GH-58.1:2879788571:473
GH-58.2:4131600584:347 GH-61:1785465042:435 GH-62:3682903026:528
GH-63:1082473475:286 GH-68.1:2776987324:213 GH-68.2:3577127727:364
GH-68.3:2786679676:404 GH-69.1:3360809505:349 GH-69.2:1687396498:282
GH-69.3:2307590211:365 GH-70.1:3015720268:269 GH-70.2:553276152:312
GH-70.3:1763262055:280 GH-71:1705493727:261 GH-72:2730174427:276
GH-73:1802092916:338 GH-79.1:1156543033:392 GH-79.2:2448772362:387
GH-79.3:1044006035:492 GH-79.4:4164888728:423 GH-84.1:1415289798:456
GH-84.2:1913130545:311 GH-84.3:3264922817:232 GH-94.1:1818629125:343
GH-94.2:871862042:365 GH-94.3:777013953:257 GH-94.4:2033462644:487
GH-95.1:2814035934:383 GH-95.2:1943897409:371 GH-96.1:2653392487:401
GH-96.2:2058708649:267 GH-96.3:2380602582:309 GH-97.1:1432229579:335
GH-97.2:1001349028:384 GH-98:2426143346:340 GH-99.1:2496881068:414
GH-99.2:3044304870:258 GH-99.3:2321070265:293 GH-100:466656719:350
GH-101:3549404229:283 GH-102:4072209571:222 GH-104.1:673865969:159
GH-104.2:3422979425:190 GH-104.3:275267075:273 GH-104.4:1322410782:241
GH-104.5:3422391122:300 GH-106:3704976515:1535 GH-107.1:992658804:2410
GH-107.2:1470264285:3117 GH-108.1:1735229711:765 GH-108.2:2104747290:1161
GH-108.3:3492012368:611 GH-108.4:272803982:544 GH-108.5:450734685:1460
GH-108.6:4185336533:1248 GH-108.7:132764282:816 GH-108.8:32710089:758
GH-108.9:1889065276:1360 GH-108.10:1327094914:1146 GH-109.1:722393216:550
GH-109.2:2307138995:2509 GH-109.3:2850634579:478 GH-109.4:2245848118:874
GH-109.5:2036187605:1650 GH-117:149840679:3224 GH-117.1:1575625511:1967
GH-118:2799415947:9483 GH-124:95512510:244 GH-127:705289083:213
GH-128:3819682974:2698 GH-130:3976834831:1480 GH-130.1:2601395581:1689
GH-130.2:2650910486:1268 GH-130.3:3706264335:2146 GH-130.4:1739224337:1217
GH-130.5:423110139:3450 GH-130.6:3398838914:2836 GH-131:976030016:1610
GH-133:1655092711:1513 GH-134:2462285111:1737 GH-134.1:175342827:1850
GH-135:2245415987:1695 GH-136:1821333198:624 GH-137.1:2188355493:1363
GH-137.2:3816430604:1859 GH-139:2474037372:4416 GH-141:4095480653:1665
GH-143.4:1841188399:1937 GH-143.5:2325415628:855 GH-148:3337166294:7646
GH-155.1:3143088805:5291 GH-156:3539913285:5066 GH-164:2373618740:1411
GH-167:3774825998:1365 GH-171:1548953849:1055 GH-175:1626931201:971
'

# THE LEGACY SET (#205): every `GH-` entry requirements/ held at cf73c82, when
# #205 made a new entry a declaration in its issue file and its file a thing
# generated from it. These stay hand-written, and none is rewritten, migrated
# or declared; an entry outside them is generated, or the run is red. The list
# never grows -- a branch cut before #205 that adds a hand-written entry,
# when it merges across, declares the entry, moves its tokens out of
# REQUIREMENT_SHAPE and INV_SCOPE into pins beside the declaration, and runs
# the generator, which replaces the hand-written file -- so no loop edits
# this, and the #205 issue file holds it to its count and its checksum. Here
# and not in that file because the #141 section in the unsplit file, sourced
# before any issue file, reads it too; and generate-requirements.sh reads it
# out of this file by name, to know which files are never its own (#223).
REQUIREMENTS_LEGACY='
GH-43.1 GH-43.2 GH-43.3 GH-43.4 GH-43.5 GH-43.6 GH-44.1 GH-44.2 GH-44.3
GH-44.4 GH-44.5 GH-44.6 GH-44.7 GH-47.1 GH-47.2 GH-50.1 GH-50.2 GH-50.3
GH-51.1 GH-51.2 GH-58.1 GH-58.2 GH-61 GH-62 GH-63 GH-68.1 GH-68.2 GH-68.3
GH-69.1 GH-69.2 GH-69.3 GH-70.1 GH-70.2 GH-70.3 GH-71 GH-72 GH-73 GH-79.1
GH-79.2 GH-79.3 GH-79.4 GH-84.1 GH-84.2 GH-84.3 GH-94.1 GH-94.2 GH-94.3
GH-94.4 GH-95.1 GH-95.2 GH-96.1 GH-96.2 GH-96.3 GH-97.1 GH-97.2 GH-98 GH-99.1
GH-99.2 GH-99.3 GH-100 GH-101 GH-102 GH-104.1 GH-104.2 GH-104.3 GH-104.4
GH-104.5 GH-106 GH-107.1 GH-107.2 GH-108.1 GH-108.2 GH-108.3 GH-108.4
GH-108.5 GH-108.6 GH-108.7 GH-108.8 GH-108.9 GH-108.10 GH-109.1 GH-109.2
GH-109.3 GH-109.4 GH-109.5 GH-117 GH-117.1 GH-118 GH-124 GH-127 GH-128 GH-130
GH-130.1 GH-130.2 GH-130.3 GH-130.4 GH-130.5 GH-130.6 GH-131 GH-133 GH-134
GH-134.1 GH-135 GH-136 GH-137.1 GH-137.2 GH-139 GH-141 GH-143.4 GH-143.5
GH-148 GH-155.1 GH-156 GH-164 GH-167 GH-171 GH-175 GH-200.1 GH-200.2 GH-200.3
GH-200.4 GH-200.5 GH-204.1 GH-204.2 GH-204.3 GH-204.4 GH-204.5 GH-204.6
GH-204.7 GH-204.8
'

# THE GH- FAMILY IS CLOSED (AG-2). A `GH-` ID is a clause-and-effect issue
# number: the requirements were carried from there at e59a02d, and a `GH-` ID
# written here would read as a clause-and-effect issue that never had it. This
# is every `GH-` entry requirements/ held at cefc231, the legacy set and the
# generated ones alike. An entry in it may still be edited, and a generated one
# regenerated; a `GH-` ID outside it is refused by generate-requirements.sh
# and by the suite (`generated_bad`), and agent-guards' own requirements are
# `AG-<n>`, <n> an agent-guards issue. The AG-2 issue file holds the list to
# its count and its checksum. generate-requirements.sh reads it out of this
# file by name, as it reads REQUIREMENTS_LEGACY.
REQUIREMENTS_GH_CLOSED='
GH-43.1 GH-43.2 GH-43.3 GH-43.4 GH-43.5 GH-43.6 GH-44.1 GH-44.2 GH-44.3
GH-44.4 GH-44.5 GH-44.6 GH-44.7 GH-47.1 GH-47.2 GH-50.1 GH-50.2 GH-50.3
GH-51.1 GH-51.2 GH-58.1 GH-58.2 GH-61 GH-62 GH-63 GH-68.1 GH-68.2 GH-68.3
GH-69.1 GH-69.2 GH-69.3 GH-70.1 GH-70.2 GH-70.3 GH-71 GH-72 GH-73 GH-79.1
GH-79.2 GH-79.3 GH-79.4 GH-84.1 GH-84.2 GH-84.3 GH-94.1 GH-94.2 GH-94.3
GH-94.4 GH-95.1 GH-95.2 GH-96.1 GH-96.2 GH-96.3 GH-97.1 GH-97.2 GH-98
GH-99.1 GH-99.2 GH-99.3 GH-100 GH-101 GH-102 GH-104.1 GH-104.2 GH-104.3
GH-104.4 GH-104.5 GH-106 GH-107.1 GH-107.2 GH-108.1 GH-108.2 GH-108.3
GH-108.4 GH-108.5 GH-108.6 GH-108.7 GH-108.8 GH-108.9 GH-108.10 GH-109.1
GH-109.2 GH-109.3 GH-109.4 GH-109.5 GH-110.1 GH-110.2 GH-110.3 GH-110.4
GH-110.5 GH-117 GH-117.1 GH-118 GH-124 GH-127 GH-128 GH-130 GH-130.1 GH-130.2
GH-130.3 GH-130.4 GH-130.5 GH-130.6 GH-131 GH-133 GH-134 GH-134.1 GH-135
GH-136 GH-137.1 GH-137.2 GH-139 GH-141 GH-143.4 GH-143.5 GH-144.1 GH-144.2
GH-144.3 GH-144.4 GH-144.5 GH-144.6 GH-144.7 GH-144.8 GH-148 GH-155.1 GH-156
GH-157.1 GH-157.2 GH-157.3 GH-159.1 GH-159.2 GH-159.3 GH-162 GH-164 GH-166
GH-166.1 GH-167 GH-171 GH-174.1 GH-174.2 GH-175 GH-177 GH-177.1 GH-181.1
GH-181.2 GH-182.1 GH-182.2 GH-182.3 GH-185 GH-186 GH-187 GH-192.1 GH-192.2
GH-192.3 GH-193 GH-200.1 GH-200.2 GH-200.3 GH-200.4 GH-200.5 GH-202.1
GH-202.2 GH-202.3 GH-204.1 GH-204.2 GH-204.3 GH-204.4 GH-204.5 GH-204.6
GH-204.7 GH-204.8 GH-205.1 GH-205.2 GH-205.3 GH-215 GH-219.1 GH-219.2
GH-223.1 GH-223.2 GH-223.3 GH-223.4 GH-223.5 GH-223.6 GH-223.7 GH-223.8
GH-224.1 GH-224.2 GH-256.1 GH-256.2 GH-266 GH-272 GH-273 GH-279.1 GH-279.2
GH-279.3 GH-293 GH-295
'

# THE DEFINITIONS A PARTIAL RUN NEEDS TOO (AG-309). The end-of-run file reads
# each of these, and every one was defined in the unsplit file, so a run that
# did not choose that file read them as empty: the requirements reader failed,
# and half of `pins_bad` passed having asked nothing. They are here, where
# both kinds of run have them before any check file is sourced. The unsplit
# file reads them too.
#
# INV_SCOPE, the in-scope set of the legacy entries with each entry's answer
# (#141); the #141 section of the unsplit file says what the literal is for.
INV_SCOPE='
GH-43.1:seed GH-43.2:transformation GH-43.3:seed GH-43.4:seed
GH-43.6:transformation GH-44.1:none GH-44.2:none GH-44.3:none GH-44.4:none
GH-44.5:none GH-44.6:none GH-47.1:transformation GH-47.2:transformation
GH-50.1:transformation GH-50.2:none GH-50.3:transformation GH-51.1:seed
GH-51.2:seed GH-58.1:none GH-68.1:seed GH-68.2:none GH-68.3:none GH-69.1:seed
GH-69.2:seed GH-69.3:none GH-72:seed GH-79.1:transformation GH-79.2:none
GH-79.3:none GH-79.4:none GH-84.1:none GH-94.1:seed GH-94.2:none GH-94.4:none
GH-95.1:none GH-95.2:none GH-96.1:none GH-97.1:seed GH-128:transformation
GH-117:transformation GH-118:transformation GH-133:none GH-134:transformation GH-137.1:seed
GH-137.2:seed GH-139:transformation GH-109.5:none GH-130.1:none GH-130.2:none
GH-130.3:none GH-130.4:none GH-130.5:seed GH-130.6:none GH-175:seed
GH-156:transformation
'

# HOW A FIELD'S VALUE SPLITS, answered once. requirements.md's grammar says a
# field is `- key: value` and that a value's first word may be a keyword with a
# payload after a colon -- `refuse-only: <reason>`, `gap → #<n>`,
# `none: <reason>` -- and two awk programs of this suite have to read it: the
# #141 section's, in the unsplit file, and the #104 coverage machinery's, in
# the end-of-run file. It was
# written twice the first time, which is the defect class lib/command-scan.sh's
# header opens by naming, so it is one variable prepended to both programs
# instead. Found by review of this branch.
#
# Prepended rather than sourced because awk has no include: `awk
# "$REQ_FIELD_AWK$OTHER" file` is one program built from two strings, and the
# functions have to come first for neither program to redefine them.
REQ_FIELD_AWK=$(cat <<'AWK'
  function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
  function keyword(v) { sub(/[: ].*$/, "", v); return v }
  function after_colon(v) { if (index(v, ":") == 0) return ""; return trim(substr(v, index(v, ":") + 1)) }
AWK
)
# One row per entry that is either in scope or carries the field: `<ID>|in|out`,
# the `variants` keyword, and whatever follows it. An entry out of scope is
# emitted only when it carries the field, which is how a field written on an
# entry that has no business with it is caught rather than ignored.
INV_VARIANTS_AWK=$(cat <<'AWK'
  function flush(   inscope) {
    if (id == "") return
    # `id ~ /^GH-/` says what the rule says. requirements.md forbids a `kind` on
    # an entry that is not a `GH-` one, so no US- or FR- entry reaches the rest
    # of this line today (measured: 0). That is a second file's rule holding this
    # one's condition together, which is the coupling #84 is about, so the
    # condition carries its own copy.
    inscope = id ~ /^GH-/ \
              && (kind == "defect-permitting" || kind == "defect-refusing") \
              && status == "active" && keyword(direction) != "static" && seam != "none"
    if (inscope || variants != "")
      printf "%s|%s|%s|%s\n", id, (inscope ? "in" : "out"), keyword(variants), after_colon(variants)
    id = ""
  }
  # A file of the split set ends its entry where it ends (#200), whatever the
  # next file opens with.
  FNR == 1 { flush() }
  /^### / { flush(); id = $2; kind = ""; status = ""; direction = ""; seam = ""; variants = ""; lastkey = ""; next }
  /^## /  { flush(); next }
  id != "" && /^- [a-z-]+:/ {
    key = $0; sub(/^- /, "", key); sub(/:.*$/, "", key)
    val = $0; sub(/^- [a-z-]+:[ \t]*/, "", val)
    if (key == "kind") kind = val
    else if (key == "status") status = val
    else if (key == "direction") direction = val
    else if (key == "seam") seam = val
    else if (key == "variants") variants = val
    lastkey = key
    next
  }
  id != "" && lastkey == "variants" && /^  [^ ]/ { variants = variants " " trim($0); next }
  END { flush() }
AWK
)

# The status of the entry headed `h`, or `<no entry>`, read over requirements.md
# and the split set. An entry ends at the next heading, or where its file ends
# (#200): without the first line, an entry with no status would be given the
# status of whatever the next file opens with, if that is not a heading. Both
# halves of that are FR-45 findings of their own, so the line changes what the
# unsplit file's registry audit says only where the suite is red already -- and
# there it is the difference between the audit naming the row's real fault and
# naming another.
# A named program so that the #200 section can drive that line with a fixture.
MUT_STATUS_AWK='
  FNR == 1 && f { exit }
  $0 == h { f = 1; found = 1; next }
  f && /^(### |## )/ { exit }
  f && /^- status:/ { sub(/^- status:[ \t]*/, ""); print; exit }
  END { if (!found) print "<no entry>" }'

# THE CHECKS, sourced into this shell: $SUITE_CHOSEN in the order of the list
# that was derived, the unsplit file first, and the end-of-run file last, which
# reads the record every check before it wrote. This is the one call of `source_checks`, and the #204 checks hold it to
# that.
source_checks "$SUITE_DIR/checks" $SUITE_CHOSEN "$SUITE_LAST"
# AND WHAT IT SOURCED IS WHAT IT WAS GIVEN: every file started and ran to its
# last line, in order, in this shell. A row only when it did not, because a row
# printed here would come after the matrix --matrix has already printed. Asked
# again by SOURCED_VERDICT_CODE, after every helper has run.
req GH-204.7
[[ $(< "$SOURCED") == "$SOURCED_WANT" ]] \
  || fail static 'the files the driver sources did not each run from start to end, in order, in this shell; the sourcing record says:\n%s' \
       "$(sed 's/^/         /' "$SOURCED")"
REQ=

# The foot's questions, asked again after every helper has run, and then the
# ledger, for a FAIL the first verdict did not keep. Between
# them and the exit stand only `echo`, `[[ ]]`, `exit` and one assignment, which
# are builtins, a keyword and no command -- unless a function shadows a builtin
# of that name, the limit GH-204.1 names (round 6 of the review). See
# FOOT_VERDICT_CODE.
eval "$SOURCED_VERDICT_CODE"
eval "$FOOT_VERDICT_CODE"
eval "$LEDGER_VERDICT_CODE"
echo
if [[ -n $SUITE_PARTIAL_AT_HEAD ]]; then
  if [[ $FAILED -eq 0 ]]; then echo "PARTIAL RUN PASSED: $SUITE_PARTIAL_AT_HEAD"; else echo "PARTIAL RUN FAILED: $SUITE_PARTIAL_AT_HEAD"; fi
elif [[ $FAILED -eq 0 ]]; then echo "ALL CHECKS PASSED"; else echo "SOME CHECKS FAILED"; fi
SUITE_SAID=1
exit $FAILED
