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
  workflow written. A second run changes no file and says that nothing
  changed. A `claude` that exits non-zero, or exits 0 with the
  marketplace not declared or the plugin not enabled, stops it with exit 1
  and no workflow written. It writes no `.claude/agent-guards.json`.
- from: AG-250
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
  something that is not an object; and when `.github/workflows/guards.yml`
  is there and is not a regular file. Given an argument, it exits 2.
- from: AG-250
- kind: defect-permitting
- status: active
- direction: static: it drives opt-in.sh in fixture repositories and reads
  its status, the stand-in's log and the files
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

ag250_repo() {  # ag250_repo <name> -- a fresh git repository with one commit
  local d="$AG250/$1"
  rm -rf -- "$d"
  mkdir -p "$d"
  git -C "$d" init -q -b main
  git -C "$d" -c user.name=fixture -c user.email=fixture@example.invalid \
    commit -q --allow-empty -m fixture
}
# ag250_run <name> [subdir] [PATH] -- run the script there: its output with the
# fixture path taken out, then `exit <status>`. AG250_LOG is the repository's
# own log, emptied first.
ag250_run() {
  local d="$AG250/$1" out st
  : > "$AG250/$1.log"
  out=$(cd "$d/${2:-.}" && AG250_LOG="$AG250/$1.log" PATH="${3:-$AG250_STUB:$PATH}" \
          bash "$HOOKS/tools/opt-in.sh" 2>&1 < /dev/null); st=$?
  printf '%s\nexit %s' "${out//"$d"/<repo>}" "$st"
}
ag250_tree() {  # ag250_tree <name> -- every file outside .git, with its checksum
  ( cd "$AG250/$1" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | xargs -r cksum )
}
ag250_calls() {  # ag250_calls <name> -- the stand-in's log, one call a line joined by |
  paste -sd '|' - < "$AG250/$1.log"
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
  "ok    settings.json declares the marketplace agent-guards, from GitHub, bgunyel/agent-guards|ok    settings.json enables agent-guards@agent-guards|ok    settings.json sets worktree.baseRef to \"fresh\"" \
  "$(bash "$HOOKS/tools/check-config.sh" "$AG250/fresh" 2>&1 | grep '^[a-zF]* *settings\.json' | paste -sd '|' -)"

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

ag250_repo other
mkdir -p "$AG250/other/.github/workflows"
printf 'jobs:\n  ag:\n    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.2.0\n' \
  > "$AG250/other/.github/workflows/ci.yaml"
AG250_OUT=$(ag250_run other)
tok 'another workflow calling config-check.yml: guards.yml is not written' 'absent' \
  "$([ -e "$AG250/other/.github/workflows/guards.yml" ] && echo present || echo absent)"
tok 'and it names that workflow' \
  'opt-in: .github/workflows/ci.yaml already calls config-check.yml, so .github/workflows/guards.yml was not written' \
  "$(printf '%s' "$AG250_OUT" | grep 'already calls')"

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
ag250_repo argument
tok 'an argument: usage, exit 2' 'exit 2' \
  "$(cd "$AG250/argument" && AG250_LOG=/dev/null PATH="$AG250_STUB:$PATH" bash "$HOOKS/tools/opt-in.sh" . >/dev/null 2>&1; echo "exit $?")"

req AG-250.3
tok 'AG_VERSION is plugin.json'"'"'s version' \
  "$(jq -r .version "$SUITE_DIR/../.claude-plugin/plugin.json")" "$AG250_PIN"
sourced_to_end
