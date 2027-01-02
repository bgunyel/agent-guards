#!/bin/bash
# THE ISSUE FILE OF AG-284: in an agent's session, a `gh` command whose title or
# text holds any part of an .env value is refused, and so is switching off or
# changing the git hook of AG-282.
#
# WHAT IS DRIVEN is the three hooks as processes, each on a tool call as Claude
# Code hands it one, in a made-up computer under the fixtures: a home folder of
# its own, where the installer of AG-282 has run over two repositories. Beside
# it stand computers where it never ran, or was broken afterwards.
#
# NOTHING HERE READS OR CHANGES THE REAL HOME FOLDER OR GIT CONFIGURATION. Every
# hook runs under `env -i` with a made-up home. The .env files hold made-up
# values and reserved names only, and no command here is run: a hook reads it.

section "=== issue AG-284: no .env value leaves in a gh text, and the git hook stays on ==="

needs SETTINGS

AG284="$FIXTURES/ag284"
mkdir -p "$AG284"
AG284_PATH=$PATH
AG284_HOME=
AG284_CWD=
AG284_HOOKS=$HOOKS
AG284_OUT=
AG284_ST=
AG284_BROKEN=
# Every value and part of one that no output may hold.
AG284_SECRETS=(tok-made-up-4f7a9c21 Pw-Made-Up-8f3k2 db.example.invalid app_user_q7 orders_q7
  cache.other.example.invalid outside.example.invalid)
V=db.example.invalid

ag284_env() {  # ag284_env <command>...
  env -i HOME="$AG284_HOME" PATH="$AG284_PATH" LC_ALL=C.UTF-8 GIT_CONFIG_NOSYSTEM=1 "$@"
}
# A made-up computer: a home folder, `src` in it holding the repositories.
ag284_machine() {  # ag284_machine <name> -- becomes the current computer
  AG284_HOME="$AG284/$1/home"
  rm -rf -- "$AG284/$1"
  mkdir -p "$AG284_HOME/src/app/sub" "$AG284_HOME/src/other"
  ag284_env git config --global user.name fixture
  ag284_env git config --global user.email fixture@example.invalid
  local repo
  for repo in app other; do
    ag284_env git -C "$AG284_HOME/src/$repo" init -q || AG284_BROKEN="$AG284_BROKEN|repo $repo"
  done
  printf '%s\n' 'API_TOKEN=tok-made-up-4f7a9c21' \
    'DB_URL=postgres://app_user_q7:Pw-Made-Up-8f3k2@db.example.invalid:5432/orders_q7' \
    'PUBLIC_HOST=public.example.invalid' > "$AG284_HOME/src/app/.env"
  printf 'OTHER_HOST=cache.other.example.invalid\n' > "$AG284_HOME/src/other/.env"
  printf 'line one\nsee %s\n' "$V" > "$AG284_HOME/src/app/dirty.md"
  printf 'nothing of note\n' > "$AG284_HOME/src/app/clean.md"
  printf 'nothing of note\n' > "$AG284_HOME/src/app/sub/clean.md"
  printf '{"body": "see %s"}\n' "$V" > "$AG284_HOME/src/app/dirty.json"
  AG284_CWD="$AG284_HOME/src/app"
}
ag284_install() {  # the installer of AG-282, over `src`, with the exceptions of this computer
  ag284_env python3 "$HOOKS/env-guard/install.py" --folder "$AG284_HOME/src" --apply >/dev/null 2>&1 \
    || AG284_BROKEN="$AG284_BROKEN|install $AG284_HOME"
  local settings="$AG284_HOME/.agent-guards/settings.json"
  jq '.except_values = ["public.example.invalid", "public"]' "$settings" > "$settings.new" \
    && mv "$settings.new" "$settings" || AG284_BROKEN="$AG284_BROKEN|exceptions $AG284_HOME"
}
# ag284_hook <hook> <command> -- the Bash tool call, at AG284_CWD
ag284_hook() {
  local hook=$AG284_HOOKS/$1
  AG284_OUT=$(printf '%s' "$2" | jq -Rs --arg cwd "$AG284_CWD" \
      '{tool_name:"Bash",cwd:$cwd,tool_input:{command:.}}' \
    | ( cd "$AG284_CWD" && ag284_env "$hook" ) 2>&1)
  AG284_ST=$?
  [ "$AG284_HOOKS" != "$HOOKS" ] || ran "$1" "$AG284_ST"
}
# ag284_edit <tool> <file> -- an Edit or Write of it
ag284_edit() {
  AG284_OUT=$(jq -cn --arg t "$1" --arg p "$2" '{tool_name:$t,tool_input:{file_path:$p}}' \
    | ( cd "$AG284_CWD" && ag284_env "$AG284_HOOKS/no-git-hook-off-edit.sh" ) 2>&1)
  AG284_ST=$?
  ran no-git-hook-off-edit.sh "$AG284_ST"
}
# THE SHARED LEAK CHECK: no value, and no part of one, in what was printed. Case
# is ignored, so a server name printed in another case is found.
ag284_leak() {  # ag284_leak <label>
  local secret bad=
  for secret in "${AG284_SECRETS[@]}"; do
    printf '%s' "$AG284_OUT" | grep -qiF -- "$secret" && bad="$bad $secret"
  done
  if [ -z "$bad" ]; then
    pass refuse '%s: neither a value nor a part of one is in the output' "$1"
  else
    fail refuse '%s: a value is shown:%s\n%s' "$1" "$bad" "$AG284_OUT"
  fi
}
ag284_verdict() {  # ag284_verdict <label> <fragment of the refusal> -- of the last run
  if [ "$AG284_ST" = 2 ] && [[ $AG284_OUT == *"$2"* ]]; then
    pass refuse 'refused  %s' "$1"
  else
    fail refuse '%s\n         wanted a refusal saying |%s|, got exit=%s\n         it said |%s|' \
      "$1" "$2" "$AG284_ST" "$AG284_OUT"
  fi
  ag284_leak "$1"
}
ag284_allowed() {  # ag284_allowed <label> -- of the last run
  if [ "$AG284_ST" = 0 ]; then
    pass permit 'passes   %s' "$1"
  else
    fail permit '%s\n         wanted it to pass, got exit=%s\n         it said |%s|' "$1" "$AG284_ST" "$AG284_OUT"
  fi
}
gh_no() {  # gh_no <label> <fragment> <command>
  ag284_hook no-env-value-in-gh.sh "$3"; ag284_verdict "$1" "$2"
}
gh_ok() {  # gh_ok <label> <command>
  ag284_hook no-env-value-in-gh.sh "$2"; ag284_allowed "$1"
}
off_no() {  # off_no <fragment> <command>
  ag284_hook no-git-hook-off.sh "$2"; ag284_verdict "$2" "$1"
}
off_ok() {  # off_ok <command>
  ag284_hook no-git-hook-off.sh "$1"; ag284_allowed "$1"
}

ag284_machine set
ag284_install
AG284_SET=$AG284_HOME

# ---------------------------------------------------------------------------
requirement AG-284.1 <<'REQ'
- text: In an agent's session a value from an `.env` file, or any part of one, is
  refused in the title and in the text of a pull request, an issue, a comment, a
  review and a release, written in the command in any spelling `gh` has for it,
  wherever the guard reads `gh` as the command, alone or behind a wrapper it
  knows -- not as an alias, from a variable, or behind another program -- in a
  discussion, an issue's artifact and an agent's task too, and compared with the
  `.env` files of the repository the command starts in and of each one it moves
  to; the refusal names the option and the setting, never the value.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.1'
req AG-284.1

# Each command that takes a title, a body or a comment, with every spelling of
# the option. `%` stands for the value.
ag284_spellings() {  # ag284_spellings <long name> <option spelling>... -- over $AG284_COMMAND
  local name=$1 spelling
  shift
  for spelling in "$@"; do
    gh_no "gh $AG284_COMMAND ${spelling//%/V}" "--$name: DB_URL" "gh $AG284_COMMAND ${spelling//%/$V}"
  done
}
for AG284_COMMAND in 'pr create' 'pr edit 5' 'issue create' 'issue edit 5'; do
  ag284_spellings title '--title %' '--title=%' '-t %' '-t%' '-t=%'
  ag284_spellings body '--body %' '--body=%' '-b %' '-b%'
done
for AG284_COMMAND in 'pr comment 5' 'issue comment 5' 'pr review 5 --comment'; do
  ag284_spellings body '--body %' '--body=%' '-b %' '-b=%'
done
for AG284_COMMAND in 'pr close 5' 'pr reopen 5' 'issue close 5' 'issue reopen 5'; do
  ag284_spellings comment '--comment %' '--comment=%' '-c %' '-c%'
done
AG284_COMMAND='pr merge 5'
ag284_spellings subject '--subject %' '-t %'
ag284_spellings body '--body %' '-b %'
for AG284_COMMAND in 'release create v1' 'release edit v1'; do
  ag284_spellings title '--title %' '--title=%' '-t %'
  ag284_spellings notes '--notes %' '--notes=%' '-n %' '-n%'
done
for AG284_COMMAND in 'api repos/o/r/issues' 'api -X PATCH repos/o/r/issues/5'; do
  ag284_spellings 'raw-field body' '-f body=%' '-fbody=%' '--raw-field body=%' '--raw-field=body=%'
  ag284_spellings 'field title' '-F title=%' '--field title=%' '--field=title=%'
done
gh_no 'the tag of a release being created' 'the tag: DB_URL' "gh release create $V --notes x"
gh_no "an asset's label" 'label: DB_URL' "gh release upload v1 'dist.tgz#see $V'"
gh_no 'the draft issue of a project' '--body: DB_URL' "gh project item-create 1 --title t --body $V"
gh_no 'a whole value' '--body: API_TOKEN' 'gh issue comment 5 --body "token tok-made-up-4f7a9c21 here"'
gh_no 'only the password out of an address' '--body: DB_URL' 'gh issue comment 5 --body Pw-Made-Up-8f3k2'
gh_no 'only the user out of an address' '--body: DB_URL' 'gh issue comment 5 --body "as app_user_q7"'
gh_no "a value only another repository's .env holds" '--body: OTHER_HOST' \
  'gh issue comment 5 --body cache.other.example.invalid'
gh_no 'the query of an api address' 'the query of the address: DB_URL' \
  "gh api -X POST 'repos/o/r/issues?title=$V'"
gh_no 'a graphql mutation' '--raw-field query: DB_URL' \
  "gh api graphql -f query='mutation { addComment(input: {body: \"$V\"}) { clientMutationId } }'"
gh_no 'through a prefix word' '--body: DB_URL' "sudo -u someone gh issue comment 5 --body $V"
gh_no 'inside a substitution' '--body: DB_URL' "URL=\$(gh pr create --title t --body $V)"
gh_no 'after a control word' '--body: DB_URL' "if true; then gh issue comment 5 --body $V; fi"
gh_no 'the command word quoted' '--body: DB_URL' "\"gh\" issue comment 5 --body $V"
gh_no 'the value in ANSI-C quotes' '--body: DB_URL' "gh issue comment 5 --body \$'db.example\\x2einvalid'"
gh_ok 'the same commands with no value pass: pr create' 'gh pr create --base dev-06 --title t --body b'
gh_ok 'the same commands with no value pass: a release' 'gh release create v1 --title t --notes n'
gh_ok 'the same commands with no value pass: api' 'gh api repos/o/r/issues -f title=t -f body=b'

