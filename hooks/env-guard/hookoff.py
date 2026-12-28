#!/usr/bin/env python3
"""The git hook of AG-282 is not switched off or changed from an agent's session
(AG-284).

    hookoff.py --control RE --options WORDS --operands WORDS
                [--wrapped-carries 1 --wrapper RE]

no-git-hook-off.sh runs it with the Bash tool call on standard input. Exit 0,
permit; exit 2, refuse. It refuses:

  * skipping the hook: --no-verify on git commit, merge, am and push, and -n on
    git commit and am
  * changing core.hooksPath: on git's command line, through `git config`, and
    through the environment
  * changing the env guard's settings folder, ~/.agent-guards, and running its
    installer

A command handed to a shell as text -- `bash -c`, `eval`, a here-document -- is
read as one of these too.

Nothing here prints any part of the command.
"""

import fnmatch
import json
import os
import re
import signal
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

import shellread  # noqa: E402

GUARD = "no-git-hook-off.sh"
# Seconds, under the 5 s hooks.json registers: a hook killed there permits.
LIMIT = 3
FOLDER = ".agent-guards"
KEY = "core.hookspath"

SKIPS = ("It skips the git hook that keeps .env values out of commits and pushes. Run it without.")
CHANGES = ("It changes core.hooksPath, which switches off the git hook that keeps .env values out "
           "of commits and pushes. Reading it is permitted, and so is setting any other key; a "
           "person changes this one from their own terminal.")
FOLDER_REFUSAL = ("It changes the settings folder of the env guard, ~/.agent-guards, which holds its "
                  "exceptions and its installed git hook. A person does that from their own terminal.")
WRAPPED = ("a shell wrapper on a line that would switch off or change the env guard's git hook. "
           "Nothing can be read out of a quoted payload; run it unwrapped.")
UNWRITTEN_ARGUMENT = ("An argument of this git command is not written, and could be --no-verify or "
                      "-n. Quote it, as \"$branch\", or write it out.")
INSTALLER = ("It runs the env guard's installer. A person runs that from their own terminal.")

# The git commands that commit or push, so that hiding the user's configuration
# from one hides core.hooksPath.
COMMITS = frozenset(("am", "cherry-pick", "commit", "merge", "pull", "push", "rebase", "revert"))
HIDERS = ("HOME", "XDG_CONFIG_HOME", "GIT_CONFIG_GLOBAL")
# env's options that empty the environment, and that unset from it, in a cluster.
EMPTIES = re.compile(r"-\Z|-[v0]*i|--ignore-environment\Z")
UNSETS = re.compile(r"-[v0]+u")
# The shortest beginning of --no-verify git takes on each command (git 2.43:
# beside it commit and push have --no-verbose, merge has
# --no-verify-signatures, and am has neither).
NO_VERIFY = {"commit": len("no-veri"), "merge": len("no-verify"), "am": len("no-v"),
             "push": len("no-veri")}
# Short options of each that take the rest of their word, or the next one.
VALUED = {"commit": "mFcCt", "merge": "mFsX", "am": "Cp", "push": "o"}
# ... and those that take only the rest of their word.
ATTACHED = {"commit": "uS", "merge": "S", "am": "S", "push": ""}
NO_VERIFY_SHORT = ("commit", "am")
# Long options whose value can be the next word.
LONG_VALUED = {
    "commit": ("author", "cleanup", "date", "file", "fixup", "message", "pathspec-from-file",
               "reedit-message", "reuse-message", "squash", "template", "trailer"),
    "merge": ("cleanup", "file", "into-name", "message", "strategy", "strategy-option"),
    "am": ("directory", "exclude", "include", "patch-format", "quoted-cr", "resolvemsg",
           "whitespace"),
    "push": ("exec", "push-option", "receive-pack", "repo"),
}
GLOBAL_VALUED = ("-C", "--git-dir", "--work-tree", "--namespace", "--exec-path", "--attr-source")

