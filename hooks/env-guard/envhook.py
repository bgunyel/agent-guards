#!/usr/bin/env python3
"""The git side of the env guard (AG-282): what a commit or a push would send
out, handed to the comparison program. dispatch.sh, installed under each hook's
name, runs it:

    envhook.py pre-commit
    envhook.py pre-merge-commit
    envhook.py commit-msg <message file>
    envhook.py pre-push              stdin: the remote's name, then git's lines

It exits 0 to let git go on and 1 to refuse.
"""

import fnmatch
import os
import re
import subprocess
import sys

GUARD_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, GUARD_DIR)

import envcompare  # noqa: E402  (beside this file, which -I leaves off the path)
from envcompare import CannotCheck  # noqa: E402

PASS, REFUSE = 0, 1
FINDINGS_SHOWN = 40

# What makes a diff say what the repository holds, whatever its attributes and
# settings would show a person. The plumbing commands used here run no text
# conversion and no external diff unless asked to.
DIFF_OPTIONS = ["-M", "--full-index", "--no-color", "--text", "--ignore-submodules=none"]
HEX = re.compile(rb"[0-9a-f]{40}([0-9a-f]{24})?\Z")
HUNK = re.compile(rb"@@ -\S+ \+(\d+)(?:,\d+)? @@")
SCISSORS = re.compile(r" -{24} >8 -{24}\Z")


