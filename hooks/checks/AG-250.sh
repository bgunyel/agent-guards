#!/bin/bash
# THE ISSUE FILE OF AG-250: opt-in.sh, the one command a person runs from a
# repository's top folder to opt it in: the marketplace and the plugin through
# `claude plugin`, worktree.baseRef, and the CI call of config-check.yml.
#
# WHAT IS DRIVEN is tools/opt-in.sh, in fixture git repositories, with a
# stand-in `claude` first on PATH. The stand-in records each call in a log
# and does what the real one was seen to do (2026-12-14, Claude Code
# 2.1.346): `marketplace add` declares the marketplace in
# .claude/settings.json, `install` enables the plugin, and either leaves the
# file as it is when the key is already there. Told to by the fixture, it
# exits 1, or exits 0 without writing one of its two keys. The real CLI is not run: the
# suite has no network, and a real install writes the user's plugin cache.
#
# The repository that comes out is then put to check-config.sh, so the rows
# the script exists to make pass are read from the check itself and not
# restated here.
#
# AG-253's, AG-255's, AG-256's AND AG-257's CHECKS ARE HERE TOO, and not in files
# of their own: AG-253 and AG-255 add refusals to AG-250.2, AG-256 and AG-257
# extend it and AG-250.1, each issue asks for that, and their checks are driven
# by this file's helpers.
# No fixture reads the developer's own git configuration (`ag250_isolated`).

section "=== issue AG-250: opt-in.sh opts a repository in with one command ==="

requirement AG-250.1 <<'REQ'
- text: `tools/opt-in.sh`, run with no argument from the top folder of a git
  working tree, runs `claude plugin marketplace add bgunyel/agent-guards
  --scope project` and then `claude plugin install agent-guards@agent-guards
  --scope project`, sets `worktree.baseRef` to `"fresh"` in
  `.claude/settings.json` when it is not, and writes
  `.github/workflows/guards.yml`, which calls config-check.yml at
  `agent-guards--v<AG_VERSION>`; the repository then passes
  check-config.sh's settings rows. An existing `guards.yml`, and a
  repository where another workflow already calls config-check.yml, get no
  workflow written. A workflow calls config-check.yml when it names it
  outside a comment, a `#` opening one at the start of a line or after
  whitespace, so a commented-out call is none; and a workflow file that is a
  symbolic link is none, whatever it links to. Of an existing `guards.yml`
  the script says which pin the first such call names, or that the file does
  not call config-check.yml. A second run changes no file and says that nothing
  changed. A `claude` that exits non-zero, or exits 0 with the
  marketplace not declared or the plugin not enabled, stops it with exit 1
  and no workflow written. It writes no `.claude/agent-guards.json`.
- from: AG-250, AG-256, AG-257
- kind: defect-permitting
- status: active
- direction: static: it drives opt-in.sh in fixture repositories with a
  stand-in claude, and reads the files it leaves and the calls it made
- note: The stand-in does what Claude Code 2.1.346 was seen to do, both
  commands exiting 0 on a repository already set up and leaving
  settings.json byte for byte. A later CLI that does otherwise is not seen
  here; the script's own check after the two calls stops it when the keys
  are missing.
REQ
requirement AG-250.2 <<'REQ'
- text: `opt-in.sh` refuses with exit 1, runs no `claude` and changes no file
  when it is run outside a git working tree or from below its top folder;
  when `git`, `jq` or `claude` is not on PATH; when `.claude/settings.json`
  is a symbolic link, is not one JSON object, or sets `worktree` to
  something that is not an object; when `.github` or `.github/workflows` is
  there and is not a real folder, a symbolic link wherever it leads and whether
  or not a workflow behind it makes the call; when `.github/workflows/guards.yml`
  is there and is not a regular file; when git ignores `guards.yml` and no
  other workflow calls config-check.yml, as AG-250.1 has it, so one whose only
  call is commented out, and one that is a symbolic link, is not such a
  workflow; when a clone would not have the
  settings file; and when `git check-ignore` exits with anything but 0 and 1
  for a path it is asked about. A clone would not have the settings file when
  git ignores it, at the path `.claude` leads to; when `.claude`, or what it
  leads to, is not a folder, or is in a submodule, a nested repository or
  `.git`; or when a symbolic link followed on the way, `.claude` or a later
  one, a parent folder in a target included, is ignored, is in another
  repository, is absolute, leaves the repository, coming back or not, goes
  round in a loop or is the 41st, or steps with `..` out of a folder git
  would commit nothing in. The refusal names the link or folder, for a linked
  `.github` or `.github/workflows` says that GitHub does not run workflows
  through a link, and for an ignored one the source, line and pattern git gives. Tracked is not ignored,
  and is an index entry at exactly that path: not one below it, and not one
  its name matches as a pattern. Neither a settings file already on disk nor
  a workflow that already calls config-check.yml lifts the refusal of an
  ignored settings file. Any other `.claude` opts in, and a clone
  then passes check-config.sh's settings rows. Given an argument, it exits 2.
- from: AG-250, AG-253, AG-255, AG-256, AG-257
- kind: defect-permitting
- status: active
- direction: static: it drives opt-in.sh in fixture repositories and reads
  its status, the stand-in's log and the files, and runs check-config.sh on
  clones of those that opt in
- note: What GitHub does with a linked folder or workflow file was seen on
  github.com on 2026-12-22, on `push` and `pull_request` only, and is not asked
  by any check here.
REQ
requirement AG-250.3 <<'REQ'
- text: `opt-in.sh`'s `AG_VERSION` is `.claude-plugin/plugin.json`'s version,
  so the release the script ships in is the release its workflow pins.
- from: AG-250
- kind: defect-permitting
- status: active
- direction: static: it reads the two files
- note: The pin is a literal because a copy run through `bash <(curl …)` has
  no tree beside it to read a version from.
REQ
shape_pin 'AG-250.1:static AG-250.2:static AG-250.3:static'

AG250="$FIXTURES/ag250"
AG250_STUB="$AG250/stub"
mkdir -p "$AG250_STUB"
# The stand-in claude. It appends its arguments to $AG250_LOG, one call a line,
# and acts on $AG250_CLAUDE: `ok` does what the real CLI does, `fail` exits 1,
# and `no-marketplace` or `no-install` exits 0 from that command having
# written nothing, so each of the script's two reads after the calls is asked
# alone.
cat > "$AG250_STUB/claude" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "$AG250_LOG"
case "${AG250_CLAUDE:-ok}" in
  fail)   echo "stand-in claude: failing as told" >&2; exit 1 ;;
esac
s=.claude/settings.json
mkdir -p .claude
[ -f "$s" ] || echo '{}' > "$s"
case "$*" in
  'plugin marketplace add bgunyel/agent-guards --scope project')
    [ "${AG250_CLAUDE:-ok}" = no-marketplace ] && exit 0
    jq -e '.extraKnownMarketplaces["agent-guards"]' "$s" >/dev/null && exit 0
    f='.extraKnownMarketplaces["agent-guards"] = {source: {source: "github", repo: "bgunyel/agent-guards"}}' ;;
  'plugin install agent-guards@agent-guards --scope project')
    [ "${AG250_CLAUDE:-ok}" = no-install ] && exit 0
    jq -e '.enabledPlugins["agent-guards@agent-guards"] == true' "$s" >/dev/null && exit 0
    f='.enabledPlugins["agent-guards@agent-guards"] = true' ;;
  *) echo "stand-in claude: not a call opt-in.sh makes: $*" >&2; exit 3 ;;
esac
jq "$f" "$s" > "$s.new" && mv "$s.new" "$s"
EOF
chmod +x "$AG250_STUB/claude"

# A farm of every executable on this suite's PATH, as the #95 section builds
# its own, so that one tool can be taken off PATH and nothing else.
AG250_FARM="$AG250/farm"
mkdir -p "$AG250_FARM"
IFS=: read -ra AG250_DIRS <<< "$PATH"
for d in "${AG250_DIRS[@]}"; do
  [ -d "$d" ] || continue
  find "$d" -maxdepth 1 \( -type f -o -type l \) -perm -u+x \
    -exec ln -s -t "$AG250_FARM" {} + 2>/dev/null
done
rm -f "$AG250_FARM/claude"
ln -s "$AG250_STUB/claude" "$AG250_FARM/claude"

