## 0.1.0

- **New:** `--exclude`/`-e` glob patterns and `CoverageFilter` to leave files out of the report.
- **New:** generated code (`*.g.dart`, `*.freezed.dart`, `*.mocks.dart`, `*.gr.dart`, `*.config.dart`, protobuf, plugin registrants, gen-l10n) is excluded by default; use `--no-default-excludes` to keep it.
- **New:** `--fail-under <percent>` quality gate and `--no-serve` for CI.
- **New:** `--root`/`-r` to find source files when the LCOV file has absolute (CI) or monorepo paths. The detail page explains how to fix a missing source.
- **New:** `--[no-]open` to skip launching the browser.
- **New:** `CoverageViewer.buildHandler` to embed or test the viewer without opening a socket.
- The server falls back to a free port when the requested one is busy, and the CLI prints the URL actually served.
- The CLI always prints the total coverage.
- Removed the `intl` dependency.
- Fixed the programmatic example in the README.
- Added CI on Linux, macOS and Windows.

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
