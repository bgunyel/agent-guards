# Issue map: clause-and-effect → agent-guards

The guards were built in [clause-and-effect](https://github.com/bgunyel/clause-and-effect),
and on 2026-12-10 their 228 issues moved here. A moved issue got a new number;
its old URL redirects to it.

**Files carried from clause-and-effect keep its numbering.** In `hooks/`, `skills/` and
`.github/` as they were carried, a `GH-<n>` requirement and a bare `#<n>` name
clause-and-effect's issue or pull request `n`, not this repository's. The table gives
the number each moved issue has here. A number not in the table is a pull request,
which cannot be moved, or an issue that stayed in clause-and-effect: both are at
`https://github.com/bgunyel/clause-and-effect/issues/<n>`.

Requirements written here are `AG-<n>`, `n` being this repository's issue number.

| clause-and-effect | agent-guards | Title |
|---:|---:|---|
| #36 | [#21](https://github.com/bgunyel/agent-guards/issues/21) | Spec: Complete the agent boundary: enforce where a PR may be proposed, and state it where a human can audit it |
| #37 | [#22](https://github.com/bgunyel/agent-guards/issues/22) | Finish the boundary's own claims before PR #35 merges |
| #38 | [#23](https://github.com/bgunyel/agent-guards/issues/23) | Rename the hook suite's assertions from probes to checks, and start CONTEXT.md |
| #39 | [#24](https://github.com/bgunyel/agent-guards/issues/24) | Teach the shared tokeniser to scope a gh subcommand's arguments |
| #40 | [#25](https://github.com/bgunyel/agent-guards/issues/25) | Refuse a pull request that does not name an active dev branch as its base |
| #41 | [#26](https://github.com/bgunyel/agent-guards/issues/26) | Make dev-branch rotation Bertan's, and name the vocabulary and the standard of care |
| #43 | [#27](https://github.com/bgunyel/agent-guards/issues/27) | Rebuild no-commit-to-main.sh on the shared tokeniser, pinning its behaviour first |
| #44 | [#28](https://github.com/bgunyel/agent-guards/issues/28) | Refuse work on a worktree branch whose life is over, and arm the detectors that see it |
| #47 | [#29](https://github.com/bgunyel/agent-guards/issues/29) | Migrate no-pr-decisions.sh's gh rules to cs_gh_args: a flag before the group evades every one of them |
| #50 | [#30](https://github.com/bgunyel/agent-guards/issues/30) | Drop redirections in cs_normalise: every redirect on a push is read as a refspec |
| #51 | [#31](https://github.com/bgunyel/agent-guards/issues/31) | Migrate no-pr-decisions.sh's wrapper rules: a flag before the group evades them too |
| #58 | [#32](https://github.com/bgunyel/agent-guards/issues/32) | Resolve the catch-up ref before permitting it: a diverged local dev-NN retires the fallback detector |
| #61 | [#33](https://github.com/bgunyel/agent-guards/issues/33) | Name docs/research/ or fold it in: a sixth documentation directory that no table counts |
| #62 | [#34](https://github.com/bgunyel/agent-guards/issues/34) | Pin the whole active-dev derivation, not its tail: the unpinned half is the half that moves |
| #63 | [#35](https://github.com/bgunyel/agent-guards/issues/35) | CLAUDE.md names two of the four hooks that carry the boundary |
| #68 | [#36](https://github.com/bgunyel/agent-guards/issues/36) | cs_split cuts on a separator inside quotes: ordinary sed and grep commands are refused as pushes and commits |
| #69 | [#37](https://github.com/bgunyel/agent-guards/issues/37) | Convention hooks match a command name as a substring: ordinary greps are refused, and `rm -rf docs/dev-log` is not |
| #70 | [#38](https://github.com/bgunyel/agent-guards/issues/38) | Land the Amendment's stage-3 re-scope: CONTEXT.md omits the branch lifetime, and nothing holds Bertan's sweep |
| #71 | [#39](https://github.com/bgunyel/agent-guards/issues/39) | Check the merge settings instead of recording them by hand: the guard's header is now false in the opposite direction |
| #72 | [#40](https://github.com/bgunyel/agent-guards/issues/40) | GH_SURFACE_ANYWHERE matches `gh` as a substring: a wrapped commit whose message says *high* is refused as a PR decision |
| #73 | [#41](https://github.com/bgunyel/agent-guards/issues/41) | CLAUDE.md's "Deliberately left open" understates the wrapper trade: wrapped reads are refused, and the refusal crosses the line |
| #79 | [#42](https://github.com/bgunyel/agent-guards/issues/42) | The wrapper rules do not know the prefix words cs_split already strips: sudo sh -c evades every hook |
| #84 | [#43](https://github.com/bgunyel/agent-guards/issues/43) | The library-load guard is missing in two hooks and too narrow in a third: a renamed cs_* silently permits force-push, PR merge and a push to main |
| #94 | [#44](https://github.com/bgunyel/agent-guards/issues/44) | Linked-worktree detection compares paths as strings: a push from a subdirectory of the main checkout is permitted |
| #95 | [#45](https://github.com/bgunyel/agent-guards/issues/45) | Every hook permits when jq is absent or its input is malformed |
| #96 | [#46](https://github.com/bgunyel/agent-guards/issues/46) | A line long enough to outlast the 5 s hook timeout is permitted by every hook |
| #97 | [#47](https://github.com/bgunyel/agent-guards/issues/47) | gh release edit --draft=false and gh release upload are permitted: release writes are refused by a denylist |
| #98 | [#48](https://github.com/bgunyel/agent-guards/issues/48) | check-hooks.sh reads any exit other than 2 as ALLOW: a crashed hook passes every permitting check |
| #99 | [#49](https://github.com/bgunyel/agent-guards/issues/49) | baseRef: head forks a worktree from local HEAD, not the active dev branch's tip |
| #100 | [#50](https://github.com/bgunyel/agent-guards/issues/50) | branch-hygiene's sweep classes and report-stale-branches.sh compute different things |
| #101 | [#51](https://github.com/bgunyel/agent-guards/issues/51) | The load contract calls a command -v test a probe, against CONTEXT.md |
| #102 | [#52](https://github.com/bgunyel/agent-guards/issues/52) | check-hooks.sh's header misstates its own scope, and points at a count that no longer exists |
| #103 | [#53](https://github.com/bgunyel/agent-guards/issues/53) | Verify the agent boundary against a stable requirements matrix |
| #104 | [#54](https://github.com/bgunyel/agent-guards/issues/54) | Give every boundary requirement a permanent ID, tag every check, and fail on an uncovered requirement |
| #105 | [#55](https://github.com/bgunyel/agent-guards/issues/55) | Fill the coverage gaps the requirements matrix reports |
| #106 | [#56](https://github.com/bgunyel/agent-guards/issues/56) | Generate invariance families: every spelling variant of a judged command reaches the same verdict |
| #107 | [#57](https://github.com/bgunyel/agent-guards/issues/57) | Automate mutation-checking: a harness that re-runs the suite's mutation claims |
| #108 | [#58](https://github.com/bgunyel/agent-guards/issues/58) | Pin every hook's verdict on malformed input and a broken environment |
| #109 | [#59](https://github.com/bgunyel/agent-guards/issues/59) | Check timing, refusal messages, configuration integrity and cross-hook consistency |
| #110 | [#60](https://github.com/bgunyel/agent-guards/issues/60) | Write the live acceptance runbook for the requirements no check can reach |
| #113 | [#61](https://github.com/bgunyel/agent-guards/issues/61) | WorktreeCreate: a hook could set every worktree's fork point, if it fires for the routes agents use |
| #114 | [#62](https://github.com/bgunyel/agent-guards/issues/62) | [gone] detector: worktree branches rarely have the upstream it reads, and some have the wrong one |
| #117 | [#63](https://github.com/bgunyel/agent-guards/issues/63) | A command word spelled as a path, quoted or escaped passes every hook: `/usr/bin/gh pr merge 5` and `\git push origin main` are permitted |
| #118 | [#64](https://github.com/bgunyel/agent-guards/issues/64) | An option before a gh subcommand consumes the next word: `gh pr --squash view merge 5` is read as a view and permitted |
| #124 | [#65](https://github.com/bgunyel/agent-guards/issues/65) | dev-05 is red: feed reads a hook exit status that the #98 self-test does not drive, and feed_says ignores it |
| #127 | [#66](https://github.com/bgunyel/agent-guards/issues/66) | A command inside the 16 KB cap still outlasts the 5 s timeout: 2,500 fragments on a 5 KB line are permitted |
| #128 | [#67](https://github.com/bgunyel/agent-guards/issues/67) | A heredoc opener ending in a backslash hides the command after its terminator, and the hooks permit it |
| #130 | [#68](https://github.com/bgunyel/agent-guards/issues/68) | gh api reads an endpoint out of an issue body: six rules refuse a write to an issue because its text names /releases, /pulls, state=closed, a mutation or baseRefName |
| #131 | [#69](https://github.com/bgunyel/agent-guards/issues/69) | gh issue develop creates a branch on origin, and no hook sees it: the one issue subcommand that is a ref-creating write |
| #133 | [#70](https://github.com/bgunyel/agent-guards/issues/70) | a refused retarget names the create spelling, not the permitted gh pr edit --base dev-NN that would correct it in one step |
| #134 | [#71](https://github.com/bgunyel/agent-guards/issues/71) | A shell wrapper after a control word is permitted by every boundary hook |
| #135 | [#72](https://github.com/bgunyel/agent-guards/issues/72) | A quoted group or subcommand word evades every rule in every hook |
| #136 | [#73](https://github.com/bgunyel/agent-guards/issues/73) | The uv-group hooks match one literal spelling of the sanctioned invocation |
| #137 | [#74](https://github.com/bgunyel/agent-guards/issues/74) | The state and base field readers in no-pr-decisions.sh know one quote spelling of their own field: a single-quoted state closes a pull request, a quote before base refuses a permitted create |
| #138 | [#75](https://github.com/bgunyel/agent-guards/issues/75) | No field rule reads a JSON request body: a state in an --input body closes a pull request, a base in one reads as absent |
| #139 | [#76](https://github.com/bgunyel/agent-guards/issues/76) | A quoted base flag removes the refusal it should trigger, on the two arms where naming no base is permitted |
| #141 | [#77](https://github.com/bgunyel/agent-guards/issues/77) | Decide which non-FR requirements the invariance families seed: the GH- family is unseeded and is where the defects have been |
| #143 | [#78](https://github.com/bgunyel/agent-guards/issues/78) | A write to origin's git data that is not spelled git push passes every hook: a force-move, a deletion and a content-advance of dev-NN are covered by neither a hook nor the ruleset |
| #144 | [#79](https://github.com/bgunyel/agent-guards/issues/79) | A pull request into a dev branch that is not the active one is permitted: the base rule is a pattern, not a lookup |
| #145 | [#80](https://github.com/bgunyel/agent-guards/issues/80) | written/unarmed detect wording drift, not contradiction: a document entry can satisfy every pin and state the opposite |
| #148 | [#81](https://github.com/bgunyel/agent-guards/issues/81) | mutate-hooks.sh restates in prose the four counts --list derives, against its own argument |
| #154 | [#82](https://github.com/bgunyel/agent-guards/issues/82) | A refused retarget carries two imperatives and the wrong one comes first: the shared BASE constant opens with the create spelling |
| #155 | [#83](https://github.com/bgunyel/agent-guards/issues/83) | The gh-less PATH fixture buys machine-independence with evidence: stub gh into the farm so GH-108.6 is evidence about gh on every machine |
| #156 | [#84](https://github.com/bgunyel/agent-guards/issues/84) | append-only-docs.sh permits rm, mv, tee, truncate and a truncating redirect behind a line continuation |
| #157 | [#85](https://github.com/bgunyel/agent-guards/issues/85) | Dev-log entry numbers collide across branches, and the append-only guards make them unfixable afterwards |
| #159 | [#86](https://github.com/bgunyel/agent-guards/issues/86) | append-only-docs-edit.sh is inoperative in every linked worktree, which is where agents work |
| #162 | [#87](https://github.com/bgunyel/agent-guards/issues/87) | A dev-log entry disagrees with its own filename, and nothing checks that it does not |
| #163 | [#88](https://github.com/bgunyel/agent-guards/issues/88) | The field readers cannot see quoting inside a field: -f ba"se"=main retargets onto main, -f state=clo"sed" closes |
| #164 | [#89](https://github.com/bgunyel/agent-guards/issues/89) | no-commit-to-main.sh's push refusal tells an agent to push a dev-NN branch, which no-git-push.sh refuses |
| #165 | [#90](https://github.com/bgunyel/agent-guards/issues/90) | A quoted verb inside a shell wrapper evades the three git hooks: bash -c 'git "push" origin main' is permitted |
| #166 | [#91](https://github.com/bgunyel/agent-guards/issues/91) | ANSI-C and locale quoting are not read as quoting: git $'push' origin main is permitted |
| #167 | [#92](https://github.com/bgunyel/agent-guards/issues/92) | The function keyword hides the body of a function from every boundary hook |
| #168 | [#93](https://github.com/bgunyel/agent-guards/issues/93) | The uv-group hooks permit a group that is named and then disabled |
| #171 | [#94](https://github.com/bgunyel/agent-guards/issues/94) | append-only-docs.sh permits rm, mv and truncate when the command word is spelled by path, ./, quotes or escape |
| #174 | [#95](https://github.com/bgunyel/agent-guards/issues/95) | The jq fixture guard asks the calling shell what the symlink farm holds, so a host that wraps jq aborts the suite |
| #175 | [#96](https://github.com/bgunyel/agent-guards/issues/96) | The wrapper anchor requires the shell option to be its own token, so bundled options bypass all four boundary hooks |
| #176 | [#97](https://github.com/bgunyel/agent-guards/issues/97) | append-only-docs.sh reads a redirect operator out of a quoted heredoc body, and refuses an append as a truncation |
| #177 | [#98](https://github.com/bgunyel/agent-guards/issues/98) | Two dev-log entries for 2026-09-17 are both headed session 2, and one of them is the file named session-5 |
| #178 | [#99](https://github.com/bgunyel/agent-guards/issues/99) | The invariance families cannot reach inside a wrapper payload: every quote transformation is skipped for a wrapped seed |
| #179 | [#100](https://github.com/bgunyel/agent-guards/issues/100) | The invariance families cannot seed a requirement whose subject is agreement across hooks |
| #180 | [#101](https://github.com/bgunyel/agent-guards/issues/101) | GH-109.5's 41 permitted spellings are hand-written, with no tripwire on CLAUDE.md's boundary section |
| #181 | [#102](https://github.com/bgunyel/agent-guards/issues/102) | fn_calls cannot see an indirect call, so a wrapper hides an arm from the refusal count |
| #182 | [#103](https://github.com/bgunyel/agent-guards/issues/103) | arms and fn_writes do not know where a heredoc body starts, which is now two false reds |
| #185 | [#104](https://github.com/bgunyel/agent-guards/issues/104) | dup_stderr does not cover the shapes its own prose refuses: /dev/stderr by name, and a two-digit fd |
| #186 | [#105](https://github.com/bgunyel/agent-guards/issues/105) | every_hook prints ALLOW by all on an empty hook list, and the guard for it is outside the helper |
| #187 | [#106](https://github.com/bgunyel/agent-guards/issues/106) | report_says records the run by basename, so a modified fixture with that name would satisfy GH-109.4 |
| #188 | [#107](https://github.com/bgunyel/agent-guards/issues/107) | The wrapper rule's verb-side conjunct carries a third hand-written separator class |
| #190 | [#108](https://github.com/bgunyel/agent-guards/issues/108) | ADR 0003 says the Edit companion reads the merge base; append-only-docs-edit.sh reads existence on disk |
| #191 | [#109](https://github.com/bgunyel/agent-guards/issues/109) | cs_git_args carries both classes #118 closed for the gh walk: a fragment boundary read as a command boundary, and an option compared as raw text |
| #192 | [#110](https://github.com/bgunyel/agent-guards/issues/110) | unarmed/written pins grep raw files, so a forbidden phrase that wraps is a silent false green — GH-70.3 and GH-99.1, thirty lines below the flatten() that exists for it |
| #193 | [#111](https://github.com/bgunyel/agent-guards/issues/111) | Have --list apply each row's edit, so the run count is exact and a rotted anchor surfaces in a second rather than after a whole-registry pass |
| #194 | [#112](https://github.com/bgunyel/agent-guards/issues/112) | A quoted gh option value containing whitespace is several tokens to the walk, so the subcommand behind it is never matched |
| #195 | [#113](https://github.com/bgunyel/agent-guards/issues/113) | The append-only directory set is written by hand in two hooks and derived from CLAUDE.md's table by nothing |
| #197 | [#114](https://github.com/bgunyel/agent-guards/issues/114) | A command substitution cutting inside a guarded gh path word defeats the rule outright: gh pr mer`echo ge` 5 merges |
| #198 | [#115](https://github.com/bgunyel/agent-guards/issues/115) | no-pr-decisions.sh refuses an unreadable base and permits an unreadable endpoint, and says so nowhere |
| #199 | [#116](https://github.com/bgunyel/agent-guards/issues/116) | No workflow runs the check suite: every result is measured on a branch tip, kept only as prose, and deleted, so nothing tests the merge result |
| #200 | [#117](https://github.com/bgunyel/agent-guards/issues/117) | requirements.md holds a slow-moving spec and a fast-growing defect ledger in one file, so every loop appends to the same hunk and the prose is kept in step with the checks by hand |
| #201 | [#118](https://github.com/bgunyel/agent-guards/issues/118) | no-pr-decisions.sh reads a pull request's own body as a state decision: the field is read raw, so prose naming state=closed refuses the edit |
| #202 | [#119](https://github.com/bgunyel/agent-guards/issues/119) | A quoted heredoc's backticks are read as command substitution when a command follows the delimiter, so prose quoting a gh api write is that write |
| #204 | [#120](https://github.com/bgunyel/agent-guards/issues/120) | check-hooks.sh is one 15,790-line file every loop appends to, so it conflicts in 6 of 6 concurrent pairs: partition the corpus by requirement family |
| #205 | [#121](https://github.com/bgunyel/agent-guards/issues/121) | Let a check own its requirement: generate new GH- entries from the check site, then decide whether the documents need to exist (#200 steps 3–4) |
| #207 | [#122](https://github.com/bgunyel/agent-guards/issues/122) | check-hooks job summary: the byte bound misses the tail path, and a failing row's detail is not reliably its own |
| #208 | [#123](https://github.com/bgunyel/agent-guards/issues/123) | rerun-on-base-move.sh: races and costs, where each misfire is red or a warning, never a stale green |
| #209 | [#124](https://github.com/bgunyel/agent-guards/issues/124) | A pull request that edits check-hooks.yml or the scripts it runs decides its own check-hooks verdict |
| #211 | [#125](https://github.com/bgunyel/agent-guards/issues/125) | After the split, every new GH- entry still appends a token to REQUIREMENT_SHAPE and INV_SCOPE in check-hooks.sh, so the shared hunk moved rather than went |
| #212 | [#126](https://github.com/bgunyel/agent-guards/issues/126) | A req tag's scope runs to the next req, so a tag inserted mid-section credits unrelated checks, and one inside an if-arm misses the other branch; no check holds either |
| #213 | [#127](https://github.com/bgunyel/agent-guards/issues/127) | split-requirements.sh / requirements_split residuals: a lost separator before the next heading, a bare cd under CDPATH, and a staging-write failure reported as a read failure |
| #214 | [#128](https://github.com/bgunyel/agent-guards/issues/128) | The split's three-way migration is opt-in: a merge resolved without running split-requirements.sh, with a commit on top, loses a branch's GH- edits and stays green |
| #215 | [#129](https://github.com/bgunyel/agent-guards/issues/129) | mutate-hooks.sh's header run log is prose every loop appends to, and is where #184 and #158 conflict: freeze it and record new runs in the dev-log |
| #218 | [#130](https://github.com/bgunyel/agent-guards/issues/130) | check-hooks.sh: deleting the #104 end-of-run section leaves ALL CHECKS PASSED |
| #219 | [#131](https://github.com/bgunyel/agent-guards/issues/131) | unarmed passes on a directory: grep's exit 2 is read as absence |
| #221 | [#132](https://github.com/bgunyel/agent-guards/issues/132) | The sourcing routine's exit-0 guard trusts driver state a sourced file can change, and its list is not checked for duplicates |
| #223 | [#133](https://github.com/bgunyel/agent-guards/issues/133) | #205's generated-entry guards: eight open gaps from the review of PR #222 (items 1–3, 6, 7, 9–12) |
| #224 | [#134](https://github.com/bgunyel/agent-guards/issues/134) | check-hooks job summary: a failing row's detail is taken by a guess, so it can hold another check's stderr or stop early |
| #225 | [#135](https://github.com/bgunyel/agent-guards/issues/135) | rest_bases cannot read an ANSI-C quoted field: -f $'base=main' retargets a pull request onto main |
| #227 | [#136](https://github.com/bgunyel/agent-guards/issues/136) | check-hooks job summary: a runaway row that fits still hides the rows after it, and a skipped row is not named |
| #228 | [#137](https://github.com/bgunyel/agent-guards/issues/137) | check-hooks job summary: narrow residuals from PR #226's review (phantom blank line, cut count's bytes, page-level bound, bisection cost, test I/O locale) |
| #229 | [#138](https://github.com/bgunyel/agent-guards/issues/138) | CLAUDE.md is edited by 13 of the last 30 merges into dev-05 and belongs to no lane: decide whether its guard-code narrative moves out before lanes run in parallel |
| #231 | [#139](https://github.com/bgunyel/agent-guards/issues/139) | tokeniser_collisions reads exported shell functions as the tokeniser's, so the 'defined nothing' check goes red on a host that exports one |
| #232 | [#140](https://github.com/bgunyel/agent-guards/issues/140) | GH-215 follow-ups: comment_reflow's hyphen rejoin crosses blank lines, and three claims left broader than their checks |
| #233 | [#141](https://github.com/bgunyel/agent-guards/issues/141) | append-only-docs.sh permits a truncating redirect spelled >\| or written at the start of the line |
| #235 | [#142](https://github.com/bgunyel/agent-guards/issues/142) | The header audit (#102) compares basenames, so one README.md mention covers every README the suite reads |
| #236 | [#143](https://github.com/bgunyel/agent-guards/issues/143) | Four inline awk copies extract a Markdown section, each written differently |
| #237 | [#144](https://github.com/bgunyel/agent-guards/issues/144) | append-only-docs.sh reads rm, mv, tee and sed -i out of a heredoc's text, and refuses an append as a removal or an in-place edit |
| #238 | [#145](https://github.com/bgunyel/agent-guards/issues/145) | A session that fetched before a dev-branch rotation still permits the outgoing base (#144 residual) |
| #239 | [#146](https://github.com/bgunyel/agent-guards/issues/146) | Session report drops a worktree branch that shares its name with a tag (refname:short) |
| #240 | [#147](https://github.com/bgunyel/agent-guards/issues/147) | A slow git read can hold a boundary hook past the 5 s timeout, and a killed hook permits |
| #241 | [#148](https://github.com/bgunyel/agent-guards/issues/148) | An empty argument before a gh path word is invisible to gh but counted by the walk, so a merge is read as not this path |
| #242 | [#149](https://github.com/bgunyel/agent-guards/issues/149) | No load-time compile check for the library's awk programs: one that does not compile fails open |
| #243 | [#150](https://github.com/bgunyel/agent-guards/issues/150) | A method or field value cut off by a command substitution is read from its stump |
| #245 | [#151](https://github.com/bgunyel/agent-guards/issues/151) | #177's heading exception does not constrain the old session segment, so prose in it can be erased |
| #246 | [#152](https://github.com/bgunyel/agent-guards/issues/152) | append-only-docs.sh is a denylist, not ADR 0003's allowlist: perl -pi, python, ex, awk -i inplace and git checkout rewrite an entry |
| #247 | [#153](https://github.com/bgunyel/agent-guards/issues/153) | mutate-hooks.sh registers no row for append-only-docs-edit.sh, so #177's measured clause split is hand-run only |
| #248 | [#154](https://github.com/bgunyel/agent-guards/issues/154) | #177's exception tells a Write from an Edit by a string content field, so a Write with null, numeric or absent content passes as the correction |
| #249 | [#155](https://github.com/bgunyel/agent-guards/issues/155) | append-only-docs-edit.sh's stdin buffer costs ~23 ms/MB per field read, so a Write of a history entry reaches the 5 s timeout at ~130 MB, not ~600 MB |
| #250 | [#156](https://github.com/bgunyel/agent-guards/issues/156) | The field readers do not know -F reads a value from a file: -F state=@s.txt closes a pull request, -F base=@b.txt is refused as a branch named @b.txt |
| #251 | [#157](https://github.com/bgunyel/agent-guards/issues/157) | The state rule asks only /pulls/: PATCH /issues/N with state=closed closes a pull request by its number |
| #252 | [#158](https://github.com/bgunyel/agent-guards/issues/158) | cs_split's separator walk pairs $'...' as '...', so an escaped quote ends the span early and hides a command |
| #255 | [#159](https://github.com/bgunyel/agent-guards/issues/159) | Three more absence reads conclude from a grep that could not read its file (#219's shape, outside unarmed/prose_count) |
| #256 | [#160](https://github.com/bgunyel/agent-guards/issues/160) | unarmed and prose_count pass on a zero-byte file: grep exits 1 on empty input, and lacks disagrees |
| #257 | [#161](https://github.com/bgunyel/agent-guards/issues/161) | prose_count and the value-returning read helpers skip absolute_or_fail, so a relative path is read from the suite's directory |
| #258 | [#162](https://github.com/bgunyel/agent-guards/issues/162) | The #98 status-reader self-test is keyed on a spelling, and #254 steps around it |
| #259 | [#163](https://github.com/bgunyel/agent-guards/issues/163) | append-only-docs.sh's redirect rule runs across a command separator, and refuses a redirect elsewhere on the line |
| #261 | [#164](https://github.com/bgunyel/agent-guards/issues/164) | GH-109.5's every_hook list is missing four spellings granted by CLAUDE.md consequences 8 and 9 |
| #262 | [#165](https://github.com/bgunyel/agent-guards/issues/165) | no-git-push.sh refuses an agent's own push when a multi-line quoted string precedes it and the push carries 2>&1; it names 2> as the destination |
| #263 | [#166](https://github.com/bgunyel/agent-guards/issues/166) | arms does not count a refusal written to /dev/fd/2 (or /proc/self/fd/2) |
| #264 | [#167](https://github.com/bgunyel/agent-guards/issues/167) | Refusal messages have no tripwire: a spelling a new message grants is outside GH-109.5 until added by hand |
| #265 | [#168](https://github.com/bgunyel/agent-guards/issues/168) | Prefix-word options are tested by their raw first character, so a quoted option hides the command: sudo "-u" root git push origin main is permitted |
| #266 | [#169](https://github.com/bgunyel/agent-guards/issues/169) | The tail offer stops at a quoted command word, so sudo -u root "git" push origin main is permitted |
| #267 | [#170](https://github.com/bgunyel/agent-guards/issues/170) | Two private quote-removers survive #166: a refspec in $'...' passes no-commit-to-main, a base in $'...' is refused |
| #268 | [#171](https://github.com/bgunyel/agent-guards/issues/171) | The #84 section of unsplit.sh counts four library consumers in three places; LIB_CONSUMERS names eight |
| #269 | [#172](https://github.com/bgunyel/agent-guards/issues/172) | rerun-on-base-move: a closed pull request's unstamped run, re-run on a shared head, may leave a green check on the open one |
| #270 | [#173](https://github.com/bgunyel/agent-guards/issues/173) | Nothing detects a history entry rewritten by a route no text-reading rule sees (#149 stage 3) |
| #272 | [#174](https://github.com/bgunyel/agent-guards/issues/174) | mutate-hooks.sh runs a registry row's sed unsandboxed, so a row's w, r or e command acts before any guard is asked |
| #273 | [#175](https://github.com/bgunyel/agent-guards/issues/175) | An assignment prefix with a quoted blank hides the command from every boundary hook: GIT_SSH_COMMAND="ssh -i k" git push origin main is permitted |
| #274 | [#176](https://github.com/bgunyel/agent-guards/issues/176) | rerun-on-base-move: GitHub did not rebuild refs/pull/253/merge in 11 minutes after dev-05 moved; the rebuilt path has never been observed |
| #275 | [#177](https://github.com/bgunyel/agent-guards/issues/177) | append-only-docs.sh: a one-digit special parameter in front of docs/ reads as a name, and the guarded path is permitted |
| #276 | [#178](https://github.com/bgunyel/agent-guards/issues/178) | Nothing checks that the append-only Edit guard is registered for every edit tool |
| #277 | [#179](https://github.com/bgunyel/agent-guards/issues/179) | A command substitution cutting inside the git verb defeats all three cs_git_args hooks: git pu`echo sh` origin main pushes |
| #278 | [#180](https://github.com/bgunyel/agent-guards/issues/180) | Check suite static self-checks: seven narrow permitting gaps in the self-read, library, scanner, range, tooling and registry-pin audits (split from #217) |
| #279 | [#181](https://github.com/bgunyel/agent-guards/issues/181) | End-of-run verdict: the read-backs hard-code and label-match what they read, and the record child reads a failed source as emptiness (split from #217) |
| #280 | [#182](https://github.com/bgunyel/agent-guards/issues/182) | Check suite self-checks: seven false reds and misleading messages (split from #217) |
| #281 | [#183](https://github.com/bgunyel/agent-guards/issues/183) | Final-verdict tampering limits: name them, narrow them, or wontfix (split from #217) |
| #282 | [#184](https://github.com/bgunyel/agent-guards/issues/184) | Both append-only hooks permit when grep is not on PATH |
| #283 | [#185](https://github.com/bgunyel/agent-guards/issues/185) | The invoker's exported shell functions reach every process the check suite starts, so a host exporting jq turns nine rows red |
| #284 | [#186](https://github.com/bgunyel/agent-guards/issues/186) | cs_git_args cuts a quoted global-option value at its blank: git -c "user.name=a b" push origin main is permitted |
| #288 | [#187](https://github.com/bgunyel/agent-guards/issues/187) | check-hooks job summary: size a code fence from fence-shaped lines only, not from any backtick run (#228 item 9) |
| #289 | [#188](https://github.com/bgunyel/agent-guards/issues/188) | A quoted "<<" opens a heredoc with an empty delimiter, so the next blank line ends a body that hides a push or a merge |
| #290 | [#189](https://github.com/bgunyel/agent-guards/issues/189) | check-hooks job summary: a detail line that opens with a row prefix, once its indent is removed, reads as a row |
| #293 | [#190](https://github.com/bgunyel/agent-guards/issues/190) | fail(): the #224 indent substitution is quadratic in the message size |
| #295 | [#191](https://github.com/bgunyel/agent-guards/issues/191) | SUITE_CHECKS is one line every issue-file branch appends to, so every pair of hook lanes conflicts on it, and each merge stops the other hook PRs' CI until an agent re-resolves it |
| #296 | [#192](https://github.com/bgunyel/agent-guards/issues/192) | every_hook splits $XH_HOOKS with globbing on, so a pattern in the list runs files the list never named |
| #297 | [#193](https://github.com/bgunyel/agent-guards/issues/193) | append-only-docs.sh permits a guarded path with a quote inside it: rm -rf "docs"/dev-log |
| #298 | [#194](https://github.com/bgunyel/agent-guards/issues/194) | GH-110.5's Verifies parser reads layout, prose and fenced code as the list |
| #299 | [#195](https://github.com/bgunyel/agent-guards/issues/195) | BASH_HOOKS's guard is a string test: a derivation of blanks passes it, 184 rows vanish, and the run is red only through two rows naming other causes |
| #300 | [#196](https://github.com/bgunyel/agent-guards/issues/196) | pass() and record(): quadratic in the first line, #293's class in the functions #285 left alone |
| #301 | [#197](https://github.com/bgunyel/agent-guards/issues/197) | check-hooks: wall-clock timing rows (cs_normalise over one 512 KB line) flake under load |
| #302 | [#198](https://github.com/bgunyel/agent-guards/issues/198) | R182_CALLERS misses a call to cs_drop_heredocs written after if, while, ! or command |
| #303 | [#199](https://github.com/bgunyel/agent-guards/issues/199) | A command substitution in double quotes as an assignment or option value hides the command: GH_TOKEN="$(cat t)" gh pr merge 5 is permitted |
| #304 | [#200](https://github.com/bgunyel/agent-guards/issues/200) | Nested prefix words with a valued option, and exec, hide the command: sudo -u deploy nice -n 10 git push --all origin and exec git push are permitted |
| #306 | [#201](https://github.com/bgunyel/agent-guards/issues/201) | GH-174.2 does not read a question word followed straight by a redirection |
| #307 | [#202](https://github.com/bgunyel/agent-guards/issues/202) | Cite entries for issues with their own GH-<n> entry are read by nothing, and their stated reason is false for all four |
| #308 | [#203](https://github.com/bgunyel/agent-guards/issues/203) | Two report-run counts in unsplit.sh comments are stale: 'the same twelve lines' and 'nine times under GH-108.9' |
| #309 | [#204](https://github.com/bgunyel/agent-guards/issues/204) | Three hooks match the wrapper anchor on unjoined text, so a continuation hides a wrapper: bash \ (newline) -c "git push origin main" is permitted |
| #310 | [#205](https://github.com/bgunyel/agent-guards/issues/205) | exec >&2 sends every later write to stderr, and the refusal-arm count reads it as one arm |
| #311 | [#206](https://github.com/bgunyel/agent-guards/issues/206) | A shell reading a heredoc through an option, or through /dev/stdin, is not a wrapper, so its body is never read |
| #315 | [#207](https://github.com/bgunyel/agent-guards/issues/207) | dup_stderr's continuation fold is not bash's: it misattributes lines and, before comment blanking, hides a duplication |
| #316 | [#208](https://github.com/bgunyel/agent-guards/issues/208) | dup_stderr is asked of lib/command-scan.sh by name, not of the set the hooks source |
| #317 | [#209](https://github.com/bgunyel/agent-guards/issues/209) | dup_stderr enumerates the open side of a duplication; refusing non-standard fds on the write side would close the class |
| #319 | [#210](https://github.com/bgunyel/agent-guards/issues/210) | prose reader: a phrase wrapped inside a Markdown blockquote reads with a > in it, so an absence pin passes |
| #320 | [#211](https://github.com/bgunyel/agent-guards/issues/211) | A single-token absence pin with an inner hyphen reads raw lines, so a hyphen-wrapped --no-track passes (#192's rule excludes it) |
| #321 | [#212](https://github.com/bgunyel/agent-guards/issues/212) | Presence pins on heading literals are satisfied by a cross-reference, so deleting the statement stays green |
| #322 | [#213](https://github.com/bgunyel/agent-guards/issues/213) | prose builds its fixture path from an unnormalised source, so a .. spelling could climb out of $FIXTURES/prose and rm a real file |
| #323 | [#214](https://github.com/bgunyel/agent-guards/issues/214) | Readers that call comment_reflow directly skip prose_reflow's normalisation, so a tab or an indented # splits a phrase under an absence pin |
| #324 | [#215](https://github.com/bgunyel/agent-guards/issues/215) | Code absence pins read raw lines, so a backslash-continued (or double-spaced) command passes: git worktree \ / remove |
| #325 | [#216](https://github.com/bgunyel/agent-guards/issues/216) | GH-73's CLAIMED_WORD sed matches '<Word> consequences' over raw lines, so a rewrap between them is a false red |
| #326 | [#217](https://github.com/bgunyel/agent-guards/issues/217) | Prose pins: dedicated verbs instead of an audit that parses quotes, and a wrap-safe unarmed |
| #328 | [#218](https://github.com/bgunyel/agent-guards/issues/218) | branch-hygiene Notes overstate what #144's refusal covers during a rotation (#238 follow-up) |
| #331 | [#219](https://github.com/bgunyel/agent-guards/issues/219) | check-hooks summary: a cut row's count is in decoded bytes, not the log's (invalid UTF-8, no final newline) |
| #333 | [#220](https://github.com/bgunyel/agent-guards/issues/220) | dup_stderr residuals after #185: a #-led heredoc line, the settings.json invocation, a discarded pipeline status |
| #334 | [#221](https://github.com/bgunyel/agent-guards/issues/221) | #223's own guards: eight narrow gaps from the review of PR #332 |
| #335 | [#222](https://github.com/bgunyel/agent-guards/issues/222) | The graphql mutation gate reads only query text on the line: -F query=@file, a piped @-, and --input hide mergePullRequest, and a merge is permitted |
| #336 | [#223](https://github.com/bgunyel/agent-guards/issues/223) | The #104 result-prefix audit is keyed on a spelling: a result printed through a variable prefix escapes it |
| #337 | [#224](https://github.com/bgunyel/agent-guards/issues/224) | cs_join joins an even backslash run and a comment's backslash, so `echo done \\`, a newline and `git push origin main` is permitted |
| #338 | [#225](https://github.com/bgunyel/agent-guards/issues/225) | fn_writes calls a writer silent when its write stands on the definition line |
| #339 | [#226](https://github.com/bgunyel/agent-guards/issues/226) | verdict_tail_want and verdict_evals_outside read one spelling of a verdict evaluation (unquoted, `eval --`, two spaces unseen; heredoc and comment text misread) |
| #340 | [#227](https://github.com/bgunyel/agent-guards/issues/227) | Ask the wrapper question of cs_split's fragments instead of raw text? (the ONE SOFT SPOT ticket) |
| #341 | [#228](https://github.com/bgunyel/agent-guards/issues/228) | A command piped or process-substituted into a shell is not a wrapper, so the text it runs is never read: echo 'git push --force origin main' \| sh is permitted |
| #344 | [#229](https://github.com/bgunyel/agent-guards/issues/229) | GH-162's judge refuses two title-first headings that name their own session |
| #345 | [#230](https://github.com/bgunyel/agent-guards/issues/230) | append-only-docs.sh permits rm, mv, cp, truncate, tee and sed -i written straight after (, $( or a backtick |
| #346 | [#231](https://github.com/bgunyel/agent-guards/issues/231) | mutate-hooks.sh cannot register a mutation to checks/library.sh, so helper decisions (#187, #219, #256) are held only by hand runs in comments |
| #347 | [#232](https://github.com/bgunyel/agent-guards/issues/232) | unarmed passes on a zero-byte file by design (#256): audit that every unarmed over a produced file is paired with a presence check |
| #348 | [#233](https://github.com/bgunyel/agent-guards/issues/233) | cs_within_cap reports any pipeline failure as a line over 16 KB |
| #349 | [#234](https://github.com/bgunyel/agent-guards/issues/234) | lacks refuses an empty string by size, so whitespace-only text (a comment_reflow of blank lines) passes as a real absence |
| #351 | [#235](https://github.com/bgunyel/agent-guards/issues/235) | The heredoc pass removes a delimiter's quotes by deleting quote characters, so a body ends on a line bash has already passed and hides a push |
| #352 | [#236](https://github.com/bgunyel/agent-guards/issues/236) | mutate-hooks.sh pass two writes through a symlinked directory on a row's path, outside the working copy |
| #353 | [#237](https://github.com/bgunyel/agent-guards/issues/237) | How the harness's dated rate constants follow from CI's recorded counts has no owner |
| #354 | [#238](https://github.com/bgunyel/agent-guards/issues/238) | GH-162's real-directory loop reads a verdict by its suffix, and its title strip is an unpinned copy of the guard's |
| #355 | [#239](https://github.com/bgunyel/agent-guards/issues/239) | Refuse a dev-log entry's creating Write when its heading contradicts its file name |
| #356 | [#240](https://github.com/bgunyel/agent-guards/issues/240) | The invariance families count a variant identical to its seed as applied, so a transformation that stops transforming stays green |
| #357 | [#241](https://github.com/bgunyel/agent-guards/issues/241) | unarmed fails on a line or in the reflow, so every absence pin is wrap-safe (split from #326) |
| #359 | [#242](https://github.com/bgunyel/agent-guards/issues/242) | GH-162's judge passes over one #<n> before a session, and a second hides it |
| #360 | [#243](https://github.com/bgunyel/agent-guards/issues/243) | GH-162's key pin compares bodies below the opening line, so code on either opening line is unpinned |
| #361 | [#244](https://github.com/bgunyel/agent-guards/issues/244) | Three hand copies of the function-attribution rules, and the check that holds them reads only blank-free regexes |
| #362 | [#245](https://github.com/bgunyel/agent-guards/issues/245) | reads_only_through answers a behavioural question from text, and each review round finds another spelling |
| #363 | [#246](https://github.com/bgunyel/agent-guards/issues/246) | record_dump reads heredocs in function bodies against a grammar bash does not print (false reds, and mis-cut records the foot calls redefined) |
| #379 | [#247](https://github.com/bgunyel/agent-guards/issues/247) | The pre-registration requires an index row per append, and append-only-docs-edit.sh refuses every agent from adding one |
| #517 | [#248](https://github.com/bgunyel/agent-guards/issues/248) | append-only-docs-edit.sh permits any README.md, so a merged eval report kept as a directory can be rewritten |
