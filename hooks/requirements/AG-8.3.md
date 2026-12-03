### AG-8.3
- text: `check-config.sh` runs the hooks in its own tree against the
  repository, feeding each a tool call and running nothing it judges: a
  commit on `main`, in a scratch repository, is refused; a Write of
  `.claude/agent-guards.json` is refused; for each protected folder, an Edit
  and an `rm` of its first entry (by name, `README.md` and dot files left
  out) are refused and a Write of a new entry is permitted; for each declared
  uv group, its tool run bare is refused and run through the group is
  permitted. Each is a row that is `ok` only when the hook's verdict is the
  one wanted, and FAILs on the other verdict or any other exit status. A
  folder holding no entry is a `note` row.
- from: AG-8
- kind: defect-permitting
- status: active
- direction: static: it drives check-config.sh with the real hooks and with
  stub hooks that permit or refuse everything, and reads its rows
- generated: checks/AG-8.sh
