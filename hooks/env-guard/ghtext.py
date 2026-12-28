#!/usr/bin/env python3
"""No part of an .env value leaves in the text of a `gh` command (AG-284).

    ghtext.py check [--wrapped] --control RE --options WORDS --operands WORDS
        the tool call on standard input; exit 0, permit; exit 2, refuse
    ghtext.py state
        `never`, `ready` or `broken`: how the env guard stands on this computer

no-env-value-in-gh.sh runs `check`. It reads the command, takes the title and
text each `gh` write sends -- from the command itself or from the file it names
-- and hands them on standard input to envcompare.py, the comparison program of
AG-282, the copy beside this file. A text it cannot read is refused.

NOTHING HERE PRINTS ANY PART OF THE COMMAND OR OF A FILE. A refusal is built
from the names of subcommands and options known here, line numbers, the setting
names the comparison gave, and a path the comparison found no value in.
"""

import fnmatch
import glob
import itertools
import json
import os
import re
import signal
import stat
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

import shellread  # noqa: E402

GUARD = "no-env-value-in-gh.sh"
# Claude Code kills the hook at the timeout hooks.json registers, 30 s, and then
# PERMITS the command. So this stops itself well before that, and refuses.
LIMIT = 20
# A file past this is not text a person writes, and reading it could outlast the
# limit above.
FILE_LIMIT = 2 * 1024 * 1024
# The most folders one `cd` pattern is compared in. Past it the comparisons would
# not finish in time.
MATCHES = 32
HIDDEN_PATH = "<a path that holds a value>"
UNKNOWN_OPTION = "it has an option this guard does not know, so what it sends cannot be read."
USE_A_FILE = "Write the text to a file, in a call before this one, and name the file"
MANY_WORDS = ('an argument is an array or "$@", which bash makes into as many words as it holds, '
              "options among them. Write the arguments out.")
SURPLUS = ("it has more arguments than the command takes, so an option may have been misread, "
           "and what it sends cannot be told.")
MISREAD = ("%s takes the next word as its value, and that word is one of the command's options, so "
           "what the command sends cannot be told. Attach a value that begins with `-` with `=`.")
MOVED_UNREAD = ("it sends text after a change of folder that cannot be told from the command, so the "
                ".env values there cannot be compared. Write the folder's path out, or change folder "
                "in a call before this one.")
UNQUOTED = ('an argument is not written in the command, and could carry options. Quote it, as "$N", '
            "or write it out.")


class Refused(Exception):
    def __init__(self, *reasons):
        Exception.__init__(self, *reasons)
        self.reasons = list(reasons)


class Piece:
    """A text that would be sent: what to call it, and its path if a file."""

    def __init__(self, label, text, path=None, numbered=False, rewritten=False):
        self.label, self.text, self.path = label, text, path
        # What the file holds now, where this command writes it first.
        self.rewritten = rewritten
        self.numbered = numbered or path is not None or "\n" in text.rstrip("\n")


# --- how the computer stands ------------------------------------------------

def state(home):
    """`ready`: the settings are there. `never`: the env guard was never set up
    here. `broken`: its git hook is installed and its settings are missing, or
    what is there cannot be asked about."""
    if not home or not os.path.isabs(home):
        return "broken"
    folder = os.path.join(home, ".agent-guards")
    try:
        os.stat(os.path.join(folder, "settings.json"))
        return "ready"
    except (FileNotFoundError, NotADirectoryError):
        pass
    except OSError:
        return "broken"
    if os.path.lexists(os.path.join(folder, "hooks")):
        return "broken"
    try:
        asked = subprocess.run(
            ["git", "config", "--global", "--type=path", "--get", "core.hooksPath"],
            cwd="/", stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            timeout=5)
    except FileNotFoundError:
        return "never"
    if asked.returncode == 1:
        return "never"
    value = os.fsdecode(asked.stdout.rstrip(b"\n"))
    if asked.returncode == 0 and not os.path.normpath(value).endswith("/.agent-guards/hooks"):
        return "never"
    return "broken"


# --- what each gh command takes ---------------------------------------------

def table(positionals, text="", file="", value="", switch="", editor="", **more):
    """One subcommand: how many positionals it takes, and each option's kind.
    An option is written short/long, `-` for no short one."""
    long, short = {"repo": "value", "help": "switch"}, {"R": "repo", "h": "help"}
    kinds = dict(text=text, file=file, value=value, switch=switch, editor=editor, **more)
    for kind, names in kinds.items():
        for name in names.split():
            letter, _, full = name.partition("/")
            long[full] = kind
            if letter != "-":
                short[letter] = full
    return {"positionals": positionals, "long": long, "short": short}


MANY = 1000
METADATA = ("-/add-assignee -/add-label -/add-project -/add-reviewer -/remove-assignee "
            "-/remove-label -/remove-project -/remove-reviewer m/milestone")
COMMENT = table(1, text="b/body", file="F/body-file", editor="e/editor",
                switch="-/edit-last w/web -/delete-last -/yes -/create-if-none")
RELEASE_TEXT = dict(text="t/title n/notes", file="F/notes-file")
RELEASE_VALUE = "-/discussion-category -/notes-start-tag -/target"
RELEASE_SWITCH = ("d/draft -/generate-notes -/latest p/prerelease -/notes-from-tag "
                  "-/verify-tag -/fail-on-no-commits")