# The commands and spellings the loops above leave out.
gh_no 'text of pr revert' '--body: DB_URL' "gh pr revert 5 --body $V"
gh_no 'title of pr revert' '--title: DB_URL' "gh pr revert 5 -t $V"
gh_no 'body of a project item' '--body: DB_URL' "gh project item-edit --id I --body $V"
gh_no 'text field of a project item' '--text: DB_URL' "gh project item-edit --id I --field-id F --text $V"
gh_no 'the alias of create, on issue' '--body: DB_URL' "gh issue new --title t --body $V"
gh_no 'the alias of create, on pr' '--body: DB_URL' "gh pr new --title t --body $V"
gh_no 'a repository named before the group' '--body: DB_URL' "gh -R o/r issue comment 5 --body $V"
gh_no 'and attached to its option' '--body: DB_URL' "gh --repo=o/r pr comment 5 --body $V"
gh_no 'braces that make the option and its value' '--body: DB_URL' "gh issue comment 5 {--body,$V}"
printf 'mutation { a(body: "%s") { id } }\n' "$V" > "$AG284_SET/src/app/held.graphql"
printf '{"query": "mutation { a(body: \\"%s\\") { id } }"}\n' "$V" > "$AG284_SET/src/app/held.json"
gh_no 'a graphql mutation in a file on disk' 'held.graphql, line 1: DB_URL' \
  'gh api graphql -F query=@held.graphql'
gh_no 'a graphql mutation given as --input' 'held.json, line 1: DB_URL' 'gh api graphql --input held.json'

# Shell that hides what follows it from a reader that takes `<<` for a
# here-document, or a `)` of a `case` arm for the end of a substitution. `@` is
# the command; each form is one bash runs it in.
AG284_FORMS=(
  $'if ((1<<n)); then :; fi\n@' $'while ((0<<n)); do break; done\n@' $'until ((1<<2)); do :; done\n@'
  $'! ((1<<n))\n@' $'for ((i=1;i<1<<2;i++)); do :; done\n@' $'if true; then ((1<<n)); fi\n@'
  $'{ ((1<<n)); }\n@' $'time -p ((1<<n))\n@' $'function g ((1<<n))\n@'
  '((@); true)' '((true) && (@))' 'x=$((true); @)' '(((1<<n)); @)'
  $'echo $[1<<n]\n@' $'a[1<<2]=3\n@' $'x=1 a[1<<n]+=3\n@'
  'x="$(for f in a; do case $f in a) @;; esac; done)"' 'x="$(if true; then case a in a) @;; esac; fi)"'
  'x="$({ case a in a) @;; esac; })"' 'x="$(! case a in a) @;; esac)"' 'x="$(time case a in a) @;; esac)"'
  'x="$(if case a in a) true;; esac; then @; fi)"' 'x="$(function g case a in a) @;; esac; g)"'
  $'cat <<EOF\nx\nE\\\nOF\n@' 'x="$(for case in a; do @; done)"'
)
for form in "${AG284_FORMS[@]}"; do
  gh_no "read in: ${form//$'\n'/ / }" 'DB_URL' "${form//@/gh issue comment 5 --body $V}"
done
gh_ok 'an apostrophe in a case arm inside a substitution reads' \
  $'x="$(for f in a; do case $f in a) echo "it\'s";; esac; done)"\ngh issue comment 5 --body ok'
gh_ok 'a comment in an array reads' $'a=(\n # it\'s\n x\n)\ngh issue comment 5 --body ok'

# Commands a newer gh has that send text too.
gh_no 'a new discussion' '--body: DB_URL' "gh discussion create -t x -b $V"
gh_no 'its title' '--title: DB_URL' "gh discussion create -t $V -b x"
gh_no 'an edit of one' '--body: DB_URL' "gh discussion edit 5 --body $V"
gh_no 'a comment on one' '--body: DB_URL' "gh discussion comment 5 --body $V"
gh_no 'a comment on one from a file' 'dirty.md, line 2: DB_URL' 'gh discussion comment 5 -F dirty.md'
gh_no 'the content of an artifact' '--body: DB_URL' "gh issue artifact create 5 --body $V --name n"
gh_no 'the name of an artifact' '--name: DB_URL' "gh issue artifact create 5 --body x --name $V"
gh_no 'a file an artifact is made from' 'dirty.md, line 2: DB_URL' 'gh issue artifact create 5 dirty.md'
gh_no 'such a file under a name' 'dirty.md, line 2: DB_URL' 'gh issue artifact new 5 "dirty.md#notes"'
gh_no 'and the name itself' "name: DB_URL" "gh issue artifact create 5 \"clean.md#$V\""
gh_no 'a link an artifact holds' "link: DB_URL" "gh issue artifact create 5 https://x.example.invalid/$V"
gh_no 'an edit of an artifact' '--body: DB_URL' "gh issue artifact edit 5 1 --body $V"
gh_no 'the task of an agent' 'description: DB_URL' "gh agent-task create 'look at $V'"
gh_no 'the task of an agent from a file' 'dirty.md, line 2: DB_URL' 'gh agent-task create -F dirty.md'
gh_no 'by the group'"'"'s other names' 'description: DB_URL' "gh agent create 'look at $V'"
for c in 'gh discussion create -t x -b y -c Ideas -l a' 'gh discussion view 5' 'gh discussion comment 5 --delete --yes' \
         'gh issue artifact create 5 clean.md' 'gh issue artifact list 5' 'gh agent-task create "fix the typo"' \
         'gh agent-task list' 'gh pr edit 5 --remove-milestone --body b' 'gh issue edit 5 --remove-milestone'; do
  gh_ok "$c" "$c"
done

# A repository outside the configured folders: its .env counts where the command
# goes there.
mkdir -p "$AG284/outside/sub"
ag284_env git -C "$AG284/outside" init -q || AG284_BROKEN="$AG284_BROKEN|repo outside"
printf 'OUT_HOST=outside.example.invalid\n' > "$AG284/outside/.env"
AG284_OUTSIDE="gh pr comment 5 -b outside.example.invalid"
gh_ok 'a value of a repository nobody is in' "$AG284_OUTSIDE"
for c in "cd $AG284/outside && @" "(cd $AG284/outside && @)" $'cd '"$AG284/outside"$'\n@' \
         "env -C $AG284/outside @" "nice -n 5 env -C $AG284/outside @" "builtin cd $AG284/outside && @" \
         "pushd $AG284/outside && @" "cd $AG284/outside && false && cd /tmp; @"; do
  gh_no "${c//$'\n'/ / }" '--body: OUT_HOST' "${c//@/$AG284_OUTSIDE}"
done
gh_no 'and the folder the command starts in still counts' '--body: DB_URL' \
  "cd $AG284/outside && gh pr comment 5 -b $V"

# Up from root's home to `/`, and no further: left as written, the path names no
# folder.
AG284_UP=$(python3 -c 'import os; print("/.." * os.path.expanduser("~root").rstrip("/").count("/"))')
for c in "cd $AG284/outsi* && @" "cd $AG284/outsid? && @" "cd $AG284/[o]utside && @" "pushd $AG284/outsi* && @" \
         "env -C $AG284/outsi* @" "cd $AG284/out*/sub && @" \
         "cd ~root$AG284_UP$AG284/outside && @"; do
  gh_no "${c//$AG284/<fixtures>}" '--body: OUT_HOST' "${c//@/$AG284_OUTSIDE}"
done
gh_ok 'a pattern that matches no folder' "cd $AG284/nomatch*; gh pr comment 5 -b b"
gh_no "a write find is given to run" '--body: DB_URL' "find . -name a -exec gh issue comment 5 -b $V \;"

# An option a wrapper is not known to have can take the next word too: the
# further readings are for it, through one wrapper and the next.
gh_no 'the folder env moves to, behind such an option' '--body: OUT_HOST' \
  "env --type t -C $AG284/outside $AG284_OUTSIDE"
gh_no 'a gh behind two wrappers with such options' '--body: DB_URL' \
  "nice --type t env --type u gh pr comment 5 -b $V"

# ---------------------------------------------------------------------------
requirement AG-284.2 <<'REQ'
- text: The text of a file a `gh` write names is read and compared:
  `--body-file`, `--notes-file`, `gh api --input`, `-F`/`--field key=@file`, a
  pull request's `--template` and `--recover`, in their short and `=` spellings;
  and the refusal names the file and the line.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.2'
req AG-284.2

for c in 'pr create --title t --body-file dirty.md' 'pr create --title t --body-file=dirty.md' \
         'pr create --title t -F dirty.md' 'pr create --title t -Fdirty.md' 'pr create --title t -F=dirty.md' \
         'pr edit 5 -F dirty.md' 'pr comment 5 -F dirty.md' 'pr review 5 --comment -F dirty.md' \
         'pr merge 5 -F dirty.md' 'issue create --title t -F dirty.md' 'issue edit 5 --body-file dirty.md' \
         'issue comment 5 --body-file dirty.md' 'release create v1 -F dirty.md' \
         'release create v1 --notes-file=dirty.md' 'release edit v1 --notes-file dirty.md' \
         'pr create --title t --template dirty.md' 'pr create --title t -T dirty.md' \
         'pr create --recover dirty.md'; do
  gh_no "gh $c" 'dirty.md, line 2: DB_URL' "gh $c"
done
for c in '-F body=@dirty.md' '-Fbody=@dirty.md' '--field body=@dirty.md' '--field=body=@dirty.md'; do
  gh_no "gh api $c" 'dirty.md, line 2: DB_URL' "gh api repos/o/r/issues $c"
done
for c in '--input dirty.json' '--input=dirty.json' '-X PATCH --input dirty.json'; do
  gh_no "gh api $c" 'dirty.json, line 1: DB_URL' "gh api repos/o/r/issues/5 $c"
done
gh_no 'a file by its absolute path, after cd' 'dirty.md, line 2: DB_URL' \
  "cd sub && gh issue comment 5 -F $AG284_SET/src/app/dirty.md"
gh_no 'a file on standard input' '(standard input)' 'gh issue comment 5 -F - < dirty.md'
mkdir -p "$AG284_SET/src/app/.github/PULL_REQUEST_TEMPLATE"
cp "$AG284_SET/src/app/dirty.md" "$AG284_SET/src/app/.github/PULL_REQUEST_TEMPLATE/long.md"
gh_no "a template from the repository's .github" 'long.md, line 2: DB_URL' \
  'gh pr create --title t --template long.md'
cp "$AG284_SET/src/app/clean.md" "$AG284_SET/src/app/$V.md"
printf 'see %s\n' "$V" >> "$AG284_SET/src/app/$V.md"
gh_no 'a path that holds a value is not shown' '<a path that holds a value>, line 2: DB_URL' \
  "gh issue comment 5 -F ~/src/app/$V.md"
