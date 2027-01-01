#!/bin/bash
# THE ISSUE FILE OF AG-1: each repository's own values, read from its
# `.claude/agent-guards.json`, in place of clause-and-effect's hard-coded ones.
#
# Why: carried as a plugin, the hooks still name clause-and-effect's three
# append-only folders and its two uv groups, so in any other repository they
# guard folders that are not there and pin groups it does not have. What the
# file may hold, and why each refusal below is one, is agent-guards'
# docs/configuration.md. This file grows with the sub-steps of the work: 3b,
# the one reader, is here first; the hooks that call it follow.
#
# WHAT IS DRIVEN is `cs_config`, the reader in lib/command-scan.sh, over
# fixture project directories, each holding a `.claude/agent-guards.json` or
# none, and the fixture host's own file.

section "=== issue AG-1: each repository's own values, read from .claude/agent-guards.json ==="

needs SETTINGS HK_PLUGIN HK_BIN HK_PRS_R HK_PRS_BASE

requirement AG-1.1 <<'REQ'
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
REQ
shape_pin 'AG-1.1:static'

AG1="$FIXTURES/ag1"
mkdir -p "$AG1"
ag1_project() {  # ag1_project <name> <file content> -- a project directory holding that configuration
  mkdir -p "$AG1/$1/.claude" && printf '%s' "$2" > "$AG1/$1/.claude/agent-guards.json"
}
# What the reader answers, its status, and what it refused for, the
# problem list cut out of the message; `ag1_ask_raw` gives the message whole.
ag1_ask() {  # ag1_ask <project dir> <question...>
  local out err st
  out=$(CLAUDE_PROJECT_DIR="$1" cs_config "${@:2}" 2>"$AG1/.err"); st=$?
  err=$(sed -e 's/^.*every call it judges until it is fixed: //' -e 's/\. Refusing rather than permitting.*$//' \
            -e 's/^Blocked: .* could not read .* as JSON.*$/not JSON/' "$AG1/.err")
  printf '%s|status %s|%s' "$out" "$st" "$err"
}

req AG-1.1
mkdir -p "$AG1/none"
tok 'no file: no folder, no group, and success' \
  '|status 0|||status 0|' "$(ag1_ask "$AG1/none" folders; printf '|'; ag1_ask "$AG1/none" uv_group test)"
tok 'the fixture host'"'"'s file reads as clause-and-effect'"'"'s three folders and two groups' \
'dev-log	docs/dev-log
append-only	docs/lessons-learned
append-only	docs/eval-reports|status 0||test|status 0||migrations|status 0|' \
  "$(ag1_ask "$REPO_ROOT" folders; printf '|'; ag1_ask "$REPO_ROOT" uv_group test; printf '|'; ag1_ask "$REPO_ROOT" uv_group migrations)"
ag1_project empty-object '{}'
ag1_project empty-list '{"protected_folders": [], "uv_groups": {}}'
tok 'an empty object and empty lists declare nothing, and succeed' \
  '|status 0|||status 0|' "$(ag1_ask "$AG1/empty-object" folders; printf '|'; ag1_ask "$AG1/empty-list" uv_group test)"
ag1_project one-group '{"uv_groups": {"test": "dev.tests_1"}}'
tok 'a group not declared is no answer, and a declared one is its name' \
  '|status 0||dev.tests_1|status 0|' "$(ag1_ask "$AG1/one-group" uv_group migrations; printf '|'; ag1_ask "$AG1/one-group" uv_group test)"
mkdir -p "$AG1/cwd/.claude" && cp -- "$REPO_ROOT/.claude/agent-guards.json" "$AG1/cwd/.claude/"
tok 'with CLAUDE_PROJECT_DIR unset, the working directory is the project' \
  'dev-log	docs/dev-log' "$(unset CLAUDE_PROJECT_DIR; cd "$AG1/cwd" && cs_config folders | head -1)"

ag1_project not-json 'protected_folders: []'
ag1_project empty ''
ag1_project two-values '{}{}'
ag1_project null 'null'
ag1_project a-list '[]'
mkdir -p "$AG1/a-directory/.claude/agent-guards.json"
mkdir -p "$AG1/dangling/.claude" && ln -sfn "$AG1/no-such-file" "$AG1/dangling/.claude/agent-guards.json"
tok 'a file that is not one JSON object is refused, each for what it is' \
'|status 2|not JSON
|status 2|it is not one JSON value
|status 2|it is not one JSON value
|status 2|it is not a JSON object
|status 2|it is not a JSON object
|status 2|not JSON
|status 2|not JSON' \
  "$(for p in not-json empty two-values null a-list a-directory dangling; do ag1_ask "$AG1/$p" folders; echo; done)"
