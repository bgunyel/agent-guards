#!/bin/bash
# Companion to no-git-hook-off.sh, for the Edit and Write tools (AG-284).
#
# REFUSED:
#   - a file in the env guard's settings folder, ~/.agent-guards: its exceptions
#     and its installed git hook. Matched by the folder's name, wherever it
#     stands.
#   - a git config file: the user's two (~/.gitconfig and git/config under
#     $XDG_CONFIG_HOME or ~/.config), the one GIT_CONFIG_GLOBAL names, a
#     repository's and a worktree's. Any of them can set core.hooksPath. Every
#     Edit or Write of one is refused, which is the accepted cost: `git config
#     <key> <value>` stays open for other keys.
#
# The path is judged as written and with its links followed, so a config file
# that is a link into a folder of dotfiles is refused by either name. A file a
# config includes is not.
#
# This stops mistakes, not adversaries.
set +x

# Guarded under THE LOAD CONTRACT in lib/command-scan.sh, which it sources for
# its input reader alone.
LIB="$(dirname "$0")/lib/command-scan.sh"
[ -r "$LIB" ] && . "$LIB"
if ! command -v cs_tool_input >/dev/null 2>&1; then
  echo "Blocked: no-git-hook-off-edit.sh could not load lib/command-scan.sh, so it cannot read which file this edit touches. Refusing rather than permitting." >&2
  exit 2
fi

PAYLOAD=$(cat | tr '\000' '\001')
FILE=$(printf '%s' "$PAYLOAD" | cs_tool_input file_path) || exit 2
[ -z "$FILE" ] && exit 0

# `.`, `..` and repeated slashes collapsed, lexically; see the same function in
# append-only-docs-edit.sh.
norm_path() {  # norm_path <absolute path>
  local seg out="" oldopts=$-
  set -f
  local IFS=/
  for seg in $1; do
    case "$seg" in
      ''|.) ;;
      ..)   out="${out%/*}" ;;
      *)    out="$out/$seg" ;;
    esac
  done
  case $oldopts in *f*) ;; *) set +f ;; esac
  printf '%s' "${out:-/}"
}
resolved() {  # resolved <path> -- with its links followed, or as it is
  local real
  real=$(readlink -m -- "$1" 2>/dev/null) && [ -n "$real" ] || real=$1
  printf '%s' "$real"
}

case "$FILE" in
  /*) ABS="$FILE" ;;
  *)  ABS="${CLAUDE_PROJECT_DIR:-$(pwd)}/$FILE" ;;
esac
ABS=$(norm_path "$ABS")
REAL=$(resolved "$ABS")

# The user's config files, as written and as they resolve.
USER_CONFIGS=()
if [ -n "${HOME:-}" ]; then
  USER_CONFIGS+=("$HOME/.gitconfig" "$HOME/.config/git/config")
fi
[ -z "${XDG_CONFIG_HOME:-}" ] || USER_CONFIGS+=("$XDG_CONFIG_HOME/git/config")
[ -z "${GIT_CONFIG_GLOBAL:-}" ] || USER_CONFIGS+=("$GIT_CONFIG_GLOBAL")

git_config_file() {  # git_config_file <path>
  local path=$1 dir=${1%/*} user
  case "$path" in
    */.gitconfig|*/.config/git/config) return 0 ;;
    */.git/config|*/.git/*/config|*/.git/config.worktree|*/.git/*/config.worktree) return 0 ;;
    */config|*/config.worktree)
      # A git folder under another name: a bare repository's, or one that
      # --separate-git-dir put elsewhere, and its worktrees'.
      if [ -f "$dir/HEAD" ] && { [ -d "$dir/objects" ] || [ -f "$dir/commondir" ]; }; then
        return 0
      fi ;;
  esac
  for user in "${USER_CONFIGS[@]}"; do
    user=$(norm_path "$user")
    [ "$path" != "$user" ] && [ "$path" != "$(resolved "$user")" ] || return 0
  done
  return 1
}

for path in "$ABS" "$REAL"; do
  case "$path/" in
    */.agent-guards/*)
      echo "Blocked: no-git-hook-off-edit.sh: that file is in the env guard's settings folder, ~/.agent-guards, which holds its exceptions and its installed git hook. A person changes it from their own terminal." >&2
      exit 2 ;;
  esac
  if git_config_file "$path"; then
    echo "Blocked: no-git-hook-off-edit.sh: that is a git config file, where core.hooksPath can switch off the git hook that keeps .env values out of commits and pushes. Set any other key with git config <key> <value>; a person edits the file from their own terminal." >&2
    exit 2
  fi
done
exit 0