printf 'nothing of note\n' > "$AG284_SET/src/app/$V.md"
gh_ok 'a clean file passes though its path holds a value' "gh issue comment 5 -F ~/src/app/$V.md"
rm -- "$AG284_SET/src/app/$V.md"
gh_ok 'a clean file passes' 'gh issue comment 5 --body-file clean.md'
gh_ok 'a clean file passes on standard input' 'gh issue comment 5 -F - < clean.md'
gh_ok 'a clean file passes as a field' 'gh api repos/o/r/issues -F body=@clean.md'
gh_ok "a raw field's @ is text and not a file" 'gh api repos/o/r/issues -f body=@dirty.md'

# ---------------------------------------------------------------------------
requirement AG-284.3 <<'REQ'
- text: A quoted here-document is read as the text it sends, whether in
  `--body "$(cat <<'EOF' ... EOF)"` or in `--body-file - <<'EOF'`: refused with a
  value in it and permitted without one, and never refused as unreadable.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.3'
req AG-284.3

AG284_HERE="gh pr create --title t --body \"\$(cat <<'EOF'
## Summary

A list (of things), \"quoted\", \`code\` and \$VARIABLE.
%
EOF
)\""
gh_no '--body "$(cat <<EOF)" with a value' '--body, line 4: DB_URL' "${AG284_HERE//%/on $V}"
gh_ok '--body "$(cat <<EOF)" without one' "${AG284_HERE//%/on nothing}"
AG284_STDIN="gh issue comment 5 --body-file - <<'EOF'
text with \$VARIABLE and (brackets)
%
EOF"
gh_no '--body-file - <<EOF with a value' '(standard input), line 2: DB_URL' "${AG284_STDIN//%/$V}"
gh_ok '--body-file - <<EOF without one' "${AG284_STDIN//%/nothing}"
gh_no 'an unquoted here-document with nothing to expand' 'DB_URL' "gh issue comment 5 -F - <<EOF
$V
EOF"
gh_no 'a tab-stripped one' 'DB_URL' "$(printf "gh issue comment 5 -F - <<-'EOF'\n\t%s\n\tEOF" "$V")"
gh_no 'a here-string' 'DB_URL' "gh issue comment 5 -F - <<< '$V'"
gh_no 'a field fed on standard input' 'DB_URL' "gh api repos/o/r/issues -F body=@- <<'EOF'
$V
EOF"
gh_ok 'the here-string without one' "gh issue comment 5 -F - <<< 'nothing'"

gh_ok 'a here-document that mentions a wrapper, on standard input' \
  $'gh pr create --title t --body-file - <<\'EOF\'\nbash -c \'make test\'\nEOF'
gh_ok 'and in a substitution' $'gh pr create --title t --body "$(cat <<\'EOF\'\nbash -c \'make test\'\nEOF\n)"'

gh_ok 'a here-document by the attached option' \
  $'gh pr create -t t --body-file=- <<\'EOF\'\nbash -c \'make test\'\nEOF'
gh_ok 'and as a field of api' $'gh api repos/o/r/issues -F body=@- <<\'EOF\'\nbash -c \'make test\'\nEOF'
mkdir -p "$AG284/badgrep"
printf '#!/bin/sh\n[ "$2" = -- ] && exit 2\nexec %s "$@"\n' "$(command -v grep)" > "$AG284/badgrep/grep"
chmod +x "$AG284/badgrep/grep"
AG284_PATH="$AG284/badgrep:$PATH"
gh_no 'a grep that fails in the program answers as a match' 'shell wrapper' \
  $'gh pr create -t t --body-file - <<\'EOF\'\nbash -c \'make test\'\nEOF'
AG284_PATH=$PATH

# ---------------------------------------------------------------------------
requirement AG-284.4 <<'REQ'
- text: A `gh` write whose text cannot be read is refused, and the message says to
  write it to a file and name the file: text piped in, the output of a command, a
  variable, an editor, a file that is missing, too large or no regular file, a
  relative path after the command changes folder, an array or `"$@"`, an
  argument not written that could carry an option, a value in the query of an
  address, a release asset not written to its end, more arguments than the
  command takes, an option's value that is itself an option, arguments `xargs`
  or `parallel` adds, and text sent after a change of folder that cannot be
  told. A variable that carries
  no text, an issue's number or a repository's name, is no reason to refuse.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.4'
req AG-284.4

gh_no 'text piped in' 'file' 'cat dirty.md | gh issue comment 5 --body-file -'
gh_no 'text piped in to api' 'file' 'echo "{}" | gh api repos/o/r/issues --input -'
gh_no 'standard input with nothing to feed it' 'file' 'gh issue comment 5 -F -'
gh_no 'the output of a command' 'file' 'gh issue comment 5 --body "$(cat dirty.md)"'
gh_no 'a backtick substitution' 'file' 'gh issue comment 5 --body "`date`"'
gh_no 'a variable' 'file' 'gh issue comment 5 --body "$BODY"'
gh_no 'a variable unquoted' 'file' 'gh pr create --title t --body $BODY'
gh_no 'a variable inside the text' 'file' 'gh pr create --title "fix $THING" --body b'
gh_no 'an unquoted here-document that expands' 'file' 'gh issue comment 5 -F - <<EOF
$BODY
EOF'
gh_no 'an editor' 'file' 'gh issue comment 5 --editor'
gh_no 'a missing file' 'is missing' 'gh issue comment 5 -F absent.md'
gh_no 'a path in a variable' 'Name the file by its path' 'gh issue comment 5 -F "$S/clean.md"'
gh_no 'a relative path after cd' 'changes folder' 'cd sub && gh issue comment 5 -F clean.md'
gh_no 'a relative path under env -C' 'changes folder' 'env -C sub gh issue comment 5 -F clean.md'
mkfifo "$AG284_SET/src/app/pipe.md" 2>/dev/null || AG284_BROKEN="$AG284_BROKEN|mkfifo"
gh_no 'a named pipe, which is not waited for' 'not a regular file' 'gh issue comment 5 -F pipe.md'
rm -f -- "$AG284_SET/src/app/pipe.md"
gh_no 'a subcommand in a variable' 'subcommand is not written' 'gh issue $VERB --body b'
gh_no 'arguments in a variable where none are taken' 'could carry options' 'gh pr create $ARGS'
gh_no 'xargs, which adds arguments' 'xargs' 'echo --body | xargs gh issue comment 5'
gh_no 'xargs in front of an api write' 'xargs' 'echo x | xargs gh api repos/o/r/issues -f title=t'
gh_no 'an option before the subcommand' 'before the subcommand' 'gh issue -t comment 5 --body b'
gh_no 'an option the guard does not know' 'does not know' 'gh issue comment 5 --from-somewhere x'
gh_no 'a field name that is not written' 'file' 'gh api repos/o/r/issues -f "$FIELD"'
gh_no 'a graphql query that cannot be read' 'file' 'gh api graphql -f query="$Q"'
gh_no 'a command that does not read' 'could not be read' 'gh issue comment 5 --body "unclosed'
gh_ok 'a variable as the issue number, quoted' 'gh issue edit "$N" --body-file clean.md'
gh_ok 'a variable as the issue number, unquoted' 'gh issue comment $N --body b'
gh_ok 'a variable as the repository' 'gh pr comment 5 -R "$REPO" --body b'
gh_ok 'variables in an api address and a number field' \
  'gh api "repos/$OWNER/$REPO/issues" -f title=t -F issue_number=$N -f owner="$OWNER"'
gh_ok 'a variable in a label' 'gh issue edit 5 --add-label "$LABEL"'
gh_ok 'a relative path after cd in a subshell' '(cd sub && ls); gh issue comment 5 -F clean.md'
gh_ok 'an option before the subcommand that reads' 'gh -h'
gh_ok 'a label and a reviewer in variables' \
  'gh api repos/o/r/issues/1/labels -f "labels[]=$L" -f "reviewers[]=$R" -f assignees[]="$A"'
gh_ok 'a graphql query with a variable in it' \
  'gh api graphql -f query="{ repository(owner: \"$OWNER\", name: \"r\") { id } }"'
gh_ok 'and one that opens with the word query' 'gh api graphql -f query="query { user(login: \"$U\") { id } }"'
gh_no 'a graphql mutation with a variable in it' 'file' 'gh api graphql -f query="mutation { $M }"'

# What is not written and can be more than one argument, or carry an option.
for c in 'gh pr comment 5 "${args[@]}"' 'gh pr review 5 "${args[@]}"' 'gh pr merge 5 "${args[@]}"' \
         'gh pr close 5 "${args[@]}"' 'gh issue close 5 "${args[@]}"' 'gh project item-create 1 "${args[@]}"' \
         'gh issue edit "$N" "${args[@]}"' 'gh release create v1 "${args[@]}"' 'gh pr comment "$@"' \
         'gh issue edit "${issues[@]}" --add-label x' 'gh api "${args[@]}"' 'gh api repos/o/r/x "${!a[@]}"' \
         'gh pr comment 5 "${!PREFIX@}"' 'gh pr comment 5 "${@:2}"' 'gh issue create -t t -b b -l "${labels[@]}"'; do
  gh_no "$c" 'as many words' "$c"
done
for c in 'gh issue edit 5 $OPTS' 'gh issue edit 5 $OPTS --add-label x' 'gh pr comment $ARGS' \
         'gh pr close $N -R o/r' 'gh api $ARGS' 'gh pr comment 5 "$FLAG"' 'gh pr comment 5 "x$FLAG"'; do
  gh_no "$c" 'could carry options' "$c"
done
gh_no 'a brace expansion too large to read' 'too large to read' \
  'gh issue comment 5 --body {a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}{a,b}'
gh_no 'a value in the query of an address' 'query of the address is not written' \
  'gh api -X POST "repos/o/r/issues?title=$T"'
gh_no 'a substitution in the query of an address' 'query of the address is not written' \
  'gh api -X POST "repos/o/r/issues?labels=$L&title=$(cat .env)"'
gh_no 'a whole query in a variable' 'query of the address is not written' 'gh api -X POST "repos/o/r/issues?$Q"'
gh_no 'an asset in a variable, which can carry a label' 'could carry a label' 'gh release upload v1 "$A"'
gh_no 'an asset that ends in a variable' 'could carry a label' 'gh release create v1 "dist/$NAME"'
printf -v AG284_BIG '%*s' 1100000 ''
printf '%s%s%s' "$AG284_BIG" "$AG284_BIG" x > "$AG284_SET/src/app/big.md"
gh_no 'a file too large to compare' 'too large' 'gh issue comment 5 -F big.md'
rm -f -- "$AG284_SET/src/app/big.md"
unset AG284_BIG
# More arguments than the command takes: an option was misread.
for c in "gh pr comment 5 x" 'gh pr close 5 x' 'gh pr create --title t --body b x' 'gh api repos/o/r/issues x'; do
  gh_no "$c" 'more arguments than the command takes' "$c"
done
# A value that is one of the command's options: the table has a switch wrong.
gh_no 'an option taken as a long option'"'"'s value' 'takes the next word' \
  'gh issue edit 5 --milestone --body-file dirty.md'
