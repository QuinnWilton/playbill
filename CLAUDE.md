# playbill

LiveBook notebook generator for agent demos.

This project inherits all shared conventions from the top-level CLAUDE.md.

## What it does

Playbill helps agents build LiveBook notebooks (`.livemd`) incrementally via CLI commands. Each command reads the notebook from disk, appends an entry, and writes it back. The resulting files open directly in LiveBook for interactive review.

## Architecture

```
lib/
├── playbill.ex                    # Public API facade (new, read, write)
├── playbill/
│   ├── cli.ex                     # Hand-rolled CLI with dense --help
│   ├── notebook.ex                # Flat entry-list data model
│   ├── serializer.ex              # .livemd encode/decode
│   ├── executor.ex                # Code execution via elixir subprocess
│   └── commands/
│       ├── helpers.ex             # Shared read-modify-write pattern
│       ├── init.ex                # Create notebook
│       ├── section.ex             # Add section heading
│       ├── note.ex                # Add markdown
│       ├── code.ex                # Add code cell
│       ├── exec.ex                # Execute code, embed output
│       ├── table.ex               # Kino.DataTable wrapper
│       ├── mermaid.ex             # Kino.Mermaid wrapper
│       ├── pop.ex                 # Remove last entry
│       ├── verify.ex              # Re-run code, check outputs
│       ├── show.ex                # Print notebook
│       └── extract.ex             # Emit recreation commands
```

### Key design decisions

- **Flat entry list** instead of Livebook's nested Section > Cell hierarchy. Simpler, maps directly to the incremental append workflow.
- **No optimus** for CLI parsing. Hand-rolled args with a single dense `--help` text, following showboat's pattern of making help output comprehensive enough for agent self-discovery.
- **Subprocess execution** via temp `.exs` files. All prior code cells concatenated so bindings accumulate. Setup cell's `Mix.install` runs naturally.

## Development commands

```bash
mix test                      # run all tests
mix format                    # format code
mix format --check-formatted  # check formatting
mix credo --strict            # lint
mix dialyzer                  # static analysis
mix escript.build             # build CLI binary
```

## Commit message style

```
[component] brief description

Optional longer explanation.
```

## Testing conventions

- Unit tests mirror `lib/` structure in `test/`.
- Test support modules go in `test/support/`.
- Use `stream_data` for property-based testing (serializer round-trip).
- Executor tests are `async: false` (subprocess execution).
- Use `@moduletag :tmp_dir` for file-based command tests.

## Changelog

Every user-visible change must have an entry in `CHANGELOG.md` under an `## Unreleased` section at the top.
