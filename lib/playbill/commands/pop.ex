defmodule Playbill.Commands.Pop do
  @moduledoc "Removes the last entry from a notebook."

  alias Playbill.Commands.Helpers

  @spec run(Path.t()) :: {:ok, String.t()} | {:error, String.t()}
  def run(path) do
    Helpers.modify(path, fn notebook ->
      case Playbill.Notebook.pop(notebook) do
        {nil, _notebook} -> {:error, "notebook has no entries to remove"}
        {_entry, notebook} -> {:ok, notebook}
      end
    end)
  end
end
