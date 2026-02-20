defmodule Playbill.Commands.Extract do
  @moduledoc "Emits a command sequence that recreates the notebook."

  alias Playbill.Serializer

  @spec run(Path.t()) :: {:ok, String.t()} | {:error, String.t()}
  def run(path) do
    with {:ok, content} <- read_file(path),
         {:ok, notebook} <- Serializer.decode(content) do
      commands = extract_commands(path, notebook)
      {:ok, Enum.join(commands, "\n")}
    end
  end

  defp extract_commands(path, notebook) do
    init = init_command(path, notebook)
    entry_commands = Enum.map(notebook.entries, &entry_command(path, &1))
    [init | entry_commands]
  end

  defp init_command(path, notebook) do
    deps_flags =
      case notebook.setup do
        nil ->
          ""

        %{deps: []} ->
          ""

        %{deps: deps} ->
          {version_deps, keyword_deps} =
            Enum.split_with(deps, fn {_name, v} -> is_binary(v) end)

          {path_deps, git_deps} =
            Enum.split_with(keyword_deps, fn {_name, opts} -> Keyword.has_key?(opts, :path) end)

          flags = ""

          flags =
            case version_deps do
              [] ->
                flags

              _ ->
                dep_str = Enum.map_join(version_deps, ",", fn {name, ver} -> "#{name}:#{ver}" end)
                flags <> " --deps #{shell_escape(dep_str)}"
            end

          flags =
            case path_deps do
              [] ->
                flags

              _ ->
                dep_str =
                  Enum.map_join(path_deps, ",", fn {name, opts} -> "#{name}:#{opts[:path]}" end)

                flags <> " --path-deps #{shell_escape(dep_str)}"
            end

          case git_deps do
            [] ->
              flags

            _ ->
              dep_str =
                Enum.map_join(git_deps, ",", fn {name, opts} -> "#{name}:#{opts[:git]}" end)

              flags <> " --git-deps #{shell_escape(dep_str)}"
          end
      end

    "playbill init #{shell_escape(path)} #{shell_escape(notebook.name)}#{deps_flags}"
  end

  defp entry_command(path, {:section, name}) do
    "playbill section #{shell_escape(path)} #{shell_escape(name)}"
  end

  defp entry_command(path, {:markdown, text}) do
    "echo #{shell_escape(text)} | playbill note #{shell_escape(path)}"
  end

  defp entry_command(path, {:code, code}) do
    "echo #{shell_escape(code)} | playbill code #{shell_escape(path)}"
  end

  defp entry_command(path, {:code, code, _output}) do
    "echo #{shell_escape(code)} | playbill exec #{shell_escape(path)}"
  end

  defp shell_escape(str) do
    if String.contains?(str, [" ", "'", "\"", "\n", "$", "`", "\\", "|", ";", "&"]) do
      "'" <> String.replace(str, "'", "'\\''") <> "'"
    else
      str
    end
  end

  defp read_file(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, :enoent} -> {:error, "file not found: #{path}"}
      {:error, reason} -> {:error, "failed to read #{path}: #{reason}"}
    end
  end
end
