#!/usr/bin/env bash
# The config check (AG-8): does agent-guards protect THIS repository? Not a
# hook: hooks.json does not register it. A repository's CI runs it through the
# reusable workflow, .github/workflows/config-check.yml, and a person can run
# it by hand:
#
#   bash <agent-guards>/hooks/tools/check-config.sh <repository>
#
# WHY IT EXISTS. The plugin's suite tests the hooks against its own fixtures,
# never against a user repository's configuration, so a repository with a
# wrong configuration could pass every plugin test and still be unprotected:
# the plugin not enabled, a folder declared under a misspelt path, a uv group
# its pyproject.toml does not have. This reads the repository's own files and
# runs the hooks beside it, the ones in the same tree as this script, against
# them.
#
# WHAT IT REQUIRES, each a row of its own:
#   - .claude/settings.json is one JSON object, declares the marketplace
#     `agent-guards` from GitHub, bgunyel/agent-guards, enables
#     `agent-guards@agent-guards`, and sets `worktree.baseRef` to "fresh".
#     agent-guards itself included: its sessions run the working tree with
#     `claude --plugin-dir .`, which replaces the installed release.
#   - .claude/agent-guards.json, when there, is read by `cs_config`, the
#     hooks' own reader, so this check and the hooks cannot disagree about it.
#     No file is allowed, and says that nothing is protected.
#   - every declared folder is a directory in the repository: a misspelt path
#     protects nothing, and nothing else would say so;
#   - every declared uv group is in pyproject.toml's [dependency-groups];
#   - the guards fire under this configuration: a commit on `main` is refused;
#     a Write of .claude/agent-guards.json is refused; for each protected
#     folder, an Edit and an `rm` of its first entry are refused and a Write
#     of a new entry is permitted; for each declared group, its tool run bare
#     is refused and run through the group is permitted. A folder holding no
#     entry yet has nothing to refuse, and says so.
#
# THE HOOKS ONLY JUDGE. Each is fed a tool call on stdin, as Claude Code feeds
# it, and nothing it judges is run, so the repository is read and never
# written. The one repository this writes is the scratch one the commit is
# judged in, made under a temporary directory and removed at exit.
#
# Output: one line per row, `ok`, `FAIL` or `note`, and a count. Exit 0 with no
# FAIL, 1 with one, 2 when it was not asked properly.
#
# IT IS TOOLING, NOT A HOOK, which is why it sits in hooks/tools/ and not beside
# the hooks: the suite's audits of the files beside the hooks hold every one
# that loads the library to a hook's load contract. It loads the library only
# to ask cs_config, and fails closed when that cannot be asked: a library that
# did not load leaves cs_config undefined, and the row reads as refused.

set -u
HOOKS=$(cd "$(dirname "$0")/.." && pwd) || exit 2
if [ "$#" -ne 1 ] || [ ! -d "$1" ]; then
  echo "usage: bash ${0##*/} <repository directory>" >&2
  exit 2
fi
REPO=$(cd "$1" && pwd) || exit 2

OKS=0 FAILS=0
ok()   { printf 'ok    %s\n' "$*"; OKS=$((OKS + 1)); }
bad()  { printf 'FAIL  %s\n' "$*"; FAILS=$((FAILS + 1)); }
note() { printf 'note  %s\n' "$*"; }
finish() {
  printf 'config check of %s: %d ok, %d FAIL\n' "$REPO" "$OKS" "$FAILS"
  [ "$FAILS" -eq 0 ]
  exit $?
}

T=$(mktemp -d) || { bad 'a temporary directory could not be made'; finish; }
trap 'rm -rf -- "$T"' EXIT

for tool in jq git python3; do
  command -v "$tool" >/dev/null 2>&1 || bad "$tool is not on PATH, and the check needs it"
done
[ "$FAILS" -eq 0 ] || finish

# judge <dir> <hook> <ALLOW|BLOCK> <label> <tool call JSON> -- one row
judge() {
  local dir="$1" hook="$2" want="$3" label="$4" call="$5" rc got
  printf '%s' "$call" | ( cd "$dir" && CLAUDE_PROJECT_DIR="$REPO" "$HOOKS/$hook" ) >/dev/null 2>"$T/err"
  rc=$?
  case "$rc" in 0) got=ALLOW ;; 2) got=BLOCK ;; *) got="exit $rc" ;; esac
  if [ "$got" = "$want" ]; then
    ok "$label"
  else
    bad "$label: wanted $want, got $got from $hook: $(head -c 400 "$T/err" | tr '\n' ' ')"
  fi
}
bash_call()  { jq -cn --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}'; }
edit_call()  { jq -cn --arg f "$1" --arg o "$2" --arg n "$3" \
                 '{tool_name: "Edit", tool_input: {file_path: $f, old_string: $o, new_string: $n}}'; }
write_call() { jq -cn --arg f "$1" '{tool_name: "Write", tool_input: {file_path: $f, content: "config check\n"}}'; }

# --- .claude/settings.json -----------------------------------------------------
S="$REPO/.claude/settings.json"
if [ ! -f "$S" ]; then
  bad ".claude/settings.json is not there, so nothing enables the plugin"
elif ! jq -se 'length == 1 and (.[0] | type == "object")' "$S" >/dev/null 2>&1; then
  bad ".claude/settings.json is not one JSON object"
