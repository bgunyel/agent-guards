#!/usr/bin/env python3
"""Install the env guard (AG-282) on this computer. A person runs it.

    install.py --folder ~/source            a trial run: says what would be compared
    install.py --folder ~/source --apply    install, or update what is installed

--folder and --exclude may be repeated. They are for the first install: once
~/.agent-guards/settings.json is there, it is where folders, exclusions and
exceptions are read from and changed.

A trial run changes nothing. No run prints a value.
"""

import argparse
import json
import os
import subprocess
import sys

SOURCE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, SOURCE)
# No compiled file is left behind: a trial run changes nothing.
sys.dont_write_bytecode = True

import envcompare  # noqa: E402
from envcompare import CannotCheck  # noqa: E402

PROGRAMS = ("envcompare.py", "envhook.py")
# Every hook git 2.43 knows (git help githooks).
HOOKS = (
    "applypatch-msg", "pre-applypatch", "post-applypatch", "pre-commit", "pre-merge-commit",
    "prepare-commit-msg", "commit-msg", "post-commit", "pre-rebase", "post-checkout",
    "post-merge", "pre-push", "pre-receive", "update", "proc-receive", "post-receive",
    "post-update", "reference-transaction", "push-to-checkout", "pre-auto-gc", "post-rewrite",
    "sendemail-validate", "fsmonitor-watchman", "p4-changelist", "p4-prepare-changelist",
    "p4-post-changelist", "p4-pre-submit", "post-index-change",
)


def parse_arguments(argv):
    parser = argparse.ArgumentParser(description="Install agent-guards' env guard.")
    parser.add_argument("--apply", action="store_true", help="install; without it, a trial run")
    parser.add_argument("--folder", action="append", default=[], help="a folder whose .env files count")
    parser.add_argument("--exclude", action="append", default=[], help="a path or pattern to leave out")
    return parser.parse_args(argv)


def environment():
    return {k: v for k, v in os.environ.items() if not k.startswith("GIT_DIR") and k != "GIT_WORK_TREE"}


