### AG-8.2
- text: `check-config.sh` reads `.claude/agent-guards.json` through
  `cs_config`, the hooks' own reader: a file it refuses is one FAIL row
  carrying the reader's message, and no file is a `note` row saying nothing
  is protected and no group is pinned. A declared protected folder that is
  not a directory in the repository is a FAIL row, and so is a declared uv
  group that pyproject.toml's `[dependency-groups]` does not hold, or a group
  declared in a repository without pyproject.toml.
- from: AG-8
- kind: defect-permitting
- status: active
- direction: static: it drives check-config.sh against fixture repositories
  and reads its rows
- note: A misspelt folder path protects nothing and nothing else says so,
  which is why an absent folder FAILs rather than notes (decided 2026-12-02).
- generated: checks/AG-8.sh
