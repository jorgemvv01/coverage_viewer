## Unreleased

- **New:** `--output`/`-o` and `CoverageViewer.exportHtml` write the report as static HTML (index plus one page per file, relative links) to open from disk, upload as a CI artifact or publish on GitHub Pages. The report is written before `--fail-under` is checked.
- **New:** GitHub Action (`uses: jorgemvv01/coverage_viewer@<tag>`) with `lcov`, `fail-under`, `output`, `exclude`, `default-excludes`, `root`, `high` and `medium` inputs, and `coverage`, `covered-lines`, `total-lines`, `files`, `passed` and `report` outputs.
- **New:** `--github-actions` writes a job summary (with the least covered files), step outputs and an error annotation when `--fail-under` fails.
- The "Back to overview" link works without JavaScript.

## 0.1.0

### Breaking changes

- **Generated code is excluded by default** (`*.g.dart`, `*.freezed.dart`, `*.mocks.dart`, `*.gr.dart`, `*.config.dart`, protobuf, plugin registrants, gen-l10n). Totals and percentages change for projects that have such files. Pass `--no-default-excludes`, or use `CoverageFilter(useDefaults: false)`, to get the old numbers.
- **`CoverageViewer.startServer` no longer throws when the port is busy.** It tries the next ports and then any free port. Read the port actually used from the returned `HttpServer.port` instead of assuming the one you passed.
- **Duplicate `SF:` records are merged.** When an LCOV file lists the same path more than once (concatenated tracefiles), the report now contains one `FileReport` per path with hits summed per line, instead of one entry per record.

### New

- `--exclude`/`-e` glob patterns and `CoverageFilter` to leave files out of the report. Patterns can be relative, absolute or start with `./`.
- `--fail-under <percent>` quality gate and `--no-serve` for CI, plus `CoverageReport.meetsMinimum`.
- `--root`/`-r` to find source files when the LCOV file has absolute (CI) or monorepo paths. The detail page explains how to fix a missing source, and says which file it shows when the match is approximate.
- `--[no-]open` to skip launching the browser.
- `CoverageViewer.buildHandler` to embed or test the viewer without opening a socket.

### Improvements

- The CLI prints the URL actually served and always prints the total coverage (truncated to two decimals, so it never looks like it meets a minimum it doesn't).
- Removed the `intl` dependency.
- Fixed the programmatic example in the README.
- Added CI on Linux, macOS and Windows, and on the lowest supported SDK (Dart 3.0).

## 0.0.2

- Added configurable coverage color thresholds (`--high` and `--medium` CLI options)
- Added `CoverageThresholds` model for programmatic threshold configuration
- Added dartdoc comments to all public API elements
- Updated README with new options and usage examples

## 0.0.1

- Initial release
- LCOV file parsing
- Interactive web interface
- Folder tree visualization
- Search functionality
- Cross-platform support
