"""
Tests for how `.github/workflows/mutations.yml` deals the registry into jobs
(AG-294, AG-312). A run shows the dealing of the registry of that day only, so
the step is lifted out of the file as text and run here, under the flags the
runner uses, against a fake `mutate-hooks.sh` that prints the costs a case
needs, and the real script that deals them.

A job is stopped after 350 minutes and the gate is green only when every job
is, so what matters is that without a number given no job is calculated at more
than 120 minutes, and that every row is dealt: a row the step leaves out is a
row the gate never runs, green all the same. The expected numbers are literals,
not the script's own formula again. A job with no row would be handed to the
harness as no row named, which runs the whole registry, so none may be empty.

The tests at the end read the file: a pull request run has no inputs, so a
default number left in the input or in the step's fallback would replace the
calculation and no run of the step alone would show it. And the step that warns
about a long job is run the same way as the dealing, against a fake `date`.
"""
import importlib.util
import json
import os
import shutil
from pathlib import Path

import pytest

from test_check_hooks_workflow import run_script

ROOT = Path(__file__).resolve().parent.parent
WORKFLOW = ROOT / ".github" / "workflows" / "mutations.yml"
SCRIPT = ROOT / ".github" / "scripts" / "deal_mutation_rows.py"

# What every job pays beside its runs is 20 s, so a job of one row that takes
# this long, with the healthy run of its files, is calculated at 120 minutes
# exactly: 20 + 3590 + 3590 = 7200.
HALF_A_LIMIT = 3590


def lines():
    return WORKFLOW.read_text().splitlines()


def step_lines(name):
    """The lines of the step called `name`, up to the next step or job."""
    all_lines = lines()
    start = all_lines.index(f"      - name: {name}")
    block = [all_lines[start]]
    for line in all_lines[start + 1:]:
        if line.startswith("      - ") or (line and not line.startswith(" " * 8)):
            break
        block.append(line)
    return block


def run_block(name):
    """The `run: |` block of the step called `name`, dedented."""
    block = step_lines(name)
    body = [line[10:] for line in block[block.index("        run: |") + 1:]]
    return "\n".join(body).rstrip("\n") + "\n"


def row(name, seconds=60, files="a.sh"):
    return f"row\t{name}\t{seconds}\t{files or '-'}"


def registry(rows):
    return [f"row-{i}" for i in range(1, rows + 1)]


def alike(rows, seconds, files=None):
    """`rows` rows of `seconds` each: with no `files`, each its own set."""
    return [row(name, seconds, files or f"{name}.sh") for name in registry(rows)]


def deal(tmp_path, listing, shards="", selected="", status=0):
    """Run the step on `listing`, as `--costs` prints it, the fake exiting
    `status`; the result, and the matrix's jobs, or None where the step wrote
    no matrix."""
    hooks = tmp_path / "hooks"
    hooks.mkdir()
    scripts = tmp_path / ".github" / "scripts"
    scripts.mkdir(parents=True)
    shutil.copy(SCRIPT, scripts)
    (tmp_path / "costs").write_text("".join(line + "\n" for line in listing))
    (hooks / "mutate-hooks.sh").write_text(
        f'[ "$*" = --costs ] || exit 64\ncat costs\nexit {status}\n')
    output = tmp_path / "output"
    output.write_text("")
    env = {**os.environ, "ROWS": selected, "SHARDS": shards, "GITHUB_OUTPUT": str(output)}

    result = run_script(run_block("deal"), env, cwd=tmp_path)

    written = output.read_text()
    if not written:
        return result, None
    assert written.startswith("matrix=") and written.count("\n") == 1
    include = json.loads(written[len("matrix="):])["include"]
    assert [job["shard"] for job in include] == list(range(1, len(include) + 1))
    assert all(job["rows"].split() for job in include), "an empty job runs the whole registry"
    return result, [{**job, "rows": job["rows"].split()} for job in include]


def assert_dealt(result, jobs, rows, count):
    """`count` jobs, and every row in exactly one."""
    assert result.returncode == 0, result.stdout + result.stderr
    assert f"{len(rows)} rows into {count} shards" in result.stdout.splitlines()
    assert len(jobs) == count
    assert sorted(name for job in jobs for name in job["rows"]) == sorted(rows)


def errors(result):
    return [line for line in result.stdout.splitlines() if line.startswith("::error::")]


def longest(jobs):
    return max(job["minutes"] for job in jobs)


