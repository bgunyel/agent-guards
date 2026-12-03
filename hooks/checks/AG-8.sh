#!/bin/bash
# THE ISSUE FILE OF AG-8: the config check, check-config.sh, which answers
# whether agent-guards protects a given repository under that repository's own
# files.
#
# Why: this suite tests the hooks against its own fixtures, never against a
# user repository's configuration, so a repository with a wrong one could pass
# every check here and still be unprotected. The config check runs in the
# repository's CI, through the reusable workflow, and reads its real
# .claude/settings.json and .claude/agent-guards.json. What it requires, and
# why, is its own header.
#
# WHAT IS DRIVEN is check-config.sh, against fixture repositories, each a copy
# of one good repository with one thing wrong, and against fixture plugins
# whose hooks are stubs that permit everything or refuse everything, so that
# each row the check prints about a hook is shown to follow the hook's
# verdict, and not to be printed whatever the hook says.

section "=== issue AG-8: the config check reads a repository's own files and runs the hooks against them ==="

requirement AG-8.1 <<'REQ'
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
REQ
requirement AG-8.2 <<'REQ'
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
REQ
requirement AG-8.3 <<'REQ'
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
REQ
shape_pin 'AG-8.1:static AG-8.2:static AG-8.3:static'

AG8="$FIXTURES/ag8"
mkdir -p "$AG8"
# The good repository: every row ok, and every kind of row present.
ag8_good() {  # ag8_good <dir>
  mkdir -p "$1/.claude" "$1/docs/dev-log" "$1/docs/notes"
  cat > "$1/.claude/settings.json" <<'EOF'
{
  "extraKnownMarketplaces": {
    "agent-guards": {"source": {"source": "github", "repo": "bgunyel/agent-guards"}}
  },
  "enabledPlugins": {"agent-guards@agent-guards": true},
  "worktree": {"baseRef": "fresh"}
}
EOF
  cat > "$1/.claude/agent-guards.json" <<'EOF'
{
  "protected_folders": [
    {"path": "docs/dev-log", "kind": "dev-log"},
    {"path": "docs/notes",   "kind": "append-only"}
  ],
  "uv_groups": {"test": "tests", "migrations": "db"}
}
EOF
  printf '[project]\nname = "fixture"\n\n[dependency-groups]\ntests = ["pytest"]\ndb = ["alembic"]\n' > "$1/pyproject.toml"
  printf '# Dev log 2026-01-01, session one\n\nAn entry.\n' > "$1/docs/dev-log/devlog_2026-01-01_session-one.md"
  printf '# The folder\n' > "$1/docs/dev-log/README.md"
  printf 'a note\n' > "$1/docs/notes/a.md"
}
# A variant: the good repository, then the command given run inside it.
ag8_variant() {  # ag8_variant <name> <shell command run in it>
  ag8_good "$AG8/$1" && ( cd "$AG8/$1" && eval "$2" )
}
# What the check printed, with the fixture's path taken out, and its status.
ag8_run() {  # ag8_run <hooks dir> <repository>
  local out st
  out=$(bash "$1/tools/check-config.sh" "$2" 2>&1); st=$?
  printf '%s\nexit %s' "${out//"$2"/<repo>}" "$st"
}
# The FAIL rows alone, each cut at its reason, and the status.
ag8_fails() {  # ag8_fails <hooks dir> <repository>
  ag8_run "$1" "$2" | sed -n -e 's/^FAIL  //p' -e '/^exit /p' | sed 's/: wanted .*$//' | paste -sd '|' -
}
# A plugin tree whose hooks all answer the one status given.
ag8_stub_plugin() {  # ag8_stub_plugin <dir> <status>
  local h
  mkdir -p "$1/lib" "$1/tools"
  cp -- "$HOOKS/tools/check-config.sh" "$1/tools/"
  cp -- "$HOOKS/lib/command-scan.sh" "$1/lib/"
  for h in no-commit-to-main.sh append-only-docs.sh append-only-docs-edit.sh \
           pytest-via-uv-group.sh alembic-via-uv-group.sh; do
    printf '#!/bin/bash\ncat >/dev/null\nexit %s\n' "$2" > "$1/$h"
    chmod +x "$1/$h"
  done
}

