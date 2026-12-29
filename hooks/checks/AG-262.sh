#!/bin/bash
# THE ISSUE FILE OF AG-262: what opt-in.sh says to commit where .claude is a
# symbolic link.
#
# Why: it ended with "Commit .claude/settings.json and the workflow." git adds
# nothing beyond a symbolic link, so that command stages nothing, and committing
# the file the link leads to, the natural next step, succeeds and leaves a clone
# with no settings.
#
# WHAT IS DRIVEN is tools/opt-in.sh, in fixture repositories, by the fixtures of
# the driver's prelude and the helpers of the library that AG-250 wrote for it.
# What it lists is then committed, AND NOTHING ELSE, each path read off the
# output, and check-config.sh is asked of a clone.

section "=== issue AG-262: opt-in.sh says what to commit when .claude is a link ==="

requirement AG-262 <<'REQ'
- text: Where `.claude` is a symbolic link, the "Left for you" block `opt-in.sh`
  prints on every successful run lists what has to be committed for a clone to
  have the settings, in place of `.claude/settings.json`: every link followed on
  the way, a parent folder in a target included; the settings file at the path
  they lead to; the workflow; and, for each folder the path steps back out of
  with `..`, what keeps it. Where something git tracks keeps it, that is named:
  at least one file in it, with a tracked one as the example, or else a
  tracked repository there. Where nothing tracked does, no untracked file is
  named: at least one file in it that the person chooses, not one inside a
  repository there; or, where a commit would hold only repositories there, one
  of them, the folder itself where it is one. An entry that is only meant to be
  added (`git add -N`) is not yet tracked here: no commit holds it.
  A folder is not named when it is `.git`, or holds another such folder, a link
  of the list, the settings file, or `guards.yml` where no other workflow makes
  the call. Where another one does, a folder holding that workflow is named all
  the same: "the workflow" does not say which it is. Nothing is listed twice.
  Where `.claude` is an ordinary
  folder or is not there, the block says to commit `.claude/settings.json` and
  the workflow. The time it takes does not grow with the square of the number
  of files deleted from a folder the path passes through.
- from: AG-262
- kind: defect-permitting
- status: active
- direction: static: it drives opt-in.sh in fixture repositories, reads the
  list it prints, commits what the list names, and runs check-config.sh on a
  clone
- note: "The workflow" is not named by path. Which workflow it means where
  another one already makes the call is left as it was.
REQ
shape_pin 'AG-262:static'
req AG-262

# The items of the list, one a line, in the order printed.
ag262_list() {  # ag262_list <output>
  printf '%s\n' "$1" | sed -n '/^  - .* Commit these instead:$/,/^  - /s/^      //p'
}
# A file in <folder> that a commit can hold, the first git names: what stands for
# the person where the list leaves the choice to them. git names no file of a
# repository there.
ag262_one_file() {  # ag262_one_file <repository> <folder>
  local file
  while IFS= read -r -d '' file; do
    case "$file" in */) continue ;; esac
    if [ -f "$1/$file" ] || [ -L "$1/$file" ]; then printf '%s' "$file"; return; fi
  done < <(ag250_isolated git -C "$1" --literal-pathspecs ls-files -z -c -o --exclude-standard -- "$2")
}
# Commit what the list names, then clone it to <name>.clone and move the original
# away. What `git add` says is not read: it exits 1 on a tracked path that an
# ignore line matches, having staged it, so what it did is read off the clone.
ag262_commit() {  # ag262_commit <name> <list>
  local d="$AG250/$1" item path
  while IFS= read -r item; do
    case "$item" in
      'the link '*) path=${item#the link } ;;
      'the file '*) path=${item#the file } ;;
      'the workflow') path=$AG250_WF ;;
      'at least one file in '*', such as '*', to keep that folder')
        path=${item#*, such as }
        path=${path%, to keep that folder} ;;
      'at least one file in '*' that you choose, not one inside a repository there, to keep that folder')
        path=${item#at least one file in }
        path=$(ag262_one_file "$d" "${path% that you choose, *}") ;;
      'the repository '*', to keep the folder '*)
        path=${item#the repository }
        path=${path%, to keep the folder *} ;;
      *) path=$item ;;
    esac
    ag250_isolated git -C "$d" --literal-pathspecs add -- "$path" >/dev/null 2>&1
  done <<< "$2"
  ag250_commit "$d" >/dev/null 2>&1
  rm -rf -- "$d.clone" "$d.gone"
  ag250_isolated git clone -q "$d" "$d.clone"
  mv -- "$d" "$d.gone"
}
# ag262_case <label> <name> <item>... -- it opts in and lists exactly these, and a
# clone of what they commit has the settings.
ag262_case() {
  local label=$1 name=$2 out list
  shift 2
  out=$(ag250_run "$name")
  tok "$label: it opts in" 'exit 0' "$(printf '%s' "$out" | tail -n 1)"
  list=$(ag262_list "$out")
  tok "$label: the list" "$(printf '%s\n' "$@")" "$list"
  ag262_commit "$name" "$list"
  tok "$label: a clone of what the list commits passes the settings rows" \
    "$AG250_ROWS_OK" "$(ag250_rows "$AG250/$name.clone")"
}
# The line where nothing tracked keeps <folder>.
ag262_chosen() {  # ag262_chosen <folder>
  printf 'at least one file in %s that you choose, not one inside a repository there, to keep that folder' "$1"
}
AG262_LINK='the link .claude'
AG262_FILE='the file shared/settings.json'
AG262_WF='the workflow'