else
  if jq -e '.extraKnownMarketplaces["agent-guards"].source
            | type == "object" and .source == "github" and .repo == "bgunyel/agent-guards"' "$S" >/dev/null; then
    ok 'settings.json declares the marketplace agent-guards, from GitHub, bgunyel/agent-guards'
  else
    bad 'settings.json does not declare extraKnownMarketplaces["agent-guards"] with source {"source": "github", "repo": "bgunyel/agent-guards"}'
  fi
  if jq -e '.enabledPlugins["agent-guards@agent-guards"] == true' "$S" >/dev/null; then
    ok 'settings.json enables agent-guards@agent-guards'
  else
    bad 'settings.json does not set enabledPlugins["agent-guards@agent-guards"] to true'
  fi
  if jq -e '.worktree.baseRef == "fresh"' "$S" >/dev/null; then
    ok 'settings.json sets worktree.baseRef to "fresh"'
  else
    bad 'settings.json does not set worktree.baseRef to "fresh"'
  fi
fi

# --- .claude/agent-guards.json, through the hooks' own reader -----------------
# cs_config names its caller by $0, which is this script.
ask() { ( . "$HOOKS/lib/command-scan.sh" >/dev/null 2>&1 && CLAUDE_PROJECT_DIR="$REPO" cs_config "$@" ) 2>"$T/err"; }
C="$REPO/.claude/agent-guards.json"
readable=1 folders='' test_group='' migrations_group=''
if folders=$(ask folders) && test_group=$(ask uv_group test) && migrations_group=$(ask uv_group migrations); then
  if [ -e "$C" ] || [ -L "$C" ]; then
    ok '.claude/agent-guards.json reads cleanly'
  else
    note '.claude/agent-guards.json is not there: no folder is protected and no uv group is pinned'
  fi
else
  readable=0
  bad ".claude/agent-guards.json is refused by the hooks: $(head -c 600 "$T/err" | tr '\n' ' ')"
fi

# --- the declared folders and groups are there ---------------------------------
if [ "$readable" = 1 ]; then
  while IFS=$'\t' read -r kind path; do
    [ -n "$path" ] || continue
    if [ -d "$REPO/$path" ]; then
      ok "the protected folder $path ($kind) is there"
    else
      bad "the protected folder $path ($kind) is declared and is not a directory in the repository, so it protects nothing"
    fi
  done <<< "$folders"
  for g in "test:$test_group" "migrations:$migrations_group"; do
    name=${g#*:} role=${g%%:*}
    [ -n "$name" ] || continue
    groups=$(python3 -I -c '
import sys, tomllib
with open(sys.argv[1], "rb") as f:
    print("\n".join(tomllib.load(f).get("dependency-groups", {})))' "$REPO/pyproject.toml" 2>"$T/err")
    if [ $? -ne 0 ]; then
      if [ -f "$REPO/pyproject.toml" ]; then
        bad "the $role group $name is declared, and pyproject.toml could not be read: $(tail -1 "$T/err")"
      else
        bad "the $role group $name is declared, and the repository has no pyproject.toml"
      fi
    elif printf '%s\n' "$groups" | grep -qxF -- "$name"; then
      ok "the $role group $name is in pyproject.toml's [dependency-groups]"
    else
      bad "the $role group $name is declared, and pyproject.toml's [dependency-groups] has no group of that name"
    fi
  done
fi

# --- the guards fire -------------------------------------------------------------
M="$T/on-main"
if git init -q -b main "$M" \
   && git -C "$M" -c user.name=check -c user.email=check@localhost commit -q --allow-empty -m probe; then
  judge "$M" no-commit-to-main.sh BLOCK 'a commit on main is refused' "$(bash_call 'git commit -m probe')"
else
  bad 'the scratch repository on main could not be made, so the commit guard was not tried'
fi
judge "$REPO" append-only-docs-edit.sh BLOCK 'a Write of .claude/agent-guards.json is refused' "$(write_call "$C")"

if [ "$readable" = 1 ]; then
  while IFS=$'\t' read -r kind path; do
    [ -n "$path" ] && [ -d "$REPO/$path" ] || continue
    entry=$(find "$REPO/$path" -type f ! -name README.md ! -name '.*' -print 2>/dev/null | LC_ALL=C sort | head -1)
    if [ -z "$entry" ]; then
      note "$path holds no entry yet, so there is no refusal to try there"
    else
      rel=${entry#"$REPO"/}
      first=$(head -1 -- "$entry")
      judge "$REPO" append-only-docs-edit.sh BLOCK "an Edit of $rel is refused" \
        "$(edit_call "$entry" "$first" "$first (changed)")"
      judge "$REPO" append-only-docs.sh BLOCK "rm of $rel is refused" "$(bash_call "rm -- $(printf '%q' "$rel")")"
    fi
    case "$kind" in
      dev-log) new="$REPO/$path/devlog_2000-01-01_config-check.md" ;;
      *) new="$REPO/$path/config-check-probe.md" ;;
    esac
    if [ -e "$new" ]; then
      note "${new#"$REPO"/} exists, so a new entry was not tried"
    else
      judge "$REPO" append-only-docs-edit.sh ALLOW "a Write of a new entry, ${new#"$REPO"/}, is permitted" "$(write_call "$new")"
    fi
  done <<< "$folders"
  if [ -n "$test_group" ]; then
    judge "$REPO" pytest-via-uv-group.sh BLOCK 'pytest run bare is refused' "$(bash_call 'pytest -q')"
    judge "$REPO" pytest-via-uv-group.sh ALLOW "pytest through the group $test_group is permitted" \
      "$(bash_call "uv run --group $test_group pytest -q")"
  fi
  if [ -n "$migrations_group" ]; then
    judge "$REPO" alembic-via-uv-group.sh BLOCK 'alembic run bare is refused' "$(bash_call 'alembic upgrade head')"
    judge "$REPO" alembic-via-uv-group.sh ALLOW "alembic through the group $migrations_group is permitted" \
      "$(bash_call "uv run --group $migrations_group alembic upgrade head")"
  fi
fi

finish
