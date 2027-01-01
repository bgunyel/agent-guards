"""
Tests for what `.github/workflows/check-hooks.yml` is triggered by, which no
run can show: a trigger that is missing fires nothing, and nothing is what a
stale green looks like.

A retarget -- dev-04 to dev-05 -- changes the merge a pull request would
produce, and GitHub reports it as `edited`, which the default `pull_request`
types leave out. So the types are pinned as a literal, and so is the absence
of a job-level `if:`: the cheaper way to take `edited` only for a base change
is such an `if:`, and a job skipped by one reports Success, even as a required
check, so a title edit would put a green `check-hooks` on a red pull request.

Four steps are run here too, each lifted out of the file as text and run
against fakes under the flags the runner uses: the one that refuses a
credential, the one that records the suite's exit status, the one that
reports it, and the one that exits with it.
The suite step and the last one are what give the job its colour, so a defect
in either is a green job on a red suite; and a guard that only ever runs on a
hosted runner has never been seen to refuse anything. The report step decides
whether a stopped suite reads as a timeout (#208).

What rerun-on-base-move.sh reads back from a run of this workflow -- the
stamped title and the artifact's name -- is pinned as literals here, on the
producing side, and so are the job outputs, the record of a run's counts.

The jobs that run every issue file alone and compare it (AG-310) are held to
their shape here too: what they wait for, what they check out, that the files
run on a verified merge, the isolation they run under, and the artifacts the
comparison asks for by name.

The file is read as text. The job that runs this installs pytest and no
PyYAML, and the claims here are about the exact lines the workflow carries.
"""
import os
import re
import subprocess
import tempfile
from pathlib import Path

import pytest

WORKFLOW = Path(__file__).resolve().parent.parent / ".github" / "workflows" / "check-hooks.yml"

# How the runner runs a `run:` block of a workflow that declares no `shell:`:
# `bash -e {0}`, with no `pipefail`. Observed, not assumed: every step of
# run 35836366963 (#206) logged `shell: /usr/bin/bash -e {0}`. `shell: bash`
# would be `bash --noprofile --norc -eo pipefail {0}` instead -- a harness
# that ran that while the runner ran this let `PIPESTATUS[0]` -> `$?` survive,
# a green job on every red suite (#206, round 2). So these are the flags, and
# `test_no_step_declares_a_shell` holds the workflow to them.
RUNNER_BASH = ["bash", "-e"]
# Variables that would give the harness's bash options the runner's does not
# have: SHELLOPTS and BASHOPTS switch options on at startup, and BASH_ENV (ENV
# for sh) names a file a non-interactive bash sources first.
RUNNER_UNSET = ("SHELLOPTS", "BASHOPTS", "BASH_ENV", "ENV")


def lines():
    return WORKFLOW.read_text().splitlines()


def test_a_retarget_triggers_a_run():
    """The whole trigger block. `push` is agent-guards' own: its work is pushed
    to dev-NN directly too, where no `pull_request` trigger runs the suite."""
    on = lines().index("on:")
    trigger = lines()[on:lines().index("permissions:", on)]
    assert trigger == [
        "on:",
        "  pull_request:",
        "    branches: ['dev-*']",
        "    types: [opened, synchronize, reopened, edited]",
        "  push:",
        "    branches: ['dev-*']",
        "",
    ]


def job(name):
    """The lines of the job `name`, from its key to the next job's or the end."""
    all_lines = lines()
    start = all_lines.index(f"  {name}:")
    end = next((i for i in range(start + 1, len(all_lines))
                if re.match(r"^  [^ #]", all_lines[i])), len(all_lines))
    return all_lines[start:end]


def test_no_job_can_be_skipped_by_a_condition_into_a_success():
    """A job's own keys sit four spaces in, under `jobs:`; a step's `if:` is
    deeper and is not this claim. The one job-level `if:` is the comparison's
    `!cancelled()` (AG-310), which no failure skips: without it a job whose
    `needs` failed is skipped, and reports Success. Not `always()`, which holds
    a cancelled run open until a runner takes the job."""
    jobs = lines().index("jobs:")
    job_level_if = [line for line in lines()[jobs:] if re.match(r"^    if:", line)]
    assert job_level_if == ["    if: ${{ !cancelled() }}"]
    assert "    if: ${{ !cancelled() }}" in job("files-alone-compare")