# Short options of `git clone` that take the rest of their word, or the next one.
CLONE_VALUED = "bjou"
CONFIG_OPTIONS = (
    "add", "all", "append", "blob", "bool", "bool-or-int", "bool-or-str", "comment", "default",
    "edit", "expiry-date", "file", "fixed-value", "get", "get-all", "get-color", "get-colorbool",
    "get-regexp", "get-urlmatch", "global", "includes", "int", "list", "local", "name-only",
    "null", "path", "regexp", "remove-section", "rename-section", "replace-all", "show-origin",
    "show-scope", "system", "type", "unset", "unset-all", "url", "value", "worktree")
CONFIG_VALUED = ("blob", "comment", "default", "file", "type", "url", "value")
CONFIG_READS = frozenset(("get", "get-all", "get-color", "get-colorbool", "get-regexp",
                          "get-urlmatch", "list"))
CONFIG_WRITES = frozenset(("add", "replace-all", "set", "unset", "unset-all"))
CONFIG_SECTIONS = frozenset(("remove-section", "rename-section"))
CONFIG_SUBCOMMANDS = ("edit", "get", "list", "remove-section", "rename-section", "set", "unset")

PYTHON = re.compile(r"(python|pypy)(\d(\.\d+)?)?\Z")
RUNNERS = ("hatch", "pdm", "pipenv", "poetry", "rye", "uv", "uvx")
# The options of `uv run` and its like that take the next word.
RUNNER_VALUED = ("--directory", "--env-file", "--extra", "--group", "--only-group", "--package",
                 "--project", "--python", "--with", "--with-requirements", "-p")


def long_option(name, known):
    """The option `name` is a beginning of, as git takes it."""
    if name in known:
        return name
    found = [full for full in known if full.startswith(name)]
    return found[0] if len(found) == 1 else None


def no_verify(sub, args):
    """Whether this git command skips the hook."""
    skip = False
    for word in args:
        lead, shape = word.lead(), word.shape()
        if skip:
            skip = False
            continue
        if shape == "--":
            return False
        if lead.startswith("--"):
            name, equals, _ = lead[2:].partition("=")
            if len(name) >= NO_VERIFY[sub] and "no-verify".startswith(name):
                return True
            skip = not equals and len(name) > 2 and any(o.startswith(name) for o in LONG_VALUED[sub])
        elif lead.startswith("-") and len(shape) > 1:
            for index, letter in enumerate(lead[1:], 1):
                if letter == "n" and sub in NO_VERIFY_SHORT:
                    return True
                if letter in VALUED[sub]:
                    skip = index == len(shape) - 1
                    break
                if letter in ATTACHED[sub]:
                    break
    return False


def argument_unwritten(sub, args):
    """Whether this git command has an argument that can be any number of words,
    an option among them."""
    skip = False
    for word in args:
        lead, shape = word.lead(), word.shape()
        if word.spreads():
            return True
        if skip:
            skip = False
        elif shape == "--":
            return False
        elif word.splits() and all(part.value() is None for part in word.parts):
            return True
        elif lead.startswith("--"):
            name, equals, _ = lead[2:].partition("=")
            skip = not equals and len(name) > 2 and any(o.startswith(name) for o in LONG_VALUED[sub])
        elif lead.startswith("-") and len(shape) > 1:
            for index, letter in enumerate(lead[1:], 1):
                if letter in VALUED[sub]:
                    skip = index == len(shape) - 1
                    break
                if letter in ATTACHED[sub]:
                    break
    return False


# `$name`, `${name}`, and `${name:?}` and its like, which give the value too.
VARIABLE = r"\$\{([A-Za-z_][A-Za-z0-9_]*)(?::?[?=-][^}]*)?\}|\$([A-Za-z_][A-Za-z0-9_]*)"


def resolved(word, values):
    """The word with each variable the line assigns replaced by what it assigns."""
    parts = []
    for part in word.parts:
        match = re.match(r"(?:%s)\Z" % VARIABLE, part.text) if part.kind == "variable" else None
        value = values.get(match.group(1) or match.group(2)) if match else None
        parts.extend(value.parts if value else [part])
    return shellread.Word(parts)


def spelled(path, values):
    """The path with each variable the line assigns written out."""
    def written(match):
        value = values.get(match.group(1) or match.group(2))
        return value.shape() if value else match.group(0)
    return re.sub(VARIABLE, written, path)