gh_no "and as a short option's" 'takes the next word' 'gh issue edit 5 -m --body-file dirty.md'
gh_ok 'a title that begins with a hyphen and has a space' 'gh pr create --title "-b is the flag" --body b'
gh_ok 'a value attached with =' 'gh pr create --title=-x --body b'
gh_ok 'an unknown option on a read, and its value' 'gh api repos/o/r --output-file out.txt'
# A folder that cannot be told, before a command that sends text.
for c in 'cd "$X" && gh pr comment 5 -b b' 'cd $(git rev-parse --show-toplevel) && gh pr create -t t -b b' \
         'cd - && gh pr comment 5 -b b' 'env -C "$X" gh pr comment 5 -b b'; do
  gh_no "$c" 'change of folder that cannot be told' "$c"
done
for c in 'cd "$X" && gh issue edit 5 --add-label x' "cd \"\$X\" && cd $AG284_SET/src/app && gh pr comment 5 -b b" \
         'cd && gh pr comment 5 -b b' 'cd "$HOME/src/app" && gh pr comment 5 -b b' '(cd "$X"); gh pr comment 5 -b b' 'gh pr comment 5 -b b; cd "$X"'; do
  gh_ok "$c" "$c"
done

for c in 'gh issue edit $A $B --add-label x' 'gh pr merge $N --squash' 'gh pr comment "$N" --body b' \
         'gh release upload "$TAG" "$DIR/app.tgz"' 'gh release create v1 dist/*.tgz' \
         'gh api -X DELETE "repos/o/r/git/x?ref=$B"' 'gh api -X POST "repos/o/r/issues?per_page=$N" -f title=t' \
         'gh api $R/actions/runs' 'gh api repos/o/r/pulls/$N'; do
  gh_ok "$c" "$c"
done

gh_no 'arguments parallel reads from its input' 'xargs or parallel' 'echo x | parallel gh issue comment 5 -b'
for c in 'cd ~- && gh pr comment 5 -b b' 'pushd +1 && gh pr comment 5 -b b'; do
  gh_no "$c" 'change of folder that cannot be told' "$c"
done

mkdir -p "$AG284"/many/{1..40}
gh_no 'a cd pattern that matches too many folders' 'too many to compare' \
  "cd $AG284/many/* && gh pr comment 5 -b b"

# ---------------------------------------------------------------------------
requirement AG-284.5 <<'REQ'
- text: A file the same call writes and sends is refused, with a message to use
  two calls, where the target is a variable or a pattern and where `git` or `gh`
  rewrites the tree or folder it is in too, behind a wrapper as well. Text written that is itself in the
  command is compared instead, and so is what the file holds now, since the
  write may never run.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.5'
req AG-284.5

gh_no 'written from a here-document, with a value' 'as this command writes it, line 1: DB_URL' \
  "cat > new.md <<'EOF' && gh issue comment 5 -F new.md
$V
EOF"
gh_no 'the redirect after the here-document' 'DB_URL' "cat <<'EOF' >new.md && gh issue comment 5 -F new.md
$V
EOF"
gh_no 'written by tee' 'DB_URL' "tee new.md <<'EOF' && gh issue comment 5 -F new.md
$V
EOF"
gh_no 'written by echo' 'DB_URL' "echo $V > new.md; gh issue comment 5 -F new.md"
gh_no 'appended to a file with a value in it' 'dirty.md, line 2: DB_URL' \
  'echo more >> dirty.md && gh issue comment 5 -F dirty.md'
gh_ok 'written from a here-document without a value' "cat > new.md <<'EOF' && gh issue comment 5 -F new.md
nothing
EOF"
gh_ok 'overwritten first, over a file that holds no value' \
  'echo nothing > clean.md && gh issue comment 5 -F clean.md'
gh_no 'overwritten first: what is there now is compared too' 'dirty.md, line 2: DB_URL' \
  'echo nothing > dirty.md && gh issue comment 5 -F dirty.md'
ag284_hook no-env-value-in-gh.sh 'echo nothing > dirty.md && gh issue comment 5 -F dirty.md'
ag284_verdict 'and the refusal says to use two calls' 'Write it in one call and send it in the next'
for c in 'make-body > new.md && gh issue comment 5 -F new.md' \
         'python3 make.py new.md && gh issue comment 5 -F new.md' \
         'cp dirty.md new.md && gh issue comment 5 -F new.md' \
         'mv dirty.md new.md; gh issue comment 5 -F new.md' \
         'sed -i s/a/b/ clean.md && gh issue comment 5 -F clean.md' \
         'curl -o clean.md https://example.invalid/x && gh issue comment 5 -F clean.md' \
         'git checkout other && gh issue comment 5 -F clean.md' \
         'gh issue view 5 > clean.md && gh issue comment 5 -F clean.md' \
         'gh issue comment 5 -F clean.md && make-body > clean.md'; do
  gh_no "$c" 'two calls' "$c"
done
gh_no 'a program in a here-document that names the file' 'two calls' "python3 - <<'PY' && gh issue comment 5 -F clean.md
open('clean.md', 'w').write('x')
PY"
gh_ok 'a read of the file in the same call' 'test -s clean.md && cat clean.md && gh issue comment 5 -F clean.md'
gh_ok 'the file removed afterwards' 'gh issue comment 5 -F clean.md && rm clean.md.bak'
cp "$AG284_SET/src/app/clean.md" "$AG284_SET/outside.md"
gh_ok 'git changes the work tree, and the file sent is outside it' \
  "git checkout -b feature && git pull && gh pr create --title t -F $AG284_SET/outside.md"
gh_no 'git -C changes the tree the file is in' 'two calls' \
  "git -C $AG284_SET/src/app merge side && gh issue comment 5 -F $AG284_SET/src/app/clean.md"
gh_ok 'awk and sort read the file' \
  "awk 'END{print NR}' clean.md && sort clean.md && gh issue comment 5 -F clean.md"
gh_no 'an awk program that redirects writes it' 'two calls' \
  "awk 'BEGIN{print 1 > \"clean.md\"}' && gh issue comment 5 -F clean.md"

# A write that stands before the send and may never run.
for c in '[ -s dirty.md ] || echo x > dirty.md;' 'if [ ! -f dirty.md ]; then echo x > dirty.md; fi;' \
         'test -f a && echo x > dirty.md;' 'while false; do echo x > dirty.md; done;' \
         'case a in b) echo x > dirty.md;; esac;' 'f() { echo x > dirty.md; };' \
         'echo x > dirty.md &' 'echo x > dirty.md |'; do
  gh_no "$c, then the file is sent" 'dirty.md, line 2: DB_URL' "$c gh issue comment 5 -F dirty.md"
done
# A target the command does not spell, or spells as a pattern.
for c in 'F=clean.md; cat dirty.md > "$F"' 'cat dirty.md > cl*.md' 'cp dirty.md "$F"' \
         'cat dirty.md | tee "$F"' 'cp "$SRC" clean.md' 'cp "$SRC" .' 'cat dirty.md > "$D/clean.md"' \
         'curl -o "$F" https://example.invalid/x' 'cp dirty.md {clean,other}.md' \
         'less -o clean.md dirty.md' 'gh pr checkout 5' 'gh co 5' 'gh repo sync' 'gh release download v1' \
         'gh run download 1 -D .' 'gh release download v1 --dir="$D"' 'gh -R o/r attestation download x' \
         'gh issue artifact download 5'; do
  gh_no "$c, then a file is sent" 'two calls' "$c && gh issue comment 5 -F clean.md"
done
for c in 'make > "$S/build.log" 2>&1' 'cp notes.log "$S/"' 'grep -o "$re" clean.md' \
         "gh release download v1 -D $AG284_SET/elsewhere" "gh run download 1 --dir=$AG284_SET/elsewhere" \
         'gh release download v1 -O other.tgz' 'gh pr view 5 > other.md'; do
  gh_ok "$c, then another file is sent" "$c; gh issue comment 5 -F clean.md"
done

# Behind a wrapper: by the reading its known options give, and by the others
# where the wrapper has an option that is not known.
for c in 'nice -n 5 git pull' 'sudo -u me git checkout x' 'env -u A git stash' 'env -u A gh pr checkout 5' \
         'sudo --type t git pull' 'nice -n 5 cp dirty.md "$F"' 'sudo --type t cp dirty.md "$F"' \
         'gh issue develop 5 --checkout' 'gh issue develop 5 -c' 'gh pr close 5 -d' \
         'gh pr merge 5 --delete-branch' 'gh codespace cp remote:a .' 'gh skill update x'; do
  gh_no "$c, then a file is sent" 'two calls' "$c && gh issue comment 5 -F clean.md"
done
for c in 'nice -n 5 cat clean.md' 'sudo -u me head clean.md' 'timeout -s KILL 5 cat clean.md' \
         'gh issue develop 5' 'gh pr close 5'; do
  gh_ok "$c, then the file is sent" "$c && gh issue comment 5 -F clean.md"
done

# What an echo behind xargs or parallel writes is not what the command spells.
for c in 'cat .env | xargs echo > clean.md' 'cat .env | xargs -I{} echo {} > clean.md' \
         'cat .env | parallel echo > clean.md' 'perl -0pi -e s/a/b/ *.md'; do
  gh_no "$c, then the file is sent" 'two calls' "$c && gh issue comment 5 -F clean.md"
done

# ---------------------------------------------------------------------------
requirement AG-284.6 <<'REQ'
- text: Reads are not compared, `gh secret set` is not judged, setting names and
  values on the list of exceptions pass in a `gh` text, and `--fill` and its
  variants pass.
- from: AG-284
- kind: defect-refusing
- status: active
- direction: permit-only: the entry is what the guard leaves alone
REQ
shape_pin 'AG-284.6:permit-only'
req AG-284.6

for c in 'gh pr view 5' 'gh issue list --search db.example.invalid' 'gh release view v1' \
         'gh api repos/o/r/issues' 'gh api -X GET search/issues -f q=db.example.invalid' \
         'gh api --paginate repos/o/r/pulls --jq .[].title' \
         'gh api repos/o/r/contents/x -H "Accept: application/vnd.github.raw" -o out.md' \
         "gh api graphql -f query='query { viewer { login } }' -f x=\"\$Y\"" \
         'gh secret set DB_URL --body db.example.invalid' \
         'gh issue comment 5 --body "set DB_URL, OTHER_HOST and API_TOKEN"' \
         'gh issue comment 5 --body "on public.example.invalid"' \
         'gh pr create --fill' 'gh pr create --fill-first' 'gh pr create --fill-verbose --draft' \
         'gh pr edit 5 --add-label bug' 'gh pr create --web' 'ghost db.example.invalid' \
         'echo gh issue comment 5 --body db.example.invalid'; do
  gh_ok "$c" "$c"
done

# ---------------------------------------------------------------------------
requirement AG-284.7 <<'REQ'
- text: Skipping the git hook is refused: `--no-verify` on `git commit`, `merge`,
  `am` and `push`, with the abbreviations git takes, and `-n` on `git commit` and
  `git am`, also inside a cluster, also where `find -exec`, `parallel`, `git
  submodule foreach`, `rebase -x` or `bisect run` hands the command on; so is an
  argument of those four that is not written and can be several words; `-n`
  where it means something else is permitted, and so is a commit message or a `gh` text that mentions the option.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.7'
req AG-284.7

