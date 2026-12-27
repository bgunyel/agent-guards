# Per-repository configuration

Each repository that installs agent-guards says what is specific to it in one
committed file, `.claude/agent-guards.json`. The hooks hold the rules; this
file holds the repository's names for the things the rules are about.

**Status (step 3f): every key is read.** `server_exceptions` is AG-283's,
and no hook asks for it: the server check does. `cs_config` in
`hooks/lib/command-scan.sh` is the one reader, with every refusal below
(requirement AG-1.1). Both append-only hooks guard the folders it declares and
the file itself (AG-1.2, AG-1.3); the pytest and Alembic hooks pin their tool to
the group it declares, and are off where it declares none (AG-1.5); which
hooks read it is derived (AG-1.4); and `report-stale-branches.sh` reports on
the project it is handed, the one the file is read from (AG-1.6), as does the
housekeeping skill's generator, which runs the report beside it in the plugin
(AG-1.7). A refusal names this file where its rule's value comes from it, and
no hook cites clause-and-effect's CLAUDE.md (AG-1.8). This document marks what
each later sub-step adds.

## Where it is read from

`$CLAUDE_PROJECT_DIR/.claude/agent-guards.json`. Claude Code sets
`CLAUDE_PROJECT_DIR` to the directory the session was started in, which in a
session started in the main checkout stays the main checkout while the agent
works in a linked worktree. So the configuration is the main checkout's copy,
and a branch's edit of the file takes effect when it is merged and checked out
there, not while it is on the branch.

## The file

clause-and-effect's, which is also the check suite's fixture host
(`hooks/fixtures/host/.claude/agent-guards.json`):

```json
{
  "protected_folders": [
    {"path": "docs/dev-log",         "kind": "dev-log"},
    {"path": "docs/lessons-learned", "kind": "append-only"},
    {"path": "docs/eval-reports",    "kind": "append-only"}
  ],
  "uv_groups": {"test": "test", "migrations": "migrations"}
}
```

### `protected_folders`

The folders whose existing files are history: a new file may be written, a
file that exists is never changed, moved or removed (`append-only-docs.sh` for
Bash, `append-only-docs-edit.sh` for Edit and Write). Each entry has:

- `path`: the folder, relative to the repository root. One or more segments
  separated by `/`, each made of letters, digits, `_`, `.` and `-`, and none of
  them `.` or `..`. No leading or trailing `/`. The folder need not be under
  `docs/`.
- `kind`, one of:
  - `append-only`: the rule above and nothing more.
  - `dev-log`: the rule above, plus the dev-log rules: entries are named
    `devlog_YYYY-MM-DD_SESSION-NAME.md`, and the one edit permitted on an
    existing entry is the correction of the session segment of its first-line
    heading onto the name the file carries (clause-and-effect's ADR 0003,
    clause-and-effect#177).

A folder's own `README.md` stays editable in either kind: it describes the
folder, it is not an entry. That is the `README.md` directly in the folder, with
no other protected folder above it. A `README.md` deeper in the folder is an
entry like any other file there, so a report kept as a directory, whose
`README.md` is the report, is history.

A folder is matched by its path segments wherever they stand, so in a project
that itself stands under a directory of a protected folder's name, every
existing file of the project is under that folder. Its own folders' `README.md`
files are then not exempt: an Edit or Write of one is refused. Being in a linked
worktree under `.claude/worktrees/` does not by itself make that the case.

No folder may be declared inside another declared folder, and no path may be
declared twice: each guarded file has exactly one kind.

**No file, no `protected_folders`, or an empty list: nothing is protected.**

### `uv_groups`

The uv dependency groups that tools are pinned to:

- `test`: the group pytest runs through (`pytest-via-uv-group.sh`).
- `migrations`: the group Alembic runs through (`alembic-via-uv-group.sh`).

A group name is letters, digits, `_`, `.` and `-`. **A group that is not
declared switches its guard off**: a guard that required a `test` group in a
repository without one would refuse every test run there.

### `server_exceptions`

The server names the [server check](../README.md#check-for-server-names) lets
pass, one exact name each, with the reason it may stay:

```json
{
  "server_exceptions": [
    {"name": "db.partner.example.org", "reason": "published by the partner for anyone to use"}
  ]
}
```

(`.example.org` names pass the check anyway; a real entry holds the name the
check found.)

- `name`: letters, digits, `_`, `.`, `-` and `:`, neither opening nor ending
  with a dot. It is one exact server name, or one IP address without brackets:
  no pattern, no suffix, no port. Letter case is ignored, as in any server name.
  Where a file writes a name with a slot in it, such as `db.$REGION.` in front
  of a domain, write the name without the slot's label.
- `reason`: text that is not blank.

An excepted name passes everywhere in the repository, in this file too. It
covers that name alone: excepting a full name does not except its first part
where that stands by itself, and excepting the first part does not except the
full name. No name may be listed twice. An entry's messages give its position,
never its name, and the check reads the file out of the commit it checks, so an
exception shows in the pull request that needs it.

**The order for using the key.** An older plugin, or a `config-check` pinned to
an older release, does not know it and refuses the whole file, which blocks
every call a guard sees. So first update the installed plugin and move the pins
of the called workflows to a release that reads it, then add the key. A
repository with no exception never needs it.

### What is not here

The branch names. `main` as the protected branch and `dev-NN` as the working
branches are the defaults every repository is set up with (measured 2026-11-17:
none needs another value yet), so they take no setting until one does.

## A file that cannot be read is a refusal

A file that is present but is not valid JSON, has a key not listed above,
an entry without a `path` or a `kind`, an unknown kind, a path or a group name
outside the rules above, a duplicate path or a folder inside another, is
refused whole: every call a guard sees is blocked, with a message naming the
file and what is wrong with it, and the SessionStart report says the same.
Nothing falls back to "nothing protected", because a typo such as
`protected_folder` would otherwise switch the guards off without a word.

An unknown key is named in the message only when it reads as a key: letters, at
most 19 of them, or words joined by `_`. CI prints these messages into a public
log, and a server name written at the wrong level is an unknown key.

## The file guards itself

An edit of `.claude/agent-guards.json` by an agent is refused (Edit, Write,
and the Bash rules that refuse `rm`, `mv`, `cp`, `sed -i` and `>` on a
protected file). Emptying `protected_folders` would otherwise be one edit away
from rewriting the history it protects. Changing the configuration is a
person's edit, made outside an agent session, like `.claude/settings.json`.

## Which paths are guarded: the #159 trade, kept

A protected folder is matched on the path's own segments, anywhere in the
normalised absolute path, and not against where the project root is
(clause-and-effect#159). That is what makes the guard work in a linked
worktree, where agents work. It also means an existing file at a protected
path is refused in any checkout, another repository's included: refusing is
visible and one edit away from being routed around, while a silently permitted
rewrite of history is neither. The configuration narrows *which* folders are
protected; it does not change *how* a path is matched.

## Sub-steps

| Sub-step | What reads the file |
|---|---|
| 3a | Nothing. This document and the fixture host's file. |
| 3b | `lib/command-scan.sh` gets the one reader, with the refusals above. |
| 3c | Both append-only hooks read `protected_folders`; the file guards itself. |
| 3d | The pytest and Alembic hooks read `uv_groups`. |
| 3e | `report-stale-branches.sh` finds the project from `CLAUDE_PROJECT_DIR`. |
| 3e′ | The housekeeping generator finds it the same way, and the report in the plugin's `hooks/`. |
| 3f | Nothing new; the refusals name this file, and no longer cite clause-and-effect's CLAUDE.md. |
