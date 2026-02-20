# playbill

[![CI](https://github.com/QuinnWilton/playbill/actions/workflows/ci.yml/badge.svg)](https://github.com/QuinnWilton/playbill/actions/workflows/ci.yml)
[![Hex.pm](https://img.shields.io/hexpm/v/playbill.svg)](https://hex.pm/packages/playbill)
[![Docs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/playbill)

LiveBook notebook generator for agent demos.

Playbill helps agents build LiveBook notebooks (`.livemd`) incrementally via CLI commands. The resulting files open directly in LiveBook for interactive review with executable code cells, Kino widgets, and Mermaid diagrams.

Inspired by Simon Willison's [showboat](https://github.com/simonw/showboat) — the same idea, adapted for the BEAM ecosystem.

## Installation

### As an escript (recommended for CLI use)

```bash
cd playbill && mix escript.install
```

### As a dependency

```elixir
def deps do
  [
    {:playbill, "~> 0.1.0"}
  ]
end
```

## Usage

Agents discover playbill by running `playbill --help`, which prints a comprehensive reference covering all commands, stdin patterns, and a complete example session.

### Quick example

```bash
# Create a notebook with Kino dependency
playbill init demo.livemd "GenServer Demo" --deps kino:~>0.18.0

# Add commentary and structure
playbill note demo.livemd "A simple counter using GenServer."
playbill section demo.livemd "Implementation"

# Add code from stdin
cat <<'EOF' | playbill code demo.livemd
defmodule Counter do
  use GenServer
  def start_link(n), do: GenServer.start_link(__MODULE__, n, name: __MODULE__)
  def increment, do: GenServer.call(__MODULE__, :inc)
  def init(n), do: {:ok, n}
  def handle_call(:inc, _from, n), do: {:reply, n + 1, n + 1}
end
EOF

# Execute code and capture output
playbill section demo.livemd "Usage"
playbill exec demo.livemd "Counter.start_link(0); Counter.increment() |> IO.inspect()"

# Add a Mermaid diagram
echo "graph LR; Client-->Counter-->State" | playbill mermaid demo.livemd

# Verify all code cells still produce the same output
playbill verify demo.livemd
```

### Commands

| Command | Description | Stdin |
|---------|-------------|-------|
| `init <file> <title> [--deps ...]` | Create a new notebook | - |
| `section <file> <name>` | Add a section heading | - |
| `note <file> [text]` | Append markdown | yes |
| `code <file> [code]` | Add code cell (no execution) | yes |
| `exec <file> [code]` | Run code, embed output | yes |
| `table <file> [code]` | Wrap in Kino.DataTable | yes |
| `mermaid <file> [diagram]` | Wrap in Kino.Mermaid | yes |
| `pop <file>` | Remove last entry | - |
| `verify <file>` | Re-run all code, check outputs | - |
| `show <file>` | Print notebook to stdout | - |
| `extract <file>` | Emit commands to recreate file | - |

## License

MIT
