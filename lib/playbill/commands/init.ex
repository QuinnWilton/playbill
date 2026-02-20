defmodule Playbill.Commands.Init do
  @moduledoc "Creates a new notebook file."

  alias Playbill.{Notebook, Serializer}

  @spec run(Path.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def run(path, title, opts \\ []) do
    if File.exists?(path) do
      {:error, "file already exists: #{path}"}
    else
      deps =
        opts
        |> Keyword.get(:deps, [])
        |> parse_deps()

      notebook = Notebook.new(title, deps: deps)
      content = Serializer.encode(notebook)

      case File.write(path, content) do
        :ok -> {:ok, "created #{path}"}
        {:error, reason} -> {:error, "failed to write #{path}: #{reason}"}
      end
    end
  end

  defp parse_deps([]), do: []

  defp parse_deps(deps) when is_list(deps) do
    Enum.map(deps, fn
      {name, version} when is_atom(name) and is_binary(version) ->
        {name, version}

      {name, opts} when is_atom(name) and is_list(opts) ->
        {name, opts}

      dep when is_binary(dep) ->
        # Parse "kino:~> 0.18.0" or just "kino" (defaults to ">= 0.0.0").
        case String.split(dep, ":", parts: 2) do
          [name, version] -> {String.to_atom(name), version}
          [name] -> {String.to_atom(name), ">= 0.0.0"}
        end
    end)
  end
end