WRITES = {
    ("pr", "create"): table(
        0, text="t/title b/body", file="F/body-file T/template -/recover", editor="e/editor",
        value="a/assignee B/base H/head l/label m/milestone p/project r/reviewer",
        switch="d/draft f/fill -/fill-first -/fill-verbose -/no-maintainer-edit w/web -/dry-run"),
    ("pr", "edit"): table(1, text="t/title b/body", file="F/body-file", value="B/base " + METADATA,
                          switch="-/remove-milestone"),
    ("pr", "comment"): COMMENT,
    ("pr", "review"): table(1, text="b/body", file="F/body-file",
                            switch="a/approve c/comment r/request-changes"),
    ("pr", "close"): table(1, text="c/comment", switch="d/delete-branch"),
    ("pr", "reopen"): table(1, text="c/comment"),
    ("pr", "merge"): table(
        1, text="t/subject b/body A/author-email", file="F/body-file",
        value="-/match-head-commit",
        switch="-/admin -/auto d/delete-branch -/disable-auto m/merge r/rebase s/squash"),
    ("pr", "revert"): table(1, text="t/title b/body", file="F/body-file", switch="d/draft"),
    ("issue", "create"): table(
        0, text="t/title b/body", file="F/body-file -/recover", editor="e/editor",
        value="a/assignee l/label m/milestone p/project T/template -/parent -/type "
              "-/blocked-by -/blocking",
        switch="w/web"),
    ("issue", "edit"): table(
        MANY, text="t/title b/body", file="F/body-file",
        value=METADATA + " -/parent -/type -/add-sub-issue -/remove-sub-issue -/add-blocked-by "
              "-/remove-blocked-by -/add-blocking -/remove-blocking",
        switch="-/remove-milestone -/remove-parent -/remove-type"),
    ("issue", "comment"): COMMENT,
    ("issue", "close"): table(1, text="c/comment", value="r/reason -/duplicate-of"),
    ("issue", "reopen"): table(1, text="c/comment"),
    ("release", "create"): table(MANY, value=RELEASE_VALUE, switch=RELEASE_SWITCH, **RELEASE_TEXT),
    ("release", "edit"): table(1, value="-/discussion-category -/target",
                               text="t/title n/notes -/tag", file="F/notes-file",
                               switch="-/draft -/latest -/prerelease -/verify-tag"),
    ("release", "upload"): table(MANY, switch="-/clobber"),
    # A project's draft issue is an issue's title and text too.
    ("project", "item-create"): table(1, text="-/title -/body",
                                      value="-/owner -/format q/jq t/template"),
    ("project", "item-edit"): table(
        0, text="-/title -/body -/text",
        value="-/id -/project-id -/field-id -/number -/date -/single-select-option-id "
              "-/iteration-id -/format q/jq t/template",
        switch="-/clear"),
    ("discussion", "create"): table(0, text="t/title b/body", file="F/body-file",
                                    value="c/category l/label"),
    ("discussion", "edit"): table(1, text="t/title b/body", file="F/body-file",
                                  value="c/category -/add-label -/remove-label"),
    ("discussion", "comment"): table(1, text="b/body", file="F/body-file",
                                     switch="-/delete -/edit -/yes"),
    # An artifact of an issue: each file is sent whole.
    ("issue", "artifact create"): table(MANY, text="b/body -/name", file="F/body-file",
                                        value="-/type"),
    ("issue", "artifact edit"): table(2, text="b/body -/name", file="F/body-file",
                                      value="-/restore-version"),
    # Its task description becomes the text of a pull request.
    ("agent-task", "create"): table(1, file="F/from-file", value="b/base a/custom-agent",
                                    switch="-/follow"),
}
GROUPS = ("agent-task", "discussion", "issue", "pr", "project", "release")
GROUP_ALIASES = {"agent": "agent-task", "agents": "agent-task", "agent-tasks": "agent-task"}
ALIASES = {"new": "create"}
WRITING_WORDS = frozenset([verb.split()[-1] for _, verb in WRITES] + list(ALIASES) + ["api"])
API = table(1, field="F/field", raw="f/raw-field", input="-/input", method="X/method",
            value="-/cache H/header -/hostname q/jq p/preview t/template",
            switch="i/include -/paginate -/silent -/slurp -/verbose")
# The fields of a `gh api` write that hold an identifier or a setting of the
# write, not text: one of these that is a variable is no reason to refuse.
NOT_TEXT = frozenset((
    "assignee", "assignees", "base", "branch", "commit_id", "draft", "head", "in_reply_to", "issue",
    "label", "labels", "line", "maintainer_can_modify", "make_latest", "milestone", "number", "org",
    "owner", "page", "per_page", "position", "pr", "prerelease", "ref", "repo", "reviewers", "sha",
    "side", "start_line", "start_side", "state", "state_reason", "tag_name", "target_commitish",
    "team_reviewers"))
IDENTIFIER_FIELD = re.compile(r"(?:\A|_)(?:id|number)\Z|[a-z]I[Dd]\Z|\Aid\Z")


def reads_as_option(spec, word):
    """Whether a word about to be taken as an option's value is one of the
    command's options, as it is where the table takes a switch for one with a
    value."""
    shape = word.shape()
    if shape.startswith("--"):
        return shape[2:].partition("=")[0] in spec["long"]
    return (len(shape) > 1 and shape[0] == "-" and shape[1] in spec["short"]
            and not any(c.isspace() for c in shape))


def as_query(word):
    """A query only partly written in the command, or None where what is written
    does not show it is a query and not a mutation."""
    lead, shape = word.lead().lstrip(), word.shape()
    return shape if lead.startswith(("{", "query")) else None


