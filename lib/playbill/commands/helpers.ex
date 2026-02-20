defmodule Playbill.Commands.Helpers do
  @moduledoc false

  alias Playbill.{Serializer}

  @doc """
  Reads a notebook from disk, applies a transformation, and writes it back.

  The function receives a `Playbill.Notebook` and must return
  `{:ok, notebook}` or `{:error, reason}`.
  """
  @spec modify(Path.t(), (Playbill.Notebook.t() ->
                            {:ok, Playbill.Notebook.t()} | {:error, String.t()})) ::
          {:ok, String.t()} | {:error, String.t()}
  def modify(path, fun) do
    with {:ok, content} <- read_file(path),
         {:ok, notebook} <- Serializer.decode(content),
         {:ok, notebook} <- fun.(notebook) do
      content = Serializer.encode(notebook)

      case File.write(path, content) do
        :ok -> {:ok, "ok"}
        {:error, reason} -> {:error, "failed to write #{path}: #{reason}"}
      end
    end
  end

  @doc "Reads content from stdin if no argument given, otherwise returns the argument."
  @spec content_or_stdin(String.t() | nil) :: String.t()
  def content_or_stdin(nil), do: IO.read(:stdio, :eof) |> String.trim_trailing("\n")
  def content_or_stdin(content), do: content

  defp read_file(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, :enoent} -> {:error, "file not found: #{path}"}
      {:error, reason} -> {:error, "failed to read #{path}: #{reason}"}
    end
  end
end