# No git configuration of the developer's reaches a fixture, so an ignore line
# of their own cannot change a result. GIT_CONFIG_GLOBAL alone is not enough:
# with no configuration at all git still reads $XDG_CONFIG_HOME/git/ignore,
# and a system file can set core.excludesFile. LC_ALL=C keeps git's own message
# in the words the checks read; AG250_LOCALE names another locale for a fixture
# that asks what the script does under one (AG-256).
ag250_isolated() {  # ag250_isolated <command>... -- run it with none of the developer's git configuration
  GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$AG250/no-config" LC_ALL="${AG250_LOCALE:-C}" "$@"
}
ag250_commit() {  # ag250_commit <folder> [option]... -- commit what is staged there, as nobody
  local d=$1
  shift
  ag250_isolated git -C "$d" -c user.name=fixture -c user.email=fixture@example.invalid commit -q -m fixture "$@"
}
ag250_repo() {  # ag250_repo <name> -- a fresh git repository with one commit
  local d="$AG250/$1"
  rm -rf -- "$d"
  mkdir -p "$d"
  ag250_isolated git -C "$d" init -q -b main
  ag250_commit "$d" --allow-empty
}
# ag250_run <name> [subdir] [PATH] -- run the script there: its output with the
# fixture path taken out, then `exit <status>`. AG250_LOG is the repository's
# own log, emptied first.
ag250_run() {
  local d="$AG250/$1" out st
  : > "$AG250/$1.log"
  out=$(cd "$d/${2:-.}" && AG250_LOG="$AG250/$1.log" PATH="${3:-$AG250_STUB:$PATH}" \
          ag250_isolated bash "$HOOKS/tools/opt-in.sh" 2>&1 < /dev/null); st=$?
  printf '%s\nexit %s' "${out//"$d"/<repo>}" "$st"
}
ag250_tree() {  # ag250_tree <name> -- every file outside .git, with its checksum
  ( cd "$AG250/$1" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | xargs -r cksum )
}
ag250_calls() {  # ag250_calls <name> -- the stand-in's log, one call a line joined by |
  paste -sd '|' - < "$AG250/$1.log"
}
# check-config.sh's settings rows for a folder: the three it prints when all
# pass, and what it says of the folder it is given.
AG250_ROWS_OK='ok    settings.json declares the marketplace agent-guards, from GitHub, bgunyel/agent-guards|ok    settings.json enables agent-guards@agent-guards|ok    settings.json sets worktree.baseRef to "fresh"'
ag250_rows() {  # ag250_rows <folder>
  bash "$HOOKS/tools/check-config.sh" "$1" 2>&1 | grep -E '^(ok|FAIL) +(\.claude/)?settings\.json' | paste -sd '|' -
}
AG250_CALLS='plugin marketplace add bgunyel/agent-guards --scope project|plugin install agent-guards@agent-guards --scope project'
AG250_PIN=$(sed -n 's/^AG_VERSION=\(.*\)$/\1/p' "$HOOKS/tools/opt-in.sh")

req AG-250.1
ag250_repo fresh
AG250_OUT=$(ag250_run fresh)
tok 'a fresh repository: it exits 0' 'exit 0' "$(printf '%s' "$AG250_OUT" | tail -n 1)"
tok 'it runs the two claude plugin commands, project scope, marketplace first' \
  "$AG250_CALLS" "$(ag250_calls fresh)"
tok 'settings.json then holds the marketplace, the plugin and baseRef "fresh"' \
  'true' "$(jq -c '.extraKnownMarketplaces["agent-guards"].source == {source: "github", repo: "bgunyel/agent-guards"}
                   and .enabledPlugins["agent-guards@agent-guards"] == true
                   and .worktree.baseRef == "fresh"' "$AG250/fresh/.claude/settings.json")"
tok 'the workflow calls config-check.yml at the release the script ships in, as job agent-guards' \
  "  agent-guards:|    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v$AG250_PIN" \
  "$(sed -n '/^jobs:$/,$p' "$AG250/fresh/.github/workflows/guards.yml" | sed 1d | paste -sd '|' -)"
holds 'the workflow runs on pull requests into dev-* and main, and on pushes to dev-*' \
  "$(sed -n '/^on:$/,/^permissions:$/p' "$AG250/fresh/.github/workflows/guards.yml" | paste -sd '|' -)" \
  "on:|  pull_request:|    branches: ['dev-*', main]|  push:|    branches: ['dev-*']|"
tok 'it writes no .claude/agent-guards.json' 'absent' \
  "$([ -e "$AG250/fresh/.claude/agent-guards.json" ] && echo present || echo absent)"
tok 'its last line names both files as changed' \
  'opt-in: changed: .claude/settings.json and .github/workflows/guards.yml' \
  "$(printf '%s' "$AG250_OUT" | sed -n '$!p' | tail -n 1)"
tok 'check-config.sh passes the settings rows of the repository it leaves' \
  "$AG250_ROWS_OK" "$(ag250_rows "$AG250/fresh")"

AG250_BEFORE=$(ag250_tree fresh)
AG250_OUT=$(ag250_run fresh)
tok 'run a second time: it exits 0 and says nothing changed' \
  'opt-in: nothing changed: this repository was already opted in|exit 0' \
  "$(printf '%s' "$AG250_OUT" | tail -n 2 | paste -sd '|' -)"
tok 'run a second time: no file changed' "$AG250_BEFORE" "$(ag250_tree fresh)"

ag250_repo baseref
mkdir -p "$AG250/baseref/.claude"
printf '{\n  "worktree": {\n    "baseRef": "head",\n    "symlinkDirectories": ["node_modules"]\n  }\n}\n' \
  > "$AG250/baseref/.claude/settings.json"
AG250_OUT=$(ag250_run baseref)
tok 'a baseRef other than "fresh" is set to "fresh", and says what it was' \
  'opt-in: set worktree.baseRef to "fresh" in .claude/settings.json (it was "head")' \
  "$(printf '%s' "$AG250_OUT" | grep 'worktree.baseRef')"
tok 'and the rest of worktree is kept' '["node_modules"]' \
  "$(jq -c '.worktree.symlinkDirectories' "$AG250/baseref/.claude/settings.json")"

ag250_repo kept
mkdir -p "$AG250/kept/.github/workflows"
printf 'name: guards\njobs:\n  agent-guards:\n    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.1.0\n' \
  > "$AG250/kept/.github/workflows/guards.yml"
AG250_BEFORE=$(cksum < "$AG250/kept/.github/workflows/guards.yml")
AG250_OUT=$(ag250_run kept)
tok 'an existing guards.yml is kept byte for byte' "$AG250_BEFORE" "$(cksum < "$AG250/kept/.github/workflows/guards.yml")"
tok 'and it says so, naming the pin it holds' \
  'opt-in: .github/workflows/guards.yml is there already and was left as it is; it calls config-check.yml at agent-guards--v0.1.0' \
  "$(printf '%s' "$AG250_OUT" | grep 'guards.yml')"

# What it says of a guards.yml it keeps is what the file calls, outside its
# comments (AG-256).
ag250_kept() {  # ag250_kept <label> <name> <what it calls> <line>... -- a guards.yml of those lines is kept, and described
  local label=$1 name=$2 said=$3 wf before out
  wf="$AG250/$2/.github/workflows/guards.yml"
  shift 3
  ag250_repo "$name"
  mkdir -p "${wf%/*}"
  printf '%b\n' "$@" > "$wf"
  before=$(cksum < "$wf")
  out=$(ag250_run "$name")
  tok "$label: the file is kept byte for byte" "$before" "$(cksum < "$wf")"
  tok "$label: it says what the file calls" \
    "opt-in: .github/workflows/guards.yml is there already and was left as it is; $said" \
    "$(printf '%s' "$out" | grep 'guards.yml is there')"
}
AG250_USES_OLD='bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.1.0'
AG250_USES='bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.2.0'
ag250_kept 'a guards.yml whose one call is commented out' kept-commented \
  'it does not call config-check.yml' 'jobs:' "#    uses: $AG250_USES"
ag250_kept 'a guards.yml with an old pin commented out above the call' kept-old-comment \
  'it calls config-check.yml at agent-guards--v0.2.0' \
  'jobs:' '  ag:' "#    uses: $AG250_USES_OLD" "    uses: $AG250_USES"
# Of two calls it names the first. Two blanks stand before the `#`, so one is
# left behind that pin, which ends where the blank begins.
ag250_kept 'a guards.yml with two calls' kept-two-calls \
  'it calls config-check.yml at agent-guards--v0.2.0' \
  'jobs:' '  ag:' "    uses: $AG250_USES  # the config check" '  old:' "    uses: $AG250_USES_OLD"
# The search counts a file holding a NUL as a caller, so the message must too.
ag250_kept 'a guards.yml holding a NUL byte' kept-nul \
  'it calls config-check.yml at agent-guards--v0.2.0' 'x: "\0"' "    uses: $AG250_USES"

