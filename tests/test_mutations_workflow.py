"""
Tests for how `.github/workflows/mutations.yml` deals the registry into jobs
(AG-294). A run shows the number for the registry of that day only, so the step
is lifted out of the file as text and run here, under the flags the runner
uses, against a fake `mutate-hooks.sh` that lists as many rows as a case
needs.

A job is stopped after 350 minutes and the gate is green only when every job
is, so what matters is that without a number given no job is dealt more than
19 rows, and that a number given by hand is used as it stands. The expected
numbers are literals, not the workflow's own formula again. A row the step
leaves out is a row the gate never runs, green all the same, so what it takes
from the listing and what it refuses are pinned too.

The last tests read the file instead: a pull request run has no inputs, so a
default number left in the input or in the step's fallback would replace the
calculation and no run of the step alone would show it.
"""
import json
import os
import subprocess
from pathlib import Path

import pytest

from test_check_hooks_workflow import run_script

WORKFLOW = Path(__file__).resolve().parent.parent / ".github" / "workflows" / "mutations.yml"


def lines():
    return WORKFLOW.read_text().splitlines()


def deal_script():
    """The `run: |` block of the step called `deal`, dedented."""
    all_lines = lines()
    run = all_lines.index("        run: |", all_lines.index("      - name: deal"))
    body = []
    for line in all_lines[run + 1:]:
        if line and not line.startswith(" " * 10):
            break
        body.append(line[10:])
    return "\n".join(body) + "\n"


def deal(tmp_path, rows=0, shards="", selected="", listing=None, status=0):
    """Run the step on a registry of `rows` rows, or on `listing` as `--list`
    prints it, the fake exiting `status`; the result, and the matrix's jobs as
    lists of row IDs, or None where the step wrote no matrix."""
    hooks = tmp_path / "hooks"
    hooks.mkdir()
    if listing is None:
        listing = ["MUTATION  FILE  EXPECTED"]
        listing += [f"row-{i}  a.sh  caught" for i in range(1, rows + 1)]
    (tmp_path / "listing").write_text("\n".join(listing) + "\n")
    (hooks / "mutate-hooks.sh").write_text(f"cat listing\nexit {status}\n")
    output = tmp_path / "output"
    output.touch()
    env = {**os.environ, "ROWS": selected, "SHARDS": shards, "GITHUB_OUTPUT": str(output)}

    result = run_script(deal_script(), env, cwd=tmp_path)

    written = output.read_text()
    if not written:
        return result, None
    assert written.startswith("matrix=") and written.count("\n") == 1
    include = json.loads(written[len("matrix="):])["include"]
    assert [job["shard"] for job in include] == list(range(1, len(include) + 1))
    return result, [job["rows"].split() for job in include]


def assert_dealt(result, jobs, rows, count):
    """`count` jobs, every row in exactly one, sizes at most one apart."""
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"{len(rows)} rows into {count} shards" in result.stdout.splitlines()
    assert len(jobs) == count
    assert sorted(row for job in jobs for row in job) == sorted(rows)
    sizes = [len(job) for job in jobs]
    assert max(sizes) - min(sizes) <= 1


def registry(rows):
    return [f"row-{i}" for i in range(1, rows + 1)]


def errors(result):
    return [line for line in result.stdout.splitlines() if line.startswith("::error::")]


@pytest.mark.parametrize(("rows", "count", "runs_in_largest_job"), [
    (1, 1, 2),
    (39, 39, 2),
    (40, 40, 2),
    (760, 40, 20),
    (761, 80, 11),
    (892, 80, 13),
    (1100, 80, 15),
    (1520, 80, 20),
    (1521, 120, 14),
    (4560, 240, 20),
])
def test_the_number_of_jobs_is_calculated_from_the_rows(tmp_path, rows, count, runs_in_largest_job):
    result, jobs = deal(tmp_path, rows)

    assert_dealt(result, jobs, registry(rows), count)
    # Each job runs its rows and a baseline of its own.
    assert max(len(job) for job in jobs) + 1 == runs_in_largest_job


def test_rows_are_dealt_in_turn_not_in_blocks(tmp_path):
    """The registry is grouped by file, and a block of one file's rows would put
    that file's slow ones in one job."""
    result, jobs = deal(tmp_path, 10, shards="3")

    assert result.returncode == 0, result.stdout + result.stderr
    assert jobs == [
        ["row-1", "row-4", "row-7", "row-10"],
        ["row-2", "row-5", "row-8"],
        ["row-3", "row-6", "row-9"],
    ]


