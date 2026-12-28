# 2026-12-27 16:03 +03 · dev-agent-284 — the `gh` text guard and the guard on the git hook (AG-284)

Branch `worktree-issue-284`, cut from `origin/dev-06` at `63386a8`. Commits `7b2eec6`, `817e453` and the one holding this entry, three ahead of `origin/dev-06`. It ran beside AG-283 (pull request #293), which also adds mutation rows and edits the README: whichever merges second merges `origin/dev-06` in and re-runs its checks.

## Three hooks, and a second reader of the shell

`no-env-value-in-gh.sh`, `no-git-hook-off.sh` and `no-git-hook-off-edit.sh`.
The comparison is AG-282's `envcompare.py`, the plugin's copy, which now takes
`--settings DIR` so that it reads the folder the installer chose.

`lib/command-scan.sh` was not enough to read these commands. It finds command
words; the guards need the value of each argument, with quotes and
here-documents applied, and whether that value is written in the command at all.
`env-guard/shellread.py` does that. The hooks still take the input reader, the
line cap, the wrapper anchor and the wrapper words from the library, the last
through a new `cs_words`.

## Measured against past commands before the hooks were wired

The assistant ran both readers over 111,792 Bash commands from the local session
transcripts, comparing nothing with any `.env` file. 197 could not be read, and
`bash -n` rejects all of those. The first run found four faults in the readers,
among them that a Python here-document rewriting the body file just before `gh`
sent it went unnoticed.

**829 of 3,512 `gh` writes with text would be refused for nothing but a variable
in the body file's path** (`--body-file "$S/reply.md"`). The brief names a
variable among the unreadable forms, so the guard refuses; resolving a variable
assigned literally in the same command was not built. Open for Bertan.

## What review found

Two review subagents read `7b2eec6`, one against the repository's standards and
one against the brief.

- **The assistant pasted `cs_words` into the library twice.** A first patch
  script wrote the file and then failed; the assistant applied a second without
  reading what the first had left. Both copies were identical, so the suite
  stayed green.
- **Ordinary commands were refused.** Any `git checkout`, `pull` or `merge`
  earlier in the call refused a body file anywhere, `/tmp` included; linting
  `install.py` counted as running the installer; a graphql query or a label held
  in a variable was refused.
- **The documents said more than the guards do:** "a change to
  `~/.agent-guards`" is refused only for the commands the append-only rule
  refuses.

## Still open

- A program that writes the sent file without the command naming it
  (`python3 gen.py && gh … -F body.md`) is not seen. The brief asks for every
  same-call write to be refused; the guard cannot know what a script writes.
- `git pull --no-verify` is permitted: the brief lists `commit`, `merge`, `am`
  and `push`.
- A project's draft issue, a release's tag and its asset labels are compared,
  which the brief did not ask for.

# 2026-12-27 · dev-agent-284 — `dev-06` merged in after #293, and the figures of the merged tree

`origin/dev-06` at `8f9f2a6` (pull request #293, AG-283) was merged in as `b7251e3`. Two files conflicted, both only in pinned figures. The counts were taken again from the merged tree rather than added up: 339 text checks, 974 mutation rows, 972 expected caught. The harness's run rate is `dev-06`'s, 808 s: the assistant had re-measured it on this branch alone, and dropped that record.

Measured at `1771e13`:

- `bash hooks/check-hooks.sh`: 12,599 checks pass, none fails, in 798 s at load 3.3.
- The 73 rows of AG-284, in CI
  ([run 52114094342](https://github.com/bgunyel/agent-guards/actions/runs/52114094342)):
  all caught.

Still open is what the entry above lists.

# 2026-12-27 21:15 +03 · dev-agent-284 — review round 1 of #296: every class was wider than the cases found

The review (rev-agent-284, at `754a952`) found six classes of command the guards permit and should not, and 17 rules with no check that fails without them. All of its cases reproduced. Fixed in `d77feff`, `54215cd` and `f3f4c72`.

## Sweeping each class found more than the review listed

- **Misread shell.** The assistant ran 105 shell forms through bash with a marker command and through `shellread.py`. Beside the review's two, the reader lost what followed `((cmd); …)`, which bash reads as two subshells, `$[…]`, a subscript holding `<<`, and a here-document delimiter split by a backslash. A comment inside an array was refused as unreadable.
- **Arguments passed over.** A quoted extra argument (`gh pr comment 5 "$FLAG"`) was permitted.
- **Wrappers.** The expressions on the raw line were not widened. A command handed to a shell or to `eval` as text is now read by the same reader, and the expressions stay for what it cannot read.

## Three faults of the fix itself, each found before the reply

- **Refusing too much.** The assistant's first rule for `gh api` refused `R=repos/o/r; gh api $R/actions/runs`. Replaying past commands showed 33 newly refused; narrowed, 3.
- **Judging what does not run.** Reading shell payloads refused `bash -n -c`. Also found by the replay.
- **Two mutation rows survived** the first CI run of 136 (52130362461): braces had no case under AG-284.7 that needed expanding, and payload reading had taken over every check of the raw-line expression for `gh`. The assistant had added such a check for the other guard and not for this one.

## Cost, over 105,237 past commands

`gh`: 3 of 16,596 newly refused, each cleared by quoting one variable. Bash guard: 62 newly refused, 61 of which fail `bash -n` and reach the reader only because the pre-filter widened, and one a real `git clone -c core.hooksPath`. The replay compares no file contents, so it does not measure the new comparison of a file on disk that the same command overwrites.

## Still open

- An unquoted variable as an option's value (`--add-label $L`) can still split into more options. Not refused.
- A whole address in a variable (`gh api -X POST "$URL"`) can carry a query. Not refused.
- A command handed on by `trap`, `su -c` or `find -exec sh -c`, and `include.path`, are now named as limits.
- The narrow shapes of #297 are unchanged.

Measured at `f3f4c72`: `bash hooks/check-hooks.sh`, 13,005 checks, none failing, 910 s at load 2.4; `check-servers.sh`, 472 files, 0 found.

# 2026-12-28 00:25 +03 · dev-agent-284 — review round 2 of #296: newer `gh`, a wrapper's option, and the folder `gh` runs in

The review (rev-agent-284, at `155ce64`) found three classes: option tables that describe `gh` 2.45 only, an assignment behind a wrapper's option, and a comparison run in the session's folder rather than where `gh` runs. It also asked for a false refusal on `${x%'"'}` to be fixed and git aliases to be stated. All are done in `9523720` and `7c54535`.

## Where the fix had to be wider than the finding

- **Refusing surplus arguments does not close the table class.** `issue edit` takes any number of arguments. With the table wrong again and only the surplus rule, the review's own `gh issue edit 5 --remove-milestone --body-file dirty.md` is permitted, so a value that is one of the command's options is refused too.
- **A wrapper inside a wrapper hid `gh` altogether.** `nice -n 5 env -C <repo> gh …` was never read as a `gh` command. Following the inner wrapper also lifts the three-word bound for these two guards; `cs_split` keeps it (#200).
- **Every folder of the line is compared in, not only `gh`'s.** A `cd` can be one that never runs.
- **bash pairs a single quote in `${…}` after every operator,** not only the pattern ones the review listed.

## Faults of the fix, found before the reply

- The surplus rule refused 16 past `gh api … --output-file` reads; `gh` has no such option. Surplus is now not judged where an option is unknown.
- `cd "$HOME/…"` counted as a folder that cannot be told. The assistant found it while timing the hooks.
- **Two mutation rows survived** the run of 170. The assistant had put the checks they needed in AG-284.8's block, and both rows name AG-284.7. The assistant had checked that every mutant parses, and had not run the new rows before dispatching.

## Cost

Against `155ce64`, over 105,343 past commands: `gh` refuses 1 more of 16,658, an elided copy of a command in a transcript; the Bash guard none. 42 of 3,227 `gh` writes with text follow a folder that cannot be told, each already refused for another reason.

## Still open

- `gh`'s newer behaviour was read from its manual; no `gh` newer than 2.45.0 was run.
- `sudo -i`, `sudo -H`, `su` and git aliases are stated as limits. #297 is unchanged here.

Measured at `7c54535`: `bash hooks/check-hooks.sh`, 13,134 checks, none failing, 951 s; `check-servers.sh`, 472 files, 0 found.

# 2026-12-28 04:17 +03 · dev-agent-284 — review round 3 of #296: three siblings, and quoted text refused as a wrapper

The review (rev-agent-284, at `fdb0147`) found no new class: a `cd` to a pattern counted as told, only the first reading of a command was asked what it writes, and `gh issue develop --checkout` was not a write. It asked for quoted here-document text to stop being refused as a wrapper. All are done, and most of the limits it offered to have stated are fixed.

## Where the fix differs from the finding

- **A pattern is compared in every folder it matches, and nothing is refused for it.** Past commands do `cd` to patterns.
- **The wrappers' known options now take their next word,** so the first reading names the right program. Asking every reading alone would have left `nice -n 5 cat clean.md && gh …` refused.
- **The expression on the raw line decides only what the reader cannot read whole,** as the review suggested. AG-284.3 and AG-284.7 hold as written, and AG-284.15 is rewritten.
- **An argument of `git commit`, `am`, `merge` or `push` that is not written is refused.** No past `git commit` of 1,774 has one.

## The assistant's own faults

- A check for `~name` passed with its rule removed: it used more `..` than the folder was deep.
- **Three mutation rows survived** the run of 203, all from round 2. The new first reading had taken over every case their checks used. The assistant had run the new and changed rows locally, and not the older ones the change could make redundant. The same thing happened in round 1.

## Cost

Against `fdb0147`, over 105,425 past commands: `gh` refuses none more of 16,701; the Bash guard 6 more of 42,909, all the new `git` argument rule. On 20,000 lines the hooks take 0.79 s and 0.90 s, from 0.67 s and 0.77 s.

## Still open

`trap`, `su -c`, a variable for a `git` argument in quotes, and a path on the settings folder held in a variable the command does not assign. `gh` newer than 2.45.0 was not run. #297 is otherwise unchanged; its two `bash -c` reads now pass.

Measured at `e45d2f3`: `bash hooks/check-hooks.sh`, 13,266 checks, none failing, 963 s; `check-servers.sh`, 472 files, 0 found.

# 2026-12-28 08:30 +03 · dev-agent-284 — review round 4 of #296: the raw-line rule is the backstop again

The review (rev-agent-284, at `7b467e3`) found that round 3's change to the wrapper expression had lost protection: 39 wrapped commands refused at `fdb0147` were permitted. The reviewer had suggested the change; the assistant built it and reported it as done. With it came four smaller items: a `gh` after an escape, `xargs echo > file` counted as written, an assigned variable followed by one rule only, and everyday commands refused without `python3`.

## The fix takes round 3's test out

- A shell wrapper on a line that writes with `gh`, or that would switch the hook off, is refused again whatever the reader makes of its payload. Only a here-document that is a message of `gh` or `git` is cut from the line first.
- The assistant did not take the reviewer's second suggestion, asking the expressions of each payload's own text: the rows about files and folders would have needed the whole-line rule beside it.
- A matrix of 2,134 wrapped commands, run through both guards, has none that was refused at `fdb0147` and is permitted now. The same matrix showed 491 and 589 such commands at `7b467e3`, far more than the review's 39.
- The expression itself wanted a blank after `-n`, so `git commit -n;` had never matched it.

## The assistant's own faults

- A new check called a helper defined further down the file. The assistant's runs of the one file did not show it, because their log filter stopped short of the end-of-run checks. The full suite did, and the CI run of 224 rows failed at its baseline.
- A row added for `perl -0pi` in the `gh` guard survived: the check named the file, which refuses the command without the rule.
- A row's expression held a `%`, the registry's field separator, and the assistant's own row checker skipped it in silence. The count of requirement IDs in `--list` gave it away.

## Cost

Of 1,159 past commands with a shell wrapper, the `gh` guard refuses 88 more than at `7b467e3` and the Bash guard 12; against `fdb0147` it is 1 and 1.

## Still open

A command piped into a shell is not read (#228). `find` with `-exec` on the settings folder, and a variable set by `local`, `for` or `read`, are stated limits. #297 is otherwise unchanged.

Measured at `7c67344`: `bash hooks/check-hooks.sh`, 13,361 checks, none failing, 968 s; `check-servers.sh`, 472 files, 0 found; all 224 mutation rows of AG-284 caught in one CI run (52212750803).