def assigned_readings(readings, values):
    """Each reading again with its variables replaced, where that changes it: as
    the words bash would cut an unquoted value into."""
    found = []
    for invocation in readings:
        words = []
        for word in invocation.words:
            given = resolved(word, values)
            if word.splits() and re.search(r"\s", given.shape()):
                words += shellread.split_words(given.shape())
            else:
                words.append(given)
        if words and [w.shape() for w in words] != [w.shape() for w in invocation.words]:
            found.append(shellread.Invocation(invocation.command, words, invocation.prefixes,
                                              invocation.assignments))
    return found


def names_the_key(word):
    """Whether a configuration key is core.hooksPath, or cannot be read."""
    value = word.value()
    return value is None or value.lower() == KEY


def assigns_the_key(word):
    """`key=value` on git's command line: whether it sets core.hooksPath."""
    key, equals, _ = word.lead().partition("=")
    if equals:
        return key.lower() == KEY
    return names_the_key(word)


def config_changes(args):
    """Why `git config` with these arguments is refused, or None."""
    actions, positionals, skip = set(), [], False
    for word in args:
        lead, shape = word.lead(), word.shape()
        if skip:
            skip = False
        elif lead.startswith("--") and shape != "--":
            name, equals, _ = lead[2:].partition("=")
            full = long_option(name, CONFIG_OPTIONS)
            if full in CONFIG_VALUED:
                skip = not equals
            elif full:
                actions.add(full)
        elif lead.startswith("-") and len(shape) > 1:
            for index, letter in enumerate(shape[1:], 1):
                if letter in "ft":
                    skip = index == len(shape) - 1
                    break
                actions.add({"e": "edit", "l": "list"}.get(letter, letter))
        elif shape != "--":
            positionals.append(word)
    if positionals and positionals[0].value() in CONFIG_SUBCOMMANDS:
        actions.add(positionals.pop(0).value())
    if "edit" in actions:
        return ("git config --edit can change any key, core.hooksPath among them. Set the key you "
                "mean with `git config <key> <value>`.")
    if actions & CONFIG_SECTIONS:
        if any(w.value() is None or w.value().lower() == "core" for w in positionals):
            return CHANGES
        return None
    if actions & CONFIG_READS:
        return None
    writes = actions & CONFIG_WRITES or len(positionals) > 1
    return CHANGES if writes and positionals and names_the_key(positionals[0]) else None


def git_command(invocation):
    """(the subcommand or None, its arguments, why git's own options are refused)"""
    args = invocation.words[1:]
    if invocation.name.startswith("git-"):
        return invocation.name[4:], args, None
    at, refused = 0, None
    while at < len(args):
        word = args[at]
        shape = word.shape()
        if not shape.startswith("-"):
            return word.value(), args[at + 1:], refused
        at += 1
        if shape in ("-c", "--config-env") and at < len(args):
            refused = refused or (CHANGES if assigns_the_key(args[at]) else None)
            at += 1
        elif shape.startswith("--config-env="):
            refused = refused or (CHANGES if assigns_the_key(word.after(len("--config-env="))) else None)
        elif shape in GLOBAL_VALUED:
            at += 1
    return None, [], refused


def clone_sets_the_key(args):
    """Whether these arguments of `git clone` give the new repository a
    core.hooksPath, which it keeps."""
    for at, word in enumerate(args):
        lead, shape = word.lead(), word.shape()
        following = args[at + 1] if at + 1 < len(args) else None
        value = None
        if shape == "--":
            return False
        if lead.startswith("--"):
            name, equals, _ = lead[2:].partition("=")
            if len(name) > 1 and "config".startswith(name):
                value = word.after(len(name) + 3) if equals else following
        elif lead.startswith("-"):
            for index, letter in enumerate(lead[1:], 1):
                if letter == "c":
                    value = word.after(index + 1) if index + 1 < len(shape) else following
                    break
                if letter in CLONE_VALUED:
                    break
        if value is not None and assigns_the_key(value):
            return True
    return False


def gh_clone_sets_the_key(args):
    """`gh repo clone` and its like hand git clone what follows `--`."""
    shapes = [w.shape() for w in args]
    if "--" not in shapes:
        return False
    at = shapes.index("--")
    return bool({"clone", "fork"} & set(shapes[:at])) and clone_sets_the_key(args[at + 1:])


