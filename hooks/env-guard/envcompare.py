#!/usr/bin/env python3
"""The comparison program of the env guard (AG-282).

Does a text hold any part of a value from an .env file of the configured
folders, or of the repository it is run in?

    envcompare.py scan < text      what a text holds
    envcompare.py refresh          rebuild the stored list of .env files

`scan` has three results and no others: exit 0, clean; exit 10, found, with a
line `line N: SETTING_NAME` each on stdout; exit 2, could not check. Anything
else is to be read as could not check.

NOTHING HERE PRINTS A VALUE, OR A PART OF ONE, from an .env file. Messages are
built from setting names, line numbers, paths and the keys of the settings; once
the values have been read, a path that holds one is not shown; and an exception
nobody expected is named by its type alone.

It reads its settings and keeps its files in the folder it is installed in,
which the installer chooses, so no environment variable moves them.
"""

import bisect
import fcntl
import fnmatch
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
# What is shown in place of a path that would show a value.
HIDDEN_PATH = "<a path that holds a value>"
# A list older than this is refreshed behind the check that used it.
REFRESH_AFTER_SECONDS = 60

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

def is_env_name(name):
    if name == ".env.example":
        return False
    return name == ".env" or name.startswith(".env.") or name.endswith(".env")


def excluded(path, patterns):
    for pattern in patterns:
        bare = pattern.rstrip("/")
        if path == bare or path.startswith(bare + "/") or fnmatch.fnmatchcase(path, pattern):
            return True
    return False


