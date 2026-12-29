#!/usr/bin/env python3
"""The comparison program of the env guard (AG-282).

Does a text hold any part of a value from an .env file of the configured
folders, or of the repository it is run in?

    envcompare.py scan < text      what a text holds
    envcompare.py refresh          rebuild the stored list of .env files

Each takes `--settings DIR` after it, for the copy the plugin ships, which is not
in the folder the installer chose (AG-284).

`scan` has three results and no others: exit 0, clean; exit 10, found, with a
line `line N: SETTING_NAME` each on stdout; exit 2, could not check. Anything
else is to be read as could not check.

NOTHING HERE PRINTS A VALUE, OR A PART OF ONE, from an .env file. Messages are
built from setting names, line numbers, paths and the keys of the settings; once
the values have been read, a path that holds one is not shown; and an exception
nobody expected is named by its type alone.

It reads its settings and keeps its files in the folder it is installed in,
which the installer chooses, or in the one named on the command line, so no
environment variable moves them.
"""

import base64
import bisect
import errno
import fcntl
import fnmatch
import html
import ipaddress
import json
import os
import re
import stat
import subprocess
import sys
import time
import urllib.parse

CLEAN, CANNOT, FOUND = 0, 2, 10

SETTINGS = "settings.json"
STORED_LIST = "files.json"
LOCK = "refresh.lock"
RUNNING = "refresh.running"
FAILED = "refresh.failed"
# Written by a check that wants a refresh, removed by the refresh that ran.
DUE = "refresh.due"
# What is shown in place of a path that would show a value.
HIDDEN_PATH = "<a path that holds a value>"
# A list older than this is refreshed behind the check that used it.
REFRESH_AFTER_SECONDS = 60
# A refresh asked for this long ago and not run is not coming.
OVERDUE_AFTER_SECONDS = 600

SETTING_KEYS = ("folders", "exclude", "except_names", "except_values")


class CannotCheck(Exception):
    """A reason the text could not be checked. It is printed: paths, line numbers,
    setting keys and exception types, never a line of an .env file."""

    def __init__(self, *reasons):
        Exception.__init__(self, *reasons)
        self.reasons = list(reasons)


class Missing(Exception):
    pass


# --- settings ---------------------------------------------------------------

def load_settings(guard_dir):
    path = os.path.join(guard_dir, SETTINGS)
    try:
        with open(path, "rb") as handle:
            data = json.loads(handle.read().decode("utf-8"))
    except FileNotFoundError:
        raise CannotCheck("the settings are missing: %s" % path)
    except OSError:
        raise CannotCheck("the settings cannot be read: %s" % path)
    except ValueError as error:
        line = getattr(error, "lineno", None)
        where = ", line %d" % line if line else ""
        raise CannotCheck("the settings are not JSON: %s%s" % (path, where))
    return checked_settings(data, path, os.path.dirname(guard_dir))


def checked_settings(data, path, home):
    """The settings, with every list present and ~ expanded to the home folder
    the settings folder is in, never to $HOME."""
    if not isinstance(data, dict):
        raise CannotCheck("the settings are not a JSON object: %s" % path)
    unknown = sorted(set(data) - set(SETTING_KEYS))
    if unknown:
        raise CannotCheck("the settings hold an unknown key, %s: %s" % (unknown[0], path))
    settings = {}
    for key in SETTING_KEYS:
        values = data.get(key, [])
        if not isinstance(values, list) or not all(isinstance(v, str) for v in values):
            raise CannotCheck("in the settings, %s is not a list of strings: %s" % (key, path))
        settings[key] = list(values)

    def expanded(entry):
        if entry == "~" or entry.startswith("~/"):
            return home + entry[1:]
        return entry

    settings["folders"] = [os.path.normpath(expanded(f)) for f in settings["folders"]]
    settings["exclude"] = [expanded(e) for e in settings["exclude"]]
    if not settings["folders"]:
        raise CannotCheck("the settings name no folder: %s" % path)
    for folder in settings["folders"]:
        if not os.path.isabs(folder):
            raise CannotCheck("a configured folder is not an absolute path: %s" % folder)
    return settings


# --- finding the files ------------------------------------------------------

# Vim's swap and undo files, kate's, and an emacs lock: named after the .env
# file, not one, and binary or a link to nowhere. An editor's backup is read.
EDITOR_FILE = re.compile(r"\.sw[a-px]\Z|\.un~\Z|\.kate-swp\Z|\A\.#")
ENCRYPTED_FILE = re.compile(r"\.(gpg|asc|age|enc)\Z")
# A copy an editor keeps beside a file: name~ and emacs's #name#.
COPY = re.compile(r"\A#(.+)#\Z|\A(.+?)~+\Z")
# Under a name the brief did not ask for, these are programs and documents, as
# .env-cmdrc.js and process.env.d.ts are.
PROGRAM_FILE = re.compile(
    r"\.([cm]?[jt]sx?|cfg|go|html|ini|java|jsonc|lua|md|php|ps1|py|pyc|rb|rs|sh|tfvars|toml|txt"
    r"|xml|ya?ml)\Z")
# .env with something before or after it.
ENV_NAME = re.compile(r"\.env(?=[._-]|\Z)")
# What begins like one and is none is listed by the trial run.
NAMED_ALIKE = re.compile(r"\A\.env")


def copied_from(name):
    """The name of the file `name` is a copy of, or `name` itself."""
    match = COPY.match(name)
    return (match.group(1) or match.group(2)) if match else name


def is_env_like(name):
    """Named as an .env file is, whether or not it is read."""
    return bool(ENV_NAME.search(copied_from(name)))


def why_not_read(name):
    """Why a file named as an .env file is not one that is read, or None."""
    original = copied_from(name)
    if original.endswith((".env.example", ".env_example", ".env-example")):
        return "an example file"
    if EDITOR_FILE.search(name):
        return "an editor's file"
    if ENCRYPTED_FILE.search(original):
        return "an encrypted file"
    # .env, .env.NAME and NAME.env are read whatever they end with.
    asked_for = original.startswith(".env.") or original.endswith(".env")
    if not asked_for and PROGRAM_FILE.search(original):
        return "not in the .env form"
    return None


def is_env_name(name):
    return is_env_like(name) and why_not_read(name) is None


def asked_for(name):
    """Whether the brief's own patterns name it: .env, .env.NAME, NAME.env. A
    file under any other name is read as far as it can be: one that cannot be is
    left out, and only a name written as environment names are passes."""
    return name.startswith(".env.") or name.endswith(".env")


def why_left_out(name):
    """What the trial run says of a file it lists and does not read."""
    if not is_env_like(name):
        return "a name that is not read"
    return why_not_read(name) or "excluded"


def excluded(path, patterns, tops=()):
    """Whether `path`, or a folder above it and below `tops`, is excluded."""
    while patterns:
        for pattern in patterns:
            bare = pattern.rstrip("/")
            if path == bare or fnmatch.fnmatchcase(path, pattern):
                return True
        path = os.path.dirname(path)
        if path in tops or path == os.path.dirname(path):
            return False
    return False


def stops(settings, guard_dir):
    """The folders above which no exclusion is looked for: the configured ones,
    and the home folder, which a work tree outside them is usually in."""
    return set(settings["folders"]) | {os.path.dirname(guard_dir)}


def is_git_folder(entries):
    return {"HEAD", "objects", "refs"} <= {entry.name for entry in entries}


def listing(folder, follow_links, unreadable):
    """(the folders to search, everything else) of one folder, as entries. One
    entry that cannot be asked about does not hide the others. git's own refs
    and logs are left out: a branch can have the name of an .env file."""
    folders, others = [], []
    with os.scandir(folder) as entries:
        for entry in entries:
            try:
                is_folder = entry.is_dir(follow_symlinks=follow_links)
            except OSError as error:
                # A link that leads to itself leads to no folder.
                if error.errno != errno.ELOOP:
                    unreadable.append(entry.path)
                    continue
                is_folder = False
            (folders if is_folder else others).append(entry)
    if any(entry.name in ("refs", "logs") for entry in folders) and is_git_folder(folders + others):
        folders = [entry for entry in folders if entry.name not in ("refs", "logs")]
    return folders, others