def not_text(key):
    name = key.partition("[")[0]
    return name in NOT_TEXT or bool(IDENTIFIER_FIELD.search(name))


def address_holds_text_unwritten(word):
    """Whether the query of an address has a value that is not written in the
    command and is not one that names something."""
    query, key, equals, unwritten = False, "", False, False
    for part in word.parts + [shellread.Part("lit", "&")]:
        value = part.value()
        if value is None:
            unwritten = query
            continue
        for character in value:
            if not query:
                query = character == "?"
            elif character == "&":
                if unwritten and not (equals and not_text(key)):
                    return True
                key, equals, unwritten = "", False, False
            elif character == "=" and not equals and not unwritten:
                equals = True
            elif not equals:
                key += character
    return False


# --- the text of one gh command ---------------------------------------------

READS = ("cat", "head", "tail", "wc", "ls", "test", "[", "[[", "grep", "egrep", "fgrep", "rg",
         "diff", "cmp", "stat", "file", "less", "more", "echo", "printf", "cd", "pwd", "pushd",
         "popd", "true", "false", ":", "git", "gh", "rm", "chmod", "mkdir", "touch", "sleep",
         "export", "set", "unset", "read", "jq", "sha256sum", "md5sum", "tee", "sed", "awk",
         "cut", "du", "nl", "realpath", "sort")
# git subcommands that rewrite files of the work tree.
TREE_CHANGES = ("am", "apply", "checkout", "cherry-pick", "merge", "mv", "pull", "rebase",
                "reset", "restore", "revert", "stash", "switch", "submodule", "worktree")
OUTPUT_OPTIONS = ("-o", "--output", "--out", "--output-file", "--output-document", "-O")
# The commands whose -o and -O are no output file: `grep -o "$pattern"`.
NO_OUTPUT_OPTION = ("[", "[[", "egrep", "fgrep", "grep", "ls", "rg", "set", "test")
# The gh commands that write files here: those that rewrite the work tree, and
# those that download into a folder.
GH_TREE_CHANGES = (("co",), ("codespace", "cp"), ("pr", "checkout"), ("repo", "sync"),
                   ("skill", "install"), ("skill", "update"))
# ... and those that change it only with an option: a checkout asked for, or the
# branch in use deleted.
GH_TREE_OPTIONS = {("issue", "develop"): r"--checkout(=|\Z)|-[A-Za-z]*c",
                   ("pr", "close"): r"--delete-branch(=|\Z)|-[A-Za-z]*d",
                   ("pr", "merge"): r"--delete-branch(=|\Z)|-[A-Za-z]*d"}
ARTIFACT_DOWNLOAD = ("issue", "artifact", "download")
GH_DOWNLOADS = (("attestation", "download"), ("release", "download"), ("run", "download"),
                ARTIFACT_DOWNLOAD)


class Write:
    """A file a command of this line writes: its path if certain, else the
    pattern its name matches, and the text written if the command holds it."""

    def __init__(self, at, path, name, content):
        self.at, self.path, self.name = at, path, name
        self.content = content

    def reaches(self, path):
        if self.path:
            return self.path == path
        return fnmatch.fnmatchcase(os.path.basename(path), self.name)


def name_pattern(word):
    """The last name `word` spells, as a pattern: what is not written is `*`, and
    an unquoted glob stays one."""
    spelled = "".join("*" if p.value() is None else p.value() for p in word.globbed().parts)
    return spelled.rstrip("/").rsplit("/", 1)[-1]


def gh_words(invocation):
    """The words of a gh command that are no option, past -R and its like."""
    found, args, at = [], invocation.words[1:], 0
    while at < len(args):
        shape = args[at].shape()
        at += 1
        if shape in ("-R", "--repo", "--hostname"):
            at += 1
        elif not shape.startswith("-"):
            found.append(shape)
    return found


def only_reads(invocation):
    """Whether a command leaves the files it names as they are. An awk program
    that redirects writes one."""
    if invocation.name == "awk":
        return not any(">" in word.shape() for word in invocation.words[1:])
    return invocation.name in READS


def work_tree(folder):
    """The work tree `folder` is in, or None."""
    while not os.path.exists(os.path.join(folder, ".git")):
        parent = os.path.dirname(folder)
        if parent == folder:
            return None
        folder = parent
    return folder


def fed(command):
    """What the command's standard input is, when the command holds it."""
    for redirect in reversed(command.redirects):
        if redirect.op in ("<<", "<<-", "<<<", "<", "<>", "<&") and redirect.fd in (None, 0):
            return redirect.text()
    return None


def written_by(line, at):
    """Every file command `at` writes, by any way of reading it. What a
    redirection is fed is told by the first."""
    command, writes = line.commands[at], []
    readings = line.readings[at]
    name = readings[0].name if readings else ""
    args = readings[0].words[1:] if readings else []

    def write(word, content=None):
        path, certain = line.path(at, word)
        if certain:
            writes.append(Write(at, os.path.realpath(path), os.path.basename(path), content))
        elif word.value() is None or word.globs():
            writes.append(Write(at, None, name_pattern(word), content))
        else:
            writes.append(Write(at, None, glob.escape(os.path.basename(path)), content))

    for redirect in command.redirects:
        target = redirect.writes()
        if target is None:
            continue
        content = None
        # xargs and parallel add arguments from their input, so what an `echo`
        # behind one writes is not what the command spells.
        added = readings and any(shellread.basename(w) in ("parallel", "xargs")
                                 for w in readings[0].prefixes)
        if redirect.fd in (None, 1) and not added:
            if name == "cat" and all(a.value() == "-" for a in args):
                content = fed(command)
            elif name in ("echo", "printf") and all(a.value() is not None for a in args):
                content = " ".join(a.value() for a in args)
            elif name == "tee":
                content = fed(command)
        write(target, content)
    for invocation in readings:
        written_by_words(command, invocation, write, name)
    return writes