for c in 'git commit --no-verify -m x' 'git commit --no-verif -m x' 'git commit --no-veri -m x' \
         'git commit -n -m x' 'git commit -nm x' 'git commit -anm x' 'git commit -am x -n' \
         'git commit -m x --no-verify' 'git merge --no-verify side' 'git am --no-verify p' \
         'git am --no-v p' 'git am -n p' 'git am -3n p' 'git push --no-verify origin b' \
         'git push --no-veri origin b' 'git -C sub commit -n' 'sudo git commit -n' \
         'timeout 5 git commit --no-verify' 'if true; then git commit -n; fi' \
         'echo $(git commit -n)' "git 'commit' \"-n\"" 'git commit --message x -n'; do
  off_no 'skips the git hook' "$c"
done
for c in 'git push -n origin b' 'git merge -n side' 'git rebase -n main' 'git cherry-pick -n abc' \
         'git revert -n abc' 'git log -n 5' 'git commit -mn' 'git commit -m n' 'git commit -m "-n"' \
         'git commit -m "--no-verify"' 'git commit --message "--no-verify"' 'git commit -F -n' \
         'git commit --no-verbose -m x' 'git merge --no-verify-signatures side' \
         'git push --no-verbose origin b' 'git commit -uno -m x' 'git commit -m x -- -n' \
         'gh pr comment 5 --body "do not use --no-verify or set core.hooksPath"'; do
  off_ok "$c"
done
off_ok "git commit -m \"\$(cat <<'EOF'
Say why --no-verify and core.hooksPath are refused.
git push --no-verify origin x
EOF
)\""

for form in "${AG284_FORMS[@]}"; do
  off_no 'skips the git hook' "${form//@/git commit -n -m x}"
done
# Braces that make the option, and the subcommand with it: as one word neither is
# an option.
off_no 'skips the git hook' 'git commit {-n,-q} -m x'
off_no 'skips the git hook' 'git {commit,-n} -m x'
off_ok $'x="$(for f in a; do case $f in a) echo "it\'s";; esac; done)"\ngit commit -m x'
off_ok 'git log --format={%h,%s}'
# Each option of git's own that takes the next word, before the subcommand.
for c in -C --git-dir --work-tree --namespace --exec-path --attr-source; do
  off_no 'skips the git hook' "git $c x commit -n -m x"
done

# `env -S` holds the command in one word, behind another option of env too.
for c in "env -S'git commit -n'" 'env --split-string="git commit -n"' "env -u FOO -S 'git commit -n'"; do
  off_no 'skips the git hook' "$c"
done

off_ok $'git commit -F - <<\'EOF\'\ngit push --no-verify\nbash -c \'x\'\nEOF'
# Handed on to another command.
for c in 'find . -exec git commit -n -m x \;' 'parallel git commit -n -m ::: x' \
         "git submodule foreach 'git commit -n'" "git rebase -x 'git commit --amend --no-verify' main" \
         "git rebase --exec='git commit -n' main" 'git bisect run git commit -n'; do
  off_no 'skips the git hook' "$c"
done
for c in "git rebase -x 'make test' main" "git submodule foreach 'git status'" 'git bisect run make test' \
         'find . -name a -exec grep -n x {} +'; do
  off_ok "$c"
done
# An argument that is not written and can be any number of words.
for c in 'args=(-n -m x); git commit "${args[@]}"' 'git commit -m "${msg[@]}"' 'git push $F origin b' \
         'git push origin $b' 'git commit $OPTS -m x' 'git am $A p' 'git merge $H'; do
  off_no 'argument of this git command is not written' "$c"
done
for c in 'git push origin "$b"' 'git push -q origin origin/$b' 'git commit -m "$msg"' 'git commit -am $MSG' \
         'git commit --message $MSG' 'git commit -F "$f"' 'git commit -m x -- $FILES'; do
  off_ok "$c"
done

off_no 'skips the git hook' "env --type t -S 'git commit -n'"

off_no 'skips the git hook' $'bash - <<\'EOF\'\ngit commit -n\nEOF'
off_no 'skips the git hook' 'git submodule foreach git commit -n'
off_no 'skips the git hook' 'git submodule foreach --recursive git commit -n'
# A variable the command assigns is followed by every rule.
for c in 'F=--no-verify; git commit "$F" -m x' 'F=--no-verify; git push "$F" origin b' \
         'F=n; git commit -$F -m x' 'export F=--no-verify; git commit "$F"' 'F="-m x -n"; git commit $F'; do
  off_no 'skips the git hook' "$c"
done
off_no 'core.hooksPath' 'H=core.hooksPath; git -c $H=/x commit -m x'
off_ok 'b=main; git push origin "$b"'
off_ok 'F=--amend; git commit "$F" -m x'

# ---------------------------------------------------------------------------
requirement AG-284.8 <<'REQ'
- text: Changing `core.hooksPath` is refused, whatever the case of its letters: on
  git's command line, by `git clone` and `gh repo clone` for the repository they
  make, by every `git config` that sets, adds, replaces or unsets it
  or removes or renames the `core` section, by `git config --edit`, and through
  the environment, behind a wrapper's options and in `env -S` too, `HOME`,
  `XDG_CONFIG_HOME` and `GIT_CONFIG_GLOBAL` for a git command that commits or
  pushes among them. Reading it and setting other keys
  are permitted.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.8'
req AG-284.8

for c in 'git -c core.hooksPath=/x commit -m x' 'git -c CORE.HOOKSPATH=/x log' \
         'git -c core.hookspath commit -m x' 'git --config-env core.hooksPath=H commit -m x' \
         'git --config-env=core.hooksPath=H push origin b' 'git -c "$KEY" commit -m x' \
         'git config core.hooksPath /x' 'git config --global core.HooksPath /x' \
         'git config --add core.hooksPath /x' 'git config --replace-all core.hooksPath /x' \
         'git config --global --unset core.hooksPath' 'git config --unset-all core.hooksPath' \
         'git config set core.hooksPath /x' 'git config unset --global core.hooksPath' \
         'git config --remove-section core' 'git config remove-section core' \
         'git config --rename-section core other' 'git config rename-section other core' \
         'git config --file f core.hooksPath /x' 'git config --type=path core.hooksPath /x' \
         'git -C sub config core.hooksPath ""'; do
  off_no 'core.hooksPath' "$c"
done
for c in 'git config --edit' 'git config -e' 'git config --global --edit' 'git config edit'; do
  off_no 'git config --edit' "$c"
done
for c in 'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/x git commit -m x' \
         'export GIT_CONFIG_KEY_0=core.HooksPath' 'env GIT_CONFIG_KEY_1=core.hooksPath git status' \
         "GIT_CONFIG_PARAMETERS=\"'core.hooksPath'='/x'\" git commit -m x" \
         'export GIT_CONFIG_PARAMETERS="$P"'; do
  off_no 'core.hooksPath' "$c"
done
for c in 'HOME=/x git commit -m x' 'XDG_CONFIG_HOME=/x git push origin b' \
         'GIT_CONFIG_GLOBAL=/dev/null git commit -m x' 'export HOME=/x && git commit -m x' \
         'HOME=/x; git merge side' 'env HOME=/x git commit -m x' 'env -i git commit -m x' \
         'env -u HOME git commit -m x' 'unset HOME; git commit -m x'; do
  off_no 'can hide core.hooksPath' "$c"
done
for c in 'git config --get core.hooksPath' 'git config core.hooksPath' \
         'git config --global --get core.hooksPath' 'git config get core.hooksPath' \
         'git config --get-regexp core' 'git config --list' 'git config -l --show-origin' \
         'git config user.name x' 'git config --global user.email a@example.invalid' \
         'git config --unset user.name' 'git config --remove-section alias' \
         'HOME=/x git status' 'export HOME=/x' 'HOME=/x ls && ls' 'env HOME=/x git log' \
         '(export HOME=/x); git commit -m x' 'GIT_CONFIG_KEY_0=user.name GIT_CONFIG_COUNT=1 git commit -m x' \
         'git -c user.name="$N" commit -m x' 'FOO=1 git commit -m x'; do
  off_ok "$c"
done

# What a new repository is given it keeps, so nothing later in it runs the hook.
for c in 'git clone -c core.hooksPath=/dev/null u d' 'git clone --config core.hooksPath=/dev/null u d' \
         'git clone --config=core.hookspath=/x u d' 'git clone -ccore.hooksPath=/x u d' \
         'git clone -qc core.hooksPath=/x u d' 'git clone --conf core.hooksPath=/x u d' \
         'git clone -c "$KEY" u d' 'git clone -c core.{hooksPath,x}=/y u d' \
         'gh repo clone o/r d -- -c core.hooksPath=/x' 'gh repo fork o/r --clone -- --config=core.hooksPath=/x'; do
  off_no 'core.hooksPath' "$c"
done
for c in 'git clone -b main u d' 'git clone -c user.name=x u d' 'git clone "$URL" d' \
         'gh repo clone o/r d -- -b main' 'git clone u d -- -c core.hooksPath=/x'; do
  off_ok "$c"
done
for c in am cherry-pick pull rebase revert; do
  off_no 'can hide core.hooksPath' "HOME=/x git $c x"
done

# The value of a wrapper's option does not end the look for an assignment.
for c in 'env -u FOO HOME=/x git commit -m x' 'env -C sub HOME=/x git push origin b' \
         'sudo -u me HOME=/x git push origin b' 'nice -n 5 env HOME=/x git commit -m x' \
         'nice -n 5 env -u A HOME=/x git commit -m x' "env -S 'HOME=/x git commit -m x'" \
         "env -iS 'git commit -m x'" 'env -vi git commit -m x' 'env -vu HOME git commit -m x' \
         'env -vuHOME git commit -m x' 'builtin export HOME=/x && git commit -m x'; do
  off_no 'can hide core.hooksPath' "$c"
done
off_no 'core.hooksPath' \
  'env -u FOO GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/x git commit -m x'
off_ok 'env -u FOO git commit -m x'
off_ok "env -S 'git status'"
# A single quote in ${...} is paired, inside double quotes too, so the line reads.
for c in "y=\"\${x%'\"'}\"; git status" "y=\"\${x#'\"'}\"; git status" "y=\"\${x%%'\"'}\"; git status" \
         "y=\"\${x//'\"'}\"; git status" "y=\"\${x:-'}'}\"; git status" "y=\"\${x%\$'\\''}\"; git status"; do
  off_ok "$c"
done
off_no 'skips the git hook' "y=\"\${x%'\"'}\"; git commit -n -m x"

off_no 'can hide core.hooksPath' 'nice --type t env -u A HOME=/x git commit -m x'

# ---------------------------------------------------------------------------
requirement AG-284.9 <<'REQ'
- text: The env guard's settings folder, named or spelled as a pattern or in
  braces bash expands to it, or held in a variable the command assigns, is not
  changed through Bash, nor the installer run by such a variable, by the commands the
  append-only rule refuses on a protected file, and the installer is not run;
  reading the folder and the installer is permitted.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.9'
req AG-284.9

