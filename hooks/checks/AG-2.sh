#!/bin/bash
# THE ISSUE FILE OF AG-2: agent-guards' requirements are a family of their own,
# `AG-<n>`, and the carried `GH-` family is closed.
#
# Why: a `GH-<n>` ID is a clause-and-effect issue number. The hooks, the suite
# and every requirement were carried from there at e59a02d, and an entry
# declared here as `GH-<n>`, `<n>` an agent-guards issue, would read as a
# clause-and-effect issue that never had it. So agent-guards' own entries are
# `AG-<n>` and `AG-<n>.<m>`, declared in `checks/AG-<n>.sh` and generated into
# `requirements/` exactly as a generated `GH-` entry is, and no `GH-` ID is
# added: REQUIREMENTS_GH_CLOSED in the driver holds every one requirements/
# held at cefc231. In this suite's text `#<n>` stays a clause-and-effect issue,
# which is what the citation check reads it as; an agent-guards issue is
# written `AG-<n>`. This file is the first of the family, and its two entries
# are read by the same reader, through the same rules, as every other one.
#
# WHAT IS DRIVEN is generate-requirements.sh and `generated_bad` over fixture
# hooks directories whose check-hooks.sh holds the two literals, and the
# driver's literal itself: its count, its checksum, and the set it has to be.

section "=== issue AG-2: agent-guards' requirements are AG-<n>, and the GH- family is closed ==="

requirement AG-2.1 <<'REQ'
- text: An `AG-<n>` or `AG-<n>.<m>` entry is declared in its issue file,
  `checks/AG-<n>.sh`, and generated into `requirements/` as a generated `GH-`
  entry is: the generator and `generated_bad` take it in the grammar of both
  families, write and hold its file byte for byte, and refuse it declared in
  another issue's file, naming its issue `AG-<n>`, since `#<n>` in this suite
  is a clause-and-effect issue. The suite sources `checks/AG-<n>.sh` after
  every `GH-` issue file, and its reader of `requirements/` holds an `AG-`
  entry to a kind, as it holds a `GH-` one, and refuses one in
  `requirements.md`.
- from: AG-2
- kind: defect-refusing
- status: active
- direction: static: it drives the generator and `generated_bad` against
  fixtures, and the suite reads this file's own entries
- note: The reader's half is evidenced by this file's own two entries, which
  the end-of-run reader takes in as it takes every entry, and not by a
  fixture of its own: the reader's fixtures are the end-of-run file's, which
  is sourced after this one. The order is GH-295's.
REQ
requirement AG-2.2 <<'REQ'
- text: The `GH-` family is closed. REQUIREMENTS_GH_CLOSED in the driver
  holds every `GH-` entry `requirements/` held at cefc231, 197 of them, the
  legacy set among them, and this file holds it to that count and checksum;
  every `GH-` file under `requirements/` is in it, and every ID in it has its
  file. A `GH-` ID declared outside it is refused by the generator, which
  writes nothing, and named by `generated_bad`; one inside it is generated as
  before, so an entry that stays can still be edited. A literal opened and
  never closed is refused by the generator.
- from: AG-2
- kind: defect-permitting
- status: active
- direction: static: it reads the driver's literal, and drives the generator
  and `generated_bad` against fixtures
- note: A check-hooks.sh with no closed literal at all is read by the
  generator as having no closed set, because the generator fixtures written
  before AG-2 hold only the legacy literal; deleting it from the driver is
  caught here, by the count, and not by the generator.
REQ
shape_pin 'AG-2.1:static AG-2.2:static'

AG2="$FIXTURES/ag2"
mkdir -p "$AG2"
ag2_hooks() {  # ag2_hooks <dir> <legacy IDs> <closed IDs> -- a hooks directory with both literals
  rm -rf -- "$1"; mkdir -p -- "$1/checks" "$1/requirements"
  printf "REQUIREMENTS_LEGACY='\n%s\n'\nREQUIREMENTS_GH_CLOSED='\n%s\n'\n" "$2" "$3" > "$1/check-hooks.sh"
}

# THE FAMILY.
req AG-2.1
ag2_hooks "$AG2/family" '' ''
issue_fixture "$AG2/family/checks/AG-3.sh" <<'FIX'
@requirement AG-3.1 <<'REQ'
- text: an agent-guards entry
- kind: defect-refusing
REQ
FIX
tok 'an AG- entry declared in its own issue file is generated, byte for byte, and generated_bad holds it so' \
'wrote requirements/AG-3.1.md
exit 0|### AG-3.1
- text: an agent-guards entry
- kind: defect-refusing
- generated: checks/AG-3.sh
|' \
  "$(generator_run "$AG2/family"; printf '|'; cat "$AG2/family/requirements/AG-3.1.md"; printf '|'
     generated_bad <(printf 'AG-3.1\tchecks/AG-3.sh\t- text: an agent-guards entry\n- kind: defect-refusing\n\0') "$AG2/family/requirements" '' '')"
ag2_hooks "$AG2/owner" '' ''
issue_fixture "$AG2/owner/checks/AG-3.sh" <<'FIX'
@requirement AG-4.1 <<'REQ'
- text: in another issue's file
REQ
FIX
tok 'an AG- entry declared in another issue'"'"'s file is refused, naming its issue AG-<n>, and nothing is written; generated_bad names it alike' \
'generate-requirements.sh: refused, and nothing was written:
  AG-4.1: declared in checks/AG-3.sh, where an entry of AG-4 is declared in checks/AG-4.sh