ag1_project everything-wrong '{"protected_folder": [], "protected_folders": [{"path": "docs/x"}, {"path": "/abs", "kind": "weird"}, {"path": "docs/x", "kind": "dev-log"}, {"path": "docs/x/y", "kind": "append-only", "extra": 1}, {"path": "a/../b", "kind": "dev-log"}, "docs/z", {"path": "", "kind": "dev-log"}, {"path": "docs/", "kind": "dev-log"}, {"path": "docs/a\nappend-only\tsrc", "kind": "dev-log"}], "uv_groups": {"test": "has space", "lint": "x"}}'
tok 'every problem in a file is named, in one refusal' \
  '|status 2|the unknown key protected_folder; protected_folders[0] has no kind; protected_folders[1].path is not a relative path of plain segments; protected_folders[1].kind is neither append-only nor dev-log; protected_folders[3] has the unknown key extra; protected_folders[4].path is not a relative path of plain segments; protected_folders[5] is not an object; protected_folders[6].path is not a relative path of plain segments; protected_folders[7].path is not a relative path of plain segments; protected_folders[8].path is not a relative path of plain segments; docs/x is declared twice; docs/x/y is inside docs/x; uv_groups.test is not a group name; uv_groups has the unknown key lint' \
  "$(ag1_ask "$AG1/everything-wrong" folders)"
tok 'and the whole file is judged whatever is asked: a folder problem refuses the group question too' \
  '|status 2|protected_folders[0] has no kind' \
  "$(ag1_project folder-wrong '{"protected_folders": [{"path": "docs/x"}], "uv_groups": {"test": "test"}}'; ag1_ask "$AG1/folder-wrong" uv_group test)"
ag1_project not-a-list '{"protected_folders": {"path": "docs/x", "kind": "dev-log"}, "uv_groups": ["test"]}'
tok 'a folder list that is not a list and groups that are not an object are refused' \
  '|status 2|protected_folders is not a list; uv_groups is not an object' "$(ag1_ask "$AG1/not-a-list" folders)"
tok 'the refusal names the hook, the file and the reason, and says it refuses rather than permits' \
  "Blocked: ${0##*/} refuses $AG1/folder-wrong/.claude/agent-guards.json as it stands, and so every call it judges until it is fixed: protected_folders[0] has no kind. Refusing rather than permitting, because a configuration that cannot be read could be one that protects something." \
  "$(CLAUDE_PROJECT_DIR="$AG1/folder-wrong" cs_config folders 2>&1 >/dev/null)"
tok 'with jq not on PATH, a file there is refused and jq named; no file needs no jq' \
  "status 2|Blocked: jq is not on PATH, so ${0##*/} cannot read $REPO_ROOT/.claude/agent-guards.json. Refusing rather than permitting; installing jq lifts this.|status 0" \
  "$(PATH=/nonexistent; CLAUDE_PROJECT_DIR="$REPO_ROOT" cs_config folders 2>"$AG1/.err"; printf 'status %s|%s|' "$?" "$(< "$AG1/.err")"
     CLAUDE_PROJECT_DIR="$AG1/none" cs_config folders; printf 'status %s' "$?")"
tok 'a question it does not answer is refused, and says so' \
  "status 2 status 2 status 2|Blocked: ${0##*/} asked cs_config a question it does not answer, \"uv_group lint\". Refusing rather than permitting." \
  "$(for q in folderz 'uv_group lint' ''; do CLAUDE_PROJECT_DIR="$REPO_ROOT" cs_config $q 2>"$AG1/.err"; printf 'status %s ' "$?"; done | sed 's/ $//'
     printf '|'; CLAUDE_PROJECT_DIR="$REPO_ROOT" cs_config uv_group lint 2>&1)"

# STEP 3c: THE TWO APPEND-ONLY HOOKS READ THE FOLDERS, AND THE FILE GUARDS ITSELF.
requirement AG-1.2 <<'REQ'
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
REQ
requirement AG-1.3 <<'REQ'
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
REQ
requirement AG-1.4 <<'REQ'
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
  read it for a group name alone (AG-1.5).
