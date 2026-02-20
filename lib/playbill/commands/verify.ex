defmodule Playbill.Commands.Verify do
  @moduledoc "Re-runs all code cells and checks outputs against stored values."

  alias Playbill.{Executor, Serializer}

  @spec run(Path.t()) :: {:ok, String.t()} | {:error, String.t()}
  def run(path) do
    with {:ok, content} <- read_file(path),
         {:ok, notebook} <- Serializer.decode(content),
         {:ok, results} <- Executor.verify(notebook) do
      format_results(results)
    end
  end

  defp format_results([]) do
    {:ok, "no code cells to verify"}
  end

  defp format_results(results) do
    {passed, failed} =
      Enum.split_with(results, fn
        {_code, nil, _actual} -> true
        {_code, expected, actual} -> expected == actual
      end)

    lines =
      Enum.map(results, fn
        {code, nil, _actual} ->
          "  PASS (no expected output): #{truncate(code)}"

        {code, expected, actual} when expected == actual ->
          "  PASS: #{truncate(code)}"

        {code, expected, actual} ->
          "  FAIL: #{truncate(code)}\n    expected: #{truncate(expected)}\n    actual:   #{truncate(actual)}"
      end)

    summary = "#{length(passed)} passed, #{length(failed)} failed"

    output = Enum.join(lines, "\n") <> "\n\n" <> summary

    if failed == [] do
      {:ok, output}
    else
      {:error, output}
    end
  end

  defp truncate(str) do
    str = String.replace(str, "\n", " ")

    if String.length(str) > 60 do
      String.slice(str, 0, 57) <> "..."
    else
      str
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