@pytest.mark.parametrize(("rows", "count"), [
    (40, 40),
    (41, 41),
    (120, 120),
    (121, 121),
    (240, 240),
])
def test_there_are_as_many_sets_of_40_jobs_as_keep_the_longest_at_120_minutes(tmp_path, rows, count):
    """Each row its own files, so that a job of one row takes 120 minutes."""
    result, jobs = deal(tmp_path, alike(rows, HALF_A_LIMIT))

    assert_dealt(result, jobs, registry(rows), count)
    assert longest(jobs) == 120


@pytest.mark.parametrize(("rows", "count"), [
    (160, 80),
    (240, 120),
    (320, 160),
    (400, 200),
    (480, 240),
])
def test_the_later_sets_of_40_are_opened_whole(tmp_path, rows, count):
    """All rows of one set, two to a job at most: 20 + 3 * 2393 = 7199."""
    result, jobs = deal(tmp_path, alike(rows, 2393, files="a.sh"))

    assert_dealt(result, jobs, registry(rows), count)
    assert longest(jobs) == 120


@pytest.mark.parametrize(("seconds", "count", "minutes"), [
    # Three rows of one set and its healthy run: 20 + 4 * 1795 = 7200.
    (1795, 40, 120),
    # Four seconds above it, so each job takes two rows: 20 + 3 * 1796 = 5408.
    (1796, 80, 91),
])
def test_40_jobs_at_exactly_120_minutes_and_80_just_above(tmp_path, seconds, count, minutes):
    result, jobs = deal(tmp_path, alike(120, seconds, files="a.sh"))

    assert_dealt(result, jobs, registry(120), count)
    assert longest(jobs) == minutes


def test_more_than_240_jobs_can_hold_stops_the_step_with_the_numbers(tmp_path):
    """The jobs are not quietly made longer."""
    result, jobs = deal(tmp_path, alike(241, HALF_A_LIMIT))

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == [
        "::error::the longest job is calculated at 240 minutes with 240 jobs for 241 rows, "
        "above the 120 a job may be dealt"
    ]


def test_a_row_that_is_too_long_by_itself_stops_the_step(tmp_path):
    """More jobs than rows would not make it shorter."""
    result, jobs = deal(tmp_path, alike(3, 3700))

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == [
        "::error::the longest job is calculated at 124 minutes with 3 jobs for 3 rows, "
        "above the 120 a job may be dealt"
    ]


def test_there_are_never_more_jobs_than_rows(tmp_path):
    """Five rows that share their files, one job each all the same."""
    result, jobs = deal(tmp_path, alike(5, 60, files="a.sh"))

    assert_dealt(result, jobs, registry(5), 5)


def test_rows_with_the_same_files_share_a_job(tmp_path):
    """Two sets, two jobs: each set's healthy run is paid once. Dealt in turn,
    or by time alone, both jobs would pay both. The two sets alternate in the
    registry, and no row's name says which it is of."""
    listing = [row(f"row-{i}", 600, "ab"[i % 2] + ".sh") for i in range(6)]

    result, jobs = deal(tmp_path, listing, shards="2")

    assert result.returncode == 0, result.stdout + result.stderr
    assert [job["rows"] for job in jobs] == [["row-0", "row-2", "row-4"], ["row-1", "row-3", "row-5"]]
    # 20 + 4 * 600 s, rounded up.
    assert [job["minutes"] for job in jobs] == [41, 41]


def test_a_set_too_big_for_one_job_is_split(tmp_path):
    listing = [row(f"big-{i}", 600, "big.sh") for i in range(9)]
    listing.append(row("small", 60, "small.sh"))

    result, jobs = deal(tmp_path, listing, shards="3")

    assert_dealt(result, jobs, [f"big-{i}" for i in range(9)] + ["small"], 3)
    holding = [job for job in jobs if any(name.startswith("big-") for name in job["rows"])]
    assert len(holding) == 3
    # The job that takes the small row too: 20 + 4 * 600 + 2 * 60 s.
    assert longest(jobs) == 43


def sets(*of):
    """Rows of the sets `of`, each as (name, rows, seconds a row)."""
    return [row(f"{name}-{i}", seconds, f"{name}.sh")
            for name, rows, seconds in of for i in range(rows)]


def filled(jobs):
    """Each job as {set: rows of it}, with its calculated minutes."""
    return [({name: sum(r.startswith(f"{name}-") for r in job["rows"])
              for name in sorted({r.split("-")[0] for r in job["rows"]})}, job["minutes"])
            for job in jobs]


