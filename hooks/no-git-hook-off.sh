#!/bin/bash
# The git hook of AG-282, which keeps .env values out of commits and pushes, is
# not switched off or changed from an agent's session (AG-284). This reads Bash
# commands; no-git-hook-off-edit.sh reads Edit and Write.
#
# REFUSED:
#   - skipping it: --no-verify on git commit, merge, am and push, with the
#     abbreviations git takes, and -n on git commit and am, in a cluster too.
#     -n means something else on push, merge, rebase, cherry-pick and revert,
#     and is permitted there.
#   - changing core.hooksPath, whatever the case of its letters: git's -c and
#     --config-env; every `git config` that sets, adds, replaces or unsets it, or
#     removes or renames the core section, and `git config --edit`; and through
#     the environment, GIT_CONFIG_KEY_n and GIT_CONFIG_PARAMETERS, and HOME,
#     XDG_CONFIG_HOME or GIT_CONFIG_GLOBAL set for a git command that commits or
#     pushes. Reading it is permitted, and so is setting any other key.
#   - changing the settings folder, ~/.agent-guards, which holds the exceptions
#     and the installed hook, with the commands the append-only rule refuses on a
#     protected file, and running env-guard/install.py. Matched by the folder's
#     name, wherever it stands.
#
# It applies whether or not the env guard was ever installed here.
#
# THE WORK IS IN env-guard/hookoff.py. The command is not read with cs_split: a
# commit message that mentions --no-verify must pass, which takes the value of
# each argument, quotes and here-documents applied. The words it strips from in
# front of a command are asked of the library, cs_words.
#
# A COMMAND INSIDE A SHELL WRAPPER is refused outright when its line carries any
# of this, as the boundary hooks do -- reads among it, so a wrapped `git config
# --get core.hooksPath` is refused and the unwrapped read is not. The program
# also reads what the shell is handed, and refuses what the expressions miss; they
# stay as the backstop for what it does not know it has missed. A here-document
# that is only the message of a gh or git command is taken out of the line before
# the wrapper is looked for.
#
# Nothing here prints the command, and tracing is off: the command can hold an
# .env value.
#
# This stops mistakes, not adversaries.
set +x

# Guarded under THE LOAD CONTRACT in lib/command-scan.sh.
LIB="$(dirname "$0")/lib/command-scan.sh"
[ -r "$LIB" ] && . "$LIB"
if ! command -v cs_tool_input >/dev/null 2>&1 \
   || ! command -v cs_within_cap >/dev/null 2>&1 \
   || ! command -v cs_words >/dev/null 2>&1; then
  echo "Blocked: no-git-hook-off.sh could not load lib/command-scan.sh, so it cannot tell whether this command switches the git hook off. Refusing rather than permitting." >&2
  exit 2
fi

PAYLOAD=$(cat | tr '\000' '\001')
COMMAND=$(printf '%s' "$PAYLOAD" | cs_tool_input command) || exit 2
if ! printf '%s\n' "$COMMAND" | cs_within_cap; then
  echo "Blocked: no-git-hook-off.sh: $CS_LINE_CAP_REFUSAL" >&2
  exit 2
fi

unreadable() {
  echo "Blocked: no-git-hook-off.sh could not look at this command: $1. Refusing rather than permitting." >&2
  exit 2
}

BARE=$(printf '%s\n' "$COMMAND" | tr -d '\042\047\134') || unreadable "tr failed"
carries() {  # carries [-i] <expression> -- is it in the command, quotes out?
  local options=-qE
  if [ "$1" = -i ]; then options=-qiE; shift; fi
  printf '%s\n' "$BARE" | grep "$options" -e "$1"
  case $? in
    0) return 0 ;;
    1) return 1 ;;
    *) unreadable "grep failed" ;;
  esac
}

# Before the question whether there is anything to judge: a wrapped payload is
# refused on what its line carries.
CARRIED=
printf '%s\n' "$COMMAND" | grep -qE "$CS_WRAPPER_RE"
case $? in
  0)
    if carries 'git[[:space:]]([^;&|]*[[:space:]])?(commit|am)[[:space:]]([^;&|]*[[:space:]])?-[A-Za-z]*n[A-Za-z]*($|[^-A-Za-z0-9_])' \
       || carries 'git[[:space:]]([^;&|]*[[:space:]])?(commit|merge|push)[[:space:]]([^;&|]*[[:space:]])?--no-veri' \
       || carries 'git[[:space:]]([^;&|]*[[:space:]])?am[[:space:]]([^;&|]*[[:space:]])?--no-v' \
       || carries -i 'core\.hookspath|\.agent-guards|env-guard/install\.py|GIT_CONFIG_(KEY_|PARAMETERS)' \
       || { carries '(HOME|XDG_CONFIG_HOME|GIT_CONFIG_GLOBAL)=' \
            && carries 'git[[:space:]]([^;&|]*[[:space:]])?(am|cherry-pick|commit|merge|pull|push|rebase|revert)($|[^-A-Za-z0-9_])'; }; then
      CARRIED=1
    fi ;;
  1) ;;
  *) unreadable "grep failed" ;;
esac

# What names the hook or the folder. The last is the folder as a pattern.
NAMES='git|\.agent-guards|install\.py|core\.hookspath|\.ag[^/[:space:]]*[*?[{]'
# Wider where the program can answer: any pattern or braces a name that begins
# with a dot can be written as, `~/.*` among them.
carries -i "$NAMES|\.[^/[:space:]]*[*?[{]" || exit 0

PROGRAM="$(dirname "$0")/env-guard/hookoff.py"
if ! command -v python3 >/dev/null 2>&1; then
  # Without it only what names the hook or the folder is refused, not every
  # expression with a dot before a `*`.
  carries -i "$NAMES" || exit 0
  unreadable "python3 is not on PATH"
fi
[ -r "$PROGRAM" ] || unreadable "env-guard/hookoff.py is missing from the plugin"
{ IFS= read -r CONTROL && IFS= read -r OPTIONS && IFS= read -r OPERANDS; } <<<"$(cs_words)" \
  || unreadable "the wrapper words could not be read"
STOP=
command -v timeout >/dev/null 2>&1 && STOP='timeout -s KILL 4'
printf '%s' "$PAYLOAD" | $STOP python3 -I -B "$PROGRAM" \
  ${CARRIED:+--wrapped-carries 1 --wrapper "$CS_WRAPPER_RE"} \
  --control "$CONTROL" --options "$OPTIONS" --operands "$OPERANDS"
STATUS=$?
case $STATUS in
  0) exit 0 ;;
  2) exit 2 ;;
  *) unreadable "the check failed or ran out of time (exit $STATUS)" ;;
esac