def environment_of(invocation):
    """The variables that hide the user's configuration, as this command sets or
    unsets them for itself."""
    hidden = [name for name, _ in invocation.command.assignments + invocation.assignments
              if name in HIDERS]
    wrapper = any(shellread.basename(w) == "env" for w in invocation.prefixes)
    if wrapper:
        if any(EMPTIES.match(w.shape()) for w in invocation.prefixes):
            hidden.append("HOME")
        hidden += [w.value() for w in shellread.options_of(invocation, "env", "-u", "--unset")
                   if w is not None and w.value() in HIDERS]
        # -u in a cluster: `-vu HOME`, `-vuHOME`.
        for at, word in enumerate(invocation.prefixes):
            clustered = UNSETS.match(word.shape())
            if not clustered:
                continue
            name = word.shape()[clustered.end():]
            if not name and at + 1 < len(invocation.prefixes):
                name = invocation.prefixes[at + 1].shape()
            if name in HIDERS:
                hidden.append(name)
    return hidden


def config_variables(name, value):
    """Whether this assignment gives git core.hooksPath through the environment."""
    if name.startswith("GIT_CONFIG_KEY_"):
        return names_the_key(value)
    if name == "GIT_CONFIG_PARAMETERS":
        return value.value() is None or KEY in value.value().lower()
    return False


def shell_assignments(invocation, command):
    """(name, value word) of the variables a command sets for those after it."""
    if not command.words:
        return list(command.assignments)
    if invocation is None:
        return []
    args = invocation.words[1:]
    if invocation.name in ("declare", "export", "readonly", "typeset"):
        found = []
        for word in args:
            match = shellread.ASSIGNMENT.match(word.lead())
            if match:
                found.append((match.group(1), word.after(match.end())))
        return found
    if invocation.name == "unset":
        return [(w.value(), shellread.Word()) for w in args if w.value() in HIDERS]
    return []


def names_folder(part, parent, home):
    """Whether a part of a path is the settings folder, or a pattern bash can
    expand to it: one that begins with `.`, and that shows it means this folder
    or stands in the home folder, where the folder is."""
    if part == FOLDER:
        return True
    if not part.startswith(".") or not fnmatch.fnmatchcase(FOLDER, part):
        return False
    return re.split(r"[*?\[]", part)[0].startswith(".ag") or parent == os.path.normpath(home)


def in_folder(line, at, word, values):
    parts = spelled(line.path(at, word.globbed())[0], values).split("/")
    return any(names_folder(part, "/".join(parts[:i]), line.home) for i, part in enumerate(parts))


def changes_folder(line, at, invocation, values):
    """The commands the append-only rule refuses on a protected file, on the
    settings folder."""
    args = invocation.words[1:]
    if invocation.name not in ("cp", "mv", "rm", "tee", "truncate", "sed", "perl"):
        return False
    if invocation.name in ("sed", "perl") and not any(
            re.match(r"-[A-Za-z0-9]*i|--in-place", a.shape()) for a in args):
        return False
    return any(in_folder(line, at, a, values) for a in args)


def program_of(words, valued):
    """(the program or script the words name, the words after it), past options.
    None for one given as a module or as text: that runs no file named here."""
    at = 0
    while at < len(words):
        shape = words[at].shape()
        if shape.startswith(("-c", "-m")):
            break
        if not shape.startswith("-") or shape == "-":
            return words[at], words[at + 1:]
        at += 2 if shape in valued else 1
    return None, []


def runs_installer(line, at, invocation, values):
    """Whether this runs env-guard/install.py. Naming it, to read or lint it,
    does not."""
    def installer(word):
        return word is not None and spelled(line.path(at, word)[0], values).endswith(
            "/env-guard/install.py")

    program, rest = invocation.words[0], invocation.words[1:]
    if invocation.name in RUNNERS:
        if rest and rest[0].value() == "run":
            rest = rest[1:]
        program, rest = program_of(rest, RUNNER_VALUED)
    if installer(program):
        return True
    if program is not None and PYTHON.match(shellread.basename(program)):
        return installer(program_of(rest, ("-W", "-X"))[0])
    return False