def test_a_set_is_not_split_where_a_job_can_hold_all_of_it(tmp_path):
    """`big` alone sets the longest job, 2020 s. The job of `mid` has room for
    seven of the eight rows of `small`, and a third job holds all of them."""
    result, jobs = deal(tmp_path, sets(("big", 1, 1000), ("mid", 3, 300), ("small", 8, 100)),
                        shards="3")

    assert result.returncode == 0, result.stdout + result.stderr
    assert filled(jobs) == [({"big": 1}, 34), ({"mid": 3}, 21), ({"small": 8}, 16)]


def test_a_set_goes_into_the_fullest_job_that_holds_all_of_it(tmp_path):
    result, jobs = deal(tmp_path,
                        sets(("big", 1, 1000), ("mid", 2, 500), ("low", 3, 300), ("small", 2, 100)),
                        shards="3")

    assert result.returncode == 0, result.stdout + result.stderr
    assert filled(jobs) == [({"big": 1}, 34), ({"mid": 2, "small": 2}, 31), ({"low": 3}, 21)]


def test_a_set_no_job_can_hold_all_of_fills_the_fullest_first(tmp_path):
    """Neither job under the longest holds all of `many`, and there is no fourth
    place: the fuller one takes four of its rows and the other the rest."""
    result, jobs = deal(tmp_path,
                        sets(("big", 1, 1000), ("mid", 1, 750), ("low", 1, 700), ("many", 7, 100)),
                        shards="3")

    assert result.returncode == 0, result.stdout + result.stderr
    assert filled(jobs) == [
        ({"big": 1}, 34), ({"many": 4, "mid": 1}, 34), ({"low": 1, "many": 3}, 31)]


def test_a_place_left_over_takes_a_whole_set(tmp_path):
    """Two small sets fit beside each other under the longest job, which leaves
    the third place for one of them, not for half of the rows."""
    result, jobs = deal(tmp_path, sets(("big", 1, 1000), ("two", 3, 100), ("one", 1, 100)),
                        shards="3")

    assert result.returncode == 0, result.stdout + result.stderr
    assert filled(jobs) == [({"big": 1}, 34), ({"two": 3}, 7), ({"one": 1}, 4)]


def test_a_place_left_over_halves_a_job_of_one_set(tmp_path):
    result, jobs = deal(tmp_path, sets(("big", 1, 1000), ("small", 4, 100)), shards="3")

    assert result.returncode == 0, result.stdout + result.stderr
    assert filled(jobs) == [({"big": 1}, 34), ({"small": 2}, 6), ({"small": 2}, 6)]


# In the two tests below, a set kept whole takes the room that a later set
# needs, at a capacity where the jobs fill when sets are split.


def test_keeping_sets_whole_does_not_stop_the_step(tmp_path):
    """With only the sets kept whole, 240 jobs come out at 121 minutes."""
    of = [(f"three{i}", 3, 2400) for i in range(79)]
    of += [("two", 2, 2400), ("ten", 10, 600), ("one", 1, 1440)]

    result, jobs = deal(tmp_path, sets(*of))

    assert result.returncode == 0, result.stdout + result.stderr
    assert len(jobs) == 240
    assert sum(len(job["rows"]) for job in jobs) == 250
    assert longest(jobs) == 101


def test_keeping_sets_whole_does_not_make_the_longest_job_longer(tmp_path):
    """With only the sets kept whole, 21 minutes."""
    result, jobs = deal(tmp_path,
                        sets(("ten", 10, 100), ("one", 1, 240), ("left", 3, 400), ("right", 3, 400)),
                        shards="7")

    assert result.returncode == 0, result.stdout + result.stderr
    assert len(jobs) == 7
    assert sum(len(job["rows"]) for job in jobs) == 17
    assert longest(jobs) == 17


def test_the_step_does_not_stop_where_the_jobs_fill_at_120_minutes(tmp_path):
    """238 rows fill a job each, and four sets the last two jobs, at 7020 and
    7120 s. Halving from the top passes that by and ends at 124 minutes."""
    four = sets(("many", 7, 200), ("one", 1, 800), ("big", 1, 2900), ("six", 6, 700))

    result, jobs = deal(tmp_path, alike(238, 3580) + four)

    assert result.returncode == 0, result.stdout + result.stderr
    assert len(jobs) == 240
    assert sum(len(job["rows"]) for job in jobs) == 253
    assert longest(jobs) == 120


