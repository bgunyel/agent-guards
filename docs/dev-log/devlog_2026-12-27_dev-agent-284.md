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
