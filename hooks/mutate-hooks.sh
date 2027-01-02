#!/bin/bash
# Re-runs the mutation claims check-hooks.sh makes about itself. Issue #107.
#
# That suite's header says a rule was "mutation-checked" in about two dozen
# places -- "each was mutation-checked: weakening the dev-NN test, dropping the
# missing-base refusal ... each turn a named group of them red", "three
# historical defects were re-introduced in lib/command-scan.sh, one at a time".
# Every one of those runs happened by hand, against a harness that no longer
# exists, at a commit that has moved. None of them could be re-run, and CLAUDE.md
# says of this repository that several suites "have been green for the wrong
# reasons". A mutation claim nobody can re-run is a claim to re-measure, not
# evidence. This file is where the re-running happens.
#
# Run:  bash .claude/hooks/mutate-hooks.sh            every registered mutation
#       bash .claude/hooks/mutate-hooks.sh --list     the registry, each row's edit applied
#                                                     sandboxed and never in place, and no
#                                                     suite run
#       bash .claude/hooks/mutate-hooks.sh -v <id>... one or more by id, verbosely
#       bash .claude/hooks/mutate-hooks.sh --whole-suite [<id>...]
#                                                     each row against the whole suite,
#                                                     to compare with the default
#       bash .claude/hooks/mutate-hooks.sh --tags     "<ID> <check file>" for each tag
#                                                     the files of a row are read from
#       bash .claude/hooks/mutate-hooks.sh --costs    --list for a program to read: what a
#                                                     run of each row's files takes
#
# `--costs` IS WHAT THE MUTATION WORKFLOW DEALS ITS JOBS BY (AG-312). It is the
# reading `--list` makes, each row's edit applied the same way, printed as
# fields split by tabs and nothing else:
#
#   row      <id>    <seconds of one run of its files>    <files>
#   untimed  <file>  <seconds it was counted at>
#
# A row that runs nothing has 0 and `-`, and is printed all the same, since a
# row left out is a row the gate never runs. It does not exit non-zero for a
# time that is missing, or for one that belongs to no file: `--list` and the
# suite refuse the second, and the run that deals the rows is not stopped by it.
# It has no meaning beside `--whole-suite`, where a row takes a whole suite and
# the jobs dealt by these figures would be far too long, so that is refused.
#
# SLOW ENOUGH THAT NOTHING RUNS IT FOR YOU, which is why it is a separate script
# and why check-hooks.sh never runs the registry (#107). One check-hooks.sh run
# per mutation that applies, of that row's own check files, and one healthy run
# of each distinct set of files (AG-311, below); with --whole-suite, one run of
# the whole suite per mutation that applies, plus the baseline. How many runs
# that is, and what they cost in wall-clock at the row count of the day, are
# both on `--list`'s summary and are written nowhere else (#148). The run count
# is not simply one per row: a row pass one refuses never reaches a run, and
# neither does one whose edit fails or leaves its file as it was.
#
# IT IS COUNTED BY APPLYING EVERY ROW'S EDIT, and so it is the count a pass runs
# (#193). `--list` copies .claude/hooks/ once, the way pass two copies it
# before each row, and runs each row's `sed` over that copy's file through
# `row_apply`, the function pass two edits the copy with, and counts a row only
# when that edit succeeds and changes its file. So the three things that cost a
# row its run in pass two -- a target that is not writable in the copy, a `sed`
# expression that fails, and an edit that applies to nothing -- are seen
# before any run, and asked of the file pass two asks them of. A row declared
# `caught` whose anchor a rename has moved is marked on its own line by
# `--list`, which runs no suite, where it used to surface only as
# `did-not-apply` after a whole pass. Until #193 the count was a prediction off
# the DECLARED outcome and could be one too many for exactly that row, and all
# three places that said so hedged it; Bertan's review of PR #183 found the
# unhedged version.
#
# OF THE COPY AND NOT OF THE FILE BESIDE THIS HARNESS, because the two can
# answer differently. #193's first version asked of the file here and named an
# assumption -- that the answers agree whenever the running user owns that
# file -- and review of PR #350 named a case where they do not: on a read-only
# mount the file here is not writable and its copy under the temporary
# directory is. Asking where pass two asks leaves no assumption to name.
#
# `--list` WRITES NOTHING UNDER .claude/hooks/. Its copy is in the temporary
# directory the guards below vet, each edit goes through `sed --sandbox` to a
# scratch file there, never back into its file, and `--list` sums .claude/hooks/ before and
# after, as a whole run does, and exits non-zero if a byte moved. The sandbox
# is #272's fix as well: a `w`, `r` or `e` in a row's edit wrote, read or ran
# something in pass two before any guard was asked, and now it is refused and
# reported as that row's fault.
#
# NO MAGNITUDE IS WRITTEN IN THIS HEADER, and the first version of #148's own
# fix is why. It kept one, in capitals a few lines above here, classified it as
# the safe kind of number because a check pinned the string, and pointed
# CLAUDE.md, docs/todo.md and GH-107.2's note at it. The figure was right at
# twenty-three runs and had never been re-derived as the registry grew past
# fifty, so it was wrong by about a factor of two AND was by then the only copy
# left. The pin could not have caught that: it asserted a string was present,
# never that the number still followed from anything. A literal in a check earns
# its maintenance only when the check goes red as the thing it counts moves, and
# that one could not move at all. Bertan's review of PR #183, in the branch
# whose whole subject is that distinction. The old wording is deliberately not
# quoted anywhere in this file -- check-hooks.sh now pins its ABSENCE, and a
# quotation would keep that pin green for the quotation's sake.
#
# WHAT REPLACED IT IS A RATE, not a magnitude: how long ONE run of the suite
# takes, carried by MEASURED_SECONDS_PER_RUN below with the date it was taken
# and the size of the suite it was taken at. `--list` multiplies it by the run
# count it derives for --whole-suite; nothing here restates the product.
#
# AND IT WENT STALE A THIRD AND FOURTH TIME WHILE THIS BRANCH WAS OPEN, which is
# the strongest evidence this issue has. #172's sixth review found the count in
# that paragraph naming a figure two merges behind, IN THE SENTENCE RECORDING
# THAT IT HAD GONE STALE TWICE, and rewrote it as a crossing point rather than a
# count -- and the rewrite still carried a count, which this merge made wrong
# again. Four times in one paragraph whose subject is that counts in prose go
# wrong, each time caught by a person reading it and never by a check. That
# paragraph is the one replaced here.
#
# #169 REACHED HALF OF THIS INDEPENDENTLY, which is worth recording because it
# is the same defect found from the other side. Its second review caught this
# heading and the paragraph under it giving two different totals for one
# registry, with check-hooks.sh pinning one of them, and made the heading a RATE
# on the reasoning #148 rests on: a total goes stale every time a row is
# registered and a rate does not. Merging that branch here replaces the
# rate-in-prose with a rate in a constant that `--list` multiplies, which is the
# rest of the same thought. Neither of the two figures is quoted here, and that
# is not squeamishness: check-hooks.sh pins the ABSENCE of the older one in this
# header, and a quotation would hold that pin green for the quotation's sake.
# requirements.md's citation list carries both, where nothing pins them.
#
# THE RATE IS THE HALF #148 DID NOT FIX, and the header says so rather than
# letting the next reader assume otherwise. The run COUNT is derived and needs
# no maintenance. The rate is a measurement of this machine and of how big the
# suite has grown, nothing here can derive it, and it goes stale on its own --
# 124 s, taken 2026-09-17, was out by more than a factor of two three days
# later. What can be said about it falsifiably is whether the suite has outgrown
# the measurement, and check-hooks.sh asks exactly that and goes red.
#
# The 2026-09-17 readings are kept as the record they are: 47 min 34 s and
# 45 min 24 s over twenty-three runs, on this machine, on registries one row
# apart.
#
# check-hooks.sh does ask `--list` for the three figures its #148 checks compare
# against derivations of their own. That runs no suite and writes nothing under
# .claude/hooks/; what it costs is one copy of the tree, the row edits above,
# and no run.
# Nothing here is a PreToolUse hook and settings.json does not register it.
# Naming rows costs one run each, and one healthy run for each distinct set of
# files among them, so re-asking a single rule is two runs.
#
# FOUND TWICE, INDEPENDENTLY, IN THE SAME WEEK, which is worth a line because it
# says something about the defect rather than about either reviewer. Review of
# PR #169 found the heading contradicting its own paragraph; review of PR #172
# found the same heading stale while that pull request was editing the row count
# in this very sentence and leaving the total beside it untouched. Two branches
# rewrote it as a rate within hours of each other and the merge of the two is
# this paragraph. A total in a heading is reached by every change that adds a
# row, and neither reviewer had to look for it.
#
# EXIT STATUS: non-zero when any row reports something other than the outcome it
# declares. For every real mutation that means a survivor, an edit that did not
# apply, a run that did not complete, or one of the two errors AG-311 adds,
# which no row can declare; for the two self-tests it means the opposite, since a run in which they
# were caught would say this harness reports `caught` for something it cannot
# have established.
#
# ONLY A SELF-TEST MAY DECLARE ANYTHING BUT `caught`, and the id is what says a
# row is one. Without that tie the fifth field was also the way to silence a real
# survivor: declare `survived` and the row reported ok, the counts in
# check-hooks.sh's #107 section still held, and this harness exited 0 with a
# registered mutation alive. The header used to argue that no spelling could
# leave the exit status at 0 for a self-test and non-zero for a real row; there
# is one, this is it, and it was Bertan's review of PR #142 that found the gap.
# Both self-tests are additionally required to be present, one of each outcome.
#
# THE RUN LOG BELOW IS FROZEN, AT #215, and nothing is appended to it. It is the
# dated account of which rows were run, when, against what and with what
# outcome, from the line that opens `MEASURED, 2026-09-17, at the commit that
# answered that review` to the line that ends `the registry is re-runnable
# instead.`, and it is kept verbatim because for several runs it is the only
# record there is. Its present tense is #215's: a row it says has not been run
# since, or a whole-registry run it says nothing has made, is a claim about the
# tree at #215 and about no later one. A RUN AFTER #215 IS RECORDED IN THE
# DEV-LOG OF THE SESSION THAT RAN IT, under docs/dev-log/, whose README states
# the conventions -- never here. Every loop that registered a row appended a
# paragraph to this log, and that shared append, not the registry, is where
# concurrent pull requests conflicted in this file. checks/GH-215.sh holds the
# log to its bytes, this paragraph to its words, the rest of this file to the
# ISO dates it carries, and the rest of this header to how often it says three
# words the log's records are written in; it names the three, says which
# paragraphs it covers and which it leaves out, and which records it cannot
# see.
#
# MEASURED, 2026-09-17, at the commit that answered that review: all twenty-three
# rows as the registry then stood reported what they declare, and .claude/hooks/
# came back byte-identical.
#
# THAT MEASUREMENT IS NOT CURRENT, and saying so is the point of this paragraph.
# Four selections have been run since, each naming its own rows and none part of
# a whole-registry run. #108 added six rows and ran them as a named selection:
# baseline plus six, all caught, .claude/hooks/ byte-identical after. #128 added
# three and ran them the same way, baseline plus three, all caught with GH-128
# red. #133 added `retarget-refusal-drops-the-retarget-spelling` and
# `retarget-refusal-drops-the-create-comparison` and ran the pair the same way,
# both caught, byte-identical after; it also edited no-pr-decisions.sh,
# check-hooks.sh and this file, so three of the files that run changed after the
# figure above was taken. #117 added five, and on the merge of dev-05 into it
# (2026-09-18) the sixteen rows added since that measurement -- #117's, #108's,
# #128's and #133's -- were run as one selection: baseline plus sixteen, all
# caught, byte-identical after. #141 added two, `variants-field-deleted` and
# `variants-seed-disowned`, and on the second merge of dev-05 into it
# (2026-09-18) ran that pair as a selection against the merged tree: baseline
# plus two, both caught with GH-141 red, byte-identical after. #139 added three,
# `quoted-base-flag-permitted`, `quoted-base-value-refused` and
# `quoted-shorthand-value-refused`, and ran them as a selection (2026-09-19):
# baseline plus three, all caught with GH-139 red, byte-identical after; it also
# edited no-pr-decisions.sh and check-hooks.sh. Bertan's review of PR #173 added
# `ansi-hex-escape-not-decoded` and `open-quote-holds-no-newline`, and the five
# #139 rows were run again as one selection against the answering commit. Its
# second review added `nul-decoded-as-a-character` and
# `nul-cut-span-keeps-its-newline`, and all seven #139 rows were run as one
# selection against the commit answering it. Its third review added
# `c-escape-takes-the-next-character` and moved the edit of
# `nul-cut-span-keeps-its-newline` onto the line that now refuses. The eight
# #139 rows were run as one selection against the answering commit, and
# `open-quote-holds-no-newline` reported did-not-apply: the second review had
# written its edit against `if (st && !cut)`, which the third removed. Its edit
# was re-anchored and it was run alone, caught; the other seven were caught in
# the selection, and .claude/hooks/ was byte-identical after both runs. The
# fourth review added `empty-span-read-as-value` and
# `cut-span-at-line-end-always-refused`, re-anchored
# `quoted-shorthand-value-refused` and `nul-cut-span-keeps-its-newline` on the
# lines it rewrote, and all ten #139 rows were run as one selection against
# the answering commit. The fifth added `quoted-equals-read-as-value` and
# re-anchored `quoted-base-value-refused`, and all eleven #139 rows were run as
# one selection against the commit answering it. The rows named in none of the
# selections above have not been run since the files they run against changed.
# #155 added two. `pr-hook-reads-gh-off-the-environment` was run as a selection
# on 2026-09-17: baseline plus one, caught, byte-identical after, and red in
# GH-108.6 and in nothing else ON A HOST THAT HAS `gh`. That last clause is the
# one PR #161's review asked for and it is not decoration. The edit inserts
# `command -v gh || exit 0` ABOVE the first rule in the file, so on a `gh`-less
# host -- the machine #155 was filed about -- it short-circuits `pr review`,
# `pr close`, the release allowlist, the base rules and the api rules as well,
# and the run goes red across dozens of requirements. The outcome is `caught`
# either way, since that is read off the IDs the row names and is not exclusive,
# so nothing in this harness turns red to say so. The exclusivity is recorded as
# this host's rather than repaired by moving the anchor: a hook that reads `gh`'s
# presence out of the environment reads it before it decides anything, so a row
# anchored below the rules it disables would be a different and weaker mutation
# wearing the same name. `report-reads-gh-before-git` was run the same way on
# 2026-09-18, at the commit answering that review: baseline plus one, caught,
# red in GH-155.1 and in nothing else, byte-identical after. That one is host-
# independent -- its `gh --version` is silent where there is no `gh` to run and
# harmless where there is. Neither has been run since dev-05 was merged in.
# #109 added four -- a pass slowed past the 1 s bound on a long command, two
# refusal messages losing the sentence their rows read, and a second hook
# refusing a permitted read -- and ran them as a named selection on 2026-09-18,
# before dev-05 carried #117: baseline green over 183 requirements, all four
# caught, .claude/hooks/ byte-identical after. Its settings.json mutations
# cannot be rows here, the file being outside the copy; they were run by hand
# and are recorded in #109's section of check-hooks.sh. The first review of
# PR #169 re-ran the four against its answering commit (2026-09-20), all four
# caught and byte-identical after, and re-ran one of the by-hand six, the `ran`
# record switched off, which was caught in eleven places. Its second review
# found two message rules the suite stated and did not check, and #109 added
# four rows for them -- `base-refusal-drops-the-rule-sentence`,
# `base-refusal-drops-the-remedy-spelling`,
# `push-refusal-stops-opening-with-the-rule` and
# `a-new-refusal-arm-nothing-reads` -- run as one selection against the commit
# answering it (2026-09-20): baseline green over 187 requirements, all four
# caught, .claude/hooks/ byte-identical after. The first two survived the suite
# before that commit, which is how the review found them and why they are rows
# rather than a paragraph. That selection was run before dev-05 was merged in a
# second time, at 2a52322, so it was re-run against the merged tree: baseline
# green over 188 requirements, all four caught again, .claude/hooks/
# byte-identical after. Its third review pointed out that
# `push-refusal-stops-opening-with-the-rule` deletes the constant and so
# proves a deletion, where the rows it backs claim an ORDER, so
# `push-refusal-moves-the-rule-to-the-end` was added -- it keeps the constant
# and puts it last, which a containment check cannot tell from the right order
# -- and run alone against the commit answering that review (2026-09-20):
# baseline green over 188 requirements, caught, byte-identical after. Its
# fourth review found `arms` counting lines rather than occurrences, so a
# second arm sharing a line with an existing one moved nothing;
# `a-new-refusal-arm-sharing-a-line` is that mutant, run alone the same way
# against the commit answering it: baseline green over 188 requirements,
# caught, byte-identical after. Its fifth review found three refusal sentences
# the suite read only by their prefix -- one of the two `no base is named`
# arms, and both load guards -- and the three rows for them,
# `one-of-two-no-base-arms-loses-its-sentence`,
# `push-load-guard-drops-what-it-cannot-tell` and
# `decision-load-guard-drops-what-it-cannot-tell`, were run as one selection
# against the commit answering it: baseline green over 188 requirements, all
# three caught, byte-identical after. The first of them is anchored on a range
# rather than on its own text, because the sentence it deletes is written
# twice in that file and deleting both is a different mutation. #155's two
# rows have still not been run since that merge, and neither has anything
# else here -- except the rows this branch names below, which were run
# against each tree that carried them.
# #134 added `control-words-not-admitted-by-anchor` and
# `close-paren-not-a-separator` and ran the pair three times: before the merge of
# dev-05 into it, again on that merge (2026-09-18), and again on the merge of
# 2026-09-20 -- baseline plus two each time, both caught with GH-134 red,
# byte-identical after. Both break a list that both halves read since #134, so
# each breaks cs_split and the anchor together, and so does
# `control-words-not-stripped` now; no row breaks one reader alone, which is what
# the single spelling was for. The review of PR #172 added `dash-in-separators`
# and `bracket-opens-a-collating-element`, for the half of the separator list
# that emptiness does not reach -- whether what is in it is literal inside a
# bracket expression -- and ran that pair on 2026-09-20 before the merge and
# again after it. The two fail differently and that is why they are two rows,
# measured on the same machine on the same day: the dash compiles, so the class
# silently becomes a range and the damage runs both ways, 602 checks red with
# 305 of them a BLOCK become an ALLOW and 248 the reverse; the bracket opened a
# collating element and was then the permitting one, 289 red with 274 of them
# permitting.
#
# THE BRACKET FIGURE IS HISTORY AND THE DASH FIGURE IS NOT, which the first
# version of this caveat did not distinguish -- it disclaimed the dev-05 merge
# and said nothing about the guard the same review added. GH-134.1 withdraws
# cs_split for a list that does not compile, so re-measured against the head
# that has it, the bracket is 1564 checks red with NONE permitting and 1444
# refusing. The dash is unchanged, because a range compiles and the guard is
# right not to see it. Read 289/274 as the measurement that justified the guard,
# not as what a malformed separator list costs today.
# That review's second round added three more, and they are the answer to a
# question it asked of the first round's work: a check that cannot fail.
# `backslash-in-separators` exists because the backslash pin was spelled with
# two backslashes and could not fire against any one-backslash list, so the row
# is what says the corrected spelling can. `anchor-validity-not-checked` and
# `control-word-validity-not-checked` break the two halves of the load-time
# validity guard GH-134.1 adds, one each, since a guard with no row is the same
# untested claim one level down. All three were run as one selection on
# 2026-09-20 against the merged tree: baseline plus three, all caught,
# byte-identical after. `caught` is this harness's word for every requirement
# the row names having a failing check, so the outcome is what says GH-134 went
# red for the first and GH-134.1 for the other two; it was not read off a
# separate column, and a row naming a requirement its edit cannot reach is the
# one the registry keeps on purpose to show what that would look like.
# The third round added `backslash-in-control-words`, which is the same question
# asked of the other list: CS_CONTROL_WORDS is read raw by grep and
# escape-processed by `awk -v`, exactly as CS_SEPARATORS is, and had word pins
# only. Its edit puts a `\t` inside a word rather than breaking the list,
# deliberately -- the two load-time guards both pass it, since the anchor still
# compiles and the words still do not match the empty string, so the row is
# caught by the character pin and by nothing else. That is what makes it
# evidence that the pin and the guard are not the same check. Run with the three
# rows above it on 2026-09-20 against the same head: baseline plus four, all
# caught, byte-identical after.
# The fourth round added three, and all three are about what the withdrawal
# SAYS rather than whether it happens: `awk-status-read-as-two` collapses the
# case back onto `||`, so a control-word list that will not compile is reported
# as one that hangs the strip; `refusal-claims-every-consumer` restores the
# claim that every consumer refuses, which is false for the two document hooks
# that never call cs_split; `refusal-names-two-lists` puts back the enumeration
# that named two of the five lists CS_WRAPPER_RE is built from. A message that
# names the wrong cause is worse than the one it replaced, which is why these
# are rules with rows and not prose. Run as one selection on 2026-09-20:
# baseline plus three, all caught, byte-identical after.
# The fifth round added `emptiness-not-named`, which is the same claim asked of
# the other four triggers: the message named what the two validity guards found
# and said nothing for the four empty lists, so three withdrawals of five went
# out silent while the paragraph above them claimed otherwise. Its edit makes
# the separator test always true, so that list empties without being named. Run
# on 2026-09-20: baseline plus one, caught, byte-identical after.
# All twelve rows over this library's two lists and its load guard -- six on
# GH-134 and six on GH-134.1 -- were run as one selection against the merge of
# dev-05 at 7bea85f (2026-09-20), the merge that carried #109's checks over all
# seven hooks: baseline green over 191 requirements, all twelve caught,
# .claude/hooks/ byte-identical after. That is the first run here that has
# exercised a whole family together rather than the rows one round added.
# The sixth round added two, and both break a DERIVATION rather than a rule:
# `guard-trigger-loses-its-name` deletes the line naming a list the guard still
# tests, which is the fifth-trigger slip that round measured by construction;
# `doc-hook-function-not-named` drops one of the two functions the message says
# the document hooks need. Neither is reachable by driving a fixture -- the
# point of both checks is that they read the guard's own condition and the
# hooks' own load guards rather than a list written beside them. Run as a
# selection on 2026-09-20: baseline plus two, both caught, byte-identical after.
# #148 registered no row -- what it changed is `--list`, which no run reads --
# and ran `selftest-anchor-that-matches-nothing` alone on 2026-09-20 to say the
# harness still starts: the baseline green, the row did-not-apply as it
# declares, .claude/hooks/ byte-identical after. That is evidence that this file
# still runs and about nothing else. The first version of this sentence gave the
# baseline's requirement count, which nothing reads and which read as the active
# count and is not one; review of the branch that wrote it took it out, in the
# commit whose whole subject is that.
# No run has therefore exercised the whole registry together, and saying which
# rows a measurement covered is the
# whole point of recording one. A reader who wants "the whole registry, at this commit" has to
# run it -- which is the answer #107 built rather than a gap, and is why the
# sentence this replaced, claiming the only later edit was to this comment, was
# worth catching. Bertan's two reviews of PR #147, and two merges of dev-05 into
# it.
#
# THREE ROWS FOR ONE FIX, #128's, which is a departure from a row per rule and is
# here because the rules overlap. `heredoc-opener-parity` loosens the parity test
# to the rule cs_join uses, which is the defect review of PR #151 found in the
# first version of that fix; `heredoc-boundary-run-kept` stops the drop taking
# the trailing run off the line a body starts after. Each is caught, and NEITHER
# reproduces the defect the issue was filed for: on an odd run the two mechanisms
# cover the same case, so breaking one leaves the other holding it. That case
# needs both broken, which is `heredoc-opener-continuation`, the one row here
# whose edit is two commands -- and it puts the pass back to what dev-05 did,
# measured: 151 checks red, and the bash differential from 0 hidden pushes to
# 198, which is dev-05's figure exactly. No
# per-mutation counts are recorded here on purpose -- a count in a comment is the
# thing #107 was filed about, and the registry is re-runnable instead.
#
# WHAT A MUTATION IS. One row of the registry below, five fields separated by
# `%`:
#
#   <id> % <file, relative to the hooks directory> % <sed expression>
#        % <the requirement IDs whose checks must go red> % <expected outcome>
#
# The fourth field is what makes this a check rather than a measurement: a
# mutation is CAUGHT only when EVERY requirement ID named there has at least one
# failing check in that run's matrix. A run that goes red somewhere else entirely
# is not this mutation being caught -- it is the suite noticing something, which
# is not what the row claims. The fifth field says what this harness must then
# report.
#
# A MUTATION THAT DOES NOT APPLY IS A FAILURE, reported as loudly as a survivor
# and never as a pass. If the `sed` leaves the file byte-identical, the run that
# follows would be a green run of an unmutated copy, which reads exactly like
# evidence and is none. This is #84's lesson one level out -- there, a question
# asked of two hooks of four; here, an edit whose anchor a rename has moved.
# It is not hypothetical: two of the mutations recorded in check-hooks.sh's #106
# section did not apply on their first attempt, and each run was green for that
# reason rather than the one it claimed.
#
# THE REPOSITORY'S HOOKS ARE NEVER EDITED. Every mutation is applied to a fresh
# copy under a temporary directory, made again from scratch for each row rather
# than reverted -- `git checkout --` in a throwaway harness eats whatever else is
# uncommitted, and a hand-written revert is one more thing that can silently not
# apply. This script refuses to start if that working copy resolves to
# .claude/hooks/ itself, and it checksums .claude/hooks/ before and after the
# whole run and fails if a byte moved.
#
# THE BASELINE RUN, and why it comes first. An unmutated copy has to be green:
# under --whole-suite the whole suite on it, once, before any row, and by
# default the check files of a row on it, before the first row that runs them.
# If it is not -- a file left out of the copy, an override pointed at the wrong
# place, a repository whose suite is already red -- then every mutation after it
# turns something red for that reason, and this harness would report a registry
# full of caught mutations while establishing nothing whatever. That is its own
# permitting direction, and the baseline is the check on it. The registry is
# validated before the baseline is run, so a mistyped id or a malformed row costs
# nothing rather than a run of the suite.
#
# WHAT A GREEN RUN HERE IS NOT EVIDENCE OF. The registry is a list someone wrote,
# so this is evidence about the mutations it names and about nothing else -- the
# same sentence check-hooks.sh's header makes about its checks, and it is no
# weaker here. `caught` says some check tagged with that requirement went red; it
# does not say the RIGHT check went red, and nothing here can say that.
#
# TWO ROWS FOR ONE CLAIM, #144's, and it is #128's overlap one rule out. Until
# #144 the dev-NN pattern was the whole of the base rule, so
# `base-pattern-admits-main` -- admitting main to that pattern -- permitted a
# pull request into main and turned every check of that refusal red. #144 put a
# second question behind it, and MEASURED against the merged tree that row
# SURVIVED: with the pattern admitting main, `gh pr create --base main` is still
# refused here, because main is not the branch origin holds highest. Driven by
# hand in both states to be sure it was the mechanism and not the fixture: exit
# 2 in this repository, exit 0 in a fixture with no dev ref, where the pattern
# is the whole rule again.
#
# So the row no longer establishes what its requirement list claimed. It is
# narrowed to what it does establish -- the refusals that change their WORDING
# here, and GH-144.2, whose no-dev-ref rows are exactly where the pattern is
# still load-bearing -- and `base-admits-main-outright` carries the full list by
# breaking the thing that now decides, main accepted before either question is
# asked. Neither row alone reproduces "a pull request into main is permitted"
# in a repository with a dev ref, which is the state this one is in.
#
# WORTH SAYING PLAINLY, because it is a consequence of #144 nobody wrote down:
# the dev-NN shape test is no longer load-bearing for main wherever a dev ref
# can be read. That is defence in depth and the verdict is unchanged, but it
# means the evidence those five requirements rested on had quietly moved, and
# only a mutation run says so. Found by re-running #144's rows against the
# merged tree rather than carrying their pre-merge verdicts forward.
#
# Written here and not beside #128's paragraph, which is inside the run log #215
# froze: the account of when these rows were run is in the dev-logs of PR #158's
# sessions, and this paragraph keeps only the rule.
#
# TWO ROWS FOR ONE RULE, #181's, because `writer_callers` reads a body in two
# places and a row reaches only one of them. `a-writer-wrapped-and-called-twice`
# is #181's triage reproduction, a wrapper whose call is a body line;
# `a-writer-wrapped-on-one-line` keeps its call on the definition line, which is
# read by the one widening `writer_callers` makes over `fn_writes`'s rules. A
# derivation that lost that widening would catch the first and let the second
# through, so the first being caught is no evidence about the second.
#
# FOUR ROWS FOR GH-181.2, because `odd_defs` asks one question of four parts of
# bash's definition grammar, and a row reaches one part.
# `a-writer-wrapped-under-a-name-with-a-hyphen` is the name, the review that
# found it the first. `a-writer-wrapped-after-a-separator` is the position,
# `a-writer-wrapped-by-an-indented-keyword` the form, and
# `a-writer-wrapped-with-a-blank-in-its-parentheses` the spacing -- three of
# the four spellings rev-agent-181's review measured green under the guard that
# asked only for the name. Each wrapper is called twice and read by no
# derivation, so no function table row moves and each names GH-181.2 alone.
#
# THREE ROWS FOR ONE UNION, #156's. append-only-docs.sh judges the command as it
# came, joined by cs_join, and joined as bash joins, and refuses if any is
# refused, so each reading is a rule whose loss the others do not cover.
# `append-only-reads-only-the-joined-text` deletes the raw pass, which puts the
# hook back to #156's first version: a verb glued onto the word before it by an
# even run of backslashes or a comment's backslash is permitted, the defect
# review of PR #329 found.
# `append-only-reads-only-the-raw-text` deletes the joined pass, which puts it
# back to dev-05: a continuation between the verb and the path is permitted,
# the defect #156 was filed for. `append-only-reads-no-bash-join` deletes the
# third, which puts it back to 22e849c: a line bash does not continue, then a
# destroying command with a continuation between its verb and its path, is
# permitted -- the composite review of PR #329 found in round 3. Each names
# GH-156 alone, since its issue file holds every reading's rows.
#
# #156 also moved a row it did not add. `doc-hook-function-not-named` matched
# the withdrawal message's list of the document hooks' functions, which #156
# lengthened by cs_join, so its edit stopped applying and only a whole pass
# would have said so (review of PR #329). It now drops cs_join, which puts the
# message back to its text before #156; the run log above, frozen at #215,
# still describes the row as it was.
#
# WHICH CHECK FILES A ROW RUNS (AG-311). The files of checks/ that hold a tag
# for any requirement the row names, and no other: a line that opens with `req`,
# and the tag column of the seed table INV_SEEDS. They are read from the text,
# without a run, because `--list` runs no suite and the suite calls `--list`.
# The end-of-run file runs with every partial run, so it is never one a row
# needs; the library holds no check. That the files read from the tags are the
# files that record a result is held by every whole run of the suite, which
# asks it of this reader, through `--tags`, and of its own record.
#
# HEALTHY FIRST. A file that is red when it runs alone would make a row that
# names one of its requirements read `caught` whatever the mutation did. So the
# same files have to pass on the unmutated copy, in the same invocation, before
# any row of theirs is judged; where they do not, each such row is the error
# `healthy-red` and the other rows go on. A requirement a row names that no
# check file is tagged with, or that the healthy run's matrix reads as not
# asked, is the error `not-asked`. Neither error is an outcome a row can
# declare.
#
# WHAT IS REGISTERED, counted rather than characterised, because the sentence
# that characterised it ("the rules that gained checks under #103") claimed the
# whole of two issues and named eight rows -- and the count that replaced it was
# itself wrong, in four documents, until Bertan's review of PR #142 measured it.
# Every count about this registry is derived, and this is where the pointer
# stands instead of the numbers:
#
#   bash .claude/hooks/mutate-hooks.sh --list
#
# Its summary lines carry all of them -- the rows, how many are real mutations,
# how many files in .claude/hooks/ those touch, how many requirement IDs they
# name, how many self-tests, how many requirements requirements.md and
# requirements/ still hold active, and how many runs of check-hooks.sh a
# whole-registry pass costs.
#
# #148 IS WHY NONE OF THEM IS WRITTEN HERE, and the distinction it draws is the
# part worth carrying forward, because it is not "counts are bad". A literal in
# a CHECK earns its maintenance: check-hooks.sh's #107 section pins this
# registry's size and each of its three outcome counts, and those go red the
# moment a row is added, so moving them is where a reviewer sees it grow in a diff.
# They stay. A number in a COMMENT earns nothing, because nothing reads it and
# nothing turns red when it rots. This header held four of the second kind, in a
# file whose own argument three paragraphs up is that a count in a comment is
# the thing #107 was filed about. They were wrong or moved six times in three
# days before #148 was filed, and eight times more while #139 was open, silently
# every time -- a whole-registry pass reported ALL CHECKS PASSED beside prose
# naming a row count the registry had already outgrown. #109's merge of dev-05
# moved all four again while this branch was open, and its own header says so --
# which is the three-way conflict #148 was filed about, arriving on schedule.
#
# AND #134's MERGE SHIPPED THREE OF THE FOUR WRONG ON THE ACTIVE DEV BRANCH.
# Measured at df60fa1, before this branch merged anything: the paragraph these
# lines replace claimed sixty-five real mutations naming fifty requirement IDs,
# of a hundred and seventy active; the files under it held seventy-nine, fifty-
# two and a hundred and seventy-two. Out by fourteen, two and two, on dev-05,
# green. The numbers are spelled out here rather than written as figures on
# purpose -- check-hooks.sh pins the ABSENCE of that paragraph's phrasing in this
# header, and quoting it to make the point would hold those pins green for the
# quotation's sake. That is the same trap this file walked into one merge ago.
#
# What that leaves out, so that nobody has to infer it: every requirement whose
# verify is `review` or `runbook` rather than a check here, every doc-claim about
# a file outside .claude/hooks/, and the rest of the invariance families #106
# seeded, which are covered by checks but have no row of their own. One mutation
# per functional requirement is the backlog item in docs/todo.md, deferred by
# #103 Q8 when the harness was specified, and #108 and #109 register theirs when
# they land.
#
# WHAT CANNOT BE REGISTERED HERE AT ALL, which is a limit of the design and not
# of the list:
#
#   - a rule that lives in the tooling beside the hooks: check-hooks.sh, and this
#     file. The suite that runs is this repository's, whatever CHECK_HOOKS_DIR
#     says, and so is the harness -- so an edit to either copy would be read by
#     the suite's own text checks and executed by nothing, and `caught` would be
#     reported for a file that never ran. Both are refused below, by name, from
#     one list. #106's six self-guards -- a transformation that applies to no
#     seed, a departure row naming a seed that is not there -- are all of that
#     kind, and #104's coverage machinery is too.
#
#     The requirements are the exception that shows where the line actually
#     falls, and it is worth reading before the next row is written. GH-141's
#     rule is CODE in check-hooks.sh and so cannot be mutated -- but what that
#     code READS is the requirements -- requirements.md and, since #200, the
#     `GH-` entries under requirements/ -- which an override does move. So the
#     rule is reachable through its input: the two `variants-*` rows each edit
#     an entry's file in the copy, and the suite, running from here, reads the
#     copy and goes red. The test is not "whose file is it" but "does the run read the copy".
#     Nothing about #106's own self-guards is reachable that way, because what
#     they read is the seed table, which lives in the suite.
#   - a claim about a file outside .claude/hooks/. Only the hooks directory is
#     copied, and CLAUDE.md, CONTEXT.md, settings.json and the two skills are
#     read from this repository whatever is being judged, so a mutation to one of
#     them would be a mutation to the working tree. Several of #105's doc-claims
#     are of that kind.
#
# Both limits are the same decision seen from two sides, and the decision is
# check-hooks.sh's: what an override moves is what is judged, and the documents
# it is judged against stay this repository's.
set -u

SRC=$(cd "$(dirname "$0")" 2>/dev/null && pwd) || {
  echo "mutate-hooks.sh: cannot resolve its own directory" >&2; exit 1
}
SUITE="$SRC/check-hooks.sh"
[ -r "$SUITE" ] || {
  echo "mutate-hooks.sh: $SUITE is not there, so there is no suite to run" >&2; exit 1
}

# The files beside the hooks that are not hooks: this harness, the suite, and
# every file under checks/, which the suite sources. A rule over a path relative
# to the hooks directory rather than a list of names, so that a file added under
# checks/ is covered without touching it (#204). At any depth, and no segment
# that is `.` or `..`, so that `checks/../<hook>.sh` is not taken as the
# tooling; `row_fault` refuses a path with such a segment, or an empty one,
# before the write, and check-hooks.sh says why. check-hooks.sh keeps the same
# rule under the same name, where the two directories are split, and holds this
# spelling to its own. Nothing it matches is ever executed out of the copy, so
# nothing it matches can be a mutation target.
TOOLING='^(check-hooks[.]sh|mutate-hooks[.]sh|checks/([^/.][^/]*|[.][^/.][^/]*|[.][.][^/]+)(/([^/.][^/]*|[.][^/.][^/]*|[.][.][^/]+))*)$'