def test_a_limit_the_halving_ends_within_changes_nothing():
    """Asked of the script itself, no listing being known that shows it through
    the step. Halving from the top ends at 4920 s, and halving from the 5220 s
    given would end at 5120."""
    spec = importlib.util.spec_from_file_location("deal_mutation_rows", SCRIPT)
    script = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(script)
    of = sets(("a", 3, 700), ("b", 3, 700), ("c", 1, 500), ("d", 5, 500), ("e", 3, 900))
    rows, _ = script.read_costs([line + "\n" for line in of])

    jobs = script.deal(rows, 3, limit=5220)

    assert jobs == script.deal(rows, 3)
    assert script.job_seconds(jobs[0]) == 4920


def test_one_very_slow_set_does_not_take_the_other_rows_with_it(tmp_path):
    listing = [row("slow", 3000, "slow.sh")]
    listing += [row(f"row-{i}", 60, "a.sh") for i in range(1, 100)]

    result, jobs = deal(tmp_path, listing, shards="4")

    assert_dealt(result, jobs, ["slow", *registry(99)], 4)
    assert jobs[0]["rows"] == ["slow"]


def test_every_row_is_dealt_once_whatever_the_times_are(tmp_path):
    """Mixed times and sets, and rows that run nothing, which are dealt all the
    same."""
    listing = [row(f"row-{i}", 14 + (i * 137) % 900, f"f{i % 11}.sh") for i in range(1, 300)]
    listing += [row(f"row-{i}", 0, None) for i in range(300, 306)]

    result, jobs = deal(tmp_path, listing)

    assert_dealt(result, jobs, registry(305), 40)
    assert longest(jobs) <= 120


def test_a_file_with_no_time_is_named_and_its_rows_are_dealt(tmp_path):
    listing = alike(3, 150, files="new.sh") + ["untimed\tnew.sh\t150", "untimed\tother.sh\t150"]

    result, jobs = deal(tmp_path, listing)

    assert_dealt(result, jobs, registry(3), 3)
    assert [line for line in result.stdout.splitlines() if line.startswith("::warning::")] == [
        "::warning::no time in the table of mutate-hooks.sh for "
        "new.sh (counted at 150 s), other.sh (counted at 150 s)"
    ]


def test_the_plan_says_each_jobs_rows_and_calculated_minutes(tmp_path):
    result, jobs = deal(tmp_path, [row("one", 600, "a.sh"), row("two", 60, "b.sh")])

    assert result.returncode == 0, result.stdout + result.stderr
    assert result.stdout.splitlines() == [
        "2 rows into 2 shards",
        "longest job calculated at 21 minutes",
        "shard 1: 21 minutes: one",
        "shard 2: 3 minutes: two",
    ]
    assert [(job["rows"], job["minutes"]) for job in jobs] == [(["one"], 21), (["two"], 3)]


def test_the_same_listing_gives_the_same_dealing(tmp_path):
    listing = [row(f"row-{i}", 60 + i % 5, f"f{i % 7}.sh") for i in range(1, 200)]
    first, second = tmp_path / "first", tmp_path / "second"
    first.mkdir()
    second.mkdir()

    assert deal(first, listing)[1] == deal(second, listing)[1]


def test_a_listing_that_fails_part_way_stops_the_step(tmp_path):
    """The rows it printed before failing are not dealt as the registry. The
    runner's shell has no `pipefail` of its own."""
    result, jobs = deal(tmp_path, alike(5, 60), status=1)

    assert result.returncode != 0
    assert jobs is None


def test_a_listing_with_no_rows_stops_the_step(tmp_path):
    result, jobs = deal(tmp_path, [])

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == ["::error::--costs named no rows"]


def test_a_line_that_is_not_understood_stops_the_step(tmp_path):
    """Not skipped: it may have been a row."""
    result, jobs = deal(tmp_path, [row("one"), "row\ttwo\t60"])

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == [
        "::error::--costs printed a line that is neither a row nor untimed: 'row\\ttwo\\t60\\n'"
    ]


def test_chosen_rows_are_dealt_and_no_other(tmp_path):
    """Their number, not the registry's size, caps the jobs, and a row asked
    for twice is dealt once."""
    result, jobs = deal(tmp_path, alike(1000, 60), selected="row-5 row-3 row-5")

    assert_dealt(result, jobs, ["row-3", "row-5"], 2)


def test_a_row_that_is_not_in_the_registry_is_refused(tmp_path):
    result, jobs = deal(tmp_path, alike(5, 60), selected="row-3 row-9999")

    assert result.returncode == 1
    assert jobs is None
    assert errors(result) == ["::error::not rows of the registry: row-9999"]


def test_rows_of_blanks_only_deal_nothing(tmp_path):
    """Not an empty matrix written with a zero exit."""
    result, jobs = deal(tmp_path, alike(5, 60), selected="   ")

    assert result.returncode == 1
    assert jobs is None