def walk_env_files(top, exclude, unreadable, follow_links=False):
    """Every file under `top` with the name of an .env file. A folder with such
    a name is no file. A folder that cannot be listed is added to `unreadable`.
    With `follow_links`, a folder reached through a link is searched as well,
    each folder once."""
    pending, searched = [top], set()
    while pending:
        folder = pending.pop()
        try:
            if follow_links:
                found = os.stat(folder)
                if (found.st_dev, found.st_ino) in searched:
                    continue
                searched.add((found.st_dev, found.st_ino))
            with os.scandir(folder) as entries:
                for entry in entries:
                    if entry.is_dir(follow_symlinks=follow_links):
                        if not (excluded(entry.path, exclude) or excluded(entry.path + "/", exclude)):
                            pending.append(entry.path)
                    elif is_env_name(entry.name) and not excluded(entry.path, exclude):
                        # A link to a folder is a folder that happens to have the name.
                        if not os.path.isdir(entry.path):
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
        files.update(walk_env_files(folder, settings["exclude"], unreadable, follow_links=True))
    problems.extend("a folder cannot be searched: %s" % folder for folder in unreadable)
    return sorted(files), problems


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
    result = subprocess.run(["git", "worktree", "list", "--porcelain", "-z"],
                            cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode != 0:
        raise CannotCheck("the work trees of this repository could not be listed")
    trees, path, bare = [], None, False
    for field in result.stdout.split(b"\0"):
        if field.startswith(b"worktree "):
            path, bare = os.fsdecode(field[len(b"worktree "):]), False
        elif field == b"bare":
            bare = True
        elif not field and path is not None:
            if not bare and os.path.isdir(path):
                trees.append(path)
            path = None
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
            files, problems = search_folders(load_settings(guard_dir))
            if not problems:
                save_stored_list(guard_dir, files)
        except CannotCheck as error:
            problems = error.reasons
        except Exception as error:
            problems = ["unexpected %s" % type(error).__name__]
        if problems:
            write_atomically(failed, (json.dumps(problems) + "\n").encode("ascii"))
        else:
            remove_if_there(failed)
        remove_if_there(running)
    finally:
        os.close(handle)


def refresh_problems(guard_dir):
    """Why the last refresh did not succeed; nothing when it did, or runs now."""
    try:
        with open(os.path.join(guard_dir, FAILED), "rb") as handle:
            reasons = json.loads(handle.read().decode("ascii"))
        return ["the last refresh of the stored list failed (%s)" % reason for reason in reasons]
    except FileNotFoundError:
        pass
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


def start_refresh_if_due(guard_dir):
    """Refresh behind the back of the check, which does not wait for it."""
    due = os.path.exists(os.path.join(guard_dir, FAILED)) or os.path.exists(os.path.join(guard_dir, RUNNING))
    if not due:
        try:
            age = time.time() - os.stat(os.path.join(guard_dir, STORED_LIST)).st_mtime
        except OSError:
            due = True
        else:
            due = age > REFRESH_AFTER_SECONDS or age < 0
    if not due:
        return
    environment = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    subprocess.Popen(
        [sys.executable, "-I", "-B", os.path.abspath(__file__), "refresh"],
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


def read_value(rest, following):
    """Every reading of what stands after the `=`, or None when there is none.
    `following` gives the lines a quoted value may run on into."""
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
        if after and not after.startswith("#"):
            return None
        readings = [body]
        if quote == '"' and "\\" in body:
            readings.append(re.sub(r"\\(.)", lambda m: ESCAPES.get(m.group(1), m.group(1)), body))
        return readings
    # Outside quotes a # after a space starts a comment for some tools and is
    # part of the value for others: both are compared.
    readings = [rest.strip()]
    comment = re.search(r"[ \t]#", rest)
    if comment:
        readings.append(rest[:comment.start()].strip())
    return readings


def parse_env(text, path):
    """[(setting name, [every reading of its value])]"""
    settings = []
    lines = [line[:-1] if line.endswith("\r") else line for line in text.split("\n")]
    at = 0
    consumed = 0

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
                readings = read_value(match.group(2), lines_below(True))
                if readings is None:
                    rest = match.group(2).strip()
                    readings = [rest, rest.strip(QUOTES)]
                # The lines a quote reached into are each read again on their own.
                settings.append((match.group(1), readings))
            continue
        if EXPORT_ONLY.match(line):
            continue
        match = ASSIGNMENT.match(line)
        readings = read_value(match.group(2), lines_below(False)) if match else None
        if readings is None:
            raise CannotCheck("an .env file cannot be parsed: %s, line %d" % (path, number))
        at = consumed
        settings.append((match.group(1), readings))
    return settings


# --- what is compared -------------------------------------------------------

SHORTEST = 4          # under this, a text is not compared
ANYWHERE_FROM = 8     # from this length, found inside other words too

# Labels of a server name that identify nobody, after its first one.
# The services of a provider are among them: they are part of its domain.
GENERIC_LABELS = frozenset((
    "ai", "api", "aws", "azure", "blob", "cache", "cloud", "cluster", "cognitiveservices",
    "compute", "core", "database", "db", "dfs", "documents", "elasticache", "execute-api",
    "file", "gcp", "inference", "internal", "lambda-url", "local", "models", "mongodb", "mysql",
    "openai", "pooler", "postgres", "postgresql", "private", "queue", "rds", "redis", "search",
    "server", "service", "servicebus", "services", "sql", "svc", "table", "vault", "web",
    "windows", "www",
))
# xx-north-1, europe-west1, eastus2: regions as the three large providers write them.
REGION = re.compile(
    r"([a-z]{2}(-gov)?-[a-z]+-\d+[a-z]?"
    r"|(africa|asia|australia|europe|me|northamerica|southamerica|us)-[a-z]+\d+[a-z]?"
    r"|(central|east|north|south|west)(central)?(us|europe|asia|india)\d*)\Z")
# co.uk, com.tr: a provider's domain is then the last three labels, not two.
SECOND_LEVEL = frozenset(("ac", "co", "com", "edu", "gov", "net", "org"))
# A dotted value ending in one of these is a file's name, not a server's.
FILE_ENDINGS = frozenset((
    "cfg", "conf", "crt", "csv", "db", "env", "exe", "gguf", "gz", "html", "ini", "jar", "js",
    "json", "jsonl", "key", "lock", "log", "md", "onnx", "parquet", "pem", "py", "sh", "sql",
    "sqlite", "tar", "toml", "ts", "txt", "xml", "yaml", "yml", "zip",
))

URL = re.compile(r"(?:[A-Za-z][A-Za-z0-9+.-]*:)+//(.*)\Z")
# user@server and user:password@server, written without a scheme.
USER_AT = re.compile(r"[^\s/@:]+(:\S*)?@(\[[0-9A-Fa-f:.]+\]|[A-Za-z0-9_.-]+)(:\S*)?(/\S*)?\Z")
SERVER = re.compile(r"([A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)+)\.?(:\d{1,5})?\Z")
SERVER_AND_PORT = re.compile(r"([A-Za-z][A-Za-z0-9_-]*):\d{1,5}\Z")
QUERY_PART = re.compile(r"[?&](user|password)=([^&#]*)")
# The keys of a connection string written as key=value pairs.
HOST_KEYS = frozenset(("host", "hostaddr", "server", "data source", "datasource", "address",
                       "addr", "network address"))
USER_KEYS = frozenset(("user", "user id", "uid", "username"))
PASSWORD_KEYS = frozenset(("password", "pwd", "accountkey", "sharedaccesskey"))
# libpq writes them with spaces between, the others with semicolons.
SPACED_PAIR = re.compile(r"([A-Za-z_]+)[ \t]*=[ \t]*('(?:[^'\\]|\\.)*'|[^\s;]*)")
# A setting of this name holds a user name, which can look like a server's.
USER_SETTING = re.compile(r"(user|user_?name|uid|login)\Z", re.IGNORECASE)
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


def pair_parts(value):
    """The parts of `key=value` pairs: server, user and password."""
    if ";" in value:
        pairs = [piece.partition("=")[::2] for piece in value.split(";") if "=" in piece]
    else:
        pairs = SPACED_PAIR.findall(value)
    parts = []
    for key, found in pairs:
        key, found = " ".join(key.lower().split()), found.strip()
        if len(found) > 1 and (found[0] + found[-1]) in ("''", '""', "{}"):
            found = found[1:-1]
        if key in PASSWORD_KEYS:
            parts.append((found, "password", False))
        elif key in USER_KEYS:
            parts.extend(user_parts(found))
        elif key in HOST_KEYS:
            # tcp:host,1433 and host\instance, as SQL Server writes them.
            found = re.sub(r"\A(tcp|np):|,\d+\Z", "", found).partition("\\")[0]
            for host in found.split(","):
                if host and not host.startswith(("/", ".", "(")):
                    parts.extend(server_parts(host))
    return parts


def user_parts(user):
    """A user name, and what stands after a dot or an @ in it: the project id
    of `role.project` and the server of `name@server`."""
    parts = [(user, "user", False)]
    # Split as written, and again as decoded: the @ may be written %40.
    for reading in {user, urllib.parse.unquote(user)}:
        parts.extend((piece, "project id", False) for piece in re.split(r"[.@]", reading)[1:])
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


def server_names(value):
    """The server names of a value that holds nothing else."""
    names = []
    for item in value.split(","):
        item = item.strip()
        if not item.startswith("/"):
            item = item.partition("/")[0]
        match = SERVER.match(item)
        if match:
            last = match.group(1).rsplit(".", 1)[1]
            if not (is_ip_address(match.group(1))
                    or (len(last) >= 2 and last.isalpha() and last.lower() not in FILE_ENDINGS)):
                return []
        else:
            match = SERVER_AND_PORT.match(item)
            if not match:
                return []
        names.append(match.group(1))
    return names


def address_parts(value, name):
    """The parts of a value that is an address or a server name, or of a user
    name, which the setting's name says it is; else none."""
    url = URL.match(value)
    if url:
        rest = url.group(1)
        authority = re.split(r"[/?#;]", rest, maxsplit=1)[0]
        parts = authority_parts(authority)
        if "@" not in authority and "@" in rest:
            # A password with an unencoded / ? or #: tools disagree, so this
            # reading is compared as well.
            userinfo, _, after = rest.rpartition("@")
            parts.extend(authority_parts(userinfo + "@" + re.split(r"[/?#]", after, maxsplit=1)[0]))
        for key, found in QUERY_PART.findall(rest):
            parts.append((found, key, False))
        if ";" in rest:
            parts.extend(pair_parts(rest.partition(";")[2] + ";"))
        return parts
    pairs = pair_parts(value)
    if pairs:
        return pairs
    if USER_AT.match(value):
        userinfo, _, after = value.rpartition("@")
        return authority_parts(userinfo + "@" + after.partition("/")[0])
    if USER_SETTING.search(name) and not re.search(r"[\s:/]", value):
        return user_parts(value)
    parts = []
    for name in server_names(value):
        parts.extend(server_parts(name))
    return parts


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


def candidates_of(name, readings):
    """Every (text, kind, fold) of one setting that could be compared: each line
    of the value, and each part of a line that is an address."""
    out = []
    for reading in readings:
        lines = [line.strip() for line in reading.split("\n")]
        kind = "value" if len(lines) == 1 else "line of the value"
        for line in lines:
            out.append((line, kind, False))
            for text, part, fold in address_parts(line, name):
                out.append((text, part, fold))
                if "%" in text:
                    out.append((urllib.parse.unquote(text), part, fold))
    return [c for c in out if not REFERENCE.match(c[0])]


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

    def add_file(self, path, parsed, settings):
        self.files.append(path)
        seen = {(c.needle, c.name, c.fold) for c in self.candidates}
        for name, readings in parsed:
            self.names.add(name)
            if name in settings["except_names"]:
                continue
            for text, kind, fold in candidates_of(name, readings):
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
                if (candidate.needle, name, fold) not in seen:
                    seen.add((candidate.needle, name, fold))
                    self.candidates.append(candidate)

    # --- matching -----------------------------------------------------------

    def find(self, lines):
        """lines: texts of one line each. Returns sorted
        [(index, setting name, kind of part)]. A line that holds NUL bytes is
        also read without them, as UTF-16 text is."""
        found = self.matches(lines)
        if any("\0" in line for line in lines):
            found |= self.matches([line.replace("\0", "") for line in lines])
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


def read_files(paths, settings):
    """(the values of the files, the files that are gone, the reasons others
    could not be read)"""
    values, gone, reasons = Values(), [], []
    for path in paths:
        try:
            values.add_file(path, parse_env(read_env_file(path), path), settings)
        except Missing:
            gone.append(path)
        except CannotCheck as error:
            reasons.extend(error.reasons)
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
    files = {f for f in stored
             if is_env_name(os.path.basename(f)) and not excluded(f, settings["exclude"])}
    unreadable = []
    for tree in repo_worktrees(cwd):
        files.update(walk_env_files(tree, settings["exclude"], unreadable))
    reasons.extend("a folder cannot be searched: %s" % folder for folder in unreadable)

    values, gone, unread = read_files(sorted(files), settings)
    reasons.extend(unread)
    notices = ["a listed .env file is no longer there: %s" % path for path in gone]
    notices = [values.shown(n, "a listed .env file is no longer there (its path holds a value)")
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


def main(argv):
    guard_dir = os.path.dirname(os.path.abspath(__file__))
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
