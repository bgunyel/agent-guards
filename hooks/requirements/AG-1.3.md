### AG-1.3
- text: The configuration guards itself. An Edit or a Write of
  `.claude/agent-guards.json` is refused whether or not the file exists, in a
  project that declares folders and in one that declares none, and wherever it
  stands, a linked worktree's copy among them; and `rm`, `mv`, `cp`, `sed -i`
  and a truncating `>` onto it are refused by the Bash hook, spelled through
  `./` and a doubled slash too. Reading it with `cat`, and any file whose name
  only begins with it, such as `agent-guards.json.bak`, stay permitted.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it feeds both hooks tool calls on the configuration's
  path in fixture projects
- note: What it does not reach, named: a write through a command the Bash
  hook's verb list does not name, and an append with `>>`, which leaves a file
  that is no longer one JSON value and so is refused whole at the next call --
  the refusing direction, and a person's fix.
- generated: checks/AG-1.sh