def walk_env_files(top, exclude, unreadable, follow_links=False, tops=(), visited=None):
    """Every file under `top` with the name of an .env file. A folder with such
    a name is no file. A folder that cannot be listed is added to `unreadable`.
    With `follow_links`, a folder reached through a link is searched as well,
    each folder once. A folder in `visited` is not gone into again, and every
    one gone into is added to it."""
    pending, searched = [top], set()
    while pending:
        folder = pending.pop()
        if visited is not None:
            if folder in visited:
                continue
            visited.add(folder)
        try:
            if follow_links:
                found = os.stat(folder)
                if (found.st_dev, found.st_ino) in searched:
                    continue
                searched.add((found.st_dev, found.st_ino))
            folders, others = listing(folder, follow_links, unreadable)
            for entry in folders:
                if not (excluded(entry.path, exclude, tops) or excluded(entry.path + "/", exclude, tops)):
                    pending.append(entry.path)
            for entry in others:
                if is_env_name(entry.name) and not excluded(entry.path, exclude, tops):
                    yield entry.path
        except FileNotFoundError:
            continue
        except OSError:
            unreadable.append(folder)


def search_folders(settings):
    """(the .env files of the configured folders, the reasons the search fell short)"""
    files, problems, unreadable = set(), [], []
    for folder in settings["folders"]:
        if not os.path.isdir(folder):
            problems.append("a configured folder is missing: %s" % folder)
            continue
        files.update(walk_env_files(folder, settings["exclude"], unreadable, follow_links=True,
                                    tops=settings["folders"]))
    problems.extend("a folder cannot be searched: %s" % folder for folder in unreadable)
    return sorted(files), problems


def git_output(cwd, *arguments):
    """(exit status, output) of git, run where the check is made."""
    result = subprocess.run(["git"] + list(arguments), cwd=cwd,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return result.returncode, result.stdout


def work_tree_of_git_folder(folder):
    """The work tree a submodule's git folder records, or None."""
    config = os.path.join(folder, "config")
    if not os.path.isfile(config) or os.path.exists(os.path.join(folder, ".git")):
        return None
    status, value = git_output(None, "config", "--file", config, "--get", "core.worktree")
    if status != 0:
        return None
    return os.path.normpath(os.path.join(folder, os.fsdecode(value.rstrip(b"\n"))))


def repo_worktrees(cwd):
    """The work trees of the repository `cwd` is in, none when it is in none."""
    probe = os.path.abspath(cwd)
    while not os.path.exists(os.path.join(probe, ".git")):
        parent = os.path.dirname(probe)
        if parent == probe:
            if "GIT_DIR" not in os.environ:
                return []
            break
        probe = parent
    # -z needs git 2.36.
    status, output = git_output(cwd, "worktree", "list", "--porcelain", "-z")
    separator = b"\0"
    if status != 0:
        status, output = git_output(cwd, "worktree", "list", "--porcelain")
        separator = b"\n"
    if status != 0:
        raise CannotCheck("the work trees of this repository could not be listed")
    trees, path, bare = [], None, False
    for field in output.split(separator):
        if field.startswith(b"worktree "):
            path, bare = os.fsdecode(field[len(b"worktree "):]), False
        elif field == b"bare":
            bare = True
        elif not field and path is not None:
            if not bare and os.path.isdir(path):
                trees.append(work_tree_of_git_folder(path) or path)
            path = None
    # The list names the git folder, not the work tree, of a submodule and of a
    # repository whose git folder is elsewhere.
    status, inside = git_output(cwd, "rev-parse", "--is-inside-work-tree")
    if status == 0 and inside.strip() == b"true":
        status, top = git_output(cwd, "rev-parse", "--show-toplevel")
        if status != 0:
            raise CannotCheck("the work tree of this repository could not be found")
        top = os.fsdecode(top.rstrip(b"\n"))
        if top not in trees:
            trees.append(top)
    return trees


# --- the stored list --------------------------------------------------------

def write_atomically(path, data, mode=0o600):
    temporary = "%s.%d" % (path, os.getpid())
    with os.fdopen(os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, mode), "wb") as handle:
        handle.write(data)
    os.chmod(temporary, mode)
    os.replace(temporary, path)


def stored_list_bytes(files):
    return (json.dumps({"files": files}, indent=1) + "\n").encode("ascii")


def save_stored_list(guard_dir, files):
    """Write the list of paths; an unchanged list is only marked as current.
    True when the content changed."""
    path = os.path.join(guard_dir, STORED_LIST)
    data = stored_list_bytes(files)
    try:
        with open(path, "rb") as handle:
            if handle.read() == data:
                os.utime(path)
                return False
    except FileNotFoundError:
        pass
    write_atomically(path, data)
    return True


def read_stored_list(guard_dir):
    path = os.path.join(guard_dir, STORED_LIST)
    try:
        with open(path, "rb") as handle:
            data = json.loads(handle.read().decode("ascii"))
    except FileNotFoundError:
        raise CannotCheck("the stored list of .env files is missing; run the installer again")
    except (OSError, ValueError):
        raise CannotCheck("the stored list of .env files cannot be read: %s" % path)
    files = data.get("files") if isinstance(data, dict) else None
    if not isinstance(files, list) or not all(isinstance(f, str) for f in files):
        raise CannotCheck("the stored list of .env files is broken: %s" % path)
    return files


def lock_refresh(guard_dir):
    """The descriptor of the refresh lock, or None while a refresh holds it."""
    handle = os.open(os.path.join(guard_dir, LOCK), os.O_RDWR | os.O_CREAT, 0o600)
    try:
        fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        os.close(handle)
        return None
    return handle


def remove_if_there(path):
    try:
        os.remove(path)
    except FileNotFoundError:
        pass


def refresh(guard_dir):
    """Search the configured folders and store what was found. What it could not
    do is left in a file, which makes the next check refuse."""
    handle = lock_refresh(guard_dir)
    if handle is None:
        return
    running = os.path.join(guard_dir, RUNNING)
    failed = os.path.join(guard_dir, FAILED)
    try:
        write_atomically(running, b"")
        try:
            settings = load_settings(guard_dir)
            files, problems = search_folders(settings)
            if not problems:
                save_stored_list(guard_dir, files)
            else:
                # The record is a file the hook writes: it names no value.
                values = read_files(files, settings)[0]
                problems = [values.shown(p, "a reason whose path holds a value") for p in problems]
        except CannotCheck as error:
            problems = error.reasons
        except Exception as error:
            problems = ["unexpected %s" % type(error).__name__]
        if problems:
            write_atomically(failed, (json.dumps(problems) + "\n").encode("ascii"))
        else:
            remove_if_there(failed)
        remove_if_there(running)
        remove_if_there(os.path.join(guard_dir, DUE))
    finally:
        os.close(handle)


def refresh_running(guard_dir):
    handle = lock_refresh(guard_dir)
    if handle is None:
        return True
    os.close(handle)
    return False


def refresh_problems(guard_dir):
    """Why the last refresh did not succeed; nothing when it did, or runs now."""
    try:
        with open(os.path.join(guard_dir, FAILED), "rb") as handle:
            reasons = json.loads(handle.read().decode("ascii"))
        return ["the last refresh of the stored list failed (%s)" % reason for reason in reasons]
    except FileNotFoundError:
        pass
    try:
        asked = os.stat(os.path.join(guard_dir, DUE)).st_mtime
    except FileNotFoundError:
        pass
    else:
        if time.time() - asked > OVERDUE_AFTER_SECONDS and not refresh_running(guard_dir):
            return ["the stored list was not refreshed when a check asked for it"]
    running = os.path.join(guard_dir, RUNNING)
    if os.path.exists(running):
        handle = lock_refresh(guard_dir)
        if handle is not None:
            try:
                if os.path.exists(running):
                    return ["the last refresh of the stored list did not finish"]
            finally:
                os.close(handle)
    return []


def ask_for_refresh(guard_dir):
    """A refresh that cannot write says nothing, so the asking check does: what
    it cannot leave a request in cannot be refreshed."""
    try:
        if not os.access(guard_dir, os.W_OK):
            raise PermissionError
        # An older request keeps its time, so that one never served grows old.
        os.close(os.open(os.path.join(guard_dir, DUE), os.O_WRONLY | os.O_CREAT, 0o600))
    except OSError:
        raise CannotCheck("the stored list cannot be refreshed: %s is not writable" % guard_dir)


def start_refresh_if_due(guard_dir):
    """Refresh behind the back of the check, which does not wait for it."""
    due = any(os.path.exists(os.path.join(guard_dir, name)) for name in (FAILED, RUNNING, DUE))
    if not due:
        try:
            age = time.time() - os.stat(os.path.join(guard_dir, STORED_LIST)).st_mtime
        except OSError:
            due = True
        else:
            due = age > REFRESH_AFTER_SECONDS or age < 0
    if not due:
        return
    ask_for_refresh(guard_dir)
    environment = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    subprocess.Popen(
        [sys.executable, "-I", "-B", os.path.abspath(__file__), "refresh", "--settings", guard_dir],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        env=environment, cwd="/", start_new_session=True)


# --- reading the files ------------------------------------------------------

