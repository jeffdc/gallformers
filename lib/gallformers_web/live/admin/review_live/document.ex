defmodule GallformersWeb.Admin.ReviewLive.Document do
  @moduledoc """
  The Source in context on a step page (matter `d213`, Task 22): each
  package's `document.json`, read once when the page mounts
  (`Gallformers.Import.ReviewContext.document/1`), for every quote's
  excerpt and passage (`placed/2`, `Gallformers.Import.Passages.around/2`)
  and the reader panel ("Read the Source", "Look at it in the Source": the
  whole text, `Gallformers.Import.Passages.blocks/1`, the question's quotes
  marked one at a time, with a find box).

  A package whose document can't be read has none of them: its quotes are
  their words alone, and its questions have no "Read the Source".

  The step page (`GallformersWeb.Admin.ReviewLive.Step`) calls `mount/1`,
  hands its `reader_*` events to `handle_event/3`, gives each row its
  package's document (`for_item/2`) and renders the panel
  (`GallformersWeb.ReviewComponents.review_reader/1`) from `reader`.
  """
  import Phoenix.Component, only: [assign: 2]

  alias Gallformers.Import.Passages
  alias Gallformers.Import.ReviewContext

  @doc "Reads the page's packages' documents into `documents`; no reader open."
  @spec mount(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def mount(socket) do
    assign(socket, documents: load(socket.assigns.packages), reader: nil)
  end

  @doc "The packages' documents that can be read, by package ID."
  @spec load([%{package: Gallformers.Import.Package.t()}]) :: %{integer() => map()}
  def load(packages) do
    for %{package: package} <- packages,
        {:ok, doc} <- [ReviewContext.document(package)],
        into: %{},
        do: {package.id, doc}
  end

  @doc "The document of the package `item` is from, or nil."
  @spec for_item(%{integer() => map()}, map()) :: map() | nil
  def for_item(documents, %{package_id: id}), do: Map.get(documents, id)

  @doc """
  The passage a quote (`%{item: ref}`) sits in, its block marked; `[]` when
  the quote has no item or the document doesn't hold it.
  """
  @spec passage(map(), map()) :: [Passages.passage_block()]
  def passage(doc, %{item: ref}) when is_map(doc) and is_binary(ref),
    do: Passages.passage(doc, [ref])

  def passage(_doc, _quote), do: []

  @doc """
  `quotes` (`%{text, item}` maps), each with what a `review_quote` shows of
  the document: its `excerpt` and its `passage` (`[]` where the document
  doesn't hold its item). As given when there is no document.
  """
  @spec placed(map() | nil, [map()]) :: [map()]
  def placed(nil, quotes), do: quotes
  def placed(_doc, []), do: []

  def placed(doc, quotes) do
    around = Passages.around(doc, for(%{item: ref} when is_binary(ref) <- quotes, do: ref))

    for quote <- quotes do
      Map.merge(quote, Map.get(around, quote[:item], %{excerpt: [], passage: []}))
    end
  end

  @doc """
  An entry's quotes, in order, each once: its own, then those of the Galls a
  Trait term covers. A name the import didn't read has none, so it is quoted
  from each block it appears in.
  """
  @spec quotes(map()) :: [%{text: String.t() | nil, item: String.t()}]
  def quotes(%{item: %{kind: :missed_name, subject: subject}, question: question}) do
    for ref <- List.wrap(subject["items"]), do: %{text: question.written, item: ref}
  end

  def quotes(entry) do
    galls = Map.get(entry.question, :galls) || []

    (entry.quotes ++ Enum.flat_map(galls, & &1.quotes))
    |> Enum.filter(&is_binary(&1[:item]))
    |> Enum.map(&Map.take(&1, [:text, :item]))
    |> Enum.uniq()
  end

  @doc """
  The reader's events: `reader_open` (`item`, the question's item ID) opens
  it on that question, at its first quote, or at the one given (`ref`,
  `text`); `reader_quote` (`at`) goes to another of its quotes and clears
  the find; `reader_find` (`find`) changes what is looked for;
  `reader_close` shuts it.
  """
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t()
  def handle_event("reader_open", %{"item" => id} = params, socket) do
    entry = Enum.find(socket.assigns.entries, &(to_string(&1.item.id) == to_string(id)))
    doc = entry && for_item(socket.assigns.documents, entry.item)

    if doc do
      blocks = Passages.blocks(doc)
      held = MapSet.new(blocks, & &1.ref)
      quotes = entry |> quotes() |> Enum.filter(&(&1.item in held))
      wanted = %{text: params["text"], item: params["ref"]}

      assign(socket,
        reader: %{
          question: entry.question.question,
          blocks: blocks,
          quotes: quotes,
          at: Enum.find_index(quotes, &(&1 == wanted)) || 0,
          find: ""
        }
      )
    else
      socket
    end
  end

  def handle_event("reader_quote", %{"at" => at}, %{assigns: %{reader: %{} = r}} = socket) do
    case Integer.parse(at) do
      {at, ""} when at >= 0 and at < length(r.quotes) ->
        assign(socket, reader: %{r | at: at, find: ""})

      _ ->
        socket
    end
  end

  def handle_event("reader_find", %{"find" => find}, %{assigns: %{reader: %{} = r}} = socket)
      when is_binary(find),
      do: assign(socket, reader: %{r | find: find})

  def handle_event("reader_close", _params, socket), do: assign(socket, reader: nil)

  def handle_event(_event, _params, socket), do: socket
end