# THE LINKS AND THE FILE.
ag250_links ag262-plain .claude shared
ag262_case 'a link to a folder' ag262-plain "$AG262_LINK" "$AG262_FILE" "$AG262_WF"
ag250_links ag262-chain .claude l2 l2 cfg/real
mkdir -p "$AG250/ag262-chain/cfg/real"
ag262_case 'a chain of links' ag262-chain \
  "$AG262_LINK" 'the link l2' 'the file cfg/real/settings.json' "$AG262_WF"
# `real` is stepped back out of, and holds a link of the list.
ag250_links ag262-parent .claude dir/c dir real real/c ../shared
ag262_case 'a chain through a linked parent folder' ag262-parent \
  "$AG262_LINK" 'the link dir' 'the link real/c' "$AG262_FILE" "$AG262_WF"
ag250_links ag262-top .claude .
ag262_case 'a link to the top folder' ag262-top "$AG262_LINK" 'the file settings.json' "$AG262_WF"

# A FOLDER THE PATH ONLY PASSES THROUGH. One file keeps it.
ag250_links ag262-files .claude d/../shared
mkdir "$AG250/ag262-files/d"
echo f > "$AG250/ag262-files/d/f"
echo g > "$AG250/ag262-files/d/g"
AG262_OUT=$(ag250_run ag262-files)
AG262_FIRST=$(ag262_list "$AG262_OUT")
AG262_OUT=$(ag250_run ag262-files)
tok 'a second run that changes nothing says so' \
  'opt-in: nothing changed: this repository was already opted in' \
  "$(printf '%s' "$AG262_OUT" | sed -n '$!p' | tail -n 1)"
tok 'and it prints the same list' "$AG262_FIRST" "$(ag262_list "$AG262_OUT")"
ag262_case 'a path through a folder of two files' ag262-files \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" "$(ag262_chosen d)"
tok 'a path through a folder of two files: the clone holds one of them' 'd/f' \
  "$(cd "$AG250/ag262-files.clone" && find d -type f | LC_ALL=C sort | paste -sd '|' -)"