def step_script(name):
    """The `run: |` block of the step called `name`, dedented."""
    all_lines = lines()
    start = all_lines.index(f"      - name: {name}")
    run = all_lines.index("        run: |", start)
    body = []
    for line in all_lines[run + 1:]:
        if line and not line.startswith(" " * 10):
            break
        body.append(line[10:])
    return "\n".join(body) + "\n"


def run_script(script, env, cwd=None):
    """Run `script` as the runner runs a `run:` block: written to a file and
    run as `bash -e {0}`, with nothing in the environment that sets a flag."""
    env = {k: v for k, v in env.items() if k not in RUNNER_UNSET}
    with tempfile.NamedTemporaryFile("w", suffix=".sh") as fh:
        fh.write(script)
        fh.flush()
        return subprocess.run([*RUNNER_BASH, fh.name], env=env, capture_output=True, text=True, cwd=cwd)


def run_step(name, env, cwd=None):
    return run_script(step_script(name), env, cwd)


def test_no_job_but_the_comparison_waits_for_another():
    """`check-hooks`'s verdict waits for nothing, and the two jobs that run the
    suite run beside each other (AG-310)."""
    needs = [line for line in lines() if re.match(r"^    needs:", line)]
    assert needs == ["    needs: [check-hooks, files-alone]"]
    assert needs[0] in job("files-alone-compare")


@pytest.mark.parametrize("name", ["files-alone", "files-alone-compare"])
def test_the_alone_jobs_check_out_what_check_hooks_checks_out(name):
    ref = next(line for line in job("check-hooks") if line.startswith("          ref: "))
    assert ref in job(name)
    assert "          persist-credentials: false" in job(name)


@pytest.mark.parametrize("name", ["files-alone", "files-alone-compare"])
def test_nothing_of_the_alone_jobs_runs_because_the_run_was_cancelled(name):
    """`always()`, on the job or on a step, runs in a cancelled run too and
    holds it open (AG-310); `!cancelled()` still runs after a failure."""
    assert [line for line in job(name) if "always()" in line and not line.lstrip().startswith("#")] == []


def steps_of(job_name, step_name):
    """One step's lines within a job, its comment block above left out."""
    body = job(job_name)
    start = body.index(f"      - name: {step_name}")
    end = next((i for i in range(start + 1, len(body))
                if re.match(r"^      [-#]", body[i])), len(body))
    return [line for line in body[start:end] if line]


def test_the_files_run_alone_with_the_isolation_the_suite_has():
    """No token and no network (AG-310): the same refusal step, word for word,
    and the same namespace and emptied environment around the run."""
    refusal = "refuse a credential the suite could reach"
    assert steps_of("files-alone", refusal) == steps_of("check-hooks", refusal)
    run = steps_of("files-alone", "run every issue file alone")
    assert run[-3:] == [
        '          sudo unshare --net -- sudo -u "$(id -un)" \\',
        '            env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 \\',
        '            bash .github/scripts/files-alone.sh run "$out"',
    ]
    names = [line for line in job("files-alone") if line.startswith("      - name: ")]
    assert names.index(f"      - name: {refusal}") < names.index("      - name: run every issue file alone")


def test_the_files_run_alone_on_a_verified_merge():
    """`refs/pull/N/merge` may not be rebuilt yet when a job checks it out
    (AG-310): the same verify step as the suite's, word for word, before the
    run, and no condition on the run that would take it past a failed one."""
    verify = "verify the tested commit is the merge on the current base"
    run = "run every issue file alone"
    assert f"      - name: {verify}" in job("files-alone")
    assert steps_of("files-alone", verify) == steps_of("check-hooks", verify)
    names = [line for line in job("files-alone") if line.startswith("      - name: ")]
    assert names.index(f"      - name: {verify}") < names.index(f"      - name: {run}")
    assert [line for line in steps_of("files-alone", run) if line.startswith("        if:")] == []


