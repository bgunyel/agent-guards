#!/bin/sh
# agent-guards' env guard, AG-282. The installer copies this file into the
# settings folder's hooks/ under the name of every git hook, and points the
# computer-wide core.hooksPath there. git does not run a repository's own
# .git/hooks then, so this runs them.
#
# First the check, for the hooks that see what leaves: pre-commit,
# pre-merge-commit, commit-msg and pre-push. Then the repository's own hook of
# the same name, with its arguments, standard input and exit status untouched.
#
# The comparison is not made in shell: tracing would print the values. Nothing
# here puts one in a variable or an argument that was not git's own.
set +x

hook=${0##*/}
case $0 in
  */*) guard=${0%/*}/.. ;;
  *) guard=.. ;;
esac

refuse() {
  echo "env guard: refused, it could not check: $1. Run the installer again." >&2
}

check() {
  if ! { [ -r "$guard/python" ] && IFS= read -r python < "$guard/python" && [ -x "$python" ]; }; then
    refuse "the Python it was installed with is not there"
    return 1
  fi
  if ! { [ -r "$guard/envhook.py" ] && [ -r "$guard/envcompare.py" ]; }; then
    refuse "the comparison program is not there"
    return 1
  fi
  "$python" -I -B "$guard/envhook.py" "$@"
}

case $hook in
  pre-commit|pre-merge-commit)
    check "$hook" || exit 1 ;;
  commit-msg)
    check "$hook" "$1" || exit 1 ;;
  pre-push)
    # git's lines are read once and given to both. The remote is given by name
    # alone: pushed to by URL, $1 and $2 are both the URL, which can hold a
    # password.
    input=$(cat && echo .) || { refuse "what git sent on standard input could not be read"; exit 1; }
    input=${input%.}
    if [ "$1" = "$2" ]; then remote=; else remote=$1; fi
    { printf '%s\n' "$remote"; printf '%s' "$input"; } | check "$hook" || exit 1 ;;
esac

# THE REPOSITORY'S OWN HOOK. git runs reference-transaction for every ref it
# updates, so the folder is found without starting git wherever that can be
# done: git runs a hook at the top of the work tree, or in the git folder.
# Where git sets GIT_DIR it is taken at its word: git 2.56 runs that hook from
# `git init`, before there is a HEAD and while git itself finds no repository,
# and a refusal there stops the repository from being made.
folder=${GIT_DIR:-.git}
if [ -f "$folder" ] && IFS= read -r line < "$folder"; then
  # A linked work tree's .git is a file that names its git folder.
  folder=${line#gitdir: }
fi
common=${GIT_COMMON_DIR:-}
if [ -z "$common" ] && { [ -n "${GIT_DIR:-}" ] || [ -f "$folder/HEAD" ]; }; then
  # A commondir that cannot be read leaves the question to git, below.
  if [ ! -f "$folder/commondir" ]; then
    common=$folder
  elif IFS= read -r line < "$folder/commondir"; then
    case $line in
      /*) common=$line ;;
      *) common=$folder/$line ;;
    esac
  fi
fi
# --git-common-dir and not --git-path hooks, which answers with this folder.
if [ -z "$common" ] && ! common=$(git rev-parse --git-common-dir 2>/dev/null); then
  # git send-email runs this one outside a repository too.
  [ "$hook" = sendemail-validate ] && exit 0
  echo "env guard: the repository's own hooks could not be found" >&2
  exit 1
fi
own=$common/hooks/$hook
if [ -f "$own" ] && [ -x "$own" ] && ! [ "$own" -ef "$0" ]; then
  if [ "$hook" = pre-push ]; then
    printf '%s' "$input" | "$own" "$@"
    exit $?
  fi
  exec "$own" "$@"
fi

case $hook in
  push-to-checkout)
    # Its mere presence makes git leave the work tree to it, so what git would
    # have done for receive.denyCurrentBranch=updateInstead is done here.
    die() { echo "$1" >&2; exit 1; }
    cd "${GIT_WORK_TREE:-.}" || die "could not enter the work tree"
    git update-index -q --ignore-submodules --refresh || die "Up-to-date check failed"
    git diff-files --quiet --ignore-submodules -- || die "Working directory has unstaged changes"
    head=$(git rev-parse -q --verify HEAD) || head=$(git hash-object -t tree /dev/null)
    git diff-index --quiet --cached --ignore-submodules "$head" -- || die "Working directory has staged changes"
    git read-tree -u -m "$1" || die "Could not update working tree to new HEAD" ;;
  proc-receive)
    # Without a hook git refuses the refs that ask for one.
    exit 1 ;;
esac
exit 0