# A repository of its own is named as one.
ag250_links ag262-repository .claude nested/../shared
ag250_repo ag262-repository/nested
ag262_case 'a path through a repository' ag262-repository \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository nested, to keep the folder nested'
ag250_links ag262-holds-repository .claude p/../shared
ag250_repo ag262-holds-repository/p/r
ag262_case 'a path through a folder that holds only a repository' ag262-holds-repository \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository p/r, to keep the folder p'
ag250_links ag262-beside-ignored .claude p/../shared
ag250_repo ag262-beside-ignored/p/r
echo x > "$AG250/ag262-beside-ignored/p/junk"
echo 'junk' > "$AG250/ag262-beside-ignored/.gitignore"
ag262_case 'a path through a folder that holds a repository and an ignored file' ag262-beside-ignored \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository p/r, to keep the folder p'
ag250_submodule ag262-submodule sub
mkdir "$AG250/ag262-submodule/shared"
ln -s sub/../shared "$AG250/ag262-submodule/.claude"
ag262_case 'a path through a submodule' ag262-submodule \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository sub, to keep the folder sub'
ag250_submodule ag262-submodule-empty sub
rm -rf "$AG250/ag262-submodule-empty/sub"
mkdir "$AG250/ag262-submodule-empty/sub" "$AG250/ag262-submodule-empty/shared"
ln -s sub/../shared "$AG250/ag262-submodule-empty/.claude"
ag262_case 'a path through a submodule that is not initialised' ag262-submodule-empty \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository sub, to keep the folder sub'
ag250_submodule ag262-holds-submodule was/m
mkdir "$AG250/ag262-holds-submodule/shared"
ln -s was/../shared "$AG250/ag262-holds-submodule/.claude"
ag262_case 'a path through a folder that holds only a submodule' ag262-holds-submodule \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository was/m, to keep the folder was'
# A file in the folder wins over a repository there, whichever git names first,
# tracked or not.
ag250_links ag262-mixed .claude p/../shared
ag250_repo ag262-mixed/p/a
echo z > "$AG250/ag262-mixed/p/z"
ag262_case 'a path through a folder that holds a repository and a file' ag262-mixed \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" "$(ag262_chosen p)"
ag250_submodule ag262-mixed-tracked was/a
mkdir "$AG250/ag262-mixed-tracked/shared"
echo z > "$AG250/ag262-mixed-tracked/was/z"
ag250_isolated git -C "$AG250/ag262-mixed-tracked" add was/z
ln -s was/../shared "$AG250/ag262-mixed-tracked/.claude"
ag262_case 'a path through a folder that holds a submodule and a tracked file' ag262-mixed-tracked \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'at least one file in was, such as was/z, to keep that folder'
# A tracked link to a folder is a file to git, and no repository.
ag250_links ag262-link-kept .claude d/../shared d/link ../shared
ag250_isolated git -C "$AG250/ag262-link-kept" add d
ag262_case 'a path through a folder whose one tracked file is a link to a folder' ag262-link-kept \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'at least one file in d, such as d/link, to keep that folder'
# WHAT GIT TRACKS IS NAMED, AND NOTHING UNTRACKED THAT NEED NOT BE. git lists a
# dotfile first, and a person would commit what the line names.
ag250_links ag262-stray .claude d/../shared
mkdir "$AG250/ag262-stray/d"
echo z > "$AG250/ag262-stray/d/z"
ag250_isolated git -C "$AG250/ag262-stray" add d/z
echo stray > "$AG250/ag262-stray/d/.env"
ag262_case 'a path through a folder with a tracked file and an untracked one' ag262-stray \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'at least one file in d, such as d/z, to keep that folder'
# With nothing tracked there, no file is named at all.
ag250_links ag262-untracked .claude d/../shared
mkdir "$AG250/ag262-untracked/d"
echo s > "$AG250/ag262-untracked/d/.env"
echo r > "$AG250/ag262-untracked/d/README"
ag262_case 'a path through a folder of untracked files' ag262-untracked \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" "$(ag262_chosen d)"
# A tracked submodule keeps the folder by itself, beside a clone or a file that
# is not tracked.
ag250_submodule ag262-stray-clone d/m
ag250_repo ag262-stray-clone/d/stray
mkdir "$AG250/ag262-stray-clone/shared"
ln -s d/../shared "$AG250/ag262-stray-clone/.claude"
ag262_case 'a path through a folder with a submodule and an untracked repository' ag262-stray-clone \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository d/m, to keep the folder d'
ag250_submodule ag262-stray-file d/m
echo s > "$AG250/ag262-stray-file/d/.env"
mkdir "$AG250/ag262-stray-file/shared"
ln -s d/../shared "$AG250/ag262-stray-file/.claude"
ag262_case 'a path through a folder with a submodule and an untracked file' ag262-stray-file \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository d/m, to keep the folder d'
# An entry that is only meant to be added is in the index and in no commit: it
# is not named either, and a tracked submodule beside it is.
ag250_links ag262-intended .claude d/../shared
mkdir "$AG250/ag262-intended/d"
echo s > "$AG250/ag262-intended/d/.env"
ag250_isolated git -C "$AG250/ag262-intended" add -N d
ag262_case 'a path through a folder whose one file is only meant to be added' ag262-intended \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" "$(ag262_chosen d)"
ag250_submodule ag262-intended-beside d/m
echo s > "$AG250/ag262-intended-beside/d/.env"
ag250_isolated git -C "$AG250/ag262-intended-beside" add -N d/.env
mkdir "$AG250/ag262-intended-beside/shared"
ln -s d/../shared "$AG250/ag262-intended-beside/.claude"
ag262_case 'a path through a folder with a submodule and a file only meant to be added' ag262-intended-beside \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository d/m, to keep the folder d'
# Such an entry can be a repository, and then it is named as one, the folder
# itself included: there is no file there to choose. A link to a folder is not.
ag250_links ag262-intended-repository .claude d/../shared
ag250_repo ag262-intended-repository/d
ag250_isolated git -C "$AG250/ag262-intended-repository" add -N d
ag262_case 'a path through a repository that is only meant to be added' ag262-intended-repository \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository d, to keep the folder d'
ag250_links ag262-intended-holds .claude d/../shared
ag250_repo ag262-intended-holds/d/r
ag250_isolated git -C "$AG250/ag262-intended-holds" add -N d/r
ag262_case 'a path through a folder that holds only a repository only meant to be added' ag262-intended-holds \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository d/r, to keep the folder d'
ag250_links ag262-intended-link .claude d/../shared d/link ../shared
ag250_isolated git -C "$AG250/ag262-intended-link" add -N d/link
ag262_case 'a path through a folder whose one entry, only meant to be added, is a link to a folder' ag262-intended-link \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" "$(ag262_chosen d)"
# A file in a merge's conflict is tracked, and is not such an entry.
ag250_links ag262-conflict .claude d/../shared
mkdir "$AG250/ag262-conflict/d"
echo c > "$AG250/ag262-conflict/d/clash"
AG262_BLOB=$(echo m | ag250_isolated git -C "$AG250/ag262-conflict" hash-object -w --stdin)
printf '100644 %s 2\td/clash\n100644 %s 3\td/clash\n' "$AG262_BLOB" "$AG262_BLOB" \
  | ag250_isolated git -C "$AG250/ag262-conflict" update-index --index-info
