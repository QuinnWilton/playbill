defmodule Playbill.Notebook do
  @moduledoc """
  Data model for a LiveBook notebook.

  Uses a flat ordered list of entries rather than Livebook's nested
  section/cell hierarchy. This maps directly to the incremental append
  workflow that agents use to build notebooks.
  """

  @type t :: %__MODULE__{
          name: String.t(),
          setup: setup() | nil,
          entries: [entry()]
        }

  @type setup :: %{deps: [dep()], code: String.t() | nil}

  @type dep :: {atom(), String.t() | keyword()}

  @type entry ::
          {:section, String.t()}
          | {:markdown, String.t()}
          | {:code, String.t()}
          | {:code, String.t(), output :: String.t()}

  @enforce_keys [:name]
  defstruct name: nil, setup: nil, entries: []

  @doc "Creates a new notebook with the given name."
  @spec new(String.t(), keyword()) :: t()
  def new(name, opts \\ []) when is_binary(name) do
    deps = Keyword.get(opts, :deps, [])

    setup =
      case deps do
        [] -> nil
        deps -> %{deps: deps, code: nil}
      end

    %__MODULE__{name: name, setup: setup}
  end

  @doc "Appends an entry to the notebook."
  @spec append(t(), entry()) :: t()
  def append(%__MODULE__{} = notebook, entry) do
    %{notebook | entries: notebook.entries ++ [entry]}
  end

  @doc "Removes the last entry from the notebook."
  @spec pop(t()) :: {entry() | nil, t()}
  def pop(%__MODULE__{entries: []} = notebook), do: {nil, notebook}

  def pop(%__MODULE__{entries: entries} = notebook) do
    {last, rest} = List.pop_at(entries, -1)
    {last, %{notebook | entries: rest}}
  end

  @doc "Returns all code entries (with and without output) in order."
  @spec code_entries(t()) :: [{String.t(), String.t() | nil}]
  def code_entries(%__MODULE__{} = notebook) do
    notebook.entries
    |> Enum.flat_map(fn
      {:code, code} -> [{code, nil}]
      {:code, code, output} -> [{code, output}]
      _ -> []
    end)
  end

  @doc "Formats a dependency tuple as a Mix.install line."
  @spec format_dep(dep()) :: String.t()
  def format_dep({name, version}) when is_atom(name) and is_binary(version) do
    "  {#{inspect(name)}, #{inspect(version)}}"
  end

  def format_dep({name, opts}) when is_atom(name) and is_list(opts) do
    formatted_opts = Enum.map_join(opts, ", ", fn {k, v} -> "#{k}: #{inspect(v)}" end)
    "  {#{inspect(name)}, #{formatted_opts}}"
  end
end