def test_the_records_are_uploaded_only_when_the_files_were_run():
    """As the suite's log is: after a refusal before the run there is nothing
    to upload, and `if-no-files-found: error` would report that as a second
    failure (AG-310)."""
    assert "        id: alone" in steps_of("files-alone", "run every issue file alone")
    upload = steps_of("files-alone", "upload the records of the files alone")
    assert upload[1] == "        if: ${{ !cancelled() && steps.alone.outcome != 'skipped' }}"


@pytest.mark.parametrize("name, artifact", [
    ("check-hooks", "check-hooks-attempt-${{ github.run_attempt }}"),
    ("files-alone", "files-alone-attempt-${{ github.run_attempt }}"),
])
def test_each_compared_job_names_the_artifact_it_uploads(name, artifact):
    """A re-run of the failed jobs alone keeps a finished job's outputs, so the
    comparison asks for the attempt that made the artifact, not its own."""
    assert f"      artifact: {artifact}" in job(name)
    assert f"          name: {artifact}" in job(name)
    assert f"          name: ${{{{ needs.{name}.outputs.artifact }}}}" in job("files-alone-compare")


def test_the_whole_runs_record_is_written_and_uploaded():
    assert any('CHECK_HOOKS_RECORD="$out/record"' in line for line in job("check-hooks"))
    assert "            ${{ runner.temp }}/check-hooks/record" in job("check-hooks")


@pytest.mark.parametrize("whole, alone, refused", [
    ("a", "b", False), ("", "b", True), ("a", "", True), ("", "", True),
])
def test_the_comparison_refuses_a_run_that_named_no_record(whole, alone, refused):
    """A download by an empty name takes every artifact of the run."""
    result = run_step("refuse a run that named no record", {**os.environ, "WHOLE": whole, "ALONE": alone})
    assert result.returncode == (1 if refused else 0), result.stdout
    assert ("::error::" in result.stdout) == refused


def test_no_step_declares_a_shell():
    """RUNNER_BASH is the runner's default shell, and is right only while
    nothing in the workflow replaces it -- a `defaults: run: shell:` or a
    step's own `shell:`. Declaring one is a change to this harness too."""
    declared = [line for line in lines() if re.match(r"^\s*(shell|defaults):", line)]
    assert declared == []


def test_the_harness_runs_a_step_under_the_runners_flags_only(tmp_path):
    """A caller whose environment would switch `pipefail` on -- exported
    SHELLOPTS, or a BASH_ENV file that sets it -- must not pass it on: that is
    the harness being more protective than the runner again."""
    bash_env = tmp_path / "bash_env"
    bash_env.write_text("set -o pipefail\n")
    env = {**os.environ, "SHELLOPTS": "pipefail", "BASH_ENV": str(bash_env)}

    result = run_script('echo "flags=$-"\nset -o | grep -E "^(errexit|pipefail)[[:space:]]"\n', env)

    assert result.returncode == 0, result.stderr
    out = result.stdout.split()
    assert out[0].startswith("flags=") and "e" in out[0]
    assert out[1:] == ["errexit", "on", "pipefail", "off"]


@pytest.mark.parametrize("git_exit, refused, message", [
    (0, True, "::error::checkout left a credential in .git/config; the suite must run without one"),
    (1, False, None),
    (3, True, "::error::git config exited 3, so whether checkout left a credential is unknown; "
              "the suite must not run on that"),
    (6, True, "::error::git config exited 6, so whether checkout left a credential is unknown; "
              "the suite must not run on that"),
])
def test_only_no_match_from_git_config_reads_as_no_credential(tmp_path, git_exit, refused, message):
    """A fake `git` exits with each code."""
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    fake_git = bin_dir / "git"
    fake_git.write_text(f"#!/bin/bash\nexit {git_exit}\n")
    fake_git.chmod(0o755)
    env = {k: v for k, v in os.environ.items() if k not in ("GITHUB_TOKEN", "GH_TOKEN")}
    env["PATH"] = f"{bin_dir}{os.pathsep}{env['PATH']}"

    result = run_step("refuse a credential the suite could reach", env)

    assert (result.returncode != 0) == refused, result.stdout + result.stderr
    errors = [line for line in result.stdout.splitlines() if line.startswith("::error::")]
    assert errors == ([message] if message else [])


