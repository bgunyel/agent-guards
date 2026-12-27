#!/usr/bin/env python3
"""The program of the server check (AG-283): does a commit hold the name of a
real database server?

    servercheck.py config <repository> <commit> <folder>
    servercheck.py scan <repository> <commit> <exceptions file>

check-servers.sh, beside it, is what a person and the workflow run; it asks
`cs_config` for the excepted names between the two. `config` writes the commit
it resolved to <folder>/commit, and that commit's .claude/agent-guards.json,
when it has one, under <folder>/config. `scan` has three results and no others:
exit 0, clean; exit 10, found; exit 2, could not check.

EVERYTHING IS READ FROM THE OBJECTS OF THE COMMIT, never from a work tree: no
filter, attribute or line ending changes a byte, a link is its own text, and a
file that git cannot give back whole fails the check.

NOTHING HERE PRINTS A SERVER NAME, OR A PART OF ONE. A finding is a path, a
line number and the rule; a path is printed with every name found anywhere in
the commit masked, and escaped, since it is text nobody vetted; and an error
nobody expected is named by its type alone.
"""

import bisect
import hashlib
import html
import ipaddress
import os
import re
import subprocess
import sys
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, os.pardir, "env-guard"))
# The env guard's splitting of an address (AG-282): one reader of
# user:password@server:port, several servers included.
import envcompare  # noqa: E402

CLEAN, CANNOT, FOUND = 0, 2, 10
CONFIG = b".claude/agent-guards.json"
MOST_PRINTED = 100

ADDRESS = "rule 1: a database address with a real-looking server"
HOSTED = "rule 2: the server name of a hosted database"
FIRST_PART = "rule 2: the first part of a hosted database's server name"
PROJECT = "rule 2: the project id of a hosted database, after postgres."


class CannotCheck(Exception):
    """Why nothing could be checked. The text is ours: it holds no name."""


class Unreadable(Exception):
    """One object git did not give back whole."""


# --- git --------------------------------------------------------------------

def git_environment():
    env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
    env["GIT_NO_REPLACE_OBJECTS"] = "1"
    return env


def git(repository, *arguments):
    """What git prints, or None when it fails. Its own message is dropped."""
    try:
        done = subprocess.run(["git", "-C", repository, *arguments], env=git_environment(),
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False)
    except OSError:
        raise CannotCheck("git could not be run")
    return done.stdout if done.returncode == 0 else None


def resolved(repository, revision):
    """The commit `revision` names, in a repository given by its top folder."""
    bare = git(repository, "rev-parse", "--is-bare-repository")
    up = git(repository, "rev-parse", "--show-cdup")
    if bare is None or (bare.strip() != b"true" and (up is None or up.strip())):
        raise CannotCheck("the folder is not the top folder of a git repository")
    commit = git(repository, "rev-parse", "--verify", "--quiet", "--end-of-options",
                 revision + "^{commit}")
    if commit is None:
        raise CannotCheck("the commit to check is not in the repository")
    return commit.strip().decode("ascii")


def listing(repository, commit):
    """{path: (mode, object)} of every file, link and submodule of the commit."""
    out = git(repository, "ls-tree", "-r", "-z", "--full-tree", commit)
    if out is None:
        raise CannotCheck("the list of the commit's files cannot be read")
    entries = {}
    for record in out.split(b"\0"):
        if not record:
            continue
        head, tab, path = record.partition(b"\t")
        fields = head.split()
        if not tab or len(fields) != 3 or fields[1] not in (b"blob", b"commit"):
            raise CannotCheck("the list of the commit's files is not one git writes")
        entries[path] = (fields[0], fields[2].decode("ascii"))
    return entries


