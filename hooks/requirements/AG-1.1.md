### AG-1.1
- text: One reader, `cs_config` in `lib/command-scan.sh`, reads
  `.claude/agent-guards.json` under `CLAUDE_PROJECT_DIR`, or under the
  working directory when it is unset. With no file there it answers nothing
  and succeeds: nothing is protected and no group is declared. A file that is
  there is judged whole on every call, whatever was asked, and refused, with
  status 2 and a message naming the hook, the file and every problem in it,
  when jq is not on PATH, when jq cannot open it (a directory, a link to
  nothing), when it is not exactly one JSON value or not an object, and when
  it holds a key outside `protected_folders` and `uv_groups`, a folder entry
  that is not an object, has a key outside `path` and `kind`, has no path or
  no kind, has a path that is not relative plain segments (letters, digits,
  `_`, `.` and `-`, none of them `.` or `..`, a newline refused), has a kind
  that is neither `append-only` nor `dev-log`, a path given twice, a folder
  inside another, a uv group other than `test` or `migrations`, or a group
  name outside the name grammar. A valid file is answered: `folders` gives a
  line per folder, `<kind> TAB <path>`, and `uv_group <name>` the declared
  group or nothing. A question it does not answer is refused.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it drives the reader against fixture project
  directories
- note: No hook calls it yet (step 3b of AG-1); the hooks that do are 3c and
  3d, and each will require it under THE LOAD CONTRACT. A file that cannot be
  read is refused rather than read as "nothing protected", because a typo in a
  key would otherwise switch every guard off without a word.
- generated: checks/AG-1.sh
