#!/bin/bash
# CLAUDE.md: "Sequential dev-NN branches; merge into main by PR only, never
# commit to main."
#
# Two ways to violate that from a shell: commit while standing on main, or push
# a refspec whose destination is main. Pushing a dev-NN branch from any branch
# is fine and is not matched here.
#
# AND NO COMMIT ON A dev-NN BRANCH, since AG-258. docs/agent-rules.md tells an
# agent to work in a worktree of its own, and only that file said so, so an
# agent that never read it committed on dev-NN in the main checkout, twice. The
# work then reaches dev-NN without a pull request, so without its review and its
# checks, and two agents in one checkout share an index. dev-NN has no ruleset,
# and while an agent acts with a person's credentials the server cannot tell the
# two apart, so this is where it can be refused. The file keeps its name: it is
# registered under it in every repository that has the plugin.
#
# no-git-push.sh refuses far more pushes than this file does, and would refuse
# every one this file refuses. This file is kept anyway, for the two reasons it
# was kept when its siblings were rebuilt on PR #35: the refusal names main and
# says why main in particular is closed, and it still stands if the broader hook
# is disabled. Neither reason licensed answering the command-position question
# here, which is what this file did until issue #43, and what its four defects
# were made of:
#
#   - the anchor was a bare preceding space, so `git commit` inside a quoted
#     string was a command position -- the same false positive the siblings were
#     rebuilt to stop
#   - heredoc bodies were scanned, so a dev-log entry or a ticket quoting
#     `git push origin main` read as that push. That is not hypothetical: it
#     blocked the writing of issue #36, which is about these hooks
#   - no shell wrapper and no directory change was refused, and yet the branch
#     was read with `git branch --show-current` in the hook's own working
#     directory rather than the command's
#   - main was matched by name, so a spelling naming no branch was invisible:
#     `git push --all origin` advances main from any branch and was permitted
#
# The third of those is why the migration was scheduled rather than left
# unscheduled. #40 refused to compute a merge base in a hook for exactly that
# reason -- the hook's directory is the session's and not necessarily the
# command's. Refusing what moves the command elsewhere is what makes reading the
# branch here sound at all, and it is what the two siblings already do.
#
# Behaviour is not preserved by that migration, because this file's behaviour
# included those defects. What is preserved is its purpose, and the classes of
# check in check-hooks.sh are the difference: sixteen invariants written in
# identical literals on both sides, eighteen verdicts that flipped, and four that
# name the refusal it has to give. AG-258 has since flipped one of the sixteen,
# the commit on a dev branch. What this file does when its library is not
# beside it was two checks here and is the load-contract section now; see the
# guard below.
#
# WHAT WRITES A COMMIT, and on which branch each is refused. `git commit` on
# main and on any dev-<digits> branch, the active one or a superseded one. `git
# merge`, `cherry-pick`, `revert`, `rebase` and `am` on a dev-<digits> branch
# only: on main they are left to the server-side ruleset, as before, so
# `git merge --no-ff dev-NN` on main is refused by it and not by this hook. A
# fast-forward writes no commit and is refused on dev-NN all the same, because
# moving a local dev-NN is a person's act. The branch is the one checked out, in
# the main checkout or a linked worktree alike.
#
# `--continue`, `--abort`, `--skip` and `--quit` as the first argument of those
# five makes the command none this hook guards, on dev-NN and behind a `cd`: a
# refusal in the middle of a rebase leaves a state the agent cannot get out of.
# `git commit` has no continuation.
#
# NOT COVERED, AND DELIBERATELY. `git pull` can write a merge commit, on dev-NN
# too; it is a stated gap. `git rebase <upstream> <branch>` switches to <branch>
# itself, so it rewrites a dev-NN branch that is not checked out. `git reset`,
# `git branch -f` and `git fetch origin dev-NN:dev-NN` move a branch without
# writing a commit and are not matched.
#
# COSTS, TAKEN KNOWINGLY. The wrapper rule is a loose match on raw text, so on
# every branch a wrapped read that only names a verb is refused, `bash -c "git
# log --grep merge"` among them, and so is a wrapper beside any text holding
# `git`, inside a longer word too, with a verb behind it: `echo "a legit merge"`.
# Asking for a word boundary in front of `git` would permit what is refused
# today, so it is not asked. `cd <dir> && git merge ...`, and likewise the other
# four, is refused everywhere, main and worktree branches included, as `cd <dir>
# && git commit` is; the way through is two commands. A wrapped continuation,
# `bash -c "git rebase --continue"`, is refused everywhere, because nothing can
# be read out of a quoted payload. And a person cannot lift the refusal on
# dev-NN by telling the agent to commit there: they make that commit from their
# own terminal, or with `!` in the session.
#
# This stops mistakes, not adversaries. The stopping rule in no-git-push.sh
# governs here too: a shape an agent would plausibly write earns a fix, a
# payload it would have to construct does not.
#
# Sourced, not assumed. All four boundary hooks rest on lib/command-scan.sh now,
# and this one is kept in the tree because it still stands when the broader hook
# is disabled --
# which it would not if an unreadable library left cs_split undefined, the
# command list empty and every commit on main permitted. A guard's own breakage
# refuses; it does not wave things through.
#
# The file is tested for before it is sourced, and the functions after: a
# missing file makes `.` end the shell where an `if` around it never runs, so
# the guard would have been a comment.
#
# Every function this file calls is required, not cs_split alone. Issue #84
# found the narrow version, and the narrow version is worse than none: it reads
# as a guard and it permitted `git push origin HEAD:main` the moment cs_git_args
# was renamed, because `cs_git_args commit` and `cs_git_args push` fail the same
# way a command with neither in it does. The sibling hook had already learned
# this and written it down; the lesson was not carried here.
# See THE LOAD CONTRACT in lib/command-scan.sh.
LIB="$(dirname "$0")/lib/command-scan.sh"
[ -r "$LIB" ] && . "$LIB"
if ! command -v cs_normalise >/dev/null 2>&1 \
   || ! command -v cs_split >/dev/null 2>&1 \
   || ! command -v cs_git_args >/dev/null 2>&1 \
   || ! command -v cs_tool_input >/dev/null 2>&1 \
   || ! command -v cs_within_cap >/dev/null 2>&1; then
  echo "Blocked: no-commit-to-main.sh could not load lib/command-scan.sh, so it cannot tell whether this command touches main or a dev-NN branch. Refusing rather than permitting." >&2
  exit 2
