### AG-1.5
- text: The group `pytest-via-uv-group.sh` pins pytest to is the project's
  `uv_groups.test`, and the group `alembic-via-uv-group.sh` pins Alembic to is
  its `uv_groups.migrations`. In a project declaring `check.suite` as its test
  group, `uv run --group check.suite pytest` is permitted, and `--group test`
  is refused, as is `--group checkXsuite`, whose `X` stands where the `.` is.
  Every refusal names the declared group. A group that is not declared
  switches its guard off: there, bare `pytest`, `uvx pytest` and bare
  `alembic` are permitted, and a project with no file switches both guards
  off. A project whose file cannot be read refuses every call either hook
  sees, `ls` among them.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it feeds both hooks tool calls in fixture projects, each
  with a configuration of its own or none
- note: The guard switched off is a decision of record, in
  docs/configuration.md: a guard requiring a group that the repository does
  not have would refuse every run of the tool there. Clause-and-effect
  declares both groups, under their old names, which is the host's
  configuration, so every other check of the two hooks pins the same rules
  as before.
- generated: checks/AG-1.sh
