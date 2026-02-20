defmodule Playbill.ExecutorTest do
  use ExUnit.Case, async: false

  alias Playbill.{Executor, Notebook}

  @moduletag :tmp_dir

  describe "run/2" do
    test "executes simple code and captures output" do
      nb = Notebook.new("Test")
      assert {:ok, "hello"} = Executor.run(nb, "IO.write(\"hello\")")
    end

    test "accumulates bindings from prior code cells" do
      nb =
        Notebook.new("Test")
        |> Notebook.append({:code, "x = 42"})

      assert {:ok, "42"} = Executor.run(nb, "IO.write(to_string(x))")
    end

    test "accumulates module definitions from prior cells" do
      nb =
        Notebook.new("Test")
        |> Notebook.append({:code, "defmodule PBTestMod do\n  def greet, do: \"hi\"\nend"})

      assert {:ok, "hi"} = Executor.run(nb, "IO.write(PBTestMod.greet())")
    end

    test "returns error on invalid code" do
      nb = Notebook.new("Test")
      assert {:error, output} = Executor.run(nb, "raise \"boom\"")
      assert output =~ "boom"
    end
  end

  describe "verify/1" do
    test "passes when no code cells" do
      nb = Notebook.new("Test")
      assert {:ok, []} = Executor.verify(nb)
    end

    test "passes when outputs match" do
      nb =
        Notebook.new("Test")
        |> Notebook.append({:code, "IO.write(\"hello\")", "hello"})

      assert {:ok, [{_code, "hello", "hello"}]} = Executor.verify(nb)
    end

    test "reports mismatch when output differs" do
      nb =
        Notebook.new("Test")
        |> Notebook.append({:code, "IO.write(\"actual\")", "expected"})

      assert {:ok, [{_code, "expected", "actual"}]} = Executor.verify(nb)
    end

    test "handles cells without expected output" do
      nb =
        Notebook.new("Test")
        |> Notebook.append({:code, "x = 1"})

      assert {:ok, [{_code, nil, _actual}]} = Executor.verify(nb)
    end
  end
end