def written_by_words(command, invocation, write, first):
    """What one reading of a command writes by the words it is given. `first` is
    the name the first reading has."""
    name, args = invocation.name, invocation.words[1:]
    plain = [a for a in args if not a.shape().startswith("-")]
    if name == "tee":
        for target in plain:
            write(target, fed(command))
    elif name in ("cp", "mv", "ln", "install", "rsync") and len(plain) > 1:
        # A target that ends in `/` is a folder, and only what goes into it is
        # written.
        if not plain[-1].shape().endswith("/"):
            write(plain[-1])
        for source in plain[:-1]:
            tail = source.parts if source.value() is None else [
                shellread.Part("lit", os.path.basename(source.shape()), source.quoted())]
            write(shellread.Word(plain[-1].parts + [shellread.Part("lit", "/")] + tail))
    elif name in ("sed", "perl") and any(re.match(r"-[A-Za-z0-9]*i|--in-place", a.shape())
                                        for a in args):
        for target in plain:
            write(target)
    elif name == "dd":
        for a in args:
            if a.lead().startswith("of="):
                write(a.after(3))
    for index, a in enumerate(args):
        shape = a.shape()
        if name in NO_OUTPUT_OPTION or first in NO_OUTPUT_OPTION:
            break
        if shape in OUTPUT_OPTIONS and index + 1 < len(args):
            write(args[index + 1])
        elif shape.startswith(("--output=", "--out=", "--output-file=", "--output-document=")):
            write(a.after(shape.index("=") + 1))