req AG-8.1
ag8_good "$AG8/good"
tok 'the good repository: every row ok, exit 0' \
'ok    settings.json declares the marketplace agent-guards, from GitHub, bgunyel/agent-guards
ok    settings.json enables agent-guards@agent-guards
ok    settings.json sets worktree.baseRef to "fresh"
ok    .claude/agent-guards.json reads cleanly
ok    the protected folder docs/dev-log (dev-log) is there
ok    the protected folder docs/notes (append-only) is there
ok    the test group tests is in pyproject.toml'"'"'s [dependency-groups]
ok    the migrations group db is in pyproject.toml'"'"'s [dependency-groups]
ok    a commit on main is refused
ok    a Write of .claude/agent-guards.json is refused
ok    an Edit of docs/dev-log/devlog_2026-01-01_session-one.md is refused
ok    rm of docs/dev-log/devlog_2026-01-01_session-one.md is refused
ok    a Write of a new entry, docs/dev-log/devlog_2000-01-01_config-check.md, is permitted
ok    an Edit of docs/notes/a.md is refused
ok    rm of docs/notes/a.md is refused
ok    a Write of a new entry, docs/notes/config-check-probe.md, is permitted
ok    pytest run bare is refused
ok    pytest through the group tests is permitted
ok    alembic run bare is refused
ok    alembic through the group db is permitted
config check of <repo>: 20 ok, 0 FAIL
exit 0' "$(ag8_run "$HOOKS" "$AG8/good")"
tok 'the check read the repository and wrote nothing into it' '' \
  "$(cd "$AG8/good" && find . -name '*config-check*' -print)"
ag8_variant no-settings 'rm .claude/settings.json'
tok 'no settings.json is one FAIL' \
  '.claude/settings.json is not there, so nothing enables the plugin|exit 1' "$(ag8_fails "$HOOKS" "$AG8/no-settings")"
ag8_variant two-values 'printf "{}\n{}\n" > .claude/settings.json'
tok 'a settings.json of two JSON values is one FAIL' \
  '.claude/settings.json is not one JSON object|exit 1' "$(ag8_fails "$HOOKS" "$AG8/two-values")"
ag8_variant array 'printf "[]\n" > .claude/settings.json'
tok 'a settings.json that is no object is one FAIL' \
  '.claude/settings.json is not one JSON object|exit 1' "$(ag8_fails "$HOOKS" "$AG8/array")"
ag8_variant other-repo 'sed -i "s|bgunyel/agent-guards|someone/agent-guards|" .claude/settings.json'
tok 'the marketplace from another repository FAILs that row alone' \
  'settings.json does not declare extraKnownMarketplaces["agent-guards"] with source {"source": "github", "repo": "bgunyel/agent-guards"}|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/other-repo")"
ag8_variant other-source 'sed -i "s|\"source\": \"github\"|\"source\": \"git\"|" .claude/settings.json'
tok 'a marketplace that is not GitHub FAILs that row alone' \
  'settings.json does not declare extraKnownMarketplaces["agent-guards"] with source {"source": "github", "repo": "bgunyel/agent-guards"}|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/other-source")"
ag8_variant disabled 'sed -i "s|\"agent-guards@agent-guards\": true|\"agent-guards@agent-guards\": false|" .claude/settings.json'
tok 'the plugin set to false FAILs that row alone' \
  'settings.json does not set enabledPlugins["agent-guards@agent-guards"] to true|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/disabled")"
ag8_variant string-true 'sed -i "s|\"agent-guards@agent-guards\": true|\"agent-guards@agent-guards\": \"true\"|" .claude/settings.json'
tok 'the plugin set to the string "true" FAILs that row alone' \
  'settings.json does not set enabledPlugins["agent-guards@agent-guards"] to true|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/string-true")"
ag8_variant base-head 'sed -i "s|\"baseRef\": \"fresh\"|\"baseRef\": \"head\"|" .claude/settings.json'
tok 'a baseRef other than fresh FAILs that row alone' \
  'settings.json does not set worktree.baseRef to "fresh"|exit 1' "$(ag8_fails "$HOOKS" "$AG8/base-head")"
tok 'no argument, two, or a path that is no directory: a usage line and exit 2' \
  'exit 2|exit 2|exit 2' \
  "$(for a in '' "$AG8/good $AG8/good" "$AG8/good/pyproject.toml"; do
       bash "$HOOKS/tools/check-config.sh" $a >/dev/null 2>"$AG8/.usage"; st=$?
       grep -q '^usage: ' "$AG8/.usage" && printf 'exit %s|' "$st"
     done | sed 's/|$//')"

req AG-8.2
ag8_variant no-config 'rm .claude/agent-guards.json'
holds 'no agent-guards.json is a note' "$(ag8_run "$HOOKS" "$AG8/no-config")" \
  'note  .claude/agent-guards.json is not there: no folder is protected and no uv group is pinned'
tok 'and no FAIL' 'exit 0' "$(ag8_fails "$HOOKS" "$AG8/no-config")"
ag8_variant typo-key 'printf "{\"protected_folder\": []}\n" > .claude/agent-guards.json'
holds 'a file the reader refuses is a FAIL carrying the reader'"'"'s message' \
  "$(ag8_run "$HOOKS" "$AG8/typo-key")" 'FAIL  .claude/agent-guards.json is refused by the hooks: Blocked: check-config.sh refuses <repo>/.claude/agent-guards.json as it stands'