ag262_case 'a path through a folder whose one file is in conflict' ag262-conflict \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'at least one file in d, such as d/clash, to keep that folder'
# What a commit would drop keeps nothing, so it is not what is named.
ag250_links ag262-dropped .claude was/../shared
mkdir "$AG250/ag262-dropped/was"
echo x > "$AG250/ag262-dropped/was/file"
ag250_isolated git -C "$AG250/ag262-dropped" add was
rm "$AG250/ag262-dropped/was/file"
mkdir "$AG250/ag262-dropped/was/file"
ag250_repo ag262-dropped/was/r
ag262_case 'a path through a folder whose one file is deleted, beside a repository' ag262-dropped \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository was/r, to keep the folder was'
ag250_links ag262-was-file .claude nested/../shared
echo x > "$AG250/ag262-was-file/nested"
ag250_isolated git -C "$AG250/ag262-was-file" add nested
rm "$AG250/ag262-was-file/nested"
ag250_repo ag262-was-file/nested
ag262_case 'a path through a repository where a tracked file was' ag262-was-file \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'the repository nested, to keep the folder nested'

# A FOLDER SOMETHING ELSE ON THE LIST IS IN IS NOT NAMED.
ag250_links ag262-deeper .claude a/b/../../shared
mkdir -p "$AG250/ag262-deeper/a/b"
echo f > "$AG250/ag262-deeper/a/b/f"
ag262_case 'a path through a folder and the one holding it' ag262-deeper \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" "$(ag262_chosen a/b)"
ag250_links ag262-settings-folder .claude shared/../shared
ag262_case 'a path through the folder the settings are in' ag262-settings-folder \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF"
ag250_links ag262-git .claude .git/../shared
ag262_case 'a path through .git' ag262-git "$AG262_LINK" "$AG262_FILE" "$AG262_WF"
ag250_links ag262-workflows .claude .github/workflows/../../shared
mkdir -p "$AG250/ag262-workflows/.github/workflows"
ag262_case 'a path through the folder the workflow is written in' ag262-workflows \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF"
# With another caller no guards.yml is written, so the folder is named.
ag250_links ag262-caller .claude .github/workflows/../../shared
mkdir -p "$AG250/ag262-caller/.github/workflows"
printf "$AG250_CALLER" > "$AG250/ag262-caller/.github/workflows/ci.yml"
ag262_case 'a path through the workflows folder, where another workflow makes the call' ag262-caller \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" "$(ag262_chosen .github/workflows)"

# NOTHING IS LISTED TWICE.
ag250_links ag262-twice .claude d/../d/../l/../l l shared
mkdir "$AG250/ag262-twice/d"
echo f > "$AG250/ag262-twice/d/f"
ag262_case 'a path that passes a folder and a link twice' ag262-twice \
  "$AG262_LINK" 'the link l' "$AG262_FILE" "$AG262_WF" "$(ag262_chosen d)"