def read_env_file(path):
    """The text of an .env file. Never opens what would not end or would block."""
    try:
        handle = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    except FileNotFoundError:
        if os.path.islink(path):
            raise CannotCheck("an .env file is a link that leads nowhere: %s" % path)
        raise Missing()
    except OSError:
        raise CannotCheck("an .env file cannot be read: %s" % path)
    try:
        if not stat.S_ISREG(os.fstat(handle).st_mode):
            raise CannotCheck("an .env file is not a regular file: %s" % path)
        chunks = []
        while True:
            chunk = os.read(handle, 1 << 16)
            if not chunk:
                break
            chunks.append(chunk)
    except OSError:
        raise CannotCheck("an .env file cannot be read: %s" % path)
    finally:
        os.close(handle)
    data = b"".join(chunks)
    if b"\0" in data:
        line = data[:data.index(b"\0")].count(b"\n") + 1
        raise CannotCheck("an .env file cannot be parsed: %s, line %d" % (path, line))
    if data.startswith(b"\xef\xbb\xbf"):
        data = data[3:]
    return data.decode("utf-8", "surrogateescape")


NAME = r"[A-Za-z_][A-Za-z0-9_.-]*"
ASSIGNMENT = re.compile(r"[ \t]*(?:export[ \t]+)?(" + NAME + r")[ \t]*=(.*)\Z")
# A setting that is commented out is often an older value that still works.
COMMENTED = re.compile(r"[ \t]*#[# \t]*(?:export[ \t]+)?(" + NAME + r")[ \t]*=(.*)\Z")
EXPORT_ONLY = re.compile(r"[ \t]*export(?:[ \t]+" + NAME + r")+[ \t]*(?:#.*)?\Z")
ENV_STYLE = re.compile(r"[A-Z_][A-Z0-9_]*\Z")
COMMENT_ALONE = re.compile(r"#(?:[ \t]|\Z)")
# Where a shell would end an unquoted value: before the next command or assignment.
SHELL_END = re.compile(r"(?:;|&&)[ \t]*(?:export\b|\Z)|[ \t]+(?:export[ \t]+)?(?=[A-Za-z_][A-Za-z0-9_]*=)")
# What a shell allows behind a closing quote.
SHELL_FOLLOWS = re.compile(r"(?:;|&&|(?:export[ \t]+)?[A-Za-z_][A-Za-z0-9_]*=)")
SHELL_ASSIGNMENT = re.compile(r"(?:\A|[ \t;&])(?:export[ \t]+)?([A-Za-z_][A-Za-z0-9_]*)=")
QUOTES = "\"'`"
ESCAPES = {"n": "\n", "r": "\r", "t": "\t"}


def closing_quote(text, quote):
    at = 0
    while at < len(text):
        if quote == '"' and text[at] == "\\":
            at += 2
            continue
        if text[at] == quote:
            return at
        at += 1
    return -1


class Decoded(str):
    """A reading a tool makes of a value: its lines that are plain words are no
    values of their own."""


def as_read(readings, double_quoted=False):
    """The readings, and what a tool makes of each: the escapes of a string, the
    backslashes a shell takes away, percent-encoding and compose's $$. Which of
    them applies depends on the tool, so all are compared."""
    out = list(readings)
    for reading in readings:
        if "\\" in reading:
            escaped = re.sub(r"\\(.)", lambda m: ESCAPES.get(m.group(1), m.group(1)), reading)
            # Between double quotes the lines of an escaped value are its lines.
            out.append(escaped if double_quoted else Decoded(escaped))
            out.append(Decoded(re.sub(r"\\(.)", r"\1", reading)))
        if "%" in reading:
            out.append(Decoded(urllib.parse.unquote(reading)))
        if "$$" in reading:
            out.append(Decoded(reading.replace("$$", "$")))
    return list(dict.fromkeys(out))


def read_value(rest, following):
    """(every reading of what stands after the `=`, whether it is literal, what
    follows a closing quote), or None when there is no reading. `following` gives
    the lines a quoted value may run on into."""
    value = rest.lstrip(" \t")
    if value and value[0] in QUOTES:
        quote, body = value[0], value[1:]
        while closing_quote(body, quote) < 0:
            line = next(following, None)
            if line is None:
                return None
            body += "\n" + line
        end = closing_quote(body, quote)
        after, body = body[end + 1:].strip(), body[:end]
        if after and not after.startswith("#") and not SHELL_FOLLOWS.match(after):
            return None
        # Nothing is expanded between these.
        return as_read([body], quote == '"'), quote != '"', after
    # A # and a space where the value would start: nothing but a comment. Its
    # words are no value; an address or a pair in it still can be an old one.
    if value != rest and COMMENT_ALONE.match(value):
        return [""] + asides(value), False, ""
    # Outside quotes a # after a space starts a comment for some tools and is
    # part of the value for others: both are compared. So with what a shell
    # would take for the next command or assignment.
    readings = [rest.strip()]
    for end in (re.search(r"[ \t]#", rest), SHELL_END.search(rest)):
        if end:
            readings.append(rest[:end.start()].strip())
    return as_read(readings), False, ""


def asides(comment):
    """The values a comment holds: its addresses, and what stands under the keys
    of its pairs. A link to documentation is what such a comment usually holds:
    of a web address with no user in it only the query is read."""
    found = []
    for address in addresses_in(comment):
        authority = re.split(r"[/?#]", URL.match(address).group(1), maxsplit=1)[0]
        if not address.lower().startswith(("http:", "https:")) or "@" in authority:
            found.append(address)
    for key, readings, _ in pairs(comment):
        found.extend(reading for reading in readings if left_out(key, reading, False) is None)
    return found


def looks_generated(text):
    """Whether `text`, standing before an `=`, is more likely a key or a token
    than a name: a very long word, or a long one with digits in two places. A
    name such as Auth0ClientSecret has them in one."""
    for word in re.split(r"[_.-]", text):
        if len(word) > 32:
            return True
        if len(re.findall(r"[0-9]+", word)) < 2:
            continue
        if len(word) >= 16 or (len(word) >= 8 and word != word.lower() and word != word.upper()):
            return True
    return False


def is_token(name, rest):
    """Whether `name=rest` is base64 cut at its padding, a token and no name:
    letters and digits only, in all a multiple of four long."""
    padding = "=" + rest.strip()
    if padding.strip("=") or len(padding) > 2 or not re.match(r"[A-Za-z0-9]+\Z", name):
        return False
    length = len(name) + len(padding)
    if length % 4:
        return False
    return (len(padding) == 2 and length >= 16) or (length >= 24 and looks_generated(name))


class Setting:
    """One setting of an .env file. `public` when its name is one: it may be
    shown, and passes. `literal` when nothing in its value is expanded."""

    def __init__(self, name, readings, literal, line, public):
        self.name, self.readings = name, readings
        self.literal, self.line, self.public = literal, line, public


def token_setting(name, rest, number):
    """A token that ends in `=`: compared itself, and never shown."""
    return Setting(name, [name + "=" + rest.strip(), name], True, number, False)


def commented_setting(name, readings, literal, rest, number):
    """What a commented line says. Before its `=` stands a name only when it is
    written as environment names are; prose can stand there, and a secret."""
    if is_token(name, rest):
        return token_setting(name, rest, number)
    if looks_generated(name):
        return Setting(name, readings + [name], literal, number, False)
    return Setting(name, readings, literal, number, bool(ENV_STYLE.match(name)))


def shell_settings(text, number):
    """The assignments a shell would read in `text`, after the first one of a
    line. To other tools this is part of the first value, so a name here is shown,
    and passes, only when written as environment names are."""
    settings = []
    for match in SHELL_ASSIGNMENT.finditer(text):
        read = read_value(text[match.end():], iter(()))
        if read is not None:
            name = match.group(1)
            public = bool(ENV_STYLE.match(name)) and not looks_generated(name)
            settings.append(Setting(name, read[0], read[1], number, public))
    return settings


def json_settings(text):
    """[Setting] of a .env file written as a JSON object, or None when it is
    none. Each member is a setting of its key, however deep; a key that is not
    written as a field's name is a value too."""
    if not text.lstrip().startswith("{"):
        return None
    try:
        data = json.loads(text)
    except (ValueError, RecursionError):
        return None
    settings, pending = [], [("", data)]
    while pending:
        key, item = pending.pop()
        if isinstance(item, dict):
            for inner, value in item.items():
                if key_candidates(inner, ""):
                    settings.append(Setting("key", [inner], True, 1, False))
                pending.append((inner, value))
        elif isinstance(item, list):
            pending.extend((key, inner) for inner in item)
        elif isinstance(item, (str, int)) and not isinstance(item, bool):
            # A key of JSON can be any text: it is a name only when written as
            # environment names are.
            public = bool(ENV_STYLE.match(key)) and not looks_generated(key)
            settings.append(Setting(key, [str(item)], True, 1, public))
    return settings


