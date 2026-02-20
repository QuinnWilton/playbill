defmodule Playbill.SerializerPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Playbill.{Notebook, Serializer}

  # --- Generators ---

  defp notebook_gen do
    gen all(
          name <- name_gen(),
          setup <- one_of([constant(nil), setup_gen()]),
          entries <- list_of(entry_gen(), max_length: 8)
        ) do
      %Notebook{name: name, setup: setup, entries: entries}
    end
  end

  defp name_gen do
    # Printable strings without newlines or leading/trailing whitespace.
    gen all(str <- string(:printable, min_length: 1, max_length: 40)) do
      str
      |> String.replace("\n", " ")
      |> String.replace("\r", " ")
      |> String.trim()
      |> then(fn
        "" -> "Untitled"
        s -> s
      end)
    end
  end

  defp setup_gen do
    gen all(deps <- list_of(dep_gen(), min_length: 1, max_length: 4)) do
      %{deps: deps, code: nil}
    end
  end

  defp dep_gen do
    one_of([version_dep_gen(), path_dep_gen(), git_dep_gen()])
  end

  defp version_dep_gen do
    gen all(
          name <- atom(:alphanumeric),
          major <- integer(0..9),
          minor <- integer(0..20),
          patch <- integer(0..30)
        ) do
      {name, "~> #{major}.#{minor}.#{patch}"}
    end
  end

  defp path_dep_gen do
    gen all(
          name <- atom(:alphanumeric),
          segments <-
            list_of(string(:alphanumeric, min_length: 1, max_length: 10),
              min_length: 1,
              max_length: 4
            )
        ) do
      {name, [path: "/" <> Enum.join(segments, "/")]}
    end
  end

  defp git_dep_gen do
    gen all(
          name <- atom(:alphanumeric),
          owner <- string(:alphanumeric, min_length: 1, max_length: 10),
          repo <- string(:alphanumeric, min_length: 1, max_length: 10)
        ) do
      {name, [git: "https://github.com/#{owner}/#{repo}"]}
    end
  end

  defp entry_gen do
    one_of([
      section_gen(),
      markdown_gen(),
      code_gen(),
      code_with_output_gen()
    ])
  end

  defp section_gen do
    gen all(name <- name_gen()) do
      {:section, name}
    end
  end

  defp markdown_gen do
    # Markdown text that won't be confused with code fences or section headers.
    gen all(text <- safe_text_gen()) do
      {:markdown, text}
    end
  end

  defp code_gen do
    gen all(code <- safe_code_gen()) do
      {:code, code}
    end
  end

  defp code_with_output_gen do
    gen all(
          code <- safe_code_gen(),
          output <- safe_text_gen()
        ) do
      {:code, code, output}
    end
  end

  # Text that won't be misinterpreted by the parser.
  defp safe_text_gen do
    gen all(str <- string(:printable, min_length: 1, max_length: 80)) do
      str
      |> String.replace(~r/^## /m, "-- ")
      |> String.replace(~r/^# /m, "- ")
      |> String.replace(~r/^```/m, "---")
      |> String.replace("<!-- livebook:", "<!--- livebook:")
      |> String.replace("<!-- playbill:", "<!--- playbill:")
      |> String.replace("\r", "")
      |> String.trim()
      |> then(fn
        "" -> "text"
        s -> s
      end)
    end
  end

  defp safe_code_gen do
    gen all(str <- string(:printable, min_length: 1, max_length: 60)) do
      str
      |> String.replace(~r/^```/m, "# ```")
      |> String.replace("<!-- livebook:", "# <!-- livebook:")
      |> String.replace("\r", "")
      |> String.trim()
      |> then(fn
        "" -> "nil"
        s -> s
      end)
    end
  end

  # --- Properties ---

  property "encode/decode round-trip preserves notebook structure" do
    check all(notebook <- notebook_gen(), max_runs: 100) do
      encoded = Serializer.encode(notebook)
      assert {:ok, decoded} = Serializer.decode(encoded)

      assert decoded.name == notebook.name

      # Setup deps match.
      case notebook.setup do
        nil -> assert decoded.setup == nil
        %{deps: deps} -> assert decoded.setup.deps == deps
      end

      # Entries match.
      assert decoded.entries == notebook.entries
    end
  end

  property "encode always produces valid UTF-8" do
    check all(notebook <- notebook_gen(), max_runs: 50) do
      encoded = Serializer.encode(notebook)
      assert String.valid?(encoded)
    end
  end

  property "encode always starts with playbill metadata comment" do
    check all(notebook <- notebook_gen(), max_runs: 50) do
      encoded = Serializer.encode(notebook)
      assert String.starts_with?(encoded, "<!-- playbill:")
    end
  end

  property "encode always contains the notebook title" do
    check all(notebook <- notebook_gen(), max_runs: 50) do
      encoded = Serializer.encode(notebook)
      assert encoded =~ "# #{notebook.name}"
    end
  end
end
