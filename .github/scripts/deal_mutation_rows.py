#!/usr/bin/env python3
"""Deal the rows of the mutation registry into the jobs of mutations.yml (AG-312).

Reads what `hooks/mutate-hooks.sh --costs` prints on stdin, and writes the
matrix to `$GITHUB_OUTPUT`. `ROWS` names the rows to deal, empty for all of
them, and `SHARDS` a number of jobs given by hand, empty to calculate it.

THE RULE (decided by Bertan, 2026-12-30). Rows are dealt by the time they take,
and rows with the same check files are kept together, so that they share a
healthy run. There are 40 jobs while the longest is calculated at 120 minutes or
less, and above that the next full set of 40, up to 240, and never more jobs
than rows. When 240 are not enough the run stops: the jobs are not quietly made
longer.

WHAT A JOB IS CALCULATED TO TAKE is what every job pays, its rows' runs, and one
healthy run for each distinct set of check files among them. A run of a set
takes what one row of that set does, and what every run pays is part of it.
"""
import json
import os
import re
import sys
from typing import NamedTuple, Optional

# The jobs a GitHub Pro account runs at the same time. Jobs above that wait, and
# waiting does not count towards a job's 350 minutes.
PLACES = 40
# The last full set of places within GitHub's 256 jobs of one matrix.
MAX_JOBS = 256 // PLACES * PLACES
# The longest a job may be calculated to take. A job is stopped at 350 minutes,
# so the times may be far out of date before one gets there.
LIMIT_MINUTES = 120
# What every job pays beside its runs: checkout, the credential check, upload.
JOB_SECONDS = 20


class Row(NamedTuple):
    number: int           # the row's place among the rows being dealt
    name: str
    seconds: int          # what one run of its files takes, 0 where it runs none
    files: Optional[str]  # its check files, None where it runs none


class Refused(Exception):
    pass


def read_costs(lines):
    """The rows, and a (file, seconds) for each file counted without a time."""
    rows, untimed = [], []
    for line in lines:
        if line == "\n":  # what the step's `printf` makes of an empty listing
            continue
        fields = line.rstrip("\n").split("\t")
        if fields[0] == "row" and len(fields) == 4:
            files = None if fields[3] == "-" else fields[3]
            rows.append(Row(len(rows), fields[1], int(fields[2]), files))
        elif fields[0] == "untimed" and len(fields) == 3:
            untimed.append((fields[1], int(fields[2])))
        else:
            raise Refused(f"--costs printed a line that is neither a row nor untimed: {line!r}")
    if not rows:
        raise Refused("--costs named no rows")
    return rows, untimed


def job_seconds(job):
    healthy = {row.files: row.seconds for row in job if row.files}
    return JOB_SECONDS + sum(row.seconds for row in job) + sum(healthy.values())


def grouped(rows):
    """The rows by their check files, the set with the most work first, and the
    rows of one set in the order of the registry. Rows that run nothing are a
    set of their own."""
    groups = {}
    for row in rows:
        groups.setdefault(row.files, []).append(row)

    def work(files):
        group = groups[files]
        healthy = group[0].seconds if files else 0
        return (-(healthy + sum(row.seconds for row in group)), files or "")

    return [(files, sorted(groups[files], key=lambda row: (-row.seconds, row.number)))
            for files in sorted(groups, key=work)]


def pack(groups, count, capacity, whole_sets):
    """At most `count` jobs, none calculated above `capacity` seconds, or None.

    A set is split over the jobs with room, the fullest first. With `whole_sets`
    it goes whole instead, into the fullest job that holds all of it or into a
    new job while there are fewer than `count`, and is split only where neither
    can take it.
    """
    jobs, loads = [], []
    for files, group in groups:
        healthy = group[0].seconds if files else 0
        if whole_sets:
            whole = healthy + sum(row.seconds for row in group)
            holds = [j for j in range(len(jobs)) if loads[j] + whole <= capacity]
            if not holds and len(jobs) < count and JOB_SECONDS + whole <= capacity:
                jobs.append([])
                loads.append(JOB_SECONDS)
                holds = [len(jobs) - 1]
            if holds:
                j = max(holds, key=lambda j: (loads[j], -j))
                jobs[j].extend(group)
                loads[j] += whole
                continue
        left, tried = group, set()
        while left:
            untried = [j for j in range(len(jobs)) if j not in tried]
            fits = [j for j in untried if loads[j] + healthy + left[0].seconds <= capacity]
            if fits:
                j = max(fits, key=lambda j: (loads[j], -j))
            elif len(jobs) < count:
                jobs.append([])
                loads.append(JOB_SECONDS)
                j = len(jobs) - 1
            else:
                return None
            tried.add(j)
            paid, rest = 0, []
            for row in left:
                added = row.seconds + (0 if paid else healthy)
                if loads[j] + added <= capacity:
                    jobs[j].append(row)
                    loads[j] += added
                    paid = 1
                else:
                    rest.append(row)
            left = rest
            if not jobs[j]:
                return None
    return jobs


