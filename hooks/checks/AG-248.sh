#!/bin/bash
# THE ISSUE FILE OF AG-248: under a protected folder, only the folder's own
# README.md is exempt from append-only-docs-edit.sh.
#
# Why: the hook permitted any file named README.md under a declared folder, at
# any depth, before it asked whether the file existed. A report kept as a
# directory has its README.md as the report itself, so a merged report could be
# rewritten with Edit or Write, and nothing reported it.
#
# THE FIXTURES declare the folders of the suite's host, or one that is not
# under docs/, or a pair whose paths overlap. Every file a row asks about is
# made here, and every "new" one is not. Each verdict is a literal.

section "=== issue AG-248: a README.md is exempt only as a protected folder's own ==="

requirement AG-248 <<'REQ'
- text: `append-only-docs-edit.sh` exempts a `README.md` under a protected
  folder only where it is a folder's own: it sits directly in a declared folder,
  and no declared folder stands above that one in the path, another occurrence
  of the same one counting. Every other existing `README.md` under a declared
  folder -- one deeper in it, such as that of a report kept as a directory, or
  one directly in a folder that stands below a declared folder -- is refused for
  an Edit and for a Write, as any other existing file there is. A Write of a
  `README.md` that does not exist yet is permitted. A declared folder's own
  stays editable in a linked worktree under `.claude/worktrees/`, whichever
  checkout is the project directory. The name is that one exactly: a file whose
  name differs from it, in the case of a letter or by anything added, removed or
  changed, is not exempt -- save newlines at the end of the path, which the hook
  strips before it judges it (AG-280). `append-only-docs.sh` refuses the plain
  spellings `rm <path>`, `echo y > <path>` and `sed -i <script> <path>` of an
  existing `README.md` deeper in a declared folder; it does not refuse every way
  of rewriting one (AG-152).
- from: AG-248
- kind: defect-permitting
- status: active
- note: the accepted cost: in a project that itself stands under a guarded
  ancestor, the project's own folder READMEs are refused too, a refusal and so
  a visible one.
REQ
shape_pin 'AG-248'
req AG-248

AG248="$FIXTURES/ag248"
AG248_HOST="$AG248/host"
AG248_WT="$AG248_HOST/.claude/worktrees/ag248"
AG248_ANC="$AG248/anc/docs/dev-log/proj"
# Its directory is not named records, which would make it a guarded ancestor.
AG248_RECORDS="$AG248/undocs"
AG248_OVERLAP="$AG248/overlap"

ag248_file() {  # ag248_file <file>... -- each made, or the run stops
  local f
  for f in "$@"; do
    mkdir -p -- "${f%/*}" && printf 'x\n' > "$f" && [ -f "$f" ] || {
      echo "the AG-248 fixture file $f was not made; an ALLOW asked of it would prove nothing" >&2
      exit 1
    }
  done
}
ag248_call() {  # ag248_call <Edit|Write> <file> -- the tool call, as the harness hands it over
  jq -cn --arg t "$1" --arg f "$2" \
    'if $t == "Edit" then {tool_name:$t,tool_input:{file_path:$f,old_string:"x",new_string:"y"}}
     else {tool_name:$t,tool_input:{file_path:$f,content:"y"}} end'
}
# ag248_ask <project dir> <BLOCK|ALLOW> <path> <what it is> -- an Edit of it and
# a Write over it, each held to the one verdict.
ag248_ask() {
  local tool
  for tool in Edit Write; do
    REPO_ROOT="$1" feed "$PATH" append-only-docs-edit.sh "$2" \
      "$tool of $4, $3" "$(ag248_call "$tool" "$3")"
  done
}

mkdir -p "$AG248_HOST" && host_config "$AG248_HOST"
AG248_REPORT=docs/eval-reports/2026-01-01-probe
for ag248_d in dev-log lessons-learned eval-reports; do
  ag248_file "$AG248_HOST/docs/$ag248_d/README.md" "$AG248_HOST/docs/$ag248_d/report/README.md"
done
ag248_file "$AG248_HOST/$AG248_REPORT/README.md" "$AG248_HOST/$AG248_REPORT/part/README.md" \
  "$AG248_HOST/$AG248_REPORT/docs/dev-log/README.md" \
  "$AG248_HOST/docs/dev-log/2026/docs/dev-log/README.md" \
  "$AG248_HOST/docs/dev-log/docs/dev-log/README.md" \
  "$AG248_HOST/docs/eval-reports/$(printf 'notes\nREADME.md')"

# THE DEFECT, and the folder's own beside it, in each of the three.
for ag248_d in dev-log lessons-learned eval-reports; do
  ag248_ask "$AG248_HOST" BLOCK "docs/$ag248_d/report/README.md" 'an existing README.md below a protected folder'
  ag248_ask "$AG248_HOST" ALLOW "docs/$ag248_d/README.md" "a protected folder's own README.md"
done
ag248_ask "$AG248_HOST" BLOCK "$AG248_REPORT/README.md" 'the README.md of a report kept as a directory'
ag248_ask "$AG248_HOST" BLOCK "$AG248_HOST/$AG248_REPORT/part/README.md" 'a README.md two directories down'
# THE NAME, from just outside it, each file directly in a protected folder,
# where README.md itself is exempt. Each is a loosening of the name test that
# permits an existing entry: the case of the name or of the extension ignored,
# the dot read as any character, the extension dropped or another accepted, and
# something accepted in front of the name, inside it or after it.
for ag248_n in readme.md README.MD READMExmd README README.txt README.mdx \
               OLD-README.md README-findings.md README.md.bak; do
  ag248_file "$AG248_HOST/docs/dev-log/$ag248_n"
  ag248_ask "$AG248_HOST" BLOCK "docs/dev-log/$ag248_n" 'an existing file whose name is not README.md'
