#!/bin/bash
# No part of a value from an .env file leaves in the title or text a `gh` command
# sends (AG-284). The git hook of AG-282 checks what leaves through git, and text
# sent with gh never passes through git.
#
# JUDGED: every gh command that writes the title or text of a pull request, issue,
# comment, review or release -- closing comments and `gh api` writes included,
# and a project's draft issue. Reads are not compared. `gh secret set` exists to
# send such a value and is not judged. Text given in the command is compared, a
# quoted heredoc's among it, and so is the text of a file it names. A text this
# cannot read is refused, with the way to send it: in a file, written in a call
# of its own. --fill takes its text from commit messages, which the push check of
# AG-282 covers, and passes.
#
# THE WORK IS IN env-guard/ghtext.py, which reads the command and hands the text
# to env-guard/envcompare.py, the comparison of AG-282, the copy the plugin ships.
# The command is not read with cs_split: that finds command words, and this needs
# the value of each argument, quotes and here-documents applied. The words it
# strips from in front of a command are asked of the library, cs_words.
#
# A COMMAND INSIDE A SHELL WRAPPER is refused outright when it writes with gh, as
# the boundary hooks do. The question is the library's anchor, CS_WRAPPER_RE, on
# the raw line, with the here-documents that are only the message of a gh or git
# command taken out. The program also reads what a shell is handed.
#
# A COMPUTER WHERE THE ENV GUARD WAS NEVER SET UP has nothing to compare with,
# and this permits. Where its git hook is installed and its settings are missing,
# a gh write with text is refused.
#
# TIME. Claude Code kills a hook at the timeout hooks.json registers, 30 s, and
# then permits the command. ghtext.py stops itself at 20 s and refuses; the
# `timeout` below, at 25 s, is for a Python that cannot stop itself.
#
# NOTHING HERE PRINTS THE COMMAND, AND TRACING IS OFF, because a traced variable
# is a printed one. The command goes to the programs on standard input, never as
# an argument.
#
# WHAT IT DOES NOT COVER: text typed on github.com, `curl`, another tool that
# writes to GitHub, and an agent in a session without the plugin.
#
# This stops mistakes, not adversaries.
set +x

# Guarded under THE LOAD CONTRACT in lib/command-scan.sh.
LIB="$(dirname "$0")/lib/command-scan.sh"
[ -r "$LIB" ] && . "$LIB"
if ! command -v cs_tool_input >/dev/null 2>&1 \
   || ! command -v cs_within_cap >/dev/null 2>&1 \
   || ! command -v cs_words >/dev/null 2>&1; then
  echo "Blocked: no-env-value-in-gh.sh could not load lib/command-scan.sh, so it cannot read what this command sends. Refusing rather than permitting." >&2
  exit 2
fi

# A raw NUL would be dropped by the substitution and the rest parsed; see
# append-only-docs-edit.sh.
PAYLOAD=$(cat | tr '\000' '\001')
COMMAND=$(printf '%s' "$PAYLOAD" | cs_tool_input command) || exit 2
if ! printf '%s\n' "$COMMAND" | cs_within_cap; then
  echo "Blocked: no-env-value-in-gh.sh: $CS_LINE_CAP_REFUSAL" >&2
  exit 2
fi

unreadable() {
  echo "Blocked: no-env-value-in-gh.sh could not look at this command: $1. Refusing rather than permitting." >&2
  exit 2
}

# Does the command name gh at all? Quotes and backslashes are taken out first, so
# that "gh", 'gh' and \gh are gh.
BARE=$(printf '%s\n' "$COMMAND" | tr -d '\042\047\134') || unreadable "tr failed"
# Quotes are also taken for blanks, so that -S'gh ...' is seen; and a `gh` next
# to a backslash is one, since an escape in $'...' can stand for a new line.
SPACED=$(printf '%s\n' "$COMMAND" | tr '\042\047' '  ' | tr -d '\134') || unreadable "tr failed"
printf '%s\n' "$BARE" "$SPACED" | grep -qE '(^|[^-A-Za-z0-9_.])gh($|[^-A-Za-z0-9_])' \
  || printf '%s\n' "$COMMAND" | grep -qE '\\[A-Za-z0-9]*gh($|[^-A-Za-z0-9_])|(^|[^-A-Za-z0-9_.])gh\\'
case $? in
  0) ;;
  1) exit 0 ;;
  *) unreadable "grep failed" ;;
esac

WRAPPED=
printf '%s\n' "$COMMAND" | grep -qE "$CS_WRAPPER_RE"
case $? in
  0) printf '%s\n' "$BARE" | grep -qE 'gh[[:space:]]+([^;&|]*[[:space:]])?(api|close|comment|create|edit|item-create|item-edit|merge|new|reopen|revert|review|upload)($|[^-A-Za-z0-9_])'
     case $? in
       0) WRAPPED=--wrapped ;;
       1) ;;
       *) unreadable "grep failed" ;;
     esac ;;
  1) ;;
  *) unreadable "grep failed" ;;
esac

PROGRAM="$(dirname "$0")/env-guard/ghtext.py"
if ! command -v python3 >/dev/null 2>&1; then
  # With no Python the env guard cannot have been installed, unless it was taken
  # away since, and its folder says so.
  # -L too: a link that cannot be followed is not `-e`, and is not "never".
  [ -n "${HOME:-}" ] && [ ! -e "$HOME/.agent-guards" ] && [ ! -L "$HOME/.agent-guards" ] && exit 0
  unreadable "python3 is not on PATH"
fi
[ -r "$PROGRAM" ] || unreadable "env-guard/ghtext.py is missing from the plugin"

{ IFS= read -r CONTROL && IFS= read -r OPTIONS && IFS= read -r OPERANDS; } <<<"$(cs_words)" \
  || unreadable "the wrapper words could not be read"
# macOS ships no `timeout`; ghtext.py stops itself without it.
STOP=
command -v timeout >/dev/null 2>&1 && STOP='timeout -s KILL 25'
printf '%s' "$PAYLOAD" | $STOP python3 -I -B "$PROGRAM" check ${WRAPPED:+$WRAPPED --wrapper "$CS_WRAPPER_RE"} \
  --control "$CONTROL" --options "$OPTIONS" --operands "$OPERANDS"
STATUS=$?
case $STATUS in
  0) exit 0 ;;
  2) exit 2 ;;
  *) unreadable "the check failed or ran out of time (exit $STATUS)" ;;
esac