fi

# The refspec loop below splits with `for TOK in $ARGS`, unquoted because the
# split is the point; that would also glob the tokens against the worktree.
# Nothing here needs pathname expansion.
set -f

# A tool call that cannot be read refuses; see THE INPUT READ in the library.
COMMAND=$(cs_tool_input command) || exit 2
# THE LINE CAP, in lib/command-scan.sh: a line longer than 16 KB is refused
# before any pass reads it, because a hook still reading when the harness
# timeout kills it permits. Issue #96.
if ! printf '%s\n' "$COMMAND" | cs_within_cap; then
  echo "Blocked: no-commit-to-main.sh: $CS_LINE_CAP_REFUSAL" >&2
  exit 2
fi
SCAN=$(printf '%s\n' "$COMMAND" | cs_normalise)
CMDS=$(printf '%s\n' "$SCAN" | cs_split)

# PUSH_REFUSE NAMES NO PUSH, and that is a trade (#164). It said "Push your
# dev-NN branch and open a PR instead", and no-git-push.sh refuses that push
# from every checkout an agent can stand in, so an agent that did what it said
# was refused a second time. The string backs the arm below that refuses a push
# naming main and the arms that refuse one which may land there unnamed -- the
# bare push on main has its own sentence -- and is read from four contexts: the
# main checkout, and a linked worktree on main, on dev-NN or on a worktree
# branch. Only the last permits any push at all, `git push origin <that
# branch>`. Naming that spelling here would name, in the other three, a push the
# sibling hook refuses, which is #164 moved rather than fixed; naming it only
# where it holds would mean re-deriving no-git-push.sh's worktree detection in
# this file, a second copy of a boundary decision for one sentence. So the
# worktree-branch context loses guidance it could have had, and loses it
# knowingly: checks/GH-164.sh pins that as behaviour, comparing the message
# shown there for equality, so any change to the remedy -- a push named here
# again among them -- turns it red.
PUSH_REFUSE="Blocked: pushing to main. main is only ever updated by pull request. Leave the commits on the branch and say what is ready to push."
ELSEWHERE_REFUSE="Blocked: this command moves git somewhere else before writing a commit or pushing, so whether it lands on main or on a dev-NN branch cannot be judged from here. main is closed to everything but a pull request, and an agent commits on no dev-NN branch. Run the command plainly, from your worktree branch."

# The subcommands that write a commit beside `commit` itself, as one expression:
# cs_git_args takes the subcommand it looks for as a regular expression, so
# writes_commit asks one question of a command and not one for each verb.
OTHER_WRITERS='(merge|cherry-pick|revert|rebase|am)'