# A workflow, other than guards.yml or not, that calls config-check.yml.
AG250_CALLER='jobs:\n  ag:\n    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.2.0\n'
ag250_repo other
mkdir -p "$AG250/other/.github/workflows"
printf "$AG250_CALLER" > "$AG250/other/.github/workflows/ci.yaml"
AG250_OUT=$(ag250_run other)
tok 'another workflow calling config-check.yml: guards.yml is not written' 'absent' \
  "$([ -e "$AG250/other/.github/workflows/guards.yml" ] && echo present || echo absent)"
tok 'and it names that workflow' \
  'opt-in: .github/workflows/ci.yaml already calls config-check.yml, so .github/workflows/guards.yml was not written' \
  "$(printf '%s' "$AG250_OUT" | grep 'already calls')"

# A CALL IN A COMMENT IS NONE (AG-256). ag250_ci_line leaves one line as the
# whole of ci.yml, so what it asks is whether that line makes the call.
ag250_ci_line() {  # ag250_ci_line <name> <line> -- a repository whose one other workflow holds that line
  ag250_repo "$1"
  mkdir -p "$AG250/$1/.github/workflows"
  printf '%s\n' "$2" > "$AG250/$1/.github/workflows/ci.yml"
}
ag250_wrote() {  # ag250_wrote <label> <name> <present|absent> -- it exits 0, and whether guards.yml is then there
  local out
  out=$(ag250_run "$2")
  tok "$1" "exit 0, $3" \
    "$(printf '%s' "$out" | tail -n 1), $([ -e "$AG250/$2/.github/workflows/guards.yml" ] && echo present || echo absent)"
}
ag250_ci_line commented "#    uses: $AG250_USES"
ag250_wrote 'the one call commented out: guards.yml is written' commented present
ag250_ci_line commented-trailing "    uses: ./other.yml # was $AG250_USES"
ag250_wrote 'the call named only in a trailing comment: guards.yml is written' commented-trailing present
ag250_ci_line commented-tab "    uses: ./other.yml$(printf '\t')# was $AG250_USES"
ag250_wrote 'the same, with a tab before the #: guards.yml is written' commented-tab present
ag250_ci_line commented-twice "## uses: $AG250_USES"
ag250_wrote 'the one call on a line commented with ##: guards.yml is written' commented-twice present
ag250_ci_line hash-in-word "  ag: {name: 'x#1', uses: $AG250_USES}"
ag250_wrote 'a call after a # inside a word: guards.yml is not written' hash-in-word absent
ag250_ci_line call-then-comment "    uses: $AG250_USES # the config check"
ag250_wrote 'a call with a comment after it: guards.yml is not written' call-then-comment absent
# YAML ends a line at a lone CR too, and a byte order mark is no part of the
# first line.
ag250_ci_line call-after-cr-comment "$(printf '# the check\r    uses: %s\r' "$AG250_USES")"
ag250_wrote 'a call after a comment, in a file with CR line endings: guards.yml is not written' call-after-cr-comment absent
ag250_ci_line commented-after-bom "$(printf '\xef\xbb\xbf')# uses: $AG250_USES"
ag250_wrote 'the one call commented out behind a byte order mark: guards.yml is written' commented-after-bom present
# The dots of the call's path are dots.
ag250_ci_line other-name "    uses: ${AG250_USES/config-check.yml/config-checkXyml}"
ag250_wrote 'a call of a file named config-checkXyml: guards.yml is written' other-name present
# Under a UTF-8 locale `.` stops at a byte that is not UTF-8. The first row shows
# the locale is there: where it is missing bash falls back to C, and the second
# would pass whatever the script did.
tok 'C.UTF-8 is there: sed, under it, stops at a byte that is not UTF-8' \
  '3' "$(printf 'a\xe9b\n' | LC_ALL=C.UTF-8 sed 's/a.*//' | wc -c | tr -d ' ')"
ag250_ci_line commented-latin1 "$(printf '# caf\xe9 uses: %s' "$AG250_USES")"
AG250_LOCALE=C.UTF-8 ag250_wrote 'the one call commented out before a byte that is not UTF-8, in a UTF-8 locale: guards.yml is written' \
  commented-latin1 present

for how in fail no-marketplace no-install; do
  ag250_repo "claude-$how"
  AG250_OUT=$(AG250_CLAUDE=$how ag250_run "claude-$how")
  tok "a claude that does \"$how\": it stops with exit 1" 'exit 1' "$(printf '%s' "$AG250_OUT" | tail -n 1)"
  tok "a claude that does \"$how\": no workflow is written" 'absent' \
    "$([ -e "$AG250/claude-$how/.github/workflows/guards.yml" ] && echo present || echo absent)"
done
tok 'a failing claude: it stops at the first command, naming it' \
  'plugin marketplace add bgunyel/agent-guards --scope project' "$(ag250_calls claude-fail)"
holds 'a claude that leaves the marketplace undeclared: it says so' \
  "$(AG250_CLAUDE=no-marketplace ag250_run claude-no-marketplace)" \
  'opt-in: stopped: claude exited 0 but .claude/settings.json does not declare the marketplace agent-guards from bgunyel/agent-guards'
holds 'a claude that leaves the plugin not enabled: it says so' \
  "$(AG250_CLAUDE=no-install ag250_run claude-no-install)" \
  'opt-in: stopped: claude exited 0 but .claude/settings.json does not enable agent-guards@agent-guards'

req AG-250.2
# Each refusal: exit 1, "refused", no call to claude, and no file changed.
ag250_refused() {  # ag250_refused <label> <name> <reason fragment> [subdir] [PATH]
  local label=$1 name=$2 why=$3 before out
  before=$(ag250_tree "$name")
  out=$(ag250_run "$name" "${4:-.}" "${5:-$AG250_STUB:$PATH}")
  tok "$label: exit 1" 'exit 1' "$(printf '%s' "$out" | tail -n 1)"
  holds "$label: it says why" "$out" "opt-in: refused: $why"
  tok "$label: no claude was run" '' "$(ag250_calls "$name")"
  tok "$label: no file changed" "$before" "$(ag250_tree "$name")"
}
ag250_repo sub
mkdir -p "$AG250/sub/below"
ag250_refused 'run from below the top folder' sub "run it from the repository's top folder, <repo>, not from <repo>/below" below
rm -rf -- "$AG250/plain"
mkdir -p "$AG250/plain"
ag250_refused 'run outside a git working tree' plain "<repo> is not inside a git working tree"
for tool in git jq claude; do
  ag250_repo "no-$tool"
  rm -rf -- "$AG250/farm-no-$tool"
  cp -a "$AG250_FARM" "$AG250/farm-no-$tool"
  rm -f "$AG250/farm-no-$tool/$tool"
  ag250_refused "$tool not on PATH" "no-$tool" "$tool is not on PATH" . "$AG250/farm-no-$tool"
done
tok 'the farm itself opts a repository in, so the refusals above are the missing tool' 'exit 0' \
  "$(ag250_repo farm-control; ag250_run farm-control . "$AG250_FARM" | tail -n 1)"
for bad in 'not-json:{' 'two-objects:{} {}' 'array:[]' 'worktree-string:{"worktree": "fresh"}'; do
  name=${bad%%:*}
  ag250_repo "settings-$name"
  mkdir -p "$AG250/settings-$name/.claude"
  printf '%s\n' "${bad#*:}" > "$AG250/settings-$name/.claude/settings.json"
  case "$name" in
    worktree-string) why='.claude/settings.json sets "worktree" to something that is not an object' ;;
    *)               why='.claude/settings.json is not one JSON object' ;;
  esac
  ag250_refused "settings.json that is $name" "settings-$name" "$why"
done
ag250_repo settings-link
mkdir -p "$AG250/settings-link/.claude"
echo '{}' > "$AG250/settings-link/real.json"
ln -s ../real.json "$AG250/settings-link/.claude/settings.json"
ag250_refused 'settings.json that is a symbolic link' settings-link '.claude/settings.json is a symbolic link'
ag250_repo workflow-dir
mkdir -p "$AG250/workflow-dir/.github/workflows/guards.yml"
touch "$AG250/workflow-dir/.github/workflows/guards.yml/keep"
ag250_refused 'guards.yml that is a directory' workflow-dir '.github/workflows/guards.yml is there and is not a regular file'

