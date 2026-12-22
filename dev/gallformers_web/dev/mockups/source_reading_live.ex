defmodule GallformersWeb.Dev.Mockups.SourceReadingLive do
  @moduledoc """
  Mockup: reading the Source during a review. One text style for a quote,
  the passage around it and the whole-text reader; page numbers in the
  margin; tables drawn as tables; the quoted words marked, with a step from
  one quote to the next. `/dev/mockups/source-reading`.

  The review card and its buttons are the real components. The Source is
  invented, so nothing here is a statement about a real gall.
  """
  use GallformersWeb, :live_view

  alias GallformersWeb.ReviewComponents

  @quotes [
    %{
      ref: "t1",
      row: 2,
      text: "Neuroterus exemplaris | asexual | Q. alba, Q. stellata | Author (1920)"
    },
    %{
      ref: "p3",
      text: "The asexual generation forms a cluster of small, hairy cells on the midrib"
    }
  ]

  @blocks [
    %{ref: "h1", kind: :heading, page: 11, text: "Results"},
    %{
      ref: "p1",
      kind: :text,
      page: 11,
      text:
        "We reared adults from 14 of the 22 galls collected and matched each to a published description where one exists. Matches that rest on earlier work alone are listed in Table 1 with the reference they come from; those we establish here are marked."
    },
    %{
      ref: "t1",
      kind: :table,
      page: 12,
      caption: "Table 1. Paired generations, with the source of each pairing.",
      head: ["Species", "Generation", "Hosts", "Reference"],
      rows: [
        ["Neuroterus fictus", "sexual", "Q. alba", "newly established herein"],
        ["Neuroterus fictus", "asexual", "Q. alba, Q. macrocarpa", "newly established herein"],
        ["Neuroterus exemplaris", "asexual", "Q. alba, Q. stellata", "Author (1920)"],
        ["Neuroterus exemplaris", "sexual", "Q. stellata", "Author (1920)"]
      ]
    },
    %{ref: "h2", kind: :heading, page: 13, text: "Neuroterus exemplaris"},
    %{
      ref: "p2",
      kind: :text,
      page: 13,
      text:
        "Galls of this species were common at both sites. The sexual generation swells the leaf blade in early spring and falls with the first dry weather, so it is easily missed."
    },
    %{
      ref: "p3",
      kind: :text,
      page: 13,
      text:
        "The asexual generation forms a cluster of small, hairy cells on the midrib of the lower leaf surface, each cell holding one larva. Clusters were found from July until leaf fall."
    },
    %{
      ref: "p4",
      kind: :text,
      page: 14,
      text:
        "Galls kept outdoors over winter produced adults in March. We saw no difference between the hosts in the size of the cells or in the number of larvae."
    }
  ]

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     assign(socket,
       page_title: "Mockup: reading the Source",
       quotes: @quotes,
       blocks: @blocks,
       open: nil,
       reader: nil
     )}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply,
     assign(socket,
       open: params["passage"] && String.to_integer(params["passage"]),
       reader: params["reader"] && String.to_integer(params["reader"])
     )}
  end

  @impl true
  def handle_event("passage", %{"i" => i}, socket) do
    i = String.to_integer(i)
    {:noreply, assign(socket, open: if(socket.assigns.open != i, do: i))}
  end

  def handle_event("read", %{"i" => i}, socket),
    do: {:noreply, assign(socket, reader: String.to_integer(i))}

  def handle_event("close", _params, socket), do: {:noreply, assign(socket, reader: nil)}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class={["px-page-x py-6 grid gap-6", @reader && "lg:pr-reader"]}>
        <.notice kind={:warn} title="Mockup: reading the Source">
          The card and buttons are real. The Source, its table and the question are invented. Answers do nothing.
        </.notice>
        <ReviewComponents.review_card
          id="mock"
          section="Galls"
          holds
          heading="Which Gall is the asexual generation of Neuroterus exemplaris?"
          quotes={[]}
          item_id={1}
        >
          <div class="grid gap-5">
            <p class="text-ui font-semibold text-ink">What the Source says</p>
            <.excerpt
              :for={{q, i} <- Enum.with_index(@quotes)}
              q={q}
              i={i}
              open={@open == i}
              blocks={@blocks}
            />
          </div>
        </ReviewComponents.review_card>
      </div>
      <.reader :if={@reader} blocks={@blocks} quotes={@quotes} at={@reader} />
    </Layouts.app>
    """
  end

  attr :q, :map, required: true
  attr :i, :integer, required: true
  attr :open, :boolean, required: true
  attr :blocks, :list, required: true

  # PROPOSED: review_quote, a table row shown under its column headings.
  defp excerpt(assigns) do
    blocks =
      if assigns.open,
        do: around(assigns.blocks, assigns.q.ref),
        else: Enum.filter(assigns.blocks, &(&1.ref == assigns.q.ref))

    assigns = assign(assigns, shown: paged(blocks))

    ~H"""
    <div class="grid gap-2">
      <div class="grid gap-4">
        <.source_block
          :for={{b, page} <- @shown}
          block={b}
          page={page}
          quote={@q}
          current
          only_quote={!@open}
        />
      </div>
      <div class="flex flex-wrap gap-x-4 gap-y-1 sm:pl-14 text-ui">
        <button type="button" class="text-link hover:underline" phx-click="passage" phx-value-i={@i}>
          {if @open, do: "Hide the passage", else: "Show the passage"}
        </button>
        <button type="button" class="text-link hover:underline" phx-click="read" phx-value-i={@i}>
          Look at it in the Source
        </button>
      </div>
    </div>
    """
  end

  attr :blocks, :list, required: true
  attr :quotes, :list, required: true
  attr :at, :integer, required: true

  # PROPOSED: review_reader, with a step between quotes.
  defp reader(assigns) do
    assigns = assign(assigns, paged: paged(assigns.blocks), n: length(assigns.quotes))

    ~H"""
    <aside
      id="reader"
      aria-label="The Source’s text"
      class="fixed inset-y-0 right-0 z-60 flex flex-col w-full lg:w-reader bg-surface border-l border-line-strong shadow-float"
    >
      <div class="flex flex-wrap items-center gap-x-3 gap-y-2 px-4 py-3 border-b border-line">
        <b class="flex-1 text-ink">Invented et al. 2022</b>
        <.button type="button" size="sm" variant="secondary" phx-click="close">
          Back to the question
        </.button>
        <div class="basis-full flex items-center gap-2 text-ui text-ink-2">
          <span class="tabular-nums">Quote {@at + 1} of {@n}</span>
          <.button
            type="button"
            size="sm"
            variant="ghost"
            disabled={@at == 0}
            phx-click="read"
            phx-value-i={@at - 1}
          >
            Previous
          </.button>
          <.button
            type="button"
            size="sm"
            variant="ghost"
            disabled={@at == @n - 1}
            phx-click="read"
            phx-value-i={@at + 1}
          >
            Next
          </.button>
        </div>
      </div>
      <div
        id="reader-body"
        phx-hook="SourceReader"
        data-find={"quote-#{@at}"}
        class="relative flex-1 overflow-y-auto grid content-start gap-4 px-4 pt-4 pb-16"
      >
        <.source_block
          :for={{b, page} <- @paged}
          block={b}
          page={page}
          quote={Enum.at(@quotes, @at)}
          current={b.ref == Enum.at(@quotes, @at).ref}
        />
      </div>
    </aside>
    """
  end

  attr :block, :map, required: true
  attr :page, :any, required: true
  attr :quote, :map, required: true
  attr :current, :boolean, default: false
  attr :only_quote, :boolean, default: false

  # PROPOSED: source_block, shared by the quote, the passage and the reader.
  defp source_block(assigns) do
    assigns = assign(assigns, cited?: assigns.current and assigns.block.ref == assigns.quote.ref)

    ~H"""
    <div class="flex flex-col gap-1 sm:flex-row sm:gap-4">
      <span class="shrink-0 pt-0.5 sm:w-10 sm:text-right font-sans text-meta text-muted tabular-nums empty:hidden sm:empty:block">
        {@page && "p. #{@page}"}
      </span>
      <div class="min-w-0 flex-1 max-w-text font-serif text-body text-ink">
        <h3 :if={@block.kind == :heading} class="text-subsection font-semibold">{@block.text}</h3>
        <p :if={@block.kind == :text and !@only_quote} class="m-0">
          <.words text={@block.text} quote={@cited? && @quote.text} />
        </p>
        <p :if={@block.kind == :text and @only_quote} class="m-0">“{@quote.text}”</p>
        <figure :if={@block.kind == :table} class="m-0 grid gap-2">
          <figcaption class="m-0 text-left text-ui not-italic text-ink-2">
            {@block.caption}
          </figcaption>
          <div class="overflow-x-auto">
            <table class="w-full border-collapse text-ui">
              <thead>
                <tr class="border-b border-line-strong">
                  <th :for={h <- @block.head} class="py-1.5 pr-4 text-left font-semibold">{h}</th>
                </tr>
              </thead>
              <tbody>
                <tr
                  :for={{row, r} <- Enum.with_index(@block.rows)}
                  :if={!@only_quote or r == @quote[:row]}
                  class={["border-b border-line", marked?(@cited?, @quote, r) && "bg-sky-soft"]}
                >
                  <td :for={cell <- row} class="py-1.5 pr-4 text-left align-top">
                    <mark
                      :if={marked?(@cited?, @quote, r)}
                      class="bg-transparent text-ink font-semibold"
                    >
                      {cell}
                    </mark>
                    <span :if={!marked?(@cited?, @quote, r)}>{cell}</span>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </figure>
      </div>
    </div>
    """
  end

  attr :text, :string, required: true
  attr :quote, :any, required: true

  defp words(assigns) do
    [before | rest] =
      if assigns.quote,
        do: String.split(assigns.text, assigns.quote, parts: 2),
        else: [assigns.text]

    assigns = assign(assigns, before: before, rest: List.first(rest))

    ~H"""
    {@before}<mark :if={@rest} class="bg-sky-soft text-ink font-semibold">{@quote}</mark>{@rest}
    """
  end

  defp marked?(cited?, quote, r), do: cited? and quote[:row] == r

  # The entry a block sits in: from the heading above it to the next one.
  defp around(blocks, ref) do
    blocks
    |> Enum.chunk_while(
      [],
      fn
        %{kind: :heading} = b, acc -> {:cont, Enum.reverse(acc), [b]}
        b, acc -> {:cont, [b | acc]}
      end,
      &{:cont, Enum.reverse(&1), []}
    )
    |> Enum.find([], fn entry -> Enum.any?(entry, &(&1.ref == ref)) end)
  end

  # Each block with the page to give beside it: its own where it changes.
  defp paged(blocks) do
    {paged, _last} =
      Enum.map_reduce(blocks, nil, fn b, last -> {{b, if(b.page != last, do: b.page)}, b.page} end)

    paged
  end
end