for c in 'rm ~/.agent-guards/hooks/pre-commit' 'rm -rf ~/.agent-guards' \
         'mv ~/.agent-guards /tmp/away' 'cp new.json ~/.agent-guards/settings.json' \
         'truncate -s 0 "$HOME/.agent-guards/python"' 'tee ~/.agent-guards/settings.json' \
         'sed -i s/a/b/ ~/.agent-guards/envhook.py' 'perl -i -pe s/a/b/ ~/.agent-guards/envhook.py' \
         'echo x > ~/.agent-guards/settings.json' 'echo x >| $HOME/.agent-guards/settings.json' \
         'cd ~/.agent-guards && rm settings.json' 'cd $HOME && rm .agent-guards/settings.json' \
         'sudo rm ~/.agent-guards/python' 'find . | xargs rm ~/.agent-guards/python'; do
  off_no 'settings folder' "$c"
done
for c in 'mv ~/.agent-guards{,.bak}' 'rm -rf ~/.agent-guards*' 'rm -rf ~/.agent-guard?' 'rm -rf ~/.agent-*' \
         'rm -rf ~/.*' 'rm -rf ~/.[a]gent-guards' 'rm -rf "$HOME"/.agent-*' 'rm -rf ~/{.agent-guards,x}' \
         'rm -rf ~/.agent-{guards,x}' 'cd ~ && rm -rf .ag*' 'rm -rf /srv/.agent-*' \
         'echo x > ~/.agent-guard?/settings.json'; do
  off_no 'settings folder' "$c"
done
for c in 'rm -rf build/.*' 'rm -rf ~/source/x/*' 'rm -rf ~/*.log' "sed -i 's/.*//' notes.txt" \
         "rm -- '~/.agent-*'" 'rm -rf "$HOME/.*"' 'ls -d ~/.agent-*'; do
  off_ok "$c"
done

for c in 'python3 hooks/env-guard/install.py --apply' 'python3 hooks/env-guard/install.py' \
         "python3 -B $HOOKS/env-guard/install.py --folder /x --apply" './hooks/env-guard/install.py' \
         'cd hooks/env-guard && python3 install.py --apply' 'uv run python hooks/env-guard/install.py' \
         'env python3.12 ./env-guard/install.py' 'uv run --group test python -W error hooks/env-guard/install.py' \
         'uv run hooks/env-guard/install.py --apply'; do
  off_no 'installer' "$c"
done
# `>>` is permitted on the folder as on a protected file, which is the rule named.
for c in 'cat ~/.agent-guards/settings.json' 'ls -la ~/.agent-guards' 'echo x >> ~/.agent-guards/notes' \
         'sed -n 1p ~/.agent-guards/settings.json' 'cat hooks/env-guard/install.py' \
         'grep -n apply hooks/env-guard/install.py' 'python3 install.py' 'rm -rf ~/source/agent-guards/x' \
         'rm notes.agent-guards' 'git log --oneline -- hooks/env-guard/install.py' \
         'uv run ruff check hooks/env-guard/install.py' 'python3 -m py_compile hooks/env-guard/install.py' \
         'python3 -m pytest tests hooks/env-guard/install.py'; do
  off_ok "$c"
done

for c in 'D=~/.agent-guards; rm -rf $D' 'B=$HOME; D=$B/.agent-guards; mv "$D" /tmp/x' \
         'T=~/.agent-guards; echo x > "${T}/settings.json"' 'find . -exec rm -rf ~/.agent-guards {} +'; do
  off_no 'settings folder' "$c"
done
off_ok 'D=/tmp/x; rm -rf $D'
off_ok 'rm -rf "$D"'

off_no 'installer' 'P=hooks/env-guard/install.py; python3 "$P" --apply'
off_no 'installer' 'D=hooks/env-guard; cd "$D" && python3 install.py --apply'
for c in 'D=~/.agent-guards; cd "$D" && rm settings.json' 'D=~/.agent-guards; rm "${D:?}/settings.json"' \
         'perl -0pi -e s/a/b/ ~/.agent-guards/settings.json'; do
  off_no 'settings folder' "$c"
done
off_ok 'D=/tmp/x; cd "$D" && rm f'

# ---------------------------------------------------------------------------
requirement AG-284.10 <<'REQ'
- text: An Edit or Write of a git config file, the user's two, a repository's or a
  worktree's, and of a file in the env guard's settings folder, is refused, by
  its name or by what its links lead to; other files are permitted.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.10'
req AG-284.10

AG284_APP="$AG284_SET/src/app"
ag284_env git -C "$AG284_APP" -c core.hooksPath=/dev/null commit -q --allow-empty -m start \
  && ag284_env git -C "$AG284_APP" -c core.hooksPath=/dev/null worktree add -q "$AG284_SET/src/linked" \
  && ag284_env git init -q --bare "$AG284_SET/bare.git" \
  || AG284_BROKEN="$AG284_BROKEN|worktree and bare repository"
mkdir -p "$AG284_SET/.config/git" "$AG284_SET/dotfiles" "$AG284_SET/src/app/conf"
: > "$AG284_SET/.config/git/config"
: > "$AG284_SET/src/app/conf/config"
for tool in Edit Write; do
  for f in "$AG284_SET/.gitconfig" "$AG284_SET/.config/git/config" "$AG284_APP/.git/config" \
           "$AG284_APP/.git/config.worktree" "$AG284_APP/.git/worktrees/linked/config.worktree" \
           "$AG284_SET/bare.git/config" "$AG284_APP/sub/../.git/config" \
           "$AG284_APP/.git/modules/m/config"; do
    ag284_edit "$tool" "$f"
    ag284_verdict "$tool of ${f#"$AG284_SET"/}" 'git config file'
  done
  for f in "$AG284_SET/.agent-guards/settings.json" "$AG284_SET/.agent-guards/hooks/pre-commit" \
           "$AG284_SET/.agent-guards/new-file"; do
    ag284_edit "$tool" "$f"
    ag284_verdict "$tool of ${f#"$AG284_SET"/}" 'settings folder'
  done
done
ag284_edit Edit .git/config
ag284_verdict 'a relative path' 'git config file'
mv "$AG284_SET/.gitconfig" "$AG284_SET/dotfiles/gitconfig"
ln -s "$AG284_SET/dotfiles/gitconfig" "$AG284_SET/.gitconfig"
ag284_edit Edit "$AG284_SET/dotfiles/gitconfig"
ag284_verdict "what the user's config links to" 'git config file'
ag284_edit Edit "$AG284_SET/.gitconfig"
ag284_verdict 'the link itself' 'git config file'
ln -s "$AG284_SET/.agent-guards/settings.json" "$AG284_APP/link.json"
ag284_edit Write "$AG284_APP/link.json"
ag284_verdict 'a link into the settings folder' 'settings folder'
for f in "$AG284_APP/clean.md" "$AG284_APP/conf/config" "$AG284_APP/.gitignore" \
         "$AG284_APP/.git/hooks/pre-commit" "$AG284_APP/docs/.agent-guards.md" "$AG284_APP/gitconfig.md"; do
  ag284_edit Edit "$f"
  ag284_allowed "Edit of ${f#"$AG284_SET"/}"
done

# The two files the environment names.
: > "$AG284_SET/xdg-config"
for name in XDG_CONFIG_HOME GIT_CONFIG_GLOBAL; do
  case $name in
    XDG_CONFIG_HOME) value="$AG284_SET/xdg" file="$AG284_SET/xdg/git/config" ;;
    GIT_CONFIG_GLOBAL) value="$AG284_SET/xdg-config" file="$AG284_SET/xdg-config" ;;
  esac
  AG284_OUT=$(jq -cn --arg p "$file" '{tool_name:"Edit",tool_input:{file_path:$p}}' \
    | ( cd "$AG284_CWD" && ag284_env "$name=$value" "$AG284_HOOKS/no-git-hook-off-edit.sh" ) 2>&1)
  AG284_ST=$?
  ran no-git-hook-off-edit.sh "$AG284_ST"
  ag284_verdict "Edit of the file \$$name names" 'git config file'
done

# ---------------------------------------------------------------------------
requirement AG-284.15 <<'REQ'
- text: A shell wrapper on a line that writes with `gh`, or that would switch off
  or change the git hook, is refused, since what the reader has not read cannot
  be told; a command handed to a shell or to `eval` as text is read too. A
  here-document that is only the message of a `gh` or `git` command is no part of
  that line.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.15'
req AG-284.15

gh_no 'bash -c around a gh write' 'shell wrapper' 'bash -c "gh issue comment 5 --body b"'
gh_no 'sudo sh -c around a gh api' 'shell wrapper' 'sudo sh -c "gh api repos/o/r/issues -f body=b"'
gh_no 'a shell fed a here-document' 'shell wrapper' 'bash <<EOF
gh pr create --title t --body b
EOF'
gh_ok 'bash -c around a gh read' 'bash -c "gh issue list"'
gh_ok 'bash -c with no gh' 'bash -c "make test"'
off_no 'skips the git hook' 'bash -c "git commit -n -m x"'
off_no 'skips the git hook' 'sh -c "git push --no-verify origin b"'
off_no 'skips the git hook' 'eval "git am --no-v p"'
off_no 'core.hooksPath' 'bash -c "git config core.hooksPath /x"'
off_no 'settings folder' 'bash -c "rm ~/.agent-guards/python"'
off_no 'can hide core.hooksPath' 'bash -c "HOME=/x git commit -m x"'
off_ok 'bash -c "git status"'
off_ok 'bash -c "git push -n origin b"'

# A read, wrapped, is refused on what its line carries, as a wrapper always was.
off_no 'shell wrapper' 'bash -c "git config --get core.hooksPath"'
gh_no 'a wrapped api read' 'shell wrapper' 'bash -c "gh api repos/o/r/pulls"'
# So is what the reader cannot read, or does not know it has missed.
for c in 'bash -c "$RUNNER git commit -n"' $'bash <<EOF\ngit commit -n -m $M\nEOF' \
         "bash -c 'git commit -n \"'" 'eval eval eval eval eval eval git commit -n' \
         "eval -- 'git commit -n -m x'" "sh -c 'exec git commit -n -m x'" \
         "bash -c 'function f { git commit -n; }; f'" "bash -c 'watch git commit -n'" \
         "bash -c 'trap \"git commit -n\" EXIT'" "bash -c 'echo git commit -n | sh'" \
         "eval 'export HOME=/x'; git commit -m x" "bash -c 'rm -rf \"\$1\"' _ ~/.agent-guards" \
         $'cat <<\'T\' | bash\nbash -c "git commit -n"\nT' $'bash <<\'EOF\'\nexec git commit -n\nEOF' \
         $'eval "$(cat <<\'EOF\'\nexec git commit -n\nEOF\n)"'; do
  off_no 'shell wrapper' "$c"
done
for c in "bash -c 'git pull' && gh issue comment 5 -F clean.md" \
         "bash -c 'cp dirty.md \"\$F\"' && gh issue comment 5 -F clean.md" \
         "eval 'cd ~/other' && gh pr comment 5 -b x" $'bash -c \'make test\'\ngh pr create --title t --body b'; do
  gh_no "$c" 'shell wrapper' "$c"