@pytest.mark.parametrize("variable", ["GITHUB_TOKEN", "GH_TOKEN"])
def test_a_token_in_the_environment_is_refused(tmp_path, variable):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    fake_git = bin_dir / "git"
    fake_git.write_text("#!/bin/bash\nexit 1\n")
    fake_git.chmod(0o755)
    env = {k: v for k, v in os.environ.items() if k not in ("GITHUB_TOKEN", "GH_TOKEN")}
    env["PATH"] = f"{bin_dir}{os.pathsep}{env['PATH']}"
    env[variable] = "ghs_x"

    result = run_step("refuse a credential the suite could reach", env)

    assert result.returncode == 1
    errors = [line for line in result.stdout.splitlines() if line.startswith("::error::")]
    assert errors == ["::error::a token is in the suite's environment; the suite must run without one"]


def fake_bin(tmp_path, **scripts):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    for name, body in scripts.items():
        f = bin_dir / name
        f.write_text(f"#!/bin/bash\n{body}\n")
        f.chmod(0o755)
    return bin_dir


@pytest.mark.parametrize("suite_exit", [0, 1, 3])
def test_the_suite_step_records_the_suites_status_not_tees(tmp_path, suite_exit):
    """`sudo` is faked as the whole suite: it prints a row and exits with the
    suite's status. The status recorded must be the suite's, not `tee`'s --
    `tee` exits 0, and a recorded 0 is a green job. Both `PIPESTATUS[1]` and
    `$?` are that defect under the runner's `bash -e`, which has no `pipefail`,
    and both are caught here. `PIPESTATUS[0]` is right with or without it."""
    bin_dir = fake_bin(tmp_path, sudo=f"echo '  ok   a row'\nexit {suite_exit}",
                       git="echo fake-git")
    runner_temp = tmp_path / "runner-temp"
    runner_temp.mkdir()
    env = {**os.environ, "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
           "RUNNER_TEMP": str(runner_temp)}

    result = run_step("run the check suite", env, cwd=tmp_path)

    assert result.returncode == 0, result.stdout + result.stderr
    assert (runner_temp / "check-hooks" / "exit_status").read_text() == f"{suite_exit}\n"
    # The suite started, so a failure of this step from here on is a timeout.
    assert (runner_temp / "check-hooks" / "started").exists()
    assert (runner_temp / "check-hooks" / "check-hooks.log").read_text() == "  ok   a row\n"


@pytest.mark.parametrize("recorded", ["0", "1", "3"])
def test_the_verdict_step_exits_with_the_recorded_status(tmp_path, recorded):
    """The one step that gives the job its colour."""
    (tmp_path / "check-hooks").mkdir()
    (tmp_path / "check-hooks" / "exit_status").write_text(f"{recorded}\n")
    env = {**os.environ, "RUNNER_TEMP": str(tmp_path)}

    result = run_step("the suite's verdict", env)

    assert result.returncode == int(recorded)
    assert result.stdout.splitlines() == [f"check-hooks.sh exited {recorded}"]


# --------------------------------------------------------------------------- #
# What rerun-on-base-move.sh reads back from this workflow's runs (#208). Each
# is a contract between the two files, so it is pinned on this side as a
# literal; the script's side is pinned by its own fakes.
# --------------------------------------------------------------------------- #

def test_every_run_title_opens_with_its_pull_requests_number():
    """The script takes a run as pull request N's when its `display_title`
    opens with `#N ` -- the space included, so #70 is not #7. Without the stamp
    every run reads as unstamped, and the script falls back to guessing from
    `pull_requests`, which GitHub leaves empty on a fork's run. A push run has
    no pull request, and its title is `push to <branch>`."""
    start = lines().index("run-name: >-")
    run_name = lines()[start:lines().index("on:", start)]
    assert run_name == [
        "run-name: >-",
        "  ${{ github.event_name == 'pull_request'",
        "      && format('#{0} {1}', github.event.pull_request.number, github.event.pull_request.title)",
        "      || format('push to {0}', github.ref_name) }}",
        "",
    ]


def test_the_artifact_is_named_for_the_attempt_the_script_asks_for():
    """The script lists `check-hooks-attempt-<run_attempt>` to learn what a run
    tested; under any other name it finds none, and re-runs every run."""
    assert "          name: check-hooks-attempt-${{ github.run_attempt }}" in lines()