# THE MEASUREMENT. `--list` multiplies this rate by the run count it derives, so
# the wall-clock it prints follows the registry instead of standing still while
# the registry grows. A rounded magnitude in the header could not do that, which
# is why there is no longer one (#148, PR #183).
#
# A RATE IS A MEASUREMENT AND NOT A DERIVATION, and that is the honest limit of
# what #148 achieved. The run COUNT needs no maintenance, because it is read off
# the registry. This does: it is a property of this machine and of how big the
# suite has grown, nothing in this repository can derive it, and it goes stale
# on its own. #148's first fix claimed "staleness is no longer possible" and was
# wrong about exactly this half.
#
# So it is dated, it records the size of the suite it was taken at, and
# check-hooks.sh goes red once the suite has grown well past that -- which is
# the only falsifiable thing that can be said about a number nothing derives.
# Re-measuring means replacing both of these together.
#
# MEASURED 2026-09-20, three consecutive runs of check-hooks.sh THE WAY THE
# HARNESS PAYS FOR ONE -- against a copied tree, under CHECK_HOOKS_DIR, in
# --matrix mode: 275 s, 235 s, 205 s. The slowest is the one carried, because a
# budget that is short is the one that costs somebody an afternoon.
#
# It replaces 124 s, which was 47 min 34 s over twenty-three runs on 2026-09-17
# and was wrong by more than a factor of two three days later, because the suite
# had grown. Bertan's review of PR #183 caught that by timing two direct runs at
# 196-231 s. He noted his method differed from the harness's; the figures above
# ARE the harness's quantity and are worse than his, so the difference in method
# resolves against the old number rather than for it.
# RE-MEASURED after #169's merge, and the figure held. That merge added about
# 200 check results, so the rate was taken again the same way against the merged
# tree: 274 s, 250 s, 266 s. The slowest is under the reading above, so the
# constant does not move -- the suite grew without the run getting slower.
# RE-MEASURED on PR #260 (#166, #266, #273), whose rows took the suite past a
# quarter over the size below and turned the staleness check red. Twice. The
# first three runs were taken while other sessions ran this suite beside them,
# at load averages of 33.7, 14.2 and 17.8: 1118 s, 908 s, 1272 s, and 1272 was
# carried with the load written beside it. Round 3 of that review timed a run
# at load 10 in 390 s and called the figure about three times too high, so it
# was taken again on a quieter machine, the same way, against the tree at
# c2bd412: 430 s, 388 s, 325 s, at load averages of 3.9, 8.7 and 3.7.
#
# TWO CONDITIONS, SO TWO FIGURES, and the rule above -- carry the slowest,
# because a budget that is short costs somebody an afternoon -- is kept for
# each. One figure could not keep it: the quiet one understates a pass under
# peer load by two to three times, and the loaded one overstates a quiet pass
# by as much. So the slowest of the quiet set is the rate --list multiplies,
# and the slowest of the loaded set stands beside it as the rate under load,
# which --list prints too and RUN_BOUND below is derived from. Round 5 of the
# review of PR #260 found the comment carrying the quiet figure under a rule
# it broke. The quiet set's day is MEASURED_ON's, and stands only there.
# RE-MEASURED in agent-guards on step 5's rows (AG-8), which took the suite past
# a quarter over 6892 and turned the staleness check red: three runs the same
# way, against the tree at c14a5d6 with AG-8 added, at load averages of 2.5,
# 1.6 and 2.2: 411 s, 460 s, 449 s, each with 8641 check results on its
# matrix line. The slowest is carried, and the size moves with it. The rate
# under load was not taken again, and still stands on PR #260's runs.
# RE-MEASURED on PR #293 (AG-283), whose checks took the suite past a quarter
# over 8641 and turned the staleness check red: three runs the same way,
# against the tree at 97598ec, at load averages of 0.7, 2.6 and 3.7 as each
# began: 808 s, 782 s, 783 s, each with 11496 check results where that check
# counts them. The slowest is carried, and the size moves with it. The rate
# under load was not taken again.
MEASURED_SECONDS_PER_RUN=808
MEASURED_SECONDS_UNDER_LOAD=1272
# The day it was taken, printed by --list beside it. It stood as a literal inside
# that printf until the re-measurement above, which moved the rate and left the
# printed date naming the previous measurement -- a second copy of one fact,
# which went stale the first time the fact moved. So it is a constant here,
# moved with the rate.
MEASURED_ON=2026-12-26
# The suite's size when the rate was last CONFIRMED, as the number of check
# results its OWN matrix line reports -- which is a little under the total it
# prints, because the last findings are appended after the record is copied for
# reading. That is the quantity check-hooks.sh compares against, and the two
# have to be the same quantity or the comparison drifts on a difference that
# means nothing.
#
# THIS MOVES ONLY WHEN SOMEBODY MEASURES, which is the whole of its value and is
# why it was not re-derived from the merged tree the way the registry counts
# were. Re-deriving it would slide the staleness check's baseline forward with
# nothing measured, which silences the check instead of answering it -- the same
# shape as correcting a stale count in prose rather than deriving it. It moves
# here because the rate above was actually re-taken at this size, not because
# the tree grew.
MEASURED_AT_RESULTS=11496

# THE SECONDS EACH CHECK FILE TAKES (AG-311), which `--list` adds up for the
# default pass: PARTIAL_SECONDS once a run, for start-up and the end-of-run
# file, and the seconds of each file the run sources. The mutation workflow
# deals its rows by the same figures, through `--costs` (AG-312).
#
# THEY COME FROM RUNS ON GITHUB: for each file, the slowest run of it alone seen
# there, less PARTIAL_SECONDS and never under 1. The `files-alone` job runs each
# issue file alone and prints its seconds, and an issue file's figure is the
# slowest of several such runs. That job does not run `unsplit.sh`, whose figure
# is the slowest of the healthy runs of it alone in the jobs of one mutation
# run. Nothing here is timed on a workstation. A rate, like the one above, and so
# dated and not derived.
#
# A NEW CHECK FILE NEEDS NO LINE HERE: a file with no entry is counted at
# NEW_FILE_SECONDS and `--list` names it. A line every branch appended would
# make pull requests conflict (#191, #129). An entry for a file that is gone is
# an error. NEW_FILE_SECONDS is no less than the slowest issue file, so that a
# file nobody has timed is not dealt as a cheap one (AG-312.3).
FILE_SECONDS_ON=2027-01-02
PARTIAL_SECONDS=14
NEW_FILE_SECONDS=150
FILE_SECONDS=$(cat <<'TIMES'
unsplit.sh 583
GH-110.sh 1
GH-118.sh 7
GH-144.sh 10
GH-156.sh 3
GH-157.sh 1
GH-159.sh 29
GH-162.sh 1
GH-164.sh 1
GH-166.sh 5
GH-174.sh 1
GH-177.sh 8
GH-181.sh 1
GH-182.sh 2
GH-185.sh 2
GH-186.sh 1
GH-187.sh 1
GH-192.sh 1
GH-193.sh 11
GH-202.sh 26
GH-205.sh 1
GH-215.sh 1
GH-219.sh 1
GH-223.sh 2
GH-224.sh 1
GH-256.sh 1
GH-266.sh 2
GH-272.sh 1
GH-273.sh 1
GH-279.sh 2
GH-293.sh 1
GH-295.sh 1
AG-1.sh 8
AG-10.sh 3
AG-13.sh 1
AG-15.sh 1
AG-2.sh 1
AG-248.sh 3
AG-250.sh 25
AG-258.sh 19
AG-261.sh 2
AG-262.sh 16
AG-282.sh 76
AG-283.sh 34
AG-284.sh 131
AG-309.sh 24
AG-310.sh 20
AG-311.sh 1
AG-8.sh 13
TIMES
)

# WHAT MAKES A ROW RUNNABLE, asked in one place because two callers need the
# same answer and gave different ones. Pass one below refuses a row for each
# reason this function gives; `--list`'s run count has to say which rows a
# pass will actually run. It did not ask any of them -- it counted every row
# whose outcome was not did-not-apply -- so one malformed row made it
# over-report by one, and
# check-hooks.sh's #148 check made the identical omission and stayed green: the
# doubled-program failure its own comment warns about, arriving in the first
# commit that wrote the warning. Bertan's review of PR #183.
#
# The reason text is returned rather than printed, so pass one keeps reporting
# it per row and `--list` can ask the same question in silence. An empty answer
# means runnable, which is the one spelling that cannot be confused with a
# reason a reader could act on.
row_fault() {  # row_fault <id> <file> <edit> <reqs> <want> -- a reason, or nothing
  local ID="$1" FILE="$2" EDIT="$3" REQS="$4" WANT="$5"
  if [ -z "$FILE" ] || [ -z "$EDIT" ] || [ -z "$REQS" ] || [ -z "$WANT" ]; then
    echo "the registry row does not split into five fields on %"
    return
  fi
  # The outcome, and whose it is. `caught` is every real mutation's; the other
  # two words belong to the self-tests, which say so in their ids. Untied, the
  # fifth field was the way to declare a real survivor expected and keep this
  # harness at exit 0.
  case "$WANT" in
    caught|survived|did-not-apply) ;;
    *) echo "the expected outcome $WANT is none of caught, survived and did-not-apply"
       return ;;
  esac
  case "$WANT:$ID" in
    caught:*|survived:selftest-*|did-not-apply:selftest-*) ;;
    *) echo "only a selftest-* row may expect $WANT; a real mutation expects caught"
       return ;;
  esac
  # The tooling beside the hooks is not a mutation target. The suite that runs is
  # this repository's, whatever CHECK_HOOKS_DIR says -- the two-directories
  # paragraph at its head says why -- and so is this file. An edit to either copy
  # would be read by the suite's text checks and executed by nothing, so whatever
  # this harness reported would be about a file that never ran.
  if [[ $FILE =~ $TOOLING ]]; then
    echo "$FILE runs from the repository rather than from the copy, so a mutation to it would be read and never executed"
    return
  fi
  # A file IN the working copy, spelled as a path relative to it. An absolute
  # path, or one climbing out with .., is an edit to whatever it names -- this
  # repository's own hooks among the things it could name -- and the sum taken at
  # the end would report that after the write rather than instead of it. Refused
  # on the spelling, which is the only moment before the write.
  case "$FILE" in
    /*|*/../*|../*|*/..|..)
      echo "the target $FILE is not a path inside the hooks directory"
      return ;;
  esac
  # AND ONE WITH A `.` SEGMENT OR AN EMPTY ONE, which names a file inside the
  # copy but not in the spelling TOOLING reads: `checks/./library.sh` is the
  # library, and the rule, which asks for a plain path, does not take it -- so
  # the row was runnable, against a file nothing executes (review of PR #216,
  # round 2). Refused rather than normalised: the registry is written by hand,
  # and the plain spelling is one edit away.
  case "$FILE" in
    .|./*|*/.|*/./*|*//*|*/)
      echo "the target $FILE has a . segment or an empty one; name it plainly, relative to the hooks directory"
      return ;;
  esac
}

# WHAT A ROW'S EDIT DOES TO ITS FILE, asked in one place for row_fault's reason:
# pass two edits the copy with it and `--list` counts with it, so the count and
# the run cannot mean two things by an edit that applies (#193). The edited
# text goes to stdout and never back into the file; the caller decides where it
# lands. A reason goes to stderr, with a non-zero status.
#
# `sed --sandbox`, because a row's edit is a sed script and a sed script is more
# than a substitution: `w` and `s///w` write a file, `r` reads one, and `e` and
# `s///e` run a command -- all of it while sed runs, before any guard here is
# asked, so the sum at the end of a run would report a write into
# .claude/hooks/ after it had happened and could not stop it (#272). The
# sandbox refuses every one of them as sed failing, which is reported as the
# row's fault. Refusing the letters by reading the text was rejected: `w` is an
# ordinary character inside a pattern, so the text cannot say which it is.
#
# A WRITABLE REGULAR FILE, asked before sed runs, and of a copy by both callers:
# pass two of the copy it is about to overwrite, and `--list` of a copy made the
# same way, so the two cannot answer it differently. A target that is itself a
# symlink is refused too: a mutation written through one lands wherever it
# points, which need not be in the copy, and no file under .claude/hooks/ is
# one. That asks of the last component only. A symlinked DIRECTORY earlier on
# the path is not asked about, and pass two writes through it to wherever it
# points; that predates this function and is #352's.
row_apply() {  # row_apply <target> <edit> <name> -- the edited text on stdout, or why not on stderr
  local err
  if [ -L "$1" ] || [ ! -f "$1" ] || [ ! -w "$1" ]; then
    echo "$3 is not a writable regular file" >&2
    return 1
  fi
  # sed's own complaint is kept for the reason, and its stdout is this
  # function's, through descriptor 3.
  { err=$(sed --sandbox -e "$2" -- "$1" 2>&1 1>&3 3>&-); } 3>&1 || {
    echo "the sed expression failed: $err" >&2
    return 1
  }
}

# The check files beside this script, by the driver's naming rule: the unsplit
# file and every issue file. The end-of-run file and the library are not here.
check_files() {  # check_files -- their names, a line each
  local f name
  for f in "$SRC"/checks/*.sh; do
    name=${f##*/}
    [ -f "$f" ] && [[ $name =~ ^(unsplit|(GH|AG)-[1-9][0-9]*)[.]sh$ ]] && printf '%s\n' "$name"
  done
}

# THE TAGS, read off the text of those files (AG-311): the IDs of each line that
# opens with `req`, up to the first word that is not an ID, and of the fourth
# column of the seed table, which is where the unsplit file holds the tags it
# hands to `req $stags`. A tag this reads that records nothing, and a result it
# reads no tag for, are each red in a whole run of the suite.
tag_pairs() {  # tag_pairs -- "<ID> <file>" for each tag, sorted, once each
  local name
  local -a files=()
  while read -r name; do files+=("$SRC/checks/$name"); done < <(check_files)
  [ "${#files[@]}" -gt 0 ] || return 0
  awk '
    function tags(list,   n, w, i) {
      sub(/[;&|)#].*/, "", list)
      n = split(list, w, /[ \t]+/)
      for (i = 1; i <= n; i++) {
        if (w[i] == "") continue
        if (w[i] !~ /^[A-Z]+-[0-9]+([.][0-9]+)*$/) return
        print w[i], file
      }
    }
    FNR == 1 { file = FILENAME; sub(/.*[/]/, "", file); table = 0 }
    /^INV_SEEDS=\$\(cat <</ { table = 1; next }
    table && /^SEEDS$/ { table = 0; next }
    table { split($0, column, "|"); tags(column[4]); next }
    /^[ \t]*req[ \t]/ { line = $0; sub(/^[ \t]*req[ \t]+/, "", line); tags(line) }
  ' "${files[@]}" | LC_ALL=C sort -u
}

# The tags by requirement, and the files in one order, for row_files.
declare -A TAGGED=()
ALL_FILES=()
load_tags() {
  local id file name
  while read -r id file; do TAGGED[$id]+="$file "; done < <(tag_pairs)
  while read -r name; do ALL_FILES+=("$name"); done < <(check_files)
}
row_files() {  # row_files <requirement IDs> -- sets ROW_FILES, and ROW_UNTAGGED: the IDs with no file
  local r f
  local -A seen=()
  ROW_FILES=
  ROW_UNTAGGED=
  for r in $1; do
    if [ -z "${TAGGED[$r]-}" ]; then ROW_UNTAGGED+="${ROW_UNTAGGED:+ }$r"; continue; fi
    for f in ${TAGGED[$r]}; do seen[$f]=1; done
  done
  for f in ${ALL_FILES[@]+"${ALL_FILES[@]}"}; do
    [ -z "${seen[$f]-}" ] || ROW_FILES+="${ROW_FILES:+ }$f"
  done
}
# What one partial run of <files> takes, by the table above.
declare -A SECONDS_OF=()
load_seconds() {
  local name secs
  while read -r name secs; do
    [ -z "$name" ] || SECONDS_OF[$name]=$secs
  done <<< "$FILE_SECONDS"
}
run_seconds() {  # run_seconds <files> -- sets RUN_SECONDS
  local f
  RUN_SECONDS=$PARTIAL_SECONDS
  for f in $1; do RUN_SECONDS=$((RUN_SECONDS + ${SECONDS_OF[$f]-$NEW_FILE_SECONDS})); done
}

VERBOSE=
LIST=
TAGS=
COSTS=
WHOLE_SUITE=
SELECTED=
for arg in "$@"; do
  case "$arg" in
    -v|--verbose) VERBOSE=1 ;;
    --list) LIST=1 ;;
    --tags) TAGS=1 ;;
    --costs) LIST=1; COSTS=1 ;;
    --whole-suite) WHOLE_SUITE=1 ;;
    -*) echo "usage: bash .claude/hooks/mutate-hooks.sh [--list] [--costs] [--tags] [--whole-suite] [-v] [<id>...]" >&2; exit 64 ;;
    *) SELECTED="$SELECTED $arg" ;;
  esac
done

if [ -n "$COSTS" ] && [ -n "$WHOLE_SUITE" ]; then
  echo "mutate-hooks.sh: --costs gives what each row takes with its own check files, which says nothing about --whole-suite" >&2
  exit 64
fi

# --tags only reads the check files, so it is answered before anything is made.
if [ -n "$TAGS" ]; then
  tag_pairs
  exit
fi

