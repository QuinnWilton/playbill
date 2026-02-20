defmodule Playbill.Commands.Code do
  @moduledoc "Adds a code cell to a notebook (no execution)."

  alias Playbill.Commands.Helpers

  @spec run(Path.t(), String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def run(path, code \\ nil) do
    code = Helpers.content_or_stdin(code)

    Helpers.modify(path, fn notebook ->
      {:ok, Playbill.Notebook.append(notebook, {:code, code})}
    end)
  end
end
