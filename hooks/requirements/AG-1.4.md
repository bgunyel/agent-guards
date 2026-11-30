### AG-1.4
- text: Which hooks read the configuration is derived: every hook
  `hooks.json` registers whose code, with whole-line `#` comments stripped,
  calls `cs_config`. Each has a table of cases in the AG-1 issue file, and a
  derived hook with none is a failing row. Each case is asked with the project
  directory a main checkout and a linked worktree of it, the configuration
  committed in the first and checked out in the second, so that a hook which
  found its configuration anywhere but under the project directory it was
  handed is red.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it reads hooks.json and the hooks' text, and feeds each
  derived hook its cases from both checkouts
- note: Not GH-159.3's derivation, which asks the hooks that resolve a path
  against the project root where a path is; a hook that reads the
  configuration need not resolve any path, and the pytest and Alembic hooks
  will read it for a group name alone (step 3d).
- generated: checks/AG-1.sh
