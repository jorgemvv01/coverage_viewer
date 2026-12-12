# How we work

Process, CI and release steps for this repository, and the reasons behind
non-obvious design decisions. The plan of what comes next is in
[ROADMAP.md](ROADMAP.md).

## Changes and pull requests

1. Branch from an up-to-date `main`, one branch per roadmap part:
   `feature/...`, `fix/...`, `docs/...`, `ci/...`, `chore/...`,
   `release/vX.Y.Z`.
2. Small commits in conventional style (`feat:`, `fix:`, `test:`, `docs:`,
   `ci:`, `refactor:`, `chore:`). The body explains *why*.
3. **Commits are authored by the maintainer only** (git identity Jorge
   Villarreal). Never add `Co-Authored-By` trailers or "Generated with ..."
   lines to commits or PR descriptions.
4. Every behavior change ships with tests in the same commit, and every bug
   fix comes with a test that reproduces it.
5. Before pushing, run the local checks below. Then push and open a PR to
   `main` with a summary, details and a testing section.
6. CI and the Claude reviewer run on the PR. A local review can also be run
   with `/code-review high <PR number>` in Claude Code. Fix findings in the
   same branch, one commit per fix.
7. **The maintainer merges** (`gh pr merge <n> --merge`, merge commits keep
   the individual commits). Claude Code's auto mode blocks merges, which is
   intended.

### Local checks

```bash
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
dart pub publish --dry-run   # 0 warnings expected on a clean tree
```

Own coverage, measured with the tool itself (the same check CI runs):

```bash
dart pub global activate coverage
dart test --coverage=coverage
dart pub global run coverage:format_coverage --lcov --in=coverage \
  --out=coverage/lcov.info --report-on=lib
dart run coverage_viewer --no-serve --fail-under 85
```

## CI

- **`ci.yml`:** format, analyze and publish dry-run. Tests run on Linux and
  Windows (stable) plus Dart 3.0.0 (the lowest supported SDK). **macOS tests
  run only on pull requests:** hosted macOS runners are often unavailable,
  and a job that never starts is reported as failed. On `main` that would
  turn the README badge red. A coverage job also checks the package with the
  tool itself.
- **`action-test.yml`:** runs the composite action (`uses: ./`) on Linux and
  Windows against `example/sample_project/coverage/lcov.info` (41 files,
  83.83%). It covers a passing check with report and excludes and an
  expected-failing check.
- **`claude-review.yml`:** an advisory review by Claude on every non-draft
  PR, following the "Code review rules" in `CLAUDE.md`.
  - Needs the repo secret `CLAUDE_CODE_OAUTH_TOKEN` (create it with
    `claude setup-token`) and the Claude GitHub App installed on this repo
    only.
  - The action reads `CLAUDE.md` from the **base branch**, so rule changes
    apply after merge.
  - It skips PRs that change `claude-review.yml` itself (the workflow must
    match `main`) and PRs from forks.
  - It is triggered by `opened`/`synchronize`/`reopened`. Right after
    merging a workflow change, reopening a PR may not trigger it; push a
    commit instead (e.g. merge `main` into the branch).
- **A macOS job cancelled with "job was not acquired by Runner":** that is
  GitHub capacity, not the code. Re-run it with
  `gh run rerun <run-id> --failed`.

### Secrets

- Never paste tokens into a chat or a `!` command. Run secret commands in
  your own terminal.
- To rotate the token, run `claude setup-token`, then
  `gh secret set CLAUDE_CODE_OAUTH_TOKEN --repo jorgemvv01/coverage_viewer`.
  A stray space or character in the value makes the reviewer fail in
  ~100 ms with `is_error: true` and $0 cost.
- Test a token locally without echoing it:
  `read -rs "TOKEN?Token: "; env -u ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN="$TOKEN" claude -p "reply: ok"`,
  then `printf %s "$TOKEN" | gh secret set CLAUDE_CODE_OAUTH_TOKEN --repo jorgemvv01/coverage_viewer; unset TOKEN`.

## Releases

1. Features merge with a CHANGELOG entry under `## Unreleased`.
2. A release PR (`release/vX.Y.Z`) bumps `version:` in `pubspec.yaml`,
   renames `## Unreleased` to `## X.Y.Z` and updates the version in the README
   snippets (`coverage_viewer: ^X.Y.Z`, `@vX.Y.Z`).
3. After merging, the **maintainer publishes from their own terminal**:
   `git checkout main && git pull && dart pub publish`. It asks for
   confirmation, which `!` commands can't answer. Publishing is permanent.
4. Create an annotated tag on the merge commit and a GitHub release from the
   CHANGELOG section:
   ```bash
   git tag -a vX.Y.Z -m "coverage_viewer X.Y.Z" && git push origin vX.Y.Z
   gh release create vX.Y.Z --title vX.Y.Z --notes-file <notes.md> --verify-tag
   ```
   The tag is what makes `uses: jorgemvv01/coverage_viewer@vX.Y.Z` work.
5. Update [ROADMAP.md](ROADMAP.md) "Status".

### What is published

`.pubignore` decides what goes to pub.dev. **When `.pubignore` exists, pub
ignores `.gitignore`**, so its rules are copied into `.pubignore`; keep both
in sync. Excluded on purpose: `CLAUDE.md`, `CLAUDE.local.md`, `docs/`,
`resources/` (the README loads images from GitHub) and `action.yml`. The
package is ~37 KB.

## Design decisions

Reasons that are not obvious from the code alone:

- **SDK floor Dart 3.0.0.** Kept on purpose for the widest reach. For
  example `glob` is constrained to `^2.1.2` because 2.2 needs Dart 3.3.
- **`--fail-under` compares line counts** (`CoverageReport.meetsMinimum`),
  never a double: 29/100*100 is 28.999999999999996. The printed percent is
  **truncated** with integer math (`formatPercent`), so 79.996% shows as
  79.99%, never as a misleading 80.00%.
- **Excludes** (`CoverageFilter`) match each glob against the full
  normalized path and every trailing part of it. That way `lib/x/**` works
  with absolute CI paths and Windows paths; absolute and `./` patterns work
  too. Default excludes cover generated code; `--no-default-excludes` turns
  them off.
- **Source lookup** (`SourceResolver`): the path as is, then relative to
  `--root`, then the part after a segment named like the root folder, then
  (absolute paths only) from an anchor directory (`lib`, `bin`, `test`, ...),
  which is flagged as *approximate* in the page. It **never** matches on a
  bare file name, which used to show the wrong file in monorepos.
- **Duplicate `SF:` records are merged** (hits summed per line, like
  `lcov -a`).
- **Port fallback** retries only address-in-use errors (errno 98, 48 and
  10048, plus the VM's "shared flag" error for a port bound by the same
  process). Other errors such as permission denied are reported.
- **Static export** writes a `.coverage_viewer` marker. It refuses non-empty
  directories without it, so unrelated files are never deleted, and replaces
  `files/` on regeneration. Page names are sanitized and de-duplicated
  case-insensitively. The export and the GitHub summary run **before** the
  `--fail-under` exit, so CI keeps the report when the gate fails.
- **The GitHub Action** installs the tool from its own source
  (`dart pub global activate --source path $GITHUB_ACTION_PATH`), so tool and
  action versions always match. Inputs reach the script **only as
  environment variables**, never interpolated, to prevent command injection.
- **CLI tests** never open a browser (`--no-open`) and use free ports. They
  wait for the `Serving report on` line instead of sleeping. Tests that set
  `GITHUB_*` variables pass empty values, because CI itself defines them.