def test_the_job_outputs_carry_every_value_report_writes():
    """`ended` is the record that tells a cancel from a timeout (#208, item 5);
    a job output that is not declared here is dropped without a word."""
    start = lines().index("    outputs:")
    outputs = lines()[start + 1:lines().index("    steps:", start)]
    assert outputs == [
        "      results: ${{ steps.report.outputs.results }}",
        "      passed: ${{ steps.report.outputs.passed }}",
        "      failed: ${{ steps.report.outputs.failed }}",
        "      seconds: ${{ steps.report.outputs.seconds }}",
        "      exit_status: ${{ steps.report.outputs.exit_status }}",
        "      ended: ${{ steps.report.outputs.ended }}",
        "      tested_commit: ${{ steps.verify.outputs.tested_commit }}",
        "      artifact: check-hooks-attempt-${{ github.run_attempt }}",
    ]


def test_the_report_step_is_given_the_suite_steps_outcome():
    """The outcome is what tells a cancel from a timeout, and the step reads it
    from this variable; the step's run below is driven with it set by hand."""
    start = lines().index("      - name: report")
    step = lines()[start:lines().index("        run: |", start)]
    assert step[-2:] == ["        env:", "          SUITE_OUTCOME: ${{ steps.suite.outcome }}"]


def test_a_command_that_fails_before_the_suite_leaves_no_start_time(tmp_path):
    """`started` is what lets check_hooks_ci.py call a failed suite step a
    timeout, so it is written only once nothing but the suite can fail the
    step. A `git` that fails before it fails the step under `bash -e`, and
    leaves `started` unwritten, so the failure reads as unknown, not timed-out."""
    bin_dir = fake_bin(tmp_path, sudo="echo 'the suite ran'", git="exit 1")
    runner_temp = tmp_path / "runner-temp"
    runner_temp.mkdir()
    env = {**os.environ, "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
           "RUNNER_TEMP": str(runner_temp)}

    result = run_step("run the check suite", env, cwd=tmp_path)

    assert result.returncode != 0
    assert not (runner_temp / "check-hooks" / "started").exists()
    assert not (runner_temp / "check-hooks" / "exit_status").exists()


@pytest.mark.parametrize(("files", "status_args"), [
    ({}, []),
    ({"started": "1000\n"}, ["--seconds", "234"]),
    ({"started": "1000\n", "exit_status": "0\n"}, ["--exit-status", "0", "--seconds", "234"]),
    ({"started": "1000\n", "exit_status": "1\n"}, ["--exit-status", "1", "--seconds", "234"]),
])
def test_the_report_step_passes_only_what_the_suite_step_recorded(tmp_path, files, status_args):
    """A stopped suite step leaves no exit status, and one stopped before the
    suite started leaves no start time either; each argument is passed only
    when its file exists, since check_hooks_ci.py reads an absent one as
    "did not happen". `python3` is faked to record what it was given, and
    `date` to read 1234."""
    argv = tmp_path / "argv"
    bin_dir = fake_bin(tmp_path, python3=f'printf "%s\\n" "$@" > {argv}',
                       date="echo 1234", git="echo abc123")
    out = tmp_path / "runner-temp" / "check-hooks"
    out.mkdir(parents=True)
    for name, text in files.items():
        (out / name).write_text(text)
    env = {**os.environ, "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
           "RUNNER_TEMP": str(tmp_path / "runner-temp"), "SUITE_OUTCOME": "failure",
           "GITHUB_STEP_SUMMARY": str(tmp_path / "summary"), "GITHUB_OUTPUT": str(tmp_path / "output")}

    result = run_step("report", env, cwd=tmp_path)

    assert result.returncode == 0, result.stdout + result.stderr
    assert argv.read_text().splitlines() == [
        ".github/scripts/check_hooks_ci.py", "report",
        "--log", f"{out}/check-hooks.log", *status_args, "--suite-outcome", "failure",
        "--tested-commit", "abc123", "--json", f"{out}/check-hooks.json",
        "--summary", str(tmp_path / "summary"), "--output", str(tmp_path / "output"),
    ]