REQ
requirement AG-1.5 <<'REQ'
- text: The group `pytest-via-uv-group.sh` pins pytest to is the project's
  `uv_groups.test`, and the group `alembic-via-uv-group.sh` pins Alembic to is
  its `uv_groups.migrations`. In a project declaring `check.suite` as its test
  group, `uv run --group check.suite pytest` is permitted, and `--group test`
  is refused, as is `--group checkXsuite`, whose `X` stands where the `.` is.
  Every refusal names the declared group. A group that is not declared
  switches its guard off: there, bare `pytest`, `uvx pytest` and bare
  `alembic` are permitted, and a project with no file switches both guards
  off. A project whose file cannot be read refuses every call either hook
  sees, `ls` among them.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it feeds both hooks tool calls in fixture projects, each
  with a configuration of its own or none
- note: The guard switched off is a decision of record, in
  docs/configuration.md: a guard requiring a group that the repository does
  not have would refuse every run of the tool there. Clause-and-effect
  declares both groups, under their old names, which is the host's
  configuration, so every other check of the two hooks pins the same rules
  as before.
REQ
requirement AG-1.6 <<'REQ'
- text: `report-stale-branches.sh` reports on the project it is handed as
  `CLAUDE_PROJECT_DIR`, or on the working directory where that is unset --
  where `cs_config` reads the configuration from -- and not on the directory
  two levels above where the file stands, which installed as a plugin is the
  plugin's and no repository. A copy standing outside any repository reports
  on the repository it is handed; one standing in a repository, handed no
  project, reports on its working directory; and one handed a directory that
  is not there says the branches were not read, naming it, and exits 0.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it runs copies of the report standing where their
  grandparent is not the project, through report_says
- note: Every other run of the report stands its copy at
  `<project>/.claude/hooks/`, clause-and-effect's layout, and report_says hands
  it that grandparent as its project; a report that read its own location
  passes all of them, and fails here.
REQ
requirement AG-1.7 <<'REQ'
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
REQ
requirement AG-1.8 <<'REQ'
- text: No registered hook, and nothing under `lib/`, names
  clause-and-effect's `CLAUDE.md`, its `make test`, or Bertan outside its
  comments. A refusal states its rule as the repository's, and names
  `.claude/agent-guards.json` where the rule's value is read from there; a
  decision that is not an agent's is a person's. Which files are read is
  derived from `hooks.json` and `lib/`, and a file of either that cannot be
  read is named, not passed.
- from: AG-1
- kind: doc-claim
- status: active
- direction: static: it reads the registered hooks' and the library's code,
  comments set aside, and runs the same reader over a fixture that plants each
  name
- note: Comments keep their history: a hook's header citing the issue or
  review that shaped it is the record of why, and is clause-and-effect's
  history as much as agent-guards'. The skills are AG-1.9's.
REQ
requirement AG-1.9 <<'REQ'
- text: No skill names clause-and-effect's `CLAUDE.md`, its `make test`, or
  Bertan: not a `SKILL.md`, whose every line is read, prose and front matter
  alike, and not a script beside one, outside its comments. A procedure that is
  not an agent's is a person's. Which files are read is derived from
  `skills/`, and there must be some.
- from: AG-1
- kind: doc-claim
- status: active
- direction: static: it reads the plugin's skills, and runs the same reader
  over a fixture that plants each name
REQ
shape_pin 'AG-1.2:static AG-1.3:static AG-1.4:static AG-1.5:static AG-1.6:static AG-1.7:static AG-1.8:static AG-1.9:static'

ag1_bash() {  # ag1_bash <command> -- the Bash tool call
  jq -cn --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}'
}
ag1_edit() {  # ag1_edit <Edit|Write> <file> [<old> <new>] -- the Edit or Write tool call
  jq -cn --arg t "$1" --arg f "$2" --arg o "${3-x}" --arg n "${4-y}" \
    'if $t == "Edit" then {tool_name:$t,tool_input:{file_path:$f,old_string:$o,new_string:$n}}
     else {tool_name:$t,tool_input:{file_path:$f,content:"y"}} end'
}
ag1_files() {  # ag1_files <project dir> <relative file>... -- each written, holding one line
  local d="$1" f
  shift
  for f in "$@"; do
    mkdir -p "$d/${f%/*}" && printf 'x\n' > "$d/$f" || {
      echo "the AG-1 fixture file $d/$f was not written; the checks against it would prove nothing" >&2
      exit 1
    }
  done
}
AG1_CUSTOM_CONFIG='{"protected_folders": [{"path": "notes/history.d", "kind": "append-only"}, {"path": "journal", "kind": "dev-log"}], "uv_groups": {"test": "check.suite"}}'
AG1_HEAD_OLD='# 2026-01-01 · session 2 — R'
AG1_HEAD_NEW='# 2026-01-01 · session 5 — R'
ag1_custom_tree() {  # ag1_custom_tree <project dir> -- the files the AG-1.2 rows ask about
  ag1_files "$1" notes/history.d/e.md notes/history.d/README.md notes/historyXd/e.md docs/dev-log/e.md src/main.py
  mkdir -p "$1/journal" "$1/notes/history.d"
  printf '%s\n\nBody.\n' "$AG1_HEAD_OLD" > "$1/journal/devlog_2026-01-01_session-5.md"
  printf '%s\n\nBody.\n' "$AG1_HEAD_OLD" > "$1/notes/history.d/devlog_2026-01-01_session-5.md"
}