@pytest.mark.parametrize(("listing", "selected"), [
    (alike(5, 60), "--whole-suite row-1"),
    ([row("--whole-suite"), row("row-1")], ""),
])
def test_the_harness_is_never_handed_an_option_as_a_row(tmp_path, listing, selected):
    """The jobs are dealt by what a row takes with its own files. With the whole
    suite for each row they would be far too long."""
    result, jobs = deal(tmp_path, listing, selected=selected)

    assert result.returncode == 1
    assert jobs is None


@pytest.mark.parametrize(("rows", "shards", "count"), [
    (100, "7", 7),
    (892, "40", 40),
    (300, "240", 240),
    (5, "240", 5),
    # Past what the calculation can deal, a number given by hand still works.
    (4561, "240", 240),
])
def test_a_number_given_by_hand_is_used(tmp_path, rows, shards, count):
    result, jobs = deal(tmp_path, alike(rows, 60, files="a.sh"), shards=shards)

    assert_dealt(result, jobs, registry(rows), count)


def test_a_number_given_by_hand_stands_however_long_its_jobs_are(tmp_path):
    result, jobs = deal(tmp_path, alike(6, HALF_A_LIMIT), shards="2")

    assert_dealt(result, jobs, registry(6), 2)
    assert longest(jobs) > 120


@pytest.mark.parametrize(("shards", "message"), [
    ("241", "::error::shards is not 1 to 240: 241"),
    ("0", "::error::shards is not 1 to 240: 0"),
    ("4o", "::error::shards is not a number: 4o"),
])
def test_a_number_out_of_range_is_refused(tmp_path, shards, message):
    result, jobs = deal(tmp_path, alike(100, 60), shards=shards)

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
        "        description: 'How many parallel jobs, 1 to 240; empty to calculate it from the times of the rows'",
        "        required: false",
    ]


def test_the_step_has_no_fallback_number():
    """A pull request run has no inputs, so this line is what the gate reads."""
    step = step_lines("deal")
    assert step[:step.index("        run: |")][-3:] == [
        "        env:",
        "          ROWS: ${{ inputs.rows }}",
        "          SHARDS: ${{ inputs.shards }}",
    ]


def test_the_harness_runs_the_rows_with_their_own_files():
    """`--whole-suite` would make each job far longer than it was dealt for."""
    script = run_block("run the shard's rows")

    assert "bash -c 'exec bash hooks/mutate-hooks.sh -v $ROWS'" in script
    assert not [line for line in lines() if "--whole-suite" in line and not line.lstrip().startswith("#")]


# 175 minutes are 10500 s.
@pytest.mark.parametrize(("took", "warnings"), [
    (10500, []),
    (10501, ["::warning::shard 3 took 176 minutes, calculated at 75"]),
    (20400, ["::warning::shard 3 took 340 minutes, calculated at 75"]),
])
def test_a_job_above_175_minutes_says_so_and_stays_as_it_was(tmp_path, took, warnings):
    fake = tmp_path / "date"
    fake.write_text(f"#!/bin/sh\necho {1000 + took}\n")
    fake.chmod(0o755)
    env = {**os.environ, "PATH": f"{tmp_path}:{os.environ['PATH']}",
           "SHARD": "3", "CALCULATED": "75", "STARTED": "1000"}

    result = run_script(run_block("warn about a job that took long"), env, cwd=tmp_path)

    assert result.returncode == 0, result.stdout + result.stderr
    assert result.stdout.splitlines() == warnings


def test_a_job_with_no_start_noted_warns_of_nothing(tmp_path):
    env = {**os.environ, "SHARD": "3", "CALCULATED": "75", "STARTED": ""}

    result = run_script(run_block("warn about a job that took long"), env, cwd=tmp_path)

    assert (result.returncode, result.stdout) == (0, "")


def test_the_warning_is_given_for_a_job_that_failed_too():
    step = step_lines("warn about a job that took long")

    assert step[1] == "        if: always()"
    assert step[2:6] == [
        "        env:",
        "          SHARD: ${{ matrix.shard }}",
        "          CALCULATED: ${{ matrix.minutes }}",
        "          STARTED: ${{ steps.started.outputs.at }}",
    ]


def test_the_start_is_noted_before_anything_else_in_the_job():
    all_lines = lines()
    job = all_lines[all_lines.index("  mutate:"):]
    first = job.index("    steps:") + 1

    assert job[first:first + 3] == [
        "      - name: note when the job started",
        "        id: started",
        '        run: echo "at=$(date +%s)" >> "$GITHUB_OUTPUT"',
    ]
