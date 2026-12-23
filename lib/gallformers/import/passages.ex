defmodule Gallformers.Import.Passages do
  @moduledoc """
  The Source in context (`d213`): what the review pages show around a
  quote, read from a package's `document.json` (a DoclingDocument, decoded;
  `Gallformers.Import.ReviewContext.document/1` reads it from the bucket).

    * `entry/2` — the Source's entry a quoted item sits in: from the nearest
      heading at or above it (a `section_header` or `title` block; the item
      itself when it is one) to just before the next heading, or from the
      start of the text for an item before any heading ("Show the passage").
      A genus line straight above a species heading is not part of the
      species' entry: the nearest heading wins.
    * `passage/2` — the entries of several quoted items, each once, in
      document order, the quoted blocks marked `cited?`.
    * `around/2` — for each of several quoted items, its passage and its
      `excerpt`: the item on its own, a table with its caption.
    * `blocks/1` — the whole text, for the reader panel ("Read the Source").
    * `quoted/2` — which of a block's words, or a table's rows, a quote is.

  Blocks are in the document's reading order (`Gallformers.Sources.Docling`,
  as the validator reads it), but for a table's caption, which is put above
  its table wherever the document lists it. Page headers and footers are
  dropped, so an entry running over a page break reads on, its blocks' pages
  changing; so are blocks with no letter or digit (empty, or OCR debris such
  as a lone "-"). Each block is `%{ref, text, page, kind, rows}`: its
  reference (`"#/texts/42"`), its text, the PDF page it starts on (nil
  without provenance), whether it is a heading, a caption, a table or text,
  and a table's rows (`Gallformers.Sources.Docling.table_rows/1`; nil for
  anything else).

  Pure: nothing here reads the database or the bucket.
  """

  alias Gallformers.Sources.Docling
  alias Gallformers.Sources.QuoteLocator

  @headings ["section_header", "title"]
  @furniture ["page_header", "page_footer"]

  @type kind :: :heading | :text | :caption | :table

  @type block :: %{
          ref: String.t(),
          text: String.t(),
          page: pos_integer() | nil,
          kind: kind(),
          rows: [Docling.table_row()] | nil
        }

  @type passage_block :: %{
          ref: String.t(),
          text: String.t(),
          page: pos_integer() | nil,
          kind: kind(),
          rows: [Docling.table_row()] | nil,
          cited?: boolean()
        }

  @typedoc "What of a block a quote is (`quoted/2`)."
  @type quoted ::
          :all
          | :error
          | {:text, {before :: String.t(), quoted :: String.t(), rest :: String.t()}}
          | {:rows, [non_neg_integer()]}

  @doc """
  The entry quoted item `ref` sits in, as blocks; `[]` when the document
  holds no such item.
  """
  @spec entry(Docling.document(), String.t()) :: [block()]
  def entry(doc, ref) when is_map(doc) and is_binary(ref) do
    items = items(doc)

    case range(items, ref) do
      nil -> []
      range -> range |> Enum.map(&elem(items, &1)) |> shown()
    end
  end

  @doc """
  The entries quoted items `refs` sit in, each once, in document order,
  each block marked `cited?` when it is one of `refs`. References the
  document doesn't hold are left out.
  """
  @spec passage(Docling.document(), [String.t()]) :: [passage_block()]
  def passage(doc, refs) when is_map(doc) and is_list(refs),
    do: doc |> items() |> passage_of(refs)

  defp passage_of(items, refs) do
    refs
    |> Enum.map(&range(items, &1))
    |> Enum.reject(&is_nil/1)
    |> Enum.flat_map(&Enum.to_list/1)
    |> Enum.uniq()
    |> Enum.sort()
    |> Enum.map(&elem(items, &1))
    |> shown()
    |> cite(refs)
  end

  @doc """
  What the review shows for each of the quoted items `refs`, by reference:
  its `excerpt` (the item on its own, after its caption when it is a table;
  `[]` when it isn't part of the text, as a page header) and its `passage`
  (`passage/2`). References the document doesn't hold are left out. The
  document is read once, however many are asked for.
  """
  @spec around(Docling.document(), [String.t()]) :: %{
          String.t() => %{excerpt: [passage_block()], passage: [passage_block()]}
        }
  def around(doc, refs) when is_map(doc) and is_list(refs) do
    items = items(doc)
    all = Tuple.to_list(items)

    for %{ref: ref} = item <- all, ref in refs, into: %{} do
      own = Enum.filter(all, &(&1.ref in item.captions)) ++ [item]
      excerpt = if shown([item]) == [], do: [], else: own |> shown() |> cite([ref])
      {ref, %{excerpt: excerpt, passage: passage_of(items, [ref])}}
    end
  end

  defp cite(blocks, refs), do: Enum.map(blocks, &Map.put(&1, :cited?, &1.ref in refs))

  @doc """
  What of `block` the quote is, matched as the validator matches it
  (`Gallformers.Sources.QuoteLocator`): a text cut in three at the quote,
  or the places of the table rows it is from, one or several. `:all` for a
  quote of the whole item (nil), `:error` when the block doesn't hold it.
  """
  @spec quoted(block() | passage_block(), String.t() | nil) :: quoted()
  def quoted(_block, nil), do: :all

  def quoted(%{text: text, rows: rows}, quote) do
    case QuoteLocator.locate(text, quote) do
      :error -> :error
      {:ok, {from, length}} when is_list(rows) -> {:rows, rows_in(rows, from, from + length)}
      {:ok, {from, length}} -> {:text, cut(text, from, length)}
    end
  end

  # The rows the span touches, a table's text being its rows' texts, each
  # followed by a line break (`Docling.item_text/1`).
  defp rows_in(rows, from, to) do
    rows
    |> Enum.map_reduce(0, fn row, start ->
      stop = start + codepoints(Docling.row_text(row))
      {start < to and stop > from, stop + 1}
    end)
    |> elem(0)
    |> Enum.with_index()
    |> Enum.filter(&elem(&1, 0))
    |> Enum.map(&elem(&1, 1))
  end

  defp cut(text, from, length) do
    after_quote = from + length

    {QuoteLocator.slice(text, {0, from}), QuoteLocator.slice(text, {from, length}),
     QuoteLocator.slice(text, {after_quote, codepoints(text) - after_quote})}
  end

  defp codepoints(text), do: text |> String.codepoints() |> length()

  @doc "The whole text, as blocks, for the reader panel."
  @spec blocks(Docling.document()) :: [block()]
  def blocks(doc) when is_map(doc), do: doc |> items() |> Tuple.to_list() |> shown()

  # Every item in reading order, a table's captions moved above it, with
  # its label, as a tuple to index.
  defp items(doc) do
    items = Docling.items(doc)
    captions = for %{"data" => _} = table <- items, ref <- captions(table), do: ref

    held =
      for item <- items, item["self_ref"] in captions, into: %{}, do: {item["self_ref"], item}

    items
    |> Enum.reject(&is_map_key(held, &1["self_ref"]))
    |> Enum.flat_map(fn
      %{"data" => _} = table ->
        Enum.flat_map(captions(table), &List.wrap(held[&1])) ++ [table]

      item ->
        [item]
    end)
    |> Enum.uniq_by(& &1["self_ref"])
    |> Enum.map(fn item ->
      %{
        ref: item["self_ref"],
        label: item["label"],
        text: Docling.item_text(item),
        page: Docling.page_no(item),
        rows: Docling.table_rows(item),
        captions: if(item["data"], do: captions(item), else: [])
      }
    end)
    |> List.to_tuple()
  end

  defp captions(item),
    do: for(%{"$ref" => ref} <- List.wrap(item["captions"]), is_binary(ref), do: ref)

  # The index range of the entry item `ref` sits in, or nil.
  defp range(items, ref) do
    size = tuple_size(items)

    case Enum.find(0..(size - 1)//1, &(elem(items, &1).ref == ref)) do
      nil ->
        nil

      index ->
        first = Enum.find(index..0//-1, 0, &heading?(elem(items, &1)))
        next = Enum.find((index + 1)..(size - 1)//1, size, &heading?(elem(items, &1)))
        first..(next - 1)//1
    end
  end

  defp heading?(%{label: label}), do: label in @headings

  defp shown(items) do
    for item <- items, item.label not in @furniture, item.text =~ ~r/[[:alnum:]]/u do
      %{ref: item.ref, text: item.text, page: item.page, kind: kind(item), rows: item.rows}
    end
  end

  defp kind(%{rows: rows}) when is_list(rows), do: :table
  defp kind(%{label: "caption"}), do: :caption
  defp kind(item), do: if(heading?(item), do: :heading, else: :text)
end