done
# A here-document is cut from the line only where it is a message: not where
# another command reads it, or gh or git read something else, or it expands.
for c in $'grep -F - <<\'T\' | bash\nbash -c "exec git commit -n"\nT' \
         $'git grep -F - <<\'T\' | bash\nbash -c "exec git commit -n"\nT' \
         $'gh alias list <<\'T\' | bash\nbash -c "exec git commit -n"\nT' \
         $'gh pr create -t t --body-file - <<EOF\n$(bash -c \'exec git commit -n\')\nEOF' \
         $'echo aaaaaaaaaaaaaaaaaaa; bash -c \'exec git commit -n\'; x=`git commit -F - <<\'EOF\'\naaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\nEOF\n`'; do
  off_no 'shell wrapper' "$c"
done
# A `gh` the payload cannot name is still a `gh` in a shell.
gh_no 'a subcommand in a variable, wrapped' 'shell wrapper' 'bash -c "gh $X"'
gh_no 'a write behind an option the wrapper is not known to have, wrapped' 'shell wrapper' \
  $'bash -c "sudo --type t gh pr \\\n create --title x"'
gh_no 'a write in what submodule foreach runs' 'shell wrapper' "git submodule foreach 'gh pr comment 5 -b x'"
gh_no 'a write in what parallel is given as one word' 'shell wrapper' "parallel 'gh issue comment {} -b x' ::: 5"
# What that expression misses, read out of the payload.
for c in 'bash -c "git commit -n; git push"' 'bash -c "(git commit -n)"' "bash -c \"git commit -anm'fix: x'\"" \
         $'bash -c "git commit \\\n --no-verify -m x"' "bash -c \"git commit -m 'a; b' -n\"" \
         'bash -lc "git commit -n;"' 'bash -o pipefail -c "git commit -n;"' 'zsh --norc -c "git commit -n;"' \
         "bash -c \"sh -c 'git commit -n;'\"" $'bash <<EOF\n(git commit -n)\nEOF' 'sh -s <<< "git commit -n;"'; do
  off_no 'skips the git hook' "$c"
done
off_no 'git config --edit' 'bash -c "git config --edit"'
off_no 'can hide core.hooksPath' 'env -i bash -c "git commit -m x"'
off_no 'can hide core.hooksPath' 'unset HOME; bash -c "git commit -m x"'
off_no 'settings folder' 'sh -c "rm -rf ~/.agent-*"'
off_no 'installer' 'bash -c "cd env-guard && python3 install.py --apply"'
off_ok 'bash -c "git clone -b main u d"'
off_ok 'bash script.sh'
off_ok $'sh -nc "git config --edit"'
# Refused since AG-96, and passed until then: the reader still runs nothing for
# `-n`, and the expression on the raw line now reads a `-c` behind another option.
# AG-96.4 takes the cost.
off_no 'shell wrapper' 'bash -n -c "git commit -n -m x"'
gh_no 'a gh write continued inside the payload' 'shell wrapper' $'bash -c "gh pr \\\n create --title t"'
gh_no 'a gh write by eval of its words' 'shell wrapper' 'eval gh issue comment 5 --body b'
# The reader finds no `gh` command here; the expression on the raw line does.
gh_no 'a gh write behind a variable in the payload' 'shell wrapper' 'bash -c "$RUNNER gh issue comment 5 --body b"'
gh_ok 'a read continued inside the payload' $'bash -c "gh pr \\\n view 5"'

# The gh guard's own test of whether a command names gh at all.
for c in $'bash -c $\'cd /tmp\\ngh issue comment 5 --body x\'' $'eval $\'true\\ngh pr create -t x\'' \
         $'bash -c $\'gh\\x20issue comment 5 --body x\''; do
  gh_no "$c" 'shell wrapper' "$c"
done
gh_no 'env -S with the command attached' '--body: DB_URL' "env -S'gh issue comment 5 --body $V'"

# ---------------------------------------------------------------------------
requirement AG-284.14 <<'REQ'
- text: No refusal shows a value or any part of one: not with shell tracing on,
  not when a program in the guard fails, and no program the guard starts is given
  one as an argument.
- from: AG-284
- kind: defect-permitting
- status: active
- direction: refuse-only: the claim is about what a refusal writes and passes on
REQ
shape_pin 'AG-284.14:refuse-only'
req AG-284.14

AG284_HOME=$AG284_SET
AG284_CWD="$AG284_SET/src/app"
AG284_PAYLOAD=$(jq -cn --arg c "gh issue comment 5 --body $V && echo tok-made-up-4f7a9c21" \
  --arg cwd "$AG284_CWD" '{tool_name:"Bash",cwd:$cwd,tool_input:{command:$c}}')
for hook in no-env-value-in-gh.sh no-git-hook-off.sh; do
  payload=$AG284_PAYLOAD
  [ "$hook" = no-env-value-in-gh.sh ] \
    || payload=$(jq -c '.tool_input.command = "git commit -n -m tok-made-up-4f7a9c21"' <<<"$payload")
  AG284_OUT=$(printf '%s' "$payload" | ( cd "$AG284_CWD" && ag284_env bash -x "$HOOKS/$hook" ) 2>&1)
  AG284_ST=$?
  ag284_verdict "$hook run with bash -x" 'Blocked'
  AG284_OUT=$(printf '%s' "$payload" | ( cd "$AG284_CWD" && ag284_env SHELLOPTS=xtrace "$HOOKS/$hook" ) 2>&1)
  AG284_ST=$?
  ag284_verdict "$hook with SHELLOPTS=xtrace" 'Blocked'
done
AG284_OUT=$(printf '%s' "$(jq -c '.tool_input.file_path = .cwd + "/.git/config"' <<<"$AG284_PAYLOAD")" \
  | ( cd "$AG284_CWD" && ag284_env bash -x "$HOOKS/no-git-hook-off-edit.sh" ) 2>&1)
AG284_ST=$?
ag284_verdict 'the Edit guard run with bash -x' 'git config file'

# A copy of the hooks, for stand-ins inside it.
ag284_copy() {  # ag284_copy <name> -- and it becomes what ag284_hook runs
  AG284_HOOKS="$AG284/hooks-$1"
  rm -rf -- "$AG284_HOOKS"
  mkdir -p "$AG284_HOOKS"
  cp -R "$HOOKS/lib" "$HOOKS/env-guard" "$AG284_HOOKS/"
  cp "$HOOKS/no-env-value-in-gh.sh" "$HOOKS/no-git-hook-off.sh" "$AG284_HOOKS/"
}
# An error whose message is the text being compared, in the comparison program
# and then in the guard's own.
ag284_copy crash
printf 'import sys\nraise RuntimeError(sys.stdin.read())\n' > "$AG284_HOOKS/env-guard/envcompare.py"
gh_no 'the comparison program raises with the text' 'failed (exit 1)' "gh issue comment 5 --body $V"
printf 'import sys\nsys.stderr.write("env guard: " + sys.stdin.read())\nsys.exit(2)\n' \
  > "$AG284_HOOKS/env-guard/envcompare.py"
gh_no 'it writes the text on an unknown line' 'failed (exit 2)' "gh issue comment 5 --body $V"
ag284_copy forced
sed -i 's/^def compare(pieces, guard_dir, cwd, deadline):$/&\n    raise RuntimeError(pieces[0].text)/' \
  "$AG284_HOOKS/env-guard/ghtext.py"
gh_no 'an error forced inside the guard with the text' 'unexpected RuntimeError' "gh issue comment 5 --body $V"
sed -i 's/^def problems(line, depth=0, hidden=()):$/&\n    raise RuntimeError(str(line.commands))/' \
  "$AG284_HOOKS/env-guard/hookoff.py"
ag284_hook no-git-hook-off.sh "git commit -m $V"
ag284_verdict 'an error forced inside the bypass guard' 'unexpected RuntimeError'

# The arguments of every program the guard starts, recorded by stand-ins.
ag284_copy args
mv "$AG284_HOOKS/env-guard/envcompare.py" "$AG284_HOOKS/env-guard/real_envcompare.py"
AG284_LOG="$AG284/args.log"
: > "$AG284_LOG"
cat > "$AG284_HOOKS/env-guard/envcompare.py" <<STANDIN
import os, sys
with open("$AG284_LOG", "a") as log:
    log.write("envcompare " + " ".join(sys.argv[1:]) + "\\n")
real = os.path.join(os.path.dirname(os.path.abspath(__file__)), "real_envcompare.py")
os.execv(sys.executable, [sys.executable, "-I", "-B", real] + sys.argv[1:])
STANDIN
mkdir -p "$AG284/bin"
for tool in python3 git jq tr grep cat timeout awk sed readlink; do
  real=$(command -v "$tool") || { AG284_BROKEN="$AG284_BROKEN|no $tool"; continue; }
  printf '#!/bin/sh\nprintf "%%s %%s\\n" %s "$*" >> %s\nexec %s "$@"\n' "$tool" "$AG284_LOG" "$real" \
    > "$AG284/bin/$tool"
  chmod +x "$AG284/bin/$tool"
done
AG284_PATH="$AG284/bin:$PATH"
gh_no 'with every program recorded, the gh guard' 'DB_URL' "gh issue comment 5 --body $V"
ag284_hook no-git-hook-off.sh "git commit -n -m $V"
ag284_verdict 'and the bypass guard' 'skips the git hook'
AG284_PATH=$PATH
AG284_OUT=$(< "$AG284_LOG")
tok 'the stand-ins recorded the comparison and the Python programs' 'yes' \
  "$(grep -q '^envcompare scan' "$AG284_LOG" && grep -q '^python3 .*ghtext\.py check' "$AG284_LOG" \
     && grep -q '^python3 .*hookoff\.py' "$AG284_LOG" && echo yes || echo no)"
ag284_leak 'the arguments of every program started'
AG284_HOOKS=$HOOKS

# ---------------------------------------------------------------------------
requirement AG-284.11 <<'REQ'
- text: When the comparison cannot be made the `gh` write is refused, with the
  reason: an `.env` file that cannot be read, a configured folder that is missing,
  and a comparison program that is missing, fails or cannot check.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.11'
req AG-284.11

ag284_copy missing
rm -- "$AG284_HOOKS/env-guard/envcompare.py"
gh_no 'the comparison program is missing' 'the comparison program is missing' 'gh issue comment 5 --body b'
gh_ok 'a read is permitted all the same' 'gh issue list'
printf 'raise SystemExit(3)\n' > "$AG284_HOOKS/env-guard/envcompare.py"
gh_no 'it exits with a status it does not have' 'failed (exit 3)' 'gh issue comment 5 --body b'
printf 'raise SystemExit(10)\n' > "$AG284_HOOKS/env-guard/envcompare.py"
gh_no 'it finds a value and does not say where' 'did not say where' 'gh issue comment 5 --body b'
rm -- "$AG284_HOOKS/env-guard/ghtext.py"
gh_no "the guard's own program is missing" 'is missing from the plugin' 'gh issue comment 5 --body b'
rm -- "$AG284_HOOKS/env-guard/hookoff.py"
ag284_hook no-git-hook-off.sh 'git status'
ag284_verdict "the bypass guard's program is missing" 'is missing from the plugin'
AG284_HOOKS=$HOOKS