# What git ignores never reaches a commit, so the opt-in refuses it (AG-253).
ag250_ignored() {  # ag250_ignored <label> <name> <path> <source:line:pattern> -- refused, naming all of them
  ag250_refused "$1" "$2" "git ignores $3, so it would never reach a commit; the rule is $4 "
}
AG250_WF=.github/workflows/guards.yml
ag250_repo ignored-folder
printf '__pycache__/\n.claude/\n' > "$AG250/ignored-folder/.gitignore"
ag250_ignored 'an ignored .claude/' ignored-folder .claude/settings.json .gitignore:2:.claude/
holds 'an ignored .claude/: it says what to narrow the pattern to' "$(ag250_run ignored-folder)" \
  'from .claude/ to .claude/settings.local.json and .claude/worktrees/'
lacks 'an ignored .claude/: it does not suggest negating settings.json, which has no effect below that line' \
  "$(ag250_run ignored-folder)" '!.claude/settings.json'
ag250_repo ignored-negated
printf '.claude/\n!.claude/settings.json\n' > "$AG250/ignored-negated/.gitignore"
ag250_ignored 'an ignored .claude/ with settings.json negated below it, which has no effect' \
  ignored-negated .claude/settings.json .gitignore:1:.claude/
ag250_repo ignored-exclude
mkdir -p "$AG250/ignored-exclude/.git/info"
echo '.claude/' > "$AG250/ignored-exclude/.git/info/exclude"
ag250_ignored 'a pattern in .git/info/exclude' ignored-exclude .claude/settings.json .git/info/exclude:1:.claude/
lacks 'a pattern in .git/info/exclude: it does not name .gitignore' "$(ag250_run ignored-exclude)" .gitignore
ag250_repo ignored-workflow
echo 'guards.yml' > "$AG250/ignored-workflow/.gitignore"
ag250_ignored 'an ignored guards.yml that is not there' ignored-workflow "$AG250_WF" .gitignore:1:guards.yml
ag250_repo ignored-workflow-there
mkdir -p "$AG250/ignored-workflow-there/.github/workflows"
echo 'guards.yml' > "$AG250/ignored-workflow-there/.gitignore"
printf "$AG250_CALLER" > "$AG250/ignored-workflow-there/$AG250_WF"
ag250_ignored 'an ignored guards.yml that is there, untracked' \
  ignored-workflow-there "$AG250_WF" .gitignore:1:guards.yml
# A settings.json already on disk is in no commit either, which is how 0.2.2
# left an opt-in whose file was ignored (AG-256).
ag250_repo ignored-on-disk
mkdir -p "$AG250/ignored-on-disk/.claude"
echo '{}' > "$AG250/ignored-on-disk/.claude/settings.json"
echo '.claude/' > "$AG250/ignored-on-disk/.gitignore"
ag250_ignored 'an ignored .claude/ with an untracked settings.json already on disk' \
  ignored-on-disk .claude/settings.json .gitignore:1:.claude/
# A workflow that already makes the call answers for guards.yml, never for the
# settings file.
ag250_repo ignored-beside-caller
mkdir -p "$AG250/ignored-beside-caller/.github/workflows"
printf "$AG250_CALLER" > "$AG250/ignored-beside-caller/.github/workflows/ci.yml"
echo '.claude/' > "$AG250/ignored-beside-caller/.gitignore"
ag250_ignored 'an ignored .claude/ while another workflow calls config-check.yml' \
  ignored-beside-caller .claude/settings.json .gitignore:1:.claude/
ag250_ci_line ignored-commented-call "#    uses: $AG250_USES"
echo 'guards.yml' > "$AG250/ignored-commented-call/.gitignore"
ag250_ignored 'an ignored guards.yml, where the one call of config-check.yml is commented out' \
  ignored-commented-call "$AG250_WF" .gitignore:1:guards.yml

# `.claude` a symbolic link: git cannot be asked about a path beyond one, so
# what is asked about is what would be committed, the link and the file.
ag250_linked() {  # ag250_linked <name> <target> -- a repository whose .claude links to <target>, a folder made here
  ag250_repo "$1"
  mkdir -p "$AG250/$1/$2"
  ln -s "$2" "$AG250/$1/.claude"
}
ag250_linked link-ignored shared/claude
echo '/.claude' > "$AG250/link-ignored/.gitignore"
ag250_ignored 'a .claude link that is itself ignored' link-ignored .claude .gitignore:1:/.claude
ag250_linked link-target-ignored shared/claude
echo 'shared/' > "$AG250/link-target-ignored/.gitignore"
ag250_ignored 'a .claude link to an ignored folder' \
  link-target-ignored shared/claude/settings.json .gitignore:1:shared/
ag250_linked link-outside ../link-outside-target
ag250_refused 'a .claude link that leads outside the repository' link-outside \
  '.claude links to ../link-outside-target, which leaves the repository'

# git failing to tell, at each path it is asked about, and by statuses other
# than the 128 above: 0 and 1 are the only answers. The stand-in git fails
# check-ignore for one path, and is the real git for everything else. With
# AG250_GIT_FORM it fails only the query whose first option that is, so the
# second of the script's two is failed after the first has answered.
AG250_GIT="$AG250/git-stub"
mkdir -p "$AG250_GIT"
cat > "$AG250_GIT/git" <<EOF
#!/bin/bash
if [ "\$1" = check-ignore ] && [ "\${*: -1}" = "\$AG250_GIT_PATH" ] \\
   && case "\${AG250_GIT_FORM:-any}" in any|"\$2") true ;; *) false ;; esac; then
  echo "stand-in git: failing as told" >&2
  exit "\$AG250_GIT_STATUS"
fi
exec $(printf %q "$(command -v git)") "\$@"
EOF
chmod +x "$AG250_GIT/git"
ag250_untold() {  # ag250_untold <name> <path> <status> -- refused when check-ignore exits <status> for <path>
  AG250_GIT_PATH=$2 AG250_GIT_STATUS=$3 ag250_refused "git check-ignore exiting $3 for $2" "$1" \
    "git could not tell whether it ignores $2: stand-in git: failing as told" . "$AG250_GIT:$AG250_STUB:$PATH"
}
ag250_repo untold
for st in 2 129 255; do
  ag250_untold untold .claude/settings.json "$st"
done
ag250_untold untold "$AG250_WF" 129
ag250_linked untold-link shared/claude
ag250_untold untold-link .claude 129
ag250_untold untold-link shared/claude/settings.json 129
for path in .claude shared/claude/settings.json; do
  AG250_GIT_FORM=--no-index ag250_untold untold-link "$path" 128
done
tok 'the stand-in git, told to fail for no path, opts in, so the refusals above are the failure' 'exit 0' \
  "$(AG250_GIT_PATH=none AG250_GIT_STATUS=129 ag250_run untold . "$AG250_GIT:$AG250_STUB:$PATH" | tail -n 1)"

# And what it does not refuse: each of these opts in.
#
# WHAT A CLONE HAS IS THE RULE (AG-255), so each of them is then asked of a
# clone: everything is committed as `git add -A` commits it, and the original
# is moved away first, or an absolute link would still lead into it.
ag250_opts_in() {  # ag250_opts_in <label> <name>
  tok "$1: it opts in" 'exit 0' "$(ag250_run "$2" | tail -n 1)"
  tok "$1: both claude commands were run" "$AG250_CALLS" "$(ag250_calls "$2")"
}
ag250_clone() {  # ag250_clone <name> -- commit all of it, clone it to <name>.clone, move the original away
  local d="$AG250/$1"
  rm -rf -- "$d.clone" "$d.gone"
  ag250_isolated git -C "$d" add -A --no-warn-embedded-repo
  ag250_commit "$d"
  ag250_isolated git clone -q "$d" "$d.clone"
  mv -- "$d" "$d.gone"
}
ag250_clones() {  # ag250_clones <label> <name> -- it opts in, and a clone passes the settings rows
  ag250_opts_in "$1" "$2"
  ag250_clone "$2"
  tok "$1: a clone passes the settings rows" "$AG250_ROWS_OK" "$(ag250_rows "$AG250/$2.clone")"
}
ag250_repo ignored-neither
echo '.claude/worktrees/' > "$AG250/ignored-neither/.gitignore"
ag250_clones 'an ignore line that covers neither file' ignored-neither
ag250_repo ignored-star
printf '.claude/*\n!.claude/settings.json\n' > "$AG250/ignored-star/.gitignore"
ag250_clones 'an ignored .claude/* with settings.json negated below it' ignored-star
ag250_repo ignored-tracked
mkdir -p "$AG250/ignored-tracked/.claude"
echo '{}' > "$AG250/ignored-tracked/.claude/settings.json"
ag250_isolated git -C "$AG250/ignored-tracked" add .claude/settings.json
echo '.claude/' > "$AG250/ignored-tracked/.gitignore"
ag250_clones 'a tracked settings.json that an ignore line matches' ignored-tracked
ag250_repo ignored-tracked-workflow
mkdir -p "$AG250/ignored-tracked-workflow/.github/workflows"
printf "$AG250_CALLER" > "$AG250/ignored-tracked-workflow/$AG250_WF"
ag250_isolated git -C "$AG250/ignored-tracked-workflow" add "$AG250_WF"
echo 'guards.yml' > "$AG250/ignored-tracked-workflow/.gitignore"
ag250_clones 'a tracked guards.yml that an ignore line matches' ignored-tracked-workflow
ag250_linked link-tracked shared/claude
echo '{}' > "$AG250/link-tracked/shared/claude/settings.json"
ag250_isolated git -C "$AG250/link-tracked" add .claude shared/claude/settings.json
printf '/.claude\nshared/\n' > "$AG250/link-tracked/.gitignore"
ag250_clones 'a tracked .claude link to a tracked settings.json, both matched by ignore lines' link-tracked
for there in absent there; do
  ag250_repo "ignored-other-$there"
  mkdir -p "$AG250/ignored-other-$there/.github/workflows"
  echo 'guards.yml' > "$AG250/ignored-other-$there/.gitignore"
  printf "$AG250_CALLER" > "$AG250/ignored-other-$there/.github/workflows/ci.yml"
  [ "$there" = absent ] || printf "$AG250_CALLER" > "$AG250/ignored-other-$there/$AG250_WF"
  ag250_clones "an ignored guards.yml, $there, while another workflow calls config-check.yml" "ignored-other-$there"