done
# And the name is the whole of the last segment, not a line of it.
ag248_ask "$AG248_HOST" BLOCK "docs/eval-reports/$(printf 'notes\nREADME.md')" \
  'a file whose name only ends in a line reading README.md'
# A new one is a new entry.
for ag248_f in "$AG248_REPORT/new/README.md" docs/eval-reports/2026-01-02-new/README.md; do
  REPO_ROOT="$AG248_HOST" feed "$PATH" append-only-docs-edit.sh ALLOW \
    "a Write of a README.md that does not exist yet, $ag248_f" "$(ag248_call Write "$ag248_f")"
done

# A GUARDED FOLDER ABOVE: the README sits directly in a declared folder, and
# another declared folder, or the same one again, stands above that one. A rule
# that looks only at the README's parent permits all three.
ag248_ask "$AG248_HOST" BLOCK "$AG248_REPORT/docs/dev-log/README.md" \
  'a README.md of a dev-log folder below a report'
ag248_ask "$AG248_HOST" BLOCK docs/dev-log/2026/docs/dev-log/README.md \
  'a README.md of a second occurrence of the folder, further down'
ag248_ask "$AG248_HOST" BLOCK docs/dev-log/docs/dev-log/README.md \
  'a README.md of a second occurrence of the folder, directly inside'

# THE ACCEPTED COST: the whole of a project under a guarded ancestor is inside
# that ancestor, its folder READMEs with it.
host_config "$AG248_ANC"
ag248_file "$AG248_ANC/docs/dev-log/README.md"
ag248_ask "$AG248_ANC" BLOCK docs/dev-log/README.md \
  "ACCEPTED TRADE, not a defect: the folder README of a project under a docs/dev-log/ ancestor"

# A LINKED WORKTREE under .claude/worktrees/ is not by itself that case.
git init -q -b main "$AG248_HOST" \
  && git -C "$AG248_HOST" -c user.name=checks -c user.email=checks@example.invalid \
    commit -q --allow-empty -m ag248 \
  && git -C "$AG248_HOST" worktree add -q -b ag248 "$AG248_WT" \
  || {
    echo "the AG-248 worktree was not made; the checks against it would prove nothing" >&2
    exit 1
  }
need_worktree "$AG248_WT" ag248-linked
host_config "$AG248_WT"
ag248_file "$AG248_WT/docs/eval-reports/README.md" "$AG248_WT/$AG248_REPORT/README.md"
for ag248_root in "$AG248_HOST" "$AG248_WT"; do
  ag248_ask "$ag248_root" ALLOW "$AG248_WT/docs/eval-reports/README.md" \
    "a folder's own README.md in a linked worktree, the project directory ${ag248_root##*/}"
  ag248_ask "$ag248_root" BLOCK "$AG248_WT/$AG248_REPORT/README.md" \
    "a report's README.md in a linked worktree, the project directory ${ag248_root##*/}"
done

# A DECLARED FOLDER THAT IS NOT UNDER docs/.
mkdir -p "$AG248_RECORDS/.claude"
printf '%s\n' '{"protected_folders": [{"path": "records", "kind": "append-only"}]}' \
  > "$AG248_RECORDS/.claude/agent-guards.json"
ag248_file "$AG248_RECORDS/records/README.md" "$AG248_RECORDS/records/2026/README.md"
ag248_ask "$AG248_RECORDS" ALLOW records/README.md "the own README.md of a folder not under docs/"
ag248_ask "$AG248_RECORDS" BLOCK records/2026/README.md 'a README.md below a folder not under docs/'

# TWO DECLARED FOLDERS WHOSE PATHS OVERLAP, neither inside the other: in
# a/b/c/, the README sits directly in b/c and a/b stands above it. The b/c of
# its own, under no a/, is the control.
mkdir -p "$AG248_OVERLAP/.claude"
printf '%s\n' '{"protected_folders": [{"path": "a/b", "kind": "append-only"}, {"path": "b/c", "kind": "append-only"}]}' \
  > "$AG248_OVERLAP/.claude/agent-guards.json"
ag248_file "$AG248_OVERLAP/a/b/c/README.md" "$AG248_OVERLAP/b/c/README.md"
ag248_ask "$AG248_OVERLAP" BLOCK a/b/c/README.md 'a README.md of a folder that overlaps the one above it'
ag248_ask "$AG248_OVERLAP" ALLOW b/c/README.md 'a README.md of that folder with nothing above it'

# THE BASH HALF needs no change, pinned over a report's README.md.
for ag248_c in "rm $AG248_REPORT/README.md" "echo y > $AG248_REPORT/README.md" \
               "sed -i s/x/y/ $AG248_REPORT/README.md"; do
  REPO_ROOT="$AG248_HOST" feed "$PATH" append-only-docs.sh BLOCK "$ag248_c" \
    "$(jq -cn --arg c "$ag248_c" '{tool_name:"Bash",tool_input:{command:$c}}')"
done

sourced_to_end
