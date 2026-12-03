### AG-8.1
- text: `tools/check-config.sh <repository>` requires the repository's
  `.claude/settings.json` to be one JSON object that declares the marketplace
  `agent-guards` with source `{"source": "github", "repo":
  "bgunyel/agent-guards"}`, sets `enabledPlugins["agent-guards@agent-guards"]`
  to true, and sets `worktree.baseRef` to `"fresh"`. Each is a row of its own;
  a file that is not there, or is not one JSON object, is one FAIL row. It
  exits 0 when no row FAILs, 1 when one does, and 2, with a usage line, when
  it is not given one directory.
- from: AG-8
- kind: defect-permitting
- status: active
- direction: static: it drives check-config.sh against fixture repositories
  and reads its rows
- note: agent-guards is held to the same rows. Its own sessions run the
  working tree with `claude --plugin-dir .`, which replaces the installed
  release of the same name, so it enables the plugin like any repository.
- generated: checks/AG-8.sh
