defmodule Playbill.Commands.Table do
  @moduledoc "Adds a code cell that wraps a result in `Kino.DataTable.new/1`."

  alias Playbill.Commands.Helpers

  @spec run(Path.t(), String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def run(path, code \\ nil) do
    code = Helpers.content_or_stdin(code)
    wrapped = wrap_table(code)

    Helpers.modify(path, fn notebook ->
      {:ok, Playbill.Notebook.append(notebook, {:code, wrapped})}
    end)
  end

  defp wrap_table(code) do
    """
    #{String.trim(code)}
    |> Kino.DataTable.new()\
    """
  end
end