req AG-1.2
ag1_project custom "$AG1_CUSTOM_CONFIG"
ag1_custom_tree "$AG1/custom"
AG1C="$AG1/custom"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs.sh BLOCK 'a declared folder outside docs/: rm of an entry' "$(ag1_bash 'rm notes/history.d/e.md')"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs.sh BLOCK 'and sed -i of one, through a dot segment' "$(ag1_bash 'sed -i s/x/y/ notes/./history.d/e.md')"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs.sh ALLOW 'the dot in its name is matched as itself' "$(ag1_bash 'rm notes/historyXd/e.md')"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs.sh ALLOW 'clause-and-effect'"'"'s docs/dev-log, not declared here, is not guarded' "$(ag1_bash 'rm -rf docs/dev-log')"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs.sh BLOCK 'the declared dev-log folder is guarded by its own path' "$(ag1_bash 'rm journal/devlog_2026-01-01_session-5.md')"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs-edit.sh BLOCK 'Edit of an existing entry of the declared folder' "$(ag1_edit Edit "$AG1C/notes/history.d/e.md")"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs-edit.sh ALLOW 'Write of a new entry there' "$(ag1_edit Write "$AG1C/notes/history.d/new.md")"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs-edit.sh ALLOW 'and an Edit of its README' "$(ag1_edit Edit "$AG1C/notes/history.d/README.md")"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs-edit.sh ALLOW 'Edit of the dot-sibling directory' "$(ag1_edit Edit "$AG1C/notes/historyXd/e.md")"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs-edit.sh ALLOW 'Edit of docs/dev-log, not declared here' "$(ag1_edit Edit "$AG1C/docs/dev-log/e.md")"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs-edit.sh ALLOW 'the heading correction in the folder of kind dev-log, journal/' \
  "$(ag1_edit Edit "$AG1C/journal/devlog_2026-01-01_session-5.md" "$AG1_HEAD_OLD" "$AG1_HEAD_NEW")"
REPO_ROOT="$AG1C" feed "$PATH" append-only-docs-edit.sh BLOCK 'and the same correction refused in the folder of kind append-only' \
  "$(ag1_edit Edit "$AG1C/notes/history.d/devlog_2026-01-01_session-5.md" "$AG1_HEAD_OLD" "$AG1_HEAD_NEW")"
for ag1_p in none empty; do
  case $ag1_p in none) mkdir -p "$AG1/$ag1_p" ;; empty) ag1_project empty-folders '{"protected_folders": []}'; ag1_p=empty-folders ;; esac
  ag1_files "$AG1/$ag1_p" docs/dev-log/e.md
  REPO_ROOT="$AG1/$ag1_p" feed "$PATH" append-only-docs.sh ALLOW "$ag1_p: a project declaring no folder guards none, rm -rf docs/dev-log" "$(ag1_bash 'rm -rf docs/dev-log')"
  REPO_ROOT="$AG1/$ag1_p" feed "$PATH" append-only-docs-edit.sh ALLOW "$ag1_p: nor an Edit of an existing docs/dev-log file" "$(ag1_edit Edit "$AG1/$ag1_p/docs/dev-log/e.md")"
done
ag1_project broken '{"protected_folder": []}'
ag1_files "$AG1/broken" src/main.py
REPO_ROOT="$AG1/broken" feed "$PATH" append-only-docs.sh BLOCK 'a configuration that cannot be read refuses every command, ls among them' "$(ag1_bash 'ls')"
REPO_ROOT="$AG1/broken" feed "$PATH" append-only-docs-edit.sh BLOCK 'and every edit, of a source file among them' "$(ag1_edit Edit "$AG1/broken/src/main.py")"
REPO_ROOT="$AG1/broken" feed_says "$PATH" append-only-docs-edit.sh 'the unknown key protected_folder' 'and the refusal names what is wrong' "$(ag1_edit Edit "$AG1/broken/src/main.py")"

