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

sourced_to_end