done
ag250_linked link-inside shared/claude
ag250_clones 'a .claude link to a folder of the same repository' link-inside
tok 'a .claude link to a folder of the same repository: the settings are written in that folder' 'fresh' \
  "$(jq -r .worktree.baseRef "$AG250/link-inside.clone/shared/claude/settings.json")"

ag250_links() {  # ag250_links <name> <link> <target> [<link> <target>]... -- a repository holding a folder, shared, and these links
  local d="$AG250/$1"
  ag250_repo "$1"
  mkdir -p "$d/shared"
  shift
  while [ "$#" -gt 0 ]; do
    case "$1" in */*) mkdir -p "$d/${1%/*}" ;; esac
    ln -s -- "$2" "$d/$1"
    shift 2
  done
}
ag250_links clone-control .claude "$AG250/clone-control/shared"
cp "$AG250/fresh/.claude/settings.json" "$AG250/clone-control/shared/settings.json"
ag250_clone clone-control
tok 'the clone is asked with the original gone: an absolute link into it, committed by hand, leaves the clone without the settings' \
  'FAIL  .claude/settings.json is not there, so nothing enables the plugin' "$(ag250_rows "$AG250/clone-control.clone")"

ag250_repo clone-none
ag250_clones 'no .claude at all' clone-none
ag250_repo clone-folder
mkdir -p "$AG250/clone-folder/.claude"
ag250_clones 'a .claude that is an ordinary folder' clone-folder
ag250_links clone-link .claude shared
ag250_clones 'a .claude link to shared' clone-link
ag250_links clone-chain .claude mid mid ./last/ last shared
ag250_clones 'a chain of links that can all be committed' clone-chain
ag250_links clone-parent .claude dir/c dir real real/c ../shared
ag250_clones 'a chain through a linked parent folder, with a .. that stays inside the repository' clone-parent
ag250_links clone-top .claude .
ag250_clones 'a .claude link to the top folder itself' clone-top

# A git alias run in a linked worktree exports GIT_DIR, and git then calls any
# folder it is asked from the top one.
ag250_repo git-dir
mkdir "$AG250/git-dir/.claude"
GIT_DIR="$AG250/git-dir/.git" ag250_opts_in 'an ordinary .claude folder, with GIT_DIR exported' git-dir
# And git looks upward for the repository, which a ceiling ends, and so does a
# .claude that is its own mount. No mount can be made here, so a stand-in git
# fails as git does there, from any folder but the top one.
ag250_repo git-ceiling
mkdir "$AG250/git-ceiling/.claude"
GIT_CEILING_DIRECTORIES="$AG250/git-ceiling" \
  ag250_opts_in 'an ordinary .claude folder, with the top folder a ceiling' git-ceiling
# Under a trace git writes to stderr with the time in it, and with the
# repository kept elsewhere it has no top folder to name from any folder.
ag250_repo git-trace
mkdir "$AG250/git-trace/.claude"
GIT_TRACE=1 ag250_opts_in 'an ordinary .claude folder, with GIT_TRACE exported' git-trace
ag250_repo git-elsewhere
mkdir "$AG250/git-elsewhere/.claude"
mv "$AG250/git-elsewhere/.git" "$AG250/git-elsewhere.git"
GIT_DIR="$AG250/git-elsewhere.git" GIT_WORK_TREE="$AG250/git-elsewhere" \
  ag250_opts_in 'an ordinary .claude folder, with the repository kept outside the folder' git-elsewhere
AG250_MOUNT="$AG250/git-mount-stub"
mkdir -p "$AG250_MOUNT"
cat > "$AG250_MOUNT/git" <<EOF
#!/bin/bash
if [ "\$1" = -C ] && [ "\$2" != . ] && [ "\${GIT_DISCOVERY_ACROSS_FILESYSTEM:-0}" != 1 ]; then
  echo "fatal: not a git repository (or any parent up to mount point \$2)" >&2
  exit 128
fi
exec "$(command -v git)" "\$@"
EOF
chmod +x "$AG250_MOUNT/git"
ag250_repo git-mount
mkdir "$AG250/git-mount/.claude"
tok 'an ordinary .claude folder that is its own mount: it opts in' 'exit 0' \
  "$(ag250_run git-mount . "$AG250_MOUNT:$AG250_STUB:$PATH" | tail -n 1)"

# Every link on the way is one a commit has to hold.
ag250_links link-mid-ignored .claude mid mid shared
echo '/mid' > "$AG250/link-mid-ignored/.gitignore"
ag250_ignored 'an ignored link in the middle of a chain' link-mid-ignored mid .gitignore:1:/mid
ag250_links link-parent-ignored .claude dir/c dir real real/c ../shared
echo '/dir' > "$AG250/link-parent-ignored/.gitignore"
ag250_ignored 'an ignored link that is a parent folder in the target' link-parent-ignored dir .gitignore:1:/dir

# And one that leads to the same place in a clone: relative, and inside the
# repository at every step.
ag250_links link-absolute .claude "$AG250/link-absolute/shared"
ag250_refused 'an absolute .claude link to a folder of the repository' link-absolute \
  '.claude links to the absolute path <repo>/shared, '
ag250_links link-absolute-later .claude mid mid "$AG250/link-absolute-later/shared"
ag250_refused 'an absolute link further along the chain' link-absolute-later \
  'mid links to the absolute path <repo>/shared, '
ag250_links link-back .claude ../link-back/shared
ag250_refused 'a relative .claude link that leaves the repository and comes back' link-back \
  '.claude links to ../link-back/shared, which leaves the repository'
ag250_links link-back-later .claude dir/mid dir/mid ../../link-back-later/shared
ag250_refused 'a relative link further along that leaves the repository and comes back' link-back-later \
  'dir/mid links to ../../link-back-later/shared, which leaves the repository'
ag250_links link-dangling .claude nothere
ag250_refused 'a dangling .claude link' link-dangling '.claude links to nothere, and nothere is not a folder'
ag250_links link-dangling-up .claude nothere/../shared
ag250_refused 'a link through a folder that is not there and back out of it' link-dangling-up \
  '.claude links to nothere/../shared, and nothere is not a folder'
ag250_repo not-a-folder
echo '{}' > "$AG250/not-a-folder/.claude"
ag250_refused 'a .claude that is a file' not-a-folder '.claude is not a folder'
ag250_links link-loop .claude mid mid .claude
ag250_refused 'a loop of links' link-loop '.claude leads through more than 40 symbolic links'
for path in 40 41; do
  ag250_links "link-$path" .claude l2 "l$path" shared
  for ((i = 2; i < path; i++)); do ln -s "l$((i + 1))" "$AG250/link-$path/l$i"; done
done
ag250_clones 'a chain of 40 links, the most Linux follows' link-40
ag250_refused 'a chain of 41 links' link-41 '.claude leads through more than 40 symbolic links'

# A NAME IS A NAME, NEVER A PATTERN. git reads a path it is given as a pathspec,
# where `:x` is x and s[a] matches sa, so each of these holds the other path
# too, in the state that would give the wrong answer.
ag250_links name-colon .claude :x/c :x/c/keep ../../shared
echo '/:x/' > "$AG250/name-colon/.gitignore"
ag250_ignored 'a link into an ignored folder named :x' name-colon :x/c/settings.json .gitignore:1:/:x/
ag250_links name-glob .claude 's[a]/c' 's[a]/c/keep' ../../shared
mkdir -p "$AG250/name-glob/sa/c"
echo '{}' > "$AG250/name-glob/sa/c/settings.json"
ag250_isolated git -C "$AG250/name-glob" add sa
echo 's\[a\]/' > "$AG250/name-glob/.gitignore"
ag250_ignored 'a link into an ignored folder named s[a], with sa/c/settings.json tracked' \
  name-glob 's[a]/c/settings.json' '.gitignore:1:s\[a\]/'
ag250_links name-glob-link .claude 's[a]' 's[a]' shared sa shared
ag250_isolated git -C "$AG250/name-glob-link" add sa
echo 's\[a\]' > "$AG250/name-glob-link/.gitignore"
ag250_ignored 'an ignored link named s[a], with a link sa tracked beside it' \
  name-glob-link 's[a]' '.gitignore:1:s\[a\]'
ag250_links name-colon-link .claude :x :x shared x shared
ag250_isolated git -C "$AG250/name-colon-link" add x
echo '/:x' > "$AG250/name-colon-link/.gitignore"
ag250_ignored 'an ignored link named :x, with a link x tracked beside it' name-colon-link :x .gitignore:1:/:x
ag250_links name-free .claude 's[a]/c' 's[a]/c/keep' ../../shared
ag250_clones 'a link into a folder named s[a] that is not ignored' name-free
ag250_links name-free-colon .claude :x :x shared x shared
echo '/x' > "$AG250/name-free-colon/.gitignore"
ag250_clones 'a link named :x that is not ignored, with x ignored beside it' name-free-colon

# Tracked is an entry at exactly the path: one below the link's name is of the
# folder the link replaced.
ag250_repo index-below
mkdir -p "$AG250/index-below/.claude"
echo '{}' > "$AG250/index-below/.claude/settings.json"
ag250_isolated git -C "$AG250/index-below" add .claude/settings.json
mv "$AG250/index-below/.claude" "$AG250/index-below/shared"
ln -s shared "$AG250/index-below/.claude"
echo '/.claude' > "$AG250/index-below/.gitignore"
ag250_ignored 'an ignored .claude link where the index still holds .claude/settings.json' \
  index-below .claude .gitignore:1:/.claude
rm "$AG250/index-below/.gitignore"
ag250_clones 'the same link, not ignored' index-below
# And an entry a merge left in conflict is one, though it is at no stage 0.
ag250_links unmerged .claude shared
ag250_isolated git -C "$AG250/unmerged" add .claude
AG250_BLOB=$(ag250_isolated git -C "$AG250/unmerged" rev-parse :0:.claude)
ag250_isolated git -C "$AG250/unmerged" rm -q --cached .claude
printf '120000 %s 2\t.claude\n120000 %s 3\t.claude\n' "$AG250_BLOB" "$AG250_BLOB" \
  | ag250_isolated git -C "$AG250/unmerged" update-index --index-info
echo '/.claude' > "$AG250/unmerged/.gitignore"
ag250_clones 'a .claude link in conflict that an ignore line matches' unmerged
ag250_links tracked-chain .claude mid mid shared
echo '{}' > "$AG250/tracked-chain/shared/settings.json"
ag250_isolated git -C "$AG250/tracked-chain" add -A
printf '/.claude\n/mid\nshared/\n' > "$AG250/tracked-chain/.gitignore"
ag250_clones 'a chain of tracked links to a tracked settings.json, all matched by ignore lines' tracked-chain

# THE FOLDER IS THIS REPOSITORY'S OWN: what is written into another one's, or
# into .git, is in no commit made here.
ag250_foreign() {  # ag250_foreign <label> <name> <folder> [<reason>] -- refused, naming the folder
  ag250_refused "$1" "$2" "$3 is not in this repository's own working tree${4:+ ($4)}"
}
ag250_links nested-target .claude nested/c
ag250_repo nested-target/nested
mkdir "$AG250/nested-target/nested/c"
ag250_foreign 'a link into an untracked nested repository' nested-target nested/c 'it is in <repo>/nested'
ag250_repo nested-itself
ag250_repo nested-itself/.claude
GIT_DIR="$AG250/nested-itself/.git" GIT_WORK_TREE="$AG250/nested-itself" \
  ag250_foreign 'the same, with GIT_DIR and GIT_WORK_TREE exported' nested-itself .claude 'it is in <repo>/.claude'
ag250_foreign 'a .claude that is an untracked nested repository' nested-itself .claude 'it is in <repo>/.claude'
ag250_links nested-link .claude nested/out
ag250_repo nested-link/nested
ln -s ../shared "$AG250/nested-link/nested/out"
ag250_foreign 'a link kept in a nested repository, leading back out of it' nested-link nested 'it is in <repo>/nested'
ag250_links in-git .claude .git/c
mkdir "$AG250/in-git/.git/c"
ag250_foreign 'a link to a folder inside .git' in-git .git/c 'fatal: this operation must be run in a work tree'
tok 'a link to a folder inside .git: nothing was written there' '' "$(ls -A "$AG250/in-git/.git/c")"
ag250_submodule() {  # ag250_submodule <name> <path> -- a repository with a submodule there, holding a folder c
  ag250_repo "$1"
  ag250_isolated git -C "$AG250/$1" -c protocol.file.allow=always submodule --quiet add "$AG250/submodule-source" "$2"
}
ag250_repo submodule-source
mkdir "$AG250/submodule-source/c"
touch "$AG250/submodule-source/c/keep"
ag250_isolated git -C "$AG250/submodule-source" add -A
ag250_commit "$AG250/submodule-source"
ag250_submodule submodule-target sub
ln -s sub/c "$AG250/submodule-target/.claude"
ag250_foreign 'a link into a submodule' submodule-target sub/c 'it is in <repo>/sub'
ag250_submodule submodule-itself .claude
ag250_foreign 'a .claude that is a submodule' submodule-itself .claude 'it is in <repo>/.claude'
# Not initialised, a submodule is an empty folder with no repository in it, and
# only check-ignore's first query knows it for one.
ag250_submodule submodule-empty sub
rm -rf "$AG250/submodule-empty/sub"
mkdir "$AG250/submodule-empty/sub"
ln -s sub "$AG250/submodule-empty/.claude"
ag250_refused 'a link to a submodule that is not initialised' submodule-empty \
  "git could not tell whether it ignores sub/settings.json: fatal: Pathspec 'sub/settings.json' is in submodule 'sub'"

# A target may step into a folder and back out with `..`, and that folder has
# to be in the clone too: git keeps no folder it commits nothing in.
ag250_links through-empty .claude empty/../shared
mkdir "$AG250/through-empty/empty"
ag250_refused 'a link through an empty folder and back out of it' through-empty \
  '.claude links to empty/../shared, which goes through empty, and git would commit nothing in that folder'
ag250_links through-deleted .claude gone/../shared gone/keep ../shared
ag250_isolated git -C "$AG250/through-deleted" add gone
rm "$AG250/through-deleted/gone/keep"
ag250_refused 'a link through a folder whose one tracked file is deleted' through-deleted \
  '.claude links to gone/../shared, which goes through gone, and git would commit nothing in that folder'
# Nor is a tracked file still there because its name is: a folder took it.
ag250_links through-retyped .claude was/../shared was/file ../shared
ag250_isolated git -C "$AG250/through-retyped" add was
rm "$AG250/through-retyped/was/file"
mkdir "$AG250/through-retyped/was/file"
ag250_refused 'a link through a folder whose one tracked file is now an empty folder' through-retyped \
  '.claude links to was/../shared, which goes through was, and git would commit nothing in that folder'
ag250_links through-was-file .claude was/../shared
echo x > "$AG250/through-was-file/was"
ag250_isolated git -C "$AG250/through-was-file" add was
rm "$AG250/through-was-file/was"
mkdir "$AG250/through-was-file/was"
ag250_refused 'a link through an empty folder that was a tracked file' through-was-file \
  '.claude links to was/../shared, which goes through was, and git would commit nothing in that folder'
# Nor because the disk has something at its path: a link took a parent's place,
# and git follows none.
ag250_links through-parent .claude was/../shared was/sub/file ../../shared other/file ../shared
ag250_isolated git -C "$AG250/through-parent" add was
rm -r "$AG250/through-parent/was/sub"
ln -s ../other "$AG250/through-parent/was/sub"
printf '/was/sub\n/other\n' > "$AG250/through-parent/.gitignore"
ag250_refused 'a link through a folder where an ignored link replaced the parent of the one tracked file' through-parent \
  '.claude links to was/../shared, which goes through was, and git would commit nothing in that folder'
ag250_submodule through-parent-submodule was/sub/m
mkdir -p "$AG250/through-parent-submodule/other/m" "$AG250/through-parent-submodule/shared"
rm -rf "$AG250/through-parent-submodule/was/sub"
ln -s ../other "$AG250/through-parent-submodule/was/sub"
ln -s was/../shared "$AG250/through-parent-submodule/.claude"
printf '/was/sub\n/other\n' > "$AG250/through-parent-submodule/.gitignore"
ag250_refused 'the same, where a submodule was' through-parent-submodule \
  '.claude links to was/../shared, which goes through was, and git would commit nothing in that folder'
# And a submodule set to be ignored in a diff is dropped like any other.
ag250_submodule through-submodule-gone was/m
ag250_isolated git -C "$AG250/through-submodule-gone" config submodule.was/m.ignore all
rm -rf "$AG250/through-submodule-gone/was/m"
mkdir "$AG250/through-submodule-gone/shared"
ln -s was/../shared "$AG250/through-submodule-gone/.claude"
ag250_refused 'a link through a folder whose one submodule is deleted, and set to be ignored' through-submodule-gone \
  '.claude links to was/../shared, which goes through was, and git would commit nothing in that folder'
# An entry in conflict is dropped like any other when its file is gone, with a
# stage 2 or without one, and is one entry when it is there.
for there in 13 123 kept; do
  ag250_links "through-conflict-$there" .claude was/../shared was/file ../shared
  AG250_BLOB=$(readlink -n "$AG250/through-conflict-$there/was/file" \
    | ag250_isolated git -C "$AG250/through-conflict-$there" hash-object -w --stdin)
  for ((i = 1; i < 4; i++)); do
    case "$there$i" in 132) continue ;; esac
    printf '120000 %s %s\twas/file\n' "$AG250_BLOB" "$i"
  done | ag250_isolated git -C "$AG250/through-conflict-$there" update-index --index-info
  [ "$there" = kept ] || rm "$AG250/through-conflict-$there/was/file"
done
ag250_refused 'a link through a folder whose one file is deleted, in a conflict with no stage 2' through-conflict-13 \
  '.claude links to was/../shared, which goes through was, and git would commit nothing in that folder'
ag250_refused 'the same, with every stage' through-conflict-123 \
  '.claude links to was/../shared, which goes through was, and git would commit nothing in that folder'
ag250_clones 'a link through a folder whose one file is in conflict and there' through-conflict-kept
ln -s ../shared "$AG250/through-conflict-123/was/other"
ag250_isolated git -C "$AG250/through-conflict-123" add was/other
ag250_clones 'the deleted one, in conflict, beside a tracked file that is there' through-conflict-123
# A file git was told not to look for stays in every commit, on disk or not. A
# sparse checkout leaves its files so.
for path in skip-worktree assume-unchanged; do
  ag250_links "through-$path" .claude was/../shared was/file ../shared
  ag250_isolated git -C "$AG250/through-$path" add was
  ag250_isolated git -C "$AG250/through-$path" update-index "--$path" was/file
  rm "$AG250/through-$path/was/file"
  ag250_clones "a link through a folder whose one file is not on disk, under --$path" "through-$path"
done
# And git failing to say what it would drop is not a yes.
ag250_links through-untold .claude kept/../shared kept/file ../shared
ag250_isolated git -C "$AG250/through-untold" add kept
AG250_DIFF="$AG250/git-diff-stub"
mkdir -p "$AG250_DIFF"
printf '#!/bin/bash\ncase " $* " in *" diff-files "*) exit 128 ;; esac\nexec "%s" "$@"\n' "$(command -v git)" > "$AG250_DIFF/git"
chmod +x "$AG250_DIFF/git"
tok 'a link through a folder, where git diff-files fails: it is refused' 'exit 1' \
  "$(ag250_run through-untold . "$AG250_DIFF:$AG250_STUB:$PATH" | tail -n 1)"
ag250_clones 'the same link, where it answers' through-untold
# A repository of its own is held as one entry, once it has a commit to name.
ag250_links through-unborn .claude nested/../shared
ag250_isolated git init -q "$AG250/through-unborn/nested"
ag250_refused 'a link through a nested repository with no commit' through-unborn \
  '.claude links to nested/../shared, which goes through nested, and git would commit nothing in that folder'
ag250_links through-unborn-below .claude a/../shared
ag250_isolated git init -q "$AG250/through-unborn-below/a/nested"
ag250_refused 'a link through a folder that holds only such a repository' through-unborn-below \
  '.claude links to a/../shared, which goes through a, and git would commit nothing in that folder'
GIT_DIR="$AG250/through-unborn/.git" \
  ag250_refused 'the same nested repository, with GIT_DIR exported' through-unborn \
  '.claude links to nested/../shared, which goes through nested, and git would commit nothing in that folder'
ag250_links through-nested .claude nested/../shared
ag250_repo through-nested/nested
ag250_clones 'a link through a nested repository that has a commit' through-nested
ag250_links through-was-nested .claude nested/../shared
echo x > "$AG250/through-was-nested/nested"
ag250_isolated git -C "$AG250/through-was-nested" add nested
rm "$AG250/through-was-nested/nested"
ag250_repo through-was-nested/nested
ag250_clones 'the same, where a tracked file was' through-was-nested
ag250_links through-nested-inside .claude nested/c/../../shared
ag250_repo through-nested-inside/nested
mkdir "$AG250/through-nested-inside/nested/c"
touch "$AG250/through-nested-inside/nested/c/keep"
ag250_refused 'a link through a folder inside that repository' through-nested-inside \
  '.claude links to nested/c/../../shared, which goes through nested/c, and git would commit nothing in that folder'
ag250_submodule through-submodule sub
mkdir "$AG250/through-submodule/shared"
ln -s sub/../shared "$AG250/through-submodule/.claude"
ag250_clones 'a link through a submodule' through-submodule
ag250_submodule through-submodule-empty sub
rm -rf "$AG250/through-submodule-empty/sub"
mkdir "$AG250/through-submodule-empty/sub" "$AG250/through-submodule-empty/shared"
ln -s sub/../shared "$AG250/through-submodule-empty/.claude"
ag250_clones 'a link through a submodule that is not initialised' through-submodule-empty
# The folder's name is a name here too: s* holds nothing, and neither does :x.
ag250_links through-glob .claude 's*/../shared' sb/keep ../shared
mkdir "$AG250/through-glob/s*"
ag250_isolated git -C "$AG250/through-glob" add sb
ag250_refused 'a link through an empty folder named s*, with sb/keep tracked' through-glob \
  '.claude links to s*/../shared, which goes through s*, and git would commit nothing in that folder'
ag250_links through-glob-untracked .claude 's*/../shared' sb/keep ../shared
mkdir "$AG250/through-glob-untracked/s*"
ag250_refused 'the same, with sb/keep untracked' through-glob-untracked \
  '.claude links to s*/../shared, which goes through s*, and git would commit nothing in that folder'
ag250_links through-glob-deleted .claude 's*/../shared' 's*/keep' ../shared sb/gone ../shared
ag250_isolated git -C "$AG250/through-glob-deleted" add 's*'
rm "$AG250/through-glob-deleted/sb/gone"
ag250_clones 'a link through a folder named s* that holds a tracked file, with a deleted sb/gone' through-glob-deleted
ag250_links through-colon .claude ':x/../shared' x/keep ../shared
mkdir "$AG250/through-colon/:x"
ag250_isolated git -C "$AG250/through-colon" add x
ag250_refused 'a link through an empty folder named :x, with x/keep tracked' through-colon \
  '.claude links to :x/../shared, which goes through :x, and git would commit nothing in that folder'
ag250_links through-ignored .claude build/../shared build/keep ../shared
echo 'build/' > "$AG250/through-ignored/.gitignore"
ag250_ignored 'a link through an ignored folder and back out of it' through-ignored build .gitignore:1:build/
ag250_links through-kept .claude 'k[e]pt/../shared' 'k[e]pt/keep' ../shared
ag250_clones 'a link through a folder git commits something in' through-kept
ag250_links through-dangling .claude kept/../shared kept/link nothere
ag250_clones 'a link through a folder that holds only a dangling link' through-dangling
ag250_links through-tracked .claude build/../shared build/keep ../shared
ag250_isolated git -C "$AG250/through-tracked" add build
echo 'build/' > "$AG250/through-tracked/.gitignore"
ag250_clones 'a link through an ignored folder whose file is tracked' through-tracked
ag250_links through-itself .claude shared/../shared
ag250_clones 'a link through the folder the settings are written in' through-itself
ag250_links through-workflows .claude .github/workflows/../../shared
mkdir -p "$AG250/through-workflows/.github/workflows"
ag250_clones 'a link through the folder the workflow is written in' through-workflows
# Where another workflow makes the call, guards.yml is not written, and does not
# keep the folder: an ignored caller leaves nothing there to commit.
ag250_links through-caller .claude .github/workflows/../../shared
mkdir -p "$AG250/through-caller/.github/workflows"
printf "$AG250_CALLER" > "$AG250/through-caller/.github/workflows/ci.yml"
echo 'ci.yml' > "$AG250/through-caller/.gitignore"
ag250_refused 'a link through the workflows folder, where the one workflow is ignored and guards.yml is not written' \
  through-caller '.claude links to .github/workflows/../../shared, which goes through .github/workflows, and git would commit nothing in that folder'
ag250_links through-git .claude .git/../shared
ag250_clones 'a link through .git, which every clone has' through-git

# The isolation itself, asked of each place git reads a developer's ignore
# lines from. The control shows the line is read there when nothing isolates.
ag250_developer() {  # ag250_developer <xdg|global|system> <command>... -- run it as a developer whose .claude/ line is there
  local side=$1 home="$AG250/developer" none="$AG250/no-config"
  shift
  case "$side" in
    xdg)    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$home" "$@" ;;
    global) GIT_CONFIG_GLOBAL="$home/config" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$none" "$@" ;;
    system) GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=0 GIT_CONFIG_SYSTEM="$home/config" XDG_CONFIG_HOME="$none" "$@" ;;
  esac
}
mkdir -p "$AG250/developer/git"
echo '.claude/' > "$AG250/developer/git/ignore"
printf '[core]\n\texcludesFile = %s\n' "$AG250/developer/git/ignore" > "$AG250/developer/config"
for side in xdg global system; do
  ag250_repo "developer-$side"
  tok "a developer's own .claude/ line, $side: git reads it when nothing isolates the fixture" '0' \
    "$(ag250_developer "$side" git -C "$AG250/developer-$side" check-ignore -q .claude/settings.json; echo $?)"
  tok "a developer's own .claude/ line, $side: it does not reach a fixture" 'exit 0' \
    "$(ag250_developer "$side" ag250_run "developer-$side" | tail -n 1)"