# A commit or a push inside a wrapper is refused outright, as in both siblings,
# and so is each of the other writers. The payload sits in quotes where no
# command position exists, so neither a push's destination nor the directory a
# commit would run in can be read, and main cannot be ruled out. A continuation
# is not told apart here, for the same reason. `git` is asked for in front of
# the verb, because "am", "merge" and "revert" are ordinary words. Matched on the
# raw command -- quotes and heredoc bodies included -- because that is where the
# payload still is, and asked before whether there is a commit or a push at all,
# because a wrapped one has no command word for the tokeniser to find.
#
# The trade, taken knowingly: an `sh -c` anywhere in a command that also commits
# plainly is refused for the company it keeps. That is the direction this file
# takes throughout -- a blocked command is visible and one edit away.
#
# The expression is CS_WRAPPER_RE, derived once in lib/command-scan.sh since
# #79 -- one copy where all four hooks carried their own, and none of the four
# admitted the prefix words cs_split already strips, so a wrapped commit behind
# `sudo` or `timeout` was invisible to every one of them.
# The quote class is #117's, and the note above GH_SURFACE_ANYWHERE in
# no-pr-decisions.sh argues it in full: this is the loose half of the wrapper
# rule, it matched the guarded name by its bare spelling only, and so
# `bash -c '"git" push --all origin'` was permitted where the bare spelling is
# refused. Written out rather than shared, for the reason given there.
if echo "$COMMAND" | grep -qE "$CS_WRAPPER_RE" \
   && echo "$COMMAND" | grep -qE '["'"'"']*git["'"'"']*[[:space:]]+([^;&|]*[[:space:]])?(commit|merge|cherry-pick|revert|rebase|am|push)([^-A-Za-z0-9_]|$)'; then
  echo "Blocked: a git command that writes a commit or pushes is inside a shell wrapper. Which branch it lands on cannot be read through a quoted payload. Run it plainly, from your worktree branch." >&2
  exit 2
fi

# Only a fragment that opens with `git` is asked about any verb below:
# cs_git_args matches no other, and every question put to it starts a process,
# for every fragment, on a hook that permits when it outruns its timeout. Every
# loop below reads this list, and a command that leaves it empty has nothing
# here to judge. -a, so that no byte makes grep answer "binary file" instead of
# the lines.
GIT_CMDS=$(printf '%s\n' "$CMDS" | grep -a '^[[:space:]]*git')
[ -n "$GIT_CMDS" ] || exit 0

# Does this command write a commit? WRITES is `commit` or `other`, and empty
# where it does not. A command that writes none costs one read here; which of
# the two it is, is asked only of one that does. A continuation is asked about
# as the first argument and nowhere else, and never of commit: read anywhere on
# the line, the text of a commit message is an option.
writes_commit() {  # writes_commit <command>
  local RAW
  WRITES=
  cs_git_args "(commit|$OTHER_WRITERS)" <<<"$1" >/dev/null || return 1
  if cs_git_args commit <<<"$1" >/dev/null; then
    WRITES=commit
    return 0
  fi
  # Captured only here: `$( )` forks a shell, which a fragment that writes no
  # commit should not pay for.
  RAW=$(cs_git_args "$OTHER_WRITERS" <<<"$1")
  case "${RAW%%[[:space:]]*}" in
    --continue|--abort|--skip|--quit) return 1 ;;
  esac
  WRITES=other
}

# Is there a commit or a push here at all? Anything else costs one pass and
# leaves without an opinion -- including every `cd` this file has no business
# refusing.
HAVE=
while IFS= read -r CMD; do
  if writes_commit "$CMD" || cs_git_args push <<<"$CMD" >/dev/null; then
    HAVE=1
    break
  fi
done <<CMDLIST
$GIT_CMDS
CMDLIST
[ -n "$HAVE" ] || exit 0

# The branch below is read where this hook runs, which is the session's
# directory and not necessarily the command's. Everything that could make those
# two differ is refused first, which is what makes the read sound. The
# environment spellings come from the un-split text, because cs_split removes
# assignments to find the command word behind them.
if printf '%s\n' "$CMDS" | grep -qE '^(cd|pushd|popd)([^-A-Za-z0-9_]|$)'; then
  echo "$ELSEWHERE_REFUSE" >&2
  exit 2
