### AG-2.1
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
- generated: checks/AG-2.sh
