#!/usr/bin/env bash
# The server check (AG-283): does a commit of this repository hold the name of a
# real database server? Not a hook: hooks.json does not register it. A
# repository's CI runs it through the reusable workflow,
# .github/workflows/server-check.yml, and a person can run it by hand:
#
#   bash <agent-guards>/hooks/tools/check-servers.sh <repository> [<commit>]
#
# <repository> is its top folder, and <commit> is HEAD when not named. Every
# file of that commit is read from git's objects, never from the work tree.
#
# WHAT IT FAILS ON, and what passes, is the README's "Check for server names",
# with the limits. The two rules and the provider list are servercheck.py's.
#
# THE EXCEPTIONS are `server_exceptions` in that commit's
# .claude/agent-guards.json, read by `cs_config`, the hooks' own reader, so
# this check and the hooks cannot disagree about whether the file is readable.
#
# Output: one line a finding, `found  <path>:<line>  <rule>`, and a count. It
# never shows a name. Exit 0 clean, 1 found, 2 when it could not check.
#
# NO TRACE OF THIS SHELL, however it is started: the reader below holds the
# excepted names in a variable, and a trace would print them.
{ set +xv; } 2>/dev/null

set -u
HOOKS=$(cd "$(dirname "$0")/.." && pwd) || exit 2
if [ "$#" -lt 1 ] || [ "$#" -gt 2 ] || [ ! -d "$1" ]; then
  echo "usage: bash ${0##*/} <repository directory> [<commit>]" >&2
  exit 2
fi
REPO=$(cd "$1" && pwd) || exit 2
REVISION=${2-HEAD}

cannot() { printf 'server check: cannot check: %s\n' "$*"; exit 2; }
T=$(mktemp -d) || cannot 'a temporary directory could not be made'
trap 'rm -rf -- "$T"' EXIT
for tool in git jq python3; do
  command -v "$tool" >/dev/null 2>&1 || cannot "$tool is not on PATH, and the check needs it"
done

program() { python3 -I -B -W ignore "$HOOKS/tools/servercheck.py" "$@"; }

# Both say why on stdout when they fail; a Python that did not start does not.
program config "$REPO" "$REVISION" "$T" || cannot 'the commit could not be read'
COMMIT=$(cat -- "$T/commit") || cannot 'the commit could not be read'

# cs_config names its caller by $0, which is this script, and the file by the
# path it read, a copy in the temporary directory, which is taken off.
if ! ( . "$HOOKS/lib/command-scan.sh" >/dev/null 2>&1 \
       && CLAUDE_PROJECT_DIR="$T/config" cs_config server_exceptions ) >"$T/exceptions" 2>"$T/refusal"; then
  refusal=$(cat -- "$T/refusal")
  cannot "the commit's configuration is refused: ${refusal//"$T/config/"/}"
fi

program scan "$REPO" "$COMMIT" "$T/exceptions"
case $? in
  0) exit 0 ;;
  10) exit 1 ;;
  2) exit 2 ;;
  *) cannot 'the program ended without a verdict' ;;
esac