class Gh:
    """One `gh` write of the line: what it would send, and why that cannot be
    read where it cannot."""

    def __init__(self, line, at, invocation, writes):
        self.line, self.at, self.invocation, self.writes = line, at, invocation, writes
        self.command = invocation.command
        self.pieces, self.problems = [], []
        self.name = "gh"
        self.writing = False

    def problem(self, reason):
        self.problems.append("%s: %s" % (self.name, reason))

    def unwritten(self, what, option):
        self.problem("%s is not written in the command (a variable, or the output of a command). "
                     "%s with %s." % (what, USE_A_FILE, option))

    def inline(self, label, word, option="the option that reads a file"):
        value = word.value()
        if value is None:
            self.unwritten("the value of " + label, option)
        else:
            self.pieces.append(Piece(label, value))

    # --- files ------------------------------------------------------

    def standard_input(self, label):
        label += " (standard input)"
        for redirect in reversed(self.command.redirects):
            if redirect.fd not in (None, 0) or redirect.op not in ("<<", "<<-", "<<<", "<", "<>", "<&"):
                continue
            if redirect.op in ("<", "<>"):
                return self.read(label, redirect.word)
            text = redirect.text()
            if text is None:
                return self.problem("%s is not written in the command. %s." % (label, USE_A_FILE))
            self.pieces.append(Piece(label, text, numbered=True))
            return None
        return self.problem("%s is piped in or typed, so it cannot be read here. %s." % (label, USE_A_FILE))

    def written_here(self, path):
        """The writes of this line that reach `path`."""
        name = os.path.basename(path)
        real = os.path.realpath(path)
        found = [w for w in self.writes if w.reaches(real)]
        for at in range(self.at):
            readings = self.line.readings[at]
            if not readings:
                continue
            # git and gh rewrite trees by any reading; which program a wrapper
            # runs, and so whether it only reads, the first tells.
            invocation = readings[0]
            if any(r.name == "git" and self.git_can_write(at, r, real) or
                   r.name == "gh" and self.gh_can_write(at, r, real) for r in readings):
                found.append(Write(at, None, name, None))
            elif invocation.name not in ("git", "gh") and not only_reads(invocation) \
                    and any(name in text for text in self.mentions(at, invocation)):
                found.append(Write(at, None, name, None))
        return found

    def git_can_write(self, at, invocation, path):
        """Whether this git command rewrites a work tree `path` is in: the one it
        runs in, or the one -C names. git writes no file outside one."""
        args = invocation.words[1:]
        folder, moved = self.line.places[at]
        index = 0
        while index < len(args) and args[index].shape().startswith("-"):
            shape = args[index].shape()
            if shape == "-C" and index + 1 < len(args):
                folder = shellread.joined(folder, args[index + 1], self.line.home)
                moved = True
            index += 2 if shape in ("-C", "-c") else 1
        if index >= len(args) or args[index].value() not in TREE_CHANGES:
            return False
        return self.in_tree(folder, moved, path)

    def gh_can_write(self, at, invocation, path):
        """Whether this gh command writes where `path` is: the work tree it runs
        in, or the folder it downloads into."""
        words = gh_words(invocation)
        folder, moved = self.line.places[at]
        option = GH_TREE_OPTIONS.get(tuple(words[:2]))
        if tuple(words[:1]) in GH_TREE_CHANGES or tuple(words[:2]) in GH_TREE_CHANGES or (
                option and any(re.match(option, w.shape()) for w in invocation.words[1:])):
            return self.in_tree(folder, moved, path)
        if tuple(words[:2]) not in GH_DOWNLOADS and tuple(words[:3]) not in GH_DOWNLOADS:
            return False
        args = invocation.words[1:]
        shapes = [a.shape() for a in args]
        # One file, named: written_by has it.
        if any(s in ("-O", "--output") or s.startswith("--output=") for s in shapes):
            return False
        named = False
        for index, word in enumerate(args):
            shape = shapes[index]
            if shape in ("-D", "--dir") and index + 1 < len(args):
                word = args[index + 1]
            elif shape.startswith("--dir="):
                word = word.after(len("--dir="))
            else:
                continue
            if word.value() is None:
                return True
            folder, named = shellread.joined(folder, word, self.line.home), True
        # A folder the download names need not exist yet; one a `cd` moved to
        # that does not is one that cannot be told.
        return path.startswith(os.path.realpath(folder) + os.sep) or (
            not named and moved and not os.path.isdir(folder))

    def in_tree(self, folder, moved, path):
        tree = work_tree(folder)
        if tree is None:
            # Where the command moved to cannot be told, so neither can its tree.
            return moved and not os.path.isdir(folder)
        return path.startswith(os.path.realpath(tree) + os.sep)

    def mentions(self, at, invocation):
        """What a command is given that can name a file it writes: its words,
        and what it is fed, as a program in a here-document is."""
        fed_in = [redirect.text() or redirect.body for redirect in self.line.commands[at].redirects]
        return [w.shape() for w in invocation.words[1:]] + [text for text in fed_in if text]

    def read(self, label, word, folders=()):
        """The text of the file `word` names. `folders` are further places to
        look for a name that is not there from here."""
        if word.value() is None:
            return self.problem("the path %s names is not written in the command, so the file cannot "
                                "be read. Name the file by its path." % label)
        if word.value() in ("-", "/dev/stdin", "/proc/self/fd/0"):
            return self.standard_input(label.split(" (standard input)")[0])
        path, certain = self.line.path(self.at, word)
        if not certain:
            return self.problem("the path %s names cannot be resolved, because the command changes "
                                "folder first. Name the file by its absolute path." % label)
        written = self.written_here(path)
        if any(w.content is None for w in written):
            return self.problem("this command writes the file %s names, and sends it. Use two calls: "
                                "write the file in one and send it in the next." % label)
        for other in written:
            self.pieces.append(Piece(label + ", as this command writes it", other.content, numbered=True))
        # What the file holds now is compared too: a write that stands first may
        # never run -- after `&&`, in an `if`, a function, the background.
        candidates = [path] + [os.path.join(folder, word.value()) for folder in folders]
        texts = []
        for candidate in candidates:
            try:
                handle = os.open(candidate, os.O_RDONLY | os.O_NONBLOCK)
            except FileNotFoundError:
                continue
            except OSError:
                return self.problem("the file %s names cannot be read." % label)
            with os.fdopen(handle, "rb") as opened:
                if not stat.S_ISREG(os.fstat(handle).st_mode):
                    return self.problem("%s names what is not a regular file. %s." % (label, USE_A_FILE))
                data = opened.read(FILE_LIMIT + 1)
            if len(data) > FILE_LIMIT:
                return self.problem("the file %s names is too large to compare in time." % label)
            texts.append((candidate, data.decode("utf-8", "surrogateescape")))
        if not texts and not written:
            return self.problem("the file %s names is missing. %s." % (label, USE_A_FILE))
        for candidate, text in texts:
            self.pieces.append(Piece(label, text, path=candidate, rewritten=bool(written)))
        return None

    # --- options ----------------------------------------------------

    def split(self, spec, args):
        """(positionals, [(long name, kind, value word or None)]), or None for a
        command whose options cannot be told apart. An option the table does not
        hold is given as ("", "unknown", None)."""
        positionals, options, at = [], [], 0
        while at < len(args):
            word = args[at]
            at += 1
            lead, shape = word.lead(), word.shape()
            if shape == "--":
                positionals.extend(args[at:])
                break
            if lead.startswith("--"):
                name, equals, _ = lead[2:].partition("=")
                if not equals and word.value() is None:
                    return self.problem("an option's name is not written in the command.")
                kind = spec["long"].get(name)
                if kind is None:
                    options.append(("", "unknown", None))
                    continue
                value = word.after(len(name) + 3) if equals else None
                if value is None and kind not in ("switch", "editor"):
                    value, at = (args[at], at + 1) if at < len(args) else (None, at)
                    if value is not None and reads_as_option(spec, value):
                        return self.problem(MISREAD % ("--" + name))
                options.append((name, kind, value))
            elif lead.startswith("-") and shape != "-":
                index = 1
                while index < len(shape):
                    if index >= len(lead):
                        return self.problem("an option is not written in the command.")
                    name = spec["short"].get(lead[index])
                    if name is None:
                        options.append(("", "unknown", None))
                        break
                    kind = spec["long"][name]
                    index += 1
                    value = None
                    if kind not in ("switch", "editor"):
                        if index < len(shape):
                            start = index + 1 if lead[index:index + 1] == "=" else index
                            value = word.after(start)
                        elif at < len(args):
                            value, at = args[at], at + 1
                            if reads_as_option(spec, value):
                                return self.problem(MISREAD % ("--" + name))
                        options.append((name, kind, value))
                        break
                    options.append((name, kind, None))
            else:
                positionals.append(word)
        return positionals, options

    def subcommand(self, group, verb, args):
        spec = WRITES[(group, verb)]
        self.name = "gh %s %s" % (group, verb)
        parsed = self.split(spec, args)
        if parsed is None:
            return
        positionals, options = parsed
        self.writing = True
        if any(w.spreads() for w in args):
            self.problem(MANY_WORDS)
        dynamic = [w for w in positionals if w.value() is None and w.splits()]
        if len(positionals) > spec["positionals"]:
            written = all(w.value() is not None for w in positionals)
            self.problem(SURPLUS if written else
                         "an argument is not written in the command, and could carry options.")
        elif dynamic and (not any(name not in ("repo", "help") for name, _, _ in options)
                          or spec["positionals"] == MANY and positionals[0].value() is not None):
            # An unquoted variable may stand where a number goes, when the
            # command's own options say what it writes.
            self.problem(UNQUOTED)
        for name, kind, value in options:
            label = "--" + name
            if kind == "unknown":
                self.problem(UNKNOWN_OPTION)
            elif kind == "editor":
                self.problem("%s opens an editor, whose text cannot be read here. %s with "
                             "the option that reads a file." % (label, USE_A_FILE))
            elif value is None:
                continue
            elif kind == "text":
                files = "--notes-file" if name == "notes" else "--body-file"
                self.inline(label, value, files)
            elif kind == "file":
                folders = self.template_folders() if name == "template" else ()
                self.read(label, value, folders)
        if group == "release":
            self.release_positionals(verb, positionals)
        elif group == "agent-task":
            for word in positionals:
                self.inline("the task description", word, "--from-file")
        elif verb == "artifact create":
            for word in positionals[1:]:
                self.artifact(word)
        self.added_arguments()

    def artifact(self, word):
        """A file or a link an artifact is made from, `#name` after it."""
        shape = word.shape()
        if re.match(r"https?://", shape):
            return self.inline("an artifact's link", word, "a link written in the command")
        if "#" in shape:
            at = shape.index("#")
            self.inline("an artifact's name", word.after(at + 1), "a name written in the command")
            word = word.before(at)
        return self.read("an artifact's file", word)

    def added_arguments(self):
        if any(shellread.basename(w) in ("parallel", "xargs") for w in self.invocation.prefixes):
            self.problem("xargs or parallel adds arguments from its input, which cannot be read "
                         "here. %s." % USE_A_FILE)

    def release_positionals(self, verb, positionals):
        """A tag being created is a release's title, and an asset's label is
        written after `#`."""
        if verb == "create" and positionals and positionals[0].value() is not None:
            self.pieces.append(Piece("the tag", positionals[0].value()))
        if verb in ("create", "upload"):
            for asset in positionals[1:]:
                if "#" in asset.shape():
                    label = asset.after(asset.shape().index("#") + 1)
                    self.inline("an asset's label", label, "a label written in the command")
                elif asset.parts[-1].value() is None:
                    self.problem("an asset is not written to its end, and could carry a label after "
                                 "`#`. Write its file name out.")

    def template_folders(self):
        folder = work_tree(self.line.places[self.at][0])
        if folder is None:
            return ()
        return tuple(os.path.join(folder, below) for below in
                     ("", ".github", ".github/PULL_REQUEST_TEMPLATE", "docs",
                      "PULL_REQUEST_TEMPLATE", "docs/PULL_REQUEST_TEMPLATE"))

    # --- gh api -----------------------------------------------------

    def api(self, args):
        self.name = "gh api"
        parsed = self.split(API, args)
        if parsed is None:
            return
        positionals, options = parsed
        # Before the method is asked: an option that makes it a write can be in
        # what is not written.
        if any(w.spreads() for w in args):
            self.problem(MANY_WORDS)
        elif len(positionals) > 1 and not any(kind == "unknown" for _, kind, _ in options):
            # With an option gh does not know the extra one is its value, and gh
            # stops at the option.
            written = all(w.value() is not None for w in positionals)
            self.problem(SURPLUS if written else
                         "an argument is not written in the command, and could carry options.")
        elif any(w.splits() and all(p.value() is None for p in w.parts) for w in positionals):
            # `$ARGS`, and not `$R/issues`, which is an address.
            self.problem(UNQUOTED)
        fields, inputs, method = [], [], None
        for name, kind, value in options:
            if kind == "method" and value is not None:
                method = (value.value() or "").upper() or "?"
            elif kind in ("field", "raw") and value is not None:
                fields.append((kind, value))
            elif kind == "input" and value is not None:
                inputs.append(value)
        if method is None:
            method = "POST" if fields or inputs else "GET"
        if method in ("GET", "HEAD"):
            return
        self.added_arguments()
        # On a read an option gh does not know sends nothing: gh stops at it.
        if any(kind == "unknown" for _, kind, _ in options):
            self.problem(UNKNOWN_OPTION)
        endpoint = positionals[0] if positionals else shellread.Word()
        if endpoint.shape().strip("/") == "graphql" and not self.mutates(fields, inputs):
            return
        self.writing = True
        query = endpoint.shape().partition("?")[2]
        if query:
            self.pieces.append(Piece("the query of the address", query))
        if address_holds_text_unwritten(endpoint):
            self.unwritten("a value in the query of the address", "-F name=@file")
        for kind, word in fields:
            self.field(kind, word)
        for word in inputs:
            self.read("--input", word)

    def field_parts(self, kind, word):
        """(the field's name, its value as a word, the file it reads or None)"""
        key, equals, _ = word.lead().partition("=")
        if not equals:
            return None, word, None
        value = word.after(len(key) + 1)
        if kind == "field" and value.lead().startswith("@"):
            return key, value, value.after(1)
        return key, value, None

    def mutates(self, fields, inputs):
        """Whether a graphql call writes. One whose query cannot be read is
        taken to."""
        queries = []
        for kind, word in fields:
            key, value, path = self.field_parts(kind, word)
            if key is None:
                return True
            if key == "query":
                if path is None:
                    queries.append(value.value() if value.value() is not None else as_query(value))
                else:
                    queries.append(self.text_of(path))
        for word in inputs:
            queries.append(self.text_of(word))
        return not queries or any(q is None or re.search(r"\bmutation\b", q) for q in queries)

    def text_of(self, word):
        """The text of the file `word` names, for telling a query from a
        mutation; None where it cannot be read."""
        probe = Gh(self.line, self.at, self.invocation, self.writes)
        probe.read("a query", word)
        if probe.problems or not probe.pieces:
            return None
        return "\n".join(piece.text for piece in probe.pieces)

    def field(self, kind, word):
        flag = "--field" if kind == "field" else "--raw-field"
        key, value, path = self.field_parts(kind, word)
        if key is None:
            return self.unwritten("a field of " + flag, "--input, or -F name=@file")
        label = "%s %s" % (flag, key if re.match(r"[A-Za-z_][A-Za-z0-9_\[\]-]{0,40}\Z", key) else "a field")
        if path is not None:
            return self.read(label, path)
        if value.value() is None and not_text(key):
            return None
        return self.inline(label, value, "-F %s=@file" % "name")

    def look(self):
        """Read the words after `gh`."""
        args = self.invocation.words[1:]
        path, at = [], 0
        while at < len(args) and len(path) < (3 if path == ["issue", "artifact"] else 2):
            word = args[at]
            at += 1
            shape = word.shape()
            if shape.startswith("-"):
                if shape in ("-R", "--repo", "--hostname"):
                    at += 1
                elif not (shape in ("--help", "--version") or re.match(r"--(repo|hostname)=|-R.", shape)):
                    # gh gives an option it does not know the next word as a
                    # value, so which subcommand runs cannot be told (GH-118).
                    # With no verb that writes after it, none runs.
                    if any(w.value() is None or w.value() in WRITING_WORDS for w in args[at:]):
                        return self.problem("an option stands before the subcommand, so which "
                                            "subcommand runs cannot be told. Put it after.")
                continue
            if word.value() is None:
                return self.problem("the subcommand is not written in the command.")
            path.append(word.value())
            if path == ["api"]:
                return self.api(args[at:])
            if len(path) == 1:
                path[0] = GROUP_ALIASES.get(path[0], path[0])
                if path[0] not in GROUPS:
                    return None
        if len(path) > 1:
            group, verb = path[0], ALIASES.get(path[-1], path[-1])
            if len(path) == 3:
                verb = "artifact " + verb
            if (group, verb) in WRITES:
                self.subcommand(group, verb, args[at:])
        return None


