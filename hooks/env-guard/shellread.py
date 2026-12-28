"""A command, read as bash would cut it into words (AG-284).

The two guards of AG-284 need what lib/command-scan.sh does not give: the value
of each word, quoting and here-documents applied, and whether that value is
written in the command at all. So `--body "$(cat <<'EOF' ... EOF)"` is read as
the text it sends, and `--body "$TEXT"` as a value nobody can read here.

    parse(text)  -> [Command, ...], in the order they would run, the commands of
                    every substitution before the command that holds it

It reads; it never expands or runs anything. A text it cannot make sense of
raises Unreadable.
"""

import glob
import os
import re
import subprocess


class Unreadable(Exception):
    """The command does not read as a shell command: a quote, a substitution or
    a bracket that is never closed, or one nested past the depth read."""


DEPTH = 40

# What ends a word outside quotes.
META = " \t\n;&|()<>"
# A run of characters that end nothing and start nothing.
PLAIN = re.compile(r"[^ \t\n;&|()<>\\'\"$`]+")
PLAIN_DOUBLE = re.compile(r'[^\\"$`]+')
NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
ASSIGNMENT = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)(\[[^\]]*\])?\+?=")
ANSI = {"a": "\a", "b": "\b", "e": "\x1b", "E": "\x1b", "f": "\f", "n": "\n",
        "r": "\r", "t": "\t", "v": "\v", "\\": "\\", "'": "'", '"': '"', "?": "?"}