def parse_env(text, path):
    """[Setting] of one .env file."""
    as_json = json_settings(text)
    if as_json is not None:
        return as_json
    settings = []
    lines = [line[:-1] if line.endswith("\r") else line for line in text.split("\n")]
    at = 0
    consumed = 0
    # Lines below this one were read into a quoted value of a commented setting.
    quoted_up_to = 0

    def lines_below(commented):
        nonlocal consumed
        while consumed < len(lines):
            line = lines[consumed]
            if commented and not line.lstrip().startswith("#"):
                return
            consumed += 1
            yield re.sub(r"\A[ \t]*# ?", "", line) if commented else line

    while at < len(lines):
        line, number = lines[at], at + 1
        at += 1
        consumed = at
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.startswith("#"):
            match = COMMENTED.match(line)
            if match:
                name, rest = match.group(1), match.group(2)
                # Read again on its own, a line of a block is a setting only
                # when something stands after its `=`.
                if number <= quoted_up_to and not rest.strip().strip("="):
                    continue
                read = read_value(rest, lines_below(True))
                if read is None:
                    readings, literal = [rest.strip(), rest.strip().strip(QUOTES)], False
                else:
                    readings, literal = read[0], read[1]
                    quoted_up_to = max(quoted_up_to, consumed)
                # The lines a quote reached into are each read again on their own.
                settings.append(commented_setting(name, readings, literal, rest, number))
            continue
        if EXPORT_ONLY.match(line):
            continue
        match = ASSIGNMENT.match(line)
        if match and is_token(match.group(1), match.group(2)):
            settings.append(token_setting(match.group(1), match.group(2), number))
            continue
        read = read_value(match.group(2), lines_below(False)) if match else None
        if read is None:
            raise CannotCheck("an .env file cannot be parsed: %s, line %d" % (path, number))
        at = consumed
        name = match.group(1)
        settings.append(Setting(name, read[0], read[1], number, not looks_generated(name)))
        # `export A=1 B=2` sets both, and so does what follows a quoted value.
        settings.extend(shell_settings(read[2], number))
        if stripped.startswith("export"):
            unquoted = match.group(2)
            following = SHELL_END.search(unquoted)
            if following and unquoted.lstrip()[:1] not in QUOTES:
                settings.extend(shell_settings(unquoted[following.start():], number))
    return settings


# --- what is compared -------------------------------------------------------

SHORTEST = 4          # under this, a text is not compared
ANYWHERE_FROM = 8     # from this length, found inside other words too

# Labels of a server name that identify nobody, after its first one.
# The services of a provider are among them: they are part of its domain.
GENERIC_LABELS = frozenset((
    "ai", "api", "aws", "azure", "blob", "cache", "cloud", "cloudapp", "cluster", "cognitiveservices",
    "compute", "core", "database", "db", "dfs", "documents", "elasticache", "elb", "execute-api",
    "file", "gcp", "inference", "internal", "lambda-url", "local", "models", "mongodb", "mysql",
    "openai", "pooler", "postgres", "postgresql", "private", "queue", "rds", "redis", "search",
    "server", "service", "servicebus", "services", "sql", "svc", "table", "vault", "web",
    "windows", "www",
))
# xx-north-1, europe-west1, eastus2: regions as the three large providers write them.
REGION = re.compile(
    r"([a-z]{2}(-gov)?-[a-z]+-\d+[a-z]?"
    r"|(africa|asia|australia|europe|me|northamerica|southamerica|us)-[a-z]+\d+[a-z]?"
    r"|(central|east|north|south|west)(central)?(us|europe|asia|india)\d*"
    # germanywestcentral, swedencentral: the country first.
    r"|(australia|austria|belgium|brazil|canada|chile|china|denmark|france|germany|indonesia"
    r"|israel|italy|japan|jioindia|korea|malaysia|mexico|newzealand|norway|poland|qatar"
    r"|southafrica|spain|sweden|switzerland|taiwan|uae|uk)"
    r"(central|east|north|south|west|northcentral|southcentral|westcentral)\d*)\Z")
# co.uk, com.tr: a provider's domain is then the last three labels, not two.
SECOND_LEVEL = frozenset(("ac", "co", "com", "edu", "gov", "net", "org"))
# A dotted value ending in one of these is a file's name, not a server's.
FILE_ENDINGS = frozenset((
    "cfg", "conf", "crt", "csv", "db", "env", "exe", "gguf", "gz", "html", "ini", "jar", "js",
    "json", "jsonl", "key", "lock", "log", "md", "onnx", "parquet", "pem", "py", "sh", "sql",
    "sqlite", "tar", "toml", "ts", "txt", "xml", "yaml", "yml", "zip",
))

# Where an address with a scheme starts, wherever it stands.
SCHEME = re.compile(r"(?<![A-Za-z0-9+.-])(?:[A-Za-z][A-Za-z0-9+.-]*:)+//")
URL = re.compile(r"(?:[A-Za-z][A-Za-z0-9+.-]*:)+//(.*)\Z")
# What separates the things of a list.
BETWEEN = ",;| \t\"'<>()[]{}"
# user@server and user:password@server, written without a scheme.
USER_AT = re.compile(r"[^\s/@:]+(:\S*)?@(\[[0-9A-Fa-f:.]+\]|[A-Za-z0-9_.-]+)(:\S*)?(/\S*)?\Z")
SERVER = re.compile(r"([A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)+)\.?(:\d{1,5})?\Z")
SERVER_AND_PORT = re.compile(r"([A-Za-z][A-Za-z0-9_-]*):\d{1,5}\Z")
# THE RULE FOR A VALUE UNDER A KEY, of a connection string, an address's query
# or a JSON object: it is compared. Left out are only what a harmless key holds,
# and plain words under a key that names no secret and no identity; the trial
# run names both.
#
# Keys whose values are settings and no secrets, without case or separators.
HARMLESS_KEYS = frozenset((
    "abortconnect", "allowadmin", "apiversion", "appname", "applicationintent", "applicationname",
    "authmechanism", "authproviderx509certurl", "authsource", "authuri", "channelbinding", "charset",
    "clientencoding", "commandtimeout", "connectiontimeout", "connectionlimit", "connectretry",
    "connecttimeout", "currentschema", "database", "db", "dbname", "dbnum", "defaultendpointsprotocol",
    "driver", "encoding", "encrypt", "endpointsuffix", "entitypath", "gssencmode", "initialcatalog",
    "lang", "locale", "maxpoolsize", "minpoolsize", "pgbouncer", "pooling", "poolsize", "port",
    "protocol", "readpreference", "region", "replicaset", "retries", "retry", "retrywrites", "schema",
    "se", "searchpath", "sharedaccesskeyname", "sp", "spr", "sr", "srt", "ss", "ssl", "sslaccept",
    "sslcert", "sslkey", "sslmode", "sslrootcert", "st", "sv", "synctimeout", "targetsessionattrs",
    "timeout", "timezone", "tls", "tokentype", "tokenuri", "trustservercertificate", "type", "tz",
    "universedomain", "version", "w",
))
# A key whose last word is one of these names a secret or an identity...
NAMING_WORDS = frozenset((
    "account", "addr", "address", "credential", "email", "endpoint", "host", "hostaddr", "hostname",
    "id", "key", "org", "organisation", "organization", "pass", "passcode", "passwd", "passphrase",
    "password", "pin", "pwd", "secret", "server", "sig", "signature", "source", "token", "uid",
    "user", "workspace",
))
# ...so does one with one of these words anywhere in it...
PROJECT_WORDS = frozenset(("project", "projects", "tenant", "tenants"))
# ...and one that ends with one of these, written as one word.
NAMING_ENDINGS = ("accountname", "credential", "key", "passcode", "passwd", "passphrase",
                  "password", "pwd", "secret", "token", "username")
HOST_KEYS = frozenset(("addr", "address", "datasource", "endpoint", "host", "hostaddr", "hostname",
                       "networkaddress", "server"))
USER_KEYS = frozenset(("accountname", "uid", "user", "userid", "username"))
# Where a key of a `key=value` pair starts: at the start or after a separator,
# where it may hold spaces, or after a space, where it is one word. An option's
# dashes are no part of the key.
PAIR = re.compile(r"(?:\A|[;,&|?{#])[ \t]*(?:--?)?([A-Za-z_][A-Za-z0-9_ .-]*?)[ \t]*="
                  r"|(?<=[ \t])(?:--?)?([A-Za-z_][A-Za-z0-9_.-]*)[ \t]*=")
