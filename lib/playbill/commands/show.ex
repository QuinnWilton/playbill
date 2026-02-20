defmodule Playbill.Commands.Show do
  @moduledoc "Prints the notebook contents to stdout."

  alias Playbill.Serializer

  @spec run(Path.t()) :: {:ok, String.t()} | {:error, String.t()}
  def run(path) do
    case File.read(path) do
      {:ok, content} ->
        case Serializer.decode(content) do
          {:ok, notebook} -> {:ok, Serializer.encode(notebook)}
          {:error, reason} -> {:error, "failed to parse #{path}: #{inspect(reason)}"}
        end

      {:error, :enoent} ->
        {:error, "file not found: #{path}"}

      {:error, reason} ->
        {:error, "failed to read #{path}: #{reason}"}
    end
  end
end