done
ag250_repo argument
tok 'an argument: usage, exit 2' 'exit 2' \
  "$(cd "$AG250/argument" && AG250_LOG=/dev/null PATH="$AG250_STUB:$PATH" bash "$HOOKS/tools/opt-in.sh" . >/dev/null 2>&1; echo "exit $?")"

# GITHUB RUNS NO WORKFLOW THROUGH A LINKED FOLDER, on `push` or `pull_request`
# (AG-257), so neither folder of the path may be one.
ag250_linked_folder() {  # ag250_linked_folder <label> <name> <folder> -- refused, naming the linked folder
  ag250_refused "$1" "$2" "$3 is a symbolic link, and GitHub does not run workflows through a link"
}
ag250_links gh-workflows-caller .github/workflows ../shared
printf "$AG250_CALLER" > "$AG250/gh-workflows-caller/shared/ci.yml"
ag250_linked_folder 'a linked .github/workflows whose workflow calls config-check.yml' \
  gh-workflows-caller .github/workflows
ag250_links gh-github-caller .github shared
mkdir "$AG250/gh-github-caller/shared/workflows"
printf "$AG250_CALLER" > "$AG250/gh-github-caller/shared/workflows/ci.yml"
ag250_linked_folder 'a linked .github whose workflow calls config-check.yml' gh-github-caller .github
# And with no other caller, wherever the link leads.
for how in 'empty:../shared:shared' 'dangling:../nothere:nothere'; do
  IFS=: read -r name target bare <<< "$how"
  ag250_links "gh-workflows-$name" .github/workflows "$target"
  ag250_linked_folder "a linked .github/workflows, $name, with no other caller" \
    "gh-workflows-$name" .github/workflows
  ag250_links "gh-github-$name" .github "$bare"
  ag250_linked_folder "a linked .github, $name, with no other caller" "gh-github-$name" .github
