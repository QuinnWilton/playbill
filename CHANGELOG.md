# Changelog

## Unreleased

### Added

- Path dependency support (`--path-deps name:path`) for local deps in Mix.install
- Git dependency support (`--git-deps name:url`) for git deps in Mix.install
- `Notebook.format_dep/1` shared formatter for version and keyword deps
- Extract command emits `--path-deps` and `--git-deps` flags for keyword deps

### Fixed

- Serializer no longer wraps keyword deps in quotes (was producing `"path:/..."` instead of `path: "/..."`)
- Decoder now recognizes keyword-style deps (path, git) in Mix.install blocks

- Initial release
- Notebook data model with flat entry list
- `.livemd` serializer with round-trip fidelity
- CLI with 11 subcommands: init, section, note, code, exec, table, mermaid, pop, verify, show, extract
- Code execution via Elixir subprocess with binding accumulation
- Kino.DataTable and Kino.Mermaid wrappers
- Stdin support for multi-line content
- Dense `--help` text designed for agent discoverability