NEXT_PAIR = re.compile(r"[;,&|#][ \t]*(?=[A-Za-z_][A-Za-z0-9_ .-]*=)|[ \t]+(?=[A-Za-z_][A-Za-z0-9_.-]*=)")
# Plain words and small numbers, as settings are written.
ORDINARY_WORD = re.compile(
    r"(?:(?:[a-z]{1,15}|[A-Z]{1,15}|(?:[A-Z][a-z]{2,}){1,4}|[a-z]{2,}(?:[A-Z][a-z]{2,}){1,3})[0-9]{0,3}"
    r"|[0-9]{1,7}[a-z]{0,3})\Z")
# A member written loosely: single quotes, no quotes, a comma too many.
LOOSE_MEMBER = re.compile(
    r"""["']?([A-Za-z_][\w.-]*)["']?[ \t]*:[ \t]*"""
    r"""(?:"((?:[^"\\]|\\.)*)"|'((?:[^'\\]|\\.)*)'|([^,{}\[\]\s"']+))""")
# [2001:db8::1] and [2001:db8::1]:5432.
BRACKETED = re.compile(r"\[([0-9A-Fa-f:.]+)\](?::\d{1,5})?(?:/.*)?\Z")
# A run of text that may be base64, of either alphabet: four bytes make six.
BASE64 = re.compile(r"[A-Za-z0-9+/_-]{6,8192}={0,2}")
# The default, or the other value, of a reference: ${NAME:-value}.
DEFAULT = re.compile(r"\$\{[A-Za-z_][A-Za-z0-9_]*:?[-=+]([^{}]+)\}")
# The word before a token in an authorisation header.
AUTH_SCHEME = re.compile(
    r"""(?:\A|[=:][ \t]*|["'])(bearer|basic|token|apikey|api-key|digest)[ \t]+([^\s,;"']+)(?=[,;"']|\Z)""",
    re.IGNORECASE)
# A key written like this is a field's name: it may be shown, and names nothing.
IDENTIFIER = re.compile(r"[A-Za-z_][A-Za-z0-9_ -]{0,40}\Z")
# What stands before an `=` and has a dot or an @ in it can be an address.
ADDRESS_KEY = re.compile(r"(?:\A|[;,&|])[ \t]*([^;,&|=\s]*[.@][^;,&|=\s]*)[ \t]*=")
# A key of plain words is still read as a server name when it ends like one.
DOMAIN_ENDING = re.compile(
    r"\.(ai|app|cloud|co|com|corp|de|dev|eu|example|fr|info|internal|invalid|io|lan|local|net|nl|org"
    r"|test|tr|uk|us|xyz)\Z", re.IGNORECASE)
# user:password@tcp(server)/db, user:password@/db and user/password@server:port.
DATA_SOURCE = re.compile(
    r"([^\s/@:]+)([:/])(\S*)@(?:[a-z0-9]+\(([^()\s]*)\)|([^\s/@()]*))(?:/\S*)?\Z")
# A server with a port: dotted, or localhost.
SERVER_PORT = re.compile(r"(localhost|[\w-]+(\.[\w-]+)+):\d+\Z")
# A reference with a default or another value in it, one level of others deep.
WITH_DEFAULT = re.compile(r"\$\{([A-Za-z_][A-Za-z0-9_]*):?[-=+?](?:[^{}]|\$\{[^{}]*\})*\}")
# A name and a secret written as one item of a list.
NAME_AND_SECRET = re.compile(r"([^\s/@:]+):([^\s:]+)\Z")
# What a byte that is no UTF-8 is read as.
NOT_UTF8 = re.compile("[\udc80-\udcff]")
LINE_ENDS = str.maketrans("", "", "\r\n\t")
SURROGATES = re.compile("([\ud800-\udbff])([\udc00-\udfff])")
# A setting of this name holds a user name, which can look like a server's.
USER_SETTING = re.compile(r"(user|user_?name|uid|login)\Z", re.IGNORECASE)
# A setting of this name holds a module path or a class name, which can look
# like a server's.
MODULE_SETTING = re.compile(r"(module|_application|class|class_?name)\Z", re.IGNORECASE)
# A setting of this name holds an image, whose name:tag can look like server:port.
IMAGE_SETTING = re.compile(r"image\Z", re.IGNORECASE)
# A setting of this name holds several secrets, each one written on its own too.
SEVERAL_SECRETS = re.compile(r"(keys|tokens|secrets|passwords|credentials)\Z", re.IGNORECASE)
# A setting of this name lists identities: its items are compared, plain or not.
IDENTITY_SETTING = re.compile(
    r"(emails?|ids|logins?|passcodes?|passphrases?|pins?|projects?|tenants?|usernames?|users?)\Z",
    re.IGNORECASE)
# A setting of this name lists users, so both halves of name:secret are theirs.
USER_LIST = re.compile(r"(logins?|usernames?|users?)\Z", re.IGNORECASE)
# A setting of this name holds user:password.
PAIR_SETTING = re.compile(r"(auth|credentials?|userpass|user_pass|userpwd)\Z", re.IGNORECASE)
# The first and last line of a PEM block identify nobody.
ARMOUR = re.compile(r"-{4,5}(BEGIN|END) [A-Z0-9 ]*-{4,5}\Z")
# ${NAME} or $NAME, and nothing else: it names a value and holds none.
REFERENCE = re.compile(r"\$(\{[A-Za-z_][A-Za-z0-9_]*\}|[A-Z_][A-Z0-9_]*)\Z")


def is_ip_address(host):
    try:
        ipaddress.ip_address(host)
    except ValueError:
        return False
    return True


def server_parts(host):
    """[(text, kind, without regard to case)] of one server name."""
    parts = [(host, "server", True)]
    if is_ip_address(host):
        return parts
    labels = host.rstrip(".").split(".")
    if len(labels) < 2:
        return parts
    parts.append((labels[0], "first label of the server name", True))
    domain = 3 if len(labels) > 2 and len(labels[-1]) == 2 and labels[-2].lower() in SECOND_LEVEL else 2
    for label in labels[1:-domain]:
        low = label.lower()
        if low not in GENERIC_LABELS and not REGION.match(low):
            parts.append((label, "project id", True))
    return parts


def compacted(key):
    return re.sub(r"[^a-z0-9]", "", key.lower())


def names_a_secret(key):
    """Whether what stands under `key` is a secret or an identity."""
    words = [word.lower() for word in re.findall(r"[A-Z]+(?![a-z])|[A-Z]?[a-z]+|[0-9]+", key)]
    if not words:
        return False
    last = words[-1]
    whole = compacted(key)
    if PROJECT_WORDS.intersection(words):
        return True
    return (last in NAMING_WORDS or last.rstrip("s") in NAMING_WORDS
            or whole.endswith(NAMING_ENDINGS) or whole.rstrip("s").endswith(NAMING_ENDINGS))


def is_ordinary(text):
    """Plainly words and small numbers: require, verify-full, ReadOnly, image/png."""
    if len(text) > 30:
        return False
    words = [word for word in re.split(r"[ _.,:/+*-]+", text.rstrip("!?")) if word]
    return len(words) <= 3 and all(ORDINARY_WORD.match(word) for word in words)


def left_out(key, text, secret_above):
    """Why a value under `key` (None for an item of a list) is not compared, or
    None when it is."""
    if key is not None:
        if compacted(key) in HARMLESS_KEYS:
            return "a harmless key"
        if names_a_secret(key):
            return None
    if secret_above:
        return None
    return "plain words" if is_ordinary(text) else None


def pair_readings(rest):
    """Every reading of what stands after the `=` of a pair, the shortest first:
    tools disagree about where it ends."""
    rest = rest.lstrip(" \t")
    if rest[:1] in ("'", '"', "{"):
        end = rest.find("}" if rest[0] == "{" else rest[0], 1)
        if end > 0:
            # Braces quote a value in ODBC and are JSON elsewhere.
            return [rest[1:end]] + ([rest[:end + 1]] if rest[0] == "{" else [])
    ends = [rest.find(separator) for separator in ";,&|#"]
    following = NEXT_PAIR.search(rest)
    if following:
        ends.append(following.start())
    readings = [rest[:end].strip() for end in sorted(set(ends)) if end >= 0]
    readings.append(rest.rstrip(";,&| \t"))
    return [reading for reading in readings if reading.strip("=")]