def test_every_row_of_the_listing_is_dealt_and_no_other_line(tmp_path):
    """A row's declared outcome is the third column, whichever of the four words
    it is. What `--list` marks under a row and prints after the last one are not
    rows."""
    result, jobs = deal(tmp_path, shards="1", listing=[
        "MUTATION            FILE  EXPECTED          EDIT       REQUIREMENTS",
        "real-row            a.sh  caught            applies    FR-1",
        "selftest-survivor   a.sh  survived          applies    FR-1",
        "selftest-unchanged  a.sh  did-not-apply     unchanged  FR-1",
        "unfinished-row      a.sh  did-not-complete  fault      FR-1",
        "    ^ fault: the registry row does not split into five fields on %",
        "    ^ declared caught, and the edit leaves a.sh as it was",
        "",
        "4 rows: 2 real mutations against 1 files, naming 1 requirement IDs, and 2 self-tests",
        "3 runs of check-hooks.sh for a whole-registry pass: the baseline plus every row",
    ])

    assert result.returncode == 0, result.stdout + result.stderr
    assert jobs == [["real-row", "selftest-survivor", "selftest-unchanged", "unfinished-row"]]


def test_a_listing_that_fails_part_way_stops_the_step(tmp_path):
    """The rows it printed before failing are not dealt as the registry. The
    runner's shell has no `pipefail` of its own."""
    result, jobs = deal(tmp_path, 5, status=1)

    assert result.returncode != 0
    assert jobs is None


def test_a_listing_with_no_rows_stops_the_step(tmp_path):
    result, jobs = deal(tmp_path, 0)

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == ["::error::--list named no rows"]


def test_a_row_that_is_not_in_the_registry_is_refused(tmp_path):
    result, jobs = deal(tmp_path, 5, selected="row-3 row-9999")

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == ["::error::not rows of the registry: row-9999"]


def test_rows_of_blanks_only_deal_nothing(tmp_path):
    """Not an empty matrix written with a zero exit."""
    result, jobs = deal(tmp_path, 5, selected="   ")

    assert result.returncode != 0
    assert jobs is None


def test_more_rows_than_240_jobs_hold_stops_the_step(tmp_path):
    """4,561 is the first count that needs a seventh set of 40. The jobs are not
    quietly made larger."""
    result, jobs = deal(tmp_path, 4561)

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == [
        "::error::4561 rows need 280 jobs, more than the 240 one run can hold"
    ]


def test_the_rows_asked_for_are_what_is_counted(tmp_path):
    """Not the registry's size: a run of a few rows takes a job for each."""
    result, jobs = deal(tmp_path, 1000, selected="row-3 row-5")

    assert_dealt(result, jobs, ["row-3", "row-5"], 2)


@pytest.mark.parametrize(("rows", "shards", "count"), [
    (100, "7", 7),
    (892, "40", 40),
    (300, "240", 240),
    (5, "240", 5),
    # Past what the calculation can deal, a number given by hand still works.
    (4561, "240", 240),
])
def test_a_number_given_by_hand_is_used(tmp_path, rows, shards, count):
    result, jobs = deal(tmp_path, rows, shards=shards)

    assert_dealt(result, jobs, registry(rows), count)


@pytest.mark.parametrize(("shards", "message"), [
    ("241", "::error::shards is not 1 to 240: 241"),
    ("0", "::error::shards is not 1 to 240: 0"),
    ("4o", "::error::shards is not a number: 4o"),
])
def test_a_number_out_of_range_is_refused(tmp_path, shards, message):
    result, jobs = deal(tmp_path, 100, shards=shards)

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == [message]


def test_the_shards_input_has_no_default():
    start = lines().index("      shards:")
    block = []
    for line in lines()[start + 1:]:
        if not line.startswith(" " * 8):
            break
        block.append(line)
    assert block == [
        "        description: 'How many parallel jobs, 1 to 240; empty to calculate it from the number of rows'",
        "        required: false",
    ]


def test_the_step_has_no_fallback_number():
    """A pull request run has no inputs, so this line is what the gate reads."""
    start = lines().index("      - name: deal")
    step = lines()[start:lines().index("        run: |", start)]
    assert step[-3:] == [
        "        env:",
        "          ROWS: ${{ inputs.rows }}",
        "          SHARDS: ${{ inputs.shards }}",
    ]
