### AG-1.2
- text: The folders both append-only hooks guard are the ones the project's
  `.claude/agent-guards.json` declares, and only those. A declared folder
  outside `docs/`, `notes/history.d`, has an existing file refused by
  `append-only-docs.sh` and `append-only-docs-edit.sh` alike, its `.` matched
  as itself, so `notes/historyXd` is another directory; a new file in it and
  its README stay writable; and clause-and-effect's `docs/dev-log`, not
  declared there, is not guarded. The heading correction of
  clause-and-effect's ADR 0003 is made in a folder of kind `dev-log`, whatever
  its path, and refused in one of kind `append-only`. A project with no file,
  or one declaring an empty list, guards no folder; one whose file cannot be
  read refuses every call either hook sees, `ls` and an edit of a source file
  among them.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it feeds both hooks tool calls in fixture projects, each
  with a configuration of its own or none
- note: Clause-and-effect's three folders are the host's configuration, which
  every other check of the two hooks runs under (the driver exports the host
  as `CLAUDE_PROJECT_DIR`), so the rules those checks pin are asked of a
  declared folder there; this entry is what changes with the declaration.
- generated: checks/AG-1.sh