def git(*arguments, **options):
    """git's output. Nothing it wrote to stderr is passed on: it can quote a
    path or a line. Arguments are options, object names and ref names of the
    repository's own, never text that was checked."""
    # GIT_DIFF_OPTS changes what a patch holds, over the options given here.
    environment = {k: v for k, v in os.environ.items() if k != "GIT_DIFF_OPTS"}
    result = subprocess.run(["git", "--no-replace-objects"] + list(arguments),
                            input=options.get("input"), env=environment,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode not in options.get("statuses", (0,)):
        raise CannotCheck("git %s failed, exit %d" % (arguments[0], result.returncode))
    return result.stdout


def zero(name):
    return not name.strip(b"0" if isinstance(name, bytes) else "0")


# --- diffs ------------------------------------------------------------------

def raw_sections(output):
    """[(commit or None, [(old, new, status letter, path)])] from --raw -z."""
    fields = output.split(b"\0")
    sections, current, at = [], None, 0
    while at < len(fields):
        field = fields[at]
        at += 1
        if not field:
            continue
        if field.startswith(b":"):
            _, _, old, new, status = field.split(b" ")
            paths = 2 if status[:1] in (b"R", b"C") else 1
            path = fields[at + paths - 1]
            at += paths
            if current is None:
                current = (None, [])
                sections.append(current)
            current[1].append((old, new, status[:1].decode("ascii"), envcompare.decoded(path)))
        elif HEX.match(field):
            current = (field, [])
            sections.append(current)
        else:
            raise CannotCheck("git's list of changes could not be read")
    return sections


def added_by_blobs(output):
    """{(old blob, new blob): {line number in the new blob: the line}} from a
    patch made with -U0."""
    added, lines, number = {}, None, None
    for line in output.split(b"\n"):
        if number is not None and line[:1] in (b"+", b"-", b" ", b"\\"):
            if line.startswith(b"+"):
                lines[number] = envcompare.decoded(line[1:].rstrip(b"\r"))
                number += 1
            elif line.startswith(b" "):
                number += 1
            continue
        number = None
        if line.startswith(b"diff --git "):
            lines = None
        elif line.startswith(b"index "):
            old, new = line.split()[1].split(b"..")
            lines = added.setdefault((old, new), {})
        elif line.startswith(b"@@ "):
            match = HUNK.match(line)
            if not match or lines is None:
                raise CannotCheck("git's patch could not be read")
            number = int(match.group(1))
    return added


def changes(entries, added):
    """{path: (is a new path, {line number: added line})} for one comparison."""
    out = {}
    for old, new, status, path in entries:
        lines = {}
        if status != "D" and old != new:
            key = (old, new)
            if key not in added and status == "T":
                key = (b"0" * len(new), new)
            if key not in added:
                raise CannotCheck("git's patch left out a file that changed")
            lines = added[key]
        out[path] = (status in ("A", "R", "C"), lines)
    return out


def in_no_parent(per_parent):
    """What is added against every parent: a line or a path of a merge counts
    when no parent has it."""
    first, rest = per_parent[0], per_parent[1:]
    out = {}
    for path, (new_path, lines) in first.items():
        others = [other.get(path) for other in rest]
        if None in others:
            continue
        for other_new, other_lines in others:
            new_path = new_path and other_new
            lines = {n: line for n, line in lines.items() if n in other_lines}
        out[path] = (new_path, lines)
    return out


# --- what is found ----------------------------------------------------------

class Report:
    def __init__(self, values):
        self.values = values
        self.findings = []

    def check_lines(self, lines, where):
        """lines: [(number, text)]; where: what to call line `number`."""
        for index, name, _ in self.values.find([text for _, text in lines]):
            self.findings.append((where(lines[index][0]), name))

    def check_one(self, text, where):
        for name in sorted({name for _, name, _ in self.values.find(text.split("\n"))}):
            self.findings.append((where, name))

    def check_changes(self, changed, prefix=""):
        for path in sorted(changed):
            new_path, lines = changed[path]
            shown = self.values.shown(path, envcompare.HIDDEN_PATH)
            if new_path:
                self.check_one(path, "%sthe path of a new file, %s" % (prefix, shown))
            self.check_lines(sorted(lines.items()), lambda n: "%s%s:%d" % (prefix, shown, n))


# --- commit -----------------------------------------------------------------

def commit_parents(hook):
    """What the commit being made will have as parents."""
    head = git("rev-parse", "-q", "--verify", "HEAD", statuses=(0, 1)).strip()
    if not head:
        return [git("hash-object", "-t", "tree", os.devnull).strip()]
    merged = []
    if hook == "pre-merge-commit":
        # MERGE_HEAD is not written yet; git names each merged head here.
        merged = [name[len("GITHEAD_"):].encode("ascii") for name in os.environ
                  if re.match(r"GITHEAD_[0-9a-f]{40,64}\Z", name)]
    else:
        path = os.fsdecode(git("rev-parse", "--git-path", "MERGE_HEAD").rstrip(b"\n"))
        try:
            with open(path, "rb") as handle:
                merged = handle.read().split()
        except FileNotFoundError:
            pass
    return [head] + [git("rev-parse", "--verify", m + "^{commit}").strip() for m in map(os.fsdecode, merged)]


def compared(command, *trees):
    """The changes of one comparison git makes, as changes() gives them."""
    command = command + DIFF_OPTIONS
    sections = raw_sections(git(*command, "--raw", "-z", *trees))
    added = added_by_blobs(git(*command, "-p", "-U0", *trees))
    return changes(sections[0][1] if sections else [], added)


def check_staged(report, hook):
    per_parent = [compared(["diff-index", "--cached"], os.fsdecode(parent), "--")
                  for parent in commit_parents(hook)]
    report.check_changes(in_no_parent(per_parent))


# --- message ----------------------------------------------------------------

def config(key):
    value = git("config", "--get", key, statuses=(0, 1))
    return envcompare.decoded(value.rstrip(b"\n"))


def cleanup_argument():
    """--cleanup as the git command that runs this hook was given it, or "".
    git tells a hook nothing about it, so the command's arguments are read."""
    process = os.getppid()
    for _ in range(4):
        try:
            with open("/proc/%d/cmdline" % process, "rb") as handle:
                arguments = handle.read().split(b"\0")[:-1]
            with open("/proc/%d/stat" % process, "rb") as handle:
                process = int(handle.read().rpartition(b")")[2].split()[1])
        except (OSError, ValueError, IndexError):
            break
        if arguments and os.path.basename(arguments[0]) in (b"git", b"git-commit", b"git-merge"):
            given = b""
            for at, argument in enumerate(arguments):
                if argument == b"--":
                    break
                # git takes a long option by any beginning that names one alone.
                name, equals, value = argument.partition(b"=")
                if name.startswith(b"--cle") and b"--cleanup".startswith(name):
                    given = value if equals else b"".join(arguments[at + 1:at + 2])
            return envcompare.decoded(given)
    return ""


def stored_message(path):
    """The lines of the message as git will store them, numbered as in the file.
    Kept unless git is sure to drop them; the push checks the message that was
    stored."""
    with open(path, "rb") as handle:
        text = envcompare.decoded(handle.read())
    lines = list(enumerate((line.rstrip("\r") for line in text.split("\n")), 1))
    editor = os.environ.get("GIT_EDITOR") != ":"
    cleanup = cleanup_argument() or config("commit.cleanup") or "default"
    comment = config("core.commentString") or config("core.commentChar") or "#"
    if comment == "auto":
        # git chose a character the message did not use: its scissors line shows it.
        chosen = [line[0] for _, line in lines if SCISSORS.match(line[1:])]
        if not chosen:
            return lines
        comment = chosen[-1]
    if editor:
        lines = above_the_scissors(lines, comment)
    if cleanup == "strip" or (editor and cleanup == "default"):
        lines = [(n, line) for n, line in lines if not line.startswith(comment)]
    return lines


def above_the_scissors(lines, comment):
    """Without what `git commit -v` put below its scissors line: the diff, with
    its removed lines. A scissors line with plain text below it is the writer's."""
    scissors = comment + " " + "-" * 24 + " >8 " + "-" * 24
    for at, (_, line) in enumerate(lines):
        if line != scissors:
            continue
        for _, below in lines[at + 1:]:
            # With diff.submodule=log the diff can open with a submodule's log.
            if below.startswith(("diff --", "Submodule ")):
                break
            if below and not below.startswith(comment):
                return lines
        return lines[:at]
    return lines


def check_message(report, path):
    report.check_lines(stored_message(path), lambda n: "commit message, line %d" % n)


# --- push -------------------------------------------------------------------

def read_objects(names):
    """{name: (type, content)} of objects in the repository."""
    if not names:
        return {}
    output = git("cat-file", "--batch", input=b"".join(n + b"\n" for n in names))
    objects, at = {}, 0
    for name in names:
        end = output.index(b"\n", at)
        header = output[at:end].split()
        at = end + 1
        if len(header) != 3:
            raise CannotCheck("an object that is to be pushed is not in the repository")
        size = int(header[2])
        objects[name] = (header[1], output[at:at + size])
        at += size + 1
    return objects


def message_of(content):
    """(lines of the headers that carry text, lines of the message) of a commit
    or a tag object. The author, committer and tagger are not checked."""
    head, _, body = content.partition(b"\n\n")
    headers, keep, in_tag = [], False, False
    for line in head.split(b"\n"):
        if not line.startswith(b" "):
            keep = line.split(b" ", 1)[0] not in (b"tree", b"parent", b"author", b"committer",
                                                  b"object", b"type", b"tagger")
            # A merged signed tag is carried whole in this header.
            in_tag = line.startswith(b"mergetag ")
        elif in_tag:
            if line == b" ":
                in_tag = False
            elif line.startswith(b" tagger "):
                continue
        if keep:
            headers.append(envcompare.decoded(line))
    return headers, envcompare.decoded(body).split("\n")


def check_object_text(report, content, what):
    headers, body = message_of(content)
    report.check_one("\n".join(headers), "%s, header" % what)
    report.check_lines(list(enumerate(body, 1)), lambda n: "%s message, line %d" % (what, n))


def abbreviated(name):
    return envcompare.decoded(name[:9])


def peel(report, name, tips, trees, blobs, seen):
    """Follow a pushed object to what it leads to, checking each tag on the way."""
    while name not in seen:
        seen.add(name)
        kind, content = read_objects([name])[name]
        if kind == b"commit":
            tips.append(name)
        elif kind == b"tree":
            trees.append(name)
        elif kind == b"blob":
            blobs.append((name, content))
        else:
            check_object_text(report, content, "tag %s" % abbreviated(name))
            name = content.split(b"\n", 1)[0].split()[1]
            continue
        return


def pushes_elsewhere(remote):
    """Whether the remote is pushed to another address than it is fetched from,
    so that what was fetched says nothing about what is there."""
    addresses = {b"fetch": set(), b"push": set()}
    for line in git("remote", "-v").split(b"\n"):
        name, _, rest = line.partition(b"\t")
        match = re.match(rb"(.*) \((fetch|push)\)", rest)
        if match and name == os.fsencode(remote):
            addresses[match.group(2)].add(match.group(1))
    return addresses[b"fetch"] != addresses[b"push"]


def fetched_into():
    """{a remote's name: [the patterns of the refs its fetch refspecs write]}"""
    patterns = {}
    for line in git("config", "--get-regexp", r"^remote\..*\.fetch$", statuses=(0, 1)).split(b"\n"):
        key, _, spec = line.partition(b" ")
        _, colon, destination = spec.partition(b":")
        if colon:
            patterns.setdefault(key[len(b"remote."):-len(b".fetch")], []).append(destination)
    return patterns


def written_by(patterns, ref):
    """Whether a fetch of one of these patterns writes `ref`. A ref name holds no
    character fnmatch reads as a wildcard, and its `*` crosses `/` as git's does."""
    return any(fnmatch.fnmatchcase(ref, pattern) for pattern in patterns)


def already_there(remote, updates):
    """Commits the remote is known to have: what it holds for the refs pushed to,
    and the remote-tracking refs that its fetches write and no other remote's
    do. A name says nothing: a remote may be called origin/backup."""
    names = [old for _, old in updates if not zero(old)]
    if remote and not pushes_elsewhere(remote):
        patterns = fetched_into()
        mine = patterns.pop(os.fsencode(remote), [])
        others = [pattern for theirs in patterns.values() for pattern in theirs]
        for line in git("for-each-ref", "--format=%(objectname) %(refname)", "refs/remotes/").split(b"\n"):
            if line:
                name, ref = line.split(b" ", 1)
                if written_by(mine, ref) and not written_by(others, ref):
                    names.append(name)
    if not names:
        return []
    found = git("cat-file", "--batch-check", input=b"".join(n + b"^{commit}\n" for n in names))
    return [line.split()[0] for line in found.split(b"\n") if b" commit " in line]


def check_commits(report, commits, parents):
    """parents: {commit: how many git compares it with}, none at the edge of a
    shallow clone, whatever the commit itself names."""
    objects = read_objects(commits)
    for name in commits:
        check_object_text(report, objects[name][1], "commit %s" % abbreviated(name))
    if not commits:
        return
    command = ["diff-tree", "--stdin", "-r", "--root", "-m"] + DIFF_OPTIONS
    listing = b"".join(c + b"\n" for c in commits)
    sections = {}
    for commit, entries in raw_sections(git(*command, "--raw", "-z", input=listing)):
        sections.setdefault(commit, []).append(entries)
    added = added_by_blobs(git(*command, "-p", "-U0", input=listing))
    for name in commits:
        against = sections.get(name, [])
        # A parent the commit does not differ from has no section at all.
        if len(against) < max(parents[name], 1):
            continue
        per_parent = [changes(entries, added) for entries in against]
        report.check_changes(in_no_parent(per_parent), "commit %s: " % abbreviated(name))


def check_trees_and_blobs(report, trees, blobs):
    for name, content in blobs:
        lines = [line.rstrip("\r") for line in envcompare.decoded(content).split("\n")]
        report.check_lines(list(enumerate(lines, 1)), lambda n, name=name: "pushed file %s:%d" % (abbreviated(name), n))
    if trees:
        empty = git("hash-object", "-t", "tree", os.devnull).strip()
        for tree in trees:
            changed = compared(["diff-tree", "-r"], os.fsdecode(empty), os.fsdecode(tree))
            report.check_changes(changed, "pushed tree: ")


def check_push(report, remote, updates):
    tips, trees, blobs, seen = [], [], [], set()
    for local, _, remote_ref, old in updates:
        ref = envcompare.decoded(remote_ref)
        for prefix, what in (("refs/heads/", "branch"), ("refs/tags/", "tag")):
            if ref.startswith(prefix):
                report.check_one(ref[len(prefix):], "the name of a pushed %s" % what)
                break
        else:
            report.check_one(ref, "the name of a pushed ref")
        peel(report, local, tips, trees, blobs, seen)
    if tips:
        known = already_there(remote, [(u[1], u[3]) for u in updates])
        revisions = b"".join(t + b"\n" for t in tips) + b"".join(b"^" + k + b"\n" for k in known)
        listed = git("rev-list", "--reverse", "--parents", "--stdin", input=revisions)
        parents = {line.split()[0]: len(line.split()) - 1 for line in listed.splitlines()}
        check_commits(report, list(parents), parents)
    check_trees_and_blobs(report, trees, blobs)


def pushed_updates():
    """(remote name, [(local object, local ref, remote ref, remote object)]) of
    the refs that are not being deleted."""
    lines = sys.stdin.buffer.read().split(b"\n")
    remote = os.fsdecode(lines[0])
    updates = []
    for line in lines[1:]:
        if not line:
            continue
        fields = line.rsplit(b" ", 3)
        if len(fields) != 4:
            raise CannotCheck("what git is about to push could not be read")
        local_ref, local, remote_ref, old = fields
        if not zero(local):
            updates.append((local, local_ref, remote_ref, old))
    return remote, updates


# --- the refusal ------------------------------------------------------------

def refusal(what, findings):
    print("env guard: refused, %s holds a value from an .env file on this computer." % what,
          file=sys.stderr)
    seen = []
    for finding in findings:
        if finding not in seen:
            seen.append(finding)
    for where, name in seen[:FINDINGS_SHOWN]:
        print("  %s: %s" % (where, name), file=sys.stderr)
    if len(seen) > FINDINGS_SHOWN:
        print("  and %d more" % (len(seen) - FINDINGS_SHOWN), file=sys.stderr)
    print("Take the value out. If it is public, its owner can add an exception in %s."
          % os.path.join(GUARD_DIR, envcompare.SETTINGS), file=sys.stderr)


def check(hook, arguments):
    what = "this push" if hook == "pre-push" else "this commit"
    updates = None
    if hook == "pre-push":
        remote, updates = pushed_updates()
        if not updates:
            return PASS
    values, notices = envcompare.load_values(GUARD_DIR, os.getcwd())
    for notice in notices:
        print("env guard: %s" % notice, file=sys.stderr)
    report = Report(values)
    if hook == "pre-push":
        check_push(report, remote, updates)
    elif hook == "commit-msg":
        check_message(report, arguments[0])
    else:
        check_staged(report, hook)
    if report.findings:
        refusal(what, report.findings)
    envcompare.start_refresh_if_due(GUARD_DIR)
    return REFUSE if report.findings else PASS


def main(argv):
    try:
        return check(argv[0], argv[1:])
    except CannotCheck as error:
        for reason in error.reasons:
            print("env guard: refused, it could not check: %s" % reason, file=sys.stderr)
        try:
            envcompare.start_refresh_if_due(GUARD_DIR)
        except Exception:
            pass
        return REFUSE
    except BaseException as error:
        print("env guard: refused, it could not check: unexpected %s" % type(error).__name__,
              file=sys.stderr)
        return REFUSE


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