fi
if echo "$SCAN" | grep -qE '(GIT_DIR|GIT_WORK_TREE|GIT_COMMON_DIR)='; then
  echo "$ELSEWHERE_REFUSE" >&2
  exit 2
fi

# Changing branch defeats the branch read exactly as changing directory does,
# and is much the likelier of the two: `git checkout main && git commit` is a
# shape an agent writes without meaning anything by it. Refusing the directory
# half while permitting this one left the soundness claim above half-made.
#
# The trade: `git checkout -b spike && git commit -m x` is refused although it
# lands nowhere near main. Two commands instead of one, and visible.
while IFS= read -r CMD; do
  if cs_git_args checkout <<<"$CMD" >/dev/null || cs_git_args switch <<<"$CMD" >/dev/null; then
    echo "$ELSEWHERE_REFUSE" >&2
    exit 2
  fi
done <<CMDLIST
$GIT_CMDS
CMDLIST

# git's own directory options, matched only where git accepts them -- in front
# of the subcommand. Matching them anywhere on the line, which is what the
# sibling does for a push, would read `git commit -m "drop the -C flag"` as a
# redirection; a commit message is the one argument on this path that carries
# arbitrary prose.
ELSEWHERE_OPT='^git[[:space:]]+(-[cC][[:space:]]+[^[:space:]]+[[:space:]]+|--(git-dir|work-tree|namespace|exec-path)=[^[:space:]]*[[:space:]]+|-[^[:space:]]+[[:space:]]+)*(-C|--git-dir|--work-tree)([[:space:]]|=)'

BRANCH=$(git branch --show-current 2>/dev/null)

# The command that makes a worktree branch off the active dev branch, which is
# the way out of a refused commit. The base is the active branch and not the one
# stood on, which may be superseded. Read only when refusing, so a permitted
# command does not pay for it.
worktree_command() {
  local DEV
# Why the digit filter and the version sort are both load-bearing is argued once, in
# no-work-on-stale-branch.sh's header, rather than twice here in different words
# -- a second copy of an argument goes stale in silence when the first one is
# corrected. The next two lines stand verbatim in that file, in
# no-pr-decisions.sh and in report-stale-branches.sh, and are written at column 0
# inside this function because they are compared as strings.
# check-hooks.sh holds the four equal, so a change here is a change there.
DEV=$(git for-each-ref --format='%(refname:lstrip=2)' 'refs/remotes/origin/dev-*' 2>/dev/null \
      | grep -E '^origin/dev-[0-9]+$' | sort -V | tail -1)
  printf 'git worktree add --no-track -b <branch> <path> %s' "${DEV:+refs/remotes/}${DEV:-origin/dev-NN}"
}

# A stash takes a person's edits with the agent's own unless it is told which
# files, and every worktree reads one stash, so the message says both. A `git
# pull` this hook permits can stop on a conflict here, git then asks for the
# commit this refuses, and no stash carries unmerged files: --abort is named,
# and only for the agent's own pull, since it discards a person's resolutions.
# --continue is not named, because it commits on the dev branch.
CARRY_OVER="To carry uncommitted work over, run as two commands: git stash push -u -- <your own files>, then git stash pop in the new worktree. Name only your own files, since a bare git stash takes a person's edits too, and the stash is shared by all worktrees, so pop your own entry. If a git pull you ran stopped on a conflict here, git merge --abort undoes it; a stash cannot carry unmerged files."

refuse_on_main() {
  echo "Blocked: committing to main. main is only ever updated by pull request, and an agent commits on no dev-NN branch either. Work on a worktree branch of your own: $(worktree_command)" >&2
  exit 2
}

refuse_on_dev() {  # refuse_on_dev <commit|other>
  local CARRY=
  [ "$1" = commit ] && CARRY=" $CARRY_OVER"
  echo "Blocked: this writes a commit on $BRANCH. An agent commits on no dev-NN branch: it works on a worktree branch of its own, and the work reaches dev-NN by pull request. Make one with: $(worktree_command)$CARRY" >&2
  exit 2
}

