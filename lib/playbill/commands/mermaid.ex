defmodule Playbill.Commands.Mermaid do
  @moduledoc "Adds a Mermaid diagram cell wrapped in `Kino.Mermaid.new/1`."

  alias Playbill.Commands.Helpers

  @spec run(Path.t(), String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def run(path, diagram \\ nil) do
    diagram = Helpers.content_or_stdin(diagram)
    code = wrap_mermaid(diagram)

    Helpers.modify(path, fn notebook ->
      {:ok, Playbill.Notebook.append(notebook, {:code, code})}
    end)
  end

  defp wrap_mermaid(diagram) do
    escaped = String.replace(diagram, "\"", "\\\"")

    """
    Kino.Mermaid.new(\"""
    #{escaped}
    \""")\
    """
  end
end
