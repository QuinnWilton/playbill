defmodule Playbill.Commands.Section do
  @moduledoc "Adds a section heading to a notebook."

  @spec run(Path.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def run(path, name) do
    Playbill.Commands.Helpers.modify(path, fn notebook ->
      {:ok, Playbill.Notebook.append(notebook, {:section, name})}
    end)
  end
end