def collect(line):
    """(the pieces of text the line would send, the reasons some cannot be read)"""
    writes = [w for at in range(len(line.commands)) for w in written_by(line, at)]
    pieces, problems = [], []
    for at, readings in enumerate(line.readings):
        for number, invocation in enumerate(readings):
            if invocation.name != "gh":
                continue
            gh = Gh(line, at, invocation, writes)
            gh.look()
            if gh.pieces and line.unknown[at]:
                gh.problem(MOVED_UNREAD)
            # A later reading of the same command repeats only what it adds.
            pieces.extend(gh.pieces)
            problems.extend(gh.problems)
    return pieces, list(dict.fromkeys(problems))


def wraps_a_write(line, depth=0):
    """Whether a shell or eval of this line is handed a gh write as text."""
    if depth >= shellread.WRAPPED:
        return False
    for at, readings in enumerate(line.readings):
        for invocation in readings:
            for text in shellread.payloads(invocation):
                try:
                    inner = shellread.Line(text, line.words, line.places[at][0], line.home)
                except shellread.Unreadable:
                    continue
                for number, found in enumerate(inner.readings):
                    for reading in found:
                        if reading.name != "gh":
                            continue
                        gh = Gh(inner, number, reading, [])
                        gh.look()
                        if gh.writing or gh.problems:
                            return True
                if wraps_a_write(inner, depth + 1):
                    return True
    return False