req AG-1.3
for ag1_p in custom none; do
  ag1_d="$AG1/$ag1_p"
  [ -e "$ag1_d/.claude/agent-guards.json" ] && ag1_had=exists || ag1_had='not there'
  REPO_ROOT="$ag1_d" feed "$PATH" append-only-docs-edit.sh BLOCK "$ag1_p: Edit of the configuration ($ag1_had)" "$(ag1_edit Edit "$ag1_d/.claude/agent-guards.json")"
  REPO_ROOT="$ag1_d" feed "$PATH" append-only-docs-edit.sh BLOCK "$ag1_p: Write of it" "$(ag1_edit Write "$ag1_d/.claude/agent-guards.json")"
  REPO_ROOT="$ag1_d" feed "$PATH" append-only-docs-edit.sh BLOCK "$ag1_p: Write of a linked worktree's copy" "$(ag1_edit Write "$ag1_d/.claude/worktrees/w/.claude/agent-guards.json")"
  REPO_ROOT="$ag1_d" feed "$PATH" append-only-docs-edit.sh ALLOW "$ag1_p: Write of a file whose name only begins with it" "$(ag1_edit Write "$ag1_d/.claude/agent-guards.json.bak")"
  for ag1_c in 'rm .claude/agent-guards.json' 'mv .claude/agent-guards.json /tmp/x' 'cp /tmp/x .claude/agent-guards.json' \
               'sed -i s/a/b/ .claude/agent-guards.json' 'echo {} > ./.claude/agent-guards.json' 'truncate -s 0 .claude//agent-guards.json'; do
    REPO_ROOT="$ag1_d" feed "$PATH" append-only-docs.sh BLOCK "$ag1_p: $ag1_c" "$(ag1_bash "$ag1_c")"
  done
  for ag1_c in 'cat .claude/agent-guards.json' 'rm .claude/agent-guards.json.bak'; do
    REPO_ROOT="$ag1_d" feed "$PATH" append-only-docs.sh ALLOW "$ag1_p: $ag1_c" "$(ag1_bash "$ag1_c")"
  done
done

# AG-1.4: the hooks that read the configuration, derived off hooks.json and
# their own text, and a table per hook, one row a line, its fields separated by
# tabs: <tool> <verdict> <argument> <what>. The argument is a whole command for
# Bash, and a file relative to the project for Edit and Write. The paths and the
# group are the custom configuration's, so each row turns on the configuration
# that checkout holds and on no default.
req AG-1.4
ag1_readers() {  # ag1_readers <hooks.json> <hooks dir> -- registered hooks that call cs_config, sorted
  local h
  jq -r '.hooks[][] | .hooks[] | .command? // empty' "$1" \
    | sed -n 's|.*/hooks/\([^/" ]*\.sh\).*|\1|p' | LC_ALL=C sort -u \
    | while IFS= read -r h; do
        grep -v '^[[:space:]]*#' "$2/$h" 2>/dev/null | grep -q 'cs_config' && printf '%s\n' "$h"
      done
}
ag1_cases() {  # ag1_cases <hook>
  case "$1" in
    append-only-docs.sh) printf '%s\t%s\t%s\t%s\n' \
      Bash BLOCK 'rm notes/history.d/e.md' "rm of a declared folder's entry" \
      Bash ALLOW 'rm docs/dev-log/e.md' 'rm of a folder this configuration does not declare' ;;
    append-only-docs-edit.sh) printf '%s\t%s\t%s\t%s\n' \
      Edit BLOCK notes/history.d/e.md "an Edit of a declared folder's entry" \
      Edit ALLOW docs/dev-log/e.md 'an Edit in a folder this configuration does not declare' ;;
    pytest-via-uv-group.sh) printf '%s\t%s\t%s\t%s\n' \
      Bash ALLOW 'uv run --group check.suite pytest' 'pytest through the declared test group' \
      Bash BLOCK 'uv run --group test pytest' 'pytest through a group this configuration does not declare' ;;
    alembic-via-uv-group.sh) printf '%s\t%s\t%s\t%s\n' \
      Bash ALLOW 'alembic upgrade head' 'bare alembic, where no migrations group is declared' ;;
  esac
}
AG1_READERS=$(ag1_readers "$SETTINGS" "$HOOKS")
tok 'the hooks that read the configuration are derived, and are the two append-only hooks and the two group hooks' \
  "$(printf '%s\n' alembic-via-uv-group.sh append-only-docs-edit.sh append-only-docs.sh pytest-via-uv-group.sh)" "$AG1_READERS"