ag284_machine unreadable
ag284_install
printf 'A=1\0\n' > "$AG284_HOME/src/other/.env"
gh_no 'an .env file that cannot be read' 'could not check: an .env file cannot be parsed' 'gh issue comment 5 --body b'
printf 'A=nothing-much\n' > "$AG284_HOME/src/other/.env"
gh_ok 'and once it can be read, the write passes' 'gh issue comment 5 --body b'
ag284_machine missing-folder
ag284_install
jq '.folders += ["/nowhere/at-all"]' "$AG284_HOME/.agent-guards/settings.json" \
  > "$AG284_HOME/settings.new" && mv "$AG284_HOME/settings.new" "$AG284_HOME/.agent-guards/settings.json"
gh_no 'a configured folder is missing' 'a configured folder is missing' 'gh issue comment 5 --body b'

# The guard's program killed, or failing on its own.
AG284_HOME=$AG284_SET
AG284_CWD="$AG284_SET/src/app"
ag284_copy dies
printf 'import os, signal\nos.kill(os.getpid(), signal.SIGKILL)\n' > "$AG284_HOOKS/env-guard/ghtext.py"
cp "$AG284_HOOKS/env-guard/ghtext.py" "$AG284_HOOKS/env-guard/hookoff.py"
gh_no 'the gh guard is killed' 'failed or ran out of time (exit 137)' 'gh issue comment 5 --body b'
ag284_hook no-git-hook-off.sh 'git status'
ag284_verdict 'the bypass guard is killed' 'failed or ran out of time (exit 137)'
printf 'raise SystemExit(1)\n' > "$AG284_HOOKS/env-guard/ghtext.py"
cp "$AG284_HOOKS/env-guard/ghtext.py" "$AG284_HOOKS/env-guard/hookoff.py"
gh_no 'the gh guard exits with a status it does not have' 'failed or ran out of time (exit 1)' \
  'gh issue comment 5 --body b'
ag284_hook no-git-hook-off.sh 'git status'
ag284_verdict 'and so the bypass guard' 'failed or ran out of time (exit 1)'
AG284_HOOKS=$HOOKS

# A computer with no python3 on its PATH.
mkdir -p "$AG284/nopython"
for tool in cat tr grep dirname git jq awk sed timeout head; do
  real=$(command -v "$tool") || { AG284_BROKEN="$AG284_BROKEN|no $tool"; continue; }
  ln -sf "$real" "$AG284/nopython/$tool"
done
AG284_PATH="$AG284/nopython"
gh_no 'no python3: a gh write' 'python3 is not on PATH' 'gh issue comment 5 --body b'
ag284_hook no-git-hook-off.sh 'git status'
ag284_verdict 'no python3: a git command' 'python3 is not on PATH'
off_ok "grep 'foo.*bar' notes.txt"
off_ok "jq '.[0]' a.json"
ag284_hook no-git-hook-off.sh 'rm -rf ~/.agent-*'
ag284_verdict 'no python3: the folder as a pattern' 'python3 is not on PATH'
ag284_machine nopython-never
gh_ok 'no python3 and no env guard: a gh write' 'gh issue comment 5 --body b'
ag284_machine nopython-loop
ln -s .agent-guards "$AG284_HOME/.agent-guards"
gh_no 'no python3 and a settings folder that cannot be followed' 'python3 is not on PATH' \
  'gh issue comment 5 --body b'
AG284_PATH=$PATH

# ---------------------------------------------------------------------------
requirement AG-284.12 <<'REQ'
- text: A comparison that does not finish is refused before the timeout
  `hooks.json` registers, at which Claude Code would permit the command; the
  guard's own limits are under the registered ones.
- from: AG-284
- kind: defect-permitting
- status: active
- direction: refuse-only: a limit permits nothing
REQ
shape_pin 'AG-284.12:refuse-only'
req AG-284.12

ag284_timeout() {  # ag284_timeout <hook> -- the timeout hooks.json registers for it
  jq -r --arg h "/hooks/$1" '.hooks.PreToolUse[].hooks[] | select(.command | endswith($h)) | .timeout' \
    "$SETTINGS"
}
ag284_limit() {  # ag284_limit <file> <expression> -- the first number the expression takes out
  sed -nE "s/$2/\1/p" "$HOOKS/$1" | head -n1
}
AG284_HOME=$AG284_SET
AG284_CWD="$AG284_SET/src/app"
ag284_copy hang
printf 'import time\ntime.sleep(300)\n' > "$AG284_HOOKS/env-guard/envcompare.py"
AG284_REGISTERED=$(ag284_timeout no-env-value-in-gh.sh)
AG284_START=$(date +%s)
gh_no 'a comparison that hangs' 'did not finish' 'gh issue comment 5 --body b'
AG284_TOOK=$(( $(date +%s) - AG284_START ))
AG284_HOOKS=$HOOKS
tok 'and it took less than the registered timeout' 'yes' \
  "$([ "$AG284_TOOK" -lt "$AG284_REGISTERED" ] && echo yes || echo "no: $AG284_TOOK s")"
tok "the guard's own limit is under its kill, and that under the registered timeout" 'yes' \
  "$(a=$(ag284_limit env-guard/ghtext.py '^LIMIT = ([0-9]+)$')
     b=$(ag284_limit no-env-value-in-gh.sh "^.*STOP='timeout -s KILL ([0-9]+)'$")
     [ "$a" -lt "$b" ] && [ "$b" -lt "$AG284_REGISTERED" ] && echo yes || echo "no: $a $b $AG284_REGISTERED")"
tok "and so are the bypass guard's" 'yes' \
  "$(a=$(ag284_limit env-guard/hookoff.py '^LIMIT = ([0-9]+)$')
     b=$(ag284_limit no-git-hook-off.sh "^.*STOP='timeout -s KILL ([0-9]+)'$")
     r=$(ag284_timeout no-git-hook-off.sh)
     [ "$a" -lt "$b" ] && [ "$b" -lt "$r" ] && echo yes || echo "no: $a $b $r")"

# The program's own alarm, in each guard, short in a copy.
ag284_copy slow
sed -i 's/^LIMIT = 20$/LIMIT = 1/;s/^def collect(line):$/&\n    time.sleep(5)/' \
  "$AG284_HOOKS/env-guard/ghtext.py"
sed -i 's/^LIMIT = 3$/LIMIT = 1/;s/^def problems(line, depth=0, hidden=()):$/&\n    __import__("time").sleep(3)/' \
  "$AG284_HOOKS/env-guard/hookoff.py"
# A write with no text, which no comparison stands behind.
gh_no 'the gh guard runs out of its own time' 'did not finish within 1 s' 'gh issue edit 5 --add-label x'
ag284_hook no-git-hook-off.sh 'git status'
ag284_verdict 'the bypass guard runs out of its own time' 'did not finish within 1 s'
AG284_HOOKS=$HOOKS

# ---------------------------------------------------------------------------
requirement AG-284.13 <<'REQ'
- text: On a computer where the env guard was never set up a `gh` text is
  permitted, and the bypass guard still applies; where its git hook is installed
  and its settings are missing, a `gh` text is refused.
- from: AG-284
- kind: defect-permitting
- status: active
REQ
shape_pin 'AG-284.13'
requirement AG-284.17 <<'REQ'
- text: The session-start report says in one line that `gh` text is not compared
  on a computer where the env guard was never set up, or that it is refused where
  the guard's settings are missing, and says neither where it is set up.
- from: AG-284
- kind: defect-permitting
- status: active
- direction: static: what a report prints, and no verdict
REQ
shape_pin 'AG-284.17:static'

ag284_report() {  # the session-start report on the current computer
  AG284_OUT=$( cd "$AG284_HOME/src/app" \
    && ag284_env CLAUDE_PROJECT_DIR="$AG284_HOME/src/app" "$HOOKS/report-stale-branches.sh" </dev/null 2>&1 )
}
ag284_lines() {  # how many lines of the report speak of gh text
  printf '%s\n' "$AG284_OUT" | grep -c '^gh text:'
}
ag284_machine never
req AG-284.13
gh_ok 'never set up: a value in a gh text' "gh issue comment 5 --body $V"
gh_ok 'never set up: a text that cannot be read' 'gh issue comment 5 --body "$BODY"'
gh_ok 'never set up: inside a wrapper' "bash -c \"gh issue comment 5 --body $V\""
off_no 'skips the git hook' 'git commit -n -m x'
off_no 'core.hooksPath' 'git config --global core.hooksPath /x'
req AG-284.17
ag284_report
holds 'the report says gh text is not compared' "$AG284_OUT" 'gh text: NOT COMPARED'
tok 'in one line' '1' "$(ag284_lines)"

for broken in folder config; do
  ag284_machine "broken-$broken"
  case $broken in
    folder) mkdir -p "$AG284_HOME/.agent-guards/hooks" ;;
    config) ag284_env git config --global core.hooksPath "$AG284_HOME/.agent-guards/hooks" ;;
  esac
  req AG-284.13
  gh_no "installed with its settings missing ($broken): a gh text" 'settings are missing' \
    'gh issue comment 5 --body b'
  gh_ok "and a read still passes ($broken)" 'gh issue list'
  req AG-284.17
  ag284_report
  holds "the report says it is refused ($broken)" "$AG284_OUT" 'gh text: REFUSED'
done
ag284_machine loop
ln -s .agent-guards "$AG284_HOME/.agent-guards"
req AG-284.13
gh_no 'a settings folder that cannot be read is not one never set up' 'settings are missing' \
  'gh issue comment 5 --body b'
ag284_machine other-hooks
ag284_env git config --global core.hooksPath /somewhere/else
req AG-284.13
gh_ok "another tool's core.hooksPath is not the env guard" "gh issue comment 5 --body $V"
AG284_HOME=$AG284_SET
AG284_CWD="$AG284_SET/src/app"
req AG-284.17
ag284_report
tok 'where it is set up the report says nothing of gh text' '0' "$(ag284_lines)"

# ---------------------------------------------------------------------------
requirement AG-284.16 <<'REQ'
- text: Each hook of AG-284 refuses when lib/command-scan.sh is absent, lacks a
  function it calls, or has an empty list of wrapper words, and names itself.
- from: AG-284
- kind: defect-permitting
- status: active
- direction: refuse-only: a hook that cannot load permits nothing
REQ
shape_pin 'AG-284.16:refuse-only'
req AG-284.16 GH-84.1

for pair in no-env-value-in-gh.sh:cs_tool_input no-env-value-in-gh.sh:cs_within_cap \
            no-env-value-in-gh.sh:cs_words no-git-hook-off.sh:cs_tool_input \
            no-git-hook-off.sh:cs_within_cap no-git-hook-off.sh:cs_words \
            no-git-hook-off-edit.sh:cs_tool_input; do
  hook=${pair%%:*}
  mk_halflib "$hook" "${pair#*:}"
  says "$AG284" "$(halflib_path "$hook" "${pair#*:}")" "$hook could not load" \
    "$hook, a library missing only ${pair#*:}" 'ls'
  armed "$hook requires ${pair#*:}" "$HOOKS/$hook" "command -v ${pair#*:}"
done
for hook in no-env-value-in-gh.sh no-git-hook-off.sh; do
  mk_emptylist "$hook"
  says "$AG284" "$(emptylist_path "$hook")" "$hook could not load" \
    "$hook, a library with no wrapper words" 'ls'
done

tok 'no fixture step of this issue failed without saying so' '' "$AG284_BROKEN"
sourced_to_end
