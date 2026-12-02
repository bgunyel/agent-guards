### AG-1.7
- text: The housekeeping skill's `housekeeping-commands.sh` plans for the
  project it is handed as `CLAUDE_PROJECT_DIR`, or for the working directory
  where that is unset, and runs the report that ships beside it in the
  plugin, `../../hooks/report-stale-branches.sh`; not the repository three
  levels above where it stands, nor a report under that repository's
  `.claude/hooks/`, which installed as a plugin are the plugin cache's and
  nothing. A copy in a plugin layout outside every repository plans for the
  repository it is handed; one handed no project, run from a linked worktree,
  plans for that worktree's repository and names its main checkout; and one
  handed a directory that is not there prints no command, says it could not
  enter the directory, naming it, and exits 1.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it runs the generator from a plugin layout of copies,
  against a fixture repository and a gh stand-in
- note: The housekeeping section's fixture is the same plugin layout since
  this entry, so a generator that read its own location fails there too; it
  stops the run, though, at its guard that the report classified the fixture,
  and these rows are the ones that name the requirement.
- generated: checks/AG-1.sh