tok 'and each has a table of cases' '' "$(for h in $AG1_READERS; do [ -n "$(ag1_cases "$h")" ] || printf '%s\n' "$h"; done)"
AG1_MAIN="$AG1/checkouts/main"
AG1_WT="$AG1_MAIN/.claude/worktrees/ag1"
mkdir -p "$AG1_MAIN/.claude" && printf '%s' "$AG1_CUSTOM_CONFIG" > "$AG1_MAIN/.claude/agent-guards.json"
git init -q -b feature-ag1 "$AG1_MAIN" \
  && git -C "$AG1_MAIN" add .claude/agent-guards.json \
  && git -C "$AG1_MAIN" -c user.email=checks@example.invalid -c user.name=checks commit -q -m config \
  && git -C "$AG1_MAIN" worktree add -q -b ag1 "$AG1_WT" || {
  echo "the AG-1 checkouts were not created; the checks against them would prove nothing" >&2
  exit 1
}
need_worktree "$AG1_WT" ag1-linked
ag1_custom_tree "$AG1_MAIN"; ag1_custom_tree "$AG1_WT"
for ag1_h in $AG1_READERS; do
  while IFS=$'\t' read -r ag1_tool ag1_want ag1_arg ag1_what; do
    for ag1_proj in "$AG1_MAIN" "$AG1_WT"; do
      [ "$ag1_proj" = "$AG1_MAIN" ] && ag1_which='the main checkout' || ag1_which='a linked worktree'
      if [ "$ag1_tool" = Bash ]; then ag1_call=$(ag1_bash "$ag1_arg"); else ag1_call=$(ag1_edit "$ag1_tool" "$ag1_proj/$ag1_arg"); fi
      REPO_ROOT="$ag1_proj" feed "$PATH" "$ag1_h" "$ag1_want" "$ag1_h: $ag1_what, the project directory $ag1_which" "$ag1_call"
    done
  done < <(ag1_cases "$ag1_h")
done

# STEP 3d: THE TWO GROUP HOOKS READ THEIR GROUP.
req AG-1.5
for ag1_c in 'uv run --group check.suite pytest tests/' 'uv run --group check.suite python -m pytest'; do
  REPO_ROOT="$AG1C" feed "$PATH" pytest-via-uv-group.sh ALLOW "the declared test group, check.suite: $ag1_c" "$(ag1_bash "$ag1_c")"
done
for ag1_c in 'uv run --group test pytest tests/' 'uv run --group checkXsuite pytest' 'pytest tests/' 'uvx pytest' 'uv run pytest --group check.suite'; do
  REPO_ROOT="$AG1C" feed "$PATH" pytest-via-uv-group.sh BLOCK "with check.suite declared: $ag1_c" "$(ag1_bash "$ag1_c")"
done
REPO_ROOT="$AG1C" feed_says "$PATH" pytest-via-uv-group.sh "uv run --group check.suite pytest <args>" \
  'the refusal names the declared group' "$(ag1_bash 'uv run --group test pytest')"
for ag1_c in 'alembic upgrade head' 'uvx alembic upgrade head' 'uv run alembic upgrade head'; do
  REPO_ROOT="$AG1C" feed "$PATH" alembic-via-uv-group.sh ALLOW "no migrations group declared, the guard is off: $ag1_c" "$(ag1_bash "$ag1_c")"
done
for ag1_c in 'pytest tests/' 'uvx pytest'; do
  REPO_ROOT="$AG1/none" feed "$PATH" pytest-via-uv-group.sh ALLOW "a project with no file: $ag1_c" "$(ag1_bash "$ag1_c")"
done
REPO_ROOT="$AG1/none" feed "$PATH" alembic-via-uv-group.sh ALLOW 'a project with no file: alembic upgrade head' "$(ag1_bash 'alembic upgrade head')"
for ag1_h in pytest-via-uv-group.sh alembic-via-uv-group.sh; do
  REPO_ROOT="$AG1/broken" feed "$PATH" "$ag1_h" BLOCK "$ag1_h: a configuration that cannot be read refuses ls" "$(ag1_bash 'ls')"
  REPO_ROOT="$AG1/broken" feed_says "$PATH" "$ag1_h" 'the unknown key protected_folder' "$ag1_h: and names what is wrong" "$(ag1_bash 'ls')"
done