done
# To a file, and by an absolute path. The absolute one has a caller behind it:
# without one, git's own refusal would still give exit 1.
ag250_links gh-github-tofile .github shared/notes
: > "$AG250/gh-github-tofile/shared/notes"
ag250_linked_folder 'a linked .github that leads to a file' gh-github-tofile .github
ag250_links gh-github-absolute .github "$AG250/gh-github-elsewhere"
mkdir -p "$AG250/gh-github-elsewhere/workflows"
printf "$AG250_CALLER" > "$AG250/gh-github-elsewhere/workflows/ci.yml"
ag250_linked_folder 'an absolute .github link whose workflow calls config-check.yml' \
  gh-github-absolute .github
# Anything else that is not a folder is refused as one, before claude is run. A
# committed link that git checks out with core.symlinks=false is such a file.
ag250_repo gh-github-file
echo ../shared > "$AG250/gh-github-file/.github"
ag250_refused 'a .github that is a file' gh-github-file '.github is there and is not a folder'
ag250_repo gh-workflows-file
mkdir "$AG250/gh-workflows-file/.github"
echo ../shared > "$AG250/gh-workflows-file/.github/workflows"
ag250_refused 'a .github/workflows that is a file' gh-workflows-file '.github/workflows is there and is not a folder'
# A real .github without workflows is not refused.
ag250_repo gh-no-workflows
mkdir "$AG250/gh-no-workflows/.github"
ag250_wrote 'a .github folder without workflows: guards.yml is written' gh-no-workflows present