# --- the comparison ---------------------------------------------------------

def encoded(text):
    try:
        return text.encode("utf-8", "surrogateescape")
    except UnicodeEncodeError:
        return text.encode("utf-8", "surrogatepass")


def compare(pieces, guard_dir, cwd, deadline):
    """[(piece, line number, setting name)], and the pieces whose path holds a
    value. Raises Refused when the comparison could not be made."""
    program = os.path.join(HERE, "envcompare.py")
    if not os.path.isfile(program):
        raise Refused("the comparison program is missing from the plugin.")
    lines, origins = [], []
    for piece in pieces:
        for number, text in enumerate(piece.text.split("\n"), 1):
            lines.append(text)
            origins.append((piece, number))
        if piece.path is not None:
            lines.append(piece.path)
            origins.append((piece, 0))
    if not os.path.isdir(cwd):
        cwd = "/"
    running = subprocess.Popen(
        [sys.executable, "-I", "-B", program, "scan", "--settings", guard_dir], cwd=cwd,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        start_new_session=True)
    try:
        out, err = running.communicate(encoded("\n".join(lines)),
                                       timeout=max(deadline - time.monotonic(), 0.1))
    except subprocess.TimeoutExpired:
        try:
            os.killpg(running.pid, signal.SIGKILL)
        except OSError:
            pass
        raise Refused("the comparison did not finish within %d s." % LIMIT)
    status = running.returncode
    if status == 0:
        return [], set()
    if status == 10:
        found, hidden = [], set()
        for text in out.decode("utf-8", "replace").splitlines():
            match = re.match(r"line (\d+): (.*)\Z", text)
            if not match or not 0 < int(match.group(1)) <= len(origins):
                raise Refused("the comparison found a value and did not say where.")
            piece, number = origins[int(match.group(1)) - 1]
            if number:
                found.append((piece, number, match.group(2)))
            else:
                hidden.add(piece)
        if not out.strip():
            raise Refused("the comparison found a value and did not say where.")
        return found, hidden
    # Only the lines the program is known to write are passed on: anything else
    # it prints is not known to hold no value.
    reasons = [text[len("env guard: could not check: "):]
               for text in err.decode("utf-8", "replace").splitlines()
               if text.startswith("env guard: could not check: ")]
    if status == 2 and reasons:
        raise Refused(*["it could not check: %s" % reason for reason in reasons])
    raise Refused("the comparison program failed (exit %d)." % status)