# STEP 3e: THE REPORT READS THE PROJECT IT IS HANDED.
req AG-1.6
AG1_PROJ="$AG1/report-project"
AG1_PLUGIN="$AG1/plugin/hooks"
mkdir -p "$AG1_PLUGIN" \
  && git init -q -b dev-01 "$AG1_PROJ" \
  && git -C "$AG1_PROJ" -c user.email=checks@example.invalid -c user.name=checks commit -q --allow-empty -m start \
  && cp -- "$HOOKS/report-stale-branches.sh" "$AG1_PLUGIN/" \
  && cp -- "$HOOKS/report-stale-branches.sh" "$AG1_PROJ/" || {
  echo "the AG-1.6 project and report copies were not made; the checks against them would prove nothing" >&2
  exit 1
}
AG1_SKIPPED='fetch: SKIPPED -- this repository has no remote named origin'
REPORT_PROJECT="$AG1_PROJ" report_says "$PATH" "$AG1_PLUGIN/report-stale-branches.sh" "$AG1_SKIPPED" \
  'a copy standing outside any repository reports on the repository it is handed'
REPORT_PROJECT='' report_says "$PATH" "$AG1_PROJ/report-stale-branches.sh" "$AG1_SKIPPED" \
  'a copy handed no project reports on its working directory, a repository, and not on its grandparent, which is none'
REPORT_PROJECT="$AG1/absent" report_says "$PATH" "$AG1_PLUGIN/report-stale-branches.sh" \
  'branches: NOT READ -- this file could not enter the project directory' \
  'a project directory that is not there: the branches were not read, and it exits 0'
REPORT_PROJECT="$AG1/absent" report_says "$PATH" "$AG1_PLUGIN/report-stale-branches.sh" "$AG1/absent, so neither" \
  'and the report names the directory'

# STEP 3e′: THE HOUSEKEEPING SKILL PLANS FOR THE PROJECT IT IS HANDED.
req AG-1.7
AG1_HK="$AG1/hk-project"
AG1_HKG="git -C $AG1_HK -c user.email=checks@example.invalid -c user.name=checks"
git init -q -b main "$AG1_HK" \
  && $AG1_HKG commit -q --allow-empty -m base \
  && git clone -q --bare "$AG1_HK" "$AG1/hk-origin.git" \
  && $AG1_HKG remote add origin "$AG1/hk-origin.git" \
  && $AG1_HKG fetch -q origin \
  && $AG1_HKG worktree add -q -b ag1-wt "$AG1/hk-worktree" \
  && [ -x "$HK_BIN/gh" ] && [ -f "$HK_PLUGIN/skills/housekeeping/housekeeping-commands.sh" ] || {
  echo "the AG-1.7 repository, worktree and plugin layout were not made; the checks against them would prove nothing" >&2
  exit 1
}
ag1_hk() {  # ag1_hk <cwd> <project, empty for none> -- the generator's output, then its exit status
  ( cd -- "$1" || exit
    if [ -n "$2" ]; then export CLAUDE_PROJECT_DIR="$2"; else unset CLAUDE_PROJECT_DIR; fi
    PATH="$HK_BIN:$PATH" HK_PRS_REPORT="$HK_PRS_R" HK_PRS_GEN="$HK_PRS_BASE" \
      bash "$HK_PLUGIN/skills/housekeeping/housekeeping-commands.sh" 2>/dev/null
    echo "exit=$?" )
}
AG1_HK_HANDED=$(ag1_hk / "$AG1_HK")
AG1_HK_CWD=$(ag1_hk "$AG1/hk-worktree" '')
AG1_HK_ABSENT=$(ag1_hk / "$AG1/absent")
holds 'a copy in a plugin layout outside every repository plans for the repository it is handed' \
  "$AG1_HK_HANDED" '# Housekeeping for hk-project, from a report run just now.'
holds 'and that plan is a plan: exit 0' "$AG1_HK_HANDED" 'exit=0'
holds 'one handed no project, run from a linked worktree, plans for its repository and names the main checkout' \
  "$AG1_HK_CWD" '# Housekeeping for hk-project, from a report run just now.'
holds 'and exits 0' "$AG1_HK_CWD" 'exit=0'
holds 'a project directory that is not there: no plan, and the reason' "$AG1_HK_ABSENT" \
  '# No commands: this file could not enter the project directory'
holds 'naming the directory' "$AG1_HK_ABSENT" "# $AG1/absent, so it has no repository to read."
holds 'and it exits 1' "$AG1_HK_ABSENT" 'exit=1'
tok 'and prints no command' '0' "$(printf '%s\n' "$AG1_HK_ABSENT" | grep -c '^git ')"

