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

import os
import re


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

    def quoted(self):
        return any(part.quoted for part in self.parts)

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


class Command:
    def __init__(self, scope):
        self.words, self.assignments, self.redirects = [], [], []
        # The subshells and substitutions it stands in, outermost first.
        self.scope = scope
        self.piped = False

    def __repr__(self):
        return "Command(%r)" % [w.shape() for w in self.words]


class Reader:
    def __init__(self, text, commands, depth=0, scopes=None):
        self.text, self.at, self.end = text, 0, len(text)
        self.commands, self.depth = commands, depth
        self.scopes = scopes if scopes is not None else [0]
        # Here-documents opened on this line, whose bodies start after it.
        self.pending = []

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
        cases, piped = 0, False

        def flush(next_piped=False):
            nonlocal command, cases, piped
            if command.words or command.redirects or command.assignments:
                first = command.words[0].value() if command.words else None
                if first == "case":
                    cases += 1
                elif first == "esac":
                    cases = max(cases - 1, 0)
                command.piped = piped
                self.commands.append(command)
            command, piped = Command(scope), next_piped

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
                # A pipe at the end of a line goes on to the next.
                flush(piped and not (command.words or command.redirects))
                self.at += 1
                self.bodies(closer)
            elif c == ")":
                flush()
                self.at += 1
                if closer and not cases:
                    return
            elif c == "(":
                if self.peek(1) == "(" and not command.words:
                    self.arithmetic(scope, 2)
                    continue
                flush()
                self.at += 1
                self.depth += 1
                self.script(self.new_scope(scope), ")")
                self.depth -= 1
            elif self.redirect(command, scope):
                continue
            elif c in ";&|":
                pipe = c == "|" and self.peek(1) != "|"
                if c + self.peek(1) in ("&&", "||", "|&"):
                    self.at += 2
                else:
                    self.at += 1
                flush(pipe)
            else:
                word = self.word(scope)
                match = ASSIGNMENT.match(word.lead()) if not command.words else None
                if match and not word.parts[0].quoted:
                    command.assignments.append((match.group(1), word.after(match.end())))
                else:
                    command.words.append(word)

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
            while self.at < self.end:
                newline = self.text.find("\n", self.at)
                stop = self.end if newline < 0 else newline
                line = self.text[self.at:stop]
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

    def word(self, scope):
        parts = []
        literal = []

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
                    if self.peek() in META:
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

    def arithmetic(self, scope, opening):
        """Past $(( ... )) or (( ... )); what it substitutes is read."""
        self.at += opening
        depth = 2
        while depth:
            c = self.peek()
            if not c:
                raise Unreadable("a (( that is never closed")
            if c == "$" and self.peek(1) == "(" and self.peek(2) != "(":
                self.at += 2
                self.substitution(scope)
                continue
            if c == "`":
                self.backtick(scope, False)
                continue
            depth += {"(": 1, ")": -1}.get(c, 0)
            self.at += 1

    def dollar(self, scope, quoted):
        start = self.at
        following = self.peek(1)
        if following == "(" and self.peek(2) == "(":
            self.arithmetic(scope, 3)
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
                elif c == "'" and not quoted:
                    close = self.text.find("'", self.at + 1)
                    if close < 0:
                        raise Unreadable("a ' that is never closed")
                    self.at = close + 1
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
        Reader(text, commands).script(())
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


def invocations(command, words):
    """Every way to read `command`: none for a command with no word."""
    found, prefixes = list(command.words), []
    assignments = list(command.assignments)

    def assignment():
        if not found:
            return False
        match = ASSIGNMENT.match(found[0].lead())
        if not match or found[0].parts[0].quoted:
            return False
        assignments.append((match.group(1), found[0].after(match.end())))
        del found[0]
        return True

    def options():
        while found and found[0].shape().startswith("-"):
            prefixes.append(found.pop(0))

    while found:
        if assignment():
            continue
        first = found[0]
        if not first.quoted() and words.control.match(first.shape()):
            del found[0]
            continue
        name = basename(first)
        if name in words.options or name in words.operands:
            prefixes.append(found.pop(0))
            options()
            if name in words.operands and found:
                found.pop(0)
            continue
        break
    out = []
    if found:
        out.append(Invocation(command, found, prefixes, assignments))
    if prefixes:
        for skip in range(1, min(FURTHER, len(found) - 1) + 1):
            out.append(Invocation(command, found[skip:], prefixes + found[:skip], assignments))
    return out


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


def moved_by(invocations_of_one):
    """The folders a command moves to, as words; None where it does not say."""
    targets = []
    for invocation in invocations_of_one:
        if invocation.name in MOVES:
            args = [w for w in invocation.words[1:] if not w.shape().startswith("-")]
            targets.append(args[0] if args and invocation.name != "popd" else None)
    return targets


def within(scope, outer):
    return scope[:len(outer)] == outer


def joined(folder, word, home):
    """The path `word` names from `folder`, as far as it is written."""
    path = word.shape()
    for start in ("${HOME}", "$HOME"):
        if path == start or path.startswith(start + "/"):
            path = home + path[len(start):]
            break
    if word.tilde() and (path == "~" or path.startswith("~/")):
        path = home + path[1:]
    return os.path.normpath(os.path.join(folder, path))


class Line:
    """A parsed command line: every command, the ways to read it, and the folder
    it runs in. `cwd` is where the line starts."""

    def __init__(self, text, words, cwd, home):
        self.commands = parse(text)
        self.readings = [invocations(command, words) for command in self.commands]
        self.cwd, self.home = cwd, home
        # (folder, moved) for each command, in order.
        self.places = []
        moves = []
        for command, readings in zip(self.commands, self.readings):
            folder, moved = cwd, False
            here = [target for scope, target in moves if within(command.scope, scope)]
            for invocation in readings[:1]:
                here += options_of(invocation, "env", "-C", "--chdir")
                here += options_of(invocation, "sudo", "-D", "--chdir")
            for target in here:
                moved = True
                if target is not None:
                    folder = joined(folder, target, home)
            self.places.append((folder, moved))
            for target in moved_by(readings):
                moves.append((command.scope, target))

    def path(self, index, word):
        """(the path `word` names at command `index`, whether that is certain)"""
        folder, moved = self.places[index]
        written = word.value() is not None
        absolute = word.shape().startswith("/") or word.tilde()
        return joined(folder, word, self.home), written and (absolute or not moved)