def problems(line, depth=0, hidden=()):
    """Why the line is refused. `hidden` are the variables that hide the user's
    configuration where the line is a shell's."""
    found, assigned = [], [((), name) for name in hidden]
    # What the line has assigned so far, for a path held in a variable.
    values = {}
    for at, command in enumerate(line.commands):
        readings = line.readings[at]
        readings = readings + assigned_readings(readings, values)
        for redirect in command.redirects:
            target = redirect.writes()
            if target is not None and redirect.op not in (">>", "&>>") \
                    and in_folder(line, at, target, values):
                found.append(FOLDER_REFUSAL)
        for invocation in readings:
            for name, value in command.assignments + invocation.assignments:
                if config_variables(name, value):
                    found.append(CHANGES)
            if changes_folder(line, at, invocation, values):
                found.append(FOLDER_REFUSAL)
            if runs_installer(line, at, invocation, values):
                found.append(INSTALLER)
            earlier = [name for scope, name in assigned if shellread.within(command.scope, scope)]
            for text in shellread.payloads(invocation) if depth < shellread.WRAPPED else ():
                try:
                    inner = shellread.Line(text, line.words, line.places[at][0], line.home)
                except shellread.Unreadable:
                    continue
                found += problems(inner, depth + 1, environment_of(invocation) + earlier)
            if invocation.name == "gh" and gh_clone_sets_the_key(invocation.words[1:]):
                found.append(CHANGES)
            if invocation.name != "git" and not invocation.name.startswith("git-"):
                continue
            sub, args, refused = git_command(invocation)
            if refused:
                found.append(refused)
            if sub in NO_VERIFY and no_verify(sub, args):
                found.append(SKIPS)
            if sub in NO_VERIFY and argument_unwritten(sub, args):
                found.append(UNWRITTEN_ARGUMENT)
            if sub == "clone" and clone_sets_the_key(args):
                found.append(CHANGES)
            if sub == "config":
                refused = config_changes(args)
                if refused:
                    found.append(refused)
            if sub in COMMITS:
                if environment_of(invocation) or earlier:
                    found.append("It sets HOME, XDG_CONFIG_HOME or GIT_CONFIG_GLOBAL for a git "
                                 "command that commits or pushes, which can hide core.hooksPath and "
                                 "with it the git hook. Run it with your own environment.")
        for name, value in shell_assignments(readings[0] if readings else None, command):
            if config_variables(name, value):
                found.append(CHANGES)
            if name in HIDERS:
                assigned.append((command.scope, name))
            values[name] = resolved(value, values)
    return list(dict.fromkeys(found))


def out_of_time(number, frame):
    raise TimeoutError()


def main(argv):
    try:
        signal.signal(signal.SIGALRM, out_of_time)
        signal.alarm(LIMIT)
        arguments = dict(zip(argv[::2], argv[1::2]))
        carried = "--wrapped-carries" in arguments
        payload = json.load(sys.stdin.buffer)
        command = payload["tool_input"]["command"]
        cwd = payload.get("cwd")
        if not isinstance(cwd, str) or not os.path.isabs(cwd):
            cwd = os.getcwd()
        words = shellread.Words(arguments["--control"], arguments["--options"], arguments["--operands"])
        try:
            line = shellread.Line(command, words, cwd, os.environ.get("HOME", ""))
        except shellread.Unreadable as error:
            print("Blocked: %s: the command could not be read: %s." % (GUARD, error), file=sys.stderr)
            return 2
        found = problems(line)
        # The expression on the raw line is the backstop for what the reader
        # does not know it has missed.
        if carried and shellread.wrapper_runs(command, line, arguments["--wrapper"]):
            found.append(WRAPPED)
        for reason in found:
            print("Blocked: %s: %s" % (GUARD, reason), file=sys.stderr)
        return 2 if found else 0
    except TimeoutError:
        print("Blocked: %s: the check did not finish within %d s. Refusing rather than permitting."
              % (GUARD, LIMIT), file=sys.stderr)
        return 2
    except BaseException as error:
        print("Blocked: %s could not check this command: unexpected %s. Refusing rather than permitting."
              % (GUARD, type(error).__name__), file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