# STEP 3f: NO MESSAGE CITES CLAUSE-AND-EFFECT'S CLAUDE.md, ITS make test, OR BERTAN.
req AG-1.8
ag1_cited() {  # ag1_cited <hooks.json> <hooks dir> -- <file>: <line> for each name in code, or <file>: unread
  local f
  { jq -r '.hooks[][] | .hooks[] | .command? // empty' "$1" \
      | sed -n 's|.*/hooks/\([^/" ]*\.sh\).*|\1|p'
    ( cd -- "$2" && for f in lib/*.sh; do [ -e "$f" ] && printf '%s\n' "$f"; done )
  } | LC_ALL=C sort -u | while IFS= read -r f; do
    if [ ! -r "$2/$f" ]; then printf '%s: unread\n' "$f"; continue; fi
    grep -v '^[[:space:]]*#' "$2/$f" | grep -oE 'CLAUDE\.md|make test|Bertan' | sed "s|^|$f: |"
  done
}
AG1_CITED_N=$( { jq -r '.hooks[][] | .hooks[] | .command? // empty' "$SETTINGS" \
  | sed -n 's|.*/hooks/\([^/" ]*\.sh\).*|\1|p'; ls "$HOOKS"/lib/*.sh; } | sort -u | grep -c .)
tok 'the files read are derived, and are more than a handful' 'yes' "$([ "$AG1_CITED_N" -ge 5 ] && echo yes || echo "no: $AG1_CITED_N")"
tok 'no registered hook, and nothing under lib/, names CLAUDE.md, make test or Bertan in its code' '' "$(ag1_cited "$SETTINGS" "$HOOKS")"
AG1_CITE="$AG1/cited"
mkdir -p "$AG1_CITE/lib"
printf '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"bash ${CLAUDE_PLUGIN_ROOT}/hooks/a.sh"},{"type":"command","command":"bash ${CLAUDE_PLUGIN_ROOT}/hooks/gone.sh"}]}]}}' > "$AG1_CITE/hooks.json"
printf '#!/bin/bash\n# CLAUDE.md and Bertan in a comment are history\necho "Blocked: CLAUDE.md says so. Use: make test"\n  # make test, indented\n' > "$AG1_CITE/a.sh"
printf 'X="it is Bertan'"'"'s"\n' > "$AG1_CITE/lib/l.sh"
printf 'echo "CLAUDE.md, but not registered"\n' > "$AG1_CITE/unregistered.sh"
tok 'the reader names each name in code, a registered hook that cannot be read, and the library; comments and unregistered files are not read' \
'a.sh: CLAUDE.md
a.sh: make test
gone.sh: unread
lib/l.sh: Bertan' "$(ag1_cited "$AG1_CITE/hooks.json" "$AG1_CITE")"

# STEP 3f′: NOR DOES A SKILL.
req AG-1.9
ag1_skill_cited() {  # ag1_skill_cited <skills dir> -- <file>: <name> for each, or no skills
  local f n=0
  for f in "$1"/*/SKILL.md "$1"/*/*.sh; do
    [ -e "$f" ] || continue
    n=$((n + 1))
    case "$f" in
      *.md) grep -oE 'CLAUDE\.md|make test|Bertan' "$f" ;;
      *) grep -v '^[[:space:]]*#' "$f" | grep -oE 'CLAUDE\.md|make test|Bertan' ;;
    esac | sed "s|^|${f#"$1"/}: |"
  done
  [ "$n" -gt 0 ] || echo 'no skills'
}
tok 'no skill names CLAUDE.md, make test or Bertan' '' "$(ag1_skill_cited "$SUITE_DIR/../skills")"
AG1_SKILLS="$AG1/skills"
mkdir -p "$AG1_SKILLS/s" "$AG1_SKILLS/empty"
printf -- '---\ndescription: for Bertan to run\n---\nSee CLAUDE.md.\n' > "$AG1_SKILLS/s/SKILL.md"
printf '#!/bin/bash\n# Bertan, in a comment\necho "make test"\n' > "$AG1_SKILLS/s/run.sh"
tok 'the reader names each, in front matter and prose, and in a script outside its comments' \
's/SKILL.md: Bertan
s/SKILL.md: CLAUDE.md
s/run.sh: make test' "$(ag1_skill_cited "$AG1_SKILLS")"
tok 'and a directory with no skills is named, not passed' 'no skills' "$(ag1_skill_cited "$AG1_SKILLS/empty")"

sourced_to_end