def pairs(text):
    """[(key, readings, whether the key may be shown)] of the `key=value` pairs
    of `text`. Behind a password that is not quoted, what looks like the next key
    may be part of it."""
    out, doubtful = [], False
    for match in PAIR.finditer(text):
        key = match.group(1) or match.group(2)
        out.append((key, pair_readings(text[match.end():]),
                    not doubtful or compacted(key) in HARMLESS_KEYS))
        quoted = text[match.end():].lstrip()[:1] in ("'", '"', "{")
        doubtful = doubtful or compacted(key).endswith(NAMING_ENDINGS) and not quoted
    return out


def key_parts(key, value):
    """The parts of a value that its key says are there."""
    whole = compacted(key)
    if whole in HOST_KEYS and "://" not in value:
        # tcp:host,1433 and host\instance, as SQL Server writes them.
        value = re.sub(r"\A(tcp|np):|,\d+\Z", "", value).partition("\\")[0]
        parts = []
        for host in value.split(","):
            host = host.strip()
            if BRACKETED.match(host):
                host = BRACKETED.match(host).group(1)
            elif host.count(":") == 1:
                host = host.partition(":")[0]
            if host and not host.startswith(("/", ".", "(")):
                parts.extend(server_parts(host))
        return parts
    if whole in USER_KEYS:
        return user_parts(value)
    return listed_parts(value, key)


def user_parts(user):
    """A user name, and what it holds: the project id of `role.project`, and
    the server of `name@server`."""
    parts = [(user, "user", False)]
    # The @ may be written %40.
    decoded = urllib.parse.unquote(user)
    _, at, server = decoded.partition("@")
    if at:
        parts.extend(server_parts(server))
    else:
        # Split as written, and again as decoded.
        for reading in {user, decoded}:
            parts.extend((piece, "project id", False) for piece in reading.split(".")[1:])
    return parts


def authority_parts(authority):
    """The parts of `user:password@server:port`, several servers included."""
    parts = []
    userinfo, at, hosts = authority.rpartition("@")
    if at:
        user, colon, password = userinfo.partition(":")
        parts.extend(user_parts(user))
        if colon:
            parts.append((password, "password", False))
    for host in hosts.split(","):
        if host.startswith("["):
            host = host[1:].partition("]")[0]
        elif host.count(":") == 1:
            host = host.partition(":")[0]
        parts.extend(server_parts(host))
    return parts


def server_name(word, name):
    """The server name of one word that holds nothing else, or None."""
    bracketed = BRACKETED.match(word)
    if bracketed and is_ip_address(bracketed.group(1)):
        return bracketed.group(1)
    word = word.strip("[]")
    if ":" in word and is_ip_address(word):
        return word
    path = "/" in word
    if not word.startswith("/"):
        word = word.partition("/")[0]
    # A wildcard or a leading dot, as lists of allowed hosts write a domain.
    if word.startswith(("*.", ".")):
        word = word.lstrip("*.")
    match = SERVER.match(word)
    if match:
        host = match.group(1)
        last = host.rsplit(".", 1)[1]
        if not (is_ip_address(host)
                or (len(last) >= 2 and last.isalpha() and last.lower() not in FILE_ENDINGS)):
            return None
        # A module's name holds no hyphen.
        return None if MODULE_SETTING.search(name) and "-" not in host else host
    match = SERVER_AND_PORT.match(word)
    # name:tag is an image; server:port/path is a registry and an image in it.
    if not match or IMAGE_SETTING.search(name) and not path:
        return None
    return match.group(1)


def listed_parts(value, name):
    """The servers of a value that is a list or a sentence. What has an @ is an
    address wherever it stands; a bare name counts when its item of the list
    holds nothing but server names."""
    parts = []
    for item in re.split(r"[,;|]", value):
        words = [word.strip("\"'<>(){}") for word in item.split()]
        words = [word for word in words if word and "://" not in word]
        for word in words:
            if not USER_AT.match(word):
                continue
            userinfo, _, after = word.rpartition("@")
            after = after.partition("/")[0]
            # In a sentence, react@18.2.0 is no user at a server: there the
            # server must be written as one, or a password with the user.
            if word == value.strip() or ":" in userinfo or server_name(after, name):
                parts.extend(authority_parts(userinfo + "@" + after))
        hosts = [server_name(word, name) for word in words if "@" not in word and word != "localhost"]
        if None not in hosts:
            for host in hosts:
                parts.extend(server_parts(host))
    return parts


def addresses_in(value):
    """Every address with a scheme in `value`, each ending where the next one of
    a list begins."""
    starts = [match.start() for match in SCHEME.finditer(value)]
    found = []
    for index, start in enumerate(starts):
        end = next((later for later in starts[index + 1:] if value[later - 1] in BETWEEN), len(value))
        address = value[start:end]
        if end < len(value):
            address = address.rstrip(BETWEEN)
        found.append(address)
        # An address with words after it.
        first = address.split()[0]
        if first != address and "@" not in address[len(first):]:
            found.append(first)
    return found


def address_tail(url):
    """What of an address with a scheme holds pairs: its query and what follows."""
    rest = URL.match(url).group(1)
    start = re.search(r"[?#;]", rest)
    return rest[start.start():] if start else ""


def url_parts(url):
    """The parts of the server and the user of one address with a scheme."""
    rest = URL.match(url).group(1)
    authority = re.split(r"[/?#;]", rest, maxsplit=1)[0]
    parts = authority_parts(authority)
    # Only a user:password can hold one: a handle in a path, as youtube's /@name,
    # is none, and neither is a server with its port.
    if "@" not in authority and "@" in rest and ":" in authority and not SERVER_PORT.match(authority):
        # A password with an unencoded / ? or #: tools disagree, so this
        # reading is compared as well.
        userinfo, _, after = rest.rpartition("@")
        parts.extend(authority_parts(userinfo + "@" + re.split(r"[/?#]", after, maxsplit=1)[0]))
    return parts


def data_source_parts(value, name):
    """The parts of a data source name written with no scheme."""
    match = None if "://" in value else DATA_SOURCE.match(value)
    if not match:
        return []
    user, mark, password, wrapped, host = match.groups()
    server = wrapped if wrapped is not None else host
    # actions/checkout@v4 and name/image@sha256:... are no passwords: behind a
    # slash a server must be written.
    if mark == "/" and not server_name(server, name):
        return []
    parts = user_parts(user) + [(password, "password", False)]
    return parts + (authority_parts(server) if server else [])


def address_parts(value, name):
    """The parts of a value: of each address in it, of its server names, and of a
    user name or user:password, which the setting's name says it is."""
    parts = data_source_parts(value, name)
    for address in addresses_in(value):
        parts.extend(url_parts(address))
    if not URL.match(value):
        if not PAIR.search(value) and USER_SETTING.search(name) and not re.search(r"[\s:/@]", value):
            return parts + user_parts(value)
        if PAIR_SETTING.search(name) and re.match(r"[^\s/@:]+(?::[^\s@]+|/[^\s/.@]+)\Z", value):
            user, password = re.split(r"[:/]", value, maxsplit=1)
            return parts + user_parts(user) + [(password, "password", False)]
    return parts + listed_parts(value, name)


def list_items(line, name):
    """What a list holds, its pairs and addresses apart. Where the setting's name
    says several secrets, a space separates them too."""
    if URL.match(line):
        return []
    several = bool(SEVERAL_SECRETS.search(name))
    pieces = re.split(r"[\s,;|]+" if several else r"[,;|]", line)
    if len(pieces) < 2:
        return []
    items = [piece.strip(" \t\"'<>()[]{}") for piece in pieces]
    return [item for item in items
            if item and "=" not in item.rstrip("=") and "://" not in item
            and (several or not re.search(r"\s", item))]


def fragments_of(line, name):
    """[(key, readings, whether the key may be shown)] of one line: the pairs of
    a connection string or of an address's query, and, with no key, the items of
    a list."""
    out = []
    texts = [address_tail(address) for address in addresses_in(line)]
    if not URL.match(line):
        out.extend(pairs(line))
        out.extend((None, [item], False) for item in list_items(line, name))
    for text in texts:
        out.extend(pairs(text))
    return out


def json_members(text):
    """([(key, string, whether a key above names a secret)], [every key]) of a
    value that is a JSON object or list, else None."""
    if text[:1] not in ("{", "["):
        return None
    try:
        data = json.loads(text)
    except (ValueError, RecursionError):
        return None
    pending, members, keys = [(None, data, False)], [], []
    while pending:
        key, item, above = pending.pop()
        if isinstance(item, dict):
            for inner, value in item.items():
                pending.append((inner, value, above or (key is not None and names_a_secret(key))))
                keys.append(inner)
        elif isinstance(item, list):
            pending.extend((key, inner, above) for inner in item)
        elif isinstance(item, str):
            members.append((key, item, above))
        elif isinstance(item, int) and not isinstance(item, bool):
            members.append((key, str(item), above))
    return members, keys


