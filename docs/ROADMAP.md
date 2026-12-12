# Roadmap

Plan to turn coverage_viewer into a reference coverage tool for Dart and
Flutter. Each part ships as one or more small PRs with tests (see
[WORKFLOW.md](WORKFLOW.md)). Update this file when a part ships or the plan
changes.

## Status

| Version | Released | What | PRs |
|---|---|---|---|
| 0.0.2 | before 2026-12 | Thresholds, dartdoc | - |
| 0.1.0 | 2026-12-08 | `--exclude` + default excludes for generated code, `--fail-under`, `--no-serve`, `--root`, port fallback, `--no-open`, `buildHandler`, CI, Claude PR reviewer, `.pubignore` | #1, #2, #3 |
| 0.2.0 | 2026-12-08 | Static HTML export (`--output`, `exportHtml`), GitHub Action (`action.yml`), `--github-actions`, CI maintenance | #4, #5, #6, #7 |

pub.dev score at 0.2.0: 160/160. Own coverage: ~94%.

## Next: v1.0

Order chosen so each PR builds on the previous one. Suggested branch names in
brackets.

### 1. Diff coverage [`feature/v1.0-diff-coverage`]

Coverage of only the lines a PR changed: the number teams care about in
review, and rarely available for free in Dart.

- **CLI:** `--diff <git-ref>` (e.g. `origin/main`) restricts the numbers to
  lines added or modified since the merge base. `--fail-under-diff <percent>`
  gates on it (independent from `--fail-under`).
- **How:** run `git diff --unified=0 --no-color <ref>...HEAD` with
  `Process.run('git', [...])` (argument list, never a shell string) from the
  project root (`--root` or the current directory). Parse the `+++ b/<path>`
  headers and `@@ -a,b +c,d @@` hunks into `Map<String, Set<int>>` of changed
  line numbers. Treat `d == 0` as no added lines and a missing `,d` as 1.
- **Matching LCOV to git paths:** LCOV paths can be absolute or use `\`.
  Normalize them, then match against git's repo-relative paths. Reuse the
  `SourceResolver` idea: an exact relative path or a suffix match anchored at
  the root folder name or `lib/`. Never match on a bare file name.
- **Numbers:** changed executable lines = changed lines that have a `DA:`
  entry. Diff coverage = covered / changed executable lines. When there are
  0 changed executable lines, report "no changed lines" and pass the gate.
- **Output:** the CLI summary line `Diff coverage: X% (a/b changed lines)`.
  The GitHub summary gets a "Changed files" table. Outputs:
  `diff-coverage`, `diff-passed`. The HTML index gets a "Changed files only"
  filter, and detail pages highlight changed lines (for example a left
  border).
- **Action:** new inputs `diff` and `fail-under-diff`. Document that the
  workflow needs `actions/checkout` with `fetch-depth: 0` so the base ref
  exists.
- **Errors:** not a git repository, unknown ref, or git missing gives
  `Error: ...` and exit 1.
- **Tests:** a hunk parser unit test covering added, modified, deleted-only
  and renamed files and no-newline-at-end. Integration tests create a temp git
  repo with two commits, run the CLI and check the numbers. Path matching is
  tested with Windows and absolute LCOV paths.

### 2. Branch and function coverage [`feature/v1.0-branch-function`]

- **Generate data:** `flutter test --coverage --branch-coverage`, or for pure
  Dart `dart run coverage:test_with_coverage --branch-coverage
  --function-coverage` (the `coverage` package, 1.16+). Document both in the
  README.
- **Parser:** read `BRDA:<line>,<block>,<branch>,<taken>` (where `taken` can
  be `-`), `BRF`/`BRH`, `FN:<line>,<name>`, `FNDA:<count>,<name>`,
  `FNF`/`FNH`. Keep line data as is. Merge duplicate `SF:` records for the
  new data too (sum taken counts per branch and per function).
- **Model:** add optional branch and function data to `FileReport` and
  totals to `CoverageReport` (`branchPercent`, `functionPercent`, null when
  the LCOV has no such data). Keep it additive, because `FileReport`'s
  constructor is public API.
- **UI:** extra summary cards only when data exists. On detail pages, a
  per-line branch badge (e.g. `1/2`) with uncovered branches marked, and a
  list of functions with hit counts.
- **CLI/Action:** print branch and function percentages when present. An
  optional `--fail-under-branch`, and outputs `branch-coverage` and
  `function-coverage`.
- **Tests:** parser fixtures with BRDA/FN (including `-`), merge of
  duplicates, and HTML containing the badges. Add a real fixture generated
  with `test_with_coverage` to `example/`.

### 3. Report UX [`feature/v1.0-ui`]

All offline: inline CSS/JS only, no CDN, no new dependencies.

- **Dark mode:** follows `prefers-color-scheme`, with a toggle saved in
  `localStorage`. The coverage colors must keep enough contrast in both
  themes.
- **Syntax highlighting for Dart:** a small tokenizer written in Dart that
  runs at generation time. It handles keywords, strings including raw and
  triple-quoted ones, comments, numbers, annotations and types. Its output
  must still be HTML-escaped. Must not change line numbering.
- **Index:** sort by name or coverage (asc/desc), a filter for "only files
  with uncovered lines", and a coverage bar per folder and file.
- **Keyboard:** `n`/`p` jump to the next or previous uncovered line on
  detail pages, `/` focuses search, `Esc` clears it. Show a hint.
- **Accessibility:** colors are never the only signal (keep the text
  percentages and hit counts), and links can be reached by keyboard.
- **Tests:** tokenizer unit tests for tricky strings, comments, nested
  interpolation and escaping. Generator tests check the presence of the
  theme toggle, the sort controls and the data attributes used by the JS.

### 4. Release 1.0.0 [`release/v1.0.0`]

- Review the public API exported from `lib/coverage_viewer.dart`. Hide what
  should be internal. Check dartdoc on everything public and run
  `dart doc --dry-run`.
- Stability promise in the README (semver from 1.0). The CHANGELOG lists
  every breaking change since 0.2.
- After tagging `v1.0.0`, also create a moving major tag `v1` for the
  action (`uses: jorgemvv01/coverage_viewer@v1`) and document it.

## Later (after 1.0)

- **Multiple inputs / monorepos (Melos):** `--input` repeatable or a glob,
  merging records (the parser already merges duplicate `SF:` paths).
  Per-package sections in the report.
- **`--watch`:** regenerate when `lcov.info` changes and auto-reload the
  browser with server-sent events from the shelf server.
- **Treemap/heatmap** view of the project by size and coverage.
- **README GIF** in place of the static screenshots.
- **Automated publishing** from GitHub Actions with pub.dev OIDC (publish on
  a `v*` tag, no stored credentials). Requires configuring the package admin
  page on pub.dev.
- **Verified publisher:** needs a domain verified in Google Search Console
  (DNS TXT record) with the pub.dev Google account. Then Create Publisher on
  pub.dev and transfer the package from the Admin tab. **Irreversible:** a
  package can't go back to a personal account.
- **GitHub Marketplace** listing for the action. The name in `action.yml`
  must be unique there.
- **Flutter Favorite** nomination once 1.0 is stable.

## Known limitations

- Hosted macOS runners are often unavailable, so the macOS CI job runs only
  on PRs. Re-run it when it is cancelled with "job was not acquired".
- The Claude reviewer skips PRs that modify `claude-review.yml` itself (the
  action requires the workflow to match `main`) and PRs from forks.