exit 1||AG-4.1: declared in checks/AG-3.sh, where an entry of AG-4 is declared in checks/AG-4.sh' \
  "$(generator_run "$AG2/owner"; printf '|'; ls "$AG2/owner/requirements" | tr '\n' ' ' | sed 's/ $//'; printf '|'
     generated_bad <(printf 'AG-4.1\tchecks/AG-3.sh\t- text: in another issue'"'"'s file\n\0') "$AG2/owner/requirements" '' '')"
ag2_hooks "$AG2/grammar" '' ''
issue_fixture "$AG2/grammar/checks/AG-3.sh" <<'FIX'
@requirement AG-03 <<'REQ'
- text: a leading zero
REQ
FIX
tok 'an AG- ID outside the grammar is refused by both' \
'generate-requirements.sh: refused, and nothing was written:
  checks/AG-3.sh: line 1: AG-03 is not an ID of the grammar GH-<n>, GH-<n>.<m>, AG-<n> or AG-<n>.<m>
exit 1|AG-03: declared in checks/AG-3.sh, and not an ID of the grammar GH-<n>, GH-<n>.<m>, AG-<n> or AG-<n>.<m>' \
  "$(generator_run "$AG2/grammar"; printf '|'
     generated_bad <(printf 'AG-03\tchecks/AG-3.sh\t- text: a leading zero\n\0') "$AG2/grammar/requirements" '' '')"
tok 'this run sources this file once; where, among the others, is GH-295'"'"'s' \
  '1' "$(printf '%s\n' $SUITE_CHECKS | grep -cx 'AG-2[.]sh')"

# THE CLOSED SET.
req AG-2.2
AG2_CLOSED_N=$(set -f; printf '%s\n' $REQUIREMENTS_GH_CLOSED | grep -c .)
AG2_CLOSED_SUM=$(set -f; printf '%s ' $REQUIREMENTS_GH_CLOSED | cksum)
tok 'the closed set holds the 197 GH- entries requirements/ held at cefc231, by count and checksum' \
  '197 266054793 1629' "$AG2_CLOSED_N $AG2_CLOSED_SUM"
ag2_missing() {  # ag2_missing <set> <in> -- each ID of <set> that <in> does not hold
  local - id
  set -f
  for id in $1; do
    case " $(printf '%s ' $2)" in *" $id "*) ;; *) printf '%s ' "$id" ;; esac
  done
}
tok 'and the legacy set is part of it' '' "$(ag2_missing "$REQUIREMENTS_LEGACY" "$REQUIREMENTS_GH_CLOSED")"
AG2_GH_FILES=$(cd -- "$HOOKS/requirements" && set +f && for f in GH-*.md; do [ -f "$f" ] && printf '%s ' "${f%.md}"; done)
tok 'every GH- file under requirements/ is in it' '' "$(ag2_missing "$AG2_GH_FILES" "$REQUIREMENTS_GH_CLOSED")"
tok 'and every ID in it has its file' '' "$(ag2_missing "$REQUIREMENTS_GH_CLOSED" "$AG2_GH_FILES")"
ag2_hooks "$AG2/new-gh" 'GH-1' 'GH-1 GH-7'
printf '### GH-1\n- text: legacy\n' > "$AG2/new-gh/requirements/GH-1.md"
issue_fixture "$AG2/new-gh/checks/GH-9.sh" <<'FIX'
@requirement GH-9.1 <<'REQ'
- text: a new GH- entry
REQ
FIX
tok 'a GH- ID outside the closed set is refused, and nothing is written; generated_bad names it' \
'generate-requirements.sh: refused, and nothing was written:
  GH-9.1: declared in checks/GH-9.sh, and a GH- ID outside the closed set; GH- is clause-and-effect'"'"'s numbering, and a new entry is AG-<n>
exit 1|GH-1.md|GH-9.1: declared in checks/GH-9.sh, and a GH- ID outside the closed set; GH- is clause-and-effect'"'"'s numbering, and a new entry is AG-<n>' \
  "$(generator_run "$AG2/new-gh"; printf '|'; ls "$AG2/new-gh/requirements" | tr '\n' ' ' | sed 's/ $//'; printf '|'
     generated_bad <(printf 'GH-9.1\tchecks/GH-9.sh\t- text: a new GH- entry\n\0') "$AG2/new-gh/requirements" 'GH-1' 'GH-1 GH-7')"
ag2_hooks "$AG2/kept-gh" 'GH-1' 'GH-1 GH-7'
printf '### GH-1\n- text: legacy\n' > "$AG2/kept-gh/requirements/GH-1.md"
issue_fixture "$AG2/kept-gh/checks/GH-7.sh" <<'FIX'
@requirement GH-7 <<'REQ'
- text: an entry that stays, edited
REQ
FIX
tok 'and one inside it is generated as before' \
'wrote requirements/GH-7.md
exit 0|' \
  "$(generator_run "$AG2/kept-gh"; printf '|'
     generated_bad <(printf 'GH-7\tchecks/GH-7.sh\t- text: an entry that stays, edited\n\0') "$AG2/kept-gh/requirements" 'GH-1' 'GH-1 GH-7')"
ag2_hooks "$AG2/unclosed" '' ''
printf "REQUIREMENTS_LEGACY='\n'\nREQUIREMENTS_GH_CLOSED='\nGH-1\n" > "$AG2/unclosed/check-hooks.sh"
tok 'a closed literal opened and never closed is refused' \
"generate-requirements.sh: refused, and nothing was written:
  $AG2/unclosed/check-hooks.sh opens a REQUIREMENTS_GH_CLOSED literal and never closes it, so which GH- IDs are closed cannot be read
exit 1" "$(generator_run "$AG2/unclosed")"

sourced_to_end
