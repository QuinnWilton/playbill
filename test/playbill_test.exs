defmodule PlaybillTest do
  use ExUnit.Case, async: true

  alias Playbill.{Notebook, Serializer}

  describe "Notebook" do
    test "new/1 creates a notebook with a name" do
      nb = Notebook.new("My Demo")
      assert nb.name == "My Demo"
      assert nb.setup == nil
      assert nb.entries == []
    end

    test "new/2 with deps creates a setup cell" do
      nb = Notebook.new("Demo", deps: [{:kino, "~> 0.18.0"}])
      assert nb.setup == %{deps: [{:kino, "~> 0.18.0"}], code: nil}
    end

    test "append/2 adds entries" do
      nb =
        Notebook.new("Demo")
        |> Notebook.append({:section, "Intro"})
        |> Notebook.append({:markdown, "Hello world."})

      assert length(nb.entries) == 2
    end

    test "pop/1 removes last entry" do
      nb =
        Notebook.new("Demo")
        |> Notebook.append({:section, "A"})
        |> Notebook.append({:code, "1 + 1"})

      {entry, nb} = Notebook.pop(nb)
      assert entry == {:code, "1 + 1"}
      assert length(nb.entries) == 1
    end

    test "pop/1 on empty notebook returns nil" do
      {entry, nb} = Notebook.pop(Notebook.new("Demo"))
      assert entry == nil
      assert nb.entries == []
    end

    test "code_entries/1 collects code cells" do
      nb =
        Notebook.new("Demo")
        |> Notebook.append({:section, "A"})
        |> Notebook.append({:code, "x = 1"})
        |> Notebook.append({:markdown, "note"})
        |> Notebook.append({:code, "x + 1", "2"})

      assert Notebook.code_entries(nb) == [{"x = 1", nil}, {"x + 1", "2"}]
    end
  end

  describe "Notebook.format_dep/1" do
    test "formats version dep" do
      assert Notebook.format_dep({:kino, "~> 0.18.0"}) == "  {:kino, \"~> 0.18.0\"}"
    end

    test "formats path dep" do
      assert Notebook.format_dep({:pentiment, path: "/path/to/pentiment"}) ==
               "  {:pentiment, path: \"/path/to/pentiment\"}"
    end

    test "formats git dep" do
      assert Notebook.format_dep({:req, git: "https://github.com/wojtekmach/req"}) ==
               "  {:req, git: \"https://github.com/wojtekmach/req\"}"
    end
  end

  describe "Serializer.encode/1" do
    test "encodes a minimal notebook" do
      nb = Notebook.new("Hello")
      result = Serializer.encode(nb)

      assert result =~ "<!-- playbill:"
      assert result =~ "# Hello"
    end

    test "encodes setup cell with deps" do
      nb = Notebook.new("Demo", deps: [{:kino, "~> 0.18.0"}])
      result = Serializer.encode(nb)

      assert result =~ "Mix.install(["
      assert result =~ "{:kino, \"~> 0.18.0\"}"
    end

    test "encodes path dep without quoting the keyword" do
      nb = Notebook.new("Demo", deps: [{:pentiment, [path: "/path/to/pentiment"]}])
      result = Serializer.encode(nb)

      assert result =~ "{:pentiment, path: \"/path/to/pentiment\"}"
      refute result =~ "\"path:"
    end

    test "encodes git dep" do
      nb = Notebook.new("Demo", deps: [{:req, [git: "https://github.com/foo/bar"]}])
      result = Serializer.encode(nb)

      assert result =~ "{:req, git: \"https://github.com/foo/bar\"}"
    end

    test "encodes mixed version and path deps" do
      nb =
        Notebook.new("Demo",
          deps: [{:kino, "~> 0.18.0"}, {:pentiment, [path: "/path/to/pentiment"]}]
        )

      result = Serializer.encode(nb)

      assert result =~ "{:kino, \"~> 0.18.0\"}"
      assert result =~ "{:pentiment, path: \"/path/to/pentiment\"}"
    end

    test "encodes all entry types" do
      nb =
        Notebook.new("Demo")
        |> Notebook.append({:section, "Setup"})
        |> Notebook.append({:markdown, "Some notes here."})
        |> Notebook.append({:code, "IO.puts(\"hello\")"})
        |> Notebook.append({:code, "1 + 1", "2"})

      result = Serializer.encode(nb)

      assert result =~ "## Setup"
      assert result =~ "Some notes here."
      assert result =~ "```elixir\nIO.puts(\"hello\")\n```"
      assert result =~ "```elixir\n1 + 1\n```"
      assert result =~ "<!-- livebook:{\"output\":true} -->"
      assert result =~ "```\n2\n```"
    end
  end

  describe "Serializer round-trip" do
    test "decode(encode(notebook)) preserves structure" do
      nb =
        Notebook.new("Round Trip", deps: [{:kino, "~> 0.18.0"}])
        |> Notebook.append({:section, "First"})
        |> Notebook.append({:markdown, "Some markdown."})
        |> Notebook.append({:code, "x = 42"})
        |> Notebook.append({:section, "Second"})
        |> Notebook.append({:code, "x + 1", "43"})

      encoded = Serializer.encode(nb)
      assert {:ok, decoded} = Serializer.decode(encoded)

      assert decoded.name == nb.name
      assert decoded.setup.deps == nb.setup.deps
      assert decoded.entries == nb.entries
    end

    test "decode(encode(notebook)) preserves path deps" do
      nb = Notebook.new("Path Test", deps: [{:pentiment, [path: "/path/to/pentiment"]}])

      encoded = Serializer.encode(nb)
      assert {:ok, decoded} = Serializer.decode(encoded)

      assert decoded.setup.deps == [{:pentiment, [path: "/path/to/pentiment"]}]
    end

    test "decode(encode(notebook)) preserves mixed deps in order" do
      deps = [
        {:kino, "~> 0.18.0"},
        {:pentiment, [path: "/path/to/pentiment"]},
        {:req, [git: "https://github.com/foo/bar"]}
      ]

      nb = Notebook.new("Mixed", deps: deps)

      encoded = Serializer.encode(nb)
      assert {:ok, decoded} = Serializer.decode(encoded)

      assert decoded.setup.deps == deps
    end

    test "decode(encode(notebook)) with no setup" do
      nb =
        Notebook.new("Simple")
        |> Notebook.append({:section, "Only"})
        |> Notebook.append({:code, "1 + 1"})

      encoded = Serializer.encode(nb)
      assert {:ok, decoded} = Serializer.decode(encoded)

      assert decoded.name == "Simple"
      assert decoded.setup == nil
      assert decoded.entries == nb.entries
    end
  end
end
