### AG-1.6
- text: `report-stale-branches.sh` reports on the project it is handed as
  `CLAUDE_PROJECT_DIR`, or on the working directory where that is unset --
  where `cs_config` reads the configuration from -- and not on the directory
  two levels above where the file stands, which installed as a plugin is the
  plugin's and no repository. A copy standing outside any repository reports
  on the repository it is handed; one standing in a repository, handed no
  project, reports on its working directory; and one handed a directory that
  is not there says the branches were not read, naming it, and exits 0.
- from: AG-1
- kind: defect-permitting
- status: active
- direction: static: it runs copies of the report standing where their
  grandparent is not the project, through report_says
- note: Every other run of the report stands its copy at
  `<project>/.claude/hooks/`, clause-and-effect's layout, and report_says hands
  it that grandparent as its project; a report that read its own location
  passes all of them, and fails here.
- generated: checks/AG-1.sh