# NOTHING ONE FOLDER ANSWERS IS CARRIED TO THE NEXT. The tracked file of the
# first is not named for the second, where nothing is tracked.
ag250_links ag262-named .claude a/../b/../shared
mkdir "$AG250/ag262-named/a" "$AG250/ag262-named/b"
echo x > "$AG250/ag262-named/a/file"
echo y > "$AG250/ag262-named/b/file"
ag250_isolated git -C "$AG250/ag262-named" add a
ag262_case 'a path through a folder with a tracked file, then one without' ag262-named \
  "$AG262_LINK" "$AG262_FILE" "$AG262_WF" 'at least one file in a, such as a/file, to keep that folder' "$(ag262_chosen b)"
# A repository in the first does not keep the empty one after it.
req AG-250.2
ag250_links ag262-carried .claude nested/../empty/../shared
ag250_repo ag262-carried/nested
mkdir "$AG250/ag262-carried/empty"
ag250_refused 'a link through a repository and then an empty folder' ag262-carried \
  '.claude links to nested/../empty/../shared, which goes through empty, and git would commit nothing in that folder'
# Nor does diff-files having answered for the first stand for the second.
ag250_links ag262-unanswered .claude a/../b/../shared a/file ../shared b/file ../shared
ag250_isolated git -C "$AG250/ag262-unanswered" add a b
AG262_DIFF="$AG250/git-diff-stub-b"
mkdir -p "$AG262_DIFF"
printf '#!/bin/bash\ncase " $* " in *" diff-files "*" b ") exit 128 ;; esac\nexec "%s" "$@"\n' "$(command -v git)" > "$AG262_DIFF/git"
chmod +x "$AG262_DIFF/git"
ag250_refused 'a link through two folders, where git diff-files fails on the second' ag262-unanswered \
  '.claude links to a/../b/../shared, which goes through b, and git would commit nothing in that folder' \
  . "$AG262_DIFF:$AG250_STUB:$PATH"
req AG-262

# THE TIME. Every file git tracks under a passed-through folder is looked up
# among those deleted from it; a walk over the deleted ones for each did not end
# in minutes at this size, and a run that does not end looks like a hang. The
# bound is far above what the run takes on a busy machine.
ag250_links ag262-many .claude d/../shared
mkdir "$AG250/ag262-many/d"
(cd "$AG250/ag262-many/d" && seq -f 'f%g' 1 10000 | xargs touch)
echo z > "$AG250/ag262-many/d/z"
ag250_isolated git -C "$AG250/ag262-many" add d
find "$AG250/ag262-many/d" -name 'f*' -delete
: > "$AG250/ag262-many.log"
AG262_OUT=$(cd "$AG250/ag262-many" && AG250_LOG="$AG250/ag262-many.log" PATH="$AG250_STUB:$PATH" \
  ag250_isolated timeout 60 bash "$HOOKS/tools/opt-in.sh" 2>&1 < /dev/null); AG262_ST=$?
tok 'ten thousand files deleted from a passed-through folder: it answers within a minute' 'exit 0' "exit $AG262_ST"
tok 'and names the file that is left' 'at least one file in d, such as d/z, to keep that folder' \
  "$(ag262_list "$AG262_OUT" | tail -n 1)"

# CONTROLS: where .claude is no link the output is as it was.
AG262_PIN=$(sed -n 's/^AG_VERSION=\(.*\)$/\1/p' "$HOOKS/tools/opt-in.sh")
AG262_UNCHANGED="opt-in: running: claude plugin marketplace add bgunyel/agent-guards --scope project
opt-in: running: claude plugin install agent-guards@agent-guards --scope project
opt-in: set worktree.baseRef to \"fresh\" in .claude/settings.json
opt-in: wrote .github/workflows/guards.yml, calling config-check.yml and server-check.yml at agent-guards--v$AG262_PIN

Left for you:
  - Commit .claude/settings.json and the workflow.
  - After config-check has run once, require \`agent-guards / config-check\` in main's ruleset.
  - After server-check has run once, require \`agent-guards-servers / server-check\` there too.
  - To protect a folder or pin a uv group, write .claude/agent-guards.json yourself:
    https://github.com/bgunyel/agent-guards/blob/agent-guards--v$AG262_PIN/docs/configuration.md
  - In every other clone, once: claude plugin install agent-guards@agent-guards --scope project

opt-in: changed: .claude/settings.json and .github/workflows/guards.yml
exit 0"
ag250_repo ag262-ordinary
mkdir "$AG250/ag262-ordinary/.claude"
tok 'a .claude that is an ordinary folder: the output is unchanged' \
  "$AG262_UNCHANGED" "$(ag250_run ag262-ordinary)"
ag250_repo ag262-absent
tok 'a .claude that is not there: the output is unchanged' \
  "$AG262_UNCHANGED" "$(ag250_run ag262-absent)"
sourced_to_end