# THE REGISTRY. Grouped by the rule each mutation breaks, and every row's fourth
# field was read off a run of this harness and then written here as a literal --
# the expectation is what this file says, never what the next run happens to
# print.
#
# `%` is the field separator, and no field below contains one; a row that does
# not split into five non-empty fields stops the run rather than being read
# half-way. The sed expressions are anchored on text rather than on line numbers,
# because a line number is the anchor that goes stale first -- and when the text
# moves instead, the edit does not apply and this harness says so.
MUTATIONS=$(cat <<'MUTATIONS'
sudo-not-a-wrapper%lib/command-scan.sh%/^CS_WRAP_OPTION_WORDS=/s/sudo|//%FR-4 US-15 US-1 GH-79.1%caught
nohup-not-a-wrapper%lib/command-scan.sh%/^CS_WRAP_OPTION_WORDS=/s/nohup|//%FR-4 US-15 GH-79.1%caught
control-words-not-stripped%lib/command-scan.sh%s/\[{}!\]|if|then|elif|else|fi|while|until|for|do|done|case|esac|select|function|coproc/cs-matches-no-control-word/%FR-3 US-1 US-15%caught
control-words-not-admitted-by-anchor%lib/command-scan.sh%s/|(\$CS_CONTROL_WORDS)\[\[:space:\]\]+|/|/%GH-134%caught
close-paren-not-a-separator%lib/command-scan.sh%/^CS_SEPARATORS=/s/)//%GH-134%caught
dash-in-separators%lib/command-scan.sh%/^CS_SEPARATORS=/s/)/)-/%GH-134%caught
bracket-opens-a-collating-element%lib/command-scan.sh%/^CS_SEPARATORS=/s/`/`[./%GH-134%caught
backslash-in-separators%lib/command-scan.sh%/^CS_SEPARATORS=/s/)/)\\/%GH-134%caught
backslash-in-control-words%lib/command-scan.sh%/^CS_CONTROL_WORDS=/s/|coproc/|copro\\tc/%GH-134%caught
anchor-validity-not-checked%lib/command-scan.sh%/CS_LISTS_VALID=0/s/-le 1/-le 2/%GH-134.1%caught
control-word-validity-not-checked%lib/command-scan.sh%s|if ($0 ~ ("^(" w ")$"))|if (0)|%GH-134.1%caught
awk-status-read-as-two%lib/command-scan.sh%s/^  1) CS_LISTS_VALID=0$/  1|*) CS_LISTS_VALID=0/%GH-134.1%caught
refusal-claims-every-consumer%lib/command-scan.sh%s/every consumer that requires it refuses/every consumer refuses/%GH-134.1%caught
refusal-names-two-lists%lib/command-scan.sh%s/CS_SEPARATORS, CS_CONTROL_WORDS, CS_WORD_SPELLING, CS_WRAP_TOKEN, CS_SHELL_TOKEN, CS_SHELL_REDIR, CS_SHELL_REDIR_OP, CS_WRAP_PREFIX or CS_WRAP_WORDS/CS_SEPARATORS or CS_WRAP_WORDS/%GH-134.1%caught
emptiness-not-named%lib/command-scan.sh%s/\[ -n "\$CS_SEPARATORS" \]/[ -n "always" ]/%GH-134.1%caught
guard-trigger-loses-its-name%lib/command-scan.sh%s/}CS_SEPARATORS is empty"/}"/%GH-134.1%caught
doc-hook-function-not-named%lib/command-scan.sh%s/need only cs_tool_input, cs_within_cap, cs_join and cs_config/need only cs_tool_input, cs_within_cap and cs_config/%GH-134.1%caught
gh-issue-refused%no-pr-decisions.sh%s/^if gh_rule 'pr merge'; then$/if gh_rule issue || gh_rule 'pr merge'; then/%US-14%caught
gh-issue-two-verbs-refused%no-pr-decisions.sh%s/^if gh_rule 'pr merge'; then$/if gh_rule 'issue delete' || gh_rule 'issue transfer' || gh_rule 'pr merge'; then/%US-14%caught
pr-read-refused%no-pr-decisions.sh%s/^if gh_rule 'pr merge'; then$/if gh_rule 'pr view' || gh_rule 'pr comment' || gh_rule 'pr merge'; then/%US-13%caught
base-refusal-drops-the-spelling%no-pr-decisions.sh%/^BASE=/s/Write: gh pr create --base dev-NN/Name a base/%US-7 FR-23%caught
retarget-refusal-drops-the-retarget-spelling%no-pr-decisions.sh%s/ Retarget to the active dev branch instead: gh pr edit <n> --base dev-NN\.//%US-7 FR-23 GH-133%caught
retarget-refusal-drops-the-create-comparison%no-pr-decisions.sh%s/ just as creating it there would//%FR-23%caught
base-pattern-admits-main%no-pr-decisions.sh%/^may_propose_into()/,/^}/s/\^dev-\[0-9\]+\$/^(dev-[0-9]+|main)$/%FR-15 FR-16 FR-18 GH-144.2%caught
base-admits-main-outright%no-pr-decisions.sh%s/^may_propose_into() {$/may_propose_into() {\n  case "$1" in main) return 0 ;; esac/%FR-15 FR-16 FR-17 FR-18 FR-19 US-8 US-10 US-11%caught
pr-create-base-not-read%no-pr-decisions.sh%s/if RAW=$(cs_gh_args 'pr create' <<<"$CMD"); then/if false \&\& RAW=$(cs_gh_args 'pr create' <<<"$CMD"); then/%FR-14 FR-16 US-9%caught
web-handoff-refused%no-pr-decisions.sh%/^gh_pr_web()/,/^}/s/--web|-w) return 0 ;;/--web|-w) return 1 ;;/%FR-21 US-12%caught
quoted-base-flag-permitted%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/END { exit found ? 0 : 1 }/END { exit 1 }/%GH-139%caught
quoted-base-value-refused%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/ \&\& q <= length("--base") + (w ~ \/^--base=\/))/)/%GH-139%caught
quoted-equals-read-as-value%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/ + (w ~ \/^--base=\/))/)/%GH-139%caught
quoted-shorthand-value-refused%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/if ((q \&\& q <= b)/if ((q/%GH-139%caught
ansi-hex-escape-not-decoded%lib/command-scan.sh%/^CS_WORD_AWK=/,/^'$/s/if (e == "x") {/if (0) {/%GH-139 GH-166%caught
open-quote-holds-no-newline%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/if (wd_st) w = w "\\n"; //%GH-139%caught
nul-decoded-as-a-character%lib/command-scan.sh%/^CS_WORD_AWK=/,/^'$/s/if (v == 0) { wd_cut = 1; wd_ev = "cut" } else wd_ch = wd_chr(v)/wd_ch = wd_chr(v)/%GH-139 GH-166%caught
nul-cut-span-keeps-its-newline%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/if (wd_st == 3 \&\& wd_cut) { if (/if (0) { if (/%GH-139%caught
empty-span-read-as-value%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/ || (qe \&\& qe <= length("--base") + 1)//%GH-139%caught
cut-span-at-line-end-always-refused%no-pr-decisions.sh%/^quoted_base_flag()/,/^}/s/if (w == "" || (w ~ \/^-\/ \&\& w !~ \/\[\[:space:\]\]\/))/if (1)/%GH-139%caught
c-escape-takes-the-next-character%lib/command-scan.sh%/^CS_WORD_AWK=/,/^'$/s/if (e == "c") { wd_put(0); return }/if (e == "c") { if (wd_i <= wd_n) wd_i++; wd_ch = "?"; return }/%GH-139 GH-166%caught
ansi-quote-not-read-as-quoting%lib/command-scan.sh%/^CS_WORD_AWK=/,/^'$/s/if (c == "\$" \&\& d == "\\047")/if (0)/%GH-166%caught
locale-quote-not-read-as-quoting%lib/command-scan.sh%/^CS_WORD_AWK=/,/^'$/s/if (c == "\$" \&\& d == "\\042")/if (0)/%GH-166%caught
wrapper-anchor-admits-no-dollar%lib/command-scan.sh%/^CS_WORD_SPELLING=/s/(\[\\\$\]?/(/%GH-166%caught
option-read-without-the-reader%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s/^    while (wd_next()) if (wd_ev == "text") o = o wd_ch$/    o = t/%GH-166%caught
word-reader-not-withdrawn%lib/command-scan.sh%s/^if \[ -z "\$CS_WORD_AWK" \]; then$/if false; then/%GH-166%caught
word-end-cuts-at-every-blank%lib/command-scan.sh%/    function word_end(/,/^    }$/s/^      wd_start(s, i)$/      return q/%GH-166.1%caught
word-end-fast-path-ignores-the-backslash%lib/command-scan.sh%/    function word_end(/,/^    }$/s/ \&\& index(t, "\\\\") == 0) return q/) return q/%GH-166.1 GH-273%caught
strip-walk-cuts-at-every-blank%lib/command-scan.sh%/^      wrapped = 0$/,/Walked back rather than matched/s/wordend(/tokend(/g%GH-166.1%caught
tail-offer-reads-blank-cut-tokens%lib/command-scan.sh%/    function nextword(/,/^    }$/s/q = wordend(r)/q = tokend(r)/%GH-166.1%caught
head-word-cut-at-its-first-blank%lib/command-scan.sh%/    function printhead(/,/^    }$/s/^      i = word_end(s, 1)$/      i = index(s " ", " ")/%GH-166.1%caught
tail-offer-bound-two-words%lib/command-scan.sh%s/^        for (k = 0; k < 3; k++) {$/        for (k = 0; k < 2; k++) {/%GH-166.1%caught
wrapper-assignment-value-stops-at-a-blank%lib/command-scan.sh%/^CS_WRAP_PREFIX=/s/=(\$CS_WRAP_TOKEN|\[\[:space:\]\]+)/=[^[:space:]]*[[:space:]]+/%GH-273%caught
wrapper-token-reads-no-escape%lib/command-scan.sh%/^CS_WRAP_TOKEN=/s/|\\\\\\\\\.|/|/%GH-166.1 GH-273%caught
wrapper-option-skip-cuts-at-every-blank%lib/command-scan.sh%/^CS_WRAP_PREFIX=/s/(-(\$CS_WRAP_TOKEN|\[\[:space:\]\]+))\*/(-[^[:space:]]*[[:space:]]+)*/%GH-166.1%caught
wrapper-token-stops-at-a-quoted-blank%lib/command-scan.sh%s/^CS_WRAP_TOKEN=.*/CS_WRAP_TOKEN="[^[:space:]]+[[:space:]]+"/%GH-166.1%caught
tail-offer-bound-four-words%lib/command-scan.sh%s/^        for (k = 0; k < 3; k++) {$/        for (k = 0; k < 4; k++) {/%GH-166.1%caught
shell-flag-must-open-its-token%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/-\[A-Za-z\]\*c|/-c|/%AG-96.1 GH-175%caught
shell-options-not-admitted%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(\[-+\]($CS_SHELL_TOKEN|\[\[:space:\]\]+)($CS_SHELL_TOKEN)?|$CS_SHELL_REDIR)\*/($CS_SHELL_REDIR)*/%AG-96.1 AG-96.2 GH-175%caught
shell-option-takes-no-value%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/($CS_SHELL_TOKEN)?|$CS_SHELL_REDIR)\*/|$CS_SHELL_REDIR)*/%AG-96.1 GH-175%caught
shell-heredoc-wants-a-blank%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(($CS_SHELL_REDIR_OP\[\[:space:\]\]\*\[^\[:space:\];|<\]\*)?<<|/(/%AG-96.2 GH-175%caught
shell-heredoc-reads-no-options%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(($CS_SHELL_REDIR_OP\[\[:space:\]\]\*\[^\[:space:\];|<\]\*)?<<|/([[:space:]]*<<|/;/^CS_WRAPPER_RE=/s/\(-\[A-Za-z\]\*c\)|-\[A-Za-z\]\*s.*<<)))|($CS_WRAP_PREFIX)/\1)))|($CS_WRAP_PREFIX)/%AG-96.2%caught
shell-flag-drops-its-blank%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/?<<|(\[\[:space:\]\]+|/?<<|([[:space:]]*|/%AG-96.3 GH-175%caught
shell-flag-is-any-option-ending-in-c%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/-\[A-Za-z\]\*c|/-[^[:space:]]*c|/%AG-96.3%caught
shell-script-ends-no-run%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/\*(-\[A-Za-z\]\*c|/*($CS_WRAP_TOKEN){0,3}(-[A-Za-z]*c|/%AG-96.3%caught
shell-heredoc-glued-word-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(\[-+\]($CS_SHELL_TOKEN)?\[^\[:space:\];|<\]\*|$CS_SHELL_REDIR_OP\[\[:space:\]\]\*\[^\[:space:\];|<\]\*)?<<))/<<))/%AG-96.2 AG-96.5%caught
shell-lone-dash-no-option%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(\$CS_SHELL_TOKEN|\[\[:space:\]\]+)/$CS_SHELL_TOKEN/%AG-96.2%caught
shell-stdin-arguments-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/-\[A-Za-z\]\*s\[A-Za-z\]\*.*\*<<|(/(/%AG-96.2%caught
shell-token-runs-past-a-separator%lib/command-scan.sh%s/^CS_SHELL_TOKEN=.*/CS_SHELL_TOKEN=$CS_WRAP_TOKEN/%AG-96.3%caught
shell-options-stop-at-three%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/|$CS_SHELL_REDIR)\*(-\[A-Za-z\]\*c/|$CS_SHELL_REDIR){0,3}(-[A-Za-z]*c/%AG-96.1%caught
shell-glued-option-reads-no-plus%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(\[-+\]($CS_SHELL_TOKEN)?\[^/(-($CS_SHELL_TOKEN)?[^/%AG-96.2%caught
shell-stdin-letter-ends-its-bundle%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/-\[A-Za-z\]\*s\[A-Za-z\]\*\[\[:space:\]\]/-[A-Za-z]*s[[:space:]]/%AG-96.2%caught
shell-glued-word-crosses-a-separator%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(\[-+\]($CS_SHELL_TOKEN)?\[^\[:space:\];|<\]\*/([-+]($CS_SHELL_TOKEN)?[^[:space:]<]*/%AG-96.3%caught
shell-stdin-word-crosses-a-separator%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/$CS_SHELL_REDIR)\*\[^\[:space:\];|<\]\*<</$CS_SHELL_REDIR)*[^[:space:]<]*<</%AG-96.3%caught
redirect-in-front-of-the-command-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/($CS_WRAP_PREFIX|$CS_SHELL_REDIR)\*/($CS_WRAP_PREFIX)*/%AG-96.5%caught
redirect-among-the-options-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/($CS_SHELL_TOKEN)?|$CS_SHELL_REDIR)\*/($CS_SHELL_TOKEN)?)*/%AG-96.5%caught
redirect-against-the-shell-word-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(\[\[:space:\]\]+|\[\[:space:\]\]\*$CS_SHELL_REDIR)/([[:space:]]+)/%AG-96.5%caught
redirect-between-word-and-heredoc-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/(($CS_SHELL_REDIR_OP\[\[:space:\]\]\*\[^\[:space:\];|<\]\*)?<</(<</%AG-96.5%caught
redirect-behind-options-against-a-heredoc-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/|$CS_SHELL_REDIR_OP\[\[:space:\]\]\*\[^\[:space:\];|<\]\*)?<<))/)?<<))/%AG-96.5%caught
redirect-among-stdin-arguments-not-read%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/($CS_SHELL_TOKEN|$CS_SHELL_REDIR)\*/($CS_SHELL_TOKEN)*/%AG-96.5%caught
redirect-target-takes-a-tag%lib/command-scan.sh%/^CS_SHELL_TARGET=/s/\[^;|<>'}/[^;|'}/%AG-96.3%caught
redirect-target-runs-past-a-separator%lib/command-scan.sh%/^CS_SHELL_TARGET=/s/\[^;|<>'}/[^<>'}/%AG-96.3%caught
redirect-descriptor-of-one-digit%lib/command-scan.sh%/^CS_SHELL_REDIR_OP=/s/\[0-9\]\*/[0-9]?/%AG-96.5%caught
redirect-one-blank-before-its-target%lib/command-scan.sh%/^CS_SHELL_REDIR=/s/\[\[:space:\]\]\*/[[:space:]]?/%AG-96.5%caught
redirect-target-built-inside-double-quotes%lib/command-scan.sh%s/^CS_SHELL_REDIR=.*/CS_SHELL_REDIR="$CS_SHELL_REDIR_OP[[:space:]]*${CS_WRAP_TOKEN\/'[^'\/'[^;|<>'}"/%AG-96.7%caught
redirect-stepped-over-in-front-of-eval%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/|($CS_WRAP_PREFIX)\*/|($CS_WRAP_PREFIX|$CS_SHELL_REDIR)*/%AG-96.8%caught
eval-behind-no-prefix%lib/command-scan.sh%/^CS_WRAPPER_RE=/s/|($CS_WRAP_PREFIX)\*/|/%AG-96.8%caught
api-read-taken-for-a-write%no-pr-decisions.sh%/^gh_api_is_write()/,/^}/s/^  return 1$/  return 0/%FR-20%caught
release-allowlist-admits-a-write%no-pr-decisions.sh%/^RELEASE_READ_VERBS=/s/verify-asset"/verify-asset create edit delete"/%FR-48%caught
gh-option-never-unreadable%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s/^    return 3$/    return 2/%GH-118 US-15%caught
gh-option-spelling-not-reduced%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s/^    t = ghreduce(t)$/    t = t/%GH-118 US-15%caught
gh-last-token-exempt-again%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s/^        q = tokend(p)$/        q = tokend(p); if (q > n) break/%GH-118 US-15%caught
gh-valued-option-eats-past-the-end%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s#^          if (q <= p .*#          if (0) { opaque = 1; break }#%GH-118 US-15%caught
gh-stump-compared-as-raw-text%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s/^          val = ghreduce(substr(line, p, q - p))$/          val = substr(line, p, q - p)/%GH-118 US-15%caught
gh-attached-value-not-asked%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s/^        if (k == 2 \&\& ghattached(tk)/        if (0 \&\& ghattached(tk)/%GH-118 US-15%caught
gh-version-recognised-below-root%lib/command-scan.sh%/^CS_GH_AWK=/,/^  }.$/s/(t == "--version" \&\& atroot)/(t == "--version")/%GH-118 US-15%caught
gh-unreadable-pass-removed%no-pr-decisions.sh%s/^    if cs_gh_opaque "$GHPATH" <<<"$CMD"; then$/    if false \&\& cs_gh_opaque "$GHPATH" <<<"$CMD"; then/%GH-118 US-7%caught
release-read-granted-when-opaque%no-pr-decisions.sh%/^release_is_read()/,/^}/s/^  case $? in 1) ;; \*) return 1 ;; esac$/  case $? in 0) return 1 ;; esac/%GH-118%caught
git-globals-list-short-again%lib/command-scan.sh%s/|--exec-path|--config-env|--attr-source|/|--exec-path|/%GH-118 FR-3 FR-38 US-1%caught
bare-push-refusal-drops-the-branch%no-git-push.sh%/Name the branch: git push/s/git push <remote> \$CURRENT/git push <remote> <branch>/%US-7%caught
stopping-rule-removed%no-git-push.sh%/would plausibly write/d%US-20 FR-2%caught
main-checkout-not-recognised%no-git-push.sh%s/^if \[ "$GIT_DIR_PATH" = "$GIT_COMMON_PATH" \]; then$/if false; then/%GH-94.1%caught
worktree-may-push-the-branch-it-stands-on%no-git-push.sh%/^if \[ "$CURRENT" = "main" \]/s/^.*$/if false; then/%US-1 US-2%caught
any-branch-pushable%no-git-push.sh%/^names_this_branch()/,/^}/s/\*) return 1 ;;/*) return 0 ;;/%US-3%caught
own-branch-push-refused%no-git-push.sh%/^names_this_branch()/,/^}/s/") return 0 ;;/") return 1 ;;/%US-4%caught
library-loaded-unguarded%no-git-push.sh%$a. "$(dirname "$0")/lib/command-scan.sh"%GH-84.2%caught
tokeniser-sources-non-zero%lib/command-scan.sh%$a false%GH-279.1%caught
merged-branch-not-gone%no-work-on-stale-branch.sh%s/= "\[gone\]"/= "never-this-string"/%FR-38%caught
bare-pytest-permitted%pytest-via-uv-group.sh%s/grep -qE '\^(pytest|/grep -qE '^(no-such-tool-at-all|/%GH-69.1%caught
edit-guard-anchored-to-the-root%append-only-docs-edit.sh%s@^if \[ -n "$GUARDED_RE" \] && echo "$ABS" | grep -qE "$GUARDED_RE"; then$@if [ -n "$GUARDED_RE" ] \&\& echo "${ABS#"$ROOT"/}" | grep -qE "^${GUARDED_RE#/}"; then@%GH-159.1 GH-159.2 GH-157.3%caught
bash-guard-unbounded-on-the-left%append-only-docs.sh%s/^APPEND_ONLY='(^|\[^A-Za-z0-9_.-\])(-\[A-Za-z\]+)?'"\$APPEND_ONLY_DIR"$/APPEND_ONLY="$APPEND_ONLY_DIR"/%GH-159.2%caught
redirect-boundary-admits-a-redirect%append-only-docs.sh%s/\[^>|&A-Za-z0-9_.-\])?\$APPEND_ONLY_DIR/[^A-Za-z0-9_.-])?$APPEND_ONLY_DIR/%GH-159.2%caught
verb-rule-unbounded-on-the-left%append-only-docs.sh%s/\\s+(\[^;&|\]\*\[^;&|A-Za-z0-9_.-\])?(-\[A-Za-z\]+)?\$APPEND_ONLY_DIR/\\s+[^;\&|]*$APPEND_ONLY_DIR/%GH-159.2%caught
option-letters-not-a-boundary%append-only-docs.sh%s/(-\[A-Za-z\]+)?\$APPEND_ONLY_DIR/$APPEND_ONLY_DIR/%GH-159.2%caught
gate-option-letters-not-a-boundary%append-only-docs.sh%s/^APPEND_ONLY='(^|\[^A-Za-z0-9_.-\])(-\[A-Za-z\]+)?'"\$APPEND_ONLY_DIR"$/APPEND_ONLY='(^|[^A-Za-z0-9_.-])'"$APPEND_ONLY_DIR"/%GH-159.2%caught
redirect-rule-unbounded-on-the-left%append-only-docs.sh%s/>\\s\*(\[^>|&\]\*\[^>|&A-Za-z0-9_.-\])?\$APPEND_ONLY_DIR/>\\s*[^>|\&]*$APPEND_ONLY_DIR/%GH-159.2%caught
append-only-reads-only-the-joined-text%append-only-docs.sh%/^judge_text "\$COMMAND"$/d%GH-156%caught
append-only-reads-only-the-raw-text%append-only-docs.sh%/^judge_text "\$JOINED"$/d%GH-156%caught
append-only-reads-no-bash-join%append-only-docs.sh%/^judge_text "\$BASH_JOINED"$/d%GH-156%caught
heading-correction-read-off-the-root%append-only-docs-edit.sh%s@^  while \[\[ \$rest =~ \$GUARDED_RE \]\]; do$@  case "${abs#"$ROOT"/}" in docs/dev-log/*) ;; *) return 1 ;; esac\n  while [[ $rest =~ $GUARDED_RE ]]; do@%GH-159.1%caught
heading-correction-any-dev-log-pair%append-only-docs-edit.sh%/^heading_correction()/,/^}/s@ dev-log) dev=1 ;; \*) return 1 ;; esac ;;$@ dev-log) dev=1 ;; *) ;; esac ;;@%GH-159.1%caught
heading-correction-last-pair-only%append-only-docs-edit.sh%s@^  while \[\[ \$rest =~ \$GUARDED_RE \]\]; do$@  while [[ $rest =~ ^.*$GUARDED_RE ]]; do@%GH-159.1%caught
unresolved-git-dir-permits%no-git-push.sh%/could not be resolved, so whether this runs/,+1s/exit 2/exit 0/%GH-108.2%caught
dev-branch-not-version-sorted%no-work-on-stale-branch.sh%s/| sort -V | tail -1)/| sort | head -1)/%GH-108.5%caught
base-lookup-never-finds-a-branch%no-pr-decisions.sh%/^read_active_dev()/,/^}/s/origin\/dev-\*/origin\/no-such-ref-\*/%GH-144.1 GH-144.3%caught
base-lookup-not-version-sorted%no-pr-decisions.sh%/^read_active_dev()/,/^}/s/| sort -V | tail -1)/| sort | head -1)/%GH-144.1 GH-144.3%caught
base-lookup-admits-any-dev-ref%no-pr-decisions.sh%/^read_active_dev()/,/^}/s/| grep -E '\^origin\/dev-\[0-9\]+\$' //%GH-144.1%caught
base-lookup-refuses-when-it-cannot-read%no-pr-decisions.sh%/^may_propose_into()/,/^}/s/\[ -n "$ACTIVE_DEV" \]/[ -n "no such branch" \]/%GH-144.2 GH-108.5%caught
report-omits-the-base-hook-where-no-ref-is-read%report-stale-branches.sh%/no-pr-decisions.sh accepts any dev-NN base/d%GH-144.8%caught
report-omits-the-skipped-fetch-clause%report-stale-branches.sh%/staleness detector in no-work-on-stale-branch.sh is armed, and/,+1{/no-pr-decisions.sh accepts any dev-NN base/d}%GH-144.8%caught
report-omits-the-base-hook-on-a-failed-fetch%report-stale-branches.sh%/request's base against whatever branch those refs still call active/d%GH-144.8%caught
base-refusal-drops-the-fetch-remedy%no-pr-decisions.sh%s/ If the dev branch has rotated since this session last fetched, run git fetch --prune on its own, then run this again: the refs are read before anything on this line runs\.//%GH-144.7%caught
base-lookup-read-once-per-base%no-pr-decisions.sh%/^read_active_dev()/,/^}/s/\[ -z "$ACTIVE_DEV_READ" \] || return 0/:/%GH-144.5%caught
base-lookup-reads-the-short-name%no-pr-decisions.sh%/^read_active_dev()/,/^}/s/refname:lstrip=2/refname:short/%GH-144.1%caught
dev-branch-read-by-short-name%no-work-on-stale-branch.sh%s/refname:lstrip=2)' 'refs/refname:short)' 'refs/%GH-108.5%caught
base-remedy-offered-to-main%no-pr-decisions.sh%/^may_propose_into()/,/^}/{/^    BAD_BASE_FETCH=$/d}%GH-144.7%caught
base-reason-reset-by-a-passing-base%no-pr-decisions.sh%/^bases_all_proposable()/,/^}/s/^  BAD_BASE=$/  BAD_BASE=\n  BAD_BASE_WHY='is not a dev-NN branch'\n  BAD_BASE_FETCH=/%GH-144.3 GH-144.7%caught
dev-branch-measured-by-short-name%no-work-on-stale-branch.sh%s/rev-list --left-right --count "refs\/remotes\/$DEV\.\.\./rev-list --left-right --count "$DEV.../%GH-108.5%caught
report-measures-by-short-name%report-stale-branches.sh%s/rev-list --left-right --count "refs\/remotes\/$DEV\.\.\./rev-list --left-right --count "$DEV.../%GH-62%caught
stale-remedy-names-the-short-name%no-work-on-stale-branch.sh%s/git merge ${DEV:+refs\/remotes\/}/git merge /%GH-44.3%caught
gone-remedy-names-the-short-name%no-work-on-stale-branch.sh%s/Make a new worktree from ${DEV:+refs\/remotes\/}/Make a new worktree from /%GH-44.1%caught
fast-forward-hint-names-the-short-name%no-work-on-stale-branch.sh%s/naming refs\/remotes\/$DEV would be a fast-forward/naming $DEV would be a fast-forward/%GH-44.3%caught
tool-name-must-be-bash%lib/command-scan.sh%s/if length == 1 and/if length == 1 and (.[0].tool_name == "Bash") and/%GH-108.1%caught
hook-exits-a-third-status%pytest-via-uv-group.sh%s/^exit 0$/exit 3/%GH-108.8%caught
report-exits-without-saying-why%report-stale-branches.sh%/^  echo "branches: NOT READ -- git is not on PATH/d%GH-108.9%caught
degraded-report-hides-a-failed-fetch%report-stale-branches.sh%/^    echo "fetch: FAILED or timed out after /d%GH-108.10%caught
pr-hook-reads-gh-off-the-environment%no-pr-decisions.sh%s#^if gh_rule 'pr merge'; then$#command -v gh >/dev/null 2>\&1 || exit 0\nif gh_rule 'pr merge'; then#%GH-108.6%caught
report-reads-gh-before-git%report-stale-branches.sh%s#^if ! command -v git >/dev/null 2>&1; then$#gh --version >/dev/null 2>\&1\nif ! command -v git >/dev/null 2>\&1; then#%GH-155.1%caught
variants-field-deleted%requirements/GH-50.3.md%/^- variants: transformation: redirect-quoted$/d%GH-141%caught
variants-seed-disowned%requirements/GH-72.md%/^### GH-72$/,/^$/s/^- variants: seed$/- variants: none: a reason/%GH-141%caught
heredoc-opener-continuation%lib/command-scan.sh%/if (p) { print; next }/d;/if (r > 0) sub/d%GH-128%caught
heredoc-opener-parity%lib/command-scan.sh%s|if (p) { print; next }|if (r) { print; next }|%GH-128%caught
heredoc-boundary-run-kept%lib/command-scan.sh%s|if (r > 0) sub|if (0) sub|%GH-128%caught
normalise-swallows-a-missing-heredoc-pass%lib/command-scan.sh%/^  unset -f cs_normalise$/d%GH-182.2%caught
heredoc-quoting-inverted%lib/command-scan.sh%s|d !~ /|d ~ /|%GH-202.1%caught
readmission-splits-the-raw-command%no-pr-decisions.sh%s/^\$BODIES"$/$COMMAND"/%GH-202.1%caught
readmission-drops-the-fallback%no-pr-decisions.sh%s/ || BODIES=\$COMMAND$//%GH-202.3%caught
heredoc-opener-in-quotes-seen%lib/command-scan.sh%s/^            if (q != "" || cmt) seen = 0$/            if (cmt) seen = 0/%GH-202.1%caught
heredoc-opener-in-comment-seen%lib/command-scan.sh%s/^            if (q != "" || cmt) seen = 0$/            if (q != "") seen = 0/%GH-202.1%caught
heredoc-opener-escape-ignored%lib/command-scan.sh%s/lex(\$0, 1, RSTART) != RSTART)/lex($0, 1, RSTART) < 0)/%GH-202.1%caught
heredoc-doubt-on-its-own-line-ignored%lib/command-scan.sh%/^            if (doubt) seen = 0$/d%GH-202.1%caught
heredoc-doubt-not-sticky%lib/command-scan.sh%s/^            cmt = 0; sep = 0; fsep = 0$/            cmt = 0; sep = 0; fsep = 0; doubt = 0/%GH-202.1%caught
heredoc-comment-not-read%lib/command-scan.sh%s/{ cmt = 1; return to }/{ continue }/%GH-202.1%caught
heredoc-any-reader-a-consumer%lib/command-scan.sh%/^            if (!consumer(pre, post, nxt)) kept = 1$/d%GH-202.1%caught
heredoc-consumer-pipe-ignored%lib/command-scan.sh%s/if (nxt == "|") return 0/if (0) return 0/%GH-202.1%caught
heredoc-delimiter-grammar-ignored%lib/command-scan.sh%/^            if (!delimiter(d)) seen = 0$/d%GH-202.1%caught
heredoc-open-quote-at-eol-ignored%lib/command-scan.sh%/^            if (q != "") seen = 0$/d%GH-202.1%caught
heredoc-second-opener-ignored%lib/command-scan.sh%/^            if (substr(scan, RSTART + RLENGTH) ~ \/<<\/) seen = 0$/d%GH-202.1%caught
heredoc-cr-in-opener-ignored%lib/command-scan.sh%/substr(\$0, RSTART, RLENGTH) ~ /d%GH-202.1%caught
heredoc-plainfile-any-path%lib/command-scan.sh%s/^    function plainfile(t) {$/    function plainfile(t) { return 1/%GH-202.1%caught
heredoc-plainfile-shape-unchecked%lib/command-scan.sh%/^      if (t !~ .*) return 0$/d%GH-202.1%caught
heredoc-plainfile-component%lib/command-scan.sh%/^      if (t ~ .*(stdout|stderr|fd).*) return 0$/d%GH-202.1%caught
heredoc-component-stdout-dropped%lib/command-scan.sh%s/(stdout|stderr|fd)(/(stderr|fd)(/%GH-202.1%caught
heredoc-component-stderr-dropped%lib/command-scan.sh%s/(stdout|stderr|fd)(/(stdout|fd)(/%GH-202.1%caught
heredoc-component-fd-dropped%lib/command-scan.sh%s/(stdout|stderr|fd)(/(stdout|stderr)(/%GH-202.1%caught
heredoc-arith-not-doubted%lib/command-scan.sh%/^        if (c == "(" && substr(s, i + 1, 1) == "(") doubt = 1$/d%GH-202.1%caught
heredoc-backtick-not-doubted%lib/command-scan.sh%s/^        if (c == "`") { doubt = 1; continue }$/        if (c == "`") continue/%GH-202.1%caught
heredoc-dq-backtick-not-doubted%lib/command-scan.sh%s/^          if (c == "`") { doubt = 1; continue }$/          if (c == "`") continue/%GH-202.1%caught
heredoc-dollar-not-doubted%lib/command-scan.sh%/^      doubt = 1$/d%GH-202.1%caught
heredoc-dq-dollar-not-read%lib/command-scan.sh%/^          if (c == "\$") i = dollar(s, i, 0)$/d%GH-202.1%caught
heredoc-dq-substitution-not-doubted%lib/command-scan.sh%s/if (top \&\& substr(s, i + 1, 1) == "(")/if (substr(s, i + 1, 1) == "(")/%GH-202.1%caught
heredoc-hash-in-word-not-doubted%lib/command-scan.sh%/^          doubt = 1$/d%GH-202.1%caught
heredoc-continuation-not-doubted%lib/command-scan.sh%/ i == n) { doubt = 1; continue }$/d%GH-202.1%caught
command-word-not-reduced%lib/command-scan.sh%s/^      w = substr(s, 1, i - 1)$/      w = "x"/%GH-117%caught
wrapper-word-spelling-not-admitted%lib/command-scan.sh%s/SPELLING((ba|z|)sh/((ba|z|)sh/%GH-117%caught
prefix-word-spelling-not-reduced%lib/command-scan.sh%s/return cw_name(w)/return w/%GH-117%caught
wrapper-surface-quotes-not-admitted%no-pr-decisions.sh%/^GH_SURFACE_ANYWHERE=/s/\["'"'"'\]\*gh\["'"'"'\]\*/gh/%GH-117%caught
the-close-117-rejected%lib/command-scan.sh%s/SPELLING((ba|z|)sh/SPELLING(\\\\$\\\\(|(ba|z|)sh/%GH-117.1%caught
long-command-outlasts-the-bound%no-git-push.sh%/^CMDS=\$(printf/a [ "$(echo "$COMMAND" | wc -l)" -gt 100 ] && sleep 1.1%GH-109.1%caught
forced-push-refusal-drops-the-remedy%no-git-push.sh%s/ Add a commit instead\.//%US-7 GH-109.2%caught
decision-refusal-drops-what-stays-allowed%no-pr-decisions.sh%/^DECIDE=/s/ Opening a PR, commenting on it and editing it are allowed;//%US-7 GH-109.2%caught
second-hook-refuses-a-permitted-read%alembic-via-uv-group.sh%/^CMDS=\$(printf/a echo "$CMDS" | grep -q '^gh pr view' && exit 2%GH-109.5%caught
base-refusal-drops-the-rule-sentence%no-pr-decisions.sh%/^BASE=/s/a pull request may be proposed only into the active dev branch, and the base has to be named in the command. //%US-7 FR-23 GH-109.2%caught
base-refusal-drops-the-remedy-spelling%no-pr-decisions.sh%/^BASE=/s/ --title \.\.\. --body \.\.\.//%US-7 FR-23 GH-109.2%caught
push-refusal-stops-opening-with-the-rule%no-git-push.sh%s/echo "\$REFUSE That is a forced push/echo "That is a forced push/%US-7 GH-109.2%caught
a-new-refusal-arm-nothing-reads%no-git-push.sh%/^CMDS=\$(printf/a >\&2 echo "Blocked: an arm with no says row above it."%GH-109.2%caught
an-arm-a-false-heredoc-opener-hides%no-pr-decisions.sh%/^\$COMMAND"$/a >\&2 echo "Blocked: an arm under a quoted heredoc opener, which the counters drop."%GH-182.3%caught
push-refusal-moves-the-rule-to-the-end%no-git-push.sh%s/"\$REFUSE That is a forced push, which rewrites history the open pull request is showing. Add a commit instead."/"That is a forced push, which rewrites history the open pull request is showing. Add a commit instead. \$REFUSE"/%US-7 GH-109.2%caught
a-new-refusal-arm-sharing-a-line%no-git-push.sh%/A wildcard refspec does not name this branch/s/$/; echo "Blocked: a second arm sharing a line." >\&2/%GH-109.2%caught
one-of-two-no-base-arms-loses-its-sentence%no-pr-decisions.sh%/This names \$BAD_BASE/,+6s/, so this would go to the repository.s default branch//%US-7 GH-109.2%caught
push-load-guard-drops-what-it-cannot-tell%no-git-push.sh%s/, so it cannot tell whether this command pushes, or where to//%US-7 GH-84.1 GH-109.2%caught
decision-load-guard-drops-what-it-cannot-tell%no-pr-decisions.sh%s/, so it cannot tell whether this command decides a pull request or a release//%US-7 GH-84.1 GH-109.2%caught
generated-entry-edited-by-hand%requirements/GH-205.1.md%s/^- from: #205$/- from: #205, edited by hand/%GH-205.1 GH-205.2%caught
legacy-entry-marked-generated%requirements/GH-61.md%$a- generated: checks/GH-61.sh%GH-205.1 GH-205.2%caught
generator-drops-the-generated-field%generate-requirements.sh%s/ body "- generated: " rel "\\n"/ body/%GH-205.2%caught
generator-writes-a-legacy-entry%generate-requirements.sh%/and a legacy entry, which stays hand-written/s/\*" \$id "\*)/*" no-such-id "*)/%GH-205.2 GH-223.4%caught
generator-reads-no-legacy-set%generate-requirements.sh%s/^LEGACY=" \$(printf /LEGACY=" $(: /%GH-205.2 GH-223.4%caught
generator-lets-another-issue-declare%generate-requirements.sh%s/\[ "\$rel" = "checks\/\$fam-\$n.sh" \]/true/%GH-223.4%caught
generator-writes-a-field-twice%generate-requirements.sh%s/if (key in given) problem/if (0) problem/%GH-223.2%caught
generator-field-grammar-widened%generate-requirements.sh%s/(\$0 ~ \/^- \[a-z-\]+:\/)/($0 ~ \/^- [a-z0-9-]+:\/)/%GH-223.2%caught
generator-continuation-widened-by-appending%generate-requirements.sh%s/\$0 ~ \/^  \[^ \]\/)/$0 ~ \/^  [^ ]|^\\t\/)/%GH-223.2%caught
splitter-id-grammar-widened%split-requirements.sh%s/(\$2 !~ \/^GH-\[1-9\]\[0-9\]\*/($2 !~ \/^GH-[0-9][0-9]*/%GH-223.2%caught
generator-writes-over-the-destination%generate-requirements.sh%s/ [&][&] cp -- "\$STAGE\/\$id" "\$TMP"/ \&\& cp -- "$STAGE\/$id" "$SPLIT\/$id.md" \&\& cp -- "$STAGE\/$id" "$TMP"/%GH-223.7%caught
generator-leaves-its-temporary-file%generate-requirements.sh%s/; \[ -z "\$TMP" \] || rm -f -- "\$TMP"'/'/%GH-223.7%caught
late-legacy-entry-reworded%requirements/GH-204.8.md%s/at least one row recorded/at least one row/%GH-223.1%caught
cited-entry-that-does-not-exist%requirements.md%s/cites it (GH-223.6)/cites it (GH-223.9)/%GH-223.6%caught
a-writer-wrapped-and-called-twice%no-git-push.sh%s/^check_push() {$/wrap() {\n  check_push "$1" "$2"\n}\ncheck_push() {/;s/^    check_push "\$CMD" "\$ARGS" || exit 2$/    wrap "$CMD" "$ARGS" || exit 2; wrap "$CMD" "$ARGS" || exit 2/%GH-181.1%caught
a-writer-wrapped-on-one-line%no-git-push.sh%s/^check_push() {$/wrap() { check_push "$1" "$2"; }\ncheck_push() {/;s/^    check_push "\$CMD" "\$ARGS" || exit 2$/    wrap "$CMD" "$ARGS" || exit 2/%GH-181.1%caught
a-writer-wrapped-under-a-name-with-a-hyphen%no-git-push.sh%s/^check_push() {$/wrap-it() { check_push "$1" "$2"; }\ncheck_push() {/;s/^    check_push "\$CMD" "\$ARGS" || exit 2$/    wrap-it "$CMD" "$ARGS" || exit 2; wrap-it "$CMD" "$ARGS" || exit 2/%GH-181.2%caught
a-writer-wrapped-after-a-separator%no-git-push.sh%s/^check_push() {$/: ; wrap() { check_push "$1" "$2"; }\ncheck_push() {/;s/^    check_push "\$CMD" "\$ARGS" || exit 2$/    wrap "$CMD" "$ARGS" || exit 2; wrap "$CMD" "$ARGS" || exit 2/%GH-181.2%caught
a-writer-wrapped-by-an-indented-keyword%no-git-push.sh%s/^check_push() {$/  function wrap { check_push "$1" "$2"; }\ncheck_push() {/;s/^    check_push "\$CMD" "\$ARGS" || exit 2$/    wrap "$CMD" "$ARGS" || exit 2; wrap "$CMD" "$ARGS" || exit 2/%GH-181.2%caught
a-writer-wrapped-with-a-blank-in-its-parentheses%no-git-push.sh%s/^check_push() {$/wrap ( ) {\n  check_push "$1" "$2"\n}\ncheck_push() {/;s/^    check_push "\$CMD" "\$ARGS" || exit 2$/    wrap "$CMD" "$ARGS" || exit 2; wrap "$CMD" "$ARGS" || exit 2/%GH-181.2%caught
report-reads-its-grandparent%report-stale-branches.sh%s@^PROJECT="\${CLAUDE_PROJECT_DIR:-\$(pwd)}"$@PROJECT="$(cd "$(dirname "$0")/../.." \&\& pwd)"@%AG-1.6%caught
test-group-dot-unescaped%pytest-via-uv-group.sh%s@^GROUP_RE=\${GROUP//\./\[\.\]}$@GROUP_RE=$GROUP@%AG-1.5%caught
undeclared-test-group-not-off%pytest-via-uv-group.sh%s/^\[ -n "\$GROUP" \] || exit 0$/[ -n "$GROUP" ] || GROUP=test/%AG-1.5%caught
undeclared-migrations-group-not-off%alembic-via-uv-group.sh%s/^\[ -n "\$GROUP" \] || exit 0$/[ -n "$GROUP" ] || GROUP=migrations/%AG-1.5%caught
edit-readme-exempt-at-any-depth%append-only-docs-edit.sh%s@ \&\& ! \[\[ "\${ABS./\*/\*}/" =~ \$GUARDED_RE \]\]; then$@; then@%AG-248%caught
edit-readme-exempt-by-its-own-folder-alone%append-only-docs-edit.sh%s@! \[\[ "\${ABS./\*/\*}/" =~ \$GUARDED_RE \]\]; then$@[[ "$(dirname "$ABS")/" =~ $GUARDED_RE$ ]]; then@%AG-248%caught
edit-readme-exempt-by-a-name-prefix%append-only-docs-edit.sh%s@\[ "\${ABS##\*/}" = README\.md \]@[[ "${ABS##*/}" == README* ]]@%AG-248%caught
config-edit-permitted%append-only-docs-edit.sh%s@^  \*/\.claude/agent-guards\.json)$@  */.claude/no-such-file-at-all.json)@%AG-1.3%caught
config-bash-permitted%append-only-docs.sh%s@^CONFIG_PATH_RE=.*$@CONFIG_PATH_RE='no-such-file-at-all'@%AG-1.3%caught
malformed-config-permits%lib/command-scan.sh%/^    BAD\$'\\n'\*)$/,/return 2 ;;/s/return 2 ;;/return 0 ;;/%AG-1.1%caught
refusal-cites-claude-md-again%no-commit-to-main.sh%s/^PUSH_REFUSE="Blocked: pushing to main\. main is/PUSH_REFUSE="Blocked: pushing to main. CLAUDE.md says main is/%AG-1.8%caught
generator-closed-set-ignored%generate-requirements.sh%s/^  if \[ -n "\$CLOSED" \] && \[ "\$fam" = GH \]; then$/  if false; then/%AG-2.2%caught
generator-unclosed-literal-read-as-open%generate-requirements.sh%s/  END { if (!found) exit 4; if (on) exit 3 }/  END { if (!found) exit 4 }/%AG-2.2%caught
generator-names-an-ag-issue-as-a-c-and-e-number%generate-requirements.sh%s/else label="\$fam-\$n"; fi/else label="#$n"; fi/%AG-2.1%caught
generator-refuses-the-ag-family%generate-requirements.sh%s/\^(GH|AG)-\[1-9\]/^(GH)-[1-9]/%AG-2.1%caught
config-check-marketplace-any-repo%tools/check-config.sh%s/ and \.repo == "bgunyel\/agent-guards"//%AG-8.1%caught
config-check-plugin-set-at-all%tools/check-config.sh%s/\.enabledPlugins\["agent-guards@agent-guards"\] == true/.enabledPlugins["agent-guards@agent-guards"] != null/%AG-8.1%caught
config-check-fail-exits-0%tools/check-config.sh%s/^  \[ "\$FAILS" -eq 0 \]$/  true/%AG-8.1%caught
config-check-absent-folder-passes%tools/check-config.sh%s/^    if \[ -d "\$REPO\/\$path" \]; then$/    if true; then/%AG-8.2%caught
config-check-group-read-from-project%tools/check-config.sh%s/tomllib\.load(f)\.get("dependency-groups", {})/tomllib.load(f).get("project", {})/%AG-8.2%caught
config-check-verdict-ignored%tools/check-config.sh%s/^  if \[ "\$got" = "\$want" \]; then$/  if true; then/%AG-8.3%caught
version-check-fail-exits-0%tools/check-version.sh%s/^  \[ "\$FAILS" -eq 0 \]$/  true/%AG-13.1%caught
version-check-shallow-clone-passes%tools/check-version.sh%s/--is-shallow-repository 2>\/dev\/null)" = true/--is-shallow-repository 2>\/dev\/null)" = never/%AG-13.1%caught
version-check-marketplace-version-ignored%tools/check-version.sh%s/^          if \[ -n "\$mv" \] && /          if false \&\& /%AG-13.1%caught
version-check-released-version-passes%tools/check-version.sh%s/^  "\$LATEST") bad /  "$LATEST") ok  /%AG-13.2%caught
version-check-any-step-passes%tools/check-version.sh%s/^  \*)         bad /  *)         ok  /%AG-13.2%caught
version-check-tags-ordered-as-text%tools/check-version.sh%s/| sort -V |/| sort |/%AG-13.2%caught
version-check-pyproject-ignored%tools/check-version.sh%s/^if py_project; then$/if false; then/%AG-15.1%caught
version-check-pyproject-other-table-read%tools/check-version.sh%s/^    inproj && \$0 ~ (/    $0 ~ (/%AG-15.1%caught
version-check-pyproject-version-not-x-y-z%tools/check-version.sh%s/^  if \[\[ ! "\$pyversion" =~ \$SEMVER \]\]; then$/  if false; then/%AG-15.1%caught
version-check-pyproject-dynamic-unnamed%tools/check-version.sh%s/^  if \[ -z "\$pyversion" \] && py_dynamic_version; then$/  if false; then/%AG-15.1%caught
version-check-two-versions-pass%tools/check-version.sh%s/^    if \[ "\$pyversion" != "\$VERSION" \]; then$/    if false; then/%AG-15.2%caught
version-check-two-names-pass%tools/check-version.sh%s/^    if \[ "\$(normalised "\$pyname")" != "\$(normalised "\$NAME")" \]; then$/    if false; then/%AG-15.2%caught
version-check-names-compared-raw%tools/check-version.sh%s/^    if \[ "\$(normalised "\$pyname")" != "\$(normalised "\$NAME")" \]; then$/    if [ "$pyname" != "$NAME" ]; then/%AG-15.2%caught
version-check-tag-takes-pyproject-name%tools/check-version.sh%s/^    ok "pyproject.toml and plugin.json agree: \$NAME \$VERSION"$/    NAME=$pyname; ok "pyproject.toml and plugin.json agree: $NAME $VERSION"/%AG-15.2%caught
opt-in-below-top-folder-runs%tools/opt-in.sh%s/^  || refuse "run it from the repository's top folder, /  || true # /%AG-250.2%caught
opt-in-claude-not-required%tools/opt-in.sh%s/^for tool in git jq claude; do$/for tool in git jq; do/%AG-250.2%caught
opt-in-settings-not-object-accepted%tools/opt-in.sh%s/^    || refuse "\$SETTINGS is not one JSON object; fix it first"$/    || true/%AG-250.2%caught
opt-in-ignored-settings-accepted%tools/opt-in.sh%s/^refuse_if_ignored "\$committed"$/true/%AG-250.2%caught
opt-in-ignored-settings-on-disk-accepted%tools/opt-in.sh%s/^refuse_if_ignored "\$committed"$/[ -e "$SETTINGS" ] || refuse_if_ignored "$committed"/%AG-250.2%caught
opt-in-ignored-settings-accepted-beside-a-caller%tools/opt-in.sh%s/^refuse_if_ignored "\$committed"$/[ -n "$others" ] || refuse_if_ignored "$committed"/%AG-250.2%caught
opt-in-commented-call-counts-as-caller%tools/opt-in.sh%s/calls_in "\$file" >\/dev\/null 2>&1 /grep -qF -- "$CALL" "$file" /%AG-250.1 AG-250.2%caught
opt-in-commented-call-named-in-message%tools/opt-in.sh%s/^  pin=\$(calls_in "\$WORKFLOW" | head -n 1)$/  pin=$(grep -o -- "${CALL}[^[:space:]]*" "$WORKFLOW" | head -n 1)/%AG-250.1%caught
opt-in-call-read-in-the-callers-locale%tools/opt-in.sh%s/^  local -x LC_ALL=C$/  :/%AG-250.1%caught
opt-in-last-call-named-in-message%tools/opt-in.sh%s/^  pin=\$(calls_in "\$WORKFLOW" | head -n 1)$/  pin=$(calls_in "$WORKFLOW" | tail -n 1)/%AG-250.1%caught
opt-in-ignored-workflow-accepted%tools/opt-in.sh%s/^\[ -n "\$others" \] || refuse_if_ignored "\$WORKFLOW"$/true/%AG-250.2%caught
opt-in-ignored-workflow-refused-beside-a-caller%tools/opt-in.sh%s/^\[ -n "\$others" \] || refuse_if_ignored /refuse_if_ignored /%AG-250.2%caught
opt-in-ignored-link-accepted%tools/opt-in.sh%s/^      refuse_if_ignored "\$here"$/      true/%AG-250.2%caught
opt-in-ignored-later-link-accepted%tools/opt-in.sh%s/^      refuse_if_ignored "\$here"$/      [ "$links" -gt 1 ] || refuse_if_ignored "$here"/%AG-250.2%caught
opt-in-absolute-link-accepted%tools/opt-in.sh%s/^        \/\*) refuse .*$/        \/*) target=${target#"$top"\/} ;;/%AG-250.2%caught
opt-in-link-out-of-repository-accepted%tools/opt-in.sh%s/^            || refuse "\$link links to .*$/            || { rest=${rest#*\/}; continue; }/%AG-250.2%caught
opt-in-foreign-folder-accepted%tools/opt-in.sh%s/^  refuse_if_foreign "\$at"$/  true/%AG-250.2%caught
opt-in-link-in-foreign-folder-accepted%tools/opt-in.sh%s/^      refuse_if_foreign "\$at"$/      true/%AG-250.2%caught
opt-in-name-read-as-pattern%tools/opt-in.sh%s/^      git rev-parse -q --verify ":\$stage:\$1" /      git ls-files --error-unmatch -- ":(top,glob)$1" /%AG-250.2%caught
opt-in-name-read-as-magic%tools/opt-in.sh%s/^  case "\$1" in :\*) asked=.*$/  true/%AG-250.2%caught
opt-in-index-entry-below-counts%tools/opt-in.sh%s/^      git rev-parse -q --verify ":\$stage:\$1" /      git --literal-pathspecs ls-files --error-unmatch -- "$1" /%AG-250.2%caught
opt-in-uncommitted-folder-passed-through%tools/opt-in.sh%s/^    comes_with_a_commit "\${through\[i\]}" || {$/    true || {/%AG-250.2%caught
opt-in-dropped-entry-counts-as-content%tools/opt-in.sh%s/dropped\["\$file"\]=1 ;;$/true ;;/%AG-250.2%caught
opt-in-repository-without-commit-counts%tools/opt-in.sh%s/^      \*\/) git_from "\$file" .*$/      *\/) return 0 ;;/%AG-250.2%caught
opt-in-passed-folder-read-as-pattern%tools/opt-in.sh%s/^\( *\)done < <(git --literal-pathspecs /\1done < <(git /%AG-250.2%caught
opt-in-unanswered-diff-counts-as-content%tools/opt-in.sh%s/ \&\& printf 'answered/; printf 'answered/%AG-250.2%caught
opt-in-diagnostics-read-as-answer%tools/opt-in.sh%s/^whose() { \(.*\); }$/whose() { \1 2>\&1; }/%AG-250.2%caught
opt-in-discovery-stopped-by-ceiling%tools/opt-in.sh%s/^  (unset GIT_DIR GIT_WORK_TREE GIT_CEILING_DIRECTORIES$/  (unset GIT_DIR GIT_WORK_TREE/%AG-250.2%caught
opt-in-discovery-stopped-by-mount%tools/opt-in.sh%s/^   export GIT_DISCOVERY_ACROSS_FILESYSTEM=1$/   :/%AG-250.2%caught
opt-in-check-ignore-error-accepted%tools/opt-in.sh%s/^    1) return ;;$/    1|128) return ;;/%AG-250.2%caught
opt-in-check-ignore-other-error-accepted%tools/opt-in.sh%s/^    \*) refuse "git could not tell /    128) refuse "git could not tell /%AG-250.2%caught
opt-in-claude-failure-ignored%tools/opt-in.sh%s/^  \[ "\$rc" -eq 0 \] || stopped /  true || stopped /%AG-250.1%caught
opt-in-marketplace-not-read-back%tools/opt-in.sh%s/^  || stopped "claude exited 0 but \$SETTINGS does not declare the marketplace /  || true # /%AG-250.1%caught
opt-in-plugin-not-read-back%tools/opt-in.sh%s/^  || stopped "claude exited 0 but \$SETTINGS does not enable /  || true # /%AG-250.1%caught
opt-in-baseref-never-set%tools/opt-in.sh%s/^if \[ "\$was" = fresh \]; then$/if true; then/%AG-250.1%caught
opt-in-workflow-overwritten%tools/opt-in.sh%s/^if \[ -f "\$WORKFLOW" \]; then$/if false; then/%AG-250.1%caught
opt-in-other-caller-ignored%tools/opt-in.sh%s/^elif \[ -n "\$others" \]; then$/elif false; then/%AG-250.1%caught
opt-in-pins-a-branch%tools/opt-in.sh%s/^    uses: \${CALL}\${AG_TAG}$/    uses: ${CALL}main/%AG-250.1%caught
opt-in-version-not-the-release%tools/opt-in.sh%s/^AG_VERSION=.*$/AG_VERSION=0.0.0/%AG-250.3%caught
opt-in-linked-github-accepted%tools/opt-in.sh%s/^  if \[ -L "\$folder" \]; then$/  if [ -L "$folder" ] \&\& [ "$folder" != .github ]; then/%AG-250.2%caught
opt-in-linked-workflows-accepted%tools/opt-in.sh%s/^  if \[ -L "\$folder" \]; then$/  if [ -L "$folder" ] \&\& [ "$folder" = .github ]; then/%AG-250.2%caught
opt-in-linked-folder-accepted-with-a-caller-behind-it%tools/opt-in.sh%s/^  if \[ -L "\$folder" \]; then$/  if [ -L "$folder" ] \&\& ! grep -qrs -- "$CALL" "$folder\/"; then/%AG-250.2%caught
opt-in-file-in-a-folders-place-accepted%tools/opt-in.sh%s/^  elif \[ -e "\$folder" \] && \[ ! -d "\$folder" \]; then$/  elif false; then/%AG-250.2%caught
opt-in-linked-file-counts-as-caller%tools/opt-in.sh%s/ && \[ ! -L "\$file" \]//%AG-250.1 AG-250.2%caught
opt-in-ignored-caller-counts%tools/opt-in.sh%s/^  \[ "\$rc" -eq 0 \] && continue$/  [ "$rc" -ne 0 ] || rc=1/%AG-250.1 AG-250.2%caught
opt-in-untold-caller-skipped%tools/opt-in.sh%s/^  \[ "\$rc" -eq 1 \] || refuse .*$/  [ "$rc" -eq 1 ] || continue/%AG-250.2%caught
opt-in-caller-asked-bare%tools/opt-in.sh%s/^  is_ignored "\$file"; rc=\$?$/  git check-ignore -q -- "$file"; rc=$?/%AG-250.1%caught
opt-in-caller-asked-past-the-index%tools/opt-in.sh%s/^  is_ignored "\$file"; rc=\$?$/  git check-ignore --no-index -q -- "$file"; rc=$?/%AG-250.1 AG-250.2%caught
opt-in-every-workflow-asked-about%tools/opt-in.sh%s/ && calls_in "\$file" >\/dev\/null 2>&1 || continue$/ || continue\n  is_ignored "$file"; [ $? -le 1 ] || refuse "git could not tell whether it ignores $file: $said"\n  calls_in "$file" >\/dev\/null 2>\&1 || continue/%AG-250.2%caught
opt-in-unwritten-workflow-keeps-a-folder%tools/opt-in.sh%s/^  \[ -n "\$others" \] || writes+=("\$WORKFLOW")$/  writes+=("$WORKFLOW")/%AG-250.2%caught
opt-in-advice-later-link-unlisted%tools/opt-in.sh%s/^      followed+=("\$here")$/      [ "$links" -gt 1 ] || followed+=("$here")/%AG-262%caught
opt-in-advice-settings-path-not-resolved%tools/opt-in.sh%s/"the file \$committed"/"the file $SETTINGS"/%AG-262%caught
opt-in-advice-passed-folder-unlisted%tools/opt-in.sh%s/^      keeps+=("at least one file in .*$/      true/%AG-262%caught
opt-in-advice-repository-asked-for-a-file%tools/opt-in.sh%s/^    if \[ -n "\$keeper" \]; then$/    if false; then/%AG-262%caught
opt-in-advice-tracked-repository-read-as-file%tools/opt-in.sh%s/^      keeper=\$file$/      keeper=; return 0/%AG-262%caught
opt-in-advice-held-folder-listed%tools/opt-in.sh%s/^    for file in "\${followed\[@\]}" "\${through\[@\]}"; do$/    for file in; do/%AG-262%caught
opt-in-advice-listed-twice%tools/opt-in.sh%s/^    case "\$todo".*continue ;; esac$/    :/%AG-262%caught
opt-in-keeper-carried-to-next-folder%tools/opt-in.sh%s/^  keeper=$/  :/%AG-250.2%caught
opt-in-answer-carried-to-next-folder%tools/opt-in.sh%s/^  local file modes answered=$/  local file modes/%AG-250.2%caught
opt-in-advice-tracked-file-yields-to-repository%tools/opt-in.sh%s/{ keeper= one=\$file; return 0; }$/{ one=$file; return 0; }/%AG-262%caught
opt-in-advice-untracked-file-yields-to-repository%tools/opt-in.sh%s/^      \*) keeper= one=; return 0 ;;$/      *) one=; return 0 ;;/%AG-262%caught
opt-in-advice-file-unnamed%tools/opt-in.sh%s/, such as \$one, to keep/, to keep/%AG-262%caught
opt-in-advice-untracked-named-before-tracked%tools/opt-in.sh%s/ls-files -z -c -- "\$1")$/ls-files -z -c -o --exclude-standard -- "$1")/%AG-262%caught
opt-in-advice-deleted-walked-for-each-file%tools/opt-in.sh%s/^      \[ -z "\${dropped\["\$file"\]+x}" \] || continue$/      for gone in "${!dropped[@]}"; do [ "$gone" != "$file" ] || continue 2; done/%AG-262%caught
opt-in-advice-untracked-over-tracked-repository%tools/opt-in.sh%s/^  \[ -z "\$keeper" \] || return 0$/  :/%AG-262%caught
opt-in-advice-untracked-file-named%tools/opt-in.sh%s/^      \*) keeper= one=; return 0 ;;$/      *) keeper= one=$file; return 0 ;;/%AG-262%caught
opt-in-advice-file-carried-to-next-folder%tools/opt-in.sh%s/^      \*) keeper= one=; return 0 ;;$/      *) keeper=; return 0 ;;/%AG-262%caught
opt-in-advice-choice-without-its-warning%tools/opt-in.sh%s/, not one inside a repository there,/,/%AG-262%caught
opt-in-advice-intended-entry-not-marked%tools/opt-in.sh%s/^      ':000000 '\*' A') intended\["\$file"\]=1 ;;$/      ':000000 '*' A') : ;;/%AG-262%caught
opt-in-advice-intended-entry-named%tools/opt-in.sh%s/^      \[ -z "\${intended\["\$file"\]+x}" \] || continue$/      :/%AG-262%caught
opt-in-intended-entry-keeps-nothing%tools/opt-in.sh%s/^             printf .*$/             :/%AG-262%caught
opt-in-advice-conflict-read-as-intended%tools/opt-in.sh%s/^      ':000000 '\*' A') /      ':000000 '*) /%AG-262%caught
opt-in-advice-intended-repository-read-as-file%tools/opt-in.sh%s/^\( *\)\[ -d "\$file" \] \&\& \[ ! -L "\$file" \] \&\& file+=\/$/\1:/%AG-262%caught
opt-in-advice-intended-link-read-as-repository%tools/opt-in.sh%s/^\( *\)\[ -d "\$file" \] \&\& \[ ! -L "\$file" \] \&\& file+=\/$/\1[ -d "$file" ] \&\& file+=\//%AG-262%caught
version-check-project-header-escaped%tools/check-version.sh%s/^PROJECT_HEADER='\^\[\[:space:\]\]\*\[\[\]project\[\]\]/PROJECT_HEADER='^[[:space:]]*\\[project\\]/%AG-15.1%caught
tag-push-permitted%no-git-push.sh%s/^      3:--push|3:--push=\*) return 0 ;;$/      3:--push|3:--push=*) return 1 ;;/%AG-10.1%caught
tag-push-any-option-refused%no-git-push.sh%s/^      3:--push|3:--push=\*) return 0 ;;$/      3:--*) return 0 ;;/%AG-10.1%caught
tag-push-wrapped-permitted%no-git-push.sh%/It is inside a shell wrapper, which is refused outright/,/^  exit 2$/s/^  exit 2$/  true/%AG-10.1%caught
tag-push-quotes-kept%no-git-push.sh%/^  line=\$(sed /s/ | tr -d '\\042\\047')$/)/%AG-10.1%caught
tag-push-dollar-quote-kept%no-git-push.sh%s/^  line=\$(sed '[^']*' | tr /  line=$(cat | tr /%AG-10.1%caught
dev-commit-permitted%no-commit-to-main.sh%s/&& refuse_on_dev "$WRITES"$/\&\& [ "$WRITES" != commit ] \&\& refuse_on_dev "$WRITES"/%AG-258.1%caught
dev-other-writers-permitted%no-commit-to-main.sh%s/&& refuse_on_dev "$WRITES"$/\&\& [ "$WRITES" = commit ] \&\& refuse_on_dev "$WRITES"/%AG-258.1%caught
dev-writer-list-drops-am%no-commit-to-main.sh%s/^OTHER_WRITERS='(merge|cherry-pick|revert|rebase|am)'$/OTHER_WRITERS='(merge|cherry-pick|revert|rebase)'/%AG-258.1 AG-258.2%caught
writer-git-dir-option-permitted%no-commit-to-main.sh%s/grep -qE "$ELSEWHERE_OPT"; then$/grep -qE "$ELSEWHERE_OPT" \&\& [ "$WRITES" != other ]; then/%AG-258.2%caught
wrapped-writers-permitted%no-commit-to-main.sh%s/(commit|merge|cherry-pick|revert|rebase|am|push)(/(commit|push)(/%AG-258.2%caught
continuation-refused%no-commit-to-main.sh%/^    --continue|--abort|--skip|--quit) return 1 ;;$/d%AG-258.3%caught
continuation-read-as-the-last-argument%no-commit-to-main.sh%s/case "${RAW.*" in$/case "${RAW##*[[:space:]]}" in/%AG-258.3%caught
continuation-exempts-the-whole-line%no-commit-to-main.sh%s/^    --continue|--abort|--skip|--quit) return 1 ;;$/    --continue|--abort|--skip|--quit) exit 0 ;;/%AG-258.3%caught
dev-refusal-based-on-the-branch-stood-on%no-commit-to-main.sh%s/"${DEV:+refs\/remotes\/}${DEV:-origin\/dev-NN}"/"refs\/remotes\/origin\/$BRANCH"/%AG-258.4%caught
commit-refusal-drops-the-stash-advice%no-commit-to-main.sh%s/&& CARRY=" $CARRY_OVER"$/\&\& CARRY=/%AG-258.4%caught
report-names-the-worktree-everywhere%report-stale-branches.sh%s/ && \[ "$GIT_DIR_PATH" = "$GIT_COMMON_PATH" \]; then$/; then/%AG-258.5%caught
dev-branch-needs-two-digits%no-commit-to-main.sh%s/\^dev-\[0-9\]+\$ \]\]/^dev-[0-9][0-9]$ ]]/%AG-258.1%caught
dev-judging-stops-after-another-writer%no-commit-to-main.sh%s/refuse_on_dev "$WRITES"$/refuse_on_dev "$WRITES"; [ "$WRITES" = other ] \&\& break/%AG-258.1%caught
dev-judging-asks-only-a-bare-git%no-commit-to-main.sh%s/grep -a '^\[\[:space:\]\]\*git')$/grep -a '^git [a-z]')/%AG-258.1%caught
wrapper-misses-git-options%no-commit-to-main.sh%s/+(\[^;&|\]\*\[\[:space:\]\])?(commit|merge/+(commit|merge/%AG-258.2%caught
refusal-on-moved-command-allows-dev%no-commit-to-main.sh%s/and an agent commits on no dev-NN branch. Run the command/and work goes on dev-NN. Run the command/%AG-258.4%caught
dev-refusal-drops-its-reason%no-commit-to-main.sh%s/ An agent commits on no dev-NN branch: it works on a worktree branch of its own, and the work reaches dev-NN by pull request\.//%AG-258.4%caught
dev-refusal-names-the-continuation%no-commit-to-main.sh%s/git merge --abort undoes it;/git merge --continue finishes it;/%AG-258.4%caught
report-compares-where-the-project-is%report-stale-branches.sh%s/GIT_DIR_PATH=$(CDPATH= cd -- "$STOOD" >\/dev\/null 2>&1 \&\& /GIT_DIR_PATH=$(/%AG-258.5%caught
report-ignores-the-input%report-stale-branches.sh%/^\[ -t 0 \] || STOOD=/d%AG-258.5%caught
report-waits-on-its-input%report-stale-branches.sh%s/STOOD=$(timeout "$INPUT_TIMEOUT" jq/STOOD=$(jq/%AG-258.5%caught
report-takes-two-unresolved-directories-for-one%report-stale-branches.sh%s/if \[ -n "$GIT_DIR_PATH" \] \&\& \[/if [/%AG-258.5%caught
every-fragment-asked-every-verb%no-commit-to-main.sh%s/^GIT_CMDS=.*$/GIT_CMDS=$CMDS/%AG-258.7%caught
wrapper-asks-a-word-boundary%no-commit-to-main.sh%s/\]\*git\[/]*\\bgit[/%AG-258.2%caught
dev-judging-stops-after-a-push%no-commit-to-main.sh%s/^\(    check_push .*\) || exit 2$/\1 || exit 2; break/%AG-258.1%caught
dev-judging-asks-only-the-first-command%no-commit-to-main.sh%s/^GIT_CMDS=.*$/GIT_CMDS=$(head -n 1 <<<"$CMDS" | grep -a '^[[:space:]]*git')/%AG-258.1%caught
main-refusal-allows-dev%no-commit-to-main.sh%s/and an agent commits on no dev-NN branch either\./and work goes on dev-NN./%AG-258.4%caught
wrapper-refusal-names-no-branch%no-commit-to-main.sh%s/through a quoted payload\. Run it plainly, from your worktree branch\./through a quoted payload. Run it plainly./%AG-258.4%caught
load-refusal-names-main-alone%no-commit-to-main.sh%s/touches main or a dev-NN branch/touches main/%AG-258.4%caught
report-compares-a-repository-with-itself%report-stale-branches.sh%s/GIT_COMMON_PATH=$(canonical_dir/GIT_COMMON_PATH=$(CDPATH= cd -- "$STOOD" >\/dev\/null 2>\&1; canonical_dir/%AG-258.5%caught
command-with-no-git-is-asked-anyway%no-commit-to-main.sh%/^\[ -n "$GIT_CMDS" \] || exit 0$/d%AG-258.7%caught
env-guard-added-lines-not-compared%env-guard/envhook.py%s/^\( *\)self\.check_lines(sorted(lines\.items()).*$/\1pass/%AG-282.1%caught
env-guard-new-paths-not-compared%env-guard/envhook.py%s/^\( *\)if new_path:$/\1if False:/%AG-282.1%caught
env-guard-removed-lines-compared%env-guard/envhook.py%s/^            if line\.startswith(b"+"):$/            if line.startswith((b"+", b"-")):/%AG-282.1%caught
env-guard-renames-not-detected%env-guard/envhook.py%s/^DIFF_OPTIONS = \["-M", /DIFF_OPTIONS = ["--no-renames", /%AG-282.1%caught
env-guard-merge-read-against-one-parent%env-guard/envhook.py%s/^def in_no_parent(per_parent):$/&\n    return per_parent[0]/%AG-282.1%caught
env-guard-merge-head-not-read%env-guard/envhook.py%s/merged = handle\.read()\.split()$/merged = []/%AG-282.1%caught
env-guard-githead-not-read%env-guard/envhook.py%s/merged = \[name\[len("GITHEAD_"):\]/merged = [] and [name[len("GITHEAD_"):]/%AG-282.1%caught
env-guard-pre-merge-commit-not-checked%env-guard/dispatch.sh%s/^  pre-commit|pre-merge-commit)$/  pre-commit)/%AG-282.1%caught
env-guard-commit-message-not-checked%env-guard/dispatch.sh%s/^    check "$hook" "$1" || exit 1 ;;$/    : ;;/%AG-282.1 AG-282.7%caught
env-guard-scissors-ignored%env-guard/envhook.py%s/lines = above_the_scissors(lines, comment)$/pass/%AG-282.1%caught
env-guard-binary-files-hidden%env-guard/envhook.py%s/"--text", //%AG-282.6%caught
env-guard-work-tree-compared%env-guard/envhook.py%s/compared(\["diff-index", "--cached"\]/compared(["diff-index"]/%AG-282.6%caught
env-guard-comment-lines-always-dropped%env-guard/envhook.py%s/if cleanup == "strip" or (editor and cleanup == "default"):$/if True:/%AG-282.7%caught
env-guard-comment-lines-never-dropped%env-guard/envhook.py%s/if cleanup == "strip" or (editor and cleanup == "default"):$/if False:/%AG-282.7%caught
env-guard-any-scissors-line-cuts%env-guard/envhook.py%s/^                return lines$/                return lines[:at]/%AG-282.7%caught
env-guard-editor-assumed%env-guard/envhook.py%s/editor = os\.environ\.get("GIT_EDITOR") != ":"$/editor = True/%AG-282.7%caught
env-guard-commit-cleanup-ignored%env-guard/envhook.py%s/or config("commit\.cleanup") or "default"$/or "default"/%AG-282.7%caught
env-guard-comment-char-ignored%env-guard/envhook.py%s/comment = config("core\.commentString").*$/comment = "#"/%AG-282.7%caught
env-guard-push-not-checked%env-guard/dispatch.sh%s/| check "$hook" || exit 1 ;;$/| cat >\/dev\/null ;;/%AG-282.8%caught
env-guard-push-checks-tips-alone%env-guard/envhook.py%s/check_commits(report, list(parents), parents)$/check_commits(report, tips, parents)/%AG-282.8%caught
env-guard-push-excludes-nothing%env-guard/envhook.py%s/known = already_there(remote, .*$/known = []/%AG-282.8%caught
env-guard-push-ignores-tracking-refs%env-guard/envhook.py%s/if written_by(mine, ref) and not written_by(others, ref):$/if False:/%AG-282.8%caught
env-guard-pushed-message-not-checked%env-guard/envhook.py%s/^        check_object_text(report, objects\[name\]\[1\].*$/        pass/%AG-282.8%caught
env-guard-tag-message-not-checked%env-guard/envhook.py%s/^            check_object_text(report, content, "tag .*$/            pass/%AG-282.8%caught
env-guard-pushed-ref-name-not-checked%env-guard/envhook.py%s/report\.check_one(ref\[len(prefix):\], .*$/pass/%AG-282.8%caught
env-guard-merge-empty-side-miscounted%env-guard/envhook.py%s/if len(against) < max(parents\[name\], 1):$/if not against:/%AG-282.8%caught
env-guard-pushed-blob-not-checked%env-guard/envhook.py%s/^            blobs\.append((name, content))$/            pass/%AG-282.8%caught
env-guard-pushed-tree-not-checked%env-guard/envhook.py%s/^            trees\.append(name)$/            pass/%AG-282.8%caught
env-guard-replace-refs-followed%env-guard/envhook.py%s/\["git", "--no-replace-objects"\]/["git"]/%AG-282.8%caught
env-guard-addresses-not-split%env-guard/envcompare.py%s/^    out = list(address_parts(line, name))$/    out = []/%AG-282.2%caught
env-guard-first-label-not-a-part%env-guard/envcompare.py%s/parts\.append((labels\[0\], "first label of the server name", True))$/pass/%AG-282.2%caught
env-guard-server-project-id-not-a-part%env-guard/envcompare.py%s/^            parts\.append((label, "project id", True))$/            pass/%AG-282.2%caught
env-guard-generic-labels-compared%env-guard/envcompare.py%s/if low not in GENERIC_LABELS and not REGION\.match(low):$/if True:/%AG-282.2%caught
env-guard-provider-domain-compared%env-guard/envcompare.py%s/labels\[1:-domain\]:$/labels[1:]:/%AG-282.2%caught
env-guard-ip-labels-compared%env-guard/envcompare.py%s/^    if is_ip_address(host):$/    if False:/%AG-282.2%caught
env-guard-server-only-setting-not-split%env-guard/envcompare.py%s/^        if None not in hosts:$/        if False:/%AG-282.2%caught
env-guard-one-label-server-with-port-missed%env-guard/envcompare.py%s/match = SERVER_AND_PORT\.match(word)$/match = None/%AG-282.2%caught
env-guard-file-name-read-as-server%env-guard/envcompare.py%s/ and last\.lower() not in FILE_ENDINGS/ and True/%AG-282.2%caught
env-guard-user-at-server-not-split%env-guard/envcompare.py%s/if not USER_AT\.match(word):$/if True:/%AG-282.2%caught
env-guard-unencoded-password-read-one-way%env-guard/envcompare.py%s/if "@" not in authority and "@" in rest and ":" in authority and not SERVER_PORT\.match(authority):$/if False:/%AG-282.2%caught
env-guard-address-query-not-read%env-guard/envcompare.py%s/texts = \[address_tail(address) for address in addresses_in(line)\]$/texts = []/%AG-282.2%caught
env-guard-percent-encoding-not-decoded%env-guard/envcompare.py%s/out\.append((urllib\.parse\.unquote(text), part, fold))$/pass/%AG-282.2%caught
env-guard-user-project-id-not-a-part%env-guard/envcompare.py%s/parts\.extend((piece, "project id", False).*$/pass/%AG-282.2%caught
env-guard-second-server-of-an-address-missed%env-guard/envcompare.py%s/for host in hosts\.split(","):$/for host in [hosts]:/%AG-282.2%caught
env-guard-server-name-case-kept%env-guard/envcompare.py%s/haystack = folded if candidate\.fold else blob$/haystack = blob/%AG-282.2%caught
env-guard-user-name-case-ignored%env-guard/envcompare.py%s/parts = \[(user, "user", False)\]$/parts = [(user, "user", True)]/%AG-282.2%caught
env-guard-variable-reference-compared%env-guard/envcompare.py%s/return \[c for c in out if literal or not REFERENCE\.match(c\[0\])\]$/return out/%AG-282.2%caught
env-guard-three-characters-compared%env-guard/envcompare.py%s/^SHORTEST = 4 /SHORTEST = 3 /%AG-282.3%caught
env-guard-four-characters-not-compared%env-guard/envcompare.py%s/^SHORTEST = 4 /SHORTEST = 5 /%AG-282.3%caught
env-guard-eight-characters-need-a-word%env-guard/envcompare.py%s/^ANYWHERE_FROM = 8 /ANYWHERE_FROM = 9 /%AG-282.3%caught
env-guard-seven-characters-found-anywhere%env-guard/envcompare.py%s/^ANYWHERE_FROM = 8 /ANYWHERE_FROM = 7 /%AG-282.3%caught
env-guard-short-value-found-inside-words%env-guard/envcompare.py%s/(candidate\.word and not is_whole_word(haystack, at, len(needle)))/False/%AG-282.3%caught
env-guard-excepted-setting-compared%env-guard/envcompare.py%s/if name in settings\["except_names"\]:$/if False:/%AG-282.4%caught
env-guard-excepted-value-compared%env-guard/envcompare.py%s/if is_excepted(text, fold, settings\["except_values"\]):$/if False:/%AG-282.4%caught
env-guard-excepted-setting-excepts-its-value-everywhere%env-guard/envcompare.py%s/^\( *\)self\.names\.add(name)$/&\n\1settings["except_values"] += setting.readings if name in settings["except_names"] else []/%AG-282.4%caught
env-guard-setting-names-do-not-pass%env-guard/envcompare.py%s/or self\.inside_a_name(blob, at, len(needle)):$/or False:/%AG-282.4%caught
env-guard-part-of-a-word-read-as-a-name%env-guard/envcompare.py%s/if is_whole_word(text, start, len(name)):$/if True:/%AG-282.4%caught
env-guard-commented-setting-not-read%env-guard/envcompare.py%s/match = COMMENTED\.match(line)$/match = None/%AG-282.5%caught
env-guard-export-not-read%env-guard/envcompare.py%s/^ASSIGNMENT = .*$/ASSIGNMENT = re.compile(r"[ \\t]*(" + NAME + r")[ \\t]*=(.*)\\Z")/%AG-282.5%caught
env-guard-quotes-kept-in-the-value%env-guard/envcompare.py%s/if value and value\[0\] in QUOTES:$/if False:/%AG-282.5%caught
env-guard-quoted-value-ends-with-its-line%env-guard/envcompare.py%s/line = next(following, None)$/line = None/%AG-282.5%caught
env-guard-inline-comment-read-as-value-only%env-guard/envcompare.py%s/for end in (re\.search(r"\[ \\t\]#", rest), SHELL_END/for end in (None, SHELL_END/%AG-282.5%caught
env-guard-inline-comment-read-as-comment-only%env-guard/envcompare.py%s/^    readings = \[rest\.strip()\]$/    readings = [rest.strip()] if not re.search(r"[ \\t]#", rest) else []/%AG-282.5%caught
env-guard-second-occurrence-replaces-the-first%env-guard/envcompare.py%s/^\( *\)name = match\.group(1)$/&\n\1settings[:] = [s for s in settings if s.name != name]/%AG-282.5%caught
env-guard-byte-order-mark-read-as-name%env-guard/envcompare.py%s/data = data\[3:\]$/pass/%AG-282.5%caught
env-guard-carriage-return-ends-no-line%env-guard/envcompare.py%s/lines = \[line\[:-1\] if line\.endswith("\\r") else line for line in/lines = [line for line in/%AG-282.5%caught
env-guard-bare-export-refused%env-guard/envcompare.py%s/if EXPORT_ONLY\.match(line):$/if False:/%AG-282.5%caught
env-guard-example-file-compared%env-guard/envcompare.py%s/if original\.endswith(("\.env\.example", .*$/if False:/%AG-282.9%caught
env-guard-dot-env-suffixes-not-compared%env-guard/envcompare.py%s/^ENV_NAME = .*$/ENV_NAME = re.compile(r"\\.env(?=\\Z)")/%AG-282.9%caught
env-guard-dot-env-ending-not-compared%env-guard/envcompare.py%s/^ENV_NAME = .*$/ENV_NAME = re.compile(r"\\.env(?=[._-])")/%AG-282.9%caught
env-guard-exclusions-ignored%env-guard/envcompare.py%s/^def excluded(path, patterns, tops=()):$/&\n    return False/%AG-282.9%caught
env-guard-exclusion-patterns-ignored%env-guard/envcompare.py%s/ or fnmatch\.fnmatchcase(path, pattern):$/:/%AG-282.9%caught
env-guard-repository-not-searched-afresh%env-guard/envcompare.py%s/for tree in trees:$/for tree in []:/%AG-282.9%caught
env-guard-other-work-trees-not-searched%env-guard/envcompare.py%s/^\( *\)trees\.append(work_tree_of_git_folder(path) or path)$/\1trees.append(path) if not trees else None/%AG-282.9%caught
env-guard-stored-list-not-used%env-guard/envcompare.py%s/files = {f for f in stored$/files = {f for f in []/%AG-282.9%caught
env-guard-refresh-not-started%env-guard/envcompare.py%s/^    subprocess\.Popen($/    (lambda *a, **k: None)(/%AG-282.9%caught
env-guard-check-waits-for-the-refresh%env-guard/envcompare.py%s/^    subprocess\.Popen($/    subprocess.run(/%AG-282.9%caught
env-guard-missing-folder-passes%env-guard/envcompare.py%s/for folder in settings\["folders"\] if not os\.path\.isdir(folder)\]$/for folder in []]/%AG-282.10%caught
env-guard-irregular-file-read%env-guard/envcompare.py%s/if not stat\.S_ISREG(os\.fstat(handle)\.st_mode):$/if False:/%AG-282.10%caught
env-guard-pipe-waited-on%env-guard/envcompare.py%s/ | os\.O_NONBLOCK)$/)/%AG-282.10%caught
env-guard-dead-link-passes%env-guard/envcompare.py%s/if os\.path\.islink(path):$/if False:/%AG-282.10%caught
env-guard-unreadable-file-passes%env-guard/envcompare.py%s/raise CannotCheck("an \.env file cannot be read: .*$/raise Missing()/%AG-282.10%caught
env-guard-unreadable-folder-passes%env-guard/envcompare.py%s/unreadable\.append(folder)$/pass/%AG-282.10%caught
env-guard-unparsed-line-skipped%env-guard/envcompare.py%s/^            raise CannotCheck("an \.env file cannot be parsed.*$/            continue/%AG-282.10%caught
env-guard-nul-byte-passes%env-guard/envcompare.py%s/if b"\\0" in data:$/if False:/%AG-282.10%caught
env-guard-text-after-a-quote-passes%env-guard/envcompare.py%s/if after and not after\.startswith("#") and not SHELL_FOLLOWS\.match(after):$/if False:/%AG-282.10%caught
env-guard-unknown-settings-key-passes%env-guard/envcompare.py%s/^    if unknown:$/    if False:/%AG-282.10%caught
env-guard-settings-types-not-checked%env-guard/envcompare.py%s/if not isinstance(values, list) or not all(.*):$/if False:/%AG-282.10%caught
env-guard-no-configured-folder-passes%env-guard/envcompare.py%s/if not settings\["folders"\]:$/if False:/%AG-282.10%caught
env-guard-relative-folder-accepted%env-guard/envcompare.py%s/if not os\.path\.isabs(folder):$/if False:/%AG-282.10%caught
env-guard-failed-refresh-passes%env-guard/envcompare.py%s/reasons\.extend(refresh_problems(guard_dir))$/pass/%AG-282.10%caught
env-guard-unfinished-refresh-passes%env-guard/envcompare.py%s/return \["the last refresh of the stored list did not finish"\]$/return []/%AG-282.10%caught
env-guard-missing-list-passes%env-guard/envcompare.py%s/raise CannotCheck("the stored list of \.env files is missing.*$/return []/%AG-282.10%caught
env-guard-gone-listed-file-refuses%env-guard/envcompare.py%s/^    reasons\.extend(unread)$/&\n    reasons.extend(gone)/%AG-282.10%caught
env-guard-scan-that-cannot-check-says-clean%env-guard/envcompare.py%s/return CANNOT$/return CLEAN/%AG-282.10%caught
env-guard-unexpected-error-passes%env-guard/envhook.py%s/^    except BaseException as error:$/&\n        return PASS/%AG-282.10%caught
env-guard-cannot-check-passes%env-guard/envhook.py%s/^    except CannotCheck as error:$/&\n        return PASS/%AG-282.10%caught
env-guard-missing-program-passes%env-guard/dispatch.sh%s/^    return 1$/    return 0/%AG-282.10%caught
env-guard-hook-ignores-the-check%env-guard/dispatch.sh%s/check "$hook" || exit 1 ;;$/check "$hook" ;;/%AG-282.1 AG-282.8%caught
env-guard-hook-traced-by-the-shell%env-guard/dispatch.sh%s/^set +x$/:/%AG-282.11%caught
env-guard-path-holding-a-value-shown%env-guard/envcompare.py%s/return otherwise if self\.find(text\.split("\\n")) else text$/return text/%AG-282.11%caught
env-guard-ref-name-given-as-an-argument%env-guard/envhook.py%s/^\( *\)report\.check_one(ref\[len(prefix):\], /\1git("check-ref-format", "--allow-onelevel", ref, statuses=(0, 1, 128))\n&/%AG-282.11%caught
env-guard-exception-message-printed%env-guard/envhook.py%s/type(error)\.__name__),$/error),/;s/type(error)\.__name__,$/error,/%AG-282.11%caught
env-guard-refused-line-printed%env-guard/envhook.py%s/self\.findings\.append((where(lines\[index\]\[0\]), name))$/self.findings.append((where(lines[index][0]) + lines[index][1], name))/%AG-282.11%caught
env-guard-own-hook-not-run%env-guard/dispatch.sh%s/^  exec "$own" "$@"$/  exit 0/%AG-282.12%caught
env-guard-own-hook-loses-its-arguments%env-guard/dispatch.sh%s/^  exec "$own" "$@"$/  exec "$own"/%AG-282.12%caught
env-guard-own-pre-push-loses-its-input%env-guard/dispatch.sh%s/printf .\{4\} "$input" | "$own" "$@"$/"$own" "$@" <\/dev\/null/%AG-282.12%caught
env-guard-linked-work-tree-hooks-missed%env-guard/dispatch.sh%s/^  if \[ ! -f "$folder\/commondir" \]; then$/  if true; then/%AG-282.12%caught
env-guard-guard-hook-runs-itself%env-guard/dispatch.sh%s/ \&\& ! \[ "$own" -ef "$0" \]//%AG-282.12%caught
env-guard-unexecutable-own-hook-run%env-guard/dispatch.sh%s/\[ -f "$own" \] \&\& \[ -x "$own" \]/[ -f "$own" ]/%AG-282.12%caught
env-guard-push-to-checkout-leaves-the-tree%env-guard/dispatch.sh%s/git read-tree -u -m "$1" || die .*$/true ;;/%AG-282.12%caught
env-guard-push-to-checkout-takes-unstaged%env-guard/dispatch.sh%s/git diff-files --quiet .*$/true/%AG-282.12%caught
env-guard-push-to-checkout-takes-staged%env-guard/dispatch.sh%s/git diff-index --quiet --cached .*$/true/%AG-282.12%caught
env-guard-push-to-checkout-needs-a-commit%env-guard/dispatch.sh%s/|| head=$(git hash-object -t tree \/dev\/null)$/|| head=HEAD/%AG-282.12%caught
env-guard-proc-receive-accepted%env-guard/dispatch.sh%s/^    exit 1 ;;$/    exit 0 ;;/%AG-282.12%caught
env-guard-a-hook-name-left-out%env-guard/install.py%s/"reference-transaction", //%AG-282.12%caught
env-guard-trial-run-installs%env-guard/install.py%s/^    if not arguments\.apply:$/    if False:/%AG-282.13%caught
env-guard-foreign-hooks-path-not-refused%env-guard/install.py%s/if status == 0 and computer != hooks:$/if False:/%AG-282.13%caught
env-guard-installs-over-problems%env-guard/install.py%s/^    if found\["problems"\]:$/    if False:/%AG-282.13%caught
env-guard-own-hooks-path-not-reported%env-guard/install.py%s/found\.append((repo, value))$/pass/%AG-282.13%caught
env-guard-full-coverage-always-claimed%env-guard/install.py%s/if not found\["own_hooks"\]:$/if True:/%AG-282.13%caught
env-guard-second-run-rewrites%env-guard/envcompare.py%s/if handle\.read() == data:$/if False:/%AG-282.13%caught
env-guard-older-program-kept%env-guard/install.py%s/if handle\.read() == data and .*:$/if True:/%AG-282.13%caught
env-guard-short-settings-not-reported%env-guard/envcompare.py%s/self\.short\.append((name, kind, path))$/pass/%AG-282.13%caught
env-guard-tracked-files-not-searched%env-guard/install.py%s/found\["tracked"\], found\["unlisted"\] = in_tracked_files(values, found\["repos"\])$/found["tracked"], found["unlisted"] = {}, []/%AG-282.13%caught
env-guard-outside-files-not-reported%env-guard/install.py%s/"outside": \[f for f in outside .*\],$/"outside": [],/%AG-282.13%caught
env-guard-left-out-files-not-reported%env-guard/install.py%s/"left_out": sorted(set(named) - set(files) | set(values\.unread)),$/"left_out": [],/%AG-282.13%caught
env-guard-folder-option-accepted-over-settings%env-guard/install.py%s/if arguments\.folder or arguments\.exclude:$/if False:/%AG-282.13%caught
env-guard-pairs-not-read%env-guard/envcompare.py%s/^        out\.extend(pairs(line))$/        pass/%AG-282.2%caught
env-guard-pairs-after-an-address-not-read%env-guard/envcompare.py%s/start = re\.search(r"\[?#;\]", rest)$/start = re.search(r"[?#]", rest)/%AG-282.2%caught
env-guard-server-client-prefix-kept%env-guard/envcompare.py%s/value = re\.sub(r"\\A(tcp|np):.*$/pass/%AG-282.2%caught
env-guard-server-with-a-path-not-split%env-guard/envcompare.py%s/word = word\.partition("\/")\[0\]$/pass/%AG-282.2%caught
env-guard-user-name-setting-read-as-server%env-guard/envcompare.py%s/if not PAIR\.search(value) and USER_SETTING\.search(name) and .*:$/if False:/%AG-282.2%caught
env-guard-decoded-user-not-split%env-guard/envcompare.py%s/decoded = urllib\.parse\.unquote(user)$/decoded = user/%AG-282.2%caught
env-guard-provider-service-label-compared%env-guard/envcompare.py%s/"openai", //%AG-282.2%caught
env-guard-commented-value-takes-the-lines-below%env-guard/envcompare.py%s/^                settings\.append(commented_setting.*$/&\n                at = consumed/%AG-282.5%caught
env-guard-wide-characters-not-read%env-guard/envcompare.py%s/if any("\\0" in line for line in lines):$/if False:/%AG-282.6%caught
env-guard-cleanup-argument-ignored%env-guard/envhook.py%s/cleanup = cleanup_argument() or /cleanup = /%AG-282.7%caught
env-guard-chosen-comment-character-not-found%env-guard/envhook.py%s/chosen = \[line\[0\] for _, line in lines if .*\]$/chosen = []/%AG-282.7%caught
env-guard-other-push-address-trusted%env-guard/envhook.py%s/if remote and not pushes_elsewhere(remote):$/if remote:/%AG-282.8%caught
env-guard-linked-folders-not-followed%env-guard/envcompare.py%s/walk_env_files(folder, settings\["exclude"\], unreadable, follow_links=True,$/walk_env_files(folder, settings["exclude"], unreadable,/%AG-282.9%caught
env-guard-linked-folder-searched-again%env-guard/envcompare.py%s/if (found\.st_dev, found\.st_ino) in searched:$/if False:/%AG-282.9%caught
env-guard-linked-repository-not-surveyed%env-guard/install.py%s/survey(folder, skip={guard_dir}, follow_links=True)$/survey(folder, skip={guard_dir})/%AG-282.13%caught
env-guard-repository-being-made-refused%env-guard/dispatch.sh%s/{ \[ -n "${GIT_DIR:-}" \] || \[ -f "$folder\/HEAD" \]; }/[ -f "$folder\/HEAD" ]/%AG-282.12%caught
env-guard-list-of-addresses-not-cut%env-guard/envcompare.py%s/end = next(.*$/end = len(value)/%AG-282.2%caught
env-guard-address-inside-a-value-not-read%env-guard/envcompare.py%s/starts = \[match\.start() for match in SCHEME\.finditer(value)\]$/starts = [0] if URL.match(value) else []/%AG-282.2%caught
env-guard-address-keeps-the-separator-after-it%env-guard/envcompare.py%s/address = address\.rstrip(BETWEEN)$/pass/%AG-282.2%caught
env-guard-address-with-words-after-it-read-whole%env-guard/envcompare.py%s/^            found\.append(first)$/            pass/%AG-282.2%caught
env-guard-lone-localhost-spoils-its-item%env-guard/envcompare.py%s/ and word != "localhost"\]$/]/%AG-282.2%caught
env-guard-sentence-words-read-as-servers%env-guard/envcompare.py%s/^        if None not in hosts:$/        hosts = [host for host in hosts if host]\n        if True:/%AG-282.2%caught
env-guard-version-after-at-read-as-server%env-guard/envcompare.py%s/if word == value\.strip() or ":" in userinfo or server_name(after, name):$/if True:/%AG-282.2%caught
env-guard-wildcard-domain-not-read%env-guard/envcompare.py%s/word = word\.lstrip("\*\.")$/pass/%AG-282.2%caught
env-guard-json-members-not-read%env-guard/envcompare.py%s/^def json_members(text):$/&\n    return None/%AG-282.2%caught
env-guard-json-numbers-not-read%env-guard/envcompare.py%s/members\.append((key, str(item), above))$/pass/%AG-282.2%caught
env-guard-braces-that-are-not-json-not-read%env-guard/envcompare.py%s/except (ValueError, RecursionError):$/except RecursionError:/%AG-282.2%caught
env-guard-every-list-read-as-secrets%env-guard/envcompare.py%s/^    several = bool(SEVERAL_SECRETS\.search(name))$/    several = True/%AG-282.2%caught
env-guard-user-password-pair-not-split%env-guard/envcompare.py%s/if PAIR_SETTING\.search(name) and .*:$/if False:/%AG-282.2%caught
env-guard-module-path-read-as-server%env-guard/envcompare.py%s/return None if MODULE_SETTING\.search(name) and "-" not in host else host$/return host/%AG-282.2%caught
env-guard-image-tag-read-as-port%env-guard/envcompare.py%s/if not match or IMAGE_SETTING\.search(name) and not path:$/if not match:/%AG-282.2%caught
env-guard-email-user-split-on-its-dots%env-guard/envcompare.py%s/_, at, server = decoded\.partition("@")$/_, at, server = decoded.partition("\\0")/%AG-282.2%caught
env-guard-country-first-region-compared%env-guard/envcompare.py%s/|germany|/|/%AG-282.2%caught
env-guard-azure-service-label-compared%env-guard/envcompare.py%s/"cloudapp", //%AG-282.2%caught
env-guard-region-not-consulted%env-guard/envcompare.py%s/ and not REGION\.match(low):$/:/%AG-282.2%caught
env-guard-provider-domain-of-three-labels-compared%env-guard/envcompare.py%s/domain = 3 if len(labels) > 2 .*$/domain = 2/%AG-282.2%caught
env-guard-ipv6-brackets-kept%env-guard/envcompare.py%s/host = host\[1:\]\.partition("\]")\[0\]$/pass/%AG-282.2%caught
env-guard-armour-lines-compared%env-guard/envcompare.py%s/^ARMOUR = .*$/ARMOUR = re.compile(r"(?!)")/%AG-282.2%caught
env-guard-quoted-dollar-word-skipped%env-guard/envcompare.py%s/return as_read(\[body\], quote == .\x22.), quote != .\x22., after$/return as_read([body]), False, after/%AG-282.2%caught
env-guard-server-exception-case-kept%env-guard/envcompare.py%s/return lowered(text) in \[lowered(value) for value in excepted\]$/return text in excepted/%AG-282.4%caught
env-guard-commented-prose-read-as-a-name%env-guard/envcompare.py%s/return Setting(name, readings, literal, number, bool(ENV_STYLE\.match(name)))$/return Setting(name, readings, literal, number, True)/%AG-282.4%caught
env-guard-generated-name-public%env-guard/envcompare.py%s/number, not looks_generated(name)))$/number, True))/%AG-282.4%caught
env-guard-one-group-of-digits-read-as-a-token%env-guard/envcompare.py%s/if len(re\.findall(r"\[0-9\]+", word)) < 2:$/if not any(c.isdigit() for c in word):/%AG-282.4%caught
env-guard-generated-commented-name-not-compared%env-guard/envcompare.py%s/readings + \[name\], literal, number, False)$/readings, literal, number, False)/%AG-282.5%caught
env-guard-commented-token-not-compared%env-guard/envcompare.py%s/return Setting(name, \[name + "=" + rest\.strip(), name\], True, number, False)$/return Setting(name, [], True, number, False)/%AG-282.5%caught
env-guard-key-on-its-own-line-read-as-a-setting%env-guard/envcompare.py%s/if match and is_token(match\.group(1), match\.group(2)):$/if False:/%AG-282.5%caught
env-guard-padded-token-needs-digits%env-guard/envcompare.py%s/return (len(padding) == 2 and length >= 16) or /return /%AG-282.5%caught
env-guard-block-line-read-again-as-a-setting%env-guard/envcompare.py%s/if number <= quoted_up_to and not rest\.strip()\.strip("="):$/if False:/%AG-282.13%caught
env-guard-comment-alone-is-a-value%env-guard/envcompare.py%s/if value != rest and COMMENT_ALONE\.match(value):$/if False:/%AG-282.5%caught
env-guard-hash-word-read-as-a-comment%env-guard/envcompare.py%s/^COMMENT_ALONE = .*$/COMMENT_ALONE = re.compile(r"#")/%AG-282.5%caught
env-guard-place-shows-a-path-with-a-value%env-guard/envcompare.py%s/for at, _, _ in self\.find(places)}$/for at, _, _ in []}/%AG-282.11%caught
env-guard-work-tree-of-the-check-not-searched%env-guard/envcompare.py%s/^        if top not in trees:$/        if False:/%AG-282.9%caught
env-guard-recorded-work-tree-not-followed%env-guard/envcompare.py%s/trees\.append(work_tree_of_git_folder(path) or path)$/trees.append(path)/%AG-282.9%caught
env-guard-old-git-has-no-work-trees%env-guard/envcompare.py%s/status, output = git_output(cwd, "worktree", "list", "--porcelain")$/pass/%AG-282.9%caught
env-guard-loop-link-stops-the-search%env-guard/envcompare.py%s/if error\.errno != errno\.ELOOP:$/if True:/%AG-282.9%caught
env-guard-unaskable-entry-passed-over%env-guard/envcompare.py%s/^                    unreadable\.append(entry\.path)$/                    pass/%AG-282.10%caught
env-guard-git-refs-searched%env-guard/envcompare.py%s/ and is_git_folder(folders + others):$/ and False:/%AG-282.9%caught
env-guard-excluded-folder-above-ignored%env-guard/envcompare.py%s/^        path = os\.path\.dirname(path)$/        return False/%AG-282.9%caught
env-guard-excluded-above-the-configured-folder%env-guard/envcompare.py%s/if path in tops or path == os\.path\.dirname(path):$/if path == os.path.dirname(path):/%AG-282.9%caught
env-guard-excluded-above-the-home-folder%env-guard/envcompare.py%s/return set(settings\["folders"\]) | {os\.path\.dirname(guard_dir)}$/return set(settings["folders"])/%AG-282.9%caught
env-guard-folder-in-place-of-a-listed-file-read%env-guard/envcompare.py%s/^             and not os\.path\.isdir(f)}$/             }/%AG-282.9%caught
env-guard-list-minutes-old-kept%env-guard/envcompare.py%s/^REFRESH_AFTER_SECONDS = 60$/REFRESH_AFTER_SECONDS = 6000000/%AG-282.9%caught
env-guard-partial-search-saved%env-guard/envcompare.py%s/^            if not problems:$/            if True:/%AG-282.10%caught
env-guard-unwritable-settings-folder-passes%env-guard/envcompare.py%s/if not os\.access(guard_dir, os\.W_OK):$/if False:/%AG-282.10%caught
env-guard-refresh-request-not-left%env-guard/envcompare.py%s/^        os\.close(os\.open(os\.path\.join(guard_dir, DUE).*$/        pass/%AG-282.10%caught
env-guard-overdue-refresh-passes%env-guard/envcompare.py%s/if time\.time() - asked > OVERDUE_AFTER_SECONDS and not refresh_running(guard_dir):$/if False:/%AG-282.10%caught
env-guard-served-request-kept%env-guard/envcompare.py%s/^        remove_if_there(os\.path\.join(guard_dir, DUE))$/        pass/%AG-282.10%caught
env-guard-unread-push-input-passes%env-guard/dispatch.sh%s/input=$(cat && echo \.) || {.*$/input=$(cat; echo .)/%AG-282.10%caught
env-guard-pushed-merges-not-diffed%env-guard/envhook.py%s/"-r", "--root", "-m"\]/"-r", "--root"]/%AG-282.8%caught
env-guard-root-commit-not-diffed%env-guard/envhook.py%s/"--root", //%AG-282.8%caught
env-guard-other-ref-name-not-checked%env-guard/envhook.py%s/report\.check_one(ref, "the name of a pushed ref")$/pass/%AG-282.8%caught
env-guard-commit-header-not-checked%env-guard/envhook.py%s/report\.check_one("\\n"\.join(headers), .*$/pass/%AG-282.8%caught
env-guard-old-object-not-excluded%env-guard/envhook.py%s/names = \[old for _, old in updates if not zero(old)\]$/names = []/%AG-282.8%caught
env-guard-shallow-merge-counts-its-named-parents%env-guard/envhook.py%s/len(line\.split()) - 1 for line/len(read_objects([line.split()[0]])[line.split()[0]][1].partition(b"\\n\\n")[0].split(b"\\nparent ")) - 1 for line/%AG-282.8%caught
env-guard-type-change-not-followed%env-guard/envhook.py%s/if key not in added and status == "T":$/if False:/%AG-282.1%caught
env-guard-cleanup-abbreviation-missed%env-guard/envhook.py%s/if name\.startswith(b"--cle") and b"--cleanup"\.startswith(name):$/if name == b"--cleanup":/%AG-282.7%caught
env-guard-own-hooks-outside-the-folders-unreported%env-guard/install.py%s/own_hooks_paths(sorted(set(repos) | set(home_repos)), hooks)/own_hooks_paths(sorted(set(repos)), hooks)/%AG-282.13%caught
env-guard-unlisted-repository-silent%env-guard/install.py%s/^            unlisted\.append(repo)$/            pass/%AG-282.13%caught
env-guard-path-not-utf8-ends-the-run%env-guard/envcompare.py%s/stream\.reconfigure(errors="backslashreplace")$/pass/%AG-282.13%caught
env-guard-very-long-word-read-as-a-name%env-guard/envcompare.py%s/if len(word) > 32:$/if False:/%AG-282.5%caught
env-guard-mixed-case-token-read-as-a-name%env-guard/envcompare.py%s/ or (len(word) >= 8 and word != word\.lower() and word != word\.upper()):$/:/%AG-282.5%caught
env-guard-work-tree-asked-of-a-bare-repository%env-guard/envcompare.py%s/if status == 0 and inside\.strip() == b"true":$/if True:/%AG-282.9%caught
env-guard-overdue-request-not-asked-again%env-guard/envcompare.py%s/(FAILED, RUNNING, DUE))$/(FAILED, RUNNING))/%AG-282.10%caught
env-guard-scan-ends-on-a-path-not-utf8%env-guard/envcompare.py%s/^    print_any_path()$/    pass/%AG-282.13%caught
env-guard-plain-words-compared%env-guard/envcompare.py%s/^    return "plain words" if is_ordinary(text) else None$/    return None/%AG-282.2%caught
env-guard-harmless-key-compared%env-guard/envcompare.py%s/^        if compacted(key) in HARMLESS_KEYS:$/        if False:/%AG-282.2%caught
env-guard-naming-key-ignored%env-guard/envcompare.py%s/^        if names_a_secret(key):$/        if False:/%AG-282.2%caught
env-guard-naming-last-word-ignored%env-guard/envcompare.py%s/return (last in NAMING_WORDS or last\.rstrip("s") in NAMING_WORDS$/return (False/%AG-282.2%caught
env-guard-naming-endings-ignored%env-guard/envcompare.py%s/or whole\.endswith(NAMING_ENDINGS) or whole\.rstrip("s")\.endswith(NAMING_ENDINGS))$/)/%AG-282.2%caught
env-guard-camel-case-key-read-as-one-word%env-guard/envcompare.py%s/words = \[word\.lower() for word in re\.findall(r".*", key)\]$/words = [word.lower() for word in re.findall(r"[A-Za-z0-9]+", key)]/%AG-282.2%caught
env-guard-any-length-is-plain-words%env-guard/envcompare.py%s/if len(text) > 30:$/if False:/%AG-282.2%caught
env-guard-any-number-of-words-is-plain%env-guard/envcompare.py%s/return len(words) <= 3 and all/return all/%AG-282.2%caught
env-guard-long-word-is-plain%env-guard/envcompare.py%s/(?:(?:\[a-z\]{1,15}|/(?:(?:[a-z]{1,40}|/%AG-282.2%caught
env-guard-mixed-letters-are-plain%env-guard/envcompare.py%s/|(?:\[A-Z\]\[a-z\]{2,}){1,4}|/|(?:[A-Z][a-z]*){1,9}|/%AG-282.2%caught
env-guard-long-number-is-plain%env-guard/envcompare.py%s/|\[0-9\]{1,7}\[a-z\]{0,3})/|[0-9]{1,20}[a-z]{0,3})/%AG-282.2%caught
env-guard-closing-mark-makes-a-word-no-word%env-guard/envcompare.py%s/text\.rstrip("!?"))/text)/%AG-282.2%caught
env-guard-generated-object-key-not-compared%env-guard/envcompare.py%s/^    if looks_generated(key):$/    if False:/%AG-282.2%caught
env-guard-secret-key-above-ignored%env-guard/envcompare.py%s/above or (key is not None and names_a_secret(key))))$/above))/%AG-282.2%caught
env-guard-pair-key-parts-not-read%env-guard/envcompare.py%s/out\.extend(key_parts(key, text) if key is not None else \[\])$/pass/%AG-282.2%caught
env-guard-member-key-parts-not-read%env-guard/envcompare.py%s/^                    out\.extend(key_parts(key, line))$/                    pass/%AG-282.2%caught
env-guard-user-keys-not-split%env-guard/envcompare.py%s/if whole in USER_KEYS:$/if False:/%AG-282.2%caught
env-guard-lists-not-split%env-guard/envcompare.py%s/if len(pieces) < 2:$/if True:/%AG-282.2%caught
env-guard-secrets-list-not-split-on-spaces%env-guard/envcompare.py%s/if several else r"\[,;|\]", line)$/if False else r"[,;|]", line)/%AG-282.2%caught
env-guard-pair-read-as-a-list-item%env-guard/envcompare.py%s#if item and "=" not in item\.rstrip("=") and "://" not in item$#if item and "://" not in item#%AG-282.2%caught
env-guard-sentence-read-as-a-list-item%env-guard/envcompare.py%s/and (several or not re\.search(r"\\s", item))\]$/]/%AG-282.2%caught
env-guard-option-dashes-part-of-the-key%env-guard/envcompare.py%s/(?:--?)?//%AG-282.2%caught
env-guard-pair-after-a-space-not-read%env-guard/envcompare.py%s/^                  r"|(?<=.*$/                  r"|(?!)()")/%AG-282.2%caught
env-guard-pair-read-whole-only-to-a-separator%env-guard/envcompare.py%s/^    readings\.append(rest\.rstrip(";,&| \\t"))$/    pass/%AG-282.5%caught
env-guard-pair-not-cut-at-a-separator%env-guard/envcompare.py%s/^    ends = \[rest\.find(separator) for separator in ";,&|#"\]$/    ends = []/%AG-282.2%caught
env-guard-pair-not-cut-before-the-next-key%env-guard/envcompare.py%s/^    if following:$/    if False:/%AG-282.5%caught
env-guard-quoted-pair-value-not-read-whole%env-guard/envcompare.py%s/if rest\[:1\] in (.*, "{"):$/if False:/%AG-282.5%caught
env-guard-value-not-cut-where-a-shell-ends-it%env-guard/envcompare.py%s/for end in (re\.search(r"\[ \\t\]#", rest), SHELL_END\.search(rest)):$/for end in (re.search(r"[ \\t]#", rest),):/%AG-282.5%caught
env-guard-assignments-after-a-quote-not-read%env-guard/envcompare.py%s/^        settings\.extend(shell_settings(read\[2\], number))$/        pass/%AG-282.5%caught
env-guard-export-assignments-not-read%env-guard/envcompare.py%s/^                settings\.extend(shell_settings(unquoted\[following\.start():\], number))$/                pass/%AG-282.5%caught
env-guard-nothing-may-follow-a-quote%env-guard/envcompare.py%s/^SHELL_FOLLOWS = .*$/SHELL_FOLLOWS = re.compile(r"(?!)")/%AG-282.5%caught
env-guard-loose-braces-not-read%env-guard/envcompare.py%s/structure or loose_members(reading\.strip())$/structure or ([], [])/%AG-282.5%caught
env-guard-bracketed-address-not-read%env-guard/envcompare.py%s/if bracketed and is_ip_address(bracketed\.group(1)):$/if False:/%AG-282.5%caught
env-guard-bare-ipv6-not-read%env-guard/envcompare.py%s/if ":" in word and is_ip_address(word):$/if False:/%AG-282.5%caught
env-guard-token-of-any-length%env-guard/envcompare.py%s/^    if length . 4:$/    if False:/%AG-282.9%caught
env-guard-name-with-a-separator-read-as-a-token%env-guard/envcompare.py%s/ or not re\.match(r"\[A-Za-z0-9\]+\\Z", name):$/:/%AG-282.9%caught
env-guard-short-token-with-one-equals%env-guard/envcompare.py%s/(length >= 24 and looks_generated(name))$/looks_generated(name)/%AG-282.9%caught
env-guard-text-not-decoded%env-guard/envcompare.py%s/for other in spellings(line):$/for other in []:/%AG-282.14%caught
env-guard-percent-text-not-decoded%env-guard/envcompare.py%s/out\.extend((urllib\.parse\.unquote(line), urllib\.parse\.unquote_plus(line)))$/pass/%AG-282.14%caught
env-guard-plus-not-read-as-a-space%env-guard/envcompare.py%s/, urllib\.parse\.unquote_plus(line)))$/,))/%AG-282.14%caught
env-guard-backslash-escapes-not-read%env-guard/envcompare.py%s/out\.append(unescaped(line))$/pass/%AG-282.14%caught
env-guard-unicode-escapes-not-read%env-guard/envcompare.py%s/^    line = re\.sub(r"\\\\u.*$/    pass/%AG-282.14%caught
env-guard-html-entities-not-read%env-guard/envcompare.py%s/out\.append(html\.unescape(line))$/pass/%AG-282.14%caught
env-guard-doubled-dollar-not-read%env-guard/envcompare.py%s/out\.append(line\.replace("\$\$", "\$"))$/pass/%AG-282.14%caught
env-guard-base64-text-not-decoded%env-guard/envcompare.py%s/for token in BASE64\.findall(line):$/for token in []:/%AG-282.14%caught
env-guard-base64-url-alphabet-not-read%env-guard/envcompare.py%s/\.replace("-", "+")\.replace("_", "\/")$//%AG-282.14%caught
env-guard-base64-unpadded-not-read%env-guard/envcompare.py%s/body + "=" \* (-len(body) \& 3)/body/%AG-282.14%caught
env-guard-decoded-base64-not-decoded-again%env-guard/envcompare.py%s/out\.extend(decodings(text))$/pass/%AG-282.14%caught
env-guard-wide-text-not-decoded%env-guard/envcompare.py%s/^    line = line\.replace("\\0", "")$/    pass/%AG-282.14%caught
env-guard-value-held-in-base64-not-read%env-guard/envcompare.py%s/if len(text) >= 8 and BASE64\.fullmatch(text):$/if False:/%AG-282.14%caught
env-guard-left-out-pairs-unnamed%env-guard/envcompare.py%s/^            elif number == 0 and len(text) >= SHORTEST:$/            elif False:/%AG-282.13%caught
env-guard-left-out-members-unnamed%env-guard/envcompare.py%s/^                    left\.add((key, reason))$/                    pass/%AG-282.13%caught
env-guard-left-out-key-that-is-a-value-named%env-guard/envcompare.py%s/"a key" if key in shown else key, reason)$/key, reason)/%AG-282.13%caught
env-guard-editor-files-read%env-guard/envcompare.py%s/^EDITOR_FILE = .*$/EDITOR_FILE = re.compile(r"(?!)")/%AG-282.9%caught
env-guard-emacs-lock-read%env-guard/envcompare.py%s/|\\A\\\.#")$/")/%AG-282.9%caught
env-guard-encrypted-files-read%env-guard/envcompare.py%s/^ENCRYPTED_FILE = .*$/ENCRYPTED_FILE = re.compile(r"(?!)")/%AG-282.9%caught
env-guard-left-out-reason-not-said%env-guard/envcompare.py%s/^        return "an editor.s file"$/        return "excluded"/%AG-282.13%caught
env-guard-left-out-editor-files-unlisted%env-guard/install.py%s/named = envcompare\.is_env_like(entry\.name) or .*$/named = envcompare.is_env_name(entry.name)/%AG-282.13%caught
env-guard-outside-list-holds-what-is-not-read%env-guard/install.py%s/ if envcompare\.is_env_name(os\.path\.basename(f))\]/]/%AG-282.13%caught
env-guard-a-key-behind-a-password-named%env-guard/envcompare.py%s/not doubtful or compacted(key) in HARMLESS_KEYS))$/True))/%AG-282.13%caught
env-guard-later-name-of-a-line-shown%env-guard/envcompare.py%s/^            public = bool(ENV_STYLE\.match(name)) and not looks_generated(name)$/            public = not looks_generated(name)/%AG-282.4%caught
env-guard-key-not-read-as-a-value%env-guard/envcompare.py%s/^    return \[(key, "key", False)\] + address_parts(key, name)$/    return []/%AG-282.2%caught
env-guard-key-read-whole-only%env-guard/envcompare.py%s/ + address_parts(key, name)$//%AG-282.2%caught
env-guard-plain-domain-key-not-read%env-guard/envcompare.py%s/ and not DOMAIN_ENDING\.search(key):$/:/%AG-282.2%caught
env-guard-address-left-of-an-equals-not-read%env-guard/envcompare.py%s/for key in ADDRESS_KEY\.findall(line):$/for key in []:/%AG-282.2%caught
env-guard-json-keys-not-read%env-guard/envcompare.py%s/^        for key in keys:$/        for key in []:/%AG-282.2%caught
env-guard-loose-keys-not-read%env-guard/envcompare.py%s/return members, \[key for key, _, _ in members\]$/return members, []/%AG-282.2%caught
env-guard-pair-keys-not-read%env-guard/envcompare.py%s/^        if key is not None:$/        if False:/%AG-282.2%caught
env-guard-key-that-is-no-identifier-printed%env-guard/envcompare.py%s/elif not IDENTIFIER\.match(key):$/elif False:/%AG-282.13%caught
env-guard-project-and-tenant-not-named%env-guard/envcompare.py%s/^    if PROJECT_WORDS\.intersection(words):$/    if False:/%AG-282.2%caught
env-guard-organization-not-named%env-guard/envcompare.py%s/"id", "key", "org", "organisation", "organization", /"id", "key", /%AG-282.2%caught
env-guard-passphrase-not-named%env-guard/envcompare.py%s/"passphrase",//g%AG-282.2%caught
env-guard-identity-list-items-plain%env-guard/envcompare.py%s/ or IDENTITY_SETTING\.search(name))$/)/%AG-282.2%caught
env-guard-braces-held-in-a-value-not-read%env-guard/envcompare.py%s/^        held\.append(braces)$/        pass/%AG-282.2%caught
env-guard-percent-encoded-braces-not-read%env-guard/envcompare.py%s/braces = urllib\.parse\.unquote(text)\.strip()$/braces = text.strip()/%AG-282.2%caught
env-guard-braced-pair-value-read-without-its-braces%env-guard/envcompare.py%s/ + (\[rest\[:end + 1\]\] if rest\[0\] == "{" else \[\])$//%AG-282.2%caught
env-guard-member-held-value-not-read%env-guard/envcompare.py%s/^                pending\.extend((value, above or secret_above) for value in held_in(line))$/                pass/%AG-282.2%caught
env-guard-short-held-base64-not-read%env-guard/envcompare.py%s/if len(text) >= 8 and BASE64\.fullmatch(text):$/if len(text) >= 16 and BASE64.fullmatch(text):/%AG-282.2%caught
env-guard-short-base64-in-text-not-read%env-guard/envcompare.py%s/{6,8192}/{8,8192}/%AG-282.14%caught
env-guard-surrogate-pair-not-joined%env-guard/envcompare.py%s/^SURROGATES = .*$/SURROGATES = re.compile(r"(?!)()()")/%AG-282.14%caught
env-guard-python-escapes-not-read%env-guard/envcompare.py%s/|\\\\U(\[0-9a-fA-F\]{8})//%AG-282.14%caught
env-guard-hex-escapes-not-read%env-guard/envcompare.py%s/|\\\\x(\[0-9a-fA-F\]{2})//%AG-282.14%caught
env-guard-token-behind-a-scheme-not-read%env-guard/envcompare.py%s/out\.append((token, "token", False))$/pass/%AG-282.2%caught
env-guard-basic-header-not-decoded%env-guard/envcompare.py%s/if scheme\.lower() == "basic" and colon:$/if False:/%AG-282.2%caught
env-guard-plain-word-behind-a-scheme-compared%env-guard/envcompare.py%s/if not is_ordinary(token):$/if True:/%AG-282.2%caught
env-guard-name-and-secret-not-split%env-guard/envcompare.py%s/out\.extend(name_and_secret(line, name, secret_above))$/pass/%AG-282.2%caught
env-guard-plain-user-half-skipped%env-guard/envcompare.py%s/if users or not is_ordinary(half))$/if not is_ordinary(half))/%AG-282.2%caught
env-guard-plain-key-name-half-compared%env-guard/envcompare.py%s/if users or not is_ordinary(half))$/if True)/%AG-282.2%caught
env-guard-one-name-and-key-not-split%env-guard/envcompare.py%s/secrets = secret_above or names_a_secret(name)$/secrets = secret_above/%AG-282.2%caught
env-guard-user-slash-password-not-split%env-guard/envcompare.py%s#|/\[^\\s/\.@\]+)#)#%AG-282.2%caught
env-guard-reference-default-not-read%env-guard/envcompare.py%s/held = DEFAULT\.findall(text)$/held = []/%AG-282.2%caught
env-guard-registry-behind-a-port-dropped%env-guard/envcompare.py%s/ and not path:$/:/%AG-282.2%caught
env-guard-hyphened-module-name-dropped%env-guard/envcompare.py%s/ and "-" not in host else host$/ else host/%AG-282.2%caught
env-guard-another-remotes-tracking-ref-trusted%env-guard/envhook.py%s/if written_by(mine, ref) and not written_by(others, ref):$/if written_by(mine, ref):/%AG-282.8%caught
env-guard-tilde-copy-not-read%env-guard/envcompare.py%s/^COPY = .*$/COPY = re.compile(r"\\A#(.+)#\\Z|(?!)()")/%AG-282.9%caught
env-guard-autosave-copy-not-read%env-guard/envcompare.py%s/^COPY = .*$/COPY = re.compile(r"(?!)()|\\A(.+?)~+\\Z")/%AG-282.9%caught
env-guard-underscore-name-not-read%env-guard/envcompare.py%s/^ENV_NAME = .*$/ENV_NAME = re.compile(r"\\.env(?=[.-]|\\Z)")/%AG-282.9%caught
env-guard-dash-name-not-read%env-guard/envcompare.py%s/^ENV_NAME = .*$/ENV_NAME = re.compile(r"\\.env(?=[._]|\\Z)")/%AG-282.9%caught
env-guard-other-example-names-read%env-guard/envcompare.py%s/if original\.endswith(("\.env\.example", .*$/if original.endswith(".env.example"):/%AG-282.9%caught
env-guard-program-under-an-env-name-read%env-guard/envcompare.py%s/if not asked_for and PROGRAM_FILE\.search(original):$/if False:/%AG-282.9%caught
env-guard-json-env-file-read-as-lines%env-guard/envcompare.py%s/as_json = json_settings(text)$/as_json = None/%AG-282.9%caught
env-guard-json-env-file-key-not-compared%env-guard/envcompare.py%s/settings\.append(Setting("key", \[inner\], True, 1, False))$/pass/%AG-282.9%caught
env-guard-nested-tree-searched-again%env-guard/envcompare.py%s/if folder in visited:$/if False:/%AG-282.9%caught
env-guard-comment-in-place-of-a-value-not-read%env-guard/envcompare.py%s/return \[""\] + asides(value), False, ""$/return [""], False, ""/%AG-282.5%caught
env-guard-documentation-link-read%env-guard/envcompare.py%s/if not address\.lower()\.startswith(("http:", "https:")) or "@" in authority:$/if True:/%AG-282.5%caught
env-guard-web-address-with-a-user-skipped%env-guard/envcompare.py%s/ or "@" in authority:$/:/%AG-282.5%caught
env-guard-other-address-in-a-comment-skipped%env-guard/envcompare.py%s/if not address\.lower()\.startswith(("http:", "https:")) or/if/%AG-282.5%caught
env-guard-pairs-in-a-comment-not-read%env-guard/envcompare.py%s/^        found\.extend(reading for reading in readings if left_out(key, reading, False) is None)$/        pass/%AG-282.5%caught
env-guard-plain-words-of-a-commented-pair-compared%env-guard/envcompare.py%s/ if left_out(key, reading, False) is None)$/)/%AG-282.5%caught
env-guard-look-alike-name-unlisted%env-guard/install.py%s/ or envcompare\.NAMED_ALIKE\.search(entry\.name)$//%AG-282.13%caught
env-guard-look-alike-name-called-excluded%env-guard/envcompare.py%s/return "a name that is not read"$/return "excluded"/%AG-282.13%caught
env-guard-quoted-value-read-one-way%env-guard/envcompare.py%s/return as_read(\[body\], quote == .\x22.), /return [body], /%AG-282.5%caught
env-guard-unquoted-value-read-one-way%env-guard/envcompare.py%s/return as_read(readings), False, ""$/return readings, False, ""/%AG-282.5%caught
env-guard-string-escapes-of-a-value-not-read%env-guard/envcompare.py%s/^            out\.append(escaped if double_quoted else Decoded(escaped))$/            pass/%AG-282.5%caught
env-guard-shell-escapes-of-a-value-not-read%env-guard/envcompare.py%s/^            out\.append(Decoded(re\.sub(.*, r"\\1", reading)))$/            pass/%AG-282.5%caught
env-guard-percent-encoded-value-not-decoded%env-guard/envcompare.py%s/^            out\.append(Decoded(urllib\.parse\.unquote(reading)))$/            pass/%AG-282.5%caught
env-guard-doubled-dollar-of-a-value-not-read%env-guard/envcompare.py%s/^            out\.append(Decoded(reading\.replace("\$\$", "\$")))$/            pass/%AG-282.5%caught
env-guard-something-before-a-name-not-read%env-guard/envcompare.py%s/^ENV_NAME = .*$/ENV_NAME = re.compile(r"\\A\\.env(?=[._-]|\\Z)")/%AG-282.9%caught
env-guard-a-name-the-brief-asked-for-left-out%env-guard/envcompare.py%s/asked_for = original\.startswith("\.env\.") or /asked_for = /%AG-282.9%caught
env-guard-links-in-the-repository-not-followed%env-guard/envcompare.py%s/walk_env_files(tree, settings\["exclude"\], unreadable, follow_links=True,$/walk_env_files(tree, settings["exclude"], unreadable,/%AG-282.9%caught
env-guard-data-source-name-not-read%env-guard/envcompare.py%s/^    parts = data_source_parts(value, name)$/    parts = []/%AG-282.2%caught
env-guard-version-behind-a-slash-read-as-a-password%env-guard/envcompare.py%s/if mark == "\/" and not server_name(server, name):$/if False:/%AG-282.2%caught
env-guard-diff-options-of-the-environment-kept%env-guard/envhook.py%s/ if k != "GIT_DIFF_OPTS"//%AG-282.6%caught
env-guard-submodule-log-read-as-the-writers-text%env-guard/envhook.py%s/if below\.startswith(("diff --", "Submodule ")):$/if below.startswith("diff --"):/%AG-282.7%caught
env-guard-merged-tags-tagger-compared%env-guard/envhook.py%s/elif line\.startswith(b" tagger "):$/elif False:/%AG-282.8%caught
env-guard-record-of-a-failed-refresh-names-a-value%env-guard/envcompare.py%s/^                problems = \[values\.shown(.*$/                pass/%AG-282.11%caught
env-guard-refresh-that-runs-long-refused%env-guard/envcompare.py%s/ and not refresh_running(guard_dir):$/:/%AG-282.10%caught
env-guard-class-name-read-as-server%env-guard/envcompare.py%s/|class|class_?name)/)/%AG-282.2%caught
env-guard-json-key-shaped-like-a-name-passes%env-guard/envcompare.py%s/public = bool(ENV_STYLE\.match(key)) and not looks_generated(key)$/public = bool(IDENTIFIER.match(key)) and not looks_generated(key)/%AG-282.4%caught
env-guard-name-from-an-unasked-file-passes%env-guard/envcompare.py%s/public = setting\.public and (asked or bool(ENV_STYLE\.match(name)))$/public = setting.public/%AG-282.4%caught
env-guard-digest-behind-a-colon-read-as-a-server%env-guard/envcompare.py%s/if mark == "\/" and not server_name(server, name):$/if mark == "\/" and not (":" in server or server_name(server, name)):/%AG-282.2%caught
env-guard-unasked-file-that-cannot-be-read-refuses%env-guard/envcompare.py%s/if not asked_for(os\.path\.basename(path)):$/if False:/%AG-282.9%caught
env-guard-unreadable-file-listed-as-compared%env-guard/install.py%s/\[shown(f) for f in found\["read"\]\])$/[shown(f) for f in found["files"]])/%AG-282.13%caught
env-guard-unreadable-file-not-listed-as-left-out%env-guard/install.py%s/ | set(values\.unread)),$/),/%AG-282.13%caught
env-guard-closed-folder-behind-a-leaving-link-refuses%env-guard/envcompare.py%s/for folder in unreadable if not outside(folder))$/for folder in unreadable)/%AG-282.10%caught
env-guard-broken-file-behind-a-leaving-link-refuses%env-guard/envcompare.py%s/lenient = {path for path in found if outside(os\.path\.dirname(path))} - files$/lenient = set()/%AG-282.10%caught
env-guard-closed-folder-behind-a-leaving-link-unsaid%env-guard/envcompare.py%s/for folder in unreadable if outside(folder)\]$/for folder in []]/%AG-282.10%caught
env-guard-own-link-to-a-broken-file-passed-over%env-guard/envcompare.py%s/lenient = {path for path in found if outside(os\.path\.dirname(path))} - files$/lenient = {path for path in found if outside(path)} - files/%AG-282.10%caught
env-guard-handle-in-a-path-read-as-a-password%env-guard/envcompare.py%s/ and ":" in authority and not SERVER_PORT\.match(authority):$/:/%AG-282.2%caught
env-guard-port-before-a-handle-read-as-a-password%env-guard/envcompare.py%s/ and not SERVER_PORT\.match(authority):$/:/%AG-282.2%caught
env-guard-reference-default-splits-an-address%env-guard/envcompare.py%s/^    line = WITH_DEFAULT\.sub(r"\${\\1}", line)$/    pass/%AG-282.2%caught
env-guard-plain-line-of-a-decoded-value-compared%env-guard/envcompare.py%s/ or isinstance(reading, Decoded) and is_ordinary(line)):$/):/%AG-282.5%caught
env-guard-line-between-double-quotes-dropped%env-guard/envcompare.py%s/out\.append(escaped if double_quoted else Decoded(escaped))$/out.append(Decoded(escaped))/%AG-282.5%caught
env-guard-dotted-plain-json-key-compared%env-guard/envcompare.py%s/if key_candidates(inner, ""):$/if not IDENTIFIER.match(inner):/%AG-282.5%caught
server-check-path-not-read%tools/servercheck.py%s/line_findings(path\.decode("latin-1")))/[])/%AG-283.1%caught
server-check-link-not-read%tools/servercheck.py%s/if mode == b"160000":/if mode in (b"160000", b"120000"):/%AG-283.1%caught
server-check-submodule-unsaid%tools/servercheck.py%s/submodules\.append(path)/pass/%AG-283.1%caught
server-check-binary-skipped%tools/servercheck.py%s/read += 1/read += 1; data = b"" if b"\\0" in data else data/%AG-283.1%caught
server-check-commit-argument-ignored%tools/check-servers.sh%s/program config "\$REPO" "\$REVISION" "\$T"/program config "$REPO" HEAD "$T"/%AG-283.1%caught
server-check-scheme-unlisted%tools/servercheck.py%s/|mongodb|rediss?/|rediss?/%AG-283.2%caught
server-check-driver-suffix-unread%tools/servercheck.py%s/r"(?:\\+\[A-Za-z0-9_\.-\]{1,40})?/r"/%AG-283.2%caught
server-check-tls-forms-unread%tools/servercheck.py%s/rediss?|amqps?)/redis|amqp)/%AG-283.2%caught
server-check-scheme-case-sensitive%tools/servercheck.py%/^SCHEME = /,/IGNORECASE/s/re\.IGNORECASE)$/0)/%AG-283.2%caught
server-check-replication-form-unread%tools/servercheck.py%s/loadbalance|replication|/loadbalance|/%AG-283.2%caught
server-check-default-value-unread%tools/servercheck.py%s/line = DEFAULTED\.sub(r"\\1", line)/pass/%AG-283.2%caught
server-check-any-slot-excuses-a-server%tools/servercheck.py%s/if is_hole(labels\[0\]) or all(/if True or all(/%AG-283.2%caught
server-check-planetscale-unlisted%tools/servercheck.py%s/Provider(r"psdb\\\.cloud"),//%AG-283.3%caught
server-check-atlas-unlisted%tools/servercheck.py%s/Provider(r"mongodb\\\.net", who=TWO, own=SITE),//%AG-283.3%caught
server-check-qdrant-unlisted%tools/servercheck.py%s/Provider(r"cloud\\\.qdrant\\\.io", own=SITE + r"|login|grpc"),//%AG-283.3%caught
server-check-redis-cloud-unlisted%tools/servercheck.py%s/Provider(r"db\\\.redis\\\.io"),//%AG-283.3%caught
server-check-render-instance-unread%tools/servercheck.py%s/r"|(?:dpg|red)-(?=\[a-z\]\*\[0-9\])\[a-z0-9\]{20}(?:-a)?"/r"|(?!)"/%AG-283.3%caught
server-check-invalid-not-reserved%tools/servercheck.py%s/RESERVED_ENDINGS = ("\.invalid", "\.example",/RESERVED_ENDINGS = (".example",/%AG-283.4%caught
server-check-example-domains-not-reserved%tools/servercheck.py%s/RESERVED_DOMAINS = ("example\.com", "example\.net", "example\.org")/RESERVED_DOMAINS = ()/%AG-283.4%caught
server-check-docker-host-not-reserved%tools/servercheck.py%s/RESERVED_HOSTS = ("localhost", "host\.docker\.internal")/RESERVED_HOSTS = ("localhost",)/%AG-283.4%caught
server-check-ipv6-documentation-fails%tools/servercheck.py%s/"2001:db8::\/32", "3fff::\/20"))/))/%AG-283.4%caught
server-check-dotless-name-fails%tools/servercheck.py%s/if len(labels) < 2 or is_reserved(host):/if is_reserved(host):/%AG-283.4%caught
server-check-x-run-is-a-name%tools/servercheck.py%s/or bool(X_RUN\.search(label)) //%AG-283.4%caught
server-check-your-is-a-name%tools/servercheck.py%s/ or bool(YOUR\.match(label))//%AG-283.4%caught
server-check-providers-own-hosts-fail%tools/servercheck.py%s/if not self\.own or not any(/if True or not any(/%AG-283.4%caught
server-check-path-parts-unmasked%tools/servercheck.py%s/for text, _, _ in envcompare\.server_parts(name):/for text, _, _ in ():/%AG-283.5%caught
server-check-path-command-not-broken%tools/servercheck.py%s/return text\.replace("::", ":\\\\x3a")\.replace("##\[", "#\\\\x23\[")/return text/%AG-283.5%caught
server-check-path-newline-kept%tools/servercheck.py%s/text = ""\.join(c if c\.isprintable() and c not in "`\\\\" else/text = "".join(c if True else/%AG-283.5%caught
server-check-trace-left-on%tools/check-servers.sh%s/{ set +xv; } 2>\/dev\/null/:/%AG-283.5%caught
server-check-error-message-shown%tools/servercheck.py%s/print("server check: cannot check: unexpected .s" . type(error)\.__name__)/print("server check: cannot check: unexpected", error)/%AG-283.5%caught
server-check-object-content-not-checked%tools/servercheck.py%s/if data is None or digest(b"blob .d\\0" . size + data)\.hexdigest() != name:/if data is None:/%AG-283.6%caught
server-check-unreadable-object-passes%tools/servercheck.py%s/if unreadable:/if False:/%AG-283.6%caught
server-check-unread-list-passes%tools/servercheck.py%s/raise CannotCheck("the list of the commit's files cannot be read")/out = b""/%AG-283.6%caught
server-check-folder-below-the-top-read%tools/servercheck.py%s/if bare is None or (bare\.strip() != b"true" and (up is None or up\.strip())):/if bare is None:/%AG-283.6%caught
server-check-no-verdict-passes%tools/check-servers.sh%s/\*) cannot 'the program ended without a verdict' ;;/*) exit 0 ;;/%AG-283.6%caught
server-check-git-environment-kept%tools/servercheck.py%s/ if not key\.startswith("GIT_")}/}/%AG-283.6%caught
server-check-refused-config-passes%tools/check-servers.sh%s/cannot "the commit's configuration is refused: \${refusal\/\/"\$T\/config\/"\/}"/:/%AG-283.7%caught
server-check-exception-case-matters%tools/servercheck.py%s/excepted = {line\.rstrip("\\n")\.lower() for line in handle}/excepted = {line.rstrip("\\n") for line in handle}/%AG-283.7%caught
server-check-config-link-not-followed%tools/servercheck.py%s/elif entry\[0\] == b"120000":/elif False:/%AG-283.7%caught
config-exception-pattern-accepted%lib/command-scan.sh%s/type == "string" and test("\\\\A\[A-Za-z0-9_:-\](\[A-Za-z0-9_\.:-\]\*\[A-Za-z0-9_:-\])?\\\\z");/type == "string";/%AG-283.7%caught
config-exception-empty-reason-accepted%lib/command-scan.sh%s/elif (\$e\.reason | type == "string" and test("\\\\S") | not)/elif ($e.reason | type == "string" | not)/%AG-283.7%caught
config-exception-unknown-key-accepted%lib/command-scan.sh%s/keep(any(\.\[\]; \. != "name" and \. != "reason"))/keep(false)/%AG-283.7%caught
config-exception-twice-accepted%lib/command-scan.sh%s/| \[ \.\[\] | keep(length > 1)/| [ .[] | keep(false)/%AG-283.7%caught
config-exception-key-shown%lib/command-scan.sh%s/| "server_exceptions\[\\(\$i)\] has an unknown key" ),/| "server_exceptions[\\($i)] has an unknown key \\(.)" ),/%AG-283.7%caught
config-exceptions-not-answered%lib/command-scan.sh%s/"OK", (\$c\.server_exceptions \/\/ \[\] | \.\[\] | \.name)/"OK"/%AG-283.7%caught
opt-in-server-job-unwritten%tools/opt-in.sh%/^jobs:$/,/^EOF$/{/SERVER_CALL/d}%AG-283.9%caught
opt-in-server-notice-silent%tools/opt-in.sh%s/\[ -n "\$calls_server" \] || cat <<EOF/true || cat <<EOF/%AG-283.9%caught
opt-in-ignored-server-caller-counts%tools/opt-in.sh%s/\[ \$? -ne 1 \] || calls_server=1/calls_server=1/%AG-283.9%caught
opt-in-commented-server-call-counts%tools/opt-in.sh%s/calls_in "\$file" "\$SERVER_CALL" >\/dev\/null 2>&1/grep -qF -- "$SERVER_CALL" "$file"/%AG-283.9%caught
opt-in-server-check-not-advised%tools/opt-in.sh%/^  - After server-check has run once/d%AG-283.9%caught
server-check-host-in-parentheses-unread%tools/servercheck.py%s/(?:\[?&;\]|\\()(?:host|hostaddr)/(?:[?\&;])(?:host|hostaddr)/%AG-283.2%caught
server-check-escaped-quote-closes-an-address%tools/servercheck.py%s/(behind_backslash or token\[start - 1:start\] != "\\\\")/True/%AG-283.2%caught
server-check-non-ascii-blank-ends-an-address%tools/servercheck.py%s/TOKEN = re\.compile(r"\[\^\\x00\\t\\n\\x0b\\x0c\\r \]{0,16384}")/TOKEN = re.compile(r"[^\\s\\x00]{0,16384}")/%AG-283.2%caught
server-check-long-password-unread%tools/servercheck.py%s/{0,16384}")/{0,2048}")/%AG-283.2%caught
server-check-escapes-unread%tools/servercheck.py%s/line = ENTITY\.sub(entity, ESCAPE\.sub(escaped, line))/line = ENTITY.sub(entity, line)/%AG-283.3%caught
server-check-entities-unread%tools/servercheck.py%s/line = ENTITY\.sub(entity, ESCAPE\.sub(escaped, line))/line = ESCAPE.sub(escaped, line)/%AG-283.2%caught
server-check-percent-unread%tools/servercheck.py%s/line = PERCENT\.sub(percent, line)/pass/%AG-283.3%caught
server-check-percent-read-once%tools/servercheck.py%/# A link inside a link/{n;s/range(2)/range(1)/}%AG-283.2%caught
server-check-colour-codes-unread%tools/servercheck.py%s/return ANSI\.sub(" ", line)/return line/%AG-283.3%caught
server-check-marker-a-file-can-hold%tools/servercheck.py%s/\\ue000/\\x01/g%AG-283.3%caught
server-check-ending-hides-a-name%tools/servercheck.py%s/")(?!\[a-z0-9\])")/")\\Z")/%AG-283.3%caught
server-check-first-part-word-behind%tools/servercheck.py%s/r")(?!\[A-Za-z0-9\])", re\.IGNORECASE)/r")(?![A-Za-z0-9_-])", re.IGNORECASE)/%AG-283.3%caught
server-check-neon-endpoint-unread%tools/servercheck.py%s/r"ep-\[a-z\]+-\[a-z\]+-(?:(?=\[a-z\]{0,7}\[0-9\])\[a-z0-9\]{8}|\[0-9\]{6})(?:-pooler)?"/r"(?!)"/%AG-283.3%caught
server-check-neon-word-read-as-endpoint%tools/servercheck.py%s/(?=\[a-z\]{0,7}\[0-9\])//%AG-283.4%caught
server-check-pooler-first-part-unread%tools/servercheck.py%s/r"|(?<!\[_-\])aws-\[0-9\]{1,2}-\[a-z\]{2}(?:-gov)?-\[a-z\]+-\[0-9\]{1,2}(?!\[_-\])"/r"|(?!)"/%AG-283.3%caught
server-check-pooler-joined-word-found%tools/servercheck.py%s/r"|(?<!\[_-\])aws-\[0-9\]{1,2}-\[a-z\]{2}(?:-gov)?-\[a-z\]+-\[0-9\]{1,2}(?!\[_-\])"/r"|aws-[0-9]{1,2}-[a-z]{2}(?:-gov)?-[a-z]+-[0-9]{1,2}"/%AG-283.4%caught
server-check-slots-not-marked%tools/servercheck.py%s/return MARKED\.sub(slot, line)/return line/%AG-283.4%caught
server-check-slot-label-kept-in-a-name%tools/servercheck.py%s/return "\."\.join(label for label in name\.split("\.") if not is_hole(label))/return name/%AG-283.7%caught
server-check-part-of-a-word-left%tools/servercheck.py%s/if covered\[n + step\] and of_a_word(text\[n\]) and of_a_word(text\[n + step\]):/if False:/%AG-283.5%caught
server-check-findings-uncapped%tools/servercheck.py%s/for path, number, rule in places\[:MOST_PRINTED\]:/for path, number, rule in places:/%AG-283.10%caught
config-unknown-key-shown%lib/command-scan.sh%s/else "(not shown, as it does not read as a key)" end;/else . end;/%AG-283.7%caught
config-long-key-shown%lib/command-scan.sh%s/(\[A-Za-z\]{1,19}|/([A-Za-z]{1,}|/%AG-283.7%caught
server-check-submodules-uncapped%tools/servercheck.py%s/for path in submodules\[:MOST_PRINTED\]:/for path in submodules:/%AG-283.10%caught
server-check-unreadables-uncapped%tools/servercheck.py%s/for path in unreadable\[:MOST_PRINTED\]:/for path in unreadable:/%AG-283.10%caught
server-check-next-address-not-cut%tools/servercheck.py%s/token = token\[:after\.start() - match\.end()\]/pass/%AG-283.10%caught
server-check-backslash-run-searched-again%tools/servercheck.py%s/ESCAPE = re\.compile(r"(?<!\\\\)\\\\+(?:/ESCAPE = re.compile(r"\\\\+(?:/%AG-283.10%caught
server-check-first-part-unread%tools/servercheck.py%s/out\.append((FIRST_PART, (match\.group()\.translate(ASCII_LOWER),)))/pass/%AG-283.3%caught
server-check-project-id-unread%tools/servercheck.py%s/out\.append((PROJECT, (match\.group(1),)))/pass/%AG-283.3%caught
server-check-exceptions-not-applied%tools/servercheck.py%s/findings = \[f for f in findings if not excepted\.intersection(f\[3\])\]/findings = list(findings)/%AG-283.7%caught
server-check-html-end-tag-closes-nothing%tools/servercheck.py%s/or TAG\.match(token, start)):/or False):/%AG-283.4%caught
server-check-line-not-decoded%tools/servercheck.py%s/read = reading(line)/read = line/%AG-283.2 AG-283.3%caught
server-check-escaped-slash-unread%tools/servercheck.py%s/return mark$/return match.group()/%AG-283.2%caught
server-check-slot-swallows-a-name%tools/servercheck.py%s/if address_findings(read) or hosted_findings(read, read):/if False:/%AG-283.3%caught
server-check-tag-read-as-a-slot%tools/servercheck.py%s/return " " if first in "<\[" and match\.string\[match\.end():match\.end() + 1\]\.isalnum() else HOLE/return HOLE/%AG-283.3%caught
server-check-company-domain-unmasked%tools/servercheck.py%s/parts\.add(labels\[-3 if second else -2\])/pass/%AG-283.5%caught
server-check-non-ascii-name-unmasked%tools/servercheck.py%s/self\.shown = tuple({one\.encode("latin-1")\.decode("utf-8", "surrogateescape")\.lower()/self.shown = tuple({one.lower()/%AG-283.5%caught
server-check-masking-grows-with-names%tools/servercheck.py%s/if text\[start:end\] in wanted and not (/if any(text[start:end] == one for one in wanted) and not (/%AG-283.10%caught
server-check-written-line-not-read%tools/servercheck.py%s/for view in dict\.fromkeys((line, read)):/for view in (read,):/%AG-283.2%caught
server-check-decoded-line-not-read%tools/servercheck.py%s/for view in dict\.fromkeys((line, read)):/for view in (line,):/%AG-283.2%caught
server-check-joined-string-closed%tools/servercheck.py%s/and (not behind or behind in CLOSERS)/and True/%AG-283.2%caught
server-check-apostrophe-opens-a-string%tools/servercheck.py%s/OPENS = re\.compile(r"(?<!\[A-Za-z0-9\])\[rRbBfFuU\]/OPENS = re.compile(r"[rRbBfFuU]/%AG-283.2%caught
server-check-any-tag-text-closes%tools/servercheck.py%s/TAG = re\.compile(r"<\/\[A-Za-z\]\[A-Za-z0-9-\]\*>|<!--")/TAG = re.compile(r"<\/|<!")/%AG-283.2%caught
server-check-interface-kept%tools/servercheck.py%s/return bare\.translate(ASCII_LOWER)/return trimmed.strip("[]").translate(ASCII_LOWER)/%AG-283.2%caught
server-check-glued-name-read-one-way%tools/servercheck.py%s/return \[(name, \*(other for other, in written if other)) if name else (None,)/return [(name,) if name else (None,)/%AG-283.7%caught
server-check-glued-name-not-read-behind%tools/servercheck.py%s/if before == "\\\\" and run\[:1\] in ESCAPE_LETTERS:/if False:/%AG-283.7%caught
server-check-generic-words-hidden%tools/servercheck.py%s/if len(part) > 2 and part not in GENERIC}/if len(part) > 2}/%AG-283.5%caught
server-check-label-hidden-inside-a-word%tools/servercheck.py%s/whole and (text\[start - 1:start\]\.isalnum() or text\[end:end + 1\]\.isalnum())/False/%AG-283.5%caught
server-check-coded-host-not-decoded%tools/servercheck.py%s/urllib\.parse\.unquote(host, encoding="latin-1")/host/%AG-283.4%caught
server-check-inner-slot-not-marked%tools/servercheck.py%s/MARKED\.sub(how, inner)/inner/%AG-283.4%caught
server-check-colour-code-run-searched-again%tools/servercheck.py%s/|(?<!\\\\)\\\\+e)/|\\\\+e)/%AG-283.10%caught
server-check-private-address-passes%tools/servercheck.py%s/return bare\.translate(ASCII_LOWER), address\.is_loopback or any(/return bare.translate(ASCII_LOWER), address.is_private or address.is_loopback or any(/%AG-283.2%caught
server-check-loopback-fails%tools/servercheck.py%s/return bare\.translate(ASCII_LOWER), address\.is_loopback or any(/return bare.translate(ASCII_LOWER), any(/%AG-283.4%caught
server-check-quoted-address-runs-on%tools/servercheck.py%s/if (mark == quote/if (False and mark == quote/%AG-283.4%caught
server-check-any-quote-closes-an-address%tools/servercheck.py%s/if (mark == quote/if (mark in "\\"'`"/%AG-283.2%caught
server-check-placeholder-instance-fails%tools/servercheck.py%s/out\.append((None if nobody else named(name),))/out.append((named(name),))/%AG-283.4%caught
server-check-any-slot-excuses-a-hosted-name%tools/servercheck.py%s/any(is_hole(label) for label in labels\[provider\.who\])/any(is_hole(label) for label in labels)/%AG-283.4%caught
server-check-documentation-address-punctuated%tools/servercheck.py%s/found = ip_address(host\.lstrip("\*_~")\.rstrip("\.,!?\*_~;}"))/found = ip_address(host)/%AG-283.2%caught
server-check-non-ascii-server-lowered%tools/servercheck.py%s/host = SLOT_END\.sub("", host)\.rstrip(PUNCTUATION)\.translate(ASCII_LOWER)/host = SLOT_END.sub("", host).rstrip(PUNCTUATION).lower()/%AG-283.5%caught
server-check-authority-with-no-port-is-whole%tools/servercheck.py%s/return bool(written) and all(SERVER\.fullmatch(part) for part in written\.split(","))/return bool(written)/%AG-283.2%caught
server-check-first-part-word-in-front%tools/servercheck.py%s/r"(?:(?<!\[A-Za-z0-9\])|(?<=\\\\\[nrtfveb\]))(?:"/r"(?:(?<![A-Za-z0-9_-])|(?<=\\\\[nrtfveb]))(?:"/%AG-283.3%caught
server-check-first-part-behind-an-escape-unread%tools/servercheck.py%s/r"(?:(?<!\[A-Za-z0-9\])|(?<=\\\\\[nrtfveb\]))(?:"/r"(?:(?<![A-Za-z0-9]))(?:"/%AG-283.3%caught
server-check-project-id-word-joined%tools/servercheck.py%s/r"(?:(?<!\[A-Za-z0-9\.\])|(?<=\\\\\[nrtfveb\]))(?i:postgres)\\\.(\[a-z\]{20})(?!\[A-Za-z0-9\])")/r"(?:(?<![A-Za-z0-9_.-])|(?<=\\\\[nrtfveb]))(?i:postgres)\\.([a-z]{20})(?![A-Za-z0-9_-])")/%AG-283.3%caught
server-check-project-id-behind-an-escape-unread%tools/servercheck.py%s/r"(?:(?<!\[A-Za-z0-9\.\])|(?<=\\\\\[nrtfveb\]))(?i:postgres)\\\.(\[a-z\]{20})(?!\[A-Za-z0-9\])")/r"(?:(?<![A-Za-z0-9.]))(?i:postgres)\\.([a-z]{20})(?![A-Za-z0-9])")/%AG-283.3%caught
server-check-b-is-no-escape-letter%tools/servercheck.py%s/ESCAPE_LETTERS = "nrtfveb"/ESCAPE_LETTERS = "nrtfve"/%AG-283.7%caught
server-check-reserved-first-part-fails%tools/servercheck.py%s/return \[(None,)\]/return []/%AG-283.4%caught
server-check-providers-own-host-skipped-behind-a-letter%tools/servercheck.py%s/if len(labels) < provider\.fewest:/if len(labels) < provider.fewest or provider.is_own(labels):/%AG-283.4%caught
server-check-whole-server-read-past%tools/servercheck.py%s/if early != head and is_done(early, head):/if False:/%AG-283.4%caught
server-check-short-port-after-a-dotted-name%tools/servercheck.py%s/(?::(?:\[0-9\]{4,5}|port|\\ue001/(?::(?:[0-9]{1,5}|port|\\ue001/%AG-283.7%caught
server-check-name-without-password-read-on%tools/servercheck.py%s/return not (early\[-1:\]\.isalnum() and QUOTED_NAME\.match(head, len(early)))/return False/%AG-283.4%caught
server-check-quoted-user-name-cut%tools/servercheck.py%s/return not (early\[-1:\]\.isalnum() and QUOTED_NAME\.match(head, len(early)))/return True/%AG-283.2%caught
server-check-pattern-front-is-a-name%tools/servercheck.py%s/any_server = "\*\." in front/any_server = False and "*." in front/%AG-283.4%caught
server-check-wildcard-in-a-label-is-a-name%tools/servercheck.py%s/or "\*" in label//%AG-283.4%caught
server-check-name-not-cut-at-its-end%tools/servercheck.py%s/host = NAME\.match(host\.lstrip(PUNCTUATION))\.group()/host = host.lstrip(PUNCTUATION)/%AG-283.7%caught
server-check-bracket-not-seen%tools/servercheck.py%s/bracket = text\[at - 1\] if at and text\[at - 1\] in PARTNERS else None/bracket = None/%AG-283.4%caught
server-check-generic-long-word-hidden%tools/servercheck.py%s/"default", "dev",/"dev",/%AG-283.5%caught
server-check-long-part-hidden-as-a-word-only%tools/servercheck.py%s/whole = is_part and length < envcompare\.ANYWHERE_FROM/whole = is_part/%AG-283.5%caught
server-check-path-unmasked%tools/servercheck.py%s/for c in masker\.masked(text))/for c in text)/%AG-283.5%caught
server-check-coded-path-shown%tools/servercheck.py%s/if masker\.coded(text):/if False:/%AG-283.5%caught
server-check-coded-path-asked-after-masking%tools/servercheck.py%s/if masker\.coded(text):/if masker.coded(masker.masked(text)):/%AG-283.5%caught
server-check-literal-path-hidden-as-coded%tools/servercheck.py%s/return spelled != written and next(/return next(/%AG-283.5%caught
server-check-query-host-unread%tools/servercheck.py%s/for match in QUERY_HOST\.finditer(framed):/for match in ():/%AG-283.2%caught
server-check-query-host-of-a-later-value-read%tools/servercheck.py%s/for match in QUERY_HOST\.finditer(framed):/for match in QUERY_HOST.finditer(token):/%AG-283.4%caught
server-check-leading-bracket-ends-an-address%tools/servercheck.py%s/token = token\.lstrip("<\\"'`")/token = token/%AG-283.2%caught
server-check-round-bracket-kept-on-a-server%tools/servercheck.py%s/address = framed\.lstrip("(")/address = framed/%AG-283.2%caught
server-check-slot-behind-a-server-kept%tools/servercheck.py%s/SLOT_END = re\.compile(r"(?<=\[\^\.\\ue000\])\\ue000\[\^\.\]\*\\Z")/SLOT_END = re.compile(r"(?!)")/%AG-283.7%caught
server-check-slot-inside-a-label-cuts-the-name%tools/servercheck.py%s/SLOT_END = re\.compile(r"(?<=\[\^\.\\ue000\])\\ue000\[\^\.\]\*\\Z")/SLOT_END = re.compile(r"(?<=[^.\\ue000])\\ue000+(?![.\\ue000]).*")/%AG-283.7%caught
server-check-split-password-unread%tools/servercheck.py%s/out\.extend(servers(authority_of(written\[written\.rfind("@") + 1:\])))/pass/%AG-283.2%caught
server-check-front-reading-dropped%tools/servercheck.py%s/out = \[part for reading in (early, head) if is_whole(reading) for part in servers(reading)\]/out = [part for reading in (head,) if is_whole(reading) for part in servers(reading)]/%AG-283.2%caught
server-check-head-reading-dropped%tools/servercheck.py%s/out = \[part for reading in (early, head) if is_whole(reading) for part in servers(reading)\]/out = [part for reading in (early,) if is_whole(reading) for part in servers(reading)]/%AG-283.2%caught
server-check-no-reading-of-what-is-no-whole-server%tools/servercheck.py%s/            out = servers(early)/            pass/%AG-283.2%caught
server-check-half-a-user-and-password-is-a-server%tools/servercheck.py%s/if not out and not half:/if not out:/%AG-283.4%caught
server-check-list-comma-reads-as-half%tools/servercheck.py%s/not is_whole(early\.rstrip(","))/True/%AG-283.2%caught
server-check-junk-port-alone-unread%tools/servercheck.py%s/and "@" in written)/and True)/%AG-283.2%caught
server-check-authority-never-whole%tools/servercheck.py%s/elif early == head and is_whole(head):/elif False:/%AG-283.4%caught
server-check-empty-list-item-not-allowed%tools/servercheck.py%s/written = written\.rstrip(",")/pass/%AG-283.4%caught
server-check-userinfo-tested-as-a-server%tools/servercheck.py%s/for part in early\.rpartition("@")\[2\]\.rstrip(",\.")\.split(","))/for part in early.rstrip(",.").split(","))/%AG-283.4%caught
server-check-punctuated-server-not-whole%tools/servercheck.py%s/for part in early\.rpartition("@")\[2\]\.rstrip(",\.")\.split(","))/for part in early.rpartition("@")[2].split(","))/%AG-283.4%caught
server-check-database-port-not-read%tools/servercheck.py%s/|\[\\w-\]+:(?:" + PORTS + r")\\ue000\*",/",/%AG-283.4%caught
server-check-slotted-password-with-a-quote-cut%tools/servercheck.py%s/bool(SLOTTED\.fullmatch(part)) and not quoted/bool(SLOTTED.fullmatch(part))/%AG-283.2%caught
server-check-unfilled-host-and-port-read-on%tools/servercheck.py%s/bool(SLOTTED\.fullmatch(part)) and not quoted/False/%AG-283.4%caught
server-check-plain-name-with-a-slot-port-read-on%tools/servercheck.py%s/|\[\\w\.\\x80-\\xff\\ue000-\]+:\\ue001\\ue000\*//%AG-283.4%caught
server-check-slot-in-a-dotted-label-not-whole%tools/servercheck.py%s/\[\\w\\x80-\\xff\\ue000-\]+(?:\\\.\[\\w\\x80-\\xff\\ue000-\]+)+/[\\w\\x80-\\xff-]+(?:\\.[\\w\\x80-\\xff-]+)+/%AG-283.4%caught
server-check-non-ascii-name-not-a-server%tools/servercheck.py%s/\*\\x80-\\xff\\ue000-\]+)(?::/*\\ue000-]+)(?::/%AG-283.4%caught
server-check-bracket-partner-closes-nothing%tools/servercheck.py%s/or mark == PARTNERS\.get(bracket) and (not behind or behind in BRACKET_CLOSERS)/or False/%AG-283.4%caught
server-check-wildcard-takes-the-instance%tools/servercheck.py%s/or any_server and all(is_shared(label) for label in labels))/or any_server)/%AG-283.3%caught
server-check-template-brace-with-a-quote-unread%tools/servercheck.py%s/:\/\/)\[\^{}\\n@\]{0,200}\\}/:\/\/)[^{}\\n\\"'\/@]{0,200}\\}/%AG-283.2%caught
server-check-percent-brace-unread%tools/servercheck.py%s/\[.#\]?\\{/\\{/%AG-283.2%caught
server-check-double-bracket-unread%tools/servercheck.py%s/|\\\[\\\[\[\^\\\[\\\]\\n\]{0,60}\\\]\\\]//%AG-283.2%caught
server-check-brace-slot-takes-an-address%tools/servercheck.py%s/(?!\[\^{}\\n\]{0,200}:\/\/)//%AG-283.2%caught
server-check-brace-slot-takes-an-at%tools/servercheck.py%s/|\\\$\\{\[\^{}\\n@\]{0,200}\\}/|\\$\\{[^{}\\n]{0,200}\\}/%AG-283.2%caught
server-check-shared-cell-not-read%tools/servercheck.py%s/c-?\[0-9\]+|//%AG-283.4%caught
server-check-shared-letter-not-read%tools/servercheck.py%s/\[a-z\]|connect/connect/%AG-283.4%caught
server-check-shared-service-word-not-read%tools/servercheck.py%s/|connect|/|/%AG-283.4%caught
server-check-shared-short-region-not-read%tools/servercheck.py%s/|(?:use|usw|euw|euc|apne|apse|aps|sae|cac)\[0-9\]//%AG-283.4%caught
server-check-shared-direction-region-not-read%tools/servercheck.py%s/|(?:us|eu|ap|sa|ca|me|af)-(?:/|(?:no)-(?:/%AG-283.4%caught
server-check-shared-redns-not-read%tools/servercheck.py%s/|redns//%AG-283.4%caught
server-check-shared-cloud-region-not-read%tools/servercheck.py%s/"|(?:aws|gcp|azure)-(\.+)")/"")/%AG-283.4%caught
server-check-any-cloud-word-is-shared%tools/servercheck.py%s/return is_region(label) or bool(found) and (not found\.group(1) or is_region(found\.group(1)))/return is_region(label) or bool(found)/%AG-283.3%caught
server-check-tag-keyword-behind-a-blank-unread%tools/servercheck.py%s/\[-~\\s\]\*(?:\[#\/\^!>\]/[-~]*(?:[#\/^!>]/%AG-283.3%caught
server-check-tag-if-unlisted%tools/servercheck.py%s/KEYWORDS = r"if|/KEYWORDS = r"/%AG-283.3%caught
server-check-endpoint-read-as-a-tag%tools/servercheck.py%s/end(?:if|for|with|block|macro|call|filter|raw|set|unless|each)?"/end\\w*"/%AG-283.4%caught
server-check-tag-before-a-name-is-a-slot%tools/servercheck.py%/^def name_slot/,+9s/if TAGGED\.match(match\.string, match\.start()):/if False:/%AG-283.3%caught
server-check-tag-between-servers-joins-them%tools/servercheck.py%s/return ","$/return HOLE/%AG-283.2%caught
server-check-quoted-fallback-unread%tools/servercheck.py%s/out = QUOTED_FALLBACK\.findall(text)/out = []/%AG-283.2%caught
server-check-bare-fallback-unread%tools/servercheck.py%s/bare = BARE_FALLBACK\.match(text)/bare = None/%AG-283.2%caught
server-check-reference-namespace-read-as-default%tools/servercheck.py%s/(?!(?:oc\\\.env|env|self|opt|ssm|file|cf|sls|aws|sys|var|param):)/(?!env:)/%AG-283.4%caught
server-check-colon-outside-a-variable-read-as-default%tools/servercheck.py%s/r"\\\$\\{(?:(?:oc/r"\\$?\\{(?:(?:oc/%AG-283.4%caught
server-check-listed-names-unread%tools/servercheck.py%s/if LISTED\.fullmatch(text):/if False:/%AG-283.2%caught
server-check-call-read-as-a-fallback%tools/servercheck.py%s/(?!\[\\w\.\\\[(-\])"/"/%AG-283.4%caught
server-check-any-slot-is-a-port%tools/servercheck.py%s/and PORT_NAMED\.search(text):/and text:/%AG-283.2%caught
server-check-port-slot-is-no-port%tools/servercheck.py%s/return PORT_HOLE/return HOLE/%AG-283.4%caught
server-check-long-brace-slot-unread%tools/servercheck.py%/^MARKED = /,+2s/{0,200}/{0,80}/g%AG-283.2%caught
server-check-slot-glued-to-a-port-unread%tools/servercheck.py%s/(?::(?:(?:\[0-9\]+|port|\\ue001)\\ue000\*|\\ue000+))?/(?::(?:[0-9]+|port|\\ue001|\\ue000))?/%AG-283.2%caught
server-check-slot-glued-to-a-database-port-read-on%tools/servercheck.py%s/|\[\\w-\]+:(?:" + PORTS + r")\\ue000\*",/|[\\w-]+:(?:" + PORTS + r")",/%AG-283.4%caught
server-check-slot-glued-to-a-port-behind-a-slot-read-on%tools/servercheck.py%/^SLOTTED = /,+1s/ue001)\\ue000\*)?/ue001))?/%AG-283.4%caught
server-check-fallback-behind-else-unread%tools/servercheck.py%/^QUOTED_FALLBACK = /s/|\\belse\\b//%AG-283.2%caught
server-check-fallback-in-backticks-unread%tools/servercheck.py%/^QUOTED_FALLBACK = /s/`\]" + FALLBACK/]" + FALLBACK/%AG-283.2%caught
server-check-brace-read-by-a-backtracking-pattern%tools/servercheck.py%/^def name_slot/,+9s/if TAGGED\.match(match\.string, match\.start()):/if TAGGED.match(match.string, match.start()) or re.fullmatch(r"\\{a(?::|.(?<=:))*@", match.group()):/%AG-283.10%caught
server-check-tag-statement-unread%tools/servercheck.py%s/r"\\{\[.#\]"/r"\\{#"/%AG-283.3%caught
server-check-tag-comment-of-jinja-unread%tools/servercheck.py%s/r"\\{\[.#\]"/r"\\{\\x25"/%AG-283.3%caught
server-check-tag-section-marks-unread%tools/servercheck.py%s/(?:\[#\/\^!>\]|/(?:#|/%AG-283.3%caught
server-check-tag-behind-a-dollar-unread%tools/servercheck.py%s/r"|\\\$?\\{\\{/r"|\\{\\{/%AG-283.3%caught
server-check-tag-object-unread%tools/servercheck.py%s/)\\s\*:"/)\\s*@:"/%AG-283.3%caught
server-check-tag-counter-unread%tools/servercheck.py%s/r"|(?:\\{\[0-9\]+,/r"|(?:\\{@[0-9]+,/%AG-283.3%caught
server-check-slot-inside-a-tag-not-marked%tools/servercheck.py%s/return marked_inside(match\.group(), name_slot)/return match.group()/%AG-283.4%caught
server-check-word-port-read-as-a-slot%tools/servercheck.py%s/:\\ue001\\ue000\*|host:port"/:(?:\\ue001|port)\\ue000*|host:port"/%AG-283.2%caught
server-check-words-host-port-read-on%tools/servercheck.py%s/|host:port", re\.IGNORECASE)/", re.IGNORECASE)/%AG-283.4%caught
server-check-port-slot-not-a-server%tools/servercheck.py%s/(?:(?:\[0-9\]+|port|\\ue001)\\ue000\*|/(?:(?:[0-9]+|port)\\ue000*|/%AG-283.4%caught
server-check-env-default-without-quotes-unread%tools/servercheck.py%s/(?:(?:oc\\\.)?env:\[/(?:env@[/%AG-283.2%caught
server-check-counter-of-one-number-read-anywhere%tools/servercheck.py%s/(?<=\[\\\])\])//%AG-283.4%caught
server-check-counter-behind-a-bracket-unread%tools/servercheck.py%s/(?<=\[\\\])\])/(?<=@)/%AG-283.3%caught
server-check-counter-inside-a-label-cuts-it%tools/servercheck.py%s/(?!\[\\w-\])")/")/%AG-283.4%caught
server-check-tag-elseif-unlisted%tools/servercheck.py%s/|elseif|/|/%AG-283.3%caught
server-check-tag-partial-unread%tools/servercheck.py%s/(?:\[#\/\^!>\]/(?:[#\/^!]/%AG-283.3%caught
server-check-env-default-with-a-colon-unread%tools/servercheck.py%s/(?:,|:\[-=?\]?)/,/%AG-283.2%caught
server-check-oc-env-default-unread%tools/servercheck.py%s/(?:(?:oc\\\.)?env:/(?:env:/%AG-283.2%caught
server-check-list-default-read-as-one-item%tools/servercheck.py%s/\.rstrip("}")\.split(","))/.rstrip("}").split(";"))/%AG-283.2%caught
server-check-port-marker-in-a-host-kept%tools/servercheck.py%s/part\.replace(PORT_HOLE, HOLE)/part/%AG-283.4%caught
selftest-anchor-that-matches-nothing%lib/command-scan.sh%s/CS_NO_SUCH_VARIABLE_IS_DEFINED_HERE/x/%FR-4%did-not-apply
selftest-registered-against-the-wrong-requirement%lib/command-scan.sh%/^CS_WRAP_OPTION_WORDS=/s/nohup|//%GH-100%survived
env-gh-nothing-compared%env-guard/ghtext.py%s/^    for folder in folders_of(line, cwd):$/    for folder in []:/%AG-284.1 AG-284.2 AG-284.3 AG-284.5%caught
env-gh-inline-text-not-taken%env-guard/ghtext.py%s/^            self\.pieces\.append(Piece(label, value))$/            pass/%AG-284.1%caught
env-gh-create-title-not-text%env-guard/ghtext.py%s/^        0, text="t\/title b\/body", file="F\/body-file T\/template -\/recover"/        0, text="b\/body", file="F\/body-file T\/template -\/recover"/%AG-284.1%caught
env-gh-file-text-not-read%env-guard/ghtext.py%s/^            texts\.append((candidate, data\.decode("utf-8", "surrogateescape")))$/            texts.append((candidate, ""))/%AG-284.2%caught
env-gh-template-not-looked-for%env-guard/ghtext.py%s/^                folders = self\.template_folders() if name == "template" else ()$/                folders = ()/%AG-284.2%caught
env-gh-path-with-a-value-shown%env-guard/ghtext.py%s/^            where += " " + (HIDDEN_PATH if piece in hidden else piece\.path)$/            where += " " + piece.path/%AG-284.2%caught
env-gh-standard-input-text-dropped%env-guard/ghtext.py%s/^            self\.pieces\.append(Piece(label, text, numbered=True))$/            pass/%AG-284.3%caught
env-gh-heredoc-substitution-unread%env-guard/shellread.py%s/^            return here_text(self\.commands)$/            return None/%AG-284.3%caught
env-gh-unwritten-value-permitted%env-guard/ghtext.py%s/^            self\.unwritten("the value of " + label, option)$/            pass/%AG-284.4%caught
env-gh-cd-does-not-unsettle-a-path%env-guard/shellread.py%s/^        return joined(folder, word, self\.home), written and (absolute or not moved)$/        return joined(folder, word, self.home), written/%AG-284.4%caught
env-gh-missing-file-permitted%env-guard/ghtext.py%s/^            return self\.problem("the file .s names is missing.*$/            return None/%AG-284.4%caught
env-gh-special-file-read%env-guard/ghtext.py%s/^                if not stat\.S_ISREG(os\.fstat(handle)\.st_mode):$/                if False:/%AG-284.4%caught
env-gh-editor-permitted%env-guard/ghtext.py%s/^            elif kind == "editor":$/            elif kind == "editor-never":/%AG-284.4%caught
env-gh-xargs-permitted%env-guard/ghtext.py%s/^            self\.problem("xargs or parallel adds arguments/            str("xargs or parallel adds arguments/%AG-284.4%caught
env-gh-option-before-subcommand-permitted%env-guard/ghtext.py%s/^                    if any(w\.value() is None or w\.value() in WRITING_WORDS for w in args\[at:\]):$/                    if False:/%AG-284.4%caught
env-gh-variable-number-field-refused%env-guard/ghtext.py%s/^        if value\.value() is None and not_text(key):$/        if False:/%AG-284.4%caught
env-gh-variable-text-field-permitted%env-guard/ghtext.py%s/^        if value\.value() is None and not_text(key):$/        if value.value() is None:/%AG-284.4%caught
env-gh-same-call-write-not-looked-for%env-guard/ghtext.py%s/^        written = self\.written_here(path)$/        written = []/%AG-284.5%caught
env-gh-unknown-writer-not-suspected%env-guard/ghtext.py%s/^            elif invocation\.name not in ("git", "gh") and not only_reads(invocation) \\$/            elif False and not only_reads(invocation) \\/%AG-284.5%caught
env-gh-redirect-not-a-write%env-guard/ghtext.py%s/^        target = redirect\.writes()$/        target = None/%AG-284.5%caught
env-gh-api-read-compared%env-guard/ghtext.py%s/^        if method in ("GET", "HEAD"):$/        if method == "NONE":/%AG-284.6%caught
env-gh-graphql-query-taken-as-write%env-guard/ghtext.py%s/^        if endpoint\.shape()\.strip("\/") == "graphql" and not self\.mutates(fields, inputs):$/        if False:/%AG-284.6%caught
env-gh-wrapper-permitted%no-env-value-in-gh.sh%s/^       0) WRAPPED=--wrapped ;;$/       0) ;;/%AG-284.15%caught
env-gh-substituted-commands-not-read%env-guard/shellread.py%s/^                self\.commands\.append(command)$/                self.commands.append(command) if not command.scope else None/%AG-284.1%caught
env-gh-prefix-words-not-stripped%env-guard/shellread.py%s/^        if name in words\.options or name in words\.operands or name in MORE_WRAPPERS:$/        if False:/%AG-284.1 AG-284.7%caught
env-gh-control-words-not-stripped%env-guard/shellread.py%s/^        if not first\.quoted() and words\.control\.match(first\.shape()):$/        if False:/%AG-284.1 AG-284.7%caught
env-gh-traced%no-env-value-in-gh.sh%s/^set +x$/:/%AG-284.14%caught
env-gh-traceback-shown%env-guard/ghtext.py%s/^    except BaseException as error:$/    except KeyboardInterrupt as error:/%AG-284.14%caught
env-gh-finding-quotes-the-text%env-guard/ghtext.py%s/^        entry = "  .s: .s" . (where, name)$/        entry = "  " + where + name + piece.text/%AG-284.14%caught
env-gh-settings-folder-not-passed%env-guard/envcompare.py%s/^    if len(argv) == 3 and argv\[1\] == "--settings":$/    if len(argv) == 3 and argv[1] == "--settings-no":/%AG-284.1%caught
env-gh-missing-comparison-not-asked%env-guard/ghtext.py%s/^    if not os\.path\.isfile(program):$/    if False:/%AG-284.11%caught
env-gh-failed-comparison-permitted%env-guard/ghtext.py%s/^    raise Refused("the comparison program failed.*$/    return [], set()/%AG-284.11%caught
env-gh-cannot-check-permitted%env-guard/ghtext.py%s/^        raise Refused(\*\["it could not check.*$/        return [], set()/%AG-284.11%caught
env-gh-missing-guard-program-permitted%no-env-value-in-gh.sh%s/^\[ -r "$PROGRAM" \] || unreadable "env-guard\/ghtext\.py is missing from the plugin"$/[ -r "$PROGRAM" ] || exit 0/%AG-284.11%caught
env-gh-limit-past-the-kill%env-guard/ghtext.py%s/^LIMIT = 20$/LIMIT = 40/%AG-284.12%caught
env-gh-never-set-up-refused%env-guard/ghtext.py%s/^    if standing == "never":$/    if standing == "no":/%AG-284.13%caught
env-gh-missing-settings-read-as-never%env-guard/ghtext.py%s/^    if os\.path\.lexists(os\.path\.join(folder, "hooks")):$/    if False:/%AG-284.13 AG-284.17%caught
env-gh-installed-hookspath-read-as-never%env-guard/ghtext.py%s/^    if asked\.returncode == 1:$/    if asked.returncode in (0, 1):/%AG-284.13 AG-284.17%caught
env-report-silent-on-never-set-up%report-stale-branches.sh%s/^  never) echo "gh text: NOT COMPARED.*$/  never) ;;/%AG-284.17%caught
env-words-kept-when-a-list-is-broken%lib/command-scan.sh%s/^  unset -f cs_split cs_words$/  unset -f cs_split/%AG-284.16%caught
env-gh-load-guard-short%no-env-value-in-gh.sh%s/^   || ! command -v cs_words >\/dev\/null 2>&1; then$/; then/%AG-284.16%caught
env-bypass-load-guard-short%no-git-hook-off.sh%s/^   || ! command -v cs_words >\/dev\/null 2>&1; then$/; then/%AG-284.16%caught
env-bypass-no-verify-permitted%env-guard/hookoff.py%s/^            if len(name) >= NO_VERIFY\[sub\] and "no-verify"\.startswith(name):$/            if False:/%AG-284.7%caught
env-bypass-short-n-permitted%env-guard/hookoff.py%s/^                if letter == "n" and sub in NO_VERIFY_SHORT:$/                if False:/%AG-284.7%caught
env-bypass-n-refused-on-push-and-merge%env-guard/hookoff.py%s/^NO_VERIFY_SHORT = ("commit", "am")$/NO_VERIFY_SHORT = ("commit", "am", "push", "merge")/%AG-284.7%caught
env-bypass-message-read-as-options%env-guard/hookoff.py%/^                if letter in VALUED\[sub\]:$/{n;s/^.*$/                    skip = False/}%AG-284.7%caught
env-bypass-config-key-case-kept%env-guard/hookoff.py%s/^    return value is None or value\.lower() == KEY$/    return value is None or value == KEY/%AG-284.8%caught
env-bypass-command-line-key-case-kept%env-guard/hookoff.py%s/^        return key\.lower() == KEY$/        return key == KEY/%AG-284.8%caught
env-bypass-config-writes-permitted%env-guard/hookoff.py%s/^    writes = actions & CONFIG_WRITES or len(positionals) > 1$/    writes = False/%AG-284.8%caught
env-bypass-config-reads-refused%env-guard/hookoff.py%s/or len(positionals) > 1$/or len(positionals) > 0/%AG-284.8%caught
env-bypass-section-changes-permitted%env-guard/hookoff.py%s/^    if actions & CONFIG_SECTIONS:$/    if False:/%AG-284.8%caught
env-bypass-config-edit-permitted%env-guard/hookoff.py%s/^    if "edit" in actions:$/    if False:/%AG-284.8%caught
env-bypass-environment-variables-permitted%env-guard/hookoff.py%s/^        return names_the_key(value)$/        return False/%AG-284.8%caught
env-bypass-hidden-config-permitted%env-guard/hookoff.py%s/^                if environment_of(invocation) or earlier:$/                if False:/%AG-284.8%caught
env-bypass-settings-folder-permitted%env-guard/hookoff.py%s/^    return any(names_folder(.*$/    return False/%AG-284.9%caught
env-bypass-installer-permitted%env-guard/hookoff.py%s/^            if runs_installer(line, at, invocation, values):$/            if False:/%AG-284.9%caught
env-bypass-cd-not-followed%env-guard/shellread.py%s/^            for target in moved_by(readings, home):$/            for target in []:/%AG-284.4 AG-284.9%caught
env-bypass-wrapper-permitted%no-git-hook-off.sh%s/^      CARRIED=1$/      :/%AG-284.15%caught
env-bypass-traced%no-git-hook-off.sh%s/^set +x$/:/%AG-284.14%caught
env-edit-settings-folder-permitted%no-git-hook-off-edit.sh%s/^    \*\/\.agent-guards\/\*)$/    *\/.agent-guards-none\/*)/%AG-284.10%caught
env-edit-git-folder-config-permitted%no-git-hook-off-edit.sh%s/^    \*\/\.git\/config|.*) return 0 ;;$/    __none__) return 0 ;;/%AG-284.10%caught
env-edit-bare-config-permitted%no-git-hook-off-edit.sh%s/^      if \[ -f "$dir\/HEAD" \] .*$/      if false; then/%AG-284.10%caught
env-edit-links-not-followed%no-git-hook-off-edit.sh%s/^REAL=$(resolved "$ABS")$/REAL=$ABS/%AG-284.10%caught
env-edit-linked-user-config-permitted%no-git-hook-off-edit.sh%s/ && \[ "$path" != "$(resolved "$user")" \]//%AG-284.10%caught
env-gh-git-taken-to-write-anywhere%env-guard/ghtext.py%s/^        return path\.startswith(os\.path\.realpath(tree) + os\.sep)$/        return True/%AG-284.5%caught
env-gh-awk-always-a-reader%env-guard/ghtext.py%s/^        return not any(">" in word\.shape() for word in invocation\.words\[1:\])$/        return True/%AG-284.5%caught
env-gh-indexed-field-taken-as-text%env-guard/ghtext.py%s/^    name = key\.partition("\[")\[0\]$/    name = key/%AG-284.4%caught
env-gh-partly-written-query-refused%env-guard/ghtext.py%s/^    return shape if lead\.startswith(("{", "query")) else None$/    return None/%AG-284.4%caught
env-bypass-naming-the-installer-runs-it%env-guard/hookoff.py%s/^    program, rest = invocation\.words\[0\], invocation\.words\[1:\]$/&\n    if any(installer(word) for word in rest): return True/%AG-284.9%caught
env-gh-unparsed-command-permitted%env-guard/ghtext.py%s/^        raise Refused("the command could not be read:.*$/        return 0/%AG-284.4%caught
env-gh-release-tag-and-labels-not-compared%env-guard/ghtext.py%s/^            self\.release_positionals(verb, positionals)$/            pass/%AG-284.1%caught
env-gh-env-folder-not-followed%env-guard/shellread.py%s/options_of(r, "env", "-C", "--chdir") + /[] + /%AG-284.4%caught
env-read-arithmetic-after-reserved-word%env-guard/shellread.py%s/^                if self\.peek(1) == "(" and not behind(command\.words, ("for",)) \\$/                if self.peek(1) == "(" and not command.words \\/%AG-284.1 AG-284.7%caught
env-read-subshells-taken-as-arithmetic%env-guard/shellread.py%s/^            if opener == "(" and c == ")" and depth == 2 and self\.peek(1) != ")":$/            if False:/%AG-284.1 AG-284.7%caught
env-read-dollar-bracket-unread%env-guard/shellread.py%s/^        if following == "\[":$/        if False:/%AG-284.1 AG-284.7%caught
env-read-subscript-unread%env-guard/shellread.py%s/^            literal = \[taken for taken in \[self\.subscript()\] if taken\]$/            literal = []/%AG-284.1 AG-284.7%caught
env-read-case-after-reserved-word%env-guard/shellread.py%s/^                rest = behind(command\.words)$/                rest = command.words/%AG-284.1 AG-284.7%caught
env-read-for-case-taken-for-case%env-guard/shellread.py%s/^RESERVED = ("!", /RESERVED = ("for", "!", /%AG-284.1%caught
env-read-heredoc-continuation%env-guard/shellread.py%s/^                while not quoted and stop < self\.end and .*$/                while False:/%AG-284.1 AG-284.7%caught
env-read-array-comment%env-guard/shellread.py%s/^                    if self\.peek() == "#" and self\.text\[self\.at - 1\] in .*$/                    if False:/%AG-284.1%caught
env-read-braces-not-expanded%env-guard/shellread.py%s/^                    command\.words\.extend(braced(word))$/                    command.words.append(word)/%AG-284.1 AG-284.7 AG-284.9%caught
env-read-braces-unbounded%env-guard/shellread.py%s/^        if len(out) + len(left) > BRACED:$/        if False:/%AG-284.4%caught
env-read-shell-payload-not-taken%env-guard/shellread.py%s/^    if invocation\.name not in SHELLS:$/    if True:/%AG-284.15%caught
env-read-shell-syntax-check-judged%env-guard/shellread.py%s/^        if "n" in shape:$/        if False:/%AG-284.15%caught
env-read-c-in-a-cluster%env-guard/shellread.py%s/^        given = given or "c" in shape$/        given = given or shape == "-c"/%AG-284.15%caught
env-read-shell-option-value%env-guard/shellread.py%s/^        at += 2 if shape\[-1\] in "oO" else 1$/        at += 1/%AG-284.15%caught
env-read-shell-standard-input%env-guard/shellread.py%s/^    fed = \[r\.text() or r\.body for r in invocation\.command\.redirects .*$/    fed = []/%AG-284.15%caught
env-gh-array-permitted%env-guard/ghtext.py%/^    def subcommand/,/^    def added_arguments/s/^        if any(w\.spreads() for w in args):$/        if False:/%AG-284.4%caught
env-gh-api-array-permitted%env-guard/ghtext.py%/^    def api(self, args):/,/^    def field_parts/s/^        if any(w\.spreads() for w in args):$/        if False:/%AG-284.4%caught
env-gh-quoted-extra-argument-permitted%env-guard/ghtext.py%s/^        if len(positionals) > spec\["positionals"\]:$/        if len(positionals) > spec["positionals"] and dynamic:/%AG-284.4%caught
env-gh-unquoted-argument-alone%env-guard/ghtext.py%s/^        elif dynamic and (not any(name not in ("repo", "help") for name, _, _ in options)$/        elif dynamic and (False/%AG-284.4%caught
env-gh-unquoted-argument-after-a-number%env-guard/ghtext.py%s/^                          or spec\["positionals"\] == MANY and positionals\[0\]\.value() is not None):$/                          or False):/%AG-284.4%caught
env-gh-api-unwritten-word-permitted%env-guard/ghtext.py%s/^        elif any(w\.splits() and all(p\.value() is None for p in w\.parts) for w in positionals):$/        elif False:/%AG-284.4%caught
env-gh-address-value-permitted%env-guard/ghtext.py%s/^        if address_holds_text_unwritten(endpoint):$/        if False:/%AG-284.4%caught
env-gh-address-name-refused%env-guard/ghtext.py%s/^                if unwritten and not (equals and not_text(key)):$/                if unwritten:/%AG-284.4%caught
env-gh-asset-unwritten-permitted%env-guard/ghtext.py%s/^                elif asset\.parts\[-1\]\.value() is None:$/                elif False:/%AG-284.4%caught
env-gh-too-large-permitted%env-guard/ghtext.py%s/^            if len(data) > FILE_LIMIT:$/            if False:/%AG-284.4%caught
env-gh-target-pattern-not-matched%env-guard/ghtext.py%s/^        elif word\.value() is None or word\.globs():$/        elif False:/%AG-284.5%caught
env-gh-unwritten-source-name%env-guard/ghtext.py%s/^            tail = source\.parts if source\.value() is None else \[$/            tail = [] if False else [/%AG-284.5%caught
env-gh-folder-target-taken-as-file%env-guard/ghtext.py%s/^        if not plain\[-1\]\.shape()\.endswith("\/"):$/        if True:/%AG-284.5%caught
env-gh-first-write-taken-as-certain%env-guard/ghtext.py%s/^        candidates = \[path\] + .*$/        if written and all(w.at < self.at for w in written):\n            return None\n&/%AG-284.5%caught
env-gh-rewritten-file-not-explained%env-guard/ghtext.py%s/^    if any(piece\.rewritten for piece, _, _ in found):$/    if False:/%AG-284.5%caught
env-gh-tree-change-by-gh-unseen%env-guard/ghtext.py%s/^GH_TREE_CHANGES = .*$/GH_TREE_CHANGES = () and (/%AG-284.5%caught
env-gh-download-unseen%env-guard/ghtext.py%s/^GH_DOWNLOADS = .*$/GH_DOWNLOADS = () and (/%AG-284.5%caught
env-gh-download-folder-ignored%env-guard/ghtext.py%s/^            folder, named = shellread\.joined(folder, word, self\.line\.home), True$/            pass/%AG-284.5%caught
env-gh-download-single-file-ignored%env-guard/ghtext.py%s/^        if any(s in ("-O", "--output") or .*$/        if False:/%AG-284.5%caught
env-gh-grep-o-taken-as-output%env-guard/ghtext.py%s/^        if name in NO_OUTPUT_OPTION or first in NO_OUTPUT_OPTION:$/        if False:/%AG-284.5%caught
env-gh-payload-write-permitted%env-guard/ghtext.py%s/^    if wraps_a_write(line) or "--wrapped" in arguments \\$/    if "--wrapped" in arguments \\/%AG-284.15%caught
env-gh-settings-folder-unreadable-read-as-never%env-guard/ghtext.py%/^    except OSError:$/{n;s/return "broken"$/return "never"/}%AG-284.13%caught
env-gh-graphql-file-taken-as-query%env-guard/ghtext.py%s/^                    queries\.append(self\.text_of(path))$/                    queries.append("query")/%AG-284.1%caught
env-gh-graphql-input-taken-as-query%env-guard/ghtext.py%s/^            queries\.append(self\.text_of(word))$/            queries.append("query")/%AG-284.1%caught
env-gh-repo-before-group-unread%env-guard/ghtext.py%s/^                if shape in ("-R", "--repo", "--hostname"):$/                if False:/%AG-284.1%caught
env-gh-alias-of-create-unread%env-guard/ghtext.py%s/^ALIASES = {"new": "create"}$/ALIASES = {}/%AG-284.1%caught
env-gh-revert-text-not-text%env-guard/ghtext.py%s/^    ("pr", "revert"): table(1, text="t\/title b\/body", /    ("pr", "revert"): table(1, text="", /%AG-284.1%caught
env-gh-project-item-text-not-text%env-guard/ghtext.py%s/^        0, text="-\/title -\/body -\/text",$/        0, text="-\/title",/%AG-284.1%caught
env-gh-own-clock-permits%env-guard/ghtext.py%s/^    raise Refused("the check did not finish within .*$/    return/%AG-284.12%caught
env-bypass-own-clock-permits%env-guard/hookoff.py%/^    except TimeoutError:$/,/return 2$/s/return 2$/return 0/%AG-284.12%caught
env-gh-killed-check-permitted%no-env-value-in-gh.sh%s/^  \*) unreadable "the check failed or ran out of time (exit $STATUS)" ;;$/  *) exit 0 ;;/%AG-284.11%caught
env-bypass-killed-check-permitted%no-git-hook-off.sh%s/^  \*) unreadable "the check failed or ran out of time (exit $STATUS)" ;;$/  *) exit 0 ;;/%AG-284.11%caught
env-gh-no-python-permitted%no-env-value-in-gh.sh%s/^  unreadable "python3 is not on PATH"$/  exit 0/%AG-284.11%caught
env-bypass-no-python-permitted%no-git-hook-off.sh%s/^  unreadable "python3 is not on PATH"$/  exit 0/%AG-284.11%caught
env-gh-no-python-loop-read-as-never%no-env-value-in-gh.sh%s/ && \[ ! -L "$HOME\/\.agent-guards" \]//%AG-284.11%caught
env-edit-xdg-config-permitted%no-git-hook-off-edit.sh%s/^\[ -z "${XDG_CONFIG_HOME:-}" \] .*$/:/%AG-284.10%caught
env-edit-named-global-config-permitted%no-git-hook-off-edit.sh%s/^\[ -z "${GIT_CONFIG_GLOBAL:-}" \] .*$/:/%AG-284.10%caught
env-bypass-commands-that-commit-unlisted%env-guard/hookoff.py%s/^COMMITS = frozenset(.*$/COMMITS = frozenset(("commit", "merge", "push"))/%AG-284.8%caught
env-bypass-global-option-values-unskipped%env-guard/hookoff.py%s/^GLOBAL_VALUED = .*$/GLOBAL_VALUED = ("-C",)/%AG-284.7%caught
env-bypass-folder-pattern-unmatched%env-guard/hookoff.py%s/^    if not part\.startswith("\.") or not fnmatch\.fnmatchcase(FOLDER, part):$/    if True:/%AG-284.9%caught
env-bypass-any-dot-pattern-refused%env-guard/hookoff.py%s/^    return re\.split(.*$/    return True/%AG-284.9%caught
env-bypass-quoted-pattern-expanded%env-guard/hookoff.py%s/^    parts = spelled(line\.path(at, word\.globbed())\[0\], values)\.split("\/")$/    parts = spelled(line.path(at, word)[0], values).split("\/")/%AG-284.9%caught
env-bypass-clone-config-permitted%env-guard/hookoff.py%s/^            if sub == "clone" and clone_sets_the_key(args):$/            if False:/%AG-284.8%caught
env-bypass-gh-clone-config-permitted%env-guard/hookoff.py%s/^            if invocation\.name == "gh" and gh_clone_sets_the_key(.*$/            if False:/%AG-284.8%caught
env-bypass-clone-cluster-unread%env-guard/hookoff.py%s/^                if letter == "c":$/                if letter == "c" and index == 1:/%AG-284.8%caught
env-bypass-clone-abbreviation-unread%env-guard/hookoff.py%s/^            if len(name) > 1 and "config"\.startswith(name):$/            if name == "config":/%AG-284.8%caught
env-bypass-spellings-not-sent-to-the-reader%no-git-hook-off.sh%s/^carries -i "$NAMES|.*" || exit 0$/carries -i 'git|\\.agent-guards|install\\.py' || exit 0/%AG-284.8 AG-284.9%caught
env-bypass-payload-not-judged%env-guard/hookoff.py%s/^                found += problems(inner, depth + 1, .*$/                pass/%AG-284.15%caught
env-bypass-payload-environment-dropped%env-guard/hookoff.py%s/environment_of(invocation) + earlier)$/[])/%AG-284.15%caught
env-gh-remove-milestone-on-pr-taken-as-valued%env-guard/ghtext.py%s/^                          switch="-\/remove-milestone"),$/                          switch=""),/%AG-284.1%caught
env-gh-remove-milestone-on-issue-taken-as-valued%env-guard/ghtext.py%s/^        switch="-\/remove-milestone -\/remove-parent -\/remove-type"),$/        switch="-\/remove-parent -\/remove-type"),/%AG-284.1%caught
env-gh-written-surplus-permitted%env-guard/ghtext.py%s/^        if len(positionals) > spec\["positionals"\]:$/        if len(positionals) > spec["positionals"] and any(w.value() is None for w in positionals):/%AG-284.4%caught
env-gh-api-surplus-permitted%env-guard/ghtext.py%s/^        elif len(positionals) > 1 and not any(kind == "unknown" .*$/        elif False:/%AG-284.4%caught
env-gh-api-unknown-value-counted-as-surplus%env-guard/ghtext.py%s/^        elif len(positionals) > 1 and not any(kind == "unknown" .*$/        elif len(positionals) > 1:/%AG-284.4%caught
env-gh-option-as-long-value-taken%env-guard/ghtext.py%s/^                    if value is not None and reads_as_option(spec, value):$/                    if False:/%AG-284.4%caught
env-gh-option-as-short-value-taken%env-guard/ghtext.py%s/^                            if reads_as_option(spec, value):$/                            if False:/%AG-284.4%caught
env-gh-spaced-value-taken-as-option%env-guard/ghtext.py%s/^            and not any(c\.isspace() for c in shape))$/            )/%AG-284.4%caught
env-gh-discussion-unread%env-guard/ghtext.py%s/^GROUPS = ("agent-task", "discussion", /GROUPS = ("agent-task", /%AG-284.1%caught
env-gh-agent-task-unread%env-guard/ghtext.py%s/^GROUPS = ("agent-task", /GROUPS = (/%AG-284.1%caught
env-gh-agent-task-other-names-unread%env-guard/ghtext.py%s/^GROUP_ALIASES = .*$/GROUP_ALIASES = {}/%AG-284.1%caught
env-gh-artifact-command-unread%env-guard/ghtext.py%s/^        while at < len(args) and len(path) < (3 if path == \["issue", "artifact"\] else 2):$/        while at < len(args) and len(path) < 2:/%AG-284.1%caught
env-gh-artifact-file-not-read%env-guard/ghtext.py%s/^                self\.artifact(word)$/                pass/%AG-284.1%caught
env-gh-artifact-link-taken-as-file%env-guard/ghtext.py%s/^        if re\.match(r"https?:\/\/", shape):$/        if False:/%AG-284.1%caught
env-gh-artifact-name-not-text%env-guard/ghtext.py%s/^            self\.inline("an artifact's name", .*$/            pass/%AG-284.1%caught
env-gh-agent-task-description-not-text%env-guard/ghtext.py%s/^                self\.inline("the task description", word, "--from-file")$/                pass/%AG-284.1%caught
env-gh-artifact-download-unseen%env-guard/ghtext.py%s/^ARTIFACT_DOWNLOAD = .*$/ARTIFACT_DOWNLOAD = ()/%AG-284.5%caught
env-gh-compared-only-where-it-starts%env-guard/ghtext.py%s/^    for folder, _ in line\.places:$/    for folder, _ in []:/%AG-284.1%caught
env-gh-unreadable-folder-permitted%env-guard/ghtext.py%s/^            if gh\.pieces and line\.unknown\[at\]:$/            if False:/%AG-284.4%caught
env-gh-unreadable-folder-refuses-without-text%env-guard/ghtext.py%s/^            if gh\.pieces and line\.unknown\[at\]:$/            if line.unknown[at]:/%AG-284.4%caught
env-read-later-absolute-move-not-settling%env-guard/shellread.py%s/^                    unknown = False$/                    pass/%AG-284.4%caught
env-read-home-variable-folder-unread%env-guard/shellread.py%s/^        parts = parts\[1:\]$/        pass/%AG-284.4%caught
env-read-cd-without-folder-unread%env-guard/shellread.py%s/^                targets\.append(Word(\[Part("lit", home)\]))$/                targets.append(None)/%AG-284.4%caught
env-read-builtin-hides-the-command%env-guard/shellread.py%s/^        if name == "builtin" and len(found) > 1:$/        if False:/%AG-284.1 AG-284.8%caught
env-read-wrapper-chain-not-followed%env-guard/shellread.py%s/^            if len(before) > taken:$/            if False:/%AG-284.1 AG-284.8%caught
env-read-further-wrapper-options-unread%env-guard/shellread.py%s/^        options(wrapper)$/        pass/%AG-284.7%caught
env-read-env-split-string-unread%env-guard/shellread.py%s/^            match = SPLIT_STRING\.match(word\.shape()) if wrapper == "env" else None$/            match = None/%AG-284.7 AG-284.8%caught
env-read-env-split-string-in-cluster-unread%env-guard/shellread.py%s/^SPLIT_STRING = re\.compile(r"-\[iv0\]\*S|/SPLIT_STRING = re.compile(r"-S|/%AG-284.8%caught
env-read-env-folder-in-further-reading%env-guard/shellread.py%s/^                        key=lambda given: .*$/                        key=len)/%AG-284.1%caught
env-read-expansion-quote-unpaired%env-guard/shellread.py%s/^                elif c == "'":$/                elif c == "'" and not quoted:/%AG-284.8%caught
env-read-expansion-ansi-quote-unread%env-guard/shellread.py%s/^                elif c == "\$" and self\.peek(1) == "'":$/                elif False:/%AG-284.8%caught
env-bypass-clustered-empty-environment-unseen%env-guard/hookoff.py%s/^EMPTIES = .*$/EMPTIES = re.compile(r"-\\Z|-i\\Z|--ignore-environment\\Z")/%AG-284.8%caught
env-bypass-clustered-unset-unseen%env-guard/hookoff.py%s/^UNSETS = .*$/UNSETS = re.compile(r"(?!)")/%AG-284.8%caught
env-gh-folder-pattern-not-expanded%env-guard/ghtext.py%s/^        matched = \[folder\] if os\.path\.isdir(folder) else list($/        matched = [folder] or list(/%AG-284.1%caught
env-read-tilde-name-not-expanded%env-guard/shellread.py%s/^            path = os\.path\.expanduser(path)$/            pass/%AG-284.1%caught
env-read-previous-folder-taken-as-told%env-guard/shellread.py%s/^    if word\.tilde() and word\.shape()\.startswith("~-"):$/    if False:/%AG-284.4%caught
env-read-pushd-rotation-taken-as-a-folder%env-guard/shellread.py%s/ and not args\[0\]\.shape()\.startswith("+")//%AG-284.4%caught
env-read-known-wrapper-values-unused%env-guard/shellread.py%s/^        out\.insert(0, Invocation(command, found, prefixes, assignments))$/        pass/%AG-284.5%caught
env-gh-further-reading-writes-unseen%env-guard/ghtext.py%s/^    for invocation in readings:$/    for invocation in readings[:1]:/%AG-284.5%caught
env-gh-further-reading-tree-change-unseen%env-guard/ghtext.py%s/ for r in readings):$/ for r in readings[:1]):/%AG-284.5%caught
env-gh-wrapped-further-reading-unasked%env-guard/ghtext.py%s/^                    for reading in found:$/                    for reading in found[:1]:/%AG-284.15%caught
env-gh-wrapped-unreadable-subcommand-permitted%env-guard/ghtext.py%s/^                        if gh\.writing or gh\.problems:$/                        if gh.writing:/%AG-284.15%caught
env-gh-develop-checkout-unseen%env-guard/ghtext.py%s/^GH_TREE_OPTIONS = {("issue", "develop"): .*$/GH_TREE_OPTIONS = {("issue", "develop"): r"(?!)",/%AG-284.5%caught
env-gh-close-delete-branch-unseen%env-guard/ghtext.py%s/^                   ("pr", "close"): .*$/                   ("pr", "close"): r"(?!)",/%AG-284.5%caught
env-gh-merge-delete-branch-unseen%env-guard/ghtext.py%s/^                   ("pr", "merge"): r"--delete-branch.*$/                   ("pr", "merge"): r"(?!)"}/%AG-284.5%caught
env-gh-codespace-copy-unseen%env-guard/ghtext.py%s/("codespace", "cp"), //%AG-284.5%caught
env-gh-skill-writes-unseen%env-guard/ghtext.py%s/^                   ("skill", "install"), ("skill", "update"))$/                   )/%AG-284.5%caught
env-gh-parallel-arguments-permitted%env-guard/ghtext.py%s/in ("parallel", "xargs") for/in ("xargs",) for/%AG-284.4%caught
env-read-parallel-not-a-wrapper%env-guard/shellread.py%s/^MORE_WRAPPERS = ("parallel",)$/MORE_WRAPPERS = ()/%AG-284.7%caught
env-read-find-exec-unread%env-guard/shellread.py%s/^    if invocation\.name == "find":$/    if False:/%AG-284.1 AG-284.7 AG-284.9%caught
env-read-bisect-run-unread%env-guard/shellread.py%s/^        if shapes\[at + 1:at + 2\] == \["run"\]:$/        if False:/%AG-284.7%caught
env-read-submodule-foreach-unread%env-guard/shellread.py%s/^    if subcommand == \["submodule"\]:$/    if False:/%AG-284.7 AG-284.15%caught
env-read-rebase-exec-unread%env-guard/shellread.py%s/^    if subcommand != \["rebase"\]:$/    if True:/%AG-284.7%caught
env-read-parallel-template-unread%env-guard/shellread.py%s/^    if any(basename(w) == "parallel" for w in invocation\.prefixes) and " " in first\.shape():$/    if False:/%AG-284.15%caught
env-bypass-unwritten-git-argument-permitted%env-guard/hookoff.py%s/^            if sub in NO_VERIFY and argument_unwritten(sub, args):$/            if False:/%AG-284.7%caught
env-bypass-array-as-option-value-permitted%env-guard/hookoff.py%s/^        if word\.spreads():$/        if False:/%AG-284.7%caught
env-bypass-long-option-value-counted%env-guard/hookoff.py%s/^            skip = not equals and len(name) > 2 and any(o\.startswith(name) for o in LONG_VALUED\[sub\])$/            skip = False/;/^def argument_unwritten/,/^def resolved/!b%AG-284.7%caught
env-bypass-short-option-value-counted%env-guard/hookoff.py%/^def argument_unwritten/,/^def resolved/s/^                    skip = index == len(shape) - 1$/                    skip = False/%AG-284.7%caught
env-bypass-paths-after-the-separator-counted%env-guard/hookoff.py%/^def argument_unwritten/,/^def resolved/s/^            return False$/            pass/%AG-284.7%caught
env-bypass-assigned-folder-not-resolved%env-guard/hookoff.py%s/^        value = values\.get(match\.group(1) or match\.group(2))$/        value = None/%AG-284.9%caught
env-bypass-backstop-dropped%env-guard/hookoff.py%s/^        if carried and shellread\.wrapper_runs(.*$/        if False:/%AG-284.15%caught
env-gh-backstop-dropped%env-guard/ghtext.py%s/^            and shellread\.wrapper_runs(command, line, arguments\["--wrapper"\]):$/            and False:/%AG-284.15%caught
env-read-message-heredoc-kept%env-guard/shellread.py%s/^        text = text\[:start\] + text\[end:\]$/        pass/%AG-284.3 AG-284.7%caught
env-read-any-command-heredoc-cut%env-guard/shellread.py%s/^            if invocation\.name not in ("gh", "git"):$/            if False:/%AG-284.15%caught
env-read-any-git-command-takes-a-message%env-guard/shellread.py%s/^    if invocation\.name == "git" and not {"commit", "tag"} & set(shapes):$/    if False:/%AG-284.15%caught
env-read-any-gh-command-takes-a-message%env-guard/shellread.py%s/^    return any(a in MESSAGE_FILES and b == "-" .*$/    return True/%AG-284.15%caught
env-read-attached-message-option-unread%env-guard/shellread.py%s/"--body-file=-", "--file=-", "--notes-file=-"/"--no-such=-"/%AG-284.3%caught
env-read-field-message-unread%env-guard/shellread.py%s/shape\.endswith("=@-") or //%AG-284.3%caught
env-read-substituted-message-kept%env-guard/shellread.py%s/^                        found += part\.commands\[0\]\.redirects$/                        pass/%AG-284.3%caught
env-read-unquoted-heredoc-taken-as-text%env-guard/shellread.py%s/^            if quoted:$/            if True:/%AG-284.15%caught
env-read-positions-of-another-text%env-guard/shellread.py%s/^                if self\.whole:$/                if True:/%AG-284.15%caught
env-read-failed-wrapper-grep-permits%env-guard/shellread.py%s/^    return asked\.returncode != 1$/    return asked.returncode == 0/%AG-284.3%caught
env-read-lone-hyphen-taken-as-a-script%env-guard/shellread.py%s/^        if shape in ("-", "--"):$/        if shape == "-":\n            return []\n        if shape == "--":/%AG-284.7%caught
env-gh-quoted-attached-command-unseen%no-env-value-in-gh.sh%s/ "$SPACED" | grep / | grep /%AG-284.15%caught
env-gh-escape-next-to-gh-unseen%no-env-value-in-gh.sh%s/^  || printf .*grep -qE .*gh.*$/  || false/%AG-284.15%caught
env-gh-echo-behind-xargs-taken-as-written%env-guard/ghtext.py%s/^        if redirect\.fd in (None, 1) and not added:$/        if redirect.fd in (None, 1):/%AG-284.5%caught
env-gh-perl-digit-hides-in-place%env-guard/ghtext.py%s/in ("sed", "perl") and any(re\.match(r"-\[A-Za-z0-9\]\*i|--in-place", a\.shape())$/in ("sed", "perl") and any(re.match(r"-[A-Za-z]*i|--in-place", a.shape())/%AG-284.5%caught
env-bypass-perl-digit-hides-in-place%env-guard/hookoff.py%s/r"-\[A-Za-z0-9\]\*i|--in-place"/r"-[A-Za-z]*i|--in-place"/%AG-284.9%caught
env-gh-pattern-folders-uncapped%env-guard/ghtext.py%s/^        if len(matched) > MATCHES:$/        if False:/%AG-284.4%caught
env-bypass-assigned-variable-only-for-folders%env-guard/hookoff.py%s/^        readings = readings + assigned_readings(readings, values)$/        pass/%AG-284.7%caught
env-bypass-assigned-value-not-split%env-guard/hookoff.py%s/^            if word\.splits() and re\.search(r"\\s", given\.shape()):$/            if False:/%AG-284.7%caught
env-bypass-assigned-installer-not-spelled%env-guard/hookoff.py%s/^        return word is not None and spelled(line\.path(at, word)\[0\], values)\.endswith($/        return word is not None and line.path(at, word)[0].endswith(/%AG-284.9%caught
env-bypass-variable-with-an-operator-unread%env-guard/hookoff.py%s/(?::?\[?=-\]\[^}\]\*)?//%AG-284.9%caught
env-bypass-no-python-refuses-any-pattern%no-git-hook-off.sh%s/^  carries -i "$NAMES" || exit 0$/  :/%AG-284.11%caught
env-bypass-no-python-folder-pattern-unseen%no-git-hook-off.sh%s/^\(NAMES=.*\)|\\\.ag\[^.*'$/\1'/%AG-284.11%caught
env-read-foreach-options-dropped-everywhere%env-guard/shellread.py%s/^        command = list(rest\[inner\.index("foreach") + 1:\])$/        command = [w for w in rest[inner.index("foreach") + 1:] if not w.shape().startswith("-")]/%AG-284.7%caught
env-bypass-backstop-n-wants-a-blank%no-git-hook-off.sh%s/\*n\[A-Za-z\]\*\(.*\)\[^-A-Za-z0-9_\])'/*n[A-Za-z]*\1[[:space:]])'/%AG-284.15%caught
env-bypass-config-env-attached-permitted%env-guard/hookoff.py%s/^        elif shape\.startswith("--config-env="):$/        elif False:/%AG-284.8%caught
reread-not-made%lib/command-scan.sh%s/for (k = 1; k <= nagain; k++) { cut(again\[k\], 1); emit(again\[k\]) }/nagain = 0/%AG-199.1 AG-199.2%caught
reread-backtick-closes-nothing%lib/command-scan.sh%s/else if (against \&\& (c == ")" || c == "`")) reads\[i\] = against/else if (against \&\& c == ")") reads[i] = against/%AG-199.1%caught
reread-substitution-dropped-not-written-as-dollar%lib/command-scan.sh%s/before\[++nbefore\] = substr(line, from, i - from) "\$"/before[++nbefore] = substr(line, from, i - from)/%AG-199.3%caught
reread-head-taken-from-every-substitution%lib/command-scan.sh%s/if (fresh) { before/if (1) { before/%AG-199.1 AG-199.5%caught
reread-command-ends-at-a-paren%lib/command-scan.sh%s/else if (c != "(") { ends\[++nends\] = i/else { ends[++nends] = i/%AG-199.1%caught
reread-command-start-never-moves%lib/command-scan.sh%s/ends\[++nends\] = i; from = i + 1; fresh = 1; crossed = 1/ends[++nends] = i/%AG-199.1%caught
reread-once-a-command%lib/command-scan.sh%s/used\[reads\[p\]\] >= 8/used[reads[p]] >= 1/%AG-199.1%caught
reread-bound-one-higher%lib/command-scan.sh%s/used\[reads\[p\]\] >= 8/used[reads[p]] >= 9/%AG-199.5%caught
reread-unbounded%lib/command-scan.sh%s/used\[reads\[p\]\] >= 8/0/%AG-199.4 AG-199.5%caught
reread-runs-to-the-end-of-the-line%lib/command-scan.sh%s/upto = e <= nends ? ends\[e\] : length(line) + 1$/upto = length(line) + 1/%AG-199.4%caught
reread-counts-a-cut-with-no-quote%lib/command-scan.sh%s/^        if (index(seg, "\\042") == 0 \&\& .*) continue$//%AG-199.1%caught
reread-read-against-a-later-command%lib/command-scan.sh%s/if (crossed) { against = 0; crossed = 0 }/crossed = 0/%AG-199.3%caught
reread-separator-in-a-nesting-drops-the-command%lib/command-scan.sh%s/if (c == ")" || c == "`") { crossed = 0; /if (c == ")" || c == "`") { /%AG-199.1%caught
reread-cut-with-a-separator-behind-it-not-read%lib/command-scan.sh%s/if (index(seg, "\\042") == 0 \&\& (k == ncut.*) continue$/if (index(seg, "\\042") == 0) continue/%AG-199.1%caught
reread-value-with-nothing-behind-it-read%lib/command-scan.sh%s/if (q == 0 || substr(rest, q + 1) ~ \/^\[ \\t\]\*$\/) continue/if (q == 0) continue/%AG-199.4%caught
reread-nothing-read-from-inside%lib/command-scan.sh%s/ninside < 15; k++/ninside < 0; k++/%AG-199.1%caught
reread-one-fewer-read-from-inside%lib/command-scan.sh%s/ninside < 15; k++/ninside < 14; k++/%AG-199.1%caught
reread-one-more-read-from-inside%lib/command-scan.sh%s/ninside < 15; k++/ninside < 16; k++/%AG-199.5%caught
reread-plain-substitution-uses-the-budget%lib/command-scan.sh%s/^        if (match(seg, .*) continue$//%AG-199.1%caught
reread-backtick-begins-no-text%lib/command-scan.sh%s/opens\[++nopens\] = i + 1 }$/nopens += 0 }/%AG-199.1%caught
reread-from-inside-past-where-it-closes%lib/command-scan.sh%s/ || began\[reads\[p\]\] >= limit) continue/) continue/%AG-199.4%caught
reread-from-inside-unbounded%lib/command-scan.sh%s/most = nagain + 8$/most = nagain + 8000/%AG-199.4%caught
MUTATIONS
)

# The two self-tests above are this harness's own evidence, and they are rows of
# the same registry rather than a mode of their own, so they are run by exactly
# the code the real mutations are. Their ids begin `selftest-`, which is what
# lets the outcome field be theirs alone.
#
# The first breaks the harness's trust in its own edit: its anchor is a variable
# name that appears nowhere, so the file comes back byte-identical and the
# expected outcome is `did-not-apply`. Without it, an edit whose anchor had moved
# would be reported as a mutation nothing caught, or worse as one everything
# caught, and this file would be measuring nothing.
#
# The second breaks the trust in the fourth field: it is the `nohup` mutation
# above, which this harness is separately shown to catch, registered against
# GH-100 -- the session report's classification of branches, which that edit
# cannot reach. The expected outcome is `survived`, and what it establishes is
# that `caught` is being read off the requirement IDs named and not off the run
# being red. A harness that reported caught whenever anything anywhere went red
# would pass every other row here and fail this one.

# The working copy. A directory of its own under the temporary one, so that the
# copy is made by name rather than into a directory that already exists.
#
# MADE BEFORE `--list` AND NOT AFTER IT (#193). `--list` copies the tree here
# and writes each row's edited text to a scratch file beside it, so it needs the
# same answer a run does to the question below, whether that directory is
# anywhere near .claude/hooks/ -- asked here, once, for both, rather than beside
# `--list` a second time. It makes one copy, where pass two makes a fresh one
# for each row, because it writes nothing into it.
WORK_ROOT=$(mktemp -d) || { echo "mutate-hooks.sh: mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$WORK_ROOT"' EXIT
WORK="$WORK_ROOT/hooks"
RUN_OUT="$WORK_ROOT/matrix"

# NEVER THE REPOSITORY'S OWN HOOKS, asked before the first delete and not after
# it: this is the one question whose wrong answer would destroy the files it is
# asked about. $WORK never changes after this, so asking once is asking it of
# every copy below.
#
# Three questions, and the first is subsumed by the second: equality is
# containment with nothing after the slash. It is asked separately all the same,
# because the two have different causes and a refusal a reader cannot act on is
# half a refusal -- "it IS the hooks directory" and "it is inside it" are found
# and fixed differently. The -ef clause is not redundant with either: it asks the
# filesystem rather than the spelling, so a symlink or a bind mount that resolves
# two ways is refused by it and by nothing else.
mkdir "$WORK" || { echo "mutate-hooks.sh: $WORK could not be made" >&2; exit 1; }
WORK_REAL=$(cd "$WORK" && pwd -P) || exit 1
SRC_REAL=$(cd "$SRC" && pwd -P) || exit 1
if [ "$WORK_REAL" = "$SRC_REAL" ] || [ "$WORK" -ef "$SRC" ]; then
  echo "mutate-hooks.sh: the working copy $WORK_REAL IS the repository's own hooks directory; refusing to mutate it" >&2
  exit 1
fi
# And neither inside the other. $TMPDIR is read by mktemp and can name anything,
# so a temporary directory under .claude/hooks/ would otherwise have `cp -a` copy
# the hooks into themselves and the run edit files under the directory it is
# meant not to touch. The other way round is the same mistake spelled
# differently.
case "$WORK_REAL/" in "$SRC_REAL"/*)
  echo "mutate-hooks.sh: the working copy $WORK_REAL is inside the repository's hooks directory; refusing" >&2
  exit 1 ;;
esac
case "$SRC_REAL/" in "$WORK_REAL"/*)
  echo "mutate-hooks.sh: the repository's hooks directory is inside the working copy $WORK_REAL; refusing" >&2
  exit 1 ;;
esac

hooks_copy() {  # hooks_copy -- a fresh, unmutated copy at $WORK
  rm -rf "$WORK" || return 1
  cp -a "$SRC" "$WORK" || return 1
}

# What .claude/hooks/ holds, before and after. Every entry's type, mode, path and
# symlink target, and then every file's contents: a file added or removed, a mode
# changed, a file replaced by a symlink to it, a symlink repointed, and an edit
# all move the sum. Paths are relative to the directory, so the sum says nothing
# about where it was taken.
#
# An empty or failed listing returns nothing AND a non-zero status, and the
# caller reads the status. A sum that is empty on both sides would otherwise
# compare equal, which is this check passing for the reason it exists to catch.
#
# Three things here are one line each and were all absent when this was first
# written, which Bertan's review of PR #142 found: -mindepth 1, without which
# `find` always emits `.` and the emptiness guard below can never fire; `%l`,
# without which a symlink retargeted from one file in the tree to another leaves
# the sum where it was; and `-r` on xargs, without which a tree holding no
# regular files runs sha256sum with no arguments, which reads stdin and succeeds.
tree_sum() {  # tree_sum <dir>
  local listing sums
  listing=$(cd "$1" && find . -mindepth 1 -printf '%y %m %P -> %l\n' | LC_ALL=C sort) || return 1
  [ -n "$listing" ] || return 1
  sums=$(cd "$1" && find . -mindepth 1 -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum) || return 1
  [ -n "$sums" ] || return 1
  printf '%s\n%s\n' "$listing" "$sums" | sha256sum | cut -d' ' -f1
}

if [ -n "$LIST" ]; then
  # WHAT .claude/hooks/ HOLDS BEFORE `--list` TOUCHES ANYTHING, compared with
  # what it holds after, exactly as a run compares them (#193). The sandbox and
  # the scratch file are why nothing should move; this is what says nothing did.
  LIST_SUM_BEFORE=$(tree_sum "$SRC") || {
    echo "mutate-hooks.sh: $SRC could not be summed, so nothing below could say --list left it alone" >&2
    exit 1
  }
  # THE COPY EVERY ROW IS ASKED OF, made the way pass two makes its own, so that
  # whether a target is writable is asked where pass two asks it (review of PR
  # #350). Nothing writes into it, so one serves every row.
  hooks_copy || { echo "mutate-hooks.sh: the working copy could not be made" >&2; exit 1; }
  # --costs prints its own lines and none of the table's, which go nowhere.
  # Descriptor 3 is where its lines go, and stderr stays where it was.
  if [ -n "$COSTS" ]; then exec 3>&1 >/dev/null; fi
  COST_LINES=()
  declare -A UNTIMED=()  # the files a row that runs needs, with no time
  printf '%-52s %-26s %-16s %-10s %s\n' 'MUTATION' 'FILE' 'EXPECTED' 'EDIT' 'REQUIREMENTS'
  # The counts are printed rather than restated in prose anywhere, which is the
  # whole of #107's complaint applied to this file's own header: the previous
  # version characterised the registry in four documents and got the number
  # wrong in all four. #148 finished that -- the header states none of these and
  # points here instead, and check-hooks.sh's #148 checks compare the two figures
  # below against a derivation of each it makes for itself.
  ROWS=0
  REAL=0
  SELFTESTS=0
  ROW_RUNS=0        # runs of a row's own files
  WHOLE_RUNS=1      # under --whole-suite: the baseline, and each row whose edit applies
  SECONDS_NEEDED=0  # what the row runs and the healthy runs take, by the table
  declare -A SETS=()  # each distinct set of files among the row runs
  UNTAGGED=0
  load_tags
  load_seconds
  FAULTS=0
  MISMATCHES=0
  FILES=
  IDS=
  while IFS='%' read -r id file edit reqs want; do
    [ -n "$id" ] || continue
    ROWS=$((ROWS + 1))
    # A PASS IS NOT ONE RUN PER ROW, and the EDIT column is what takes rows off
    # the count. A row pass one refuses never reaches a run, which this count
    # asked nothing about until Bertan's review of PR #183: a single malformed
    # row made it one run more than the pass performs. Nor does a row whose edit
    # fails, or leaves its file as it was -- and those were read off the
    # DECLARED outcome until #193, so a row whose anchor had rotted was counted
    # as a run it would never get. Now the edit is applied, through row_apply,
    # which is what pass two edits the copy with, and a row counts only when
    # its edit changes its file.
    #
    #   applies    the edit changes its file; pass two runs the suite on it,
    #              unless the row is an error of AG-311's
    #   unchanged  the edit leaves its file as it was; pass two reports
    #              did-not-apply and runs nothing
    #   fault      pass one refuses the row, or the target is not a writable
    #              regular file, or sed failed -- the sandbox refusing a `w`,
    #              `r` or `e` among the ways; the reason is on the next line
    #
    # Nothing is applied to a row pass one refuses: its target may name a file
    # outside the hooks directory, and there is nothing to learn by reading it.
    FAULT=$(row_fault "$id" "$file" "$edit" "$reqs" "$want")
    if [ -n "$FAULT" ]; then
      GOT=fault
    elif ! FAULT=$(row_apply "$WORK/$file" "$edit" "$file in the working copy" 2>&1 >"$WORK_ROOT/mutated"); then
      GOT=fault
    elif cmp -s "$WORK/$file" "$WORK_ROOT/mutated"; then
      GOT=unchanged
    else
      GOT=applies
      WHOLE_RUNS=$((WHOLE_RUNS + 1))
    fi
    # A row naming a requirement no check file is tagged with runs nothing.
    ROW_UNTAGGED=
    ROW_COST=0
    ROW_NEEDS=-
    if [ "$GOT" != fault ]; then
      row_files "$reqs"
      if [ "$GOT" = applies ] && [ -z "$ROW_UNTAGGED" ] && [ -n "$ROW_FILES" ]; then
        ROW_RUNS=$((ROW_RUNS + 1))
        SETS[$ROW_FILES]=1
        run_seconds "$ROW_FILES"
        SECONDS_NEEDED=$((SECONDS_NEEDED + RUN_SECONDS))
        ROW_COST=$RUN_SECONDS
        ROW_NEEDS=$ROW_FILES
        for name in $ROW_FILES; do [ -n "${SECONDS_OF[$name]-}" ] || UNTIMED[$name]=1; done
      fi
    fi
    COST_LINES+=("row"$'\t'"$id"$'\t'"$ROW_COST"$'\t'"$ROW_NEEDS")
    case "$id" in
      selftest-*) SELFTESTS=$((SELFTESTS + 1)) ;;
      *) REAL=$((REAL + 1))
         FILES="$FILES$file
"
         for r in $reqs; do IDS="$IDS$r
"; done ;;
    esac
    printf '%-52s %-26s %-16s %-10s %s\n' "$id" "$file" "$want" "$GOT" "$reqs"
    # AND WHEN THE EDIT DOES NOT DO WHAT THE ROW DECLARES, it says so on the
    # row, which is where a rotted anchor now surfaces, with no run made. A
    # fault is marked with its reason instead; its declared outcome is not
    # judged, since pass two never gets as far as reporting one.
    if [ "$GOT" = fault ]; then
      FAULTS=$((FAULTS + 1))
      printf '    ^ fault: %s\n' "$FAULT"
    else
      case "$want:$GOT" in
        caught:applies|survived:applies|did-not-apply:unchanged) ;;
        *:applies) MISMATCHES=$((MISMATCHES + 1))
           printf '    ^ declared %s, and the edit changes %s\n' "$want" "$file" ;;
        *) MISMATCHES=$((MISMATCHES + 1))
           printf '    ^ declared %s, and the edit leaves %s as it was\n' "$want" "$file" ;;
      esac
    fi
    if [ -n "$ROW_UNTAGGED" ]; then
      UNTAGGED=$((UNTAGGED + 1))
      printf '    ^ not-asked: no check file is tagged with %s\n' "$ROW_UNTAGGED"
    fi
  done <<< "$MUTATIONS"
  echo
  printf '%s rows: %s real mutations against %s files, naming %s requirement IDs, and %s self-tests\n' \
    "$ROWS" "$REAL" \
    "$(printf '%s' "$FILES" | sort -u | grep -c .)" \
    "$(printf '%s' "$IDS" | sort -u | grep -c .)" \
    "$SELFTESTS"
  # WHAT A ROW MAY NAME INTO, which is the denominator the header used to write
  # out beside the numerator. The fourth field is only ever an ACTIVE
  # requirement -- a retired or superseded one has no covering check, so a row
  # naming it would report `survived` on every run for ever and read as a defect
  # in the hooks rather than in the row, which is why check-hooks.sh's registry
  # audit refuses one. Counted by ID rather than by line, so that an entry
  # carrying the field twice counts once, and read from beside this script
  # because that is the requirements.md, and the requirements/ beside it, that
  # this registry's rows are judged against.
  # The status line is matched the way that audit matches it, whitespace either
  # side of the word tolerated -- two readings of one field that disagree about
  # a trailing space are a defect waiting to happen.
  #
  # SECTION-AWARE, because requirements.md is not all entries. Its `##` headings
  # divide it, and only three of them hold requirements; `## Provenance` holds
  # `### #37.1` criteria and the sections above hold prose. Reading `### `
  # anywhere, and never clearing the id at a `##` boundary, counted a stray
  # `- status: active` in a later section against whichever heading was last
  # seen -- and check-hooks.sh's #148 check made the same mistake, so the two
  # agreed and were wrong together, which is the one failure its own comment
  # says a doubled program cannot find. Bertan's review of PR #183. The section
  # rule is check-hooks.sh's REQUIREMENTS_AWK, which is the canonical reader of
  # this file, and the check compares this count against that reader's own.
  #
  # AND THE SPLIT SET BESIDE IT, which is where every `GH-` entry is (#200): one
  # file per ID under requirements/, each holding one entry and no `##` heading,
  # so each opens as a section that holds requirements. Listed here rather than
  # by `requirements_split` in checks/library.sh, which this script cannot source;
  # the order does not matter to a count, and every name in the directory is
  # read, as there, so a misnamed file is counted rather than skipped. Regular
  # files only, as there too: mawk aborts on a directory, and check-hooks.sh's
  # canonical reader is what names one.
  REQ_SPLIT=()
  if [ -d "$SRC/requirements" ]; then
    for f in "$SRC"/requirements/*; do [ -f "$f" ] && REQ_SPLIT+=("$f"); done
  fi
  ACTIVE=$(awk '
    FNR == 1 && FILENAME != ARGV[1] { part = "req"; id = "" }
    /^## / { id = ""; part = ($0 ~ /^## (User stories|Functional requirements|Boundary issues)$/) ? "req" : "other"; next }
    /^### / { id = (part == "req") ? $2 : ""; next }
    id != "" && /^- status:[ \t]*active[ \t]*$/ { active[id] = 1 }
    END { n = 0; for (i in active) n++; print n + 0 }' "$SRC/requirements.md" ${REQ_SPLIT[@]+"${REQ_SPLIT[@]}"})
  # Stderr is NOT discarded. It was, in the commit that fixed the same mistake
  # one file over -- so why the read failed (mawk aborting on a directory, a
  # permission error) was thrown away, and since `--list` exits 0 whatever it read,
  # check-hooks.sh's capture never printed it either: the suite went red with no
  # reason attached. Bertan's review of PR #183. It goes to this command's own
  # stderr, which that capture keeps.
  # Nothing read is not zero, and it is not a count either. An unreadable or
  # renamed file would otherwise print `0 requirements ... are active`, which
  # reads like a measurement and is none -- the shape this whole file exists to
  # argue against. The failure says so in a line of its own, carrying none of
  # the words check-hooks.sh's #148 check reads the figure out of, so that check
  # goes red rather than picking a number out of an apology.
  if [ -n "$ACTIVE" ] && [ "$ACTIVE" != 0 ]; then
    printf '%s requirements in requirements.md and requirements/ are active, which is what a row may name\n' "$ACTIVE"
  else
    printf 'NO ACTIVE REQUIREMENT WAS READ OUT OF requirements.md AND requirements/, so how many a row may name is not known here\n'
  fi
  # THE RUN COUNT, AND NO HEDGE ON IT, because the reason for the one it carried
  # is gone. It was a prediction off the table that counted rows whose edit was
  # DECLARED to apply, and it said `at most` here, since only a run could see
  # an anchor that had rotted, a target the copy could not write, or a `sed`
  # that failed -- Bertan's review of PR #183 found the caveat in the header and
  # GH-148 and missing from this line, the one a person actually reads. Each of
  # those is now seen above, on its row, and counted out (#193). check-hooks.sh
  # reads the figure by the words `runs of check-hooks.sh for a whole-registry
  # pass`, so a rewording keeps them.
  printf '%s rows whose edit does not do what the row declares, and %s faults; each is marked on its own line above\n' \
    "$MISMATCHES" "$FAULTS"
  printf '%s rows naming a requirement no check file is tagged with; each is marked on its own line above\n' \
    "$UNTAGGED"
  # HOW MANY HEALTHY RUNS depends on how the rows are dealt to jobs, since each
  # job pays for its own sets of files, so the case counted is said (AG-311).
  HEALTHY_NEEDED=${#SETS[@]}
  for set_of in ${SETS[@]+"${!SETS[@]}"}; do
    run_seconds "$set_of"
    SECONDS_NEEDED=$((SECONDS_NEEDED + RUN_SECONDS))
  done
  printf '%s runs of check-hooks.sh for a whole-registry pass in one invocation: %s row runs, each of the row'\''s own check files, and %s healthy runs, one per distinct set of files\n' \
    "$((ROW_RUNS + HEALTHY_NEEDED))" "$ROW_RUNS" "$HEALTHY_NEEDED"
  printf 'rows dealt to several jobs pay for the healthy run of a set in each job that holds a row of it\n'
  # AND WHAT THAT COSTS, derived from the table rather than rounded into the
  # header. The half-minute added before the divide rounds the minutes rather
  # than truncating them: a budget that is short costs somebody an afternoon.
  printf 'about %s minutes for that pass, from the seconds per check file measured on %s; re-measure them, they are not derived\n' \
    "$(( (SECONDS_NEEDED + 30) / 60 ))" "$FILE_SECONDS_ON"
  UNLISTED=
  while read -r name; do
    [ -n "${SECONDS_OF[$name]-}" ] || UNLISTED+="${UNLISTED:+ }$name"
  done < <(check_files)
  [ -z "$UNLISTED" ] \
    || printf 'no time in the table for %s, each counted at %s s\n' "$UNLISTED" "$NEW_FILE_SECONDS"
  printf 'with --whole-suite, %s runs and about %s minutes, at the %s s a run measured on %s, and about %s minutes while other sessions run this suite beside it, at the %s s a run measured under that load\n' \
    "$WHOLE_RUNS" "$(( (WHOLE_RUNS * MEASURED_SECONDS_PER_RUN + 30) / 60 ))" \
    "$MEASURED_SECONDS_PER_RUN" "$MEASURED_ON" \
    "$(( (WHOLE_RUNS * MEASURED_SECONDS_UNDER_LOAD + 30) / 60 ))" \
    "$MEASURED_SECONDS_UNDER_LOAD"
  # THE ONE THING `--list` EXITS NON-ZERO FOR: .claude/hooks/ moved under it. A
  # fault or a row that does not do what it declares is marked above and is not
  # a failure here -- check-hooks.sh's GH-193 check is what goes red on those.
  # An empty sum after is a failure too, for the reason tree_sum gives.
  LIST_SUM_AFTER=$(tree_sum "$SRC") || LIST_SUM_AFTER=
  if [ -z "$LIST_SUM_AFTER" ] || [ "$LIST_SUM_BEFORE" != "$LIST_SUM_AFTER" ]; then
    echo "mutate-hooks.sh: .claude/hooks/ changed while --list ran" >&2
    echo "       before $LIST_SUM_BEFORE" >&2
    echo "       after  $LIST_SUM_AFTER" >&2
    exit 1
  fi
  # --costs LEAVES HERE, before the check below, which is for the suite and a
  # person to meet and not for the run that deals the rows.
  if [ -n "$COSTS" ]; then
    printf '%s\n' ${COST_LINES[@]+"${COST_LINES[@]}"} >&3
    while read -r name; do
      [ -z "${UNTIMED[$name]-}" ] || printf 'untimed\t%s\t%s\n' "$name" "$NEW_FILE_SECONDS" >&3
    done < <(check_files)
    exit 0
  fi
  # AND FOR AN ENTRY OF THE TABLE FOR A FILE THAT IS NOT THERE, on stderr, since
  # the suite stops at once when `--list` exits non-zero.
  STALE=
  while read -r name secs; do
    [ -z "$name" ] || [ -f "$SRC/checks/$name" ] || STALE+=" $name"
  done <<< "$FILE_SECONDS"
  [ -z "$STALE" ] || {
    echo "mutate-hooks.sh: the table of seconds holds an entry for a file that is not in checks/:$STALE" >&2
    exit 1
  }
  exit 0
fi
# `--list` LEAVES INSIDE THE BLOCK ABOVE, OR IT FAILED. An arithmetic error,
# from a figure of the table that is not a number, makes bash give up the whole
# block and go on to the next command, which here is a pass.
[ -z "$LIST" ] || { echo "mutate-hooks.sh: --list stopped before its end; the error is above" >&2; exit 1; }

# The requirements whose checks failed in one run, read off the matrix. An ID
# line opens a requirement and every `    FAIL` line under it belongs to it; a
# failure's continuation lines are indented further and say nothing here.
failed_requirements() {  # failed_requirements <matrix file>
  awk '/^[A-Z]+-[0-9]/ { id = $1; next }
       /^    FAIL/ { if (id != "") print id }' "$1" | sort -u | tr '\n' ' '
}

# THE REQUIREMENTS A PARTIAL RUN'S MATRIX DOES NOT ASK ABOUT, of those given: a
# heading that reads `not asked in this partial run`, or no heading at all.
# Asked of the healthy run, so that it is the run that answers and not only the
# tags. A KNOWN LIMIT: GH-205.1, GH-205.2 and GH-223.2 are recorded by the
# end-of-run file, which runs with every partial run, so none of the three can
# read as not asked here. For those the tags are the guard, and the whole
# suite's comparison of the tags with its record.
not_asked() {  # not_asked <matrix file> <requirement IDs>
  local r line
  for r in $2; do
    line=$(awk -v id="$r" '$1 == id { print; exit }' "$1")
    case $line in ''|*'  not asked in this partial run'*) printf ' %s' "$r" ;; esac
  done
}

# One run of the suite over the copy, bounded: the whole suite, or the check
# files named.
suite_run() {  # suite_run <matrix file> <stderr file> [<check file>...]
  local out=$1 err=$2
  shift 2
  timeout "$RUN_BOUND" env CHECK_HOOKS_DIR="$WORK" bash "$SUITE" --matrix ${1+--only "$@"} > "$out" 2>"$err"
}

# THE HEALTHY RUN of a set of files, once in an invocation, over a copy no row
# has edited. The whole partial run has to pass, not only what a row names.
declare -A HEALTHY_STATE=() HEALTHY_MATRIX=() HEALTHY_WHY=()
HEALTHY_RUNS=0
healthy_run() {  # healthy_run <files> -- sets HEALTHY_STATE, HEALTHY_MATRIX and HEALTHY_WHY of them
  local status out
  [ -z "${HEALTHY_STATE[$1]-}" ] || return 0
  HEALTHY_RUNS=$((HEALTHY_RUNS + 1))
  out="$WORK_ROOT/healthy-$HEALTHY_RUNS"
  HEALTHY_MATRIX[$1]=$out
  echo "  ...  healthy run: $1"
  suite_run "$out" "$out.err" $1
  status=$?
  RUNS=$((RUNS + 1))
  if [ "$status" != 0 ] || [ "$(matrix_size "$out")" = 0 ]; then
    HEALTHY_STATE[$1]=red
    HEALTHY_WHY[$1]="its files do not pass on the unmutated copy (exit $status); red: $(failed_requirements "$out")"
    echo "  FAIL on the unmutated copy, $1: exit $status"
    grep '^    FAIL' "$out" | head -n 20 | sed 's/^/   /'
    sed 's/^/       /' "$out.err" >&2
  else
    HEALTHY_STATE[$1]=ok
    echo "  ok   the unmutated copy passes $1"
  fi
}

# How many requirement headings the matrix printed at all. A run that aborted at
# a fixture guard prints none, and a harness that read that as "no requirement
# failed" would call every such mutation a survivor -- naming the wrong cause,
# in the direction that hides a defect in this file.
matrix_size() {  # matrix_size <matrix file>
  grep -cE '^[A-Z]+-[0-9]' "$1"
}

FAILED=0
MATCHED=0   # rows this invocation asked about, for the guard on a mistyped id
RUNS=0      # invocations of check-hooks.sh, for the footer

[ -n "$WHOLE_SUITE" ] || load_tags

# PASS ONE: THE REGISTRY AS WRITTEN, before anything is copied or run. Every
# refusal here is about the table rather than about a hook, so answering them
# first means a mistyped id or a malformed row costs nothing instead of what a
# run of the suite takes. Rows that survive this pass are what pass two runs.
RUNNABLE=
while IFS='%' read -r ID FILE EDIT REQS WANT; do
  [ -n "$ID" ] || continue
  # The selection first, so that naming one mutation reports on that one. Asking
  # about a row it was not given -- refusing it for a malformed field, say --
  # would be this harness failing a run that never touched the row it blamed.
  if [ -n "$SELECTED" ]; then
    case " $SELECTED " in *" $ID "*) ;; *) continue ;; esac
  fi
  MATCHED=$((MATCHED + 1))
  # The refusals are row_fault's, above, because `--list` has to count
  # which rows this pass will run and the two have to mean the same thing by a
  # runnable row. What is this pass's alone is reporting the reason and counting
  # the row out; what the reason SAYS is written once.
  FAULT=$(row_fault "$ID" "$FILE" "$EDIT" "$REQS" "$WANT")
  if [ -n "$FAULT" ]; then
    echo "  FAIL $ID: $FAULT"
    FAILED=1
    continue
  fi
  # A REQUIREMENT NO CHECK FILE IS TAGGED WITH is an error before any run.
  if [ -z "$WHOLE_SUITE" ]; then
    row_files "$REQS"
    # A field holding only blanks names nothing and has no file either.
    if [ -n "$ROW_UNTAGGED" ] || [ -z "$ROW_FILES" ]; then
      printf '  FAIL %-52s want=%s got=%s\n' "$ID" "$WANT" not-asked
      printf '       no check file is tagged with %s\n' "${ROW_UNTAGGED:-a requirement: the row names none}"
      printf '       files: %s, nothing run\n' "${ROW_FILES:-none}"
      FAILED=1
      continue
    fi
  fi
  RUNNABLE="$RUNNABLE$ID%$FILE%$EDIT%$REQS%$WANT
"
done <<< "$MUTATIONS"

if [ -n "$SELECTED" ] && [ "$MATCHED" = 0 ]; then
  echo "  FAIL no registered mutation is named$SELECTED"
  exit 1
fi

# BOTH SELF-TESTS ARE PRESENT, asked of the whole registry and so only of a run
# that is judging the whole registry. A row can be deleted as easily as it can be
# declared, and the two words this harness reports are read off nothing at all
# once neither self-test is there.
if [ -z "$SELECTED" ]; then
  for OUTCOME in survived did-not-apply; do
    HAVE=$(printf '%s\n' "$MUTATIONS" \
           | awk -F% -v w="$OUTCOME" '$1 ~ /^selftest-/ && $5 == w' | grep -c .)
    [ "$HAVE" = 1 ] || {
      echo "  FAIL the registry holds $HAVE self-tests expecting $OUTCOME, and one is what says that word is read off anything"
      FAILED=1
    }
  done
fi

[ -n "$RUNNABLE" ] || {
  echo "  FAIL no registered mutation survived the reading of the registry, so nothing was run"
  exit 1
}

SUM_BEFORE=$(tree_sum "$SRC") || {
  echo "mutate-hooks.sh: $SRC could not be summed, so nothing below could say it was left alone" >&2
  exit 1
}
# Bounded, at several times the measured rate above; nothing in the suite bounds
# a hook it runs, so
# a mutation that left one looping would hang this harness rather than report
# anything. A run killed at the bound prints no matrix, which is read below as
# did-not-complete -- never as caught.
#
# DERIVED FROM THE RATE, because it was a second copy of it. It stood here as
# 600 s beside a rate of 275, and when PR #260 re-measured the rate at 1272 s
# the sentence above became false and the baseline itself was killed at the
# bound -- exit 124, read as "the unmutated copy is not green", with nothing
# wrong in the tree. Three times the rate keeps the sentence true whatever the
# rate is re-measured to -- the rate UNDER LOAD, since round 5 of that review,
# when three quiet runs came to 1290 s and the loaded baselines on record ran
# 908 to 1272 s: a bound on the quiet figure would kill a baseline on a busy
# machine and report the tree red again. The cost is the other job of a bound: a mutation that
# loops is given three of the slowest runs recorded before it is called
# did-not-complete. How long that is follows the constant; it is not restated
# here, because the last sentence that did went stale by three times.
RUN_BOUND=$(( MEASURED_SECONDS_UNDER_LOAD * 3 ))
if [ -n "$WHOLE_SUITE" ]; then
  echo "=== the baseline: an unmutated copy of .claude/hooks/ ==="
  hooks_copy || { echo "mutate-hooks.sh: the working copy could not be made" >&2; exit 1; }
  echo "  running check-hooks.sh against $WORK ..."
  suite_run "$RUN_OUT" "$WORK_ROOT/baseline.err"
  BASELINE_STATUS=$?
  RUNS=$((RUNS + 1))
  if [ "$BASELINE_STATUS" != 0 ] || [ "$(matrix_size "$RUN_OUT")" = 0 ]; then
    echo "  FAIL the unmutated copy is not green (exit $BASELINE_STATUS), so no mutation below would establish anything"
    echo "       $(failed_requirements "$RUN_OUT")"
    sed 's/^/       /' "$WORK_ROOT/baseline.err" >&2
    exit 1
  fi
  echo "  ok   the unmutated copy is green, over $(matrix_size "$RUN_OUT") requirements"
  echo
fi

echo "=== the registry ==="
# PASS TWO: one fresh copy, one edit, one run, after the healthy run of the
# row's files where that has not been made.
while IFS='%' read -r ID FILE EDIT REQS WANT; do
  [ -n "$ID" ] || continue

  hooks_copy || { echo "  FAIL $ID: the working copy could not be made"; FAILED=1; continue; }
  TARGET="$WORK/$FILE"
  # Through row_apply, which is what `--list` counted with, so a row it called a
  # fault is one this refuses and a row it counted is one this runs (#193). The
  # sandbox is in there too, so a `w`, `r` or `e` in the edit is this refusal and
  # not a write, a read or a command (#272).
  if [ -n "$WHOLE_SUITE" ]; then
    ROW_FILES=
    RAN_FILES='the whole suite'
  else
    row_files "$REQS"
    RAN_FILES=$ROW_FILES
  fi
  if ! row_apply "$TARGET" "$EDIT" "$FILE in the working copy" > "$WORK_ROOT/mutated" 2>"$WORK_ROOT/sed.err"; then
    echo "  FAIL $ID: $(cat "$WORK_ROOT/sed.err")"
    printf '       files: %s, nothing run\n' "$RAN_FILES"
    FAILED=1
    continue
  fi

  if cmp -s "$TARGET" "$WORK_ROOT/mutated"; then
    GOT=did-not-apply
    RAN_FILES="$RAN_FILES, nothing run"
    DETAIL="the edit left $FILE byte-identical, so the run after it would be a run of unmutated hooks"
  else
    GOT=
    # HEALTHY FIRST (AG-311). The healthy run is of the copy before this row's
    # edit is written into it, and the copy is made again after it.
    if [ -z "$WHOLE_SUITE" ]; then
      healthy_run "$ROW_FILES"
      if [ "${HEALTHY_STATE[$ROW_FILES]}" != ok ]; then
        GOT=healthy-red
        DETAIL=${HEALTHY_WHY[$ROW_FILES]}
      else
        NOT_ASKED=$(not_asked "${HEALTHY_MATRIX[$ROW_FILES]}" "$REQS")
        if [ -n "$NOT_ASKED" ]; then
          GOT=not-asked
          DETAIL="the healthy run of its files does not ask about$NOT_ASKED"
        elif ! hooks_copy; then
          echo "  FAIL $ID: the working copy could not be made"; FAILED=1; continue
        fi
      fi
    fi
    if [ -z "$GOT" ]; then
      cat "$WORK_ROOT/mutated" > "$TARGET"
      echo "  ...  $ID: running check-hooks.sh against the mutated copy"
      suite_run "$RUN_OUT" "$WORK_ROOT/run.err" $ROW_FILES
      STATUS=$?
      RUNS=$((RUNS + 1))
      RED=$(failed_requirements "$RUN_OUT")
      if [ "$(matrix_size "$RUN_OUT")" = 0 ]; then
        GOT=did-not-complete
        DETAIL="the suite exited $STATUS without printing a matrix: $(head -1 "$WORK_ROOT/run.err")"
      else
        MISSING=
        for r in $REQS; do
          case " $RED " in *" $r "*) ;; *) MISSING="$MISSING $r" ;; esac
        done
        if [ -z "$MISSING" ]; then
          GOT=caught
          DETAIL="every requirement it names went red${VERBOSE:+; red in all: ${RED% }}"
        else
          GOT=survived
          DETAIL="no failing check for${MISSING}; red instead: ${RED:-nothing at all}"
        fi
      fi
    fi
  fi

  if [ "$GOT" = "$WANT" ]; then
    printf '  ok   %-52s %s\n' "$ID" "$GOT"
    [ -n "$VERBOSE" ] && printf '       %s\n' "$DETAIL"
  else
    printf '  FAIL %-52s want=%s got=%s\n' "$ID" "$WANT" "$GOT"
    printf '       %s\n' "$DETAIL"
    FAILED=1
  fi
  printf '       files: %s\n' "$RAN_FILES"
done <<< "$RUNNABLE"

echo
echo "=== the repository's own hooks, after all that ==="
SUM_AFTER=$(tree_sum "$SRC") || SUM_AFTER=
if [ -n "$SUM_AFTER" ] && [ "$SUM_BEFORE" = "$SUM_AFTER" ]; then
  echo "  ok   .claude/hooks/ is byte-identical to what it was: $SUM_AFTER"
else
  echo "  FAIL .claude/hooks/ changed during this run"
  echo "       before $SUM_BEFORE"
  echo "       after  $SUM_AFTER"
  FAILED=1
fi

echo
if [ -n "$WHOLE_SUITE" ]; then INCLUDED='the baseline'; else INCLUDED='the healthy runs'; fi
if [ "$FAILED" = 0 ]; then echo "EVERY MUTATION REPORTED WHAT THE REGISTRY EXPECTS ($MATCHED rows, $RUNS runs of check-hooks.sh, $INCLUDED included)"
else echo "SOME MUTATIONS DID NOT REPORT WHAT THE REGISTRY EXPECTS"; fi
exit $FAILED
