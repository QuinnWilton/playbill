defmodule Playbill do
  @moduledoc """
  LiveBook notebook generator for agent demos.

  Agents build notebooks incrementally via CLI commands, then users open
  the resulting `.livemd` files in LiveBook for interactive review.
  """

  alias Playbill.{Notebook, Serializer}

  @version Mix.Project.config()[:version]

  @doc "Returns the current version."
  @spec version() :: String.t()
  def version, do: @version

  @doc "Creates a new notebook with the given name and optional deps."
  @spec new(String.t(), keyword()) :: Notebook.t()
  def new(name, opts \\ []) do
    Notebook.new(name, opts)
  end

  @doc "Reads a notebook from a `.livemd` file."
  @spec read(Path.t()) :: {:ok, Notebook.t()} | {:error, term()}
  def read(path) do
    case File.read(path) do
      {:ok, content} -> Serializer.decode(content)
      {:error, reason} -> {:error, {:file, reason}}
    end
  end

  @doc "Writes a notebook to a `.livemd` file."
  @spec write(Notebook.t(), Path.t()) :: :ok | {:error, term()}
  def write(notebook, path) do
    content = Serializer.encode(notebook)
    File.write(path, content)
  end
end
