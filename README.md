# agent-guards

Guards for coding agents in [Claude Code](https://code.claude.com/docs), as a
plugin. They refuse the repository operations an agent should leave to a
person — committing to `main`, pushing, deciding a pull request — and the
edits that would rewrite a folder kept as history. Each refusal says what was
refused and what is allowed instead.

They read the command, not a pattern of it. A permission rule matches text;
these guards parse the shell an agent writes — wrappers such as `sudo`,
`timeout`, `env` and `bash -c`, `git -C` and other global options, quoting,
heredocs, command substitution — so `bash -c "git push origin main"` is
judged as the push it is. Where a guard cannot judge a call, it refuses it.

## What it guards

Before every Bash call:

| Hook | Refuses | Allows |
|---|---|---|
| `no-commit-to-main.sh` | A commit on `main`; a push that lands on `main`; `commit`, `merge`, `cherry-pick`, `revert`, `rebase` and `am` on a `dev-NN` branch | Commits on worktree branches; on `dev-NN`, `git pull`, and `--continue`, `--abort`, `--skip` or `--quit` of an operation |
| `no-git-push.sh` | `git push`, except from a linked worktree pushing its own worktree branch; `claude plugin tag --push`, which pushes a release tag | `git push origin <that branch>` from that worktree; `claude plugin tag` without `--push` |
| `no-pr-decisions.sh` | Merging, approving, requesting changes on, closing or reopening a pull request; writes to a release | Opening a pull request, commenting on it, editing it |
| `no-work-on-stale-branch.sh` | A commit on a worktree branch whose work is over | Catching the branch up, or a new worktree |
| `append-only-docs.sh` | `rm`, `mv`, `cp`, `sed -i`, `>` and the like on an existing file in a protected folder | Writing a new file; appending with `>>` |
| `pytest-via-uv-group.sh` | `pytest` outside the repository's test dependency group | `uv run --group <test group> pytest …` |
| `alembic-via-uv-group.sh` | `alembic` outside the repository's migrations group | `uv run --group <migrations group> alembic …` |
| `no-env-value-in-gh.sh` | A `gh` write whose title or text holds any part of an `.env` value, or cannot be read | Reads, `gh secret set`, setting names, excepted values; everything on a computer where the env guard was never installed |
| `no-git-hook-off.sh` | Skipping or switching off the env guard's git hook: `--no-verify`, `git commit -n`, changing `core.hooksPath` or `~/.agent-guards`, running the installer | Reading the configuration, setting other keys, `-n` where it means something else |

Before every Edit and Write: `append-only-docs-edit.sh` refuses changing an
existing file in a protected folder; a new file is allowed.
`no-git-hook-off-edit.sh` refuses changing a git config file or a file in
`~/.agent-guards`.

The last three keep `.env` values on the computer; they are described under
[In an agent's session](#in-an-agents-session). The two that read Bash commands
need Python 3.8 or later.

At the start of every session: `report-stale-branches.sh` reports branches and
worktrees whose work is over and, to a session standing in the main checkout,
names the command that makes a worktree. It changes nothing.

Two skills come with it: `branch-hygiene` (what is stale, and the procedures
for rotating the dev branch and sweeping merged worktree branches) and
`housekeeping` (prints those procedures' commands, filled in for the
repository, and runs none of them).

The rules an agent works under are written out in
[docs/agent-rules.md](docs/agent-rules.md): what it may push and decide, where
a worktree branch starts, the working policy, of which the guards enforce one
part, refusing the commands that commit on `dev-NN`, and what they deliberately
leave open. A repository's own `CLAUDE.md` can point
there instead of restating them.

## Keep `.env` values out of commits and pushes

A second guard is installed once per computer, not per repository, because it
is a git hook: it covers commits and pushes made by a person or an agent, in
every repository and work tree. It refuses one whose added lines, new paths or
message hold any part of a value from an `.env` file in the folders you name,
or in the repository you are committing to. The refusal names the file, the line
and the setting, never the value. Where the text before an `=` may itself be a
secret (it looks generated, or it is in a comment and not written as environment
names are), the `.env` file and line are named instead.

It is for values only the `.env` file says are yours, such as a server name, a
project id or a user name, which no secret scanner recognises.

### Install it

From a clone of agent-guards, naming the folders that hold your repositories:

```bash
# a trial run: changes nothing
python3 hooks/env-guard/install.py --folder ~/source --exclude '*/node_modules' --exclude '*/.venv'
# install
python3 hooks/env-guard/install.py --folder ~/source --exclude '*/node_modules' --exclude '*/.venv' --apply
```

The two exclusions are there for time: the repository you commit to is searched
at every check, and installed packages are most of the files in many of them.
Nothing is excluded unless you name it.

`--folder` and `--exclude` (a path or a pattern) may be repeated. Run the trial
first: it lists
the `.env` files it found, those left out, those in your home folder outside the
folders, the settings too short to compare, the settings whose values are already
in tracked files, and the repositories it will not cover.

Everything lives in `~/.agent-guards/`: the settings, the installed programs and
the stored list of `.env` paths. The installer sets the computer-wide
`core.hooksPath` to `~/.agent-guards/hooks`, and refuses if that is already set
to something else. Every repository's own `.git/hooks` still run, after the
check. After an update of agent-guards, run `install.py --apply` again.

### Settings and exceptions

`~/.agent-guards/settings.json`:

```json
{
  "folders": ["~/source"],
  "exclude": ["*/node_modules", "*/.venv"],
  "except_names": ["LOG_LEVEL"],
  "except_values": ["true", "false", "localhost", "5432"]
}
```

`except_names` leaves out a setting and all its parts, `except_values` leaves out
a value wherever it comes from. Neither list has anything in it until you write
it. The trial run shows what to put there. Setting names always pass.

Expect to fill them: `localhost`, `postgres` and `admin` out of a local database
address are values like any other, and so is the first label of every server
name, `accounts` of `accounts.google.com` among them.

### What is compared

Every value of every file named as an `.env` file is: `.env` itself, and `.env`
with something before it, after it or both (`prod.env`, `.env.local`,
`.env_admin`, `prod.env.bak`), commented-out settings included, and the copies an
editor keeps (`name~`, `#name#`). A file written as a JSON object is read as one.
Links to folders are followed, in your folders and in the repository committed
to; what is reached only through a link that leaves the work tree, and cannot be
read, is named in a notice and refuses nothing. Not read: an example file (`.env.example`, `prod.env_example` and the like),
an editor's swap, undo and lock files, encrypted ones (`.gpg`, `.asc`, `.age`,
`.enc`), and a program or a document under a name other than `.env`, `.env.NAME`
or `NAME.env` (`.env-cmdrc.js`, `process.env.d.ts`). The trial run lists what it
leaves out, and names such as `.envrc` that begin like these and are none.

`.env`, `.env.NAME` and `NAME.env` are the names that must be readable. A file
under any other of these names that cannot be read as an `.env` file is left out
and listed, not refused, and a setting name from it, like a key of a JSON file,
passes only when written as environment names are.

A value is compared as written and as a tool would read it: with `\n` and other
escapes read, without the backslashes a shell takes away, percent-decoded, and
with `$$` as `$`. So a private key written on one line is found on its real
lines.

Where a comment stands in place of a value (`KEY= # …`), its words are no value;
an address or a `name=value` pair in it is read. Of a web address with no user in
it, a link to documentation as a rule, only the query is.

Each value is compared whole, and so is each part it holds: in an address, a
URL, a list, `key=value` pairs or JSON, the server name, its first label, project
id, user, password, and what stands under each key or in each item. Where tools
would cut a value differently, every cut is compared.

The rule under a key is that the value is compared. Left out are only:

- what stands under a harmless key, such as `sslmode`, `application_name`,
  `database`, `port` or `region`;
- plain words and small numbers, such as `require`, `verify-full` or `ReadOnly`,
  unless the key names a secret or an identity (`password`, `token`, `key`,
  `user`, `id`, `host` and the like), or the setting's name says it holds several
  secrets (ending in `KEYS`, `TOKENS`, `SECRETS`, `PASSWORDS` or `CREDENTIALS`).

A project, a tenant, an organization and a passphrase count as identities and
secrets. A key that is not written as a field's name, such as a server name or
an e-mail address, is compared like a value. Also compared on their own: the
token behind `Bearer`, `Basic` and the like, the halves of `name:secret` under a
name that says users, keys or passwords, and the default in
`${NAME:-default}`.

The trial run lists what is left out. Also not compared: the other labels of a
server name that name a region or a service, a module path or class name under
a name ending in `MODULE`, `_APPLICATION`, `CLASS` or `CLASS_NAME`, the tag of
an image under a name ending in `IMAGE`, the `BEGIN` and `END` lines of a key,
and `${NAME}` or `$NAME` outside single quotes.

A value or part of 8 or more characters is found anywhere; of 4 to 7, only as a
whole word; under 4, not at all. It is found also where the text spells it
otherwise: percent-encoded, with backslash escapes, as HTML entities, with `$$`
for `$`, or in base64, as a Kubernetes `Secret` holds it.

It refuses when it cannot check: an `.env` file that cannot be read or parsed, a
configured folder or a folder inside one that cannot be searched, broken
settings, a missing program, a stored list it cannot refresh.

### Switch it off

A person turns it off for the whole computer with
`git config --global --unset core.hooksPath`, and removes it by deleting
`~/.agent-guards` as well. `git commit --no-verify` skips the commit check for
one commit (the push still checks it), and `git push --no-verify` skips the push
check. In an agent's session with the plugin, each of these is refused.

### In an agent's session

The plugin closes the two ways around the git hook that an agent has.

**Text sent with `gh`** does not pass through git. `no-env-value-in-gh.sh`
compares the title and text of every pull request, issue, comment, review and
release a `gh` command writes, closing comments and `gh api` writes included,
discussions, issue artifacts and `gh agent-task create` too, and the files those
name, with the same comparison program. The `.env` files that count are those of
the configured folders, and of the repository the command starts in and of each
one it moves to (a folder in no repository has none of its own compared); text sent after a `cd` whose target cannot be told is refused. A quoted
here-document is read as the text it sends. What it cannot read it refuses: a
variable, the output of a command, piped input, an editor, a missing file, a
relative path after `cd`, and a file the same command writes, or may write
because the target is a variable or a pattern. It also refuses an argument that
could carry an option of its own, such as `"${args[@]}"`; quote a number held in
a variable. The file's path has to be written out, not held in a variable. Where the git hook was never
installed it permits, and the session-start report says so; where the hook is
installed and its settings are missing, it refuses. It stops itself after 20
seconds and refuses, under the 30 the plugin registers.

**Switching the hook off.** `no-git-hook-off.sh` and
`no-git-hook-off-edit.sh` refuse `--no-verify` on `commit`, `merge`, `am` and
`push`, `git commit -n` and `git am -n`, every change to `core.hooksPath`
(`git -c`, `git config`, the environment), an edit of a git config file, a
change to `~/.agent-guards` through `Edit`, `Write`, `rm`, `mv`, `cp`,
`truncate`, `tee`, `sed -i`, `perl -i` or a `>` redirect, and running the
installer. It also refuses `git clone -c core.hooksPath=…`, which the new
repository keeps. This applies whether or
not the computer is set up. A person does these from their own terminal.

Only an agent's `gh` in a session with the plugin is covered: not text typed on
github.com, not `curl`, not another tool that writes to GitHub. Also not
covered: gists, the descriptions of repositories and labels, the title and
readme of a project, repository variables, the inputs of `gh workflow run`, the
contents of a release asset (`gh release upload v1 .env` passes), `git pull
--no-verify`, any other command on the settings folder (`>>`, `chmod`, `ln`,
`find -delete`, `dd`), a shell command that rewrites a git config file by hand,
a setting that makes git read further config (`include.path`), a git alias
(`git ci -n` where `ci` is `commit`, or `git config alias.ci 'commit -n'`), a
wrapper that changes the environment itself (`sudo -i`, `sudo -H`, `su`), a
command handed on by `trap` or `su -c` or piped into a shell (`echo … | bash`),
`find` on the settings folder with `-exec` or `-delete`, and a program that
writes the sent file without the command naming it.

Nor are these seen:

- A program in front of the command that the guards do not know as a wrapper:
  `exec gh …`, `uv run gh …`, `watch git commit -n`. (The installer behind
  `uv run` is still seen.)
- A `gh` alias: `gh alias set c 'issue comment'`, then `gh c 5 --body …`.
- A variable, except as follows. The guard on the git hook follows one the
  command assigns outright, not one set by `local`, `for` or `read`. The `gh`
  guard does not follow one to the command, so `GH=gh; $GH issue comment 5
  --body …` passes it.

### Its limits

- Text typed on github.com is outside the check.
- A repository that sets its own `core.hooksPath`, as some hook managers do, is
  not covered. The installer lists them.
- Cherry-pick, revert, rebase, `am`, and a commit made with `--no-verify` are
  checked only at the push.
- A new `.env` file in another repository counts only after the next refresh of
  the stored list, which a check starts and does not wait for. Those of the
  repository you commit to always count.
- A new branch or tag pushed to a URL rather than a remote's name, or to a
  remote whose push address is not its fetch address, has no record of what is
  already there, so the whole history behind it is checked.
- After you change a remote's URL, what was fetched from the old one still counts
  as there until you fetch from the new one with `--prune`.
- A tool that installs a git hook asks git where hooks go and is told
  `~/.agent-guards/hooks`. Do not let it write there: put its hook in the
  repository's own `.git/hooks`. With git LFS, run `git lfs update --manual` and
  add the hooks it prints there.
- A value inside a compressed file is not seen, nor one spelled in hex or any
  way not named above, or split across lines of base64.
- A repository's own `pre-commit` runs after the check, so a value it stages is
  committed; the push check catches it.
- A server name is compared only as part of the whole value when it stands
  beside a word that is none (`db.example.invalid prod`), or when it ends as a
  file does (`status.example.sh`).
- A key on its own that ends in `=` and is 32 characters or fewer, with its
  digits together, is read as a setting of that name, and is not compared.
- A secret that is a segment of an address's path, as in a webhook URL, is
  compared only as part of the whole address.
- An all-capitals word written before an `=` in a comment is taken for a
  setting's name, and passes.
- A repository whose git folder is elsewhere (`--separate-git-dir`) does not
  record its main work tree: committing from a linked work tree of it does not
  look that tree up afresh.
- A shallow clone does not know the parents of its oldest commit, so a push that
  includes that commit is compared as if it added everything in it.
- It does not search the history a remote already has.

It needs Python 3.8 or later and git. The repository being committed to is
searched for `.env` files at every check, so in a very large work tree exclude
what never holds one.

## The branch model it assumes

`main` changes only through pull requests. Work goes on `dev-01`, `dev-02`, …,
one active at a time, each merged into `main` by pull request; agents work on
worktree branches off the active `dev-NN`. This model is not configurable yet.

## Install

From the repository's top folder, run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/bgunyel/agent-guards/agent-guards--v0.2.2/hooks/tools/opt-in.sh)
```

or `bash <clone of agent-guards>/hooks/tools/opt-in.sh`. It needs `git`, `jq`
and `claude` on `PATH`, and refuses before changing anything when it is not
run from the top folder, or when git ignores `.claude/settings.json` or the
workflow it would write (a `.claude/` line in `.gitignore`, for example): an
ignored file never reaches a commit. The message names the pattern to narrow.
It also refuses a `.claude` whose settings a clone would not have: a symbolic
link that is absolute, leaves the repository or goes through an ignored link,
or a folder that belongs to a submodule or another repository. And it refuses a
`.github` or `.github/workflows` that is a symbolic link or anything else but a
folder: GitHub does not run workflows through a link. It:

- registers the marketplace and installs the plugin, both in project scope,
  through `claude plugin`;
- sets `worktree.baseRef` to `"fresh"` in `.claude/settings.json`;
- writes `.github/workflows/guards.yml`, which runs the config check and the
  server check (both below) pinned to the same release. An existing file is
  never overwritten: where no workflow calls the server check, the job to add
  is shown.

Run twice, it changes nothing. It writes no `.claude/agent-guards.json`: what
to protect is yours to write (see Configure). Commit what it changed; where
`.claude` is a symbolic link, commit what it lists under "Left for you", since
git adds nothing beyond a link.

By hand, the same steps: in the repository, commit this to
`.claude/settings.json`:

```json
{
  "extraKnownMarketplaces": {
    "agent-guards": {
      "source": { "source": "github", "repo": "bgunyel/agent-guards" }
    }
  },
  "enabledPlugins": {
    "agent-guards@agent-guards": true
  },
  "worktree": {
    "baseRef": "fresh"
  }
}
```

With `worktree.baseRef` `"fresh"`, a worktree Claude Code creates starts from
the remote's default branch as just fetched, not from whatever is checked out.
The config check requires it.

Then, once per clone, after accepting the folder's trust dialog in Claude Code:

```bash
claude plugin install agent-guards@agent-guards --scope project
```

Enabling the plugin in the settings does not install it; until the install,
`/plugin` reports it as enabled but not installed here.

Where no trust dialog is ever shown (a scripted or headless setup), the
marketplace in `settings.json` is not registered, and the install fails with
`Plugin "agent-guards" not found in marketplace "agent-guards"`. Register it
first, then install:

```bash
claude plugin marketplace add bgunyel/agent-guards --scope project
claude plugin install agent-guards@agent-guards --scope project
```

The first command rewrites `.claude/settings.json` with the same content and
its keys in another order, so the committed file shows a diff afterwards.

## Configure

What is specific to a repository goes in `.claude/agent-guards.json`, committed:

```json
{
  "protected_folders": [
    {"path": "docs/dev-log",         "kind": "dev-log"},
    {"path": "docs/lessons-learned", "kind": "append-only"}
  ],
  "uv_groups": {"test": "test", "migrations": "migrations"}
}
```

No file means nothing is protected and no dependency group is pinned; the
branch guards work either way. The full rules are in
[docs/configuration.md](docs/configuration.md). As a repository grows:

- **A new protected folder is added to the file by a person.** The guards
  refuse an agent's edit of `.claude/agent-guards.json`, creating it included,
  so that emptying the list is never one agent edit away. A folder is
  unprotected until it is declared.
- **Choose the kind when the folder is created.** `append-only`: existing files
  are never changed, moved or removed. `dev-log`: the same, and entries are
  named `devlog_YYYY-MM-DD_SESSION-NAME.md`, the one edit allowed being the
  correction of the session segment of an entry's first-line heading onto the
  name the file carries.
- **A dependency group switches its guard on when declared.** Until `test` is
  declared, pytest runs unguarded; after, only through that group.
- **A file that cannot be read refuses every guarded call**, with a message
  naming the file and what is wrong with it, rather than protecting nothing.

## Check it in CI

The plugin's own tests run against its fixtures, not against your
repository, so a wrong configuration would pass them and still leave the
repository unprotected. The config check runs against your repository's own
files. Add it to your CI, pinned to a release:

```yaml
jobs:
  agent-guards:
    uses: bgunyel/agent-guards/.github/workflows/config-check.yml@agent-guards--v0.2.2
```

It runs the hooks of the release you pinned, and fails when:

- `.claude/settings.json` does not declare the marketplace, enable
  `agent-guards@agent-guards`, or set `worktree.baseRef` to `"fresh"`;
- `.claude/agent-guards.json` is refused by the hooks;
- a protected folder is declared and does not exist (a misspelt path protects
  nothing), or a declared uv group is not in `pyproject.toml`;
- a guard does not fire under your configuration: a commit on `main`, an
  edit or `rm` of an existing entry in each protected folder, `pytest` or
  `alembic` outside its declared group. A new entry in a protected folder
  must stay allowed.

The check is named `config-check`. To run it locally from a clone of
agent-guards: `bash hooks/tools/check-config.sh <your repository>`.

## Check for server names

A repository should not name a real database server: the name alone tells a
reader where to go. This check reads every tracked file of a pull request's
head commit, or of a pushed commit, and fails when one names a real-looking
server. Its log says which file and line, and never the server. Add it to your
CI, pinned to a release:

```yaml
jobs:
  agent-guards-servers:
    uses: bgunyel/agent-guards/.github/workflows/server-check.yml@agent-guards--v<release>
```

The check is named `server-check`. To run it from a clone of agent-guards:
`bash hooks/tools/check-servers.sh <your repository> [<commit>]`. It exits 0
when clean, 1 when it found a name and 2 when it could not check.

**It fails on:**

- a `postgres`, `postgresql`, `mysql`, `mariadb`, `mongodb`, `redis` or `amqp`
  address, with a driver suffix or without, and `rediss` and `amqps`, whose
  server looks real. A private address such as one in `10.0.0.0/8` is real;
- the server name of a hosted database with no address around it: Neon,
  Supabase, Amazon RDS, Redshift and ElastiCache, Azure's databases and caches,
  MongoDB Atlas, CockroachDB, PlanetScale, Render, Railway, Upstash, Redis
  Cloud, Aiven, DigitalOcean, Timescale, CloudAMQP and Qdrant Cloud. A Neon
  endpoint, a Render instance and a Supabase pooler fail by their first part
  alone, and a Supabase project id fails after `postgres.`.

A name is read through the codes a file writes it with: backslash escapes such
as `\n` and `\u0040`, HTML entities, percent-encoding and terminal colour codes.

**These pass:** names under `.invalid`, `.example`, `.test` and `.localhost`,
and `example.com`, `.net` and `.org`; `localhost`, loopback addresses, the
documentation address ranges and `host.docker.internal`; a server name without
a dot, such as `db`; a placeholder such as `...`, `<server>`, `$DB_HOST`,
`{host}`, `xxxxx` or `your-project` in the place of the server, the instance or
the project; an address with no server in it; and a provider's own website,
console and documentation. A placeholder in the region, the user or the
password excuses nothing.

A name that has to stay goes in
[`server_exceptions`](docs/configuration.md#server_exceptions), one exact name
each with a reason. Read the order for using it there first.

**Its limits:**

- A name split over two lines or built from parts passes.
- A bare 20-letter Supabase project id alone in a comment passes.
- A bare Qdrant cluster id, a UUID, alone passes.
- A name of an unknown provider outside an address passes, such as in `PGHOST=`
  or `host=`.
- A Neon endpoint alone whose last part holds no digit passes, since a word such
  as `ep-dark-mode-switcher` has the same shape. Its full name fails.
- A Supabase pooler's first part with a word joined by `-` or `_` passes, since
  other cloud resources are named the same way. Its full name fails.
- Braces around a dotted word in an address, `{like.this}`, are read as a
  placeholder. A hosted database's name inside them still fails.
- A server that a slot gives as its default is found in the common forms, such
  as `${NAME:-server}`, `${NAME:server}` and a quoted name behind `||`, `??`,
  `or`, `else` or `default`. In other forms it can pass, such as ERB's
  `<%= %>` or a template function that takes it as an argument.
- A key looked up in a slot by a dotted name, such as
  `{cfg.get('database', 'db.host')}`, cannot be told from a default, and is
  reported.
- A name straight behind some braces, with nothing between, can pass: a shell
  list of plain words, `db-{a,b}.`, a JSON object with escaped quotes, and a
  `{{ $name := … }}` of a template.
- In a password that is not percent-encoded, as an address requires, a few
  shapes hide the server: digits followed by `/`, `?` or `#`, which read as a
  port; a bracket in a user name, or a `)` in a password inside `$( )`; and the
  quote of a string opened earlier on the line.
- Names inside compressed content, in base64 or quoted-printable, in text
  encodings such as UTF-16, and in Git LFS files are not found.
- A submodule's content belongs to its own repository and is not read.
- The git history and the text of pull requests, issues and comments are not
  read.
- The check runs after the push. When it fails, the name has already left your
  computer, and removing it in a later commit turns the check green but leaves
  it in the history.

## Versions

Every release is tagged `agent-guards--vx.y.z`, and each raises exactly one
part of the version:

- `z` when nothing that works for you can stop working: fixes, messages,
  documentation, tests.
- `y` when something that worked may not: a guard that refuses a call it used
  to allow, a closed bypass included; a configuration key whose meaning
  changes; a hook, skill or check renamed or removed.
- `x` stays 0 until the first stable release, `1.0.0`.

Before moving a CI pin across a `y`, read what the release changed.

The same rule can hold in your repository. Call the version check on pull
requests into `main`:

```yaml
on:
  pull_request:
    branches: [main]
jobs:
  version:
    uses: bgunyel/agent-guards/.github/workflows/version-check.yml@agent-guards--v0.2.2
```

It reads the version from `.claude-plugin/plugin.json`, from the `[project]`
table of `pyproject.toml`, or from both, which must then agree. It fails
unless the version is one step above the latest `<name>--vx.y.z` tag. The
check is named `version-check`.

## Requirements and limits

- Linux. The hooks need bash 4 or later, GNU coreutils, `git` and `jq`; the
  session report also uses `gh`. macOS ships bash 3.2 and BSD tools, and the
  guards have not been tested there.
- Python 3.8 or later, for the `.env` guard, the two Bash guards of an agent's
  session and the server check. Without it the guard on the git hook refuses
  every `git` command.
- On Windows, run Claude Code inside WSL. On native Windows the PowerShell
  tool is not guarded: a `git push` run through it is never inspected (AG-16).
- The `dev-NN` branch model above.

## How it is tested

The guards carry their own check suite, more than 8,700 checks, run on every
push to a `dev-NN` branch, with no network and no token. A mutation harness
re-introduces more than 200 known defects into the hooks, one at a time, and
requires the suite to catch each one; the whole registry runs, in parallel
jobs, on every pull request into `main`.

## Issue numbers

The guards were built in
[clause-and-effect](https://github.com/bgunyel/clause-and-effect), and their
issues moved here on 2026-12-10. Requirements written since are `AG-<n>`, after
this repository's issue `n`. In the files carried from there, a `GH-<n>`
requirement or a bare `#<n>` is clause-and-effect's number; `ISSUE-MAP.md` gives
each moved issue's number here.