ANSI_NUMBER = re.compile(r"x([0-9A-Fa-f]{1,2})|u([0-9A-Fa-f]{1,4})|U([0-9A-Fa-f]{1,8})|([0-7]{1,3})")
# The words bash reads in front of a compound command, so that `((` and `case`
# can stand behind them. `for` is in front of `((` only: `for case in` is a loop.
RESERVED = ("!", "{", "coproc", "do", "elif", "else", "if", "then", "time", "until", "while")
# An assignment's subscript, which bash reads to its `]` whatever is in it.
SUBSCRIPT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*\[")
# A `$` expansion that gives as many words as it holds, quoted or not.
SPREADS = re.compile(r"\$@|\$\{@|\$\{!?[A-Za-z_][A-Za-z0-9_]*\[@\]|\$\{![A-Za-z_][A-Za-z0-9_]*@\}")
# What bash expands a word by, outside quotes.
GLOB = re.compile(r"[*?[]")
# How many words one brace expansion is read into.
BRACED = 256


class Part:
    """A piece of a word. `text` is what it spells; for a piece that is not
    written in the command (`dynamic`), `text` is the source of it."""

    __slots__ = ("kind", "text", "quoted", "commands")

    def __init__(self, kind, text, quoted=False, commands=None):
        self.kind, self.text, self.quoted, self.commands = kind, text, quoted, commands

    def value(self):
        """What the piece spells, or None when the command does not say."""
        if self.kind == "lit":
            return self.text
        if self.kind == "sub":
            return here_text(self.commands)
        return None


def here_text(commands):
    """What `$(cat <<'EOF' ... EOF)` prints: the one command substitution whose
    text is written in the command. None for any other."""
    if len(commands) != 1:
        return None
    command = commands[0]
    if command.assignments or [w.value() for w in command.words] not in (["cat"], ["cat", "-"]):
        return None
    if len(command.redirects) != 1:
        return None
    redirect = command.redirects[0]
    if redirect.op not in ("<<", "<<-", "<<<") or redirect.fd not in (None, 0):
        return None
    body = redirect.text()
    return None if body is None else body.rstrip("\n")


class Word:
    def __init__(self, parts=None):
        self.parts = parts if parts is not None else []

    def value(self):
        """The word as written, or None when part of it is not."""
        values = [part.value() for part in self.parts]
        return None if None in values else "".join(values)

    def shape(self):
        """The word with each unwritten part left as its source, for matching a
        path or the beginning of an option."""
        return "".join(part.text if part.value() is None else part.value() for part in self.parts)

    def lead(self):
        """What the word begins with that is written."""
        written = []
        for part in self.parts:
            value = part.value()
            if value is None:
                break
            written.append(value)
        return "".join(written)

    def before(self, count):
        """The first `count` characters of its shape, as a word."""
        parts = []
        for part in self.parts:
            if count <= 0:
                break
            value = part.value()
            parts.append(part if value is None else Part("lit", value[:count], part.quoted))
            count -= len(part.text if value is None else value)
        return Word(parts)

    def quoted(self):
        return any(part.quoted for part in self.parts)

    def spreads(self):
        """Whether it holds `"$@"` or an array, and so is as many words as that."""
        return any(p.kind == "variable" and SPREADS.search(p.text) for p in self.parts)

    def splits(self):
        """Whether bash can make several words of it: an array, or an expansion
        outside quotes."""
        return self.spreads() or any(
            not p.quoted and p.kind in ("variable", "sub", "backtick") for p in self.parts)

    def globs(self):
        """Whether bash expands it by the names on disk."""
        return any(p.kind == "lit" and not p.quoted and GLOB.search(p.text) for p in self.parts)

    def globbed(self):
        """The word with what is quoted escaped, so that the `*`, `?` and `[` left
        in it are the ones bash expands."""
        return Word([Part("lit", glob.escape(p.text), True) if p.kind == "lit" and p.quoted else p
                     for p in self.parts])

    def tilde(self):
        """Whether it begins with a `~` bash would expand."""
        first = self.parts[0] if self.parts else None
        return bool(first and first.kind == "lit" and not first.quoted and first.text.startswith("~"))

    def after(self, count):
        """The word without its first `count` characters, which are written."""
        parts = []
        for part in self.parts:
            value = part.value()
            if count <= 0:
                parts.append(part)
            elif value is not None:
                if len(value) > count:
                    parts.append(Part("lit", value[count:], part.quoted))
                count -= len(value)
            else:
                parts.append(part)
                count = 0
        return Word(parts)

    def __repr__(self):
        return "Word(%r)" % self.shape()


class Redirect:
    """`op` and its target word; for a here-document, its body."""

    def __init__(self, op, fd, word):
        self.op, self.fd, self.word = op, fd, word
        self.body, self.body_written = None, False
        # Where the body stands in the command, for a quoted delimiter.
        self.span = None

    def text(self):
        """What a here-document or here-string feeds in, or None."""
        if self.op in ("<<", "<<-"):
            return self.body if self.body_written else None
        if self.op == "<<<":
            value = self.word.value()
            return None if value is None else value + "\n"
        return None

    def writes(self):
        """The word it writes a file into, or None."""
        if self.op in (">", ">>", ">|", "&>", "&>>"):
            return self.word
        if self.op == ">&":
            target = self.word.value()
            if target is None or not (target == "-" or target.isdigit()):
                return self.word
        return None


def braced(word):
    """The words bash makes of `word` by brace expansion: `a{,.bak}` is two."""
    units = []
    for part in word.parts:
        if part.kind == "lit" and not part.quoted:
            units.extend(part.text)
        else:
            units.append(part)
    if "{" not in units:
        return [word]
    out, left = [], [units]
    while left:
        units = left.pop()
        cut = alternatives(units)
        if cut is None:
            out.append(rejoined(units))
        else:
            start, stops, end = cut
            for low, high in reversed(list(zip([start] + stops, stops + [end]))):
                left.append(units[:start] + units[low + 1:high] + units[end + 1:])
        if len(out) + len(left) > BRACED:
            raise Unreadable("a brace expansion too large to read")
    return [w for w in out if w.parts]


def alternatives(units):
    """(the `{`, its commas, the `}`) of the first brace expansion, or None."""
    opened = []
    found = None
    for at, unit in enumerate(units):
        if unit == "{":
            opened.append((at, []))
        elif unit == "," and opened:
            opened[-1][1].append(at)
        elif unit == "}" and opened:
            start, commas = opened.pop()
            if commas and (found is None or start < found[0]):
                found = (start, commas, at)
    return found


def rejoined(units):
    parts, literal = [], []
    for unit in units + [None]:
        if isinstance(unit, str):
            literal.append(unit)
            continue
        if literal:
            parts.append(Part("lit", "".join(literal)))
            literal = []
        if unit is not None:
            parts.append(unit)
    return Word(parts)


def behind(words, also=()):
    """The words past the reserved ones bash reads in front of a compound
    command."""
    at = 0
    while at < len(words) and not words[at].quoted():
        value = words[at].value()
        if value == "function":
            at += 2
        elif value in RESERVED or value in also or (value == "-p" and at and words[at - 1].value() == "time"):
            at += 1
        else:
            break
    return words[at:]


class Command:
    def __init__(self, scope):
        self.words, self.assignments, self.redirects = [], [], []
        # The subshells and substitutions it stands in, outermost first.
        self.scope = scope

    def __repr__(self):
        return "Command(%r)" % [w.shape() for w in self.words]


class Reader:
    def __init__(self, text, commands, depth=0, scopes=None):
        self.text, self.at, self.end = text, 0, len(text)
        self.commands, self.depth = commands, depth
        self.scopes = scopes if scopes is not None else [0]
        # Here-documents opened on this line, whose bodies start after it.
        self.pending = []
        # Whether this reads the command itself, so that positions are its own.
        self.whole = False

    def new_scope(self, scope):
        self.scopes[0] += 1
        return scope + (self.scopes[0],)

    def peek(self, offset=0):
        at = self.at + offset
        return self.text[at] if at < self.end else ""

    def starts(self, prefix):
        return self.text.startswith(prefix, self.at)

    # --- commands -------------------------------------------------------

    def script(self, scope, closer=""):
        """Commands up to the end of the text, or up to the `)` that closes."""
        if self.depth > DEPTH:
            raise Unreadable("nested too deeply")
        command = Command(scope)
        cases = 0

        def flush():
            nonlocal command, cases
            if command.words or command.redirects or command.assignments:
                rest = behind(command.words)
                first = rest[0].value() if rest else None
                if first == "case":
                    cases += 1
                elif first == "esac":
                    cases = max(cases - 1, 0)
                self.commands.append(command)
            command = Command(scope)

        while True:
            while self.peek() in (" ", "\t"):
                self.at += 1
            if self.starts("\\\n"):
                self.at += 2
                continue
            c = self.peek()
            if not c:
                if closer:
                    raise Unreadable("a ( that is never closed")
                flush()
                self.bodies("")
                return
            if c == "#":
                newline = self.text.find("\n", self.at)
                self.at = self.end if newline < 0 else newline
            elif c == "\n":
                flush()
                self.at += 1
                self.bodies(closer)
            elif c == ")":
                flush()
                self.at += 1
                if closer and not cases:
                    return
            elif c == "(":
                if self.peek(1) == "(" and not behind(command.words, ("for",)) \
                        and self.arithmetic(scope, 2):
                    continue
                flush()
                self.at += 1
                self.depth += 1
                self.script(self.new_scope(scope), ")")
                self.depth -= 1
            elif self.redirect(command, scope):
                continue
            elif c in ";&|":
                self.at += 2 if c + self.peek(1) in ("&&", "||", "|&") else 1
                flush()
            else:
                word = self.word(scope, assigning=not command.words)
                match = ASSIGNMENT.match(word.lead()) if not command.words else None
                if match and not word.parts[0].quoted:
                    command.assignments.append((match.group(1), word.after(match.end())))
                else:
                    command.words.extend(braced(word))

    def redirect(self, command, scope):
        match = re.compile(r"(\d*)(<<<|<<-|<<|<&|<>|<(?!\()|>>|>&|>\||>(?!\())|(&>>|&>)").match(
            self.text, self.at)
        if not match:
            return False
        fd = int(match.group(1)) if match.group(1) else None
        op = match.group(2) or match.group(3)
        self.at = match.end()
        while self.peek() in (" ", "\t"):
            self.at += 1
        if not self.peek() or self.peek() in "\n;&|)":
            raise Unreadable("a redirection with no target")
        start = self.at
        word = self.word(scope)
        redirect = Redirect(op, fd, word)
        command.redirects.append(redirect)
        if op in ("<<", "<<-"):
            written = self.text[start:self.at]
            self.pending.append((redirect, word.shape(), bool(re.search(r"['\"\\]", written)), scope))
        return True

    def bodies(self, closer):
        """The bodies of the here-documents the line just ended opened."""
        pending, self.pending = self.pending, []
        for redirect, delimiter, quoted, scope in pending:
            lines = []
            began = self.at
            while self.at < self.end:
                newline = self.text.find("\n", self.at)
                stop = self.end if newline < 0 else newline
                line = self.text[self.at:stop]
                # Where the delimiter is unquoted bash joins a line that ends in
                # a backslash with the next, and only then looks for it.
                while not quoted and stop < self.end and (len(line) - len(line.rstrip("\\"))) % 2:
                    newline = self.text.find("\n", stop + 1)
                    following = self.end if newline < 0 else newline
                    line, stop = line[:-1] + self.text[stop + 1:following], following
                bare = line.lstrip("\t") if redirect.op == "<<-" else line
                if bare == delimiter:
                    self.at = stop + 1
                    break
                # Inside a substitution bash also ends it at `EOF)`.
                if closer and bare.startswith(delimiter + ")"):
                    self.at += len(line) - len(bare) + len(delimiter)
                    break
                lines.append(bare + "\n")
                self.at = stop + 1
            body = "".join(lines)
            if quoted:
                redirect.body, redirect.body_written = body, True
                if self.whole:
                    redirect.span = (began, self.at)
            else:
                redirect.body, redirect.body_written = self.expanded(body, scope)

    def expanded(self, body, scope):
        """(an unquoted here-document's body, whether it is all written)"""
        reader = Reader(body, self.commands, self.depth + 1, self.scopes)
        out, written = [], True
        while reader.at < reader.end:
            c = reader.peek()
            if c == "\\" and reader.peek(1) and reader.peek(1) in "\\$`\n":
                out.append("" if reader.peek(1) == "\n" else reader.peek(1))
                reader.at += 2
            elif c in "$`":
                part = reader.dollar(scope, True) if c == "$" else reader.backtick(scope, True)
                value = part.value()
                written = written and value is not None
                out.append(value if value is not None else part.text)
            else:
                out.append(c)
                reader.at += 1
        return "".join(out), written

    # --- words ----------------------------------------------------------

    def subscript(self):
        """`name[...]` of an assignment, taken whole, so that a `<<` in it is not
        a here-document. Nothing with a quote or an expansion in it, which the
        word reader reads."""
        opening = SUBSCRIPT.match(self.text, self.at)
        if not opening:
            return ""
        depth, at = 1, opening.end()
        while at < self.end and depth:
            if self.text[at] in "\n\"'$`\\":
                return ""
            depth += {"[": 1, "]": -1}.get(self.text[at], 0)
            at += 1
        if depth or not self.text.startswith(("=", "+="), at):
            return ""
        taken, self.at = self.text[self.at:at], at
        return taken

    def word(self, scope, assigning=False):
        parts = []
        literal = []
        if assigning:
            literal = [taken for taken in [self.subscript()] if taken]

        def plain():
            if literal:
                parts.append(Part("lit", "".join(literal)))
                literal.clear()

        def add(part):
            plain()
            parts.append(part)

        while True:
            run = PLAIN.match(self.text, self.at)
            if run:
                literal.append(run.group())
                self.at = run.end()
                continue
            c = self.peek()
            if c in ("<", ">") and self.peek(1) == "(":
                start = self.at
                self.at += 2
                self.substitution(scope)
                add(Part("proc", self.text[start:self.at]))
            elif c == "(" and literal and literal[-1].endswith("="):
                # An array: x=(a b).
                start = self.at
                self.at += 1
                while self.peek() != ")":
                    if not self.peek():
                        raise Unreadable("a ( that is never closed")
                    if self.peek() == "#" and self.text[self.at - 1] in " \t\n(":
                        newline = self.text.find("\n", self.at)
                        self.at = self.end if newline < 0 else newline
                    elif self.peek() in META:
                        self.at += 1
                    else:
                        self.word(scope)
                self.at += 1
                add(Part("array", self.text[start:self.at]))
            elif not c or c in META:
                break
            elif c == "\\":
                if self.peek(1) == "\n":
                    self.at += 2
                else:
                    add(Part("lit", self.peek(1), True))
                    self.at += 2
            elif c == "'":
                close = self.text.find("'", self.at + 1)
                if close < 0:
                    raise Unreadable("a ' that is never closed")
                add(Part("lit", self.text[self.at + 1:close], True))
                self.at = close + 1
            elif c == '"':
                self.at += 1
                plain()
                self.double(scope, parts)
            elif c == "$" and self.peek(1) == "'":
                add(self.ansi())
            elif c == "$" and self.peek(1) == '"':
                self.at += 2
                plain()
                self.double(scope, parts)
            elif c == "$":
                add(self.dollar(scope, False))
            else:
                add(self.backtick(scope, False))
        plain()
        return Word(parts)

    def double(self, scope, parts):
        literal = []
        empty = True
        while True:
            run = PLAIN_DOUBLE.match(self.text, self.at)
            if run:
                literal.append(run.group())
                self.at = run.end()
                continue
            c = self.peek()
            if not c:
                raise Unreadable('a " that is never closed')
            if c == '"':
                self.at += 1
                break
            if c == "\\":
                following = self.peek(1)
                if following and following in '\\$`"\n':
                    literal.append("" if following == "\n" else following)
                    self.at += 2
                else:
                    literal.append("\\")
                    self.at += 1
                continue
            if literal:
                parts.append(Part("lit", "".join(literal), True))
                literal.clear()
                empty = False
            parts.append(self.dollar(scope, True) if c == "$" else self.backtick(scope, True))
            empty = False
        if literal or empty:
            parts.append(Part("lit", "".join(literal), True))

    def ansi(self):
        """$'...', with its escapes read."""
        self.at += 2
        out = []
        while True:
            c = self.peek()
            if not c:
                raise Unreadable("a $' that is never closed")
            if c == "'":
                self.at += 1
                return Part("lit", "".join(out), True)
            if c != "\\":
                out.append(c)
                self.at += 1
                continue
            number = ANSI_NUMBER.match(self.text, self.at + 1)
            if number:
                digits = next(g for g in number.groups() if g is not None)
                value = int(digits, 8 if number.group(4) else 16)
                out.append(chr(value) if value <= 0x10FFFF else "?")
                self.at = number.end()
            elif self.peek(1) in ANSI and self.peek(1):
                out.append(ANSI[self.peek(1)])
                self.at += 2
            else:
                out.append("\\" + self.peek(1))
                self.at += 2

    def substitution(self, scope):
        """The commands from here to the closing `)`; returns them."""
        first = len(self.commands)
        inner = self.new_scope(scope)
        self.depth += 1
        self.script(inner, ")")
        self.depth -= 1
        return [c for c in self.commands[first:] if c.scope == inner]

    def arithmetic(self, scope, opening, closers="()"):
        """Past $(( ... )), (( ... )) or $[ ... ]; what it substitutes is read.
        False, with nothing read, where `((` is closed by `)` and then not `)`:
        bash reads that as a subshell inside another."""
        start, read = self.at, len(self.commands)
        opener, closer = closers
        self.at += opening
        depth = 2 if opener == "(" else 1
        while depth:
            c = self.peek()
            if not c:
                raise Unreadable("a (( that is never closed")
            if opener == "(" and c == ")" and depth == 2 and self.peek(1) != ")":
                self.at = start
                del self.commands[read:]
                return False
            if c == "$" and self.peek(1) == "(" and self.peek(2) != "(":
                self.at += 2
                self.substitution(scope)
                continue
            if c == "`":
                self.backtick(scope, False)
                continue
            depth += {opener: 1, closer: -1}.get(c, 0)
            self.at += 1
        return True

    def dollar(self, scope, quoted):
        start = self.at
        following = self.peek(1)
        if following == "(" and self.peek(2) == "(" and self.arithmetic(scope, 3):
            return Part("arithmetic", self.text[start:self.at], quoted)
        if following == "[":
            self.arithmetic(scope, 2, "[]")
            return Part("arithmetic", self.text[start:self.at], quoted)
        if following == "(":
            self.at += 2
            commands = self.substitution(scope)
            return Part("sub", self.text[start:self.at], quoted, commands)
        if following == "{":
            self.at += 2
            depth = 1
            while depth:
                c = self.peek()
                if not c:
                    raise Unreadable("a ${ that is never closed")
                # Only a `${` nests: bash ends at the first other `}`.
                if c == "\\":
                    self.at += 2
                elif c == '"':
                    self.at += 1
                    self.double(scope, [])
                elif c == "$" and self.peek(1) == "{":
                    depth += 1
                    self.at += 2
                # bash pairs a single quote here, inside double quotes too.
                elif c == "'":
                    close = self.text.find("'", self.at + 1)
                    if close < 0:
                        raise Unreadable("a ' that is never closed")
                    self.at = close + 1
                elif c == "$" and self.peek(1) == "'":
                    self.ansi()
                elif c == "$" and self.peek(1) == "(":
                    self.dollar(scope, quoted)
                elif c == "`":
                    self.backtick(scope, quoted)
                else:
                    depth -= c == "}"
                    self.at += 1
            return Part("variable", self.text[start:self.at], quoted)
        name = NAME.match(self.text, self.at + 1)
        if name:
            self.at = name.end()
        elif following and following in "0123456789@*#?$!-":
            self.at += 2
        else:
            self.at += 1
            return Part("lit", "$", quoted)
        return Part("variable", self.text[start:self.at], quoted)

    def backtick(self, scope, quoted):
        start = self.at
        at = self.at + 1
        inner = []
        while True:
            if at >= self.end:
                raise Unreadable("a ` that is never closed")
            c = self.text[at]
            if c == "`":
                break
            if c == "\\" and at + 1 < self.end and self.text[at + 1] in "\\`$":
                inner.append(self.text[at + 1])
                at += 2
                continue
            inner.append(c)
            at += 1
        self.at = at + 1
        first = len(self.commands)
        inside = self.new_scope(scope)
        Reader("".join(inner), self.commands, self.depth + 1, self.scopes).script(inside)
        commands = [c for c in self.commands[first:] if c.scope == inside]
        return Part("backtick", self.text[start:self.at], quoted, commands)


def parse(text):
    """Every command of `text`, the ones inside substitutions among them."""
    commands = []
    try:
        reader = Reader(text, commands)
        reader.whole = True
        reader.script(())
    except RecursionError:
        raise Unreadable("nested too deeply")
    return commands


# --- what every reader of a command asks ------------------------------------

def basename(word):
    """The program a command word names, quoted or spelled as a path."""
    return word.shape().rstrip("/").rsplit("/", 1)[-1]


class Words:
    """The words the shell and its wrappers put in front of a command, which
    lib/command-scan.sh names and hands in."""

    def __init__(self, control, options, operands):
        self.control = re.compile(r"(?:%s)\Z" % control)
        self.options = frozenset(options.split("|"))
        self.operands = frozenset(operands.split("|"))


class Invocation:
    """A command as it may be read: `words` from its command word on, and what
    stood in front of it."""

    def __init__(self, command, words, prefixes, assignments):
        self.command, self.words = command, words
        self.prefixes, self.assignments = prefixes, assignments
        self.name = basename(words[0])


# A wrapper's option can take its value as the next word, which then stands where
# the command word has to be. So the words after it are read as commands too, as
# cs_split offers them.
FURTHER = 3


# env's option that holds a command in one word: -S, in a cluster too.
SPLIT_STRING = re.compile(r"-[iv0]*S|--split-string(=|\Z)")


def split_words(text):
    """The words `env -S` makes of one, read as the shell would cut them."""
    reader, found = Reader(text, []), []
    try:
        while reader.at < reader.end:
            if reader.peek() in META:
                reader.at += 1
            else:
                found.append(reader.word(()))
    except Unreadable:
        return []
    return found


def assigned_by(word):
    """(name, value) where the word is an assignment, else None."""
    match = ASSIGNMENT.match(word.lead())
    if not match or word.parts[0].quoted:
        return None
    return match.group(1), word.after(match.end())


# The options of each wrapper that take the next word, where the value is not
# attached. A wrapper or an option not here is what the further readings are for.
SHORT_VALUED = {"doas": "uCa", "env": "uC", "flock": "wE", "ionice": "cnpPu", "nice": "n",
                "stdbuf": "ioe", "sudo": "ughpCDrtURT", "time": "of", "timeout": "sk",
                "xargs": "nILPdEsa"}
WORD_VALUED = {"env": ("--chdir", "--unset"), "nice": ("--adjustment",),
               "sudo": ("--chdir", "--group", "--user"), "timeout": ("--kill-after", "--signal")}
# Read as a wrapper beside the library's: what follows it is a command.
MORE_WRAPPERS = ("parallel",)


def takes_next(wrapper, shape):
    if shape.startswith("--"):
        return shape in WORD_VALUED.get(wrapper, ())
    for at, letter in enumerate(shape[1:], 1):
        if letter in SHORT_VALUED.get(wrapper, ""):
            return at == len(shape) - 1
    return False


def strip(words, found, prefixes, assignments, wrapper=None, consume=False):
    """Takes what stands in front of a command off `found`, into `prefixes` and
    `assignments`. `wrapper` is the one whose options `found` may go on with.
    With `consume`, an option known to take a value takes it too."""

    def options(wrapper):
        while found and found[0].shape().startswith("-"):
            word = found.pop(0)
            prefixes.append(word)
            match = SPLIT_STRING.match(word.shape()) if wrapper == "env" else None
            if not match:
                if consume and found and takes_next(wrapper, word.shape()):
                    prefixes.append(found.pop(0))
                continue
            if len(word.shape()) > match.end():
                text = word.after(match.end())
            elif found:
                text = found.pop(0)
            else:
                continue
            found[0:0] = split_words(text.shape())

    if wrapper:
        options(wrapper)
    while found:
        pair = assigned_by(found[0])
        if pair:
            assignments.append(pair)
            del found[0]
            continue
        first = found[0]
        if not first.quoted() and words.control.match(first.shape()):
            del found[0]
            continue
        name = basename(first)
        if name == "builtin" and len(found) > 1:
            del found[0]
            continue
        if name in words.options or name in words.operands or name in MORE_WRAPPERS:
            prefixes.append(found.pop(0))
            options(name)
            if name in words.operands and found:
                found.pop(0)
            continue
        break


def handed_words(invocation):
    """The commands another is given as words: after find's -exec, and after
    `git bisect run`."""
    if invocation.name not in ("find", "git"):
        return
    given = invocation.words[1:]
    shapes = [w.shape() for w in given]
    if invocation.name == "find":
        for at, shape in enumerate(shapes):
            if shape in ("-exec", "-execdir", "-ok", "-okdir"):
                end = next((i for i in range(at + 1, len(shapes)) if shapes[i] in (";", "+")),
                           len(shapes))
                yield given[at + 1:end]
    elif "bisect" in shapes:
        at = shapes.index("bisect")
        if shapes[at + 1:at + 2] == ["run"]:
            yield given[at + 2:]


def invocations(command, words):
    """Every way to read `command`: none for a command with no word. The first
    is the one the wrappers' known options give."""
    out = readings_of(command, words)
    found, prefixes = list(command.words), []
    assignments = list(command.assignments)
    strip(words, found, prefixes, assignments, consume=True)
    if found and (not out or found[0] is not out[0].words[0]):
        out.insert(0, Invocation(command, found, prefixes, assignments))
    for invocation in list(out):
        for handed in handed_words(invocation):
            found, prefixes = list(handed), invocation.prefixes + invocation.words[:1]
            assignments = list(invocation.assignments)
            strip(words, found, prefixes, assignments, consume=True)
            if found:
                out.append(Invocation(command, found, prefixes, assignments))
    return out


def readings_of(command, words):
    """Every way to read the words, with no wrapper's option given a value."""
    found, prefixes = list(command.words), []
    assignments = list(command.assignments)
    strip(words, found, prefixes, assignments)
    out = []
    if found:
        out.append(Invocation(command, found, prefixes, assignments))
    todo, seen = [(found, prefixes, assignments)] if prefixes else [], set()
    while todo:
        found, prefixes, assignments = todo.pop(0)
        wrapper = next((basename(w) for w in reversed(prefixes) if basename(w) in words.options
                        or basename(w) in words.operands or basename(w) in MORE_WRAPPERS), None)
        for skip in range(1, min(FURTHER, len(found) - 1) + 1):
            rest, before = found[skip:], prefixes + found[:skip]
            given = list(assignments)
            taken = len(before)
            strip(words, rest, before, given, wrapper)
            if not rest or id(rest[0]) in seen:
                continue
            seen.add(id(rest[0]))
            out.append(Invocation(command, rest, before, given))
            # A wrapper stood among them, and its option can have a value too.
            if len(before) > taken:
                todo.append((rest, before, given))
    return out


# --- what a shell is handed as text -----------------------------------------

SHELLS = ("bash", "dash", "ksh", "sh", "zsh")
# How many shells inside shells are read.
WRAPPED = 4


def git_handed(args):
    """The commands git is given as text: `submodule foreach`, `rebase -x`."""
    shapes = [w.shape() for w in args]
    at = 0
    while at < len(shapes) and shapes[at].startswith("-"):
        at += 2 if shapes[at] in ("-C", "-c") else 1
    subcommand, rest = shapes[at:at + 1], args[at + 1:]
    if subcommand == ["submodule"]:
        inner = [w.shape() for w in rest]
        if "foreach" not in inner:
            return []
        command = list(rest[inner.index("foreach") + 1:])
        while command and command[0].shape().startswith("-"):
            command.pop(0)
        return [" ".join(w.shape() for w in command)] if command else []
    if subcommand != ["rebase"]:
        return []
    found = []
    for index, word in enumerate(rest):
        shape = word.shape()
        if shape.startswith("--exec="):
            found.append(word.after(len("--exec=")).shape())
        elif shape == "--exec" or re.match(r"-[A-Za-wyz]*x\Z", shape):
            found.extend(w.shape() for w in rest[index + 1:index + 2])
        elif shape.startswith("-x"):
            found.append(word.after(2).shape())
    return found


def payloads(invocation):
    """The commands written in this one as text: what follows a shell's -c,
    eval's words, what a shell with no script reads from a here-document, and
    what git or parallel is given to run."""
    args = invocation.words[1:]
    if invocation.name == "eval":
        return [" ".join(w.shape() for w in args)] if args else []
    if invocation.name == "git":
        return git_handed(args)
    first = invocation.words[0]
    if any(basename(w) == "parallel" for w in invocation.prefixes) and " " in first.shape():
        return [first.shape()]
    if invocation.name not in SHELLS:
        return []
    at, given, standard = 0, False, False
    while at < len(args):
        shape = args[at].shape()
        # A lone `-` ends the options as `--` does.
        if shape in ("-", "--"):
            at += 1
            break
        if not shape.startswith(("-", "+")):
            break
        if shape.startswith("--"):
            at += 2 if shape in ("--init-file", "--rcfile") else 1
            continue
        if "n" in shape:
            # -n reads the commands and runs none.
            return []
        given = given or "c" in shape
        standard = standard or "s" in shape
        at += 2 if shape[-1] in "oO" else 1
    if given:
        return [args[at].shape()] if at < len(args) else []
    if at < len(args) and not standard:
        return []
    fed = [r.text() or r.body for r in invocation.command.redirects if r.op in ("<<", "<<-", "<<<")]
    return [text for text in fed if text]


# --- text that is only a message ---------------------------------------------

MESSAGE_FILES = ("--body-file", "--file", "--input", "--notes-file", "-F")


def reads_a_message(invocation):
    """Whether this gh or git command takes its text from standard input."""
    shapes = [w.shape() for w in invocation.words[1:]]
    if any(shape.endswith("=@-") or shape in ("--body-file=-", "--file=-", "--notes-file=-")
           for shape in shapes):
        return True
    if invocation.name == "git" and not {"commit", "tag"} & set(shapes):
        return False
    return any(a in MESSAGE_FILES and b == "-" for a, b in zip(shapes, shapes[1:]))


def messages(line):
    """The here-documents that are only the text of a gh or git command: the one
    it reads as its message, and the one in `$(cat <<'EOF' ...)` in its words."""
    found = []
    for readings in line.readings:
        for invocation in readings[:1]:
            if invocation.name not in ("gh", "git"):
                continue
            if reads_a_message(invocation):
                found += invocation.command.redirects
            for word in invocation.words[1:]:
                for part in word.parts:
                    if part.kind == "sub" and here_text(part.commands) is not None:
                        found += part.commands[0].redirects
    return [redirect.span for redirect in found if redirect.span]


def wrapper_runs(text, line, expression):
    """Whether the library's wrapper expression matches the command once its
    messages are taken out: a wrapper that is only quoted in one is no wrapper."""
    for start, end in sorted(set(messages(line)), reverse=True):
        text = text[:start] + text[end:]
    asked = subprocess.run(["grep", "-qE", "--", expression],
                           input=text.encode("utf-8", "surrogateescape"), timeout=2)
    # A grep that fails answers as a match does.
    return asked.returncode != 1


# --- where a command runs ---------------------------------------------------

MOVES = ("cd", "pushd", "popd")


def options_of(invocation, wrapper, *names):
    """The values the options `names` of a wrapper in front of the command were
    given, None for one with no value."""
    values, seen = [], False
    words = list(invocation.prefixes)
    for at, word in enumerate(words):
        shape = word.shape()
        if basename(word) == wrapper:
            seen = True
            continue
        if not seen:
            continue
        for name in names:
            following = words[at + 1] if at + 1 < len(words) else None
            if shape == name:
                values.append(following)
            elif name.startswith("--") and shape.startswith(name + "="):
                values.append(word.after(len(name) + 1))
            elif not name.startswith("--") and shape.startswith(name) and len(shape) > len(name):
                values.append(word.after(len(name)))
    return values


def moved_by(invocations_of_one, home):
    """The folders a command moves to, as words; None where it does not say."""
    targets = []
    for invocation in invocations_of_one:
        if invocation.name in MOVES:
            given = invocation.words[1:]
            args = [w for w in given if not w.shape().startswith("-")]
            if args and invocation.name != "popd" and not args[0].shape().startswith("+"):
                targets.append(args[0])
            elif invocation.name == "cd" and not any(w.shape() == "-" for w in given):
                targets.append(Word([Part("lit", home)]))
            else:
                targets.append(None)
    return targets


def within(scope, outer):
    return scope[:len(outer)] == outer


def told(word):
    """Whether the command says which folder the word names: all of it written,
    `$HOME` in front of it aside, which joined() knows."""
    if word.tilde() and word.shape().startswith("~-"):
        return False
    parts = word.parts
    if parts and parts[0].kind == "variable" and parts[0].text in ("$HOME", "${HOME}"):
        parts = parts[1:]
    return all(part.value() is not None for part in parts)


def joined(folder, word, home):
    """The path `word` names from `folder`, as far as it is written."""
    path = word.shape()
    for start in ("${HOME}", "$HOME"):
        if path == start or path.startswith(start + "/"):
            path = home + path[len(start):]
            break
    if word.tilde():
        if path == "~" or path.startswith("~/"):
            path = home + path[1:]
        else:
            # ~name, as the shell reads it.
            path = os.path.expanduser(path)
    return os.path.normpath(os.path.join(folder, path))


class Line:
    """A parsed command line: every command, the ways to read it, and the folder
    it runs in. `cwd` is where the line starts."""

    def __init__(self, text, words, cwd, home):
        self.commands = parse(text)
        self.readings = [invocations(command, words) for command in self.commands]
        self.words, self.cwd, self.home = words, cwd, home
        # (folder, moved) for each command, in order, and whether a move to
        # the folder could not be read.
        self.places, self.unknown = [], []
        moves = []
        for command, readings in zip(self.commands, self.readings):
            folder, moved, unknown = cwd, False, False
            here = [target for scope, target in moves if within(command.scope, scope)]
            # A wrapper behind another is found only in a further reading.
            # The value of -C is with its option only in a further reading.
            here += max((options_of(r, "env", "-C", "--chdir") + options_of(r, "sudo", "-D", "--chdir")
                         for r in readings), default=[],
                        key=lambda given: (sum(value is not None for value in given), len(given)))
            for target in here:
                moved = True
                # A later move by an absolute path settles where it is again.
                if target is None or not told(target):
                    unknown = True
                elif target.tilde() or target.shape().startswith(("/", "$HOME", "${HOME}")):
                    unknown = False
                if target is not None:
                    folder = joined(folder, target, home)
            self.places.append((folder, moved))
            self.unknown.append(unknown)
            for target in moved_by(readings, home):
                moves.append((command.scope, target))

    def path(self, index, word):
        """(the path `word` names at command `index`, whether that is certain)"""
        folder, moved = self.places[index]
        written = word.value() is not None and not word.globs()
        absolute = word.shape().startswith("/") or word.tilde()
        return joined(folder, word, self.home), written and (absolute or not moved)