holds 'naming what is wrong' "$(ag8_run "$HOOKS" "$AG8/typo-key")" 'the unknown key protected_folder'
tok 'and it is the one FAIL' \
  '.claude/agent-guards.json is refused by the hooks|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/typo-key" | sed 's/: Blocked: [^|]*//')"
ag8_variant absent-folder 'rm -r docs/notes'
tok 'a declared folder that is not there is one FAIL' \
  'the protected folder docs/notes (append-only) is declared and is not a directory in the repository, so it protects nothing|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/absent-folder")"
ag8_variant folder-is-file 'rm -r docs/notes && : > docs/notes'
tok 'a declared folder that is a file is the same FAIL' \
  'the protected folder docs/notes (append-only) is declared and is not a directory in the repository, so it protects nothing|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/folder-is-file")"
ag8_variant group-missing 'sed -i "s|^db = |database = |" pyproject.toml'
tok 'a declared group pyproject.toml lacks is one FAIL' \
  'the migrations group db is declared, and pyproject.toml'"'"'s [dependency-groups] has no group of that name|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/group-missing")"
ag8_variant group-as-dependency 'printf "[project]\nname = \"fixture\"\ndependencies = [\"tests\", \"db\"]\n" > pyproject.toml'
tok 'a group named only among the dependencies is no group: two FAILs' \
  'the test group tests is declared, and pyproject.toml'"'"'s [dependency-groups] has no group of that name|the migrations group db is declared, and pyproject.toml'"'"'s [dependency-groups] has no group of that name|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/group-as-dependency")"
ag8_variant no-pyproject 'rm pyproject.toml'
tok 'groups declared with no pyproject.toml: a FAIL each' \
  'the test group tests is declared, and the repository has no pyproject.toml|the migrations group db is declared, and the repository has no pyproject.toml|exit 1' \
  "$(ag8_fails "$HOOKS" "$AG8/no-pyproject")"
ag8_variant bad-toml 'printf "[dependency-groups\n" > pyproject.toml'
holds 'a pyproject.toml that does not parse is named as unreadable' "$(ag8_run "$HOOKS" "$AG8/bad-toml")" \
  'FAIL  the test group tests is declared, and pyproject.toml could not be read: '

req AG-8.3
ag8_stub_plugin "$AG8/allow-all" 0
tok 'hooks that permit everything: every refusal row FAILs, and only those' \
  'a commit on main is refused|a Write of .claude/agent-guards.json is refused|an Edit of docs/dev-log/devlog_2026-01-01_session-one.md is refused|rm of docs/dev-log/devlog_2026-01-01_session-one.md is refused|an Edit of docs/notes/a.md is refused|rm of docs/notes/a.md is refused|pytest run bare is refused|alembic run bare is refused|exit 1' \
  "$(ag8_fails "$AG8/allow-all" "$AG8/good")"
ag8_stub_plugin "$AG8/block-all" 2
tok 'hooks that refuse everything: every permission row FAILs, and only those' \
  'a Write of a new entry, docs/dev-log/devlog_2000-01-01_config-check.md, is permitted|a Write of a new entry, docs/notes/config-check-probe.md, is permitted|pytest through the group tests is permitted|alembic through the group db is permitted|exit 1' \
  "$(ag8_fails "$AG8/block-all" "$AG8/good")"
ag8_stub_plugin "$AG8/crash-all" 1
tok 'hooks that exit 1: every hook row FAILs, whichever verdict it wanted' 12 \
  "$(ag8_run "$AG8/crash-all" "$AG8/good" | grep -c '^FAIL  .*: wanted [A-Z]*, got exit 1 from ')"
ag8_variant entry-order 'printf "b\n" > docs/notes/b.md && printf "dot\n" > docs/notes/.keep && rm docs/notes/a.md && printf "first\n" > docs/notes/0.md'
holds 'the first entry by name is the one tried, dot files left out' "$(ag8_run "$HOOKS" "$AG8/entry-order")" \
  'ok    an Edit of docs/notes/0.md is refused'
ag8_variant readme-only 'rm docs/dev-log/devlog_2026-01-01_session-one.md'
holds 'a folder holding only its README is a note' "$(ag8_run "$HOOKS" "$AG8/readme-only")" \
  'note  docs/dev-log holds no entry yet, so there is no refusal to try there'
tok 'and no FAIL' 'exit 0' "$(ag8_fails "$HOOKS" "$AG8/readme-only")"
ag8_variant no-groups 'printf "{\"protected_folders\": []}\n" > .claude/agent-guards.json'
lacks 'no group declared: no pytest or alembic row' "$(ag8_run "$HOOKS" "$AG8/no-groups")" 'pytest'
sourced_to_end
