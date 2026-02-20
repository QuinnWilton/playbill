defmodule Playbill.Commands.Note do
  @moduledoc "Adds a markdown note to a notebook."

  alias Playbill.Commands.Helpers

  @spec run(Path.t(), String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def run(path, text \\ nil) do
    text = Helpers.content_or_stdin(text)

    Helpers.modify(path, fn notebook ->
      {:ok, Playbill.Notebook.append(notebook, {:markdown, text})}
    end)
  end
end