# NOR DOES GITHUB RUN A WORKFLOW FILE THAT IS A LINK, so one is no caller. What
# it leads to makes the call, so only the link keeps it from counting.
ag250_linked_file() {  # ag250_linked_file <name> [<extension>] -- a repository whose .github/workflows/aa.<extension> links to a caller
  ag250_links "$1" ".github/workflows/aa.${2:-yml}" ../../shared/ci.yml
  printf "$AG250_CALLER" > "$AG250/$1/shared/ci.yml"
}
req AG-250.1
for ext in yml yaml; do
  ag250_linked_file "gh-file-$ext" "$ext"
  ag250_wrote "a linked .$ext file as the only caller: guards.yml is written" "gh-file-$ext" present
done
# Whatever it links to: a file beside it, inside .github, and an absolute path.
ag250_links gh-file-inside .github/workflows/aa.yml caller.txt
printf "$AG250_CALLER" > "$AG250/gh-file-inside/.github/workflows/caller.txt"
ag250_wrote 'a linked file that leads inside .github, as the only caller: guards.yml is written' \
  gh-file-inside present
ag250_links gh-file-absolute .github/workflows/aa.yml "$AG250/gh-file-elsewhere.yml"
printf "$AG250_CALLER" > "$AG250/gh-file-elsewhere.yml"
ag250_wrote 'an absolute linked file as the only caller: guards.yml is written' gh-file-absolute present
# A real caller beside it still counts. The link's name sorts first, so it would
# be the one named if it counted.
ag250_linked_file gh-file-beside
printf "$AG250_CALLER" > "$AG250/gh-file-beside/.github/workflows/ci.yml"
AG250_OUT=$(ag250_run gh-file-beside)
tok 'a linked file beside a regular caller: guards.yml is not written' 'absent' \
  "$([ -e "$AG250/gh-file-beside/.github/workflows/guards.yml" ] && echo present || echo absent)"
tok 'and the message names the regular file' \
  'opt-in: .github/workflows/ci.yml already calls config-check.yml, so .github/workflows/guards.yml was not written' \
  "$(printf '%s' "$AG250_OUT" | grep 'already calls')"
req AG-250.2
ag250_linked_file gh-file-ignored
echo 'guards.yml' > "$AG250/gh-file-ignored/.gitignore"
ag250_ignored 'an ignored guards.yml, where the one caller is a linked file' \
  gh-file-ignored "$AG250_WF" .gitignore:1:guards.yml

req AG-250.3
tok 'AG_VERSION is plugin.json'"'"'s version' \
  "$(jq -r .version "$SUITE_DIR/../.claude-plugin/plugin.json")" "$AG250_PIN"
sourced_to_end
