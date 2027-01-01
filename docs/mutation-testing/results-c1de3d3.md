# AG-311: each row against its own check files, compared with the whole suite

This run: [53179817630](https://github.com/bgunyel/agent-guards/actions/runs/53179817630), the whole registry at `c1de3d3`, each row against its own check files.
Reference: [52480013159](https://github.com/bgunyel/agent-guards/actions/runs/52480013159), the whole registry at `2b36e40`, each row against the whole suite.

Rows with a different outcome: 0. Rows in the reference only: 0. Rows in this run only: 0.
Rows that were caught only through a check in another file: none.

| | Reference | This run |
|---|---|---|
| Rows | 1,125: 1,123 `caught`, 1 `survived`, 1 `did-not-apply` | the same |
| Shard jobs | 80 | 80 |
| Machine time, summed over the jobs | 16,194 min | 3,219 min (0.20 of the reference) |
| Longest job | 259 min | 77 min |
| Runs of a mutated copy | 1,124 | 1,124 |
| Runs of an unmutated copy | 80, one per job | 565, one per distinct set of files in each job |

Shard 65 of this run lost its runner (a shutdown signal) and was re-run; its
rows and time here are from the second attempt, and the 47 minutes of the lost
job are not counted. The table of rows says which check files each row ran.

| Row | Reference | This run | Check files |
|---|---|---|---|
| `a-new-refusal-arm-nothing-reads` | caught | caught | GH-181.sh GH-185.sh unsplit.sh |
| `a-new-refusal-arm-sharing-a-line` | caught | caught | GH-181.sh GH-185.sh unsplit.sh |
| `a-writer-wrapped-after-a-separator` | caught | caught | GH-181.sh |
| `a-writer-wrapped-and-called-twice` | caught | caught | GH-181.sh |
| `a-writer-wrapped-by-an-indented-keyword` | caught | caught | GH-181.sh |
| `a-writer-wrapped-on-one-line` | caught | caught | GH-181.sh |
| `a-writer-wrapped-under-a-name-with-a-hyphen` | caught | caught | GH-181.sh |
| `a-writer-wrapped-with-a-blank-in-its-parentheses` | caught | caught | GH-181.sh |
| `an-arm-a-false-heredoc-opener-hides` | caught | caught | GH-182.sh |
| `anchor-validity-not-checked` | caught | caught | unsplit.sh |
| `ansi-hex-escape-not-decoded` | caught | caught | GH-166.sh unsplit.sh |
| `ansi-quote-not-read-as-quoting` | caught | caught | GH-166.sh |
| `any-branch-pushable` | caught | caught | GH-166.sh GH-273.sh unsplit.sh |
| `api-read-taken-for-a-write` | caught | caught | unsplit.sh |
| `append-only-reads-no-bash-join` | caught | caught | GH-156.sh |
| `append-only-reads-only-the-joined-text` | caught | caught | GH-156.sh |
| `append-only-reads-only-the-raw-text` | caught | caught | GH-156.sh |
| `awk-status-read-as-two` | caught | caught | unsplit.sh |
| `backslash-in-control-words` | caught | caught | unsplit.sh |
| `backslash-in-separators` | caught | caught | unsplit.sh |
| `bare-push-refusal-drops-the-branch` | caught | caught | GH-118.sh GH-144.sh unsplit.sh |
| `bare-pytest-permitted` | caught | caught | unsplit.sh |
| `base-admits-main-outright` | caught | caught | GH-118.sh GH-166.sh GH-202.sh unsplit.sh |
| `base-lookup-admits-any-dev-ref` | caught | caught | GH-144.sh unsplit.sh |
| `base-lookup-never-finds-a-branch` | caught | caught | GH-144.sh unsplit.sh |
| `base-lookup-not-version-sorted` | caught | caught | GH-144.sh unsplit.sh |
| `base-lookup-read-once-per-base` | caught | caught | GH-144.sh |
| `base-lookup-reads-the-short-name` | caught | caught | GH-144.sh unsplit.sh |
| `base-lookup-refuses-when-it-cannot-read` | caught | caught | GH-144.sh unsplit.sh |
| `base-pattern-admits-main` | caught | caught | GH-118.sh GH-144.sh GH-166.sh unsplit.sh |
| `base-reason-reset-by-a-passing-base` | caught | caught | GH-144.sh |
| `base-refusal-drops-the-fetch-remedy` | caught | caught | GH-144.sh |
| `base-refusal-drops-the-remedy-spelling` | caught | caught | GH-118.sh GH-144.sh GH-181.sh GH-185.sh unsplit.sh |
| `base-refusal-drops-the-rule-sentence` | caught | caught | GH-118.sh GH-144.sh GH-181.sh GH-185.sh unsplit.sh |
| `base-refusal-drops-the-spelling` | caught | caught | GH-118.sh GH-144.sh unsplit.sh |
| `base-remedy-offered-to-main` | caught | caught | GH-144.sh |
| `bash-guard-unbounded-on-the-left` | caught | caught | GH-159.sh |
| `bracket-opens-a-collating-element` | caught | caught | unsplit.sh |
| `c-escape-takes-the-next-character` | caught | caught | GH-166.sh unsplit.sh |
| `cited-entry-that-does-not-exist` | caught | caught | GH-223.sh |
| `close-paren-not-a-separator` | caught | caught | unsplit.sh |
| `command-with-no-git-is-asked-anyway` | caught | caught | AG-258.sh |
| `command-word-not-reduced` | caught | caught | unsplit.sh |
| `commit-refusal-drops-the-stash-advice` | caught | caught | AG-258.sh unsplit.sh |
| `config-bash-permitted` | caught | caught | AG-1.sh |
| `config-check-absent-folder-passes` | caught | caught | AG-8.sh |
| `config-check-fail-exits-0` | caught | caught | AG-8.sh |
| `config-check-group-read-from-project` | caught | caught | AG-8.sh |
| `config-check-marketplace-any-repo` | caught | caught | AG-8.sh |
| `config-check-plugin-set-at-all` | caught | caught | AG-8.sh |
| `config-check-verdict-ignored` | caught | caught | AG-8.sh |
| `config-edit-permitted` | caught | caught | AG-1.sh |
| `config-exception-empty-reason-accepted` | caught | caught | AG-283.sh |
| `config-exception-key-shown` | caught | caught | AG-283.sh |
| `config-exception-pattern-accepted` | caught | caught | AG-283.sh |
| `config-exception-twice-accepted` | caught | caught | AG-283.sh |
| `config-exception-unknown-key-accepted` | caught | caught | AG-283.sh |
| `config-exceptions-not-answered` | caught | caught | AG-283.sh |
| `config-long-key-shown` | caught | caught | AG-283.sh |
| `config-unknown-key-shown` | caught | caught | AG-283.sh |
| `continuation-exempts-the-whole-line` | caught | caught | AG-258.sh |
| `continuation-read-as-the-last-argument` | caught | caught | AG-258.sh |
| `continuation-refused` | caught | caught | AG-258.sh |
| `control-word-validity-not-checked` | caught | caught | unsplit.sh |
| `control-words-not-admitted-by-anchor` | caught | caught | unsplit.sh |
| `control-words-not-stripped` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `cut-span-at-line-end-always-refused` | caught | caught | unsplit.sh |
| `dash-in-separators` | caught | caught | unsplit.sh |
| `decision-load-guard-drops-what-it-cannot-tell` | caught | caught | AG-284.sh GH-118.sh GH-144.sh GH-156.sh GH-181.sh GH-185.sh unsplit.sh |
| `decision-refusal-drops-what-stays-allowed` | caught | caught | GH-118.sh GH-144.sh GH-181.sh GH-185.sh unsplit.sh |
| `degraded-report-hides-a-failed-fetch` | caught | caught | unsplit.sh |
| `dev-branch-measured-by-short-name` | caught | caught | GH-144.sh unsplit.sh |
| `dev-branch-needs-two-digits` | caught | caught | AG-258.sh unsplit.sh |
| `dev-branch-not-version-sorted` | caught | caught | GH-144.sh unsplit.sh |
| `dev-branch-read-by-short-name` | caught | caught | GH-144.sh unsplit.sh |
| `dev-commit-permitted` | caught | caught | AG-258.sh unsplit.sh |
| `dev-judging-asks-only-a-bare-git` | caught | caught | AG-258.sh unsplit.sh |
| `dev-judging-asks-only-the-first-command` | caught | caught | AG-258.sh unsplit.sh |
| `dev-judging-stops-after-a-push` | caught | caught | AG-258.sh unsplit.sh |
| `dev-judging-stops-after-another-writer` | caught | caught | AG-258.sh unsplit.sh |
| `dev-other-writers-permitted` | caught | caught | AG-258.sh unsplit.sh |
| `dev-refusal-based-on-the-branch-stood-on` | caught | caught | AG-258.sh unsplit.sh |
| `dev-refusal-drops-its-reason` | caught | caught | AG-258.sh unsplit.sh |
| `dev-refusal-names-the-continuation` | caught | caught | AG-258.sh unsplit.sh |
| `dev-writer-list-drops-am` | caught | caught | AG-258.sh unsplit.sh |
| `doc-hook-function-not-named` | caught | caught | unsplit.sh |
| `edit-guard-anchored-to-the-root` | caught | caught | GH-157.sh GH-159.sh |
| `edit-readme-exempt-at-any-depth` | caught | caught | AG-248.sh |
| `edit-readme-exempt-by-a-name-prefix` | caught | caught | AG-248.sh |
| `edit-readme-exempt-by-its-own-folder-alone` | caught | caught | AG-248.sh |
| `emptiness-not-named` | caught | caught | unsplit.sh |
| `empty-span-read-as-value` | caught | caught | unsplit.sh |
| `env-bypass-any-dot-pattern-refused` | caught | caught | AG-284.sh |
| `env-bypass-array-as-option-value-permitted` | caught | caught | AG-284.sh |
| `env-bypass-assigned-folder-not-resolved` | caught | caught | AG-284.sh |
| `env-bypass-assigned-installer-not-spelled` | caught | caught | AG-284.sh |
| `env-bypass-assigned-value-not-split` | caught | caught | AG-284.sh |
| `env-bypass-assigned-variable-only-for-folders` | caught | caught | AG-284.sh |
| `env-bypass-backstop-dropped` | caught | caught | AG-284.sh |
| `env-bypass-backstop-n-wants-a-blank` | caught | caught | AG-284.sh |
| `env-bypass-cd-not-followed` | caught | caught | AG-284.sh |
| `env-bypass-clone-abbreviation-unread` | caught | caught | AG-284.sh |
| `env-bypass-clone-cluster-unread` | caught | caught | AG-284.sh |
| `env-bypass-clone-config-permitted` | caught | caught | AG-284.sh |
| `env-bypass-clustered-empty-environment-unseen` | caught | caught | AG-284.sh |
| `env-bypass-clustered-unset-unseen` | caught | caught | AG-284.sh |
| `env-bypass-command-line-key-case-kept` | caught | caught | AG-284.sh |
| `env-bypass-commands-that-commit-unlisted` | caught | caught | AG-284.sh |
| `env-bypass-config-edit-permitted` | caught | caught | AG-284.sh |
| `env-bypass-config-env-attached-permitted` | caught | caught | AG-284.sh |
| `env-bypass-config-key-case-kept` | caught | caught | AG-284.sh |
| `env-bypass-config-reads-refused` | caught | caught | AG-284.sh |
| `env-bypass-config-writes-permitted` | caught | caught | AG-284.sh |
| `env-bypass-environment-variables-permitted` | caught | caught | AG-284.sh |
| `env-bypass-folder-pattern-unmatched` | caught | caught | AG-284.sh |
| `env-bypass-gh-clone-config-permitted` | caught | caught | AG-284.sh |
| `env-bypass-global-option-values-unskipped` | caught | caught | AG-284.sh |
| `env-bypass-hidden-config-permitted` | caught | caught | AG-284.sh |
| `env-bypass-installer-permitted` | caught | caught | AG-284.sh |
| `env-bypass-killed-check-permitted` | caught | caught | AG-284.sh |
| `env-bypass-load-guard-short` | caught | caught | AG-284.sh |
| `env-bypass-long-option-value-counted` | caught | caught | AG-284.sh |
| `env-bypass-message-read-as-options` | caught | caught | AG-284.sh |
| `env-bypass-n-refused-on-push-and-merge` | caught | caught | AG-284.sh |
| `env-bypass-naming-the-installer-runs-it` | caught | caught | AG-284.sh |
| `env-bypass-no-python-folder-pattern-unseen` | caught | caught | AG-284.sh |
| `env-bypass-no-python-permitted` | caught | caught | AG-284.sh |
| `env-bypass-no-python-refuses-any-pattern` | caught | caught | AG-284.sh |
| `env-bypass-no-verify-permitted` | caught | caught | AG-284.sh |
| `env-bypass-own-clock-permits` | caught | caught | AG-284.sh |
| `env-bypass-paths-after-the-separator-counted` | caught | caught | AG-284.sh |
| `env-bypass-payload-environment-dropped` | caught | caught | AG-284.sh |
| `env-bypass-payload-not-judged` | caught | caught | AG-284.sh |
| `env-bypass-perl-digit-hides-in-place` | caught | caught | AG-284.sh |
| `env-bypass-quoted-pattern-expanded` | caught | caught | AG-284.sh |
| `env-bypass-section-changes-permitted` | caught | caught | AG-284.sh |
| `env-bypass-settings-folder-permitted` | caught | caught | AG-284.sh |
| `env-bypass-short-n-permitted` | caught | caught | AG-284.sh |
| `env-bypass-short-option-value-counted` | caught | caught | AG-284.sh |
| `env-bypass-spellings-not-sent-to-the-reader` | caught | caught | AG-284.sh |
| `env-bypass-traced` | caught | caught | AG-284.sh |
| `env-bypass-unwritten-git-argument-permitted` | caught | caught | AG-284.sh |
| `env-bypass-variable-with-an-operator-unread` | caught | caught | AG-284.sh |
| `env-bypass-wrapper-permitted` | caught | caught | AG-284.sh |
| `env-edit-bare-config-permitted` | caught | caught | AG-284.sh |
| `env-edit-git-folder-config-permitted` | caught | caught | AG-284.sh |
| `env-edit-linked-user-config-permitted` | caught | caught | AG-284.sh |
| `env-edit-links-not-followed` | caught | caught | AG-284.sh |
| `env-edit-named-global-config-permitted` | caught | caught | AG-284.sh |
| `env-edit-settings-folder-permitted` | caught | caught | AG-284.sh |
| `env-edit-xdg-config-permitted` | caught | caught | AG-284.sh |
| `env-gh-address-name-refused` | caught | caught | AG-284.sh |
| `env-gh-address-value-permitted` | caught | caught | AG-284.sh |
| `env-gh-agent-task-description-not-text` | caught | caught | AG-284.sh |
| `env-gh-agent-task-other-names-unread` | caught | caught | AG-284.sh |
| `env-gh-agent-task-unread` | caught | caught | AG-284.sh |
| `env-gh-alias-of-create-unread` | caught | caught | AG-284.sh |
| `env-gh-api-array-permitted` | caught | caught | AG-284.sh |
| `env-gh-api-read-compared` | caught | caught | AG-284.sh |
| `env-gh-api-surplus-permitted` | caught | caught | AG-284.sh |
| `env-gh-api-unknown-value-counted-as-surplus` | caught | caught | AG-284.sh |
| `env-gh-api-unwritten-word-permitted` | caught | caught | AG-284.sh |
| `env-gh-array-permitted` | caught | caught | AG-284.sh |
| `env-gh-artifact-command-unread` | caught | caught | AG-284.sh |
| `env-gh-artifact-download-unseen` | caught | caught | AG-284.sh |
| `env-gh-artifact-file-not-read` | caught | caught | AG-284.sh |
| `env-gh-artifact-link-taken-as-file` | caught | caught | AG-284.sh |
| `env-gh-artifact-name-not-text` | caught | caught | AG-284.sh |
| `env-gh-asset-unwritten-permitted` | caught | caught | AG-284.sh |
| `env-gh-awk-always-a-reader` | caught | caught | AG-284.sh |
| `env-gh-backstop-dropped` | caught | caught | AG-284.sh |
| `env-gh-cannot-check-permitted` | caught | caught | AG-284.sh |
| `env-gh-cd-does-not-unsettle-a-path` | caught | caught | AG-284.sh |
| `env-gh-close-delete-branch-unseen` | caught | caught | AG-284.sh |
| `env-gh-codespace-copy-unseen` | caught | caught | AG-284.sh |
| `env-gh-compared-only-where-it-starts` | caught | caught | AG-284.sh |
| `env-gh-control-words-not-stripped` | caught | caught | AG-284.sh |
| `env-gh-create-title-not-text` | caught | caught | AG-284.sh |
| `env-gh-develop-checkout-unseen` | caught | caught | AG-284.sh |
| `env-gh-discussion-unread` | caught | caught | AG-284.sh |
| `env-gh-download-folder-ignored` | caught | caught | AG-284.sh |
| `env-gh-download-single-file-ignored` | caught | caught | AG-284.sh |
| `env-gh-download-unseen` | caught | caught | AG-284.sh |
| `env-gh-echo-behind-xargs-taken-as-written` | caught | caught | AG-284.sh |
| `env-gh-editor-permitted` | caught | caught | AG-284.sh |
| `env-gh-env-folder-not-followed` | caught | caught | AG-284.sh |
| `env-gh-escape-next-to-gh-unseen` | caught | caught | AG-284.sh |
| `env-gh-failed-comparison-permitted` | caught | caught | AG-284.sh |
| `env-gh-file-text-not-read` | caught | caught | AG-284.sh |
| `env-gh-finding-quotes-the-text` | caught | caught | AG-284.sh |
| `env-gh-first-write-taken-as-certain` | caught | caught | AG-284.sh |
| `env-gh-folder-pattern-not-expanded` | caught | caught | AG-284.sh |
| `env-gh-folder-target-taken-as-file` | caught | caught | AG-284.sh |
| `env-gh-further-reading-tree-change-unseen` | caught | caught | AG-284.sh |
| `env-gh-further-reading-writes-unseen` | caught | caught | AG-284.sh |
| `env-gh-git-taken-to-write-anywhere` | caught | caught | AG-284.sh |
| `env-gh-graphql-file-taken-as-query` | caught | caught | AG-284.sh |
| `env-gh-graphql-input-taken-as-query` | caught | caught | AG-284.sh |
| `env-gh-graphql-query-taken-as-write` | caught | caught | AG-284.sh |
| `env-gh-grep-o-taken-as-output` | caught | caught | AG-284.sh |
| `env-gh-heredoc-substitution-unread` | caught | caught | AG-284.sh |
| `env-gh-indexed-field-taken-as-text` | caught | caught | AG-284.sh |
| `env-gh-inline-text-not-taken` | caught | caught | AG-284.sh |
| `env-gh-installed-hookspath-read-as-never` | caught | caught | AG-284.sh |
| `env-gh-killed-check-permitted` | caught | caught | AG-284.sh |
| `env-gh-limit-past-the-kill` | caught | caught | AG-284.sh |
| `env-gh-load-guard-short` | caught | caught | AG-284.sh |
| `env-gh-merge-delete-branch-unseen` | caught | caught | AG-284.sh |
| `env-gh-missing-comparison-not-asked` | caught | caught | AG-284.sh |
| `env-gh-missing-file-permitted` | caught | caught | AG-284.sh |
| `env-gh-missing-guard-program-permitted` | caught | caught | AG-284.sh |
| `env-gh-missing-settings-read-as-never` | caught | caught | AG-284.sh |
| `env-gh-never-set-up-refused` | caught | caught | AG-284.sh |
| `env-gh-no-python-loop-read-as-never` | caught | caught | AG-284.sh |
| `env-gh-no-python-permitted` | caught | caught | AG-284.sh |
| `env-gh-nothing-compared` | caught | caught | AG-284.sh |
| `env-gh-option-as-long-value-taken` | caught | caught | AG-284.sh |
| `env-gh-option-as-short-value-taken` | caught | caught | AG-284.sh |
| `env-gh-option-before-subcommand-permitted` | caught | caught | AG-284.sh |
| `env-gh-own-clock-permits` | caught | caught | AG-284.sh |
| `env-gh-parallel-arguments-permitted` | caught | caught | AG-284.sh |
| `env-gh-partly-written-query-refused` | caught | caught | AG-284.sh |
| `env-gh-path-with-a-value-shown` | caught | caught | AG-284.sh |
| `env-gh-pattern-folders-uncapped` | caught | caught | AG-284.sh |
| `env-gh-payload-write-permitted` | caught | caught | AG-284.sh |
| `env-gh-perl-digit-hides-in-place` | caught | caught | AG-284.sh |
| `env-gh-prefix-words-not-stripped` | caught | caught | AG-284.sh |
| `env-gh-project-item-text-not-text` | caught | caught | AG-284.sh |
| `env-gh-quoted-attached-command-unseen` | caught | caught | AG-284.sh |
| `env-gh-quoted-extra-argument-permitted` | caught | caught | AG-284.sh |
| `env-gh-redirect-not-a-write` | caught | caught | AG-284.sh |
| `env-gh-release-tag-and-labels-not-compared` | caught | caught | AG-284.sh |
| `env-gh-remove-milestone-on-issue-taken-as-valued` | caught | caught | AG-284.sh |
| `env-gh-remove-milestone-on-pr-taken-as-valued` | caught | caught | AG-284.sh |
| `env-gh-repo-before-group-unread` | caught | caught | AG-284.sh |
| `env-gh-revert-text-not-text` | caught | caught | AG-284.sh |
| `env-gh-rewritten-file-not-explained` | caught | caught | AG-284.sh |
| `env-gh-same-call-write-not-looked-for` | caught | caught | AG-284.sh |
| `env-gh-settings-folder-not-passed` | caught | caught | AG-284.sh |
| `env-gh-settings-folder-unreadable-read-as-never` | caught | caught | AG-284.sh |
| `env-gh-skill-writes-unseen` | caught | caught | AG-284.sh |
| `env-gh-spaced-value-taken-as-option` | caught | caught | AG-284.sh |
| `env-gh-special-file-read` | caught | caught | AG-284.sh |
| `env-gh-standard-input-text-dropped` | caught | caught | AG-284.sh |
| `env-gh-substituted-commands-not-read` | caught | caught | AG-284.sh |
| `env-gh-target-pattern-not-matched` | caught | caught | AG-284.sh |
| `env-gh-template-not-looked-for` | caught | caught | AG-284.sh |
| `env-gh-too-large-permitted` | caught | caught | AG-284.sh |
| `env-gh-traceback-shown` | caught | caught | AG-284.sh |
| `env-gh-traced` | caught | caught | AG-284.sh |
| `env-gh-tree-change-by-gh-unseen` | caught | caught | AG-284.sh |
| `env-gh-unknown-writer-not-suspected` | caught | caught | AG-284.sh |
| `env-gh-unparsed-command-permitted` | caught | caught | AG-284.sh |
| `env-gh-unquoted-argument-after-a-number` | caught | caught | AG-284.sh |
| `env-gh-unquoted-argument-alone` | caught | caught | AG-284.sh |
| `env-gh-unreadable-folder-permitted` | caught | caught | AG-284.sh |
| `env-gh-unreadable-folder-refuses-without-text` | caught | caught | AG-284.sh |
| `env-gh-unwritten-source-name` | caught | caught | AG-284.sh |
| `env-gh-unwritten-value-permitted` | caught | caught | AG-284.sh |
| `env-gh-variable-number-field-refused` | caught | caught | AG-284.sh |
| `env-gh-variable-text-field-permitted` | caught | caught | AG-284.sh |
| `env-gh-wrapped-further-reading-unasked` | caught | caught | AG-284.sh |
| `env-gh-wrapped-unreadable-subcommand-permitted` | caught | caught | AG-284.sh |
| `env-gh-wrapper-permitted` | caught | caught | AG-284.sh |
| `env-gh-written-surplus-permitted` | caught | caught | AG-284.sh |
| `env-gh-xargs-permitted` | caught | caught | AG-284.sh |
| `env-guard-a-hook-name-left-out` | caught | caught | AG-282.sh |
| `env-guard-a-key-behind-a-password-named` | caught | caught | AG-282.sh |
| `env-guard-a-name-the-brief-asked-for-left-out` | caught | caught | AG-282.sh |
| `env-guard-added-lines-not-compared` | caught | caught | AG-282.sh |
| `env-guard-address-inside-a-value-not-read` | caught | caught | AG-282.sh |
| `env-guard-address-keeps-the-separator-after-it` | caught | caught | AG-282.sh |
| `env-guard-address-left-of-an-equals-not-read` | caught | caught | AG-282.sh |
| `env-guard-address-query-not-read` | caught | caught | AG-282.sh |
| `env-guard-address-with-words-after-it-read-whole` | caught | caught | AG-282.sh |
| `env-guard-addresses-not-split` | caught | caught | AG-282.sh |
| `env-guard-another-remotes-tracking-ref-trusted` | caught | caught | AG-282.sh |
| `env-guard-any-length-is-plain-words` | caught | caught | AG-282.sh |
| `env-guard-any-number-of-words-is-plain` | caught | caught | AG-282.sh |
| `env-guard-any-scissors-line-cuts` | caught | caught | AG-282.sh |
| `env-guard-armour-lines-compared` | caught | caught | AG-282.sh |
| `env-guard-assignments-after-a-quote-not-read` | caught | caught | AG-282.sh |
| `env-guard-autosave-copy-not-read` | caught | caught | AG-282.sh |
| `env-guard-azure-service-label-compared` | caught | caught | AG-282.sh |
| `env-guard-backslash-escapes-not-read` | caught | caught | AG-282.sh |
| `env-guard-bare-export-refused` | caught | caught | AG-282.sh |
| `env-guard-bare-ipv6-not-read` | caught | caught | AG-282.sh |
| `env-guard-base64-text-not-decoded` | caught | caught | AG-282.sh |
| `env-guard-base64-unpadded-not-read` | caught | caught | AG-282.sh |
| `env-guard-base64-url-alphabet-not-read` | caught | caught | AG-282.sh |
| `env-guard-basic-header-not-decoded` | caught | caught | AG-282.sh |
| `env-guard-binary-files-hidden` | caught | caught | AG-282.sh |
| `env-guard-block-line-read-again-as-a-setting` | caught | caught | AG-282.sh |
| `env-guard-braced-pair-value-read-without-its-braces` | caught | caught | AG-282.sh |
| `env-guard-braces-held-in-a-value-not-read` | caught | caught | AG-282.sh |
| `env-guard-braces-that-are-not-json-not-read` | caught | caught | AG-282.sh |
| `env-guard-bracketed-address-not-read` | caught | caught | AG-282.sh |
| `env-guard-broken-file-behind-a-leaving-link-refuses` | caught | caught | AG-282.sh |
| `env-guard-byte-order-mark-read-as-name` | caught | caught | AG-282.sh |
| `env-guard-camel-case-key-read-as-one-word` | caught | caught | AG-282.sh |
| `env-guard-cannot-check-passes` | caught | caught | AG-282.sh |
| `env-guard-carriage-return-ends-no-line` | caught | caught | AG-282.sh |
| `env-guard-check-waits-for-the-refresh` | caught | caught | AG-282.sh |
| `env-guard-chosen-comment-character-not-found` | caught | caught | AG-282.sh |
| `env-guard-class-name-read-as-server` | caught | caught | AG-282.sh |
| `env-guard-cleanup-abbreviation-missed` | caught | caught | AG-282.sh |
| `env-guard-cleanup-argument-ignored` | caught | caught | AG-282.sh |
| `env-guard-closed-folder-behind-a-leaving-link-refuses` | caught | caught | AG-282.sh |
| `env-guard-closed-folder-behind-a-leaving-link-unsaid` | caught | caught | AG-282.sh |
| `env-guard-closing-mark-makes-a-word-no-word` | caught | caught | AG-282.sh |
| `env-guard-comment-alone-is-a-value` | caught | caught | AG-282.sh |
| `env-guard-comment-char-ignored` | caught | caught | AG-282.sh |
| `env-guard-comment-in-place-of-a-value-not-read` | caught | caught | AG-282.sh |
| `env-guard-comment-lines-always-dropped` | caught | caught | AG-282.sh |
| `env-guard-comment-lines-never-dropped` | caught | caught | AG-282.sh |
| `env-guard-commented-prose-read-as-a-name` | caught | caught | AG-282.sh |
| `env-guard-commented-setting-not-read` | caught | caught | AG-282.sh |
| `env-guard-commented-token-not-compared` | caught | caught | AG-282.sh |
| `env-guard-commented-value-takes-the-lines-below` | caught | caught | AG-282.sh |
| `env-guard-commit-cleanup-ignored` | caught | caught | AG-282.sh |
| `env-guard-commit-header-not-checked` | caught | caught | AG-282.sh |
| `env-guard-commit-message-not-checked` | caught | caught | AG-282.sh |
| `env-guard-country-first-region-compared` | caught | caught | AG-282.sh |
| `env-guard-dash-name-not-read` | caught | caught | AG-282.sh |
| `env-guard-data-source-name-not-read` | caught | caught | AG-282.sh |
| `env-guard-dead-link-passes` | caught | caught | AG-282.sh |
| `env-guard-decoded-base64-not-decoded-again` | caught | caught | AG-282.sh |
| `env-guard-decoded-user-not-split` | caught | caught | AG-282.sh |
| `env-guard-diff-options-of-the-environment-kept` | caught | caught | AG-282.sh |
| `env-guard-digest-behind-a-colon-read-as-a-server` | caught | caught | AG-282.sh |
| `env-guard-documentation-link-read` | caught | caught | AG-282.sh |
| `env-guard-dot-env-ending-not-compared` | caught | caught | AG-282.sh |
| `env-guard-dot-env-suffixes-not-compared` | caught | caught | AG-282.sh |
| `env-guard-dotted-plain-json-key-compared` | caught | caught | AG-282.sh |
| `env-guard-doubled-dollar-not-read` | caught | caught | AG-282.sh |
| `env-guard-doubled-dollar-of-a-value-not-read` | caught | caught | AG-282.sh |
| `env-guard-editor-assumed` | caught | caught | AG-282.sh |
| `env-guard-editor-files-read` | caught | caught | AG-282.sh |
| `env-guard-eight-characters-need-a-word` | caught | caught | AG-282.sh |
| `env-guard-emacs-lock-read` | caught | caught | AG-282.sh |
| `env-guard-email-user-split-on-its-dots` | caught | caught | AG-282.sh |
| `env-guard-encrypted-files-read` | caught | caught | AG-282.sh |
| `env-guard-every-list-read-as-secrets` | caught | caught | AG-282.sh |
| `env-guard-example-file-compared` | caught | caught | AG-282.sh |
| `env-guard-excepted-setting-compared` | caught | caught | AG-282.sh |
| `env-guard-excepted-setting-excepts-its-value-everywhere` | caught | caught | AG-282.sh |
| `env-guard-excepted-value-compared` | caught | caught | AG-282.sh |
| `env-guard-exception-message-printed` | caught | caught | AG-282.sh |
| `env-guard-excluded-above-the-configured-folder` | caught | caught | AG-282.sh |
| `env-guard-excluded-above-the-home-folder` | caught | caught | AG-282.sh |
| `env-guard-excluded-folder-above-ignored` | caught | caught | AG-282.sh |
| `env-guard-exclusion-patterns-ignored` | caught | caught | AG-282.sh |
| `env-guard-exclusions-ignored` | caught | caught | AG-282.sh |
| `env-guard-export-assignments-not-read` | caught | caught | AG-282.sh |
| `env-guard-export-not-read` | caught | caught | AG-282.sh |
| `env-guard-failed-refresh-passes` | caught | caught | AG-282.sh |
| `env-guard-file-name-read-as-server` | caught | caught | AG-282.sh |
| `env-guard-first-label-not-a-part` | caught | caught | AG-282.sh |
| `env-guard-folder-in-place-of-a-listed-file-read` | caught | caught | AG-282.sh |
| `env-guard-folder-option-accepted-over-settings` | caught | caught | AG-282.sh |
| `env-guard-foreign-hooks-path-not-refused` | caught | caught | AG-282.sh |
| `env-guard-four-characters-not-compared` | caught | caught | AG-282.sh |
| `env-guard-full-coverage-always-claimed` | caught | caught | AG-282.sh |
| `env-guard-generated-commented-name-not-compared` | caught | caught | AG-282.sh |
| `env-guard-generated-name-public` | caught | caught | AG-282.sh |
| `env-guard-generated-object-key-not-compared` | caught | caught | AG-282.sh |
| `env-guard-generic-labels-compared` | caught | caught | AG-282.sh |
| `env-guard-git-refs-searched` | caught | caught | AG-282.sh |
| `env-guard-githead-not-read` | caught | caught | AG-282.sh |
| `env-guard-gone-listed-file-refuses` | caught | caught | AG-282.sh |
| `env-guard-guard-hook-runs-itself` | caught | caught | AG-282.sh |
| `env-guard-handle-in-a-path-read-as-a-password` | caught | caught | AG-282.sh |
| `env-guard-harmless-key-compared` | caught | caught | AG-282.sh |
| `env-guard-hash-word-read-as-a-comment` | caught | caught | AG-282.sh |
| `env-guard-hex-escapes-not-read` | caught | caught | AG-282.sh |
| `env-guard-hook-ignores-the-check` | caught | caught | AG-282.sh |
| `env-guard-hook-traced-by-the-shell` | caught | caught | AG-282.sh |
| `env-guard-html-entities-not-read` | caught | caught | AG-282.sh |
| `env-guard-hyphened-module-name-dropped` | caught | caught | AG-282.sh |
| `env-guard-identity-list-items-plain` | caught | caught | AG-282.sh |
| `env-guard-image-tag-read-as-port` | caught | caught | AG-282.sh |
| `env-guard-inline-comment-read-as-comment-only` | caught | caught | AG-282.sh |
| `env-guard-inline-comment-read-as-value-only` | caught | caught | AG-282.sh |
| `env-guard-installs-over-problems` | caught | caught | AG-282.sh |
| `env-guard-ip-labels-compared` | caught | caught | AG-282.sh |
| `env-guard-ipv6-brackets-kept` | caught | caught | AG-282.sh |
| `env-guard-irregular-file-read` | caught | caught | AG-282.sh |
| `env-guard-json-env-file-key-not-compared` | caught | caught | AG-282.sh |
| `env-guard-json-env-file-read-as-lines` | caught | caught | AG-282.sh |
| `env-guard-json-key-shaped-like-a-name-passes` | caught | caught | AG-282.sh |
| `env-guard-json-keys-not-read` | caught | caught | AG-282.sh |
| `env-guard-json-members-not-read` | caught | caught | AG-282.sh |
| `env-guard-json-numbers-not-read` | caught | caught | AG-282.sh |
| `env-guard-key-not-read-as-a-value` | caught | caught | AG-282.sh |
| `env-guard-key-on-its-own-line-read-as-a-setting` | caught | caught | AG-282.sh |
| `env-guard-key-read-whole-only` | caught | caught | AG-282.sh |
| `env-guard-key-that-is-no-identifier-printed` | caught | caught | AG-282.sh |
| `env-guard-later-name-of-a-line-shown` | caught | caught | AG-282.sh |
| `env-guard-left-out-editor-files-unlisted` | caught | caught | AG-282.sh |
| `env-guard-left-out-files-not-reported` | caught | caught | AG-282.sh |
| `env-guard-left-out-key-that-is-a-value-named` | caught | caught | AG-282.sh |
| `env-guard-left-out-members-unnamed` | caught | caught | AG-282.sh |
| `env-guard-left-out-pairs-unnamed` | caught | caught | AG-282.sh |
| `env-guard-left-out-reason-not-said` | caught | caught | AG-282.sh |
| `env-guard-line-between-double-quotes-dropped` | caught | caught | AG-282.sh |
| `env-guard-linked-folder-searched-again` | caught | caught | AG-282.sh |
| `env-guard-linked-folders-not-followed` | caught | caught | AG-282.sh |
| `env-guard-linked-repository-not-surveyed` | caught | caught | AG-282.sh |
| `env-guard-linked-work-tree-hooks-missed` | caught | caught | AG-282.sh |
| `env-guard-links-in-the-repository-not-followed` | caught | caught | AG-282.sh |
| `env-guard-list-minutes-old-kept` | caught | caught | AG-282.sh |
| `env-guard-list-of-addresses-not-cut` | caught | caught | AG-282.sh |
| `env-guard-lists-not-split` | caught | caught | AG-282.sh |
| `env-guard-lone-localhost-spoils-its-item` | caught | caught | AG-282.sh |
| `env-guard-long-number-is-plain` | caught | caught | AG-282.sh |
| `env-guard-long-word-is-plain` | caught | caught | AG-282.sh |
| `env-guard-look-alike-name-called-excluded` | caught | caught | AG-282.sh |
| `env-guard-look-alike-name-unlisted` | caught | caught | AG-282.sh |
| `env-guard-loop-link-stops-the-search` | caught | caught | AG-282.sh |
| `env-guard-loose-braces-not-read` | caught | caught | AG-282.sh |
| `env-guard-loose-keys-not-read` | caught | caught | AG-282.sh |
| `env-guard-member-held-value-not-read` | caught | caught | AG-282.sh |
| `env-guard-member-key-parts-not-read` | caught | caught | AG-282.sh |
| `env-guard-merge-empty-side-miscounted` | caught | caught | AG-282.sh |
| `env-guard-merge-head-not-read` | caught | caught | AG-282.sh |
| `env-guard-merge-read-against-one-parent` | caught | caught | AG-282.sh |
| `env-guard-merged-tags-tagger-compared` | caught | caught | AG-282.sh |
| `env-guard-missing-folder-passes` | caught | caught | AG-282.sh |
| `env-guard-missing-list-passes` | caught | caught | AG-282.sh |
| `env-guard-missing-program-passes` | caught | caught | AG-282.sh |
| `env-guard-mixed-case-token-read-as-a-name` | caught | caught | AG-282.sh |
| `env-guard-mixed-letters-are-plain` | caught | caught | AG-282.sh |
| `env-guard-module-path-read-as-server` | caught | caught | AG-282.sh |
| `env-guard-name-and-secret-not-split` | caught | caught | AG-282.sh |
| `env-guard-name-from-an-unasked-file-passes` | caught | caught | AG-282.sh |
| `env-guard-name-with-a-separator-read-as-a-token` | caught | caught | AG-282.sh |
| `env-guard-naming-endings-ignored` | caught | caught | AG-282.sh |
| `env-guard-naming-key-ignored` | caught | caught | AG-282.sh |
| `env-guard-naming-last-word-ignored` | caught | caught | AG-282.sh |
| `env-guard-nested-tree-searched-again` | caught | caught | AG-282.sh |
| `env-guard-new-paths-not-compared` | caught | caught | AG-282.sh |
| `env-guard-no-configured-folder-passes` | caught | caught | AG-282.sh |
| `env-guard-nothing-may-follow-a-quote` | caught | caught | AG-282.sh |
| `env-guard-nul-byte-passes` | caught | caught | AG-282.sh |
| `env-guard-old-git-has-no-work-trees` | caught | caught | AG-282.sh |
| `env-guard-old-object-not-excluded` | caught | caught | AG-282.sh |
| `env-guard-older-program-kept` | caught | caught | AG-282.sh |
| `env-guard-one-group-of-digits-read-as-a-token` | caught | caught | AG-282.sh |
| `env-guard-one-label-server-with-port-missed` | caught | caught | AG-282.sh |
| `env-guard-one-name-and-key-not-split` | caught | caught | AG-282.sh |
| `env-guard-option-dashes-part-of-the-key` | caught | caught | AG-282.sh |
| `env-guard-organization-not-named` | caught | caught | AG-282.sh |
| `env-guard-other-address-in-a-comment-skipped` | caught | caught | AG-282.sh |
| `env-guard-other-example-names-read` | caught | caught | AG-282.sh |
| `env-guard-other-push-address-trusted` | caught | caught | AG-282.sh |
| `env-guard-other-ref-name-not-checked` | caught | caught | AG-282.sh |
| `env-guard-other-work-trees-not-searched` | caught | caught | AG-282.sh |
| `env-guard-outside-files-not-reported` | caught | caught | AG-282.sh |
| `env-guard-outside-list-holds-what-is-not-read` | caught | caught | AG-282.sh |
| `env-guard-overdue-refresh-passes` | caught | caught | AG-282.sh |
| `env-guard-overdue-request-not-asked-again` | caught | caught | AG-282.sh |
| `env-guard-own-hook-loses-its-arguments` | caught | caught | AG-282.sh |
| `env-guard-own-hook-not-run` | caught | caught | AG-282.sh |
| `env-guard-own-hooks-outside-the-folders-unreported` | caught | caught | AG-282.sh |
| `env-guard-own-hooks-path-not-reported` | caught | caught | AG-282.sh |
| `env-guard-own-link-to-a-broken-file-passed-over` | caught | caught | AG-282.sh |
| `env-guard-own-pre-push-loses-its-input` | caught | caught | AG-282.sh |
| `env-guard-padded-token-needs-digits` | caught | caught | AG-282.sh |
| `env-guard-pair-after-a-space-not-read` | caught | caught | AG-282.sh |
| `env-guard-pair-key-parts-not-read` | caught | caught | AG-282.sh |
| `env-guard-pair-keys-not-read` | caught | caught | AG-282.sh |
| `env-guard-pair-not-cut-at-a-separator` | caught | caught | AG-282.sh |
| `env-guard-pair-not-cut-before-the-next-key` | caught | caught | AG-282.sh |
| `env-guard-pair-read-as-a-list-item` | caught | caught | AG-282.sh |
| `env-guard-pair-read-whole-only-to-a-separator` | caught | caught | AG-282.sh |
| `env-guard-pairs-after-an-address-not-read` | caught | caught | AG-282.sh |
| `env-guard-pairs-in-a-comment-not-read` | caught | caught | AG-282.sh |
| `env-guard-pairs-not-read` | caught | caught | AG-282.sh |
| `env-guard-part-of-a-word-read-as-a-name` | caught | caught | AG-282.sh |
| `env-guard-partial-search-saved` | caught | caught | AG-282.sh |
| `env-guard-passphrase-not-named` | caught | caught | AG-282.sh |
| `env-guard-path-holding-a-value-shown` | caught | caught | AG-282.sh |
| `env-guard-path-not-utf8-ends-the-run` | caught | caught | AG-282.sh |
| `env-guard-percent-encoded-braces-not-read` | caught | caught | AG-282.sh |
| `env-guard-percent-encoded-value-not-decoded` | caught | caught | AG-282.sh |
| `env-guard-percent-encoding-not-decoded` | caught | caught | AG-282.sh |
| `env-guard-percent-text-not-decoded` | caught | caught | AG-282.sh |
| `env-guard-pipe-waited-on` | caught | caught | AG-282.sh |
| `env-guard-place-shows-a-path-with-a-value` | caught | caught | AG-282.sh |
| `env-guard-plain-domain-key-not-read` | caught | caught | AG-282.sh |
| `env-guard-plain-key-name-half-compared` | caught | caught | AG-282.sh |
| `env-guard-plain-line-of-a-decoded-value-compared` | caught | caught | AG-282.sh |
| `env-guard-plain-user-half-skipped` | caught | caught | AG-282.sh |
| `env-guard-plain-word-behind-a-scheme-compared` | caught | caught | AG-282.sh |
| `env-guard-plain-words-compared` | caught | caught | AG-282.sh |
| `env-guard-plain-words-of-a-commented-pair-compared` | caught | caught | AG-282.sh |
| `env-guard-plus-not-read-as-a-space` | caught | caught | AG-282.sh |
| `env-guard-port-before-a-handle-read-as-a-password` | caught | caught | AG-282.sh |
| `env-guard-pre-merge-commit-not-checked` | caught | caught | AG-282.sh |
| `env-guard-proc-receive-accepted` | caught | caught | AG-282.sh |
| `env-guard-program-under-an-env-name-read` | caught | caught | AG-282.sh |
| `env-guard-project-and-tenant-not-named` | caught | caught | AG-282.sh |
| `env-guard-provider-domain-compared` | caught | caught | AG-282.sh |
| `env-guard-provider-domain-of-three-labels-compared` | caught | caught | AG-282.sh |
| `env-guard-provider-service-label-compared` | caught | caught | AG-282.sh |
| `env-guard-push-checks-tips-alone` | caught | caught | AG-282.sh |
| `env-guard-push-excludes-nothing` | caught | caught | AG-282.sh |
| `env-guard-push-ignores-tracking-refs` | caught | caught | AG-282.sh |
| `env-guard-push-not-checked` | caught | caught | AG-282.sh |
| `env-guard-push-to-checkout-leaves-the-tree` | caught | caught | AG-282.sh |
| `env-guard-push-to-checkout-needs-a-commit` | caught | caught | AG-282.sh |
| `env-guard-push-to-checkout-takes-staged` | caught | caught | AG-282.sh |
| `env-guard-push-to-checkout-takes-unstaged` | caught | caught | AG-282.sh |
| `env-guard-pushed-blob-not-checked` | caught | caught | AG-282.sh |
| `env-guard-pushed-merges-not-diffed` | caught | caught | AG-282.sh |
| `env-guard-pushed-message-not-checked` | caught | caught | AG-282.sh |
| `env-guard-pushed-ref-name-not-checked` | caught | caught | AG-282.sh |
| `env-guard-pushed-tree-not-checked` | caught | caught | AG-282.sh |
| `env-guard-python-escapes-not-read` | caught | caught | AG-282.sh |
| `env-guard-quoted-dollar-word-skipped` | caught | caught | AG-282.sh |
| `env-guard-quoted-pair-value-not-read-whole` | caught | caught | AG-282.sh |
| `env-guard-quoted-value-ends-with-its-line` | caught | caught | AG-282.sh |
| `env-guard-quoted-value-read-one-way` | caught | caught | AG-282.sh |
| `env-guard-quotes-kept-in-the-value` | caught | caught | AG-282.sh |
| `env-guard-record-of-a-failed-refresh-names-a-value` | caught | caught | AG-282.sh |
| `env-guard-recorded-work-tree-not-followed` | caught | caught | AG-282.sh |
| `env-guard-ref-name-given-as-an-argument` | caught | caught | AG-282.sh |
| `env-guard-reference-default-not-read` | caught | caught | AG-282.sh |
| `env-guard-reference-default-splits-an-address` | caught | caught | AG-282.sh |
| `env-guard-refresh-not-started` | caught | caught | AG-282.sh |
| `env-guard-refresh-request-not-left` | caught | caught | AG-282.sh |
| `env-guard-refresh-that-runs-long-refused` | caught | caught | AG-282.sh |
| `env-guard-refused-line-printed` | caught | caught | AG-282.sh |
| `env-guard-region-not-consulted` | caught | caught | AG-282.sh |
| `env-guard-registry-behind-a-port-dropped` | caught | caught | AG-282.sh |
| `env-guard-relative-folder-accepted` | caught | caught | AG-282.sh |
| `env-guard-removed-lines-compared` | caught | caught | AG-282.sh |
| `env-guard-renames-not-detected` | caught | caught | AG-282.sh |
| `env-guard-replace-refs-followed` | caught | caught | AG-282.sh |
| `env-guard-repository-being-made-refused` | caught | caught | AG-282.sh |
| `env-guard-repository-not-searched-afresh` | caught | caught | AG-282.sh |
| `env-guard-root-commit-not-diffed` | caught | caught | AG-282.sh |
| `env-guard-scan-ends-on-a-path-not-utf8` | caught | caught | AG-282.sh |
| `env-guard-scan-that-cannot-check-says-clean` | caught | caught | AG-282.sh |
| `env-guard-scissors-ignored` | caught | caught | AG-282.sh |
| `env-guard-second-occurrence-replaces-the-first` | caught | caught | AG-282.sh |
| `env-guard-second-run-rewrites` | caught | caught | AG-282.sh |
| `env-guard-second-server-of-an-address-missed` | caught | caught | AG-282.sh |
| `env-guard-secret-key-above-ignored` | caught | caught | AG-282.sh |
| `env-guard-secrets-list-not-split-on-spaces` | caught | caught | AG-282.sh |
| `env-guard-sentence-read-as-a-list-item` | caught | caught | AG-282.sh |
| `env-guard-sentence-words-read-as-servers` | caught | caught | AG-282.sh |
| `env-guard-served-request-kept` | caught | caught | AG-282.sh |
| `env-guard-server-client-prefix-kept` | caught | caught | AG-282.sh |
| `env-guard-server-exception-case-kept` | caught | caught | AG-282.sh |
| `env-guard-server-name-case-kept` | caught | caught | AG-282.sh |
| `env-guard-server-only-setting-not-split` | caught | caught | AG-282.sh |
| `env-guard-server-project-id-not-a-part` | caught | caught | AG-282.sh |
| `env-guard-server-with-a-path-not-split` | caught | caught | AG-282.sh |
| `env-guard-setting-names-do-not-pass` | caught | caught | AG-282.sh |
| `env-guard-settings-types-not-checked` | caught | caught | AG-282.sh |
| `env-guard-seven-characters-found-anywhere` | caught | caught | AG-282.sh |
| `env-guard-shallow-merge-counts-its-named-parents` | caught | caught | AG-282.sh |
| `env-guard-shell-escapes-of-a-value-not-read` | caught | caught | AG-282.sh |
| `env-guard-short-base64-in-text-not-read` | caught | caught | AG-282.sh |
| `env-guard-short-held-base64-not-read` | caught | caught | AG-282.sh |
| `env-guard-short-settings-not-reported` | caught | caught | AG-282.sh |
| `env-guard-short-token-with-one-equals` | caught | caught | AG-282.sh |
| `env-guard-short-value-found-inside-words` | caught | caught | AG-282.sh |
| `env-guard-something-before-a-name-not-read` | caught | caught | AG-282.sh |
| `env-guard-stored-list-not-used` | caught | caught | AG-282.sh |
| `env-guard-string-escapes-of-a-value-not-read` | caught | caught | AG-282.sh |
| `env-guard-submodule-log-read-as-the-writers-text` | caught | caught | AG-282.sh |
| `env-guard-surrogate-pair-not-joined` | caught | caught | AG-282.sh |
| `env-guard-tag-message-not-checked` | caught | caught | AG-282.sh |
| `env-guard-text-after-a-quote-passes` | caught | caught | AG-282.sh |
| `env-guard-text-not-decoded` | caught | caught | AG-282.sh |
| `env-guard-three-characters-compared` | caught | caught | AG-282.sh |
| `env-guard-tilde-copy-not-read` | caught | caught | AG-282.sh |
| `env-guard-token-behind-a-scheme-not-read` | caught | caught | AG-282.sh |
| `env-guard-token-of-any-length` | caught | caught | AG-282.sh |
| `env-guard-tracked-files-not-searched` | caught | caught | AG-282.sh |
| `env-guard-trial-run-installs` | caught | caught | AG-282.sh |
| `env-guard-type-change-not-followed` | caught | caught | AG-282.sh |
| `env-guard-unaskable-entry-passed-over` | caught | caught | AG-282.sh |
| `env-guard-unasked-file-that-cannot-be-read-refuses` | caught | caught | AG-282.sh |
| `env-guard-underscore-name-not-read` | caught | caught | AG-282.sh |
| `env-guard-unencoded-password-read-one-way` | caught | caught | AG-282.sh |
| `env-guard-unexecutable-own-hook-run` | caught | caught | AG-282.sh |
| `env-guard-unexpected-error-passes` | caught | caught | AG-282.sh |
| `env-guard-unfinished-refresh-passes` | caught | caught | AG-282.sh |
| `env-guard-unicode-escapes-not-read` | caught | caught | AG-282.sh |
| `env-guard-unknown-settings-key-passes` | caught | caught | AG-282.sh |
| `env-guard-unlisted-repository-silent` | caught | caught | AG-282.sh |
| `env-guard-unparsed-line-skipped` | caught | caught | AG-282.sh |
| `env-guard-unquoted-value-read-one-way` | caught | caught | AG-282.sh |
| `env-guard-unread-push-input-passes` | caught | caught | AG-282.sh |
| `env-guard-unreadable-file-listed-as-compared` | caught | caught | AG-282.sh |
| `env-guard-unreadable-file-not-listed-as-left-out` | caught | caught | AG-282.sh |
| `env-guard-unreadable-file-passes` | caught | caught | AG-282.sh |
| `env-guard-unreadable-folder-passes` | caught | caught | AG-282.sh |
| `env-guard-unwritable-settings-folder-passes` | caught | caught | AG-282.sh |
| `env-guard-user-at-server-not-split` | caught | caught | AG-282.sh |
| `env-guard-user-keys-not-split` | caught | caught | AG-282.sh |
| `env-guard-user-name-case-ignored` | caught | caught | AG-282.sh |
| `env-guard-user-name-setting-read-as-server` | caught | caught | AG-282.sh |
| `env-guard-user-password-pair-not-split` | caught | caught | AG-282.sh |
| `env-guard-user-project-id-not-a-part` | caught | caught | AG-282.sh |
| `env-guard-user-slash-password-not-split` | caught | caught | AG-282.sh |
| `env-guard-value-held-in-base64-not-read` | caught | caught | AG-282.sh |
| `env-guard-value-not-cut-where-a-shell-ends-it` | caught | caught | AG-282.sh |
| `env-guard-variable-reference-compared` | caught | caught | AG-282.sh |
| `env-guard-version-after-at-read-as-server` | caught | caught | AG-282.sh |
| `env-guard-version-behind-a-slash-read-as-a-password` | caught | caught | AG-282.sh |
| `env-guard-very-long-word-read-as-a-name` | caught | caught | AG-282.sh |
| `env-guard-web-address-with-a-user-skipped` | caught | caught | AG-282.sh |
| `env-guard-wide-characters-not-read` | caught | caught | AG-282.sh |
| `env-guard-wide-text-not-decoded` | caught | caught | AG-282.sh |
| `env-guard-wildcard-domain-not-read` | caught | caught | AG-282.sh |
| `env-guard-work-tree-asked-of-a-bare-repository` | caught | caught | AG-282.sh |
| `env-guard-work-tree-compared` | caught | caught | AG-282.sh |
| `env-guard-work-tree-of-the-check-not-searched` | caught | caught | AG-282.sh |
| `env-read-any-command-heredoc-cut` | caught | caught | AG-284.sh |
| `env-read-any-gh-command-takes-a-message` | caught | caught | AG-284.sh |
| `env-read-any-git-command-takes-a-message` | caught | caught | AG-284.sh |
| `env-read-arithmetic-after-reserved-word` | caught | caught | AG-284.sh |
| `env-read-array-comment` | caught | caught | AG-284.sh |
| `env-read-attached-message-option-unread` | caught | caught | AG-284.sh |
| `env-read-bisect-run-unread` | caught | caught | AG-284.sh |
| `env-read-braces-not-expanded` | caught | caught | AG-284.sh |
| `env-read-braces-unbounded` | caught | caught | AG-284.sh |
| `env-read-builtin-hides-the-command` | caught | caught | AG-284.sh |
| `env-read-c-in-a-cluster` | caught | caught | AG-284.sh |
| `env-read-case-after-reserved-word` | caught | caught | AG-284.sh |
| `env-read-cd-without-folder-unread` | caught | caught | AG-284.sh |
| `env-read-dollar-bracket-unread` | caught | caught | AG-284.sh |
| `env-read-env-folder-in-further-reading` | caught | caught | AG-284.sh |
| `env-read-env-split-string-in-cluster-unread` | caught | caught | AG-284.sh |
| `env-read-env-split-string-unread` | caught | caught | AG-284.sh |
| `env-read-expansion-ansi-quote-unread` | caught | caught | AG-284.sh |
| `env-read-expansion-quote-unpaired` | caught | caught | AG-284.sh |
| `env-read-failed-wrapper-grep-permits` | caught | caught | AG-284.sh |
| `env-read-field-message-unread` | caught | caught | AG-284.sh |
| `env-read-find-exec-unread` | caught | caught | AG-284.sh |
| `env-read-for-case-taken-for-case` | caught | caught | AG-284.sh |
| `env-read-foreach-options-dropped-everywhere` | caught | caught | AG-284.sh |
| `env-read-further-wrapper-options-unread` | caught | caught | AG-284.sh |
| `env-read-heredoc-continuation` | caught | caught | AG-284.sh |
| `env-read-home-variable-folder-unread` | caught | caught | AG-284.sh |
| `env-read-known-wrapper-values-unused` | caught | caught | AG-284.sh |
| `env-read-later-absolute-move-not-settling` | caught | caught | AG-284.sh |
| `env-read-lone-hyphen-taken-as-a-script` | caught | caught | AG-284.sh |
| `env-read-message-heredoc-kept` | caught | caught | AG-284.sh |
| `env-read-parallel-not-a-wrapper` | caught | caught | AG-284.sh |
| `env-read-parallel-template-unread` | caught | caught | AG-284.sh |
| `env-read-positions-of-another-text` | caught | caught | AG-284.sh |
| `env-read-previous-folder-taken-as-told` | caught | caught | AG-284.sh |
| `env-read-pushd-rotation-taken-as-a-folder` | caught | caught | AG-284.sh |
| `env-read-rebase-exec-unread` | caught | caught | AG-284.sh |
| `env-read-shell-option-value` | caught | caught | AG-284.sh |
| `env-read-shell-payload-not-taken` | caught | caught | AG-284.sh |
| `env-read-shell-standard-input` | caught | caught | AG-284.sh |
| `env-read-shell-syntax-check-judged` | caught | caught | AG-284.sh |
| `env-read-submodule-foreach-unread` | caught | caught | AG-284.sh |
| `env-read-subscript-unread` | caught | caught | AG-284.sh |
| `env-read-subshells-taken-as-arithmetic` | caught | caught | AG-284.sh |
| `env-read-substituted-message-kept` | caught | caught | AG-284.sh |
| `env-read-tilde-name-not-expanded` | caught | caught | AG-284.sh |
| `env-read-unquoted-heredoc-taken-as-text` | caught | caught | AG-284.sh |
| `env-read-wrapper-chain-not-followed` | caught | caught | AG-284.sh |
| `env-report-silent-on-never-set-up` | caught | caught | AG-284.sh |
| `env-words-kept-when-a-list-is-broken` | caught | caught | AG-284.sh |
| `every-fragment-asked-every-verb` | caught | caught | AG-258.sh |
| `fast-forward-hint-names-the-short-name` | caught | caught | GH-144.sh unsplit.sh |
| `forced-push-refusal-drops-the-remedy` | caught | caught | GH-118.sh GH-144.sh GH-181.sh GH-185.sh unsplit.sh |
| `gate-option-letters-not-a-boundary` | caught | caught | GH-159.sh |
| `generated-entry-edited-by-hand` | caught | caught | GH-205.sh |
| `generator-closed-set-ignored` | caught | caught | AG-2.sh |
| `generator-continuation-widened-by-appending` | caught | caught | GH-223.sh |
| `generator-drops-the-generated-field` | caught | caught | GH-205.sh |
| `generator-field-grammar-widened` | caught | caught | GH-223.sh |
| `generator-leaves-its-temporary-file` | caught | caught | GH-223.sh |
| `generator-lets-another-issue-declare` | caught | caught | GH-223.sh |
| `generator-names-an-ag-issue-as-a-c-and-e-number` | caught | caught | AG-2.sh |
| `generator-reads-no-legacy-set` | caught | caught | GH-205.sh GH-223.sh |
| `generator-refuses-the-ag-family` | caught | caught | AG-2.sh |
| `generator-unclosed-literal-read-as-open` | caught | caught | AG-2.sh |
| `generator-writes-a-field-twice` | caught | caught | GH-223.sh |
| `generator-writes-a-legacy-entry` | caught | caught | GH-205.sh GH-223.sh |
| `generator-writes-over-the-destination` | caught | caught | GH-223.sh |
| `gh-attached-value-not-asked` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `gh-issue-refused` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-273.sh unsplit.sh |
| `gh-issue-two-verbs-refused` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-273.sh unsplit.sh |
| `gh-last-token-exempt-again` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `gh-option-never-unreadable` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `gh-option-spelling-not-reduced` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `gh-stump-compared-as-raw-text` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `gh-unreadable-pass-removed` | caught | caught | GH-118.sh GH-144.sh unsplit.sh |
| `gh-valued-option-eats-past-the-end` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `gh-version-recognised-below-root` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `git-globals-list-short-again` | caught | caught | GH-118.sh GH-166.sh GH-266.sh GH-273.sh unsplit.sh |
| `gone-remedy-names-the-short-name` | caught | caught | GH-144.sh unsplit.sh |
| `guard-trigger-loses-its-name` | caught | caught | unsplit.sh |
| `head-word-cut-at-its-first-blank` | caught | caught | GH-166.sh GH-266.sh |
| `heading-correction-any-dev-log-pair` | caught | caught | GH-159.sh |
| `heading-correction-last-pair-only` | caught | caught | GH-159.sh |
| `heading-correction-read-off-the-root` | caught | caught | GH-159.sh |
| `heredoc-any-reader-a-consumer` | caught | caught | GH-202.sh |
| `heredoc-arith-not-doubted` | caught | caught | GH-202.sh |
| `heredoc-backtick-not-doubted` | caught | caught | GH-202.sh |
| `heredoc-boundary-run-kept` | caught | caught | unsplit.sh |
| `heredoc-comment-not-read` | caught | caught | GH-202.sh |
| `heredoc-component-fd-dropped` | caught | caught | GH-202.sh |
| `heredoc-component-stderr-dropped` | caught | caught | GH-202.sh |
| `heredoc-component-stdout-dropped` | caught | caught | GH-202.sh |
| `heredoc-consumer-pipe-ignored` | caught | caught | GH-202.sh |
| `heredoc-continuation-not-doubted` | caught | caught | GH-202.sh |
| `heredoc-cr-in-opener-ignored` | caught | caught | GH-202.sh |
| `heredoc-delimiter-grammar-ignored` | caught | caught | GH-202.sh |
| `heredoc-dollar-not-doubted` | caught | caught | GH-202.sh |
| `heredoc-doubt-not-sticky` | caught | caught | GH-202.sh |
| `heredoc-doubt-on-its-own-line-ignored` | caught | caught | GH-202.sh |
| `heredoc-dq-backtick-not-doubted` | caught | caught | GH-202.sh |
| `heredoc-dq-dollar-not-read` | caught | caught | GH-202.sh |
| `heredoc-dq-substitution-not-doubted` | caught | caught | GH-202.sh |
| `heredoc-hash-in-word-not-doubted` | caught | caught | GH-202.sh |
| `heredoc-open-quote-at-eol-ignored` | caught | caught | GH-202.sh |
| `heredoc-opener-continuation` | caught | caught | unsplit.sh |
| `heredoc-opener-escape-ignored` | caught | caught | GH-202.sh |
| `heredoc-opener-in-comment-seen` | caught | caught | GH-202.sh |
| `heredoc-opener-in-quotes-seen` | caught | caught | GH-202.sh |
| `heredoc-opener-parity` | caught | caught | unsplit.sh |
| `heredoc-plainfile-any-path` | caught | caught | GH-202.sh |
| `heredoc-plainfile-component` | caught | caught | GH-202.sh |
| `heredoc-plainfile-shape-unchecked` | caught | caught | GH-202.sh |
| `heredoc-quoting-inverted` | caught | caught | GH-202.sh |
| `heredoc-second-opener-ignored` | caught | caught | GH-202.sh |
| `hook-exits-a-third-status` | caught | caught | unsplit.sh |
| `late-legacy-entry-reworded` | caught | caught | GH-223.sh |
| `legacy-entry-marked-generated` | caught | caught | GH-205.sh |
| `library-loaded-unguarded` | caught | caught | GH-156.sh unsplit.sh |
| `load-refusal-names-main-alone` | caught | caught | AG-258.sh unsplit.sh |
| `locale-quote-not-read-as-quoting` | caught | caught | GH-166.sh |
| `long-command-outlasts-the-bound` | caught | caught | unsplit.sh |
| `main-checkout-not-recognised` | caught | caught | unsplit.sh |
| `main-refusal-allows-dev` | caught | caught | AG-258.sh unsplit.sh |
| `malformed-config-permits` | caught | caught | AG-1.sh |
| `merged-branch-not-gone` | caught | caught | unsplit.sh |
| `nohup-not-a-wrapper` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `normalise-swallows-a-missing-heredoc-pass` | caught | caught | GH-182.sh |
| `nul-cut-span-keeps-its-newline` | caught | caught | unsplit.sh |
| `nul-decoded-as-a-character` | caught | caught | GH-166.sh unsplit.sh |
| `one-of-two-no-base-arms-loses-its-sentence` | caught | caught | GH-118.sh GH-144.sh GH-181.sh GH-185.sh unsplit.sh |
| `open-quote-holds-no-newline` | caught | caught | unsplit.sh |
| `opt-in-absolute-link-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-advice-choice-without-its-warning` | caught | caught | AG-262.sh |
| `opt-in-advice-conflict-read-as-intended` | caught | caught | AG-262.sh |
| `opt-in-advice-deleted-walked-for-each-file` | caught | caught | AG-262.sh |
| `opt-in-advice-file-carried-to-next-folder` | caught | caught | AG-262.sh |
| `opt-in-advice-file-unnamed` | caught | caught | AG-262.sh |
| `opt-in-advice-held-folder-listed` | caught | caught | AG-262.sh |
| `opt-in-advice-intended-entry-named` | caught | caught | AG-262.sh |
| `opt-in-advice-intended-entry-not-marked` | caught | caught | AG-262.sh |
| `opt-in-advice-intended-link-read-as-repository` | caught | caught | AG-262.sh |
| `opt-in-advice-intended-repository-read-as-file` | caught | caught | AG-262.sh |
| `opt-in-advice-later-link-unlisted` | caught | caught | AG-262.sh |
| `opt-in-advice-listed-twice` | caught | caught | AG-262.sh |
| `opt-in-advice-passed-folder-unlisted` | caught | caught | AG-262.sh |
| `opt-in-advice-repository-asked-for-a-file` | caught | caught | AG-262.sh |
| `opt-in-advice-settings-path-not-resolved` | caught | caught | AG-262.sh |
| `opt-in-advice-tracked-file-yields-to-repository` | caught | caught | AG-262.sh |
| `opt-in-advice-tracked-repository-read-as-file` | caught | caught | AG-262.sh |
| `opt-in-advice-untracked-file-named` | caught | caught | AG-262.sh |
| `opt-in-advice-untracked-file-yields-to-repository` | caught | caught | AG-262.sh |
| `opt-in-advice-untracked-named-before-tracked` | caught | caught | AG-262.sh |
| `opt-in-advice-untracked-over-tracked-repository` | caught | caught | AG-262.sh |
| `opt-in-answer-carried-to-next-folder` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-baseref-never-set` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-below-top-folder-runs` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-call-read-in-the-callers-locale` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-caller-asked-bare` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-caller-asked-past-the-index` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-check-ignore-error-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-check-ignore-other-error-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-claude-failure-ignored` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-claude-not-required` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-commented-call-counts-as-caller` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-commented-call-named-in-message` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-commented-server-call-counts` | caught | caught | AG-283.sh |
| `opt-in-diagnostics-read-as-answer` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-discovery-stopped-by-ceiling` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-discovery-stopped-by-mount` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-dropped-entry-counts-as-content` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-every-workflow-asked-about` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-file-in-a-folders-place-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-foreign-folder-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-caller-counts` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-later-link-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-link-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-server-caller-counts` | caught | caught | AG-283.sh |
| `opt-in-ignored-settings-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-settings-accepted-beside-a-caller` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-settings-on-disk-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-workflow-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-ignored-workflow-refused-beside-a-caller` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-index-entry-below-counts` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-intended-entry-keeps-nothing` | caught | caught | AG-262.sh |
| `opt-in-keeper-carried-to-next-folder` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-last-call-named-in-message` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-link-in-foreign-folder-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-link-out-of-repository-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-linked-file-counts-as-caller` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-linked-folder-accepted-with-a-caller-behind-it` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-linked-github-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-linked-workflows-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-marketplace-not-read-back` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-name-read-as-magic` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-name-read-as-pattern` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-other-caller-ignored` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-passed-folder-read-as-pattern` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-pins-a-branch` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-plugin-not-read-back` | caught | caught | AG-250.sh AG-261.sh |
| `opt-in-repository-without-commit-counts` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-server-check-not-advised` | caught | caught | AG-283.sh |
| `opt-in-server-job-unwritten` | caught | caught | AG-283.sh |
| `opt-in-server-notice-silent` | caught | caught | AG-283.sh |
| `opt-in-settings-not-object-accepted` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-unanswered-diff-counts-as-content` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-uncommitted-folder-passed-through` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-untold-caller-skipped` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-unwritten-workflow-keeps-a-folder` | caught | caught | AG-250.sh AG-261.sh AG-262.sh |
| `opt-in-version-not-the-release` | caught | caught | AG-250.sh |
| `opt-in-workflow-overwritten` | caught | caught | AG-250.sh AG-261.sh |
| `option-letters-not-a-boundary` | caught | caught | GH-159.sh |
| `option-read-without-the-reader` | caught | caught | GH-166.sh |
| `own-branch-push-refused` | caught | caught | unsplit.sh |
| `pr-create-base-not-read` | caught | caught | GH-118.sh GH-166.sh unsplit.sh |
| `pr-hook-reads-gh-off-the-environment` | caught | caught | unsplit.sh |
| `pr-read-refused` | caught | caught | GH-118.sh GH-166.sh GH-266.sh unsplit.sh |
| `prefix-word-spelling-not-reduced` | caught | caught | unsplit.sh |
| `push-load-guard-drops-what-it-cannot-tell` | caught | caught | AG-284.sh GH-118.sh GH-144.sh GH-156.sh GH-181.sh GH-185.sh unsplit.sh |
| `push-refusal-moves-the-rule-to-the-end` | caught | caught | GH-118.sh GH-144.sh GH-181.sh GH-185.sh unsplit.sh |
| `push-refusal-stops-opening-with-the-rule` | caught | caught | GH-118.sh GH-144.sh GH-181.sh GH-185.sh unsplit.sh |
| `quoted-base-flag-permitted` | caught | caught | unsplit.sh |
| `quoted-base-value-refused` | caught | caught | unsplit.sh |
| `quoted-equals-read-as-value` | caught | caught | unsplit.sh |
| `quoted-shorthand-value-refused` | caught | caught | unsplit.sh |
| `readmission-drops-the-fallback` | caught | caught | GH-202.sh |
| `readmission-splits-the-raw-command` | caught | caught | GH-202.sh |
| `redirect-boundary-admits-a-redirect` | caught | caught | GH-159.sh |
| `redirect-rule-unbounded-on-the-left` | caught | caught | GH-159.sh |
| `refusal-cites-claude-md-again` | caught | caught | AG-1.sh |
| `refusal-claims-every-consumer` | caught | caught | unsplit.sh |
| `refusal-names-two-lists` | caught | caught | unsplit.sh |
| `refusal-on-moved-command-allows-dev` | caught | caught | AG-258.sh unsplit.sh |
| `release-allowlist-admits-a-write` | caught | caught | GH-118.sh unsplit.sh |
| `release-read-granted-when-opaque` | caught | caught | GH-118.sh unsplit.sh |
| `report-compares-a-repository-with-itself` | caught | caught | AG-258.sh |
| `report-compares-where-the-project-is` | caught | caught | AG-258.sh |
| `report-exits-without-saying-why` | caught | caught | unsplit.sh |
| `report-ignores-the-input` | caught | caught | AG-258.sh |
| `report-measures-by-short-name` | caught | caught | GH-144.sh unsplit.sh |
| `report-names-the-worktree-everywhere` | caught | caught | AG-258.sh |
| `report-omits-the-base-hook-on-a-failed-fetch` | caught | caught | GH-144.sh |
| `report-omits-the-base-hook-where-no-ref-is-read` | caught | caught | GH-144.sh |
| `report-omits-the-skipped-fetch-clause` | caught | caught | GH-144.sh |
| `report-reads-gh-before-git` | caught | caught | unsplit.sh |
| `report-reads-its-grandparent` | caught | caught | AG-1.sh |
| `report-takes-two-unresolved-directories-for-one` | caught | caught | AG-258.sh |
| `report-waits-on-its-input` | caught | caught | AG-258.sh |
| `retarget-refusal-drops-the-create-comparison` | caught | caught | unsplit.sh |
| `retarget-refusal-drops-the-retarget-spelling` | caught | caught | GH-118.sh GH-144.sh unsplit.sh |
| `second-hook-refuses-a-permitted-read` | caught | caught | unsplit.sh |
| `selftest-anchor-that-matches-nothing` | did-not-apply | did-not-apply | GH-166.sh GH-273.sh unsplit.sh, nothing run |
| `selftest-registered-against-the-wrong-requirement` | survived | survived | unsplit.sh |
| `server-check-any-cloud-word-is-shared` | caught | caught | AG-283.sh |
| `server-check-any-quote-closes-an-address` | caught | caught | AG-283.sh |
| `server-check-any-slot-excuses-a-hosted-name` | caught | caught | AG-283.sh |
| `server-check-any-slot-excuses-a-server` | caught | caught | AG-283.sh |
| `server-check-any-slot-is-a-port` | caught | caught | AG-283.sh |
| `server-check-any-tag-text-closes` | caught | caught | AG-283.sh |
| `server-check-apostrophe-opens-a-string` | caught | caught | AG-283.sh |
| `server-check-atlas-unlisted` | caught | caught | AG-283.sh |
| `server-check-authority-never-whole` | caught | caught | AG-283.sh |
| `server-check-authority-with-no-port-is-whole` | caught | caught | AG-283.sh |
| `server-check-b-is-no-escape-letter` | caught | caught | AG-283.sh |
| `server-check-backslash-run-searched-again` | caught | caught | AG-283.sh |
| `server-check-bare-fallback-unread` | caught | caught | AG-283.sh |
| `server-check-binary-skipped` | caught | caught | AG-283.sh |
| `server-check-brace-read-by-a-backtracking-pattern` | caught | caught | AG-283.sh |
| `server-check-brace-slot-takes-an-address` | caught | caught | AG-283.sh |
| `server-check-brace-slot-takes-an-at` | caught | caught | AG-283.sh |
| `server-check-bracket-not-seen` | caught | caught | AG-283.sh |
| `server-check-bracket-partner-closes-nothing` | caught | caught | AG-283.sh |
| `server-check-call-read-as-a-fallback` | caught | caught | AG-283.sh |
| `server-check-coded-host-not-decoded` | caught | caught | AG-283.sh |
| `server-check-coded-path-asked-after-masking` | caught | caught | AG-283.sh |
| `server-check-coded-path-shown` | caught | caught | AG-283.sh |
| `server-check-colon-outside-a-variable-read-as-default` | caught | caught | AG-283.sh |
| `server-check-colour-code-run-searched-again` | caught | caught | AG-283.sh |
| `server-check-colour-codes-unread` | caught | caught | AG-283.sh |
| `server-check-commit-argument-ignored` | caught | caught | AG-283.sh |
| `server-check-company-domain-unmasked` | caught | caught | AG-283.sh |
| `server-check-config-link-not-followed` | caught | caught | AG-283.sh |
| `server-check-counter-behind-a-bracket-unread` | caught | caught | AG-283.sh |
| `server-check-counter-inside-a-label-cuts-it` | caught | caught | AG-283.sh |
| `server-check-counter-of-one-number-read-anywhere` | caught | caught | AG-283.sh |
| `server-check-database-port-not-read` | caught | caught | AG-283.sh |
| `server-check-decoded-line-not-read` | caught | caught | AG-283.sh |
| `server-check-default-value-unread` | caught | caught | AG-283.sh |
| `server-check-docker-host-not-reserved` | caught | caught | AG-283.sh |
| `server-check-documentation-address-punctuated` | caught | caught | AG-283.sh |
| `server-check-dotless-name-fails` | caught | caught | AG-283.sh |
| `server-check-double-bracket-unread` | caught | caught | AG-283.sh |
| `server-check-driver-suffix-unread` | caught | caught | AG-283.sh |
| `server-check-empty-list-item-not-allowed` | caught | caught | AG-283.sh |
| `server-check-ending-hides-a-name` | caught | caught | AG-283.sh |
| `server-check-endpoint-read-as-a-tag` | caught | caught | AG-283.sh |
| `server-check-entities-unread` | caught | caught | AG-283.sh |
| `server-check-env-default-with-a-colon-unread` | caught | caught | AG-283.sh |
| `server-check-env-default-without-quotes-unread` | caught | caught | AG-283.sh |
| `server-check-error-message-shown` | caught | caught | AG-283.sh |
| `server-check-escaped-quote-closes-an-address` | caught | caught | AG-283.sh |
| `server-check-escaped-slash-unread` | caught | caught | AG-283.sh |
| `server-check-escapes-unread` | caught | caught | AG-283.sh |
| `server-check-example-domains-not-reserved` | caught | caught | AG-283.sh |
| `server-check-exception-case-matters` | caught | caught | AG-283.sh |
| `server-check-exceptions-not-applied` | caught | caught | AG-283.sh |
| `server-check-fallback-behind-else-unread` | caught | caught | AG-283.sh |
| `server-check-fallback-in-backticks-unread` | caught | caught | AG-283.sh |
| `server-check-findings-uncapped` | caught | caught | AG-283.sh |
| `server-check-first-part-behind-an-escape-unread` | caught | caught | AG-283.sh |
| `server-check-first-part-unread` | caught | caught | AG-283.sh |
| `server-check-first-part-word-behind` | caught | caught | AG-283.sh |
| `server-check-first-part-word-in-front` | caught | caught | AG-283.sh |
| `server-check-folder-below-the-top-read` | caught | caught | AG-283.sh |
| `server-check-front-reading-dropped` | caught | caught | AG-283.sh |
| `server-check-generic-long-word-hidden` | caught | caught | AG-283.sh |
| `server-check-generic-words-hidden` | caught | caught | AG-283.sh |
| `server-check-git-environment-kept` | caught | caught | AG-283.sh |
| `server-check-glued-name-not-read-behind` | caught | caught | AG-283.sh |
| `server-check-glued-name-read-one-way` | caught | caught | AG-283.sh |
| `server-check-half-a-user-and-password-is-a-server` | caught | caught | AG-283.sh |
| `server-check-head-reading-dropped` | caught | caught | AG-283.sh |
| `server-check-host-in-parentheses-unread` | caught | caught | AG-283.sh |
| `server-check-html-end-tag-closes-nothing` | caught | caught | AG-283.sh |
| `server-check-inner-slot-not-marked` | caught | caught | AG-283.sh |
| `server-check-interface-kept` | caught | caught | AG-283.sh |
| `server-check-invalid-not-reserved` | caught | caught | AG-283.sh |
| `server-check-ipv6-documentation-fails` | caught | caught | AG-283.sh |
| `server-check-joined-string-closed` | caught | caught | AG-283.sh |
| `server-check-junk-port-alone-unread` | caught | caught | AG-283.sh |
| `server-check-label-hidden-inside-a-word` | caught | caught | AG-283.sh |
| `server-check-leading-bracket-ends-an-address` | caught | caught | AG-283.sh |
| `server-check-line-not-decoded` | caught | caught | AG-283.sh |
| `server-check-link-not-read` | caught | caught | AG-283.sh |
| `server-check-list-comma-reads-as-half` | caught | caught | AG-283.sh |
| `server-check-list-default-read-as-one-item` | caught | caught | AG-283.sh |
| `server-check-listed-names-unread` | caught | caught | AG-283.sh |
| `server-check-literal-path-hidden-as-coded` | caught | caught | AG-283.sh |
| `server-check-long-brace-slot-unread` | caught | caught | AG-283.sh |
| `server-check-long-part-hidden-as-a-word-only` | caught | caught | AG-283.sh |
| `server-check-long-password-unread` | caught | caught | AG-283.sh |
| `server-check-loopback-fails` | caught | caught | AG-283.sh |
| `server-check-marker-a-file-can-hold` | caught | caught | AG-283.sh |
| `server-check-masking-grows-with-names` | caught | caught | AG-283.sh |
| `server-check-name-not-cut-at-its-end` | caught | caught | AG-283.sh |
| `server-check-name-without-password-read-on` | caught | caught | AG-283.sh |
| `server-check-neon-endpoint-unread` | caught | caught | AG-283.sh |
| `server-check-neon-word-read-as-endpoint` | caught | caught | AG-283.sh |
| `server-check-next-address-not-cut` | caught | caught | AG-283.sh |
| `server-check-no-reading-of-what-is-no-whole-server` | caught | caught | AG-283.sh |
| `server-check-no-verdict-passes` | caught | caught | AG-283.sh |
| `server-check-non-ascii-blank-ends-an-address` | caught | caught | AG-283.sh |
| `server-check-non-ascii-name-not-a-server` | caught | caught | AG-283.sh |
| `server-check-non-ascii-name-unmasked` | caught | caught | AG-283.sh |
| `server-check-non-ascii-server-lowered` | caught | caught | AG-283.sh |
| `server-check-object-content-not-checked` | caught | caught | AG-283.sh |
| `server-check-oc-env-default-unread` | caught | caught | AG-283.sh |
| `server-check-part-of-a-word-left` | caught | caught | AG-283.sh |
| `server-check-path-command-not-broken` | caught | caught | AG-283.sh |
| `server-check-path-newline-kept` | caught | caught | AG-283.sh |
| `server-check-path-not-read` | caught | caught | AG-283.sh |
| `server-check-path-parts-unmasked` | caught | caught | AG-283.sh |
| `server-check-path-unmasked` | caught | caught | AG-283.sh |
| `server-check-pattern-front-is-a-name` | caught | caught | AG-283.sh |
| `server-check-percent-brace-unread` | caught | caught | AG-283.sh |
| `server-check-percent-read-once` | caught | caught | AG-283.sh |
| `server-check-percent-unread` | caught | caught | AG-283.sh |
| `server-check-placeholder-instance-fails` | caught | caught | AG-283.sh |
| `server-check-plain-name-with-a-slot-port-read-on` | caught | caught | AG-283.sh |
| `server-check-planetscale-unlisted` | caught | caught | AG-283.sh |
| `server-check-pooler-first-part-unread` | caught | caught | AG-283.sh |
| `server-check-pooler-joined-word-found` | caught | caught | AG-283.sh |
| `server-check-port-marker-in-a-host-kept` | caught | caught | AG-283.sh |
| `server-check-port-slot-is-no-port` | caught | caught | AG-283.sh |
| `server-check-port-slot-not-a-server` | caught | caught | AG-283.sh |
| `server-check-private-address-passes` | caught | caught | AG-283.sh |
| `server-check-project-id-behind-an-escape-unread` | caught | caught | AG-283.sh |
| `server-check-project-id-unread` | caught | caught | AG-283.sh |
| `server-check-project-id-word-joined` | caught | caught | AG-283.sh |
| `server-check-providers-own-host-skipped-behind-a-letter` | caught | caught | AG-283.sh |
| `server-check-providers-own-hosts-fail` | caught | caught | AG-283.sh |
| `server-check-punctuated-server-not-whole` | caught | caught | AG-283.sh |
| `server-check-qdrant-unlisted` | caught | caught | AG-283.sh |
| `server-check-query-host-of-a-later-value-read` | caught | caught | AG-283.sh |
| `server-check-query-host-unread` | caught | caught | AG-283.sh |
| `server-check-quoted-address-runs-on` | caught | caught | AG-283.sh |
| `server-check-quoted-fallback-unread` | caught | caught | AG-283.sh |
| `server-check-quoted-user-name-cut` | caught | caught | AG-283.sh |
| `server-check-redis-cloud-unlisted` | caught | caught | AG-283.sh |
| `server-check-reference-namespace-read-as-default` | caught | caught | AG-283.sh |
| `server-check-refused-config-passes` | caught | caught | AG-283.sh |
| `server-check-render-instance-unread` | caught | caught | AG-283.sh |
| `server-check-replication-form-unread` | caught | caught | AG-283.sh |
| `server-check-reserved-first-part-fails` | caught | caught | AG-283.sh |
| `server-check-round-bracket-kept-on-a-server` | caught | caught | AG-283.sh |
| `server-check-scheme-case-sensitive` | caught | caught | AG-283.sh |
| `server-check-scheme-unlisted` | caught | caught | AG-283.sh |
| `server-check-shared-cell-not-read` | caught | caught | AG-283.sh |
| `server-check-shared-cloud-region-not-read` | caught | caught | AG-283.sh |
| `server-check-shared-direction-region-not-read` | caught | caught | AG-283.sh |
| `server-check-shared-letter-not-read` | caught | caught | AG-283.sh |
| `server-check-shared-redns-not-read` | caught | caught | AG-283.sh |
| `server-check-shared-service-word-not-read` | caught | caught | AG-283.sh |
| `server-check-shared-short-region-not-read` | caught | caught | AG-283.sh |
| `server-check-short-port-after-a-dotted-name` | caught | caught | AG-283.sh |
| `server-check-slot-behind-a-server-kept` | caught | caught | AG-283.sh |
| `server-check-slot-glued-to-a-database-port-read-on` | caught | caught | AG-283.sh |
| `server-check-slot-glued-to-a-port-behind-a-slot-read-on` | caught | caught | AG-283.sh |
| `server-check-slot-glued-to-a-port-unread` | caught | caught | AG-283.sh |
| `server-check-slot-in-a-dotted-label-not-whole` | caught | caught | AG-283.sh |
| `server-check-slot-inside-a-label-cuts-the-name` | caught | caught | AG-283.sh |
| `server-check-slot-inside-a-tag-not-marked` | caught | caught | AG-283.sh |
| `server-check-slot-label-kept-in-a-name` | caught | caught | AG-283.sh |
| `server-check-slot-swallows-a-name` | caught | caught | AG-283.sh |
| `server-check-slots-not-marked` | caught | caught | AG-283.sh |
| `server-check-slotted-password-with-a-quote-cut` | caught | caught | AG-283.sh |
| `server-check-split-password-unread` | caught | caught | AG-283.sh |
| `server-check-submodule-unsaid` | caught | caught | AG-283.sh |
| `server-check-submodules-uncapped` | caught | caught | AG-283.sh |
| `server-check-tag-before-a-name-is-a-slot` | caught | caught | AG-283.sh |
| `server-check-tag-behind-a-dollar-unread` | caught | caught | AG-283.sh |
| `server-check-tag-between-servers-joins-them` | caught | caught | AG-283.sh |
| `server-check-tag-comment-of-jinja-unread` | caught | caught | AG-283.sh |
| `server-check-tag-counter-unread` | caught | caught | AG-283.sh |
| `server-check-tag-elseif-unlisted` | caught | caught | AG-283.sh |
| `server-check-tag-if-unlisted` | caught | caught | AG-283.sh |
| `server-check-tag-keyword-behind-a-blank-unread` | caught | caught | AG-283.sh |
| `server-check-tag-object-unread` | caught | caught | AG-283.sh |
| `server-check-tag-partial-unread` | caught | caught | AG-283.sh |
| `server-check-tag-read-as-a-slot` | caught | caught | AG-283.sh |
| `server-check-tag-section-marks-unread` | caught | caught | AG-283.sh |
| `server-check-tag-statement-unread` | caught | caught | AG-283.sh |
| `server-check-template-brace-with-a-quote-unread` | caught | caught | AG-283.sh |
| `server-check-tls-forms-unread` | caught | caught | AG-283.sh |
| `server-check-trace-left-on` | caught | caught | AG-283.sh |
| `server-check-unfilled-host-and-port-read-on` | caught | caught | AG-283.sh |
| `server-check-unread-list-passes` | caught | caught | AG-283.sh |
| `server-check-unreadable-object-passes` | caught | caught | AG-283.sh |
| `server-check-unreadables-uncapped` | caught | caught | AG-283.sh |
| `server-check-userinfo-tested-as-a-server` | caught | caught | AG-283.sh |
| `server-check-whole-server-read-past` | caught | caught | AG-283.sh |
| `server-check-wildcard-in-a-label-is-a-name` | caught | caught | AG-283.sh |
| `server-check-wildcard-takes-the-instance` | caught | caught | AG-283.sh |
| `server-check-word-port-read-as-a-slot` | caught | caught | AG-283.sh |
| `server-check-words-host-port-read-on` | caught | caught | AG-283.sh |
| `server-check-written-line-not-read` | caught | caught | AG-283.sh |
| `server-check-x-run-is-a-name` | caught | caught | AG-283.sh |
| `server-check-your-is-a-name` | caught | caught | AG-283.sh |
| `splitter-id-grammar-widened` | caught | caught | GH-223.sh |
| `stale-remedy-names-the-short-name` | caught | caught | GH-144.sh unsplit.sh |
| `stopping-rule-removed` | caught | caught | unsplit.sh |
| `strip-walk-cuts-at-every-blank` | caught | caught | GH-166.sh GH-266.sh |
| `sudo-not-a-wrapper` | caught | caught | GH-118.sh GH-166.sh GH-202.sh GH-266.sh GH-273.sh unsplit.sh |
| `tag-push-any-option-refused` | caught | caught | AG-10.sh |
| `tag-push-dollar-quote-kept` | caught | caught | AG-10.sh |
| `tag-push-permitted` | caught | caught | AG-10.sh |
| `tag-push-quotes-kept` | caught | caught | AG-10.sh |
| `tag-push-wrapped-permitted` | caught | caught | AG-10.sh |
| `tail-offer-bound-four-words` | caught | caught | GH-166.sh GH-266.sh |
| `tail-offer-bound-two-words` | caught | caught | GH-166.sh GH-266.sh |
| `tail-offer-reads-blank-cut-tokens` | caught | caught | GH-166.sh GH-266.sh |
| `test-group-dot-unescaped` | caught | caught | AG-1.sh |
| `the-close-117-rejected` | caught | caught | unsplit.sh |
| `tokeniser-sources-non-zero` | caught | caught | GH-279.sh |
| `tool-name-must-be-bash` | caught | caught | unsplit.sh |
| `undeclared-migrations-group-not-off` | caught | caught | AG-1.sh |
| `undeclared-test-group-not-off` | caught | caught | AG-1.sh |
| `unresolved-git-dir-permits` | caught | caught | unsplit.sh |
| `variants-field-deleted` | caught | caught | unsplit.sh |
| `variants-seed-disowned` | caught | caught | unsplit.sh |
| `verb-rule-unbounded-on-the-left` | caught | caught | GH-159.sh |
| `version-check-any-step-passes` | caught | caught | AG-13.sh |
| `version-check-fail-exits-0` | caught | caught | AG-13.sh |
| `version-check-marketplace-version-ignored` | caught | caught | AG-13.sh |
| `version-check-names-compared-raw` | caught | caught | AG-15.sh |
| `version-check-project-header-escaped` | caught | caught | AG-15.sh |
| `version-check-pyproject-dynamic-unnamed` | caught | caught | AG-15.sh |
| `version-check-pyproject-ignored` | caught | caught | AG-15.sh |
| `version-check-pyproject-other-table-read` | caught | caught | AG-15.sh |
| `version-check-pyproject-version-not-x-y-z` | caught | caught | AG-15.sh |
| `version-check-released-version-passes` | caught | caught | AG-13.sh |
| `version-check-shallow-clone-passes` | caught | caught | AG-13.sh |
| `version-check-tag-takes-pyproject-name` | caught | caught | AG-15.sh |
| `version-check-tags-ordered-as-text` | caught | caught | AG-13.sh |
| `version-check-two-names-pass` | caught | caught | AG-15.sh |
| `version-check-two-versions-pass` | caught | caught | AG-15.sh |
| `web-handoff-refused` | caught | caught | unsplit.sh |
| `word-end-cuts-at-every-blank` | caught | caught | GH-166.sh GH-266.sh |
| `word-end-fast-path-ignores-the-backslash` | caught | caught | GH-166.sh GH-266.sh GH-273.sh |
| `word-reader-not-withdrawn` | caught | caught | GH-166.sh |
| `worktree-may-push-the-branch-it-stands-on` | caught | caught | GH-118.sh GH-166.sh GH-266.sh GH-273.sh unsplit.sh |
| `wrapped-writers-permitted` | caught | caught | AG-258.sh |
| `wrapper-anchor-admits-no-dollar` | caught | caught | GH-166.sh |
| `wrapper-asks-a-word-boundary` | caught | caught | AG-258.sh |
| `wrapper-assignment-value-stops-at-a-blank` | caught | caught | GH-273.sh |
| `wrapper-misses-git-options` | caught | caught | AG-258.sh |
| `wrapper-option-skip-cuts-at-every-blank` | caught | caught | GH-166.sh GH-266.sh |
| `wrapper-refusal-names-no-branch` | caught | caught | AG-258.sh unsplit.sh |
| `wrapper-surface-quotes-not-admitted` | caught | caught | unsplit.sh |
| `wrapper-token-reads-no-escape` | caught | caught | GH-166.sh GH-266.sh GH-273.sh |
| `wrapper-token-stops-at-a-quoted-blank` | caught | caught | GH-166.sh GH-266.sh |
| `wrapper-word-spelling-not-admitted` | caught | caught | unsplit.sh |
| `writer-git-dir-option-permitted` | caught | caught | AG-258.sh |