def packed(groups, count, capacity):
    """`pack` with sets kept whole, and where that gives None, with them split:
    a set kept whole can take the room that a later one needs."""
    jobs = pack(groups, count, capacity, whole_sets=True)
    return jobs if jobs is not None else pack(groups, count, capacity, whole_sets=False)


def halved(groups, count, high):
    """A capacity `packed` fills, by halving downwards from `high`, which is one.
    Not always the smallest: a greedy packing can fill a capacity and not a
    larger one."""
    low = 0
    while low < high:
        middle = (low + high) // 2
        if packed(groups, count, middle) is None:
            low = middle + 1
        else:
            high = middle
    return high


def deal(rows, count, limit=None):
    """The rows in exactly `count` jobs, none of them empty, with the longest as
    short as this finds. Where halving ends above `limit` although the jobs fill
    at `limit` itself, it is done again from there. `count` is no more than the
    rows. An empty job would be handed to the harness as no row named, which runs
    the whole registry."""
    groups = grouped(rows)
    capacity = halved(groups, count, JOB_SECONDS + 2 * sum(row.seconds for row in rows))
    if limit is not None and capacity > limit and packed(groups, count, limit) is not None:
        capacity = halved(groups, count, limit)
    jobs = packed(groups, count, capacity)
    # Places left over: the longest job of more than one row is divided, by
    # taking its set with the most work out whole, or by halving where it holds
    # one set only. Neither part takes more than the job did.
    while len(jobs) < count:
        longest = max((j for j in range(len(jobs)) if len(jobs[j]) > 1),
                      key=lambda j: (job_seconds(jobs[j]), -j))
        held = [group for _, group in grouped(jobs[longest])]
        if len(held) == 1:
            half = len(held[0]) // 2
            held = [held[0][:half], held[0][half:]]
        jobs[longest] = [row for group in held[1:] for row in group]
        jobs.append(held[0])
    jobs = [sorted(job, key=lambda row: row.number) for job in jobs]
    return sorted(jobs, key=lambda job: (-job_seconds(job), job[0].number))


def minutes(seconds):
    return (seconds + 59) // 60


def calculated(rows):
    """The rows dealt into the number of jobs the rule gives."""
    for places in range(PLACES, MAX_JOBS + 1, PLACES):
        count = min(places, len(rows))
        jobs = deal(rows, count, LIMIT_MINUTES * 60)
        longest = job_seconds(jobs[0])
        if longest <= LIMIT_MINUTES * 60:
            return jobs
        if count == len(rows):
            break
    raise Refused(
        f"the longest job is calculated at {minutes(longest)} minutes with {count} jobs "
        f"for {len(rows)} rows, above the {LIMIT_MINUTES} a job may be dealt")


def chosen(rows, selected):
    """The rows `ROWS` names, in the order of the registry, each once."""
    if not selected:
        return rows
    asked = selected.split()
    if not asked:
        raise Refused("rows holds no row ID")
    known = {row.name for row in rows}
    unknown = [name for name in asked if name not in known]
    if unknown:
        raise Refused("not rows of the registry: " + " ".join(unknown))
    asked = set(asked)
    kept = [row for row in rows if row.name in asked]
    return [row._replace(number=number) for number, row in enumerate(kept)]


def given(shards):
    if not re.fullmatch("[0-9]+", shards):
        raise Refused(f"shards is not a number: {shards}")
    if not 1 <= int(shards) <= MAX_JOBS:
        raise Refused(f"shards is not 1 to {MAX_JOBS}: {shards}")
    return int(shards)


def main():
    try:
        rows, untimed = read_costs(sys.stdin)
        rows = chosen(rows, os.environ.get("ROWS", ""))
        # An ID the harness would take for an option is not handed to it.
        options = [row.name for row in rows if row.name.startswith("-")]
        if options:
            raise Refused("row IDs that begin with a dash: " + " ".join(options))
        shards = os.environ.get("SHARDS", "")
        jobs = deal(rows, min(given(shards), len(rows))) if shards else calculated(rows)
    except Refused as refusal:
        print(f"::error::{refusal}")
        return 1

    if untimed:
        print("::warning::no time in the table of mutate-hooks.sh for "
              + ", ".join(f"{name} (counted at {seconds} s)" for name, seconds in untimed))
    print(f"{len(rows)} rows into {len(jobs)} shards")
    print(f"longest job calculated at {minutes(job_seconds(jobs[0]))} minutes")
    include = [{"shard": shard,
                "rows": " ".join(row.name for row in job),
                "minutes": minutes(job_seconds(job))}
               for shard, job in enumerate(jobs, 1)]
    for job in include:
        print(f"shard {job['shard']}: {job['minutes']} minutes: {job['rows']}")
    with open(os.environ["GITHUB_OUTPUT"], "a") as output:
        output.write("matrix=" + json.dumps({"include": include}, separators=(",", ":")) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
