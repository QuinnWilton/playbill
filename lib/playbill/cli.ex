defmodule Playbill.CLI do
  @moduledoc """
  Command-line interface for Playbill using Optimus.

  Escript entry point that dispatches to command modules.
  """

  alias Playbill.Commands.{Init, Section, Note, Code, Mermaid, Pop, Show}

  @doc "Escript entry point."
  @spec main([String.t()]) :: no_return()
  def main(argv) do
    System.halt(run(argv))
  end

  @doc "Runs the CLI and returns an exit code."
  @spec run([String.t()]) :: non_neg_integer()
  def run(argv) do
    opt = optimus()

    case Optimus.parse(opt, argv) do
      {:ok, subcommands, parsed} when is_list(subcommands) ->
        dispatch(subcommands, parsed)

      {:ok, _parsed} ->
        IO.puts("Usage: playbill <command> [options]")
        IO.puts("Run 'playbill --help' for more information.")
        1

      {:error, errors} ->
        for error <- List.wrap(errors), do: IO.puts(:stderr, "error: #{error}")
        1

      {:error, _sub, errors} ->
        for error <- List.wrap(errors), do: IO.puts(:stderr, "error: #{error}")
        1

      :help ->
        IO.puts(Optimus.help(opt))
        0

      {:help, [subcommand]} ->
        {subopt, _path} = Optimus.fetch_subcommand(opt, [subcommand])
        IO.puts(Optimus.help(subopt))
        0

      :version ->
        IO.puts(Playbill.version())
        0
    end
  end

  defp optimus do
    Optimus.new!(
      name: "playbill",
      description: "LiveBook notebook generator for agent demos.",
      version: Playbill.version(),
      allow_unknown_args: false,
      parse_double_dash: true,
      subcommands: [
        init: init_command(),
        section: section_command(),
        note: note_command(),
        code: code_command(),
        exec: exec_command(),
        table: table_command(),
        mermaid: mermaid_command(),
        pop: pop_command(),
        verify: verify_command(),
        show: show_command(),
        extract: extract_command()
      ]
    )
  end

  # --- Subcommand definitions ---

  defp init_command do
    [
      name: "init",
      about: "Create a new notebook",
      args: [
        file: [value_name: "FILE", help: "Path to .livemd file", required: true, parser: :string],
        title: [value_name: "TITLE", help: "Notebook title", required: true, parser: :string]
      ],
      options: [
        deps: [
          long: "--deps",
          short: "-d",
          help: "Comma-separated deps (e.g. kino,vega_lite)",
          parser: :string
        ]
      ]
    ]
  end

  defp section_command do
    [
      name: "section",
      about: "Add a section heading",
      args: [
        file: file_arg(),
        name: [value_name: "NAME", help: "Section name", required: true, parser: :string]
      ]
    ]
  end

  defp note_command do
    [
      name: "note",
      about: "Add a markdown note (reads stdin if text omitted)",
      args: [
        file: file_arg(),
        text: [value_name: "TEXT", help: "Markdown text", required: false, parser: :string]
      ]
    ]
  end

  defp code_command do
    [
      name: "code",
      about: "Add a code cell (reads stdin if code omitted)",
      args: [
        file: file_arg(),
        code: [value_name: "CODE", help: "Elixir code", required: false, parser: :string]
      ]
    ]
  end

  defp exec_command do
    [
      name: "exec",
      about: "Execute code and embed output (reads stdin if code omitted)",
      args: [
        file: file_arg(),
        code: [value_name: "CODE", help: "Elixir code", required: false, parser: :string]
      ]
    ]
  end

  defp table_command do
    [
      name: "table",
      about: "Add a Kino.DataTable cell (reads stdin if code omitted)",
      args: [
        file: file_arg(),
        code: [
          value_name: "CODE",
          help: "Expression returning tabular data",
          required: false,
          parser: :string
        ]
      ]
    ]
  end

  defp mermaid_command do
    [
      name: "mermaid",
      about: "Add a Kino.Mermaid diagram (reads stdin if diagram omitted)",
      args: [
        file: file_arg(),
        diagram: [
          value_name: "DIAGRAM",
          help: "Mermaid diagram source",
          required: false,
          parser: :string
        ]
      ]
    ]
  end

  defp pop_command do
    [
      name: "pop",
      about: "Remove the last entry",
      args: [file: file_arg()]
    ]
  end

  defp verify_command do
    [
      name: "verify",
      about: "Re-run all code cells and check outputs",
      args: [file: file_arg()]
    ]
  end

  defp show_command do
    [
      name: "show",
      about: "Print notebook to stdout",
      args: [file: file_arg()]
    ]
  end

  defp extract_command do
    [
      name: "extract",
      about: "Emit command sequence to recreate the notebook",
      args: [file: file_arg()]
    ]
  end

  defp file_arg do
    [value_name: "FILE", help: "Path to .livemd file", required: true, parser: :string]
  end

  # --- Dispatch ---

  defp dispatch([:init], parsed) do
    path = parsed.args.file
    title = parsed.args.title
    deps_str = Map.get(parsed.options, :deps)

    opts =
      case deps_str do
        nil -> []
        str -> [deps: parse_dep_string(str)]
      end

    handle_result(Init.run(path, title, opts))
  end

  defp dispatch([:section], parsed) do
    handle_result(Section.run(parsed.args.file, parsed.args.name))
  end

  defp dispatch([:note], parsed) do
    handle_result(Note.run(parsed.args.file, Map.get(parsed.args, :text)))
  end

  defp dispatch([:code], parsed) do
    handle_result(Code.run(parsed.args.file, Map.get(parsed.args, :code)))
  end

  defp dispatch([:exec], parsed) do
    alias Playbill.Commands.Exec
    handle_result(Exec.run(parsed.args.file, Map.get(parsed.args, :code)))
  end

  defp dispatch([:table], parsed) do
    alias Playbill.Commands.Table
    handle_result(Table.run(parsed.args.file, Map.get(parsed.args, :code)))
  end

  defp dispatch([:mermaid], parsed) do
    handle_result(Mermaid.run(parsed.args.file, Map.get(parsed.args, :diagram)))
  end

  defp dispatch([:pop], parsed) do
    handle_result(Pop.run(parsed.args.file))
  end

  defp dispatch([:verify], parsed) do
    alias Playbill.Commands.Verify
    handle_result(Verify.run(parsed.args.file))
  end

  defp dispatch([:show], parsed) do
    case Show.run(parsed.args.file) do
      {:ok, content} ->
        IO.write(content)
        0

      {:error, msg} ->
        IO.puts(:stderr, "error: #{msg}")
        1
    end
  end

  defp dispatch([:extract], parsed) do
    alias Playbill.Commands.Extract
    handle_result(Extract.run(parsed.args.file))
  end

  defp dispatch(subcommands, _parsed) do
    IO.puts(:stderr, "unknown command: #{inspect(subcommands)}")
    1
  end

  defp handle_result({:ok, msg}) do
    IO.puts(msg)
    0
  end

  defp handle_result({:error, msg}) do
    IO.puts(:stderr, "error: #{msg}")
    1
  end

  defp parse_dep_string(str) do
    str
    |> String.split(",", trim: true)
    |> Enum.map(fn dep ->
      dep = String.trim(dep)

      case String.split(dep, ":", parts: 2) do
        [name, version] -> {String.to_atom(name), version}
        [name] -> {String.to_atom(name), ">= 0.0.0"}
      end
    end)
  end
end