def loose_members(text):
    """The same of braces that are not JSON: a comma too many, other quotes."""
    if text[:1] not in ("{", "["):
        return [], []
    members = [(match.group(1), next(g for g in match.groups()[1:] if g is not None), False)
               for match in LOOSE_MEMBER.finditer(text)]
    return members, [key for key, _, _ in members]


def held_in(text):
    """What `text` holds that is a value again, to be read as one: what it says
    in base64, braces with members, percent-encoded or not, and the default of a
    reference."""
    held = DEFAULT.findall(text)
    if len(text) >= 8 and BASE64.fullmatch(text):
        decoded = from_base64(text)
        if decoded:
            held.append(decoded)
    braces = urllib.parse.unquote(text).strip()
    if braces[:1] in ("{", "[") and (json_members(braces) or loose_members(braces))[0]:
        held.append(braces)
    return held


def from_base64(token):
    """The text `token` holds in base64, of either alphabet, or None."""
    body = token.rstrip("=").replace("-", "+").replace("_", "/")
    if len(body) % 4 == 1:
        return None
    # Most runs of letters hold no text, and raising for each is slow.
    text = base64.b64decode(body + "=" * (-len(body) & 3)).decode("utf-8", "replace")
    if not text or "\ufffd" in text or not text.translate(LINE_ENDS).isprintable():
        return None
    return text


def character(match):
    number = int(next(group for group in match.groups() if group), 16)
    return chr(number) if number <= 0x10FFFF else match.group(0)


def unescaped(line):
    """`line` with its backslash escapes read."""
    line = re.sub(r"\\u([0-9a-fA-F]{4})|\\U([0-9a-fA-F]{8})|\\x([0-9a-fA-F]{2})", character, line)
    line = re.sub(r"\\(.)", r"\1", line)
    # JSON writes a character beyond the first plane as two surrogates.
    return SURROGATES.sub(lambda m: chr(0x10000 + (ord(m.group(1)) - 0xD800) * 0x400
                                        + ord(m.group(2)) - 0xDC00), line)


def decodings(line):
    """What `line` says once percent, backslash, HTML or compose escapes are read."""
    out = []
    if "%" in line:
        out.extend((urllib.parse.unquote(line), urllib.parse.unquote_plus(line)))
    if "\\" in line:
        out.append(unescaped(line))
    if "&" in line:
        out.append(html.unescape(line))
    if "$$" in line:
        out.append(line.replace("$$", "$"))
    return [text for text in out if text != line]


def spellings(line):
    """Every other way the text of `line` may be meant, as lines. NUL bytes are
    left out first, as UTF-16 text has them. A line a tenth of which is no UTF-8
    is binary, and is meant only as written."""
    line = line.replace("\0", "")
    if len(NOT_UTF8.findall(line)) * 10 > len(line):
        return []
    out = decodings(line)
    for token in BASE64.findall(line):
        text = from_base64(token)
        if text is not None:
            out.append(text)
            out.extend(decodings(text))
    return [text.rstrip("\r") for text in out]


class Candidate:
    __slots__ = ("needle", "name", "kind", "fold", "word")

    def __init__(self, needle, name, kind, fold=False):
        self.needle = lowered(needle) if fold else needle
        self.name, self.kind, self.fold = name, kind, fold
        self.word = len(needle) < ANYWHERE_FROM


ASCII_LOWER = str.maketrans("ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz")


def lowered(text):
    """Lower case without changing the length, so positions still hold."""
    return text.translate(ASCII_LOWER)


def key_candidates(key, name):
    """A key can be a server name or an address. One that is not written as a
    field's name is read as a value is."""
    if looks_generated(key):
        return [(key, "key", False)]
    if IDENTIFIER.match(key) or is_ordinary(key) and not DOMAIN_ENDING.search(key):
        return []
    return [(key, "key", False)] + address_parts(key, name)


def name_and_secret(line, name, secret_above):
    """The halves of `name:secret`, an item of a list or a value of its own."""
    users = bool(USER_LIST.search(name) or PAIR_SETTING.search(name))
    secrets = secret_above or names_a_secret(name)
    if not (users or secrets) or URL.match(line) or PAIR.search(line):
        return []
    out = []
    for item in list_items(line, name) or [line]:
        match = NAME_AND_SECRET.match(item)
        if match:
            # Of a user the halves are both compared; of a list of keys, where
            # user:profile can be a name too, only what is no plain word.
            out.extend((half, "half of name:secret", False) for half in match.groups()
                       if users or not is_ordinary(half))
    return out


def authorisation(line):
    """The token behind `Bearer` and its like, and of `Basic` what it holds."""
    out = []
    for scheme, token in AUTH_SCHEME.findall(line):
        if not is_ordinary(token):
            out.append((token, "token", False))
        user, colon, password = (from_base64(token) or "").partition(":")
        if scheme.lower() == "basic" and colon:
            out.extend(user_parts(user))
            out.append((password, "password", False))
    return out


def line_parts(line, name, secret_above, left, held):
    """The parts of one line of a value: of its addresses and server names, and
    what stands under its keys and in its lists. What is left out goes to `left`
    as (key, reason), and what is a value again to `held`."""
    # Split with its references bare, or a default's own marks cut them in two.
    # The defaults are read as values of their own.
    line = WITH_DEFAULT.sub(r"${\1}", line)
    out = list(address_parts(line, name))
    out.extend(authorisation(line))
    out.extend(name_and_secret(line, name, secret_above))
    if not URL.match(line):
        for key in ADDRESS_KEY.findall(line):
            out.extend(key_candidates(key, name))
    for key, readings, showable in fragments_of(line, name):
        if key is not None:
            out.extend(key_candidates(key, name))
        for number, text in enumerate(readings):
            out.extend(key_parts(key, text) if key is not None else [])
            held.extend((value, secret_above) for value in held_in(text))
            reason = left_out(key, text, secret_above)
            if reason is None:
                out.append((text, "value under a key" if key is not None else "item of the list", False))
            elif number == 0 and len(text) >= SHORTEST:
                left.add((key if showable or key is None else "a key", reason))
    for text, part, fold in list(out):
        if "%" in text:
            out.append((urllib.parse.unquote(text), part, fold))
    return out


def lines_of(text):
    return [line.strip() for line in text.split("\n")]


def candidates_of(name, readings, literal=False, left=None):
    """Every (text, kind, fold) of one setting that could be compared: each line
    of the value, and each part of a line. A value that is JSON gives its members,
    and what is a value again, however deep, is read as one."""
    out = []
    left = set() if left is None else left
    identities = bool(SEVERAL_SECRETS.search(name) or IDENTITY_SETTING.search(name))
    pending, seen = [(reading, identities) for reading in readings], set()
    while pending:
        reading, secret_above = pending.pop()
        if (reading, secret_above) in seen:
            continue
        seen.add((reading, secret_above))
        lines = lines_of(reading)
        kind = "value" if len(lines) == 1 else "line of the value"
        structure = json_members(reading.strip())
        for line in lines:
            if len(lines) > 1 and (ARMOUR.match(line) or isinstance(reading, Decoded) and is_ordinary(line)):
                continue
            out.append((line, kind, False))
            pending.extend((value, secret_above) for value in held_in(line))
            if structure is None:
                out.extend(line_parts(line, name, secret_above, left, pending))
        members, keys = structure or loose_members(reading.strip())
        for key in keys:
            out.extend(key_candidates(key, name))
        for key, member, above in members:
            for line in lines_of(member):
                if ARMOUR.match(line):
                    continue
                pending.extend((value, above or secret_above) for value in held_in(line))
                out.extend(line_parts(line, key or name, above or secret_above, left, pending))
                if key is not None:
                    out.extend(key_parts(key, line))
                reason = left_out(key, line, above or secret_above)
                if reason is None:
                    out.append((line, "member of the value", False))
                elif len(line) >= SHORTEST:
                    left.add((key, reason))
    return [c for c in out if literal or not REFERENCE.match(c[0])]


def is_word(character):
    return character.isalnum() or character == "_"


def is_whole_word(text, start, length):
    """Nothing that continues a word stands against either end of it."""
    end = start + length
    if start and is_word(text[start]) and is_word(text[start - 1]):
        return False
    return not (end < len(text) and is_word(text[end - 1]) and is_word(text[end]))


def is_excepted(text, fold, excepted):
    if fold:
        return lowered(text) in [lowered(value) for value in excepted]
    return text in excepted