def report(found, hidden, guard_dir):
    print("Blocked: %s: this gh command would send a value from an .env file on this computer." % GUARD,
          file=sys.stderr)
    seen = []
    for piece, number, name in found:
        where = piece.label
        if piece.path is not None:
            where += " " + (HIDDEN_PATH if piece in hidden else piece.path)
        if piece.numbered:
            where += ", line %d" % number
        entry = "  %s: %s" % (where, name)
        if entry not in seen:
            seen.append(entry)
    for entry in seen[:40]:
        print(entry, file=sys.stderr)
    if len(seen) > 40:
        print("  and %d more" % (len(seen) - 40), file=sys.stderr)
    if any(piece.rewritten for piece, _, _ in found):
        print("This command writes that file before sending it, and the write may never run. Write "
              "it in one call and send it in the next.", file=sys.stderr)
    print("Take the value out. If it is public, its owner can add an exception in %s."
          % os.path.join(guard_dir, "settings.json"), file=sys.stderr)


# --- the hook ---------------------------------------------------------------

def folders_of(line, cwd):
    """The folders whose `.env` files count: the one the line starts in, and
    each one a command of it runs in. Every one, since a move can be one that
    never runs."""
    found = {os.path.realpath(cwd): cwd}
    for folder, _ in line.places:
        # A pattern is every folder it matches, as the shell expands it.
        matched = [folder] if os.path.isdir(folder) else list(
            itertools.islice(glob.iglob(folder), MATCHES + 1))
        if len(matched) > MATCHES:
            raise Refused("a cd pattern matches more than %d folders, too many to compare in. "
                          "Name the folder." % MATCHES)
        for each in matched:
            if os.path.isdir(each):
                found.setdefault(os.path.realpath(each), each)
    return list(found.values())

def check(arguments, deadline):
    home = os.environ.get("HOME", "")
    standing = state(home)
    if standing == "never":
        return 0
    guard_dir = os.path.join(home, ".agent-guards")
    payload = json.load(sys.stdin.buffer)
    command = payload["tool_input"]["command"]
    cwd = payload.get("cwd")
    if not isinstance(cwd, str) or not os.path.isabs(cwd):
        cwd = os.getcwd()
    words = shellread.Words(arguments["--control"], arguments["--options"], arguments["--operands"])
    try:
        line = shellread.Line(command, words, cwd, home)
    except shellread.Unreadable as error:
        raise Refused("the command could not be read: %s." % error)
    pieces, problems = collect(line)
    # The expression on the raw line is the backstop for what the reader does
    # not know it has missed.
    if wraps_a_write(line) or "--wrapped" in arguments \
            and shellread.wrapper_runs(command, line, arguments["--wrapper"]):
        problems.append("a gh write inside a shell wrapper is refused, because its text cannot be "
                        "read through the quoted payload. Run it unwrapped.")
    if not pieces and not problems:
        return 0
    if standing == "broken":
        raise Refused("the env guard's git hook is installed on this computer and its settings are "
                      "missing, so there is nothing to compare with. Its owner runs the installer again.")
    if problems:
        raise Refused(*problems)
    found, hidden = [], set()
    for folder in folders_of(line, cwd):
        more, paths = compare(pieces, guard_dir, folder, deadline)
        found += more
        hidden |= paths
    if not found:
        return 0
    report(found, hidden, guard_dir)
    return 2


def arguments_of(argv):
    arguments, at = {}, 0
    while at < len(argv):
        if argv[at] == "--wrapped":
            arguments["--wrapped"] = True
            at += 1
        else:
            arguments[argv[at]] = argv[at + 1]
            at += 2
    return arguments


def out_of_time(number, frame):
    raise Refused("the check did not finish within %d s." % LIMIT)


def main(argv):
    deadline = time.monotonic() + LIMIT
    try:
        sys.stderr.reconfigure(errors="backslashreplace")
        if argv[:1] == ["state"]:
            print(state(os.environ.get("HOME", "")))
            return 0
        signal.signal(signal.SIGALRM, out_of_time)
        # One second past what the comparison is given, so that it is stopped by
        # its own timeout, which stops what it started.
        signal.alarm(LIMIT + 1)
        return check(arguments_of(argv[1:]), deadline)
    except Refused as error:
        for reason in error.reasons:
            print("Blocked: %s: %s" % (GUARD, reason), file=sys.stderr)
        return 2
    except BaseException as error:
        print("Blocked: %s could not check this command: unexpected %s. Refusing rather than permitting."
              % (GUARD, type(error).__name__), file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