# One push's arguments. Returns 1 with a reason on stderr if its destination is
# main, or cannot be shown not to be.
check_push() {
  local ARGS="$1" TOK SPEC DST SKIP REMOTE_SEEN REFSPEC_SEEN

  # These name no branch and advance every one, main included. Refusing main by
  # name could not see them, which is the same hole PR #35 closed in
  # no-git-push.sh; --tags is left alone, because it cannot move a branch.
  if printf ' %s ' "$ARGS" | grep -qE '[[:space:]](--all|--mirror)([[:space:]]|=|$)'; then
    echo "$PUSH_REFUSE That form pushes every branch, main among them." >&2
    return 1
  fi

  # A backslash the join did not consume means the arguments continue past
  # where this can read them. An unreadable argument list must not be allowed
  # to look like an empty one, which is the bare push judged on the branch.
  if printf '%s' "$ARGS" | grep -q '\\[[:space:]]*$'; then
    echo "$PUSH_REFUSE The arguments continue past where this check can read them." >&2
    return 1
  fi

  if printf '%s' "$ARGS" | grep -q '[*]'; then
    echo "$PUSH_REFUSE A wildcard refspec does not rule main out." >&2
    return 1
  fi

  SKIP=
  REMOTE_SEEN=
  REFSPEC_SEEN=
  for TOK in $ARGS; do
    if [ -n "$SKIP" ]; then SKIP=; continue; fi
    case "$TOK" in
      -o|--push-option|--repo|--receive-pack|--exec) SKIP=1; continue ;;
      -*) continue ;;
    esac
    # The first bare token is the remote. Which remote it is belongs to
    # no-git-push.sh; this file only asks what the refspecs name.
    if [ -z "$REMOTE_SEEN" ]; then REMOTE_SEEN=1; continue; fi
    REFSPEC_SEEN=1
    # A leading + forces; the destination is what it says either way. The
    # destination is the half after the colon, so `main:spike` names spike and
    # `HEAD:main`, `:main` and `refs/heads/main` all name main.
    SPEC=${TOK#+}
    case "$SPEC" in
      *:*) DST=${SPEC#*:} ;;
      *)   DST=$SPEC ;;
    esac
    # HEAD names whatever is checked out, so on main it names main. Comparing
    # the literal text let `git push -u origin HEAD` through from main -- and
    # worse, HEAD counts as a refspec, so it also switched off the bare-push
    # case below that would otherwise have caught the same push.
    case "$DST" in
      HEAD|@|refs/heads/HEAD) DST=$BRANCH ;;
    esac
    case "${DST#refs/heads/}" in
      main)
        echo "$PUSH_REFUSE" >&2
        return 1 ;;
    esac
  done

  # A push naming no refspec takes its destination from configuration, and on
  # main every default spelling of it pushes main. Off main this file says
  # nothing: a configured refspec could still name main, and answering that
  # would mean reading configuration a command can set for itself. That is
  # no-git-push.sh's answer to make -- it requires the branch to be named
  # outright -- and this file is not the place to re-derive it.
  if [ -z "$REFSPEC_SEEN" ] && [ "$BRANCH" = "main" ]; then
    echo "Blocked: bare 'git push' while on main pushes main, and main is only ever updated by pull request." >&2
    return 1
  fi

  return 0
}

# Every command that writes a commit and every push, not the first of each:
# `git push origin spike && git push origin main` is refused on its second half.
while IFS= read -r CMD; do
  if writes_commit "$CMD"; then
    if printf '%s' "$CMD" | grep -qE "$ELSEWHERE_OPT"; then
      echo "$ELSEWHERE_REFUSE" >&2
      exit 2
    fi
    # On main the five besides commit are left to the ruleset.
    [ "$BRANCH" = "main" ] && [ "$WRITES" = commit ] && refuse_on_main
    [[ $BRANCH =~ ^dev-[0-9]+$ ]] && refuse_on_dev "$WRITES"
  fi
  if ARGS=$(cs_git_args push <<<"$CMD"); then
    if printf '%s' "$CMD" | grep -qE "$ELSEWHERE_OPT"; then
      echo "$ELSEWHERE_REFUSE" >&2
      exit 2
    fi
    # -c and --config-env set configuration for this one command, including the
    # push defaults the bare-push case rests on: `git -c push.default=matching
    # push` advances main from a dev branch. Reading the value back cannot close
    # that, because the command has already replaced it.
    if printf '%s' "$CMD" | grep -qE '^git[[:space:]]+(-[^[:space:]]+[[:space:]]+[^[:space:]-][^[:space:]]*[[:space:]]+|-[^[:space:]]+[[:space:]]+)*(-c|--config-env)([[:space:]]|=)'; then
      echo "$PUSH_REFUSE This command sets git configuration for itself, which decides where a push lands." >&2
      exit 2
    fi
    check_push "$(printf '%s' "$ARGS" | tr -d '\042\047')" || exit 2
  fi
done <<CMDLIST
$GIT_CMDS
CMDLIST

exit 0
