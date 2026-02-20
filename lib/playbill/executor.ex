defmodule Playbill.Executor do
  @moduledoc """
  Executes Elixir code by shelling out to `elixir -e`.

  All prior code cells are concatenated so that bindings and module
  definitions accumulate, just as they would in a LiveBook session.
  The setup cell's `Mix.install` call runs naturally in the subprocess.
  """

  alias Playbill.Notebook

  @doc """
  Executes a code snippet in the context of all prior code cells.

  Returns `{:ok, output}` with captured stdout, or `{:error, reason}`.
  """
  @spec run(Notebook.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def run(%Notebook{} = notebook, code) do
    full_code = build_script(notebook, code)
    execute(full_code)
  end

  @doc """
  Verifies all code cells in a notebook by re-executing them.

  Returns `{:ok, results}` where each result is `{code, expected, actual}`,
  or `{:error, reason}` if execution fails.
  """
  @spec verify(Notebook.t()) :: {:ok, [verification_result()]} | {:error, String.t()}
  @type verification_result :: {String.t(), String.t() | nil, String.t()}
  def verify(%Notebook{} = notebook) do
    code_cells = Notebook.code_entries(notebook)

    if code_cells == [] do
      {:ok, []}
    else
      verify_cells(notebook, code_cells)
    end
  end

  defp verify_cells(notebook, code_cells) do
    # Build a script that runs all code cells, capturing output per cell.
    setup_code = setup_code(notebook)

    {results, _} =
      Enum.map_reduce(code_cells, [], fn {code, expected}, prior_codes ->
        all_prior = prior_codes
        script = build_concatenated_script(setup_code, all_prior, code)

        result =
          case execute(script) do
            {:ok, output} -> {code, expected, String.trim_trailing(output)}
            {:error, reason} -> {code, expected, "ERROR: #{reason}"}
          end

        {result, prior_codes ++ [code]}
      end)

    {:ok, results}
  end

  defp build_script(%Notebook{} = notebook, code) do
    setup = setup_code(notebook)
    prior_codes = notebook |> Notebook.code_entries() |> Enum.map(&elem(&1, 0))
    build_concatenated_script(setup, prior_codes, code)
  end

  defp build_concatenated_script(setup, prior_codes, code) do
    parts =
      [setup | prior_codes]
      |> Enum.reject(&is_nil/1)
      |> Kernel.++([code])

    Enum.join(parts, "\n\n")
  end

  defp setup_code(%Notebook{setup: nil}), do: nil

  defp setup_code(%Notebook{setup: %{deps: deps, code: extra}}) do
    install_lines =
      deps
      |> Enum.map(fn {name, version} ->
        "  {#{inspect(name)}, #{inspect(version)}}"
      end)
      |> Enum.join(",\n")

    install = "Mix.install([\n#{install_lines}\n])"

    case extra do
      nil -> install
      code -> install <> "\n\n" <> code
    end
  end

  defp execute(code) do
    # Write code to a temp file to avoid shell escaping issues.
    tmp_path =
      System.tmp_dir!() |> Path.join("playbill_exec_#{:erlang.unique_integer([:positive])}.exs")

    try do
      File.write!(tmp_path, code)

      case System.cmd("elixir", [tmp_path], stderr_to_stdout: true, env: [{"MIX_QUIET", "1"}]) do
        {output, 0} -> {:ok, String.trim_trailing(output)}
        {output, _code} -> {:error, String.trim_trailing(output)}
      end
    after
      File.rm(tmp_path)
    end
  end
end