def git_config(cwd, *arguments):
    """(exit status, output) of `git config`."""
    result = subprocess.run(["git", "config"] + list(arguments), cwd=cwd, env=environment(),
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return result.returncode, os.fsdecode(result.stdout.rstrip(b"\n"))


def settings_for(arguments, guard_dir):
    """(the settings as written, the settings as read)"""
    path = os.path.join(guard_dir, envcompare.SETTINGS)
    if os.path.exists(path):
        if arguments.folder or arguments.exclude:
            raise CannotCheck("%s is there: change folders and exclusions in it, "
                              "not with --folder or --exclude" % path)
        return None, envcompare.load_settings(guard_dir)
    if not arguments.folder:
        raise CannotCheck("name the folders whose .env files count, with --folder")
    written = {
        "folders": [os.path.abspath(os.path.expanduser(f)) for f in arguments.folder],
        "exclude": [os.path.expanduser(e) for e in arguments.exclude],
        "except_names": [],
        "except_values": [],
    }
    return written, envcompare.checked_settings(written, path, os.path.dirname(guard_dir))


def python_to_run():
    system = "/usr/bin/python3"
    if os.access(system, os.X_OK):
        probe = subprocess.run([system, "-I", "-c", "import sys; sys.exit(sys.version_info < (3, 8))"],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if probe.returncode == 0:
            return system
    return getattr(sys, "_base_executable", None) or sys.executable


def write_if_changed(path, data, mode, changed):
    try:
        with open(path, "rb") as handle:
            if handle.read() == data and (os.stat(path).st_mode & 0o777) == mode:
                return
    except FileNotFoundError:
        pass
    envcompare.write_atomically(path, data, mode)
    changed.append(path)


def read(name):
    with open(os.path.join(SOURCE, name), "rb") as handle:
        return handle.read()


def install(guard_dir, written, files):
    """Write what is not yet as it should be; returns what was changed."""
    changed = []
    hooks = os.path.join(guard_dir, "hooks")
    os.makedirs(hooks, mode=0o700, exist_ok=True)
    if written is not None:
        data = (json.dumps(written, indent=2) + "\n").encode("utf-8")
        write_if_changed(os.path.join(guard_dir, envcompare.SETTINGS), data, 0o600, changed)
    for name in PROGRAMS:
        write_if_changed(os.path.join(guard_dir, name), read(name), 0o600, changed)
    write_if_changed(os.path.join(guard_dir, "python"),
                     os.fsencode(python_to_run()) + b"\n", 0o600, changed)
    dispatch = read("dispatch.sh")
    for name in HOOKS:
        write_if_changed(os.path.join(hooks, name), dispatch, 0o700, changed)
    if envcompare.save_stored_list(guard_dir, files):
        changed.append(os.path.join(guard_dir, envcompare.STORED_LIST))
    envcompare.remove_if_there(os.path.join(guard_dir, envcompare.FAILED))
    envcompare.remove_if_there(os.path.join(guard_dir, envcompare.RUNNING))
    envcompare.remove_if_there(os.path.join(guard_dir, envcompare.DUE))
    status, value = git_config("/", "--get", "core.hooksPath")
    if status != 0:
        status, _ = git_config("/", "--global", "core.hooksPath", hooks)
        if status != 0:
            raise CannotCheck("core.hooksPath could not be set")
        changed.append("core.hooksPath")
    return changed


# --- what a run finds -------------------------------------------------------

def survey(top, skip=(), follow_links=False):
    """(files with the name of an .env file or an example of one, repositories,
    folders that could not be listed) below `top`, excluding nothing."""
    files, repos, unreadable = [], [], []
    pending, searched = [top], set()
    while pending:
        folder = pending.pop()
        try:
            if follow_links:
                found = os.stat(folder)
                if (found.st_dev, found.st_ino) in searched:
                    continue
                searched.add((found.st_dev, found.st_ino))
            folders, others = envcompare.listing(folder, follow_links, unreadable)
            # .git is a folder, or in a linked work tree a file.
            if any(entry.name == ".git" for entry in folders + others):
                repos.append(folder)
            for entry in folders:
                if entry.name != ".git" and entry.path not in skip:
                    pending.append(entry.path)
            for entry in others:
                named = envcompare.is_env_like(entry.name) or envcompare.NAMED_ALIKE.search(entry.name)
                if entry.name != ".git" and named and not os.path.isdir(entry.path):
                    files.append(entry.path)
        except OSError:
            unreadable.append(folder)
    return sorted(files), sorted(repos), sorted(unreadable)


def own_hooks_paths(repos, hooks):
    """[(repository, its core.hooksPath)] where git would not run this hook."""
    _, computer = git_config("/", "--get", "core.hooksPath")
    found = []
    for repo in repos:
        status, value = git_config(repo, "--get", "core.hooksPath")
        if status == 0:
            if value != computer and value != hooks:
                found.append((repo, value))
        elif status != 1:
            found.append((repo, "could not be asked"))
    return found


def in_tracked_files(values, repos):
    """({setting name: ({kinds of part}, [tracked files that hold one])},
    [repositories whose tracked files could not be listed])"""
    found, unlisted = {}, []
    for repo in repos:
        listed = subprocess.run(["git", "ls-files", "-z"], cwd=repo, env=environment(),
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if listed.returncode != 0:
            unlisted.append(repo)
            continue
        for name in listed.stdout.split(b"\0"):
            path = os.path.join(repo, os.fsdecode(name))
            if not name or os.path.islink(path) or not os.path.isfile(path):
                continue
            try:
                with open(path, "rb") as handle:
                    lines = envcompare.decoded(handle.read()).split("\n")
            except OSError:
                continue
            for _, setting, kind in values.find(lines):
                kinds, paths = found.setdefault(setting, (set(), []))
                kinds.add(kind)
                if path not in paths:
                    paths.append(path)
    return found, unlisted


def section(heading, lines):
    print("%s:" % heading)
    for line in lines or ["none"]:
        print("  %s" % line)


def report(found, guard_dir, settings):
    values = found["values"]

    def shown(text):
        return values.shown(text, envcompare.HIDDEN_PATH)

    print("Trial run: nothing is changed. Run again with --apply to install.")
    print("Settings folder: %s" % guard_dir)
    section("Folders", [shown(f) for f in settings["folders"]])
    section(".env files that would be compared", [shown(f) for f in found["read"]])
    section("Left out", ["%s (%s)" % (shown(f), "cannot be read as an .env file" if f in values.unread
                                      else envcompare.why_left_out(os.path.basename(f)))
                         for f in found["left_out"]])
    section("In the home folder, outside the folders", [shown(f) for f in found["outside"]])

    short = set()
    for name, kind, path in values.short:
        short.add((name, kind))
    empty = set(values.empty)
    section("Too short to compare (under %d characters)" % envcompare.SHORTEST,
            ["%s: %s%s" % (name, kind, ", empty" if (name, kind) in empty else "")
             for name, kind in sorted(short)])

    section("Not compared, under a harmless key or as plain words",
            ["%s: %s (%s)" % entry for entry in sorted(values.left)])

    tracked = []
    for name, (kinds, paths) in sorted(found["tracked"].items()):
        which = "value" if "value" in kinds else ", ".join(sorted(kinds))
        more = " and %d more" % (len(paths) - 1) if len(paths) > 1 else ""
        tracked.append("%s (%s): %s%s" % (name, which, shown(paths[0]), more))
    section("Already in tracked files (except what is public, or it will be refused)", tracked)
    section("Repositories whose tracked files could not be listed",
            [shown(repo) for repo in found["unlisted"]])
    section("Repositories with a core.hooksPath of their own, which this guard does not cover",
            ["%s: %s" % (shown(repo), shown(value)) for repo, value in found["own_hooks"]])
    section("Folders that could not be searched, outside the configured ones",
            [shown(f) for f in found["unsearched"]])
    section("Cannot be checked, so --apply would refuse", [shown(p) for p in found["problems"]])


def look_around(settings, home, guard_dir):
    """What both a trial run and an install need to know."""
    hooks = os.path.join(guard_dir, "hooks")
    files, problems = envcompare.search_folders(settings)
    values, _, unread = envcompare.read_files(files, settings)
    problems = problems + unread

    named, repos = [], []
    for folder in settings["folders"]:
        inside, below, _ = survey(folder, skip={guard_dir}, follow_links=True)
        named.extend(inside)
        repos.extend(below)
    skip = set(settings["folders"]) | {guard_dir}
    outside, home_repos, unsearched = survey(home, skip=skip)

    status, computer = git_config("/", "--get", "core.hooksPath")
    if status == 0 and computer != hooks:
        problems.append("core.hooksPath is already set to %s, and is left alone" % computer)
    elif status not in (0, 1):
        problems.append("the computer-wide git configuration cannot be read")

    return {
        "files": files,
        "read": sorted(set(files) - set(values.unread)),
        "values": values,
        "problems": problems,
        "left_out": sorted(set(named) - set(files) | set(values.unread)),
        "outside": [f for f in outside if envcompare.is_env_name(os.path.basename(f))],
        "unsearched": unsearched,
        "repos": sorted(set(repos)),
        "own_hooks": own_hooks_paths(sorted(set(repos) | set(home_repos)), hooks),
    }


def run(argv):
    arguments = parse_arguments(argv)
    home = os.path.expanduser("~")
    guard_dir = os.path.join(home, ".agent-guards")
    written, settings = settings_for(arguments, guard_dir)
    found = look_around(settings, home, guard_dir)
    values = found["values"]

    if not arguments.apply:
        found["tracked"], found["unlisted"] = in_tracked_files(values, found["repos"])
        report(found, guard_dir, settings)
        return 0
    if found["problems"]:
        raise CannotCheck(*[values.shown(p, "a reason whose path holds a value") for p in found["problems"]])
    changed = install(guard_dir, written, found["files"])
    if changed:
        print("Installed in %s: %d .env files are compared." % (guard_dir, len(found["read"])))
    else:
        print("Nothing changed: %s is up to date." % guard_dir)
    if not found["own_hooks"]:
        print("Every repository found is covered: none sets a core.hooksPath of its own.")
    for repo, value in found["own_hooks"]:
        print("NOT covered: %s sets its own core.hooksPath (%s)."
              % (values.shown(repo, envcompare.HIDDEN_PATH), values.shown(value, envcompare.HIDDEN_PATH)))
    return 0


def main(argv):
    try:
        envcompare.print_any_path()
        return run(argv)
    except CannotCheck as error:
        for reason in error.reasons:
            print("env guard installer: not installed: %s" % reason, file=sys.stderr)
        return 1
    except BaseException as error:
        print("env guard installer: not installed: unexpected %s" % type(error).__name__, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