class Blobs:
    """The contents of blobs, from one `git cat-file --batch`, started again
    after an object it cannot give."""

    def __init__(self, repository):
        self.repository = repository
        self.process = None

    def read(self, name):
        if self.process is None:
            self.process = subprocess.Popen(
                ["git", "-C", self.repository, "cat-file", "--batch"], env=git_environment(),
                stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        try:
            self.process.stdin.write(name.encode("ascii") + b"\n")
            self.process.stdin.flush()
            head = self.process.stdout.readline().split()
            if len(head) != 3 or head[1] != b"blob":
                raise Unreadable()
            size = int(head[2])
            data = self.process.stdout.read(size + 1)
        except (OSError, ValueError):
            self.stop()
            raise Unreadable()
        except Unreadable:
            self.stop()
            raise
        data = data[:-1] if len(data) == size + 1 else None
        # git does not ask whether a loose object still is what it is named for.
        digest = hashlib.sha256 if len(name) == 64 else hashlib.sha1
        if data is None or digest(b"blob %d\0" % size + data).hexdigest() != name:
            self.stop()
            raise Unreadable()
        return data

    def stop(self):
        if self.process is not None:
            self.process.kill()
            self.process.communicate()
            self.process = None


# --- the configuration of the commit ----------------------------------------

def config_blob(entries, blobs):
    """The object that is the commit's .claude/agent-guards.json, following the
    links on the way as a checkout would, or None when there is none."""
    folders = set()
    for path in entries:
        parts = path.split(b"/")
        folders.update(b"/".join(parts[:n]) for n in range(1, len(parts)))
    todo, at, links = CONFIG.split(b"/"), [], 0
    cannot = CannotCheck("the commit's .claude/agent-guards.json cannot be followed to a file")
    while todo:
        part = todo.pop(0)
        if part in (b"", b"."):
            continue
        if part == b"..":
            if not at:
                raise cannot
            at.pop()
            continue
        path = b"/".join(at + [part])
        entry = entries.get(path)
        if entry is None:
            if path not in folders:
                return None
            at.append(part)
        elif entry[0] == b"120000":
            links += 1
            target = blobs.read(entry[1])
            if links > 40 or target.startswith(b"/"):
                raise cannot
            todo = target.split(b"/") + todo
        elif entry[0] == b"160000":
            if not todo:
                raise cannot
            return None
        else:
            return None if todo else entry[1]
    # It ended on a folder, where the hooks expect a file.
    raise cannot


def write_config(repository, revision, folder):
    commit = resolved(repository, revision)
    entries = listing(repository, commit)
    blobs = Blobs(repository)
    try:
        name = config_blob(entries, blobs)
        data = None if name is None else blobs.read(name)
    except Unreadable:
        raise CannotCheck("the commit's .claude/agent-guards.json cannot be read from the repository")
    finally:
        blobs.stop()
    os.makedirs(os.path.join(folder, "config", ".claude"))
    if data is not None:
        with open(os.path.join(folder, "config", ".claude", "agent-guards.json"), "wb") as handle:
            handle.write(data)
    with open(os.path.join(folder, "commit"), "w", encoding="ascii") as handle:
        handle.write(commit + "\n")


# --- what a line spells -----------------------------------------------------

# Where a placeholder stood. It is above 0xFF, and a file is read as one
# character a byte, so no file can hold it.
HOLE = "\ue000"
# A slot in a port's place that says it is the port. The word `port` is only
# itself: u:port;x@host is a password.
PORT_HOLE = "\ue001"

# The codes that can be nothing else: a character by its number, and a mark a
# name or an address is written with behind a backslash, as in JSON and in a
# pattern. One backslash or several: a run is entered at its start alone, or a
# long one is searched once for each. A letter behind a backslash, such as `\n`
# or `\t`, is NOT decoded: it may as well be a folder of a Windows path or a
# letter of a password, and the rules read it both ways where it matters.
ESCAPE = re.compile(r"(?<!\\)\\+(?:u\{?([0-9A-Fa-f]{4})\}?|x([0-9A-Fa-f]{2})|([0-3][0-7]{2})|([./:@-]))")
ENTITY = re.compile(r"&(?:#[0-9]{1,7}|#[xX][0-9A-Fa-f]{1,6}|[A-Za-z][A-Za-z0-9]{1,31});")
PERCENT = re.compile(r"%([0-9A-Fa-f]{2})")
# A terminal's colour and cursor codes, the written ones included.
ANSI = re.compile(r"(?:\x1b|\^\[|(?<!\\)\\+e)\[[0-9;?]*[A-Za-z]")
ENCODED = re.compile(r"\\|%[0-9A-Fa-f]{2}|&#?[0-9A-Za-z]|\x1b|\^\[\[")


def character(code, byte):
    """What an encoded character is read as: a blank for a blank or a control."""
    if code == 27:
        return "\x1b"
    if code < 33 or code == 127 or not byte and chr(code).isspace():
        return " "
    # The bytes of it, which is how the rest of the file is read.
    return chr(code) if byte else chr(code).encode("utf-8", "replace").decode("latin-1")


def escaped(match):
    point, byte, octal, mark = match.groups()
    if point:
        return character(int(point, 16), False)
    if byte:
        return character(int(byte, 16), True)
    if octal:
        return character(int(octal, 8), True)
    return mark


def entity(match):
    return "".join(character(ord(c), False) for c in html.unescape(match.group()))


def percent(match):
    return character(int(match.group(1), 16), True)


def reading(line):
    """The line with what it writes by a code read as what the code means: a
    name behind `%2F`, `&#64;` or a colour code is a name. It is read BESIDE the
    line as written and not in its place: a decoded quote or blank may be a
    password's, and ends nothing there."""
    if not ENCODED.search(line):
        return line
    line = ENTITY.sub(entity, ESCAPE.sub(escaped, line))
    # A link inside a link is encoded twice.
    for _ in range(2):
        line = PERCENT.sub(percent, line)
    return ANSI.sub(" ", line)


# --- what passes ------------------------------------------------------------

# ${NAME:-value}: the value is what stands there.
DEFAULTED = re.compile(r"\$\{[A-Za-z_]\w{0,80}:?[-=+?]([^{}]{0,200})\}")
# A reference or a template's slot. One that holds what a rule would find is no
# slot, and stays: a `$( )`, `${{ }}` or `{{ }}` can hold a name.
MARKED = re.compile(
    r"\$\{\{[^{}\n]{0,200}\}\}|\$\{[^{}\n@]{0,200}\}|\$\([^()\n]{0,200}\)|\$[A-Za-z_]\w{0,80}"
    r"|\{\{[^{}\n@]{0,200}\}\}|[%#]?\{(?![^{}\n]{0,200}://)[^{}\n@]{0,200}\}|\[\[[^\[\]\n]{0,60}\]\]"
    r"|<[^<>@/\"'=:,.\n]{1,60}>|\[[A-Za-z_][\w -]{0,60}\]"
    r"|%\([A-Za-z_]\w{0,60}\)s|%[sd](?![0-9A-Za-z])|%[A-Za-z_]\w{0,60}%")
# Runs of x's and `your-` are how documents write a slot with no brackets.
X_RUN = re.compile(r"(?:\A|[-_])x{3,}(?=[-_]|\Z)", re.IGNORECASE)
YOUR = re.compile(r"\Ayour[-_]", re.IGNORECASE)
RESERVED_ENDINGS = (".invalid", ".example", ".test", ".localhost")
RESERVED_DOMAINS = ("example.com", "example.net", "example.org")
RESERVED_HOSTS = ("localhost", "host.docker.internal")
DOCUMENTATION = tuple(ipaddress.ip_network(network) for network in
                      ("192.0.2.0/24", "198.51.100.0/24", "203.0.113.0/24",
                       "2001:db8::/32", "3fff::/20"))
# What a text puts around a server and is no part of it.
PUNCTUATION = ".,:;!?*_~-"
# Lower case for ASCII alone: the other bytes are UTF-8's.
ASCII_LOWER = envcompare.ASCII_LOWER


# WHAT IN BRACES IS NO SLOT, a short list: {% %} and {# #}, a {{ }} that opens
# as a block or a comment of a template, a JSON object or a dict by its quoted
# key, and a pattern's counter. Each takes nothing from a name behind it.
# {0} alone is a format string's slot: a counter of one number stands straight
# behind the bracket it counts. One that more of a label follows, as in
# prod[0-9]{2}-sql, is a part of that label and no name's start.
# Everything else in braces is a slot: an expression can be written in more ways
# than a pattern knows. The keyword test is asked behind the blank of one
# repeat, which gives nothing back that another could take.
KEYWORDS = r"if|else|elif|elseif|with|range|for|define|block|end(?:if|for|with|block|macro|call|filter|raw|set|unless|each)?"
TAGGED = re.compile(
    r"\{[%#]"
    r"|\$?\{\{[-~\s]*(?:[#/^!>]|(?:" + KEYWORDS + r")(?![\w.\[(:!|/-]))"
    r"|\{\s*(?:\"[^\"\n]{0,100}\"|'[^'\n]{0,100}')\s*:"
    r"|(?:\{[0-9]+,[0-9]*\}|(?<=[\])])\{[0-9]+\})(?![\w-])")
# A dotted name a slot gives for when it is not filled, which is what stands
# there. In code it is written in quotes. Without them only ${NAME:name} and
# ${env:N,name}, with a colon too and behind oc., say it, at the start of the
# slot, each item of a list on its own; in ${self:a.b} the colon names where a
# reference is read from.
FALLBACK = r"((?:[\w-]+\.)+[\w-]+)(?![\w.\[(-])"
QUOTED_FALLBACK = re.compile(r"(?::[-=?]?|,|\|\||\?\?|\bor\b|\belse\b|\bdefault\b)\s*\(?\s*[\"'`]" + FALLBACK)
BARE_FALLBACK = re.compile(
    r"\$\{(?:(?:oc\.)?env:[\w.-]{1,80}\s*(?:,|:[-=?]?)"
    r"|(?!(?:oc\.env|env|self|opt|ssm|file|cf|sls|aws|sys|var|param):)[A-Za-z_][\w.-]{0,80}:[-=?]?)")
# {one.name,another.name}, as a shell expands it.
LISTED = re.compile(r"\{\s*(?:[\w-]+\.)+[\w-]+(?:\s*,\s*(?:[\w-]+\.)+[\w-]+)+\s*\}")
# A slot in a port's place is the port where its name says so; $ummer is not.
PORT_NAMED = re.compile(r"port", re.IGNORECASE)


def fallbacks(text):
    """The names a brace form gives for what stands there."""
    if LISTED.fullmatch(text):
        return [name.strip() for name in text[1:-1].split(",")]
    out = QUOTED_FALLBACK.findall(text)
    bare = BARE_FALLBACK.match(text)
    if bare:
        items = (re.match(FALLBACK, item.lstrip()) for item in text[bare.end():].rstrip("}").split(","))
        out.extend(item.group(1) for item in items if item)
    return out


def marked_inside(text, how):
    """A slot's or a tag's text with the slots inside it marked."""
    inner = text.lstrip("$({<[%").rstrip(")}>]%")
    return text.replace(inner, MARKED.sub(how, inner), 1) if inner else text


def kept(match, how):
    """The text of a slot that holds what a rule would find, the slots inside it
    marked, or None."""
    read = marked_inside(match.group(), how)
    if address_findings(read) or hosted_findings(read, read):
        return read
    return None


def address_slot(match):
    """A slot as the address rule reads it: never a blank, which would cut a
    password short."""
    text = match.group()
    read = kept(match, address_slot)
    if read:
        return read
    braced = text.startswith(("{", "${", "%{", "#{"))
    names = fallbacks(text) if braced else []
    if names:
        return ",".join(names)
    # What stands on each side of a tag is a server of its own, as in a list.
    if TAGGED.match(match.string, match.start()):
        return ","
    if match.string[match.start() - 1:match.start()] == ":" and PORT_NAMED.search(text):
        return PORT_HOLE
    return HOLE


def name_slot(match):
    """A slot as the name rule reads it."""
    text = kept(match, name_slot)
    if text:
        return text
    # What a tag or an object holds is text, the slots in it marked.
    if TAGGED.match(match.string, match.start()):
        return marked_inside(match.group(), name_slot)
    # <host>name and [x]name are a tag and a label, with the name behind them.
    first = match.group()[0]
    return " " if first in "<[" and match.string[match.end():match.end() + 1].isalnum() else HOLE


def marked(line, slot):
    """The line with every placeholder as one HOLE."""
    for _ in range(2):
        line = DEFAULTED.sub(r"\1", line)
    return MARKED.sub(slot, line)


# A server name is at most 253 characters: no more than this is read in front
# of a provider's domain, so that no line is searched more than once over.
LONGEST = 400
# THE END OF A SERVER NAME, wherever a host is read: the first character a name
# cannot hold, and a slot written behind one, as in f"redis://<name>{path}".
# A slot with a dot anywhere behind it is inside a label, and ends nothing.
NAME = re.compile(r"[A-Za-z0-9_.*\x80-\uffff-]*")
SLOT_END = re.compile(r"(?<=[^.\ue000])\ue000[^.]*\Z")


def is_hole(label):
    return (not label or HOLE in label or "*" in label
            or bool(X_RUN.search(label)) or bool(YOUR.match(label)))


def named(name):
    """A name as it is reported, excepted and masked: without the labels that
    are slots."""
    return ".".join(label for label in name.split(".") if not is_hole(label))


def is_region(label):
    return bool(envcompare.REGION.match(label)) or label in envcompare.GENERIC_LABELS


def is_reserved(name):
    return (name in RESERVED_HOSTS or name in RESERVED_DOMAINS or name.endswith(RESERVED_ENDINGS)
            or name.endswith(tuple("." + domain for domain in RESERVED_DOMAINS)))


# --- rule 2: hosted databases -----------------------------------------------
class Provider:
    """One provider's database domain, from its own documentation.
    `fewest`: how many labels stand before the domain in a customer's name, at
    least. `who`: which of them say whose it is, the instance or the project.
    `own`: a pattern of the labels of the provider's own hosts under that
    domain, which are no customer's."""

    def __init__(self, domain, fewest=1, who=slice(0, 1), own=None):
        # The domain ends the name unless a letter or a digit goes on: a file's
        # ending, a date or a word behind it hides nothing.
        self.domain = re.compile(r"(?:\A|(?<=\.))(?:" + domain + r")(?![a-z0-9])")
        self.fewest = fewest
        self.who = who
        self.own = re.compile(own) if own else None

    def is_own(self, labels):
        """Whether these labels name a host of the provider: one of them is its
        own, and every other is that or a region."""
        if not self.own or not any(self.own.fullmatch(label) for label in labels):
            return False
        return all(self.own.fullmatch(label) or is_region(label) for label in labels)


SITE = r"www|docs|api|console|app|status|blog"
# Azure's private DNS zones are the database domains with this in front.
PRIVATE_ZONE = r"privatelink"
TWO = slice(0, 2)
NEAREST = slice(-1, None)
# THE ONE LIST of hosted database domains. Each is written as a pattern, so
# that no line of this file is itself a server name.
PROVIDERS = (
    # Neon, whose passwordless proxy and console stand under the same domain.
    Provider(r"neon\.tech", fewest=2, own=SITE + r"|pg|feedback"),
    # Supabase: the project's own domain, and the pooler.
    Provider(r"supabase\.co", who=NEAREST, own=SITE),
    Provider(r"pooler\.supabase\.com"),
    # Amazon RDS, Redshift and ElastiCache
    Provider(r"rds\.amazonaws\.com(?:\.cn)?", fewest=2, who=TWO, own=r"truststore|pki"),
    Provider(r"rds\.[a-z0-9-]+\.amazonaws\.com\.cn", fewest=2, who=TWO),
    Provider(r"redshift(?:-serverless)?\.amazonaws\.com", fewest=2, who=TWO,
             own=r"express|express-default"),
    Provider(r"redshift\.[a-z0-9-]+\.amazonaws\.com\.cn", fewest=2, who=TWO),
    Provider(r"cache\.amazonaws\.com(?:\.cn)?", fewest=2, who=TWO),
    # Azure's databases and caches, the government and Chinese clouds included
    Provider(r"(?:(?:postgres|mysql|mariadb)\.)?database\.(?:windows\.net|usgovcloudapi\.net"
             r"|chinacloudapi\.cn)", own=PRIVATE_ZONE),
    Provider(r"(?:postgres|mysql|mariadb)\.database\.azure\.com", own=PRIVATE_ZONE),
    Provider(r"documents\.azure\.(?:com|us|cn)", own=PRIVATE_ZONE),
    Provider(r"(?:mongo|mongocluster|postgres|cassandra|gremlin|table|analytics|sqlx)"
             r"\.cosmos\.azure\.(?:com|us|cn)", own=PRIVATE_ZONE),
    Provider(r"redis\.cache\.(?:windows\.net|usgovcloudapi\.net|chinacloudapi\.cn)",
             own=PRIVATE_ZONE),
    Provider(r"redis\.azure\.net", own=PRIVATE_ZONE),
    Provider(r"redisenterprise\.cache\.azure\.net", own=PRIVATE_ZONE),
    # MongoDB Atlas
    Provider(r"mongodb\.net", who=TWO, own=SITE),
    # CockroachDB
    Provider(r"cockroachlabs\.cloud", who=TWO, own=SITE),
    # PlanetScale
    Provider(r"psdb\.cloud"),
    # Render
    Provider(r"[a-z0-9\ue000-]+-(?:postgres|redis|keyvalue|kv)\.render\.com"),
    # Railway: its database proxy, not the apps it also hosts.
    Provider(r"proxy\.rlwy\.net"),
    Provider(r"containers-[a-z0-9-]+\.railway\.app", fewest=0),
    # Upstash
    Provider(r"upstash\.io", own=SITE + r"|qstash(?:-[a-z0-9-]+)?"),
    # Redis Cloud
    Provider(r"db\.redis\.io"),
    Provider(r"(?:redislabs\.com|redis-cloud\.com|rlrcp\.com)", fewest=2, who=TWO),
    # Aiven
    Provider(r"aivencloud\.com"),
    # DigitalOcean
    Provider(r"db\.ondigitalocean\.com"),
    # Timescale
    Provider(r"tsdb\.cloud\.(?:timescale|tigerdata)\.com", who=TWO),
    # CloudAMQP
    Provider(r"(?:rmq[0-9]*|lmq|in)\.cloudamqp\.com", own=SITE),
    # Qdrant Cloud
    Provider(r"cloud\.qdrant\.io", own=SITE + r"|login|grpc"),
)
# The letters that stand behind a backslash in an escape.
ESCAPE_LETTERS = "nrtfveb"
# The first label alone, where the provider gives it a shape of its own. In
# front of it: no letter or digit, or the letter of an escape.
FIRST = re.compile(
    r"(?:(?<![A-Za-z0-9])|(?<=\\[nrtfveb]))(?:"
    # A Neon endpoint. Its last part holds a digit, as `ep-dark-mode-switcher`,
    # a word of a stylesheet, does not.
    r"ep-[a-z]+-[a-z]+-(?:(?=[a-z]{0,7}[0-9])[a-z0-9]{8}|[0-9]{6})(?:-pooler)?"
    # A Render Postgres or Key Value instance.
    r"|(?:dpg|red)-(?=[a-z]*[0-9])[a-z0-9]{20}(?:-a)?"
    # A Supabase pooler, which the names of other things resemble, so nothing
    # may be joined to it.
    r"|(?<![_-])aws-[0-9]{1,2}-[a-z]{2}(?:-gov)?-[a-z]+-[0-9]{1,2}(?![_-])"
    r")(?![A-Za-z0-9])", re.IGNORECASE)
# A Supabase project id in a pooler's user name.
AFTER_POSTGRES = re.compile(
    r"(?:(?<![A-Za-z0-9.])|(?<=\\[nrtfveb]))(?i:postgres)\.([a-z]{20})(?![A-Za-z0-9])")
# A run of what a server name is written with.
RUN = re.compile(r"[A-Za-z0-9_\ue000*.-]+")


def under_providers(name):
    """(the labels before the domain, the provider, the name up to the domain's
    end) of every provider's database domain that a run holds."""
    out = []
    for provider in PROVIDERS:
        for found in provider.domain.finditer(name):
            start = max(0, found.start() - LONGEST)
            before = name[start:found.start()].rstrip(".")
            out.append((before.split(".") if before else [], provider, name[start:found.end()]))
    return out


# What stands between a customer's name and a provider's domain and is nobody's:
# a cell, a region of a named cloud, a single letter, a word of the service.
SHARED = re.compile(r"c-?[0-9]+|[a-z]|connect|private-connect|pg|horizon|ec2|redns|serverless"
                    r"|(?:use|usw|euw|euc|apne|apse|aps|sae|cac)[0-9]"
                    r"|(?:us|eu|ap|sa|ca|me|af)-(?:north|south|east|west|central|northeast|southeast)[0-9]*(?:-[0-9]+){0,2}"
                    r"|(?:aws|gcp|azure)-(.+)")


def is_shared(label):
    found = SHARED.fullmatch(label)
    return is_region(label) or bool(found) and (not found.group(1) or is_region(found.group(1)))


def hosted(run, before):
    """What a run holds under a provider's domain, or a reserved one, without
    regard to case: each as (name,), or (None,) where it names nobody. `before`
    is the character in front of the run."""
    body = run.lstrip(".-_*")
    front = run[:len(run) - len(body)]
    body = body.rstrip(".-_*").translate(ASCII_LOWER)
    if is_reserved(body):
        return [(None,)]
    # *.name, and what a pattern allows any server by, such as [a-z]+.name. It
    # adds no label, and in front of what is nobody's alone it names nobody.
    any_server = "*." in front or front.startswith(".") and before and before in "+?)]}"
    out = []
    for labels, provider, name in under_providers(body):
        if len(labels) < provider.fewest:
            continue
        nobody = (provider.is_own(labels) or any(is_hole(label) for label in labels[provider.who])
                  or any_server and all(is_shared(label) for label in labels))
        out.append((None if nobody else named(name),))
    return out


def judged(run, before):
    """What a run is, as hosted() says, with each name as the tuple of its
    readings. Behind a backslash, the first letter may be an escape's."""
    if before == "\\" and run[:1] in ESCAPE_LETTERS:
        behind = hosted(run[1:], "")
        if behind:
            written = hosted(run, "")
            return [(name, *(other for other, in written if other)) if name else (None,)
                    for name, in behind]
    return hosted(run, before)


def answered(line):
    """(start, end) of each run that answers for a first part standing in it: it
    holds a hosted name, or it is a reserved one. In order."""
    spans = []
    for match in RUN.finditer(line):
        run = match.group()
        if "." in run and judged(run, line[match.start() - 1:match.start()]):
            spans.append(match.span())
    return spans


def hosted_findings(line, slotted):
    """[(rule, the readings of one name)] of rule 2."""
    out = []
    for match in RUN.finditer(slotted):
        if "." in match.group():
            out.extend((HOSTED, names) for names in
                       judged(match.group(), slotted[match.start() - 1:match.start()]) if names[0])
    first_parts = list(FIRST.finditer(line))
    spans = answered(line) if first_parts else []
    for match in first_parts:
        at = bisect.bisect_right(spans, (match.start(), len(line))) - 1
        if at < 0 or spans[at][1] < match.end():
            out.append((FIRST_PART, (match.group().translate(ASCII_LOWER),)))
    for match in AFTER_POSTGRES.finditer(line):
        if not is_hole(match.group(1)):
            out.append((PROJECT, (match.group(1),)))
    return out


# --- rule 1: an address with a real-looking server --------------------------

SCHEME = re.compile(
    r"(?:postgres(?:ql)?|mysql|mariadb|mongodb|rediss?|amqps?)"
    r"(?:\+[A-Za-z0-9_.-]{1,40})?(?::(?:loadbalance|replication|failover|sequential|aurora))?://",
    re.IGNORECASE)
# What an address is written with. Only ASCII's blanks end it: the byte 0xA0 is
# half of a letter in a UTF-8 password, and a token's password is long.
TOKEN = re.compile(r"[^\x00\t\n\x0b\x0c\r ]{0,16384}")
# The marks a text puts around or behind an address, which a password may hold
# as well.
END = re.compile(r"[\"'`<>()|;&\\]")
# What opened the address closes it: the quote of its string, a bracket right in
# front of its scheme, or an HTML tag.
PARTNERS = {"(": ")", "[": "]", "{": "}", "<": ">"}
MARKS = re.compile(r"[\"'`<>()\[\]{}]")
# What the scheme and its prefixes, such as jdbc:, are written with.
PREFIX = frozenset("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+.:_-")
QUOTES = frozenset("\"'`")
# The quote that opens a string, which no apostrophe in a word does, and how far
# in front of an address it is looked for.
OPENS = re.compile(r"(?<![A-Za-z0-9])[rRbBfFuU]{0,2}[\"'`]")
FAR = 200
# What stands behind a mark that does close. Behind anything else a string goes
# on, joined to another: "u:"+pw+"@host", 'u:'"$PW"'@host'.
CLOSERS = frozenset(",)]}>:;|\\ \t")
BRACKET_CLOSERS = CLOSERS | frozenset(".!\"'`")
# An end tag or a comment of HTML.
TAG = re.compile(r"</[A-Za-z][A-Za-z0-9-]*>|<!--")
# A user name that goes on past a quote, such as o'neil, to its : or @.
QUOTED_NAME = re.compile(r"[\"'`][A-Za-z0-9_.-]*[:@]")
QUERY_HOST = re.compile(r"(?:[?&;]|\()(?:host|hostaddr)=([^&;#()\"'`<>\t\n\x0b\x0c\r ]{0,512})",
                        re.IGNORECASE)
# A server as an address writes it: a name, a slot or an address in brackets,
# and a port of digits, the word `port` or a slot. A byte of a letter outside
# ASCII is a letter of a name.
SERVER = re.compile(r"(?:\[[0-9A-Fa-f:.%\ue000]*\]|[\w.%*\x80-\xff\ue000-]+)(?::(?:(?:[0-9]+|port|\ue001)\ue000*|\ue000+))?",
                    re.IGNORECASE)
# What is surely a whole server even where only a mark with no partner follows
# it: localhost or an address in brackets; a dotted name, which a user name may
# be too, with no port or one as long as a database's; a plain name with the
# port of a database.
PORTS = r"5432|5433|6432|6543|3306|33060|6379|6380|16379|27017|27018|27019|5671|5672|10000|10255|26257|25060"
SURELY = re.compile(
    r"(?:localhost|\[[0-9A-Fa-f:.%\ue000]*\])(?::(?:[0-9]{1,5}|port|\ue001)\ue000*)?"
    r"|[\w\x80-\xff\ue000-]+(?:\.[\w\x80-\xff\ue000-]+)+(?::(?:[0-9]{4,5}|port|\ue001)\ue000*)?"
    r"|[\w-]+:(?:" + PORTS + r")\ue000*",
    re.IGNORECASE)
# And with a slot, where no quote follows: a slot for the host, with a port or
# not, or a port that is one by its name, or the word. u:$P"x@host and
# %s:%s"@host are passwords with a quote, and $ummer is no port.
SLOTTED = re.compile(
    r"\ue000(?::(?:" + PORTS + r"|\ue001)\ue000*)?|[\w.\x80-\xff\ue000-]+:\ue001\ue000*|host:port", re.IGNORECASE)


def up_to_end(text):
    found = END.search(text)
    return text[:found.start()] if found else text


def opening(text, start):
    """What opened the address at `start`: (the quote of its string or None,
    whether that quote was written behind a backslash, the bracket right in
    front of its scheme or None)."""
    at = start
    while at and start - at < FAR and text[at - 1] in PREFIX:
        at -= 1
    bracket = text[at - 1] if at and text[at - 1] in PARTNERS else None
    last = None
    for last in OPENS.finditer(text, max(0, start - FAR), start):
        pass
    if not last:
        return None, False, bracket
    return last.group()[-1], text[last.end() - 2:last.end() - 1] == "\\", bracket


def closed(token, quote, behind_backslash, bracket):
    """The address as far as what opened it closes it."""
    for found in MARKS.finditer(token):
        mark, start = found.group(), found.start()
        behind = token[found.end():found.end() + 1]
        if (mark == quote and (not behind or behind in CLOSERS)
                and (behind_backslash or token[start - 1:start] != "\\")
                or mark == PARTNERS.get(bracket) and (not behind or behind in BRACKET_CLOSERS)
                or TAG.match(token, start)):
            return token[:start]
    return token


def servers(authority):
    # A port's marker that stands in a host is a slot like any other there.
    return [part.replace(PORT_HOLE, HOLE)
            for part, kind, _ in envcompare.authority_parts(authority) if kind == "server"]


def authority_of(text):
    return re.split(r"[/?#]", up_to_end(text), maxsplit=1)[0]


def is_whole(head):
    """Whether this is [user[:password]@]host[:port], several hosts included: a
    colon with nothing behind it, or with what is no port, is not."""
    userinfo, at, written = head.rpartition("@")
    # Behind a userinfo an empty item of a list is nothing; without one, "12,"
    # may be the start of a password.
    if at:
        written = written.rstrip(",")
    return bool(written) and all(SERVER.fullmatch(part) for part in written.split(","))


def is_done(early, head):
    """Whether `early`, the head up to its first mark, is surely all of it: the
    mark has no partner, and may as well be a password's."""
    if ":" not in early and "@" not in early:
        # With no : there is no password, only a name, and only one such as
        # o'neil goes on past a quote.
        return not (early[-1:].isalnum() and QUOTED_NAME.match(head, len(early)))
    quoted = head[len(early)] in QUOTES
    return all(SURELY.fullmatch(part) or bool(SLOTTED.fullmatch(part)) and not quoted
               for part in early.rpartition("@")[2].rstrip(",.").split(","))


def hosts(token, quote, behind_backslash, bracket):
    """Every server an address names. WHERE IT IS NOT SURE WHERE THE AUTHORITY
    ENDS, BOTH READINGS ARE TAKEN: a server missed is worse than a second name
    on a line that is found anyway."""
    token = token.lstrip("<\"'`")
    # A quote with its partner ends the address; a bracket's may be a password's.
    written = closed(token, quote, behind_backslash, None)
    framed = closed(written, None, False, bracket)
    address = framed.lstrip("(")
    head = re.split(r"[/?#]", address, maxsplit=1)[0]
    early = up_to_end(head)
    sure = True
    if early != head and is_done(early, head):
        out = servers(early)
    elif early == head and is_whole(head):
        out = servers(head)
    else:
        sure = False
        out = [part for reading in (early, head) if is_whole(reading) for part in servers(reading)]
        # user:pass, cut off before its @, is no reading of a server.
        half = ("@" not in early and early.partition(":")[2] and not is_whole(early.rstrip(","))
                and "@" in written)
        if not out and not half:
            out = servers(early)
    if not sure and "@" in written:
        out.extend(servers(authority_of(written[written.rfind("@") + 1:])))
    for match in QUERY_HOST.finditer(framed):
        for host in match.group(1).split(","):
            # A path is a socket's, and no server.
            if not host.startswith("/"):
                out.extend(servers(host))
    return out


def ip_address(text):
    """(the address as written, whether it names nobody), or None for no IP
    address. An interface behind % is no part of it."""
    bare = text.strip("[]").partition("%")[0]
    try:
        address = ipaddress.ip_address(bare)
    except ValueError:
        return None
    address = getattr(address, "ipv4_mapped", None) or address
    return bare.translate(ASCII_LOWER), address.is_loopback or any(
        address in network for network in DOCUMENTATION if network.version == address.version)


def real_server(host):
    """The name of the real-looking server `host` is, or None when it passes."""
    host = SLOT_END.sub("", host)
    # An IPv6 address holds colons, which end a name.
    found = ip_address(host.lstrip("*_~").rstrip(".,!?*_~;}"))
    if not found:
        if "%" in host:
            host = urllib.parse.unquote(host, encoding="latin-1")
        host = NAME.match(host.lstrip(PUNCTUATION)).group()
        host = SLOT_END.sub("", host).rstrip(PUNCTUATION).translate(ASCII_LOWER)
        found = ip_address(host)
    if found:
        return None if found[1] else found[0]
    labels = host.split(".")
    if len(labels) < 2 or is_reserved(host):
        return None
    if all(label.isdigit() for label in labels):
        return None if labels[0] == "127" else host
    for before, provider, _ in under_providers(host):
        if not before or provider.is_own(before):
            return None
        return None if any(is_hole(label) for label in before[provider.who]) else named(host)
    if any(is_hole(label) for label in labels):
        if is_hole(labels[0]) or all(is_hole(label) or is_region(label) for label in labels):
            return None
    return named(host)


def address_findings(slotted):
    """[(rule, (the server,))] of rule 1."""
    out = []
    starts = list(SCHEME.finditer(slotted))
    for match, after in zip(starts, starts[1:] + [None]):
        token = TOKEN.match(slotted, match.end()).group()
        # The next address is read for itself, so that each is read once.
        if after:
            token = token[:after.start() - match.end()]
        for host in hosts(token, *opening(slotted, match.start())):
            name = real_server(host)
            if name:
                out.append((ADDRESS, (name,)))
    return out


# --- a line, a file, the commit ---------------------------------------------

# A line without one of these holds nothing either rule can find.
WORTH_READING = re.compile(
    r"://|\.(?:tech|co|com|net|io|cloud|app|cn|us)(?![A-Za-z0-9])|(?:ep|dpg|red)-|aws-[0-9]|postgres\.",
    re.IGNORECASE)


def line_findings(line):
    """[(rule, the readings of one name)] of one line, each in lower case."""
    read = reading(line)
    if not (WORTH_READING.search(line) or WORTH_READING.search(read)):
        return []
    out = []
    # An address is looked for in the line as written and as its codes spell it:
    # either may hold one the other has cut.
    for view in dict.fromkeys((line, read)):
        out.extend(address_findings(marked(view, address_slot)))
    out.extend(hosted_findings(read, marked(read, name_slot)))
    return out


def scan_commit(repository, commit):
    """(findings, unreadable paths, submodule paths, how many files were read).
    A finding is (path, line or None for the path itself, rule, the readings of
    one name)."""
    entries = listing(repository, commit)
    findings, unreadable, submodules, read = [], [], [], 0
    blobs = Blobs(repository)
    try:
        for path, (mode, name) in sorted(entries.items()):
            findings.extend((path, None, rule, found) for rule, found in
                            line_findings(path.decode("latin-1")))
            if mode == b"160000":
                submodules.append(path)
                continue
            try:
                data = blobs.read(name)
            except Unreadable:
                unreadable.append(path)
                continue
            read += 1
            # Every byte is one character, so no file is skipped for what it is.
            for number, line in enumerate(data.decode("latin-1").split("\n"), 1):
                findings.extend((path, number, rule, found) for rule, found in line_findings(line))
    finally:
        blobs.stop()
    return findings, unreadable, submodules, read


# --- what is shown ----------------------------------------------------------

HIDDEN_PATH = envcompare.HIDDEN_PATH.replace("value", "name")


# Words that stand in any path, and so say nothing of whose a server is.
GENERIC = envcompare.GENERIC_LABELS | frozenset((
    "app", "apps", "backup", "data", "default", "dev", "host", "local", "main", "primary", "prod",
    "production", "replica", "staging", "test"))


def masks(names):
    """(the names, their parts) that may not be shown, as bytes are read, one
    character a byte. A part is a label that says whose a name is, and the
    company's in the domain of a server nobody hosts."""
    parts = set()
    for name in names:
        for text, _, _ in envcompare.server_parts(name):
            parts.add(text)
            parts.add(re.sub(r"-pooler\Z", "", text))
        labels = name.split(".")
        if len(labels) > 1 and not envcompare.is_ip_address(name) and not under_providers(name):
            second = len(labels) > 2 and len(labels[-1]) == 2 and labels[-2] in envcompare.SECOND_LEVEL
            parts.add(labels[-3 if second else -2])
    return set(names), {part for part in parts - set(names) if len(part) > 2 and part not in GENERIC}


def found_in(text, names, parts):
    """(start, end) of each hidden text in `text`: a name wherever it stands, and
    so a part of one that is long; a short part as a whole word only."""
    for wanted, is_part in ((names, False), (parts, True)):
        for length in sorted({len(one) for one in wanted}):
            # The env guard's line between a word and part of one.
            whole = is_part and length < envcompare.ANYWHERE_FROM
            for start in range(len(text) - length + 1):
                end = start + length
                if text[start:end] in wanted and not (
                        whole and (text[start - 1:start].isalnum() or text[end:end + 1].isalnum())):
                    yield start, end


class Masker:
    """Built once, however many names there are and however many paths."""

    def __init__(self, names, parts):
        self.read = names, parts
        # A path is shown as UTF-8, and a name was read a byte at a time.
        self.shown = tuple({one.encode("latin-1").decode("utf-8", "surrogateescape").lower()
                            for one in wanted} for wanted in self.read)

    def masked(self, text):
        """`text` with every word that holds a hidden one as ***."""
        low = "".join(c.lower() if len(c.lower()) == 1 else c for c in text)
        covered = [False] * len(text)
        for start, end in found_in(low, *self.shown):
            covered[start:end] = [True] * (end - start)

        def of_a_word(c):
            return c.isalnum() or c in "-_"

        # The whole word, so that no part of one is left beside the mask.
        for order in (range(1, len(text)), range(len(text) - 2, -1, -1)):
            step = -1 if order.step > 0 else 1
            for n in order:
                if covered[n + step] and of_a_word(text[n]) and of_a_word(text[n + step]):
                    covered[n] = True
        out = []
        for n, c in enumerate(text):
            if not covered[n]:
                out.append(c)
            elif not n or not covered[n - 1]:
                out.append("***")
        return "".join(out)

    def coded(self, text):
        """Whether `text` writes a hidden one by a code."""
        written = text.encode("utf-8", "surrogateescape").decode("latin-1")
        spelled = reading(written)
        return spelled != written and next(found_in(spelled.translate(ASCII_LOWER), *self.read), None) is not None


def shown(path, masker):
    """A path as it may be printed: names masked, and nothing in it that a
    terminal or a workflow log would act on."""
    text = path.decode("utf-8", "surrogateescape")
    # One that writes a name by a code is not shown at all: masked in part, it
    # would still say where the server stands.
    if masker.coded(text):
        return HIDDEN_PATH
    text = "".join(c if c.isprintable() and c not in "`\\" else
                   c.encode("unicode_escape").decode("ascii") if c != "`" else "\\x60"
                   for c in masker.masked(text))
    return text.replace("::", ":\\x3a").replace("##[", "#\\x23[")


def scan(repository, commit, exceptions_file):
    with open(exceptions_file, encoding="utf-8") as handle:
        excepted = {line.rstrip("\n").lower() for line in handle}
    findings, unreadable, submodules, read = scan_commit(repository, commit)
    # A name read two ways is excepted by either.
    findings = [f for f in findings if not excepted.intersection(f[3])]
    names, parts = masks({name for f in findings for name in f[3]})
    masker = Masker(names, parts - excepted)

    print("server check of commit %s" % commit)
    # One line a place and rule, however many names stand there.
    places = list(dict.fromkeys((path, number, rule) for path, number, rule, _ in findings))
    for path, number, rule in places[:MOST_PRINTED]:
        where = " (the path itself)" if number is None else ":%d" % number
        print("found  %s%s  %s" % (shown(path, masker), where, rule))
    if len(places) > MOST_PRINTED:
        print("found  ... and %d more" % (len(places) - MOST_PRINTED))
    for path in submodules[:MOST_PRINTED]:
        print("note   %s: a submodule, so its content is not read" % shown(path, masker))
    for path in unreadable[:MOST_PRINTED]:
        print("cannot %s: its content cannot be read from the repository" % shown(path, masker))
    print("server check: %d files read, %d found, %d could not be read"
          % (read, len(places), len(unreadable)))
    if unreadable:
        return CANNOT
    return FOUND if places else CLEAN


def main(argv):
    try:
        if len(argv) == 4 and argv[0] == "config":
            write_config(*argv[1:])
            return CLEAN
        if len(argv) == 4 and argv[0] == "scan":
            return scan(*argv[1:])
        print("usage: servercheck.py config|scan <repository> <commit> <file>", file=sys.stderr)
        return CANNOT
    except CannotCheck as error:
        print("server check: cannot check: %s" % error)
        return CANNOT
    except BaseException as error:
        print("server check: cannot check: unexpected %s" % type(error).__name__)
        return CANNOT


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