class Values:
    """Everything read from the .env files of this computer."""

    def __init__(self):
        self.candidates = []
        self.names = set()
        self.short = []
        self.empty = set()
        self.files = []
        # What a setting whose name is not shown is called instead: its place.
        self.places = {}
        self.seen = set()
        # Files under names nobody asked for that could not be read, and why
        # files behind a link that leaves the work tree could not.
        self.unread, self.passed_over = [], []
        # (setting name, key, why) of what is not compared, for the trial run.
        self.left = set()

    def add_file(self, path, parsed, settings):
        self.files.append(path)
        asked = asked_for(os.path.basename(path))
        for setting in parsed:
            name = setting.name
            public = setting.public and (asked or bool(ENV_STYLE.match(name)))
            if public:
                self.names.add(name)
            if name in settings["except_names"]:
                continue
            left = set()
            found = candidates_of(name, setting.readings, setting.literal, left)
            if not public:
                place = "the setting on line %d of %s" % (setting.line, path)
                self.places[place] = setting.line
                name = place
            for key, reason in left:
                if key is None:
                    key = "an item of a list"
                elif not IDENTIFIER.match(key):
                    key = "a key"
                self.left.add((name, key, reason))
            for text, kind, fold in found:
                if is_excepted(text, fold, settings["except_values"]):
                    continue
                if len(text) < SHORTEST:
                    # An empty part is no part: only a setting can be empty.
                    if text or kind == "value":
                        self.short.append((name, kind, path))
                    if not text and kind == "value":
                        self.empty.add((name, kind))
                    continue
                candidate = Candidate(text, name, kind, fold)
                if (candidate.needle, name, fold) not in self.seen:
                    self.seen.add((candidate.needle, name, fold))
                    self.candidates.append(candidate)

    def hide_places(self):
        """A place whose path holds a value is named without its path."""
        places = list(self.places)
        held = {places[at]: "a setting on line %d of a file whose path holds a value" % self.places[places[at]]
                for at, _, _ in self.find(places)}
        for candidate in self.candidates:
            candidate.name = held.get(candidate.name, candidate.name)
        self.short = [(held.get(name, name), kind, path) for name, kind, path in self.short]
        # A key can be a value of another setting: it is not named then.
        keys = sorted({key for _, key, _ in self.left})
        shown = {keys[at] for at, _, _ in self.find(keys)}
        self.left = {(held.get(name, name), "a key" if key in shown else key, reason)
                     for name, key, reason in self.left}
        self.empty = {(held.get(name, name), kind) for name, kind in self.empty}

    # --- matching -----------------------------------------------------------

    def find(self, lines):
        """lines: texts of one line each. Returns sorted
        [(index, setting name, kind of part)]. A line that holds NUL bytes is
        also read without them, as UTF-16 text is."""
        found = self.matches(lines)
        if any("\0" in line for line in lines):
            found |= self.matches([line.replace("\0", "") for line in lines])
        # And as the text may be meant: encoded, escaped or in base64.
        origins, others = [], []
        for at, line in enumerate(lines):
            for other in spellings(line):
                origins.append(at)
                others.append(other)
        found |= {(origins[at], name, kind) for at, name, kind in self.matches(others)}
        return sorted(found)

    def matches(self, lines):
        if not lines or not self.candidates:
            return set()
        blob = "\n".join(lines)
        folded = lowered(blob)
        starts, position = [], 0
        for line in lines:
            starts.append(position)
            position += len(line) + 1
        found = set()
        for candidate in self.candidates:
            haystack = folded if candidate.fold else blob
            needle = candidate.needle
            at = haystack.find(needle)
            while at != -1:
                if (candidate.word and not is_whole_word(haystack, at, len(needle))) \
                        or self.inside_a_name(blob, at, len(needle)):
                    at = haystack.find(needle, at + 1)
                    continue
                index = bisect.bisect_right(starts, at) - 1
                found.add((index, candidate.name, candidate.kind))
                if index + 1 == len(starts):
                    break
                at = haystack.find(needle, starts[index + 1])
        return found

    def inside_a_name(self, text, at, length):
        """Setting names are public: what lies within one of them passes."""
        for name in self.names:
            if len(name) < length:
                continue
            start = text.find(name, max(0, at + length - len(name)), at + len(name))
            while start != -1 and start <= at:
                if is_whole_word(text, start, len(name)):
                    return True
                start = text.find(name, start + 1, at + len(name))
        return False

    def shown(self, text, otherwise):
        """`text`, or `otherwise` when showing it would show a value."""
        return otherwise if self.find(text.split("\n")) else text


def read_files(paths, settings, lenient=()):
    """(the values of the files, the files that are gone, the reasons others
    could not be read). A reason from a file in `lenient` refuses nothing: it is
    kept in `values.passed_over`."""
    values, gone, reasons = Values(), [], []
    for path in paths:
        try:
            values.add_file(path, parse_env(read_env_file(path), path), settings)
        except Missing:
            gone.append(path)
        except CannotCheck as error:
            if not asked_for(os.path.basename(path)):
                values.unread.append(path)
            elif path in lenient:
                values.passed_over.extend(error.reasons)
            else:
                reasons.extend(error.reasons)
    values.hide_places()
    return values, gone, reasons


def load_values(guard_dir, cwd):
    """Read every .env file that counts for a check made in `cwd`.

    Returns (values, notices). Raises CannotCheck with every reason at once,
    so that each can be shown without showing a value another file holds."""
    settings = load_settings(guard_dir)
    reasons = ["a configured folder is missing: %s" % folder
               for folder in settings["folders"] if not os.path.isdir(folder)]
    reasons.extend(refresh_problems(guard_dir))
    try:
        stored = read_stored_list(guard_dir)
    except CannotCheck as error:
        reasons.extend(error.reasons)
        stored = []
    tops = stops(settings, guard_dir)
    # A folder that took a listed file's place is no .env file.
    files = {f for f in stored
             if is_env_name(os.path.basename(f)) and not excluded(f, settings["exclude"], tops)
             and not os.path.isdir(f)}
    unreadable, found = [], set()
    # A tree inside another is searched once: each folder is gone into once,
    # and what one search does not go into another still does.
    visited = set()
    trees = repo_worktrees(cwd)
    for tree in trees:
        found.update(walk_env_files(tree, settings["exclude"], unreadable, follow_links=True,
                                    tops=tops, visited=visited))
    # Links are followed. What is reached only through one that leaves the work
    # trees refuses nothing when it cannot be read: it is not this repository's.
    inside = tuple(os.path.realpath(tree) + os.sep for tree in trees)

    def outside(folder):
        return not (os.path.realpath(folder) + os.sep).startswith(inside)

    reasons.extend("a folder cannot be searched: %s" % folder
                   for folder in unreadable if not outside(folder))
    lenient = {path for path in found if outside(os.path.dirname(path))} - files

    values, gone, unread = read_files(sorted(files | found), settings, lenient)
    reasons.extend(unread)
    notices = ["a listed .env file is no longer there: %s" % path for path in gone]
    notices += ["behind a link that leaves this work tree, a folder cannot be searched: %s" % folder
                for folder in unreadable if outside(folder)]
    notices += ["behind a link that leaves this work tree: %s" % reason for reason in values.passed_over]
    notices = [values.shown(n, "something could not be read (its path holds a value)")
               for n in notices]
    if reasons:
        raise CannotCheck(*[values.shown(r, "a reason whose path holds a value") for r in reasons])
    return values, notices


def decoded(data):
    return data.decode("utf-8", "surrogateescape")


def scan(guard_dir):
    lines = [line.rstrip("\r") for line in decoded(sys.stdin.buffer.read()).split("\n")]
    values, notices = load_values(guard_dir, os.getcwd())
    for notice in notices:
        print("env guard: %s" % notice, file=sys.stderr)
    found = sorted({(index, name) for index, name, _ in values.find(lines)})
    for index, name in found:
        print("line %d: %s" % (index + 1, name))
    start_refresh_if_due(guard_dir)
    return FOUND if found else CLEAN


def print_any_path():
    """A path that is not UTF-8 is printed with its bytes escaped."""
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(errors="backslashreplace")


def main(argv):
    print_any_path()
    guard_dir = os.path.dirname(os.path.abspath(__file__))
    if len(argv) == 3 and argv[1] == "--settings":
        argv, guard_dir = argv[:1], os.path.abspath(argv[2])
    try:
        if argv == ["scan"]:
            return scan(guard_dir)
        if argv == ["refresh"]:
            refresh(guard_dir)
            return CLEAN
        print("usage: envcompare.py scan < text", file=sys.stderr)
        return CANNOT
    except CannotCheck as error:
        for reason in error.reasons:
            print("env guard: could not check: %s" % reason, file=sys.stderr)
        return CANNOT
    except BaseException as error:
        print("env guard: could not check: unexpected %s" % type(error).__name__, file=sys.stderr)
        return CANNOT


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
