defmodule Playbill.Commands.Exec do
  @moduledoc "Executes code and embeds the output in the notebook."

  alias Playbill.Commands.Helpers
  alias Playbill.{Executor, Serializer}

  @spec run(Path.t(), String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def run(path, code \\ nil) do
    code = Helpers.content_or_stdin(code)

    with {:ok, content} <- read_file(path),
         {:ok, notebook} <- Serializer.decode(content),
         {:ok, output} <- Executor.run(notebook, code) do
      notebook = Playbill.Notebook.append(notebook, {:code, code, output})

      case File.write(path, Serializer.encode(notebook)) do
        :ok -> {:ok, output}
        {:error, reason} -> {:error, "failed to write #{path}: #{reason}"}
      end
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
