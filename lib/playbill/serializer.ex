defmodule Playbill.Serializer do
  @moduledoc """
  Encodes and decodes `.livemd` notebooks.

  Follows Livebook's format conventions so generated files open correctly
  in LiveBook. The encoder builds iodata; the decoder parses the markdown
  structure back into a `Playbill.Notebook`.
  """

  alias Playbill.Notebook

  @playbill_version "0.1.0"

  # --- Encoding ---

  @doc "Encodes a notebook to a `.livemd` binary."
  @spec encode(Notebook.t()) :: binary()
  def encode(%Notebook{} = notebook) do
    notebook
    |> encode_iodata()
    |> IO.iodata_to_binary()
  end

  @doc "Encodes a notebook to iodata."
  @spec encode_iodata(Notebook.t()) :: iodata()
  def encode_iodata(%Notebook{} = notebook) do
    parts = [encode_metadata(), "\n\n", encode_title(notebook.name)]

    parts =
      case notebook.setup do
        nil -> parts
        setup -> parts ++ ["\n\n", encode_setup(setup)]
      end

    {parts, _prev} =
      Enum.reduce(notebook.entries, {parts, nil}, fn entry, {acc, prev} ->
        separator =
          case {prev, entry} do
            {{:markdown, _}, {:markdown, _}} ->
              "\n\n<!-- livebook:{\"break_markdown\":true} -->\n\n"

            _ ->
              "\n\n"
          end

        {acc ++ [separator, encode_entry(entry)], entry}
      end)

    parts ++ ["\n"]
  end

  defp encode_metadata do
    meta = %{"version" => @playbill_version}
    ["<!-- playbill:", Jason.encode!(meta), " -->"]
  end

  defp encode_title(name), do: ["# ", name]

  defp encode_setup(%{deps: deps, code: code}) do
    install_lines = Enum.map_join(deps, ",\n", &Notebook.format_dep/1)

    install_code = "Mix.install([\n#{install_lines}\n])"

    full_code =
      case code do
        nil -> install_code
        extra -> install_code <> "\n\n" <> extra
      end

    encode_code_block(full_code)
  end

  defp encode_entry({:section, name}), do: ["## ", name]

  defp encode_entry({:markdown, text}), do: text

  defp encode_entry({:code, code}), do: encode_code_block(code)

  defp encode_entry({:code, code, output}) do
    [
      encode_code_block(code),
      "\n\n",
      "<!-- livebook:{\"output\":true} -->\n\n",
      encode_output_block(output)
    ]
  end

  defp encode_code_block(code) do
    fence = code_block_delimiter(code)
    [fence, "elixir\n", code, "\n", fence]
  end

  defp encode_output_block(output) do
    fence = code_block_delimiter(output)
    [fence, "\n", output, "\n", fence]
  end

  # Picks a fence delimiter that won't conflict with the content.
  defp code_block_delimiter(content) do
    max_backticks =
      content
      |> then(&Regex.scan(~r/`+/, &1))
      |> List.flatten()
      |> Enum.map(&String.length/1)
      |> Enum.max(fn -> 0 end)

    String.duplicate("`", max(3, max_backticks + 1))
  end

  # --- Decoding ---

  @doc "Decodes a `.livemd` binary into a notebook."
  @spec decode(binary()) :: {:ok, Notebook.t()} | {:error, term()}
  def decode(content) when is_binary(content) do
    lines = String.split(content, "\n")
    {:ok, parse_lines(lines)}
  rescue
    e -> {:error, e}
  end

  defp parse_lines(lines) do
    {_meta, rest} = take_playbill_meta(lines)
    {rest, name} = take_title(rest)
    {rest, setup} = take_setup(rest)
    entries = parse_entries(rest)

    %Notebook{name: name, setup: setup, entries: entries}
  end

  defp take_playbill_meta(["" | rest]), do: take_playbill_meta(rest)

  defp take_playbill_meta([<<"<!-- playbill:", _::binary>> | rest]) do
    {:playbill, skip_blanks(rest)}
  end

  defp take_playbill_meta(lines), do: {nil, lines}

  defp take_title(["# " <> name | rest]), do: {skip_blanks(rest), name}
  defp take_title(lines), do: {lines, "Untitled"}

  defp take_setup(lines) do
    case lines do
      ["```elixir" | _] ->
        {code, rest} = take_code_block(lines)

        case parse_mix_install(code) do
          {:ok, deps, extra} ->
            setup = %{deps: deps, code: extra}
            {skip_blanks(rest), setup}

          :not_install ->
            # Not a setup cell, put lines back.
            {lines, nil}
        end

      [<<"````" <> _>> | _] ->
        {code, rest} = take_code_block(lines)

        case parse_mix_install(code) do
          {:ok, deps, extra} ->
            {skip_blanks(rest), %{deps: deps, code: extra}}

          :not_install ->
            {lines, nil}
        end

      _ ->
        {lines, nil}
    end
  end

  defp parse_mix_install(code) do
    if String.starts_with?(String.trim(code), "Mix.install(") do
      deps = extract_deps_from_install(code)

      # Extra code after the Mix.install block.
      extra =
        code
        |> String.replace(~r/Mix\.install\(\[.*?\]\)/s, "")
        |> String.trim()
        |> case do
          "" -> nil
          extra -> extra
        end

      {:ok, deps, extra}
    else
      :not_install
    end
  end

  defp extract_deps_from_install(code) do
    # Single regex handles both version deps ({:name, "ver"}) and
    # keyword deps ({:name, key: "val"}) via an optional key capture.
    ~r/\{:("?)([^",}]+)\1,\s*(?:(\w+):\s*)?"([^"]+)"\}/
    |> Regex.scan(code)
    |> Enum.map(fn
      [_, _quote, name, "", value] ->
        {String.to_atom(name), value}

      [_, _quote, name, key, value] ->
        {String.to_atom(name), [{String.to_atom(key), value}]}
    end)
  end

  defp parse_entries(lines), do: parse_entries(lines, [])

  defp parse_entries([], acc), do: Enum.reverse(acc)

  defp parse_entries(["" | rest], acc), do: parse_entries(rest, acc)

  defp parse_entries(["## " <> name | rest], acc) do
    parse_entries(skip_blanks(rest), [{:section, name} | acc])
  end

  defp parse_entries(["<!-- livebook:{\"break_markdown\":true} -->" | rest], acc) do
    parse_entries(skip_blanks(rest), acc)
  end

  defp parse_entries(["<!-- livebook:{\"output\":true} -->" | rest], acc) do
    rest = skip_blanks(rest)
    {output, rest} = take_code_block(rest)

    case acc do
      [{:code, code} | tail] ->
        parse_entries(rest, [{:code, code, output} | tail])

      _ ->
        # Orphaned output, attach as markdown.
        parse_entries(rest, [{:markdown, output} | acc])
    end
  end

  defp parse_entries([<<"```" <> _>> = line | _] = lines, acc) when is_binary(line) do
    if code_fence_start?(line) do
      {code, rest} = take_code_block(lines)
      parse_entries(rest, [{:code, code} | acc])
    else
      {text, rest} = take_markdown(lines)
      parse_entries(rest, [{:markdown, text} | acc])
    end
  end

  defp parse_entries(lines, acc) do
    {text, rest} = take_markdown(lines)
    parse_entries(rest, [{:markdown, text} | acc])
  end

  defp code_fence_start?(line) do
    Regex.match?(~r/^`{3,}elixir\s*$/, line)
  end

  # Extracts code from a fenced code block, returning {code, remaining_lines}.
  defp take_code_block([opener | rest]) do
    fence_len = opener |> String.replace(~r/[^`].*$/, "") |> String.length()
    closing_fence = String.duplicate("`", fence_len)

    {code_lines, rest} = Enum.split_while(rest, &(&1 != closing_fence))

    rest =
      case rest do
        [^closing_fence | rest] -> rest
        rest -> rest
      end

    {Enum.join(code_lines, "\n"), skip_blanks(rest)}
  end

  # Collects markdown text until a section heading, code fence, or livebook comment.
  defp take_markdown(lines) do
    {md_lines, rest} =
      Enum.split_while(lines, fn line ->
        not String.starts_with?(line, "## ") and
          not code_fence_start?(line) and
          not String.starts_with?(line, "<!-- livebook:")
      end)

    text =
      md_lines
      |> Enum.join("\n")
      |> String.trim()

    {text, rest}
  end

  defp skip_blanks(["" | rest]), do: skip_blanks(rest)
  defp skip_blanks(lines), do: lines
end
