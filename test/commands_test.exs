defmodule Playbill.CommandsTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Playbill.Commands.{Code, Extract, Init, Mermaid, Note, Pop, Section, Show, Table}
  alias Playbill.Serializer

  @moduletag :tmp_dir

  describe "init" do
    test "creates a new notebook file", %{tmp_dir: dir} do
      path = Path.join(dir, "demo.livemd")
      assert {:ok, _} = Init.run(path, "My Demo")
      assert File.exists?(path)

      content = File.read!(path)
      assert content =~ "# My Demo"
    end

    test "creates a notebook with deps", %{tmp_dir: dir} do
      path = Path.join(dir, "demo.livemd")
      assert {:ok, _} = Init.run(path, "Demo", deps: [{:kino, "~> 0.18.0"}])

      content = File.read!(path)
      assert content =~ "Mix.install(["
      assert content =~ "{:kino, \"~> 0.18.0\"}"
    end

    test "creates a notebook with string deps", %{tmp_dir: dir} do
      path = Path.join(dir, "demo.livemd")
      assert {:ok, _} = Init.run(path, "Demo", deps: ["kino:~> 0.18.0"])

      content = File.read!(path)
      assert content =~ "{:kino, \"~> 0.18.0\"}"
    end

    test "creates a notebook with path deps", %{tmp_dir: dir} do
      path = Path.join(dir, "demo.livemd")

      assert {:ok, _} =
               Init.run(path, "Demo", deps: [{:pentiment, [path: "/path/to/pentiment"]}])

      content = File.read!(path)
      assert content =~ "{:pentiment, path: \"/path/to/pentiment\"}"
      refute content =~ "\"path:"
    end

    test "creates a notebook with mixed deps", %{tmp_dir: dir} do
      path = Path.join(dir, "demo.livemd")

      deps = [
        {:kino, "~> 0.18.0"},
        {:pentiment, [path: "/path/to/pentiment"]}
      ]

      assert {:ok, _} = Init.run(path, "Demo", deps: deps)

      content = File.read!(path)
      assert content =~ "{:kino, \"~> 0.18.0\"}"
      assert content =~ "{:pentiment, path: \"/path/to/pentiment\"}"
    end

    test "refuses to overwrite existing file", %{tmp_dir: dir} do
      path = Path.join(dir, "demo.livemd")
      File.write!(path, "existing")
      assert {:error, "file already exists: " <> _} = Init.run(path, "Demo")
    end
  end

  describe "section" do
    test "adds a section to an existing notebook", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      assert {:ok, _} = Section.run(path, "Introduction")

      {:ok, nb} = read_notebook(path)
      assert nb.entries == [{:section, "Introduction"}]
    end
  end

  describe "note" do
    test "adds markdown text", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      assert {:ok, _} = Note.run(path, "Hello **world**.")

      {:ok, nb} = read_notebook(path)
      assert nb.entries == [{:markdown, "Hello **world**."}]
    end
  end

  describe "code" do
    test "adds a code cell", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      assert {:ok, _} = Code.run(path, "IO.puts(\"hello\")")

      {:ok, nb} = read_notebook(path)
      assert nb.entries == [{:code, "IO.puts(\"hello\")"}]
    end
  end

  describe "mermaid" do
    test "wraps diagram in Kino.Mermaid.new/1", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      diagram = "graph TD\n  A --> B"
      assert {:ok, _} = Mermaid.run(path, diagram)

      {:ok, nb} = read_notebook(path)
      [{:code, code}] = nb.entries
      assert code =~ "Kino.Mermaid.new"
      assert code =~ "graph TD"
      assert code =~ "A --> B"
    end
  end

  describe "pop" do
    test "removes the last entry", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      Code.run(path, "first")
      Code.run(path, "second")
      assert {:ok, _} = Pop.run(path)

      {:ok, nb} = read_notebook(path)
      assert nb.entries == [{:code, "first"}]
    end

    test "errors on empty notebook", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      assert {:error, "notebook has no entries to remove"} = Pop.run(path)
    end
  end

  describe "show" do
    test "returns the notebook contents", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      Section.run(path, "Intro")
      Code.run(path, "1 + 1")

      assert {:ok, content} = Show.run(path)
      assert content =~ "# Test"
      assert content =~ "## Intro"
      assert content =~ "1 + 1"
    end

    test "errors on missing file", %{tmp_dir: dir} do
      path = Path.join(dir, "nope.livemd")
      assert {:error, "file not found: " <> _} = Show.run(path)
    end
  end

  describe "table" do
    test "wraps code in Kino.DataTable.new/1", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      assert {:ok, _} = Table.run(path, "[%{name: \"Alice\", age: 30}]")

      {:ok, nb} = read_notebook(path)
      [{:code, code}] = nb.entries
      assert code =~ "Kino.DataTable.new()"
      assert code =~ "%{name: \"Alice\", age: 30}"
    end
  end

  describe "extract" do
    test "emits command sequence to recreate notebook", %{tmp_dir: dir} do
      path = setup_notebook(dir, "Test")
      Section.run(path, "Intro")
      Note.run(path, "Hello world.")
      Code.run(path, "1 + 1")

      assert {:ok, output} = Extract.run(path)
      assert output =~ "playbill init"
      assert output =~ "playbill section"
      assert output =~ "playbill note"
      assert output =~ "playbill code"
    end

    test "emits --path-deps for path deps", %{tmp_dir: dir} do
      path = Path.join(dir, "extract_path.livemd")

      deps = [
        {:kino, "~> 0.18.0"},
        {:pentiment, [path: "/path/to/pentiment"]}
      ]

      {:ok, _} = Init.run(path, "Extract Test", deps: deps)

      assert {:ok, output} = Extract.run(path)
      assert output =~ "--deps"
      assert output =~ "kino:~> 0.18.0"
      assert output =~ "--path-deps pentiment:/path/to/pentiment"
    end

    test "emits --git-deps for git deps", %{tmp_dir: dir} do
      path = Path.join(dir, "extract_git.livemd")
      deps = [{:req, [git: "https://github.com/foo/bar"]}]

      {:ok, _} = Init.run(path, "Git Test", deps: deps)

      assert {:ok, output} = Extract.run(path)
      assert output =~ "--git-deps"
      assert output =~ "req:https://github.com/foo/bar"
    end
  end

  describe "CLI integration" do
    test "init + section + code + show workflow", %{tmp_dir: dir} do
      path = Path.join(dir, "workflow.livemd")

      capture_io(fn ->
        assert 0 == Playbill.CLI.run(["init", path, "Workflow Test"])
        assert 0 == Playbill.CLI.run(["section", path, "Step 1"])
        assert 0 == Playbill.CLI.run(["code", path, "x = 42"])
        assert 0 == Playbill.CLI.run(["note", path, "The answer is 42."])
      end)

      {:ok, nb} = read_notebook(path)
      assert nb.name == "Workflow Test"
      assert length(nb.entries) == 3
    end

    test "init with --path-deps flag", %{tmp_dir: dir} do
      path = Path.join(dir, "cli_path.livemd")

      capture_io(fn ->
        assert 0 ==
                 Playbill.CLI.run([
                   "init",
                   path,
                   "CLI Path Test",
                   "--deps",
                   "kino:~>0.18.0",
                   "--path-deps",
                   "pentiment:/path/to/pentiment"
                 ])
      end)

      {:ok, nb} = read_notebook(path)
      assert nb.setup.deps == [{:kino, "~>0.18.0"}, {:pentiment, [path: "/path/to/pentiment"]}]
    end

    test "--help returns 0" do
      output = capture_io(fn -> assert 0 == Playbill.CLI.run(["--help"]) end)
      assert output =~ "playbill - Generate LiveBook notebooks"
    end

    test "--version returns 0" do
      output = capture_io(fn -> assert 0 == Playbill.CLI.run(["--version"]) end)
      assert output =~ "0.1.0"
    end
  end

  # --- Helpers ---

  defp setup_notebook(dir, name) do
    path = Path.join(dir, "test.livemd")
    {:ok, _} = Init.run(path, name)
    path
  end

  defp read_notebook(path) do
    path |> File.read!() |> Serializer.decode()
  end
end
