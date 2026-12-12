# coverage_viewer

Dart CLI and library that turns an LCOV file (`coverage/lcov.info`) into an
interactive HTML report served on localhost. Published on pub.dev, used from
Dart and Flutter projects on Windows, macOS and Linux.

## Layout

- `bin/coverage_viewer.dart`: CLI (args parsing, exit codes, server lifecycle)
- `lib/coverage_viewer.dart`: public API. Everything exported here is public
  and covered by semver.
- `lib/src/parser/`: LCOV parser (merges duplicate `SF:` records)
- `lib/src/models/`: report, thresholds, filters
- `lib/src/generator/`: HTML generation (inline CSS/JS, no external assets)
- `lib/src/export/`: static HTML export (`--output`)
- `lib/src/reporting/`: GitHub Actions summary, outputs and annotations
- `lib/src/utils/`: helpers (dates, percent formatting, source path
  resolution)
- `action.yml`: the composite GitHub Action (repo root)
- `test/`: mirrors `lib/` and `bin/`. CLI tests spawn `dart run bin/...`.
- `docs/`: roadmap and workflow (not published to pub.dev)

## Project context

Status, the plan for v1.0 and beyond, and how changes, CI and releases are
done:

@docs/ROADMAP.md
@docs/WORKFLOW.md

Personal preferences of the maintainer (language, local setup) can go in
`CLAUDE.local.md`, which is git-ignored.

## Commands

```bash
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```

## Conventions

- **Lowest supported SDK is Dart 3.0.0** (`environment.sdk: '>=3.0.0 <4.0.0'`).
  Don't use language features or SDK APIs added later (for example extension
  types, which need 3.3), and every dependency range must still resolve on
  Dart 3.0. CI runs the tests on 3.0.0.
- **Cross-platform paths.** LCOV paths can be relative, absolute from another
  machine (CI), or use `\` on Windows. Use `package:path` and normalize
  separators; never assume `/` or that the path exists locally.
- **Dependencies are kept to a minimum.** A new dependency needs a reason and
  should preferably come from dart-lang / tools.dart.dev.
- **Public API changes** need dartdoc on every public member, an export from
  `lib/coverage_viewer.dart` when meant to be public, and a CHANGELOG note.
  Breaking changes must be called out in the CHANGELOG.
- **CLI behavior.** Every flag appears in `--help` and in the README options
  table. Errors print `Error: ...` to stdout and exit with code 1. Non-zero exit
  codes are part of the contract (CI uses `--fail-under`).
- **Tests.** Every behavior change comes with tests. CLI tests pass
  `--no-open` (never open a browser) and `-p 0` or a free port, wait for
  output instead of fixed sleeps when possible, and delete their temp dirs.
- **Docs.** User-visible changes update `README.md` and add an entry to
  `CHANGELOG.md` under the next version.

## Code review rules

These rules are used by the automated PR reviewer
(`.github/workflows/claude-review.yml`) and apply to human reviews too.

### What to look for, in priority order

1. **Correctness.** Wrong coverage numbers, LCOV records parsed incorrectly
   (CRLF line endings, missing `end_of_record`, duplicate `SF:` entries, zero
   tracked lines), division by zero, off-by-one in line numbers, wrong exit
   codes.
2. **Security.** All text from the LCOV file or from source files that ends up
   in HTML must be escaped; paths used in URLs must be
   `Uri.encodeComponent`-encoded. The server must bind to `localhost` only and
   serve only files listed in the report (no path traversal, no reading
   arbitrary files from a crafted URL). No shell string interpolation when
   spawning processes.
3. **Cross-platform breakage.** POSIX-only assumptions, hard-coded `/`,
   signals that don't exist on Windows (`SIGTERM`), process commands per OS.
4. **Compatibility.** Code or dependency ranges that break Dart 3.0, or
   breaking changes to the public API without a CHANGELOG note.
5. **Missing tests** for new behavior or for a fixed bug.
6. **Performance** on large reports (thousands of files): accidental O(n²)
   loops, recomputing tree totals repeatedly, reading source files more than
   needed.
7. **Docs drift.** New or changed flags missing from `--help`, the README
   options table or the CHANGELOG.

### What not to comment on

- Formatting and lint issues: CI already enforces `dart format` and
  `dart analyze --fatal-infos`.
- Personal style preferences, naming bikesheds, or "consider" suggestions with
  no concrete benefit.
- Code the PR does not touch, unless the change makes an existing bug worse.

### How to report

- Only report issues you can point to in the diff and explain with a concrete
  failure scenario (input → wrong result). If unsure, say so or skip it.
- One inline comment per issue, on the relevant line, starting with a severity
  tag: **[blocker]** (bug, security, data loss, breaks CI or compatibility),
  **[should-fix]** (missing tests, docs drift, likely edge-case bug) or
  **[nit]** (small, optional). At most 3 nits per review.
- Include a suggested fix when it is short.
- Finish with one summary comment: what the PR does in one or two sentences,
  the count of findings per severity, and a verdict: "Looks good to merge",
  "Merge after addressing should-fix items" or "Needs changes before merge".
  If there are no findings, say so briefly; don't pad with praise.
- Never approve, merge, push commits or change labels: the review is advisory.
