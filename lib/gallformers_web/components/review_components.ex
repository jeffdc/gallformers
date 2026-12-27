defmodule GallformersWeb.ReviewComponents do
  @moduledoc """
  The pieces of the import review pages: the step bar on every page of a
  Source and a step page's head; a section
  card of questions with its count, what leaving them means and a bulk
  action; a question's row, a button that opens it, and
  its parts when open (the question and its scope, the Source's quotes,
  the options as radio cards with their follow-up input, the Decide bar,
  the notes, and disclosures for details); progress; the two readers' cases and the
  definitions in play; a Trait term's Galls; and the tucked-away technical
  details. What an answer shows besides (Names and Galls steps): a taxon's
  identity line and whether it holds the Source's name, a Host's WCVP
  panel, a candidate Gall's side-by-side comparison, and small radio
  choices for a follow-up (a Gall's value, the recommended one marked); a Trait's values to choose from,
  each defined (Traits step). `review_row/1` is the older compact row with actions, which the
  vocabulary page uses.

  Built from the design system's components (`panel`, `chip`, `notice`,
  `button`, `search_field`, `source_quote`) and its tokens; the review
  LiveViews (`GallformersWeb.Admin.ReviewLive`) use them.
  """
  use Phoenix.Component
  use GallformersWeb, :verified_routes

  import GallformersWeb.CoreComponents, only: [icon: 1]
  import GallformersWeb.ActionComponents, only: [button: 1]
  import GallformersWeb.DataComponents, only: [chip: 1, fact_list: 1]
  import GallformersWeb.DomainComponents, only: [gall_name: 1, source_quote: 1]
  import GallformersWeb.FeedbackComponents, only: [notice: 1, progress_bar: 1]
  import GallformersWeb.FormComponents, only: [radio_card: 1, search_field: 1]
  import GallformersWeb.PageComponents, only: [panel: 1]
  import GallformersWeb.UIComponents, only: [loading_spinner: 1, tooltip: 1]

  alias Gallformers.Import.InatTaxa
  alias Gallformers.Import.Passages
  alias GallformersWeb.Choices
  alias Phoenix.LiveView.JS

  # The rows' columns, as flex items so the column heads line up with the
  # rows: a question row (`review_question_row/1`: the chevron, the Source's
  # words, an arrow, the answer, 1.2 : 1.5) and an older row (`review_row/1`:
  # the Source's words, an arrow, the answer, 1.1 : 1.6, the actions).
  @q_chevron "w-4.5 shrink-0"
  @q_written "min-w-0 flex-1 md:min-w-48 md:flex-4"
  @q_arrow "hidden md:block w-5.5 shrink-0"
  @q_answer "min-w-0 basis-full pl-7.5 md:pl-0 md:min-w-48 md:flex-5"
  @r_written "md:min-w-40 md:flex-11"
  @r_arrow "hidden md:block w-5.5 shrink-0"
  @r_answer "min-w-0 md:min-w-48 md:flex-16"

  @doc """
  A section of questions: a card whose header (title, count, explanation,
  what holds approval) opens and closes it on a click, as its chevron
  shows, with an optional bulk action in the header, an optional
  confirmation strip under it, and the rows.

  `on_toggle` is the click on the header (an event name or `JS`), with
  `phx-value-section` set to `section`.
  """
  attr :id, :string, required: true
  attr :section, :string, required: true, doc: "the section's id, sent with on_toggle"
  attr :title, :string, required: true
  attr :count, :string, required: true, doc: "what is left, e.g. \"· 3 to decide\""
  attr :explanation, :string, default: nil

  attr :holds, :string,
    default: nil,
    doc: "what leaving its questions open holds; nil shows nothing"

  attr :holds_approval, :boolean, default: false
  attr :done, :boolean, default: false, doc: "every question decided"
  attr :closed, :boolean, default: false
  attr :on_toggle, :any, required: true

  attr :layout, :atom,
    default: :row,
    values: [:row, :question, :none],
    doc:
      "the column heads over the rows: `:row` for `review_row/1`, `:question` for " <>
        "`review_question_row/1`, `:none` for none"

  slot :actions, doc: "a bulk action in the header"
  slot :confirm, doc: "an inline confirmation under the header"
  slot :inner_block, required: true, doc: "the rows"

  def review_section(assigns) do
    assigns =
      assign(assigns,
        q: %{chevron: @q_chevron, written: @q_written, arrow: @q_arrow, answer: @q_answer},
        r: %{written: @r_written, arrow: @r_arrow, answer: @r_answer}
      )

    ~H"""
    <section id={@id} class="mt-4">
      <.panel padding={:none} class="overflow-hidden">
        <div>
          <div
            class="flex flex-wrap items-center gap-x-3 gap-y-2 px-4 py-2.5 border-b border-line cursor-pointer"
            phx-click={@on_toggle}
            phx-value-section={@section}
            data-role="section-head"
          >
            <.icon
              name="ph-caret-down"
              class={["size-4 text-muted transition-transform", @closed && "-rotate-90"]}
            />
            <div class="flex-1 min-w-64">
              <h2 class="text-subsection text-ink">
                {@title} <span class="font-medium text-muted tabular-nums">{@count}</span>
              </h2>
              <p :if={@explanation} class="text-meta text-muted">{@explanation}</p>
            </div>
            <%= cond do %>
              <% @done -> %>
                <.chip variant={:ok}>Done</.chip>
              <% @holds_approval -> %>
                <.chip variant={:warn}>{@holds}</.chip>
              <% @holds -> %>
                <.review_tag>{@holds}</.review_tag>
              <% true -> %>
            <% end %>
            {render_slot(@actions)}
          </div>
          <div :if={!@closed and @confirm != []}>{render_slot(@confirm)}</div>
          <div
            :if={!@closed and @layout == :row}
            data-role="columns"
            class={[
              "hidden md:flex gap-x-3 px-4 py-1 bg-surface-2 border-b border-line",
              "text-meta font-semibold text-muted"
            ]}
          >
            <span class={@r.written}>The Source wrote</span>
            <span class={@r.arrow} aria-hidden="true"></span>
            <span class={@r.answer}>Gallformers proposes</span>
            <span></span>
          </div>
          <div
            :if={!@closed and @layout == :question}
            data-role="columns"
            class={[
              "hidden md:flex gap-x-3 px-4 py-1 bg-surface-2 border-b border-line",
              "text-meta font-semibold text-muted"
            ]}
          >
            <span class={@q.chevron} aria-hidden="true"></span>
            <span class={@q.written}>The Source wrote</span>
            <span class={@q.arrow} aria-hidden="true"></span>
            <span class={@q.answer}>Answer</span>
          </div>
          <div :if={!@closed} class="divide-y divide-line">{render_slot(@inner_block)}</div>
        </div>
      </.panel>
    </section>
    """
  end

  @doc """
  A compact, expandable row: the Source's words, an arrow, the answer and
  the actions on one line, opening and closing on a click anywhere on it
  (the actions' own clicks stay theirs), with its detail under it when
  open. `on_toggle` is the row's click (an event name or `JS`);
  `target` its `phx-target`.
  """
  attr :id, :string, required: true
  attr :open, :boolean, default: false
  attr :decided, :boolean, default: false
  attr :on_toggle, :any, default: nil
  attr :target, :any, default: nil

  slot :written, required: true, doc: "the Source's words, with a line of context"
  slot :answer, required: true, doc: "the proposed answer, or what there is instead"
  slot :actions, doc: "Accept, Reject, Decide…"
  slot :detail, doc: "shown under the row when open"
  slot :inner_block, doc: "shown under the row whether open or not (an error, say)"

  def review_row(assigns) do
    assigns = assign(assigns, r: %{written: @r_written, arrow: @r_arrow, answer: @r_answer})

    ~H"""
    <div id={@id} class={[@decided && "opacity-75"]}>
      <div
        id={"#{@id}-row"}
        class={[
          "flex flex-col md:flex-row md:items-center gap-x-3 gap-y-1 px-4 py-2 hover:bg-sky-soft",
          @on_toggle && "cursor-pointer"
        ]}
        phx-click={@on_toggle}
        phx-target={@target}
        data-role="row"
      >
        <div class={["font-semibold text-ink break-words", @r.written]}>
          {render_slot(@written)}
        </div>
        <div class={["text-center text-muted", @r.arrow]} aria-hidden="true">→</div>
        <div class={@r.answer}>{render_slot(@answer)}</div>
        <div class="flex flex-wrap gap-1.5 md:justify-end">{render_slot(@actions)}</div>
      </div>
      {render_slot(@inner_block)}
      <div
        :if={@open and @detail != []}
        id={"#{@id}-detail"}
        class="grid gap-3 px-4 pt-1 pb-4 bg-surface-2 border-t border-dashed border-line"
      >
        {render_slot(@detail)}
      </div>
    </div>
    """
  end

  @doc "A plain tag, for what holds nothing (a section's badge, a Source's kind)."
  slot :inner_block, required: true

  def review_tag(assigns) do
    ~H"""
    <.chip variant={:neutral}>{render_slot(@inner_block)}</.chip>
    """
  end

  @doc """
  A quote from the Source, with where in it. Given its `excerpt` (the item
  it is from, `Gallformers.Import.Passages.around/2`), it has its page in
  the margin, and a table's row is shown under the table's caption and
  column headings; without one, or when the item doesn't hold the words, it
  is the words as given. A quote citing a whole item has no `text`.

  Two actions, each where it is given: "Show the passage" puts the
  `passage` around the quote (`review_passage/1`) in the excerpt's place,
  and "Hide the passage" puts it back; "Look at it in the Source" sends
  `on_read` (`item`, the question's `item_id`, with the quote's `ref` and
  `text`), which opens the reader on this quote (`review_reader/1`); a
  quote with no excerpt has no place there, so no such action.

  Where reading the passage is costly, the page can load it on request
  instead (the review's Facts): with `on_passage` and no `passage`, "Show the
  passage" sends `on_passage` with `phx-value-key` set to `passage_key`;
  given the passage then, with `passage_open`, it shows open.
  """
  attr :text, :string, default: nil, doc: "the quote; nil when it cites a whole item"
  attr :where, :string, default: nil
  attr :excerpt, :list, default: [], doc: "the item it is from, a table after its caption"
  attr :passage, :list, default: nil, doc: "the passage it sits in; nil gives no way to show one"
  attr :passage_open, :boolean, default: false
  attr :on_passage, :any, default: nil, doc: "loads the passage on request"
  attr :passage_key, :string, default: nil, doc: "sent with on_passage"
  attr :on_read, :any, default: nil, doc: "opens the reader on the quote"
  attr :item_id, :any, default: nil, doc: "sent with on_read"
  attr :ref, :string, default: nil, doc: "the quoted item's reference, sent with on_read"

  def review_quote(assigns) do
    cited = Enum.find(assigns.excerpt, & &1.cited?)

    assigns =
      assign(assigns,
        cited: cited,
        look: cited != nil and assigns.on_read != nil,
        rows: cited && cited.kind == :table && table_rows(Passages.quoted(cited, assigns.text))
      )

    ~H"""
    <div class="group/quote @container grid grid-cols-1 gap-2 min-w-0">
      <div
        data-role="excerpt"
        class="grid grid-cols-1 gap-4 group-has-aria-expanded/quote:hidden"
      >
        <%= cond do %>
          <% @rows -> %>
            <.source_block
              :for={{block, page} <- paged(@excerpt)}
              block={block}
              page={page}
              cited={block.cited?}
              quote={@text}
              shown={if block.cited?, do: @rows}
            />
          <% @cited && @cited.kind != :table -> %>
            <.source_line page={@cited.page}>
              <blockquote class="m-0 border-0 p-0 text-ink"><.quote_words text={@text} /></blockquote>
            </.source_line>
          <% true -> %>
            <.source_quote><.quote_words text={@text} /></.source_quote>
        <% end %>
      </div>
      <div
        :if={@passage}
        data-role="passage"
        class="hidden group-has-aria-expanded/quote:block"
      >
        <.review_passage blocks={@passage} quote={@text} />
      </div>
      <p :if={@where} class={["text-meta text-muted", @cited && "@md:pl-14"]}>{@where}</p>
      <div
        :if={@passage || @on_passage || @look}
        class={["flex flex-wrap gap-x-4 gap-y-1 text-ui", @cited && "@md:pl-14"]}
      >
        <.button
          :if={@passage || @on_passage}
          type="button"
          variant="link"
          class="group/toggle"
          data-role="show-passage"
          aria-expanded={to_string(@passage != nil and @passage_open)}
          phx-click={
            if @passage,
              do: JS.toggle_attribute({"aria-expanded", "true", "false"}),
              else: @on_passage
          }
          phx-value-key={@passage_key}
        >
          <span class="group-aria-expanded/toggle:hidden">Show the passage</span>
          <span class="hidden group-aria-expanded/toggle:inline">Hide the passage</span>
        </.button>
        <.button
          :if={@look}
          type="button"
          variant="link"
          data-role="look"
          phx-click={
            JS.push_focus()
            |> JS.push(@on_read, value: %{item: @item_id, ref: @ref, text: @text})
          }
        >
          Look at it in the Source
        </.button>
      </div>
    </div>
    """
  end

  attr :text, :string, required: true

  defp quote_words(assigns) do
    ~H"""
    <p :if={@text} class="m-0">“{@text}”</p>
    <p :if={!@text} class="m-0 font-sans italic text-muted">The whole passage</p>
    """
  end

  defp table_rows({:rows, rows}), do: rows
  defp table_rows(_quoted), do: nil

  @doc "How much is decided, and how much of the rest has a proposed answer, as a bar."
  attr :done, :integer, required: true
  attr :proposed, :integer, required: true
  attr :total, :integer, required: true
  attr :class, :any, default: nil

  def review_progress(assigns) do
    ~H"""
    <.progress_bar
      max={@total}
      segments={[{@done, :ok}, {@proposed, :info}]}
      size="sm"
      class={@class}
    />
    """
  end

  @doc """
  What a Gallformers note adds, as chips, then what it set aside, muted
  (`GallformersWeb.Admin.ReviewLive.Notes.adds/2` and `set_aside/1`).
  """
  attr :adds, :list, required: true
  attr :aside, :list, default: []
  attr :class, :any, default: nil

  def review_chips(assigns) do
    ~H"""
    <div class={["flex flex-wrap gap-1", @class]}>
      <.chip :for={add <- @adds} size="sm"><span data-role="chip">{add}</span></.chip>
      <span :for={aside <- @aside} data-role="aside">
        <.review_tag>{aside}</.review_tag>
      </span>
    </div>
    """
  end

  @doc "A count in a Source's summary."
  attr :value, :any, required: true
  attr :label, :string, required: true

  def review_stat(assigns) do
    ~H"""
    <span class="rounded-ctl border border-line bg-surface-2 px-2.5 py-1 text-ui text-ink-2">
      <b class="tabular-nums text-ink">{@value}</b> {@label}
    </span>
    """
  end

  @doc """
  The checker's and the producer's cases, side by side, the checker's
  first since the producer answers it: each one's position in a sentence
  (titled "Why it was flagged", "Why it was kept"), or the full arguments.
  """
  attr :id, :string, default: nil
  attr :checker, :list, default: []
  attr :producer, :list, default: []
  attr :producer_title, :string, default: "The producer"
  attr :checker_title, :string, default: "The checker"

  def review_voices(assigns) do
    ~H"""
    <div :if={@checker != [] or @producer != []} id={@id} class="grid md:grid-cols-2 gap-3">
      <.panel>
        <div class="text-ui text-ink-2">
          <h4 class="mb-1 text-meta font-semibold text-muted">{@checker_title}</h4>
          <p :for={text <- @checker}>{text}</p>
        </div>
      </.panel>
      <.panel>
        <div class="text-ui text-ink-2">
          <h4 class="mb-1 text-meta font-semibold text-muted">{@producer_title}</h4>
          <p :for={text <- @producer}>{text}</p>
        </div>
      </.panel>
    </div>
    """
  end

  @doc "The values in play, each with whose it is (if given) and its definition."
  attr :definitions, :list, required: true, doc: "`%{who, value, definition}` maps"

  def review_definitions(assigns) do
    ~H"""
    <div :if={@definitions != []} class="grid sm:grid-cols-2 gap-3" data-role="definitions">
      <.panel :for={d <- @definitions}>
        <div class="text-ui text-ink-2">
          <span :if={d.who} class="text-meta text-muted">{d.who}</span>
          <b class="block text-ink">{d.value}</b>
          {d.definition}
        </div>
      </.panel>
    </div>
    """
  end

  @doc """
  One Gall a Trait term's question covers: its name, the Source's quotes,
  what the producer and each checker said, and (the inner block) its
  category choice. A quote may carry its `excerpt` and `passage`
  (`review_quote/1`).
  """
  attr :id, :string, required: true
  attr :name, :string, required: true
  attr :quotes, :list, default: [], doc: "`%{text, item}` maps, with `excerpt` and `passage`"
  attr :said, :list, default: [], doc: "the readers' words, one line each"
  slot :inner_block, doc: "the Gall's category choice"

  def review_term_gall(assigns) do
    ~H"""
    <.panel id={@id}>
      <div class="flex flex-col md:flex-row gap-x-3 gap-y-2">
        <div class="grid gap-1.5 min-w-0 md:min-w-48 md:flex-2">
          <b class="text-ink break-words">{@name}</b>
          <.review_quote
            :for={quote <- @quotes}
            text={quote.text}
            excerpt={quote[:excerpt] || []}
            passage={quote[:passage]}
          />
          <ul class="text-ui text-ink-2 grid gap-0.5">
            <li :for={line <- @said}>{line}</li>
          </ul>
        </div>
        <div :if={@inner_block != []} class="grid content-start gap-1 md:min-w-40 md:flex-1">
          {render_slot(@inner_block)}
        </div>
      </div>
    </.panel>
    """
  end

  # The comparison tables' cells, in the look of `data_table/1` (which can't
  # hold their tinted first row, marked rows or a cell across two columns).
  @table_th "whitespace-nowrap border-b border-line-strong bg-surface-2 px-3 py-1.5 text-left " <>
              "text-meta font-semibold text-muted"
  @table_tr "border-b border-line last:border-b-0"
  @table_td "px-3 py-1.5 align-top"

  @doc """
  A name several species hold, compared: what the Source says in the first
  row, then each candidate (`Gallformers.Import.candidate_comparison/1`)
  with the names it holds, its Galls' Hosts and its Galls.
  """
  attr :id, :string, required: true
  attr :source, :map, required: true, doc: "`%{who, written, quote}`: what the Source says"
  attr :candidates, :list, required: true

  def review_comparison(assigns) do
    assigns = assign(assigns, th: @table_th, tr: @table_tr, td: @table_td)

    ~H"""
    <div
      id={@id}
      data-role="comparison"
      class="overflow-x-auto rounded-panel border border-line bg-surface"
    >
      <table class="w-full border-collapse text-ui text-ink">
        <thead>
          <tr>
            <th class={@th}>Species</th>
            <th class={@th}>Holds the name as</th>
            <th class={@th}>Hosts in Gallformers</th>
            <th class={@th}>Its Galls</th>
          </tr>
        </thead>
        <tbody>
          <tr class={["bg-sky-soft", @tr]}>
            <td class={@td}><b>{@source.who}</b></td>
            <td class={@td}>{@source.written}</td>
            <td class={@td}></td>
            <td class={["font-serif text-ink-2", @td]}>
              {@source.quote && "“#{@source.quote}”"}
            </td>
          </tr>
          <tr :for={c <- @candidates} class={@tr}>
            <td class={@td}>
              <a href={~p"/admin/taxonomy/#{c.taxon_id}"} class="italic">{c.name}</a>
              <span :if={c.authorship} class="text-muted">{c.authorship}</span>
            </td>
            <td class={@td}>{c.names |> Enum.map(& &1.name) |> Enum.join(", ")}</td>
            <td class={@td}>
              {c.galls
              |> Enum.flat_map(& &1.hosts)
              |> Enum.map(& &1.name)
              |> Enum.uniq()
              |> Enum.join(", ")}
            </td>
            <td class={@td}>
              <a :for={gall <- c.galls} href={~p"/gall/#{gall.gall_id}"} class="block">
                {gall.name}
              </a>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  @doc "Refs, method codes and the like, for debugging, tucked away."
  attr :text, :string, required: true

  def review_technical(assigns) do
    ~H"""
    <details class="text-caption text-muted">
      <summary class="cursor-pointer">Technical details</summary>
      <code class="text-caption">{@text}</code>
    </details>
    """
  end

  # -- what an answer shows besides (matter d213, Names and Galls steps) -------

  @doc """
  A taxon's or plant's identity line under its answer (matter `d213`,
  "Research burden"): its family, its Galls and their Hosts in Gallformers,
  and Open ↗ to its admin page in a new tab; the names it also holds under
  it. `identity` is `GallformersWeb.Admin.Review.Choice`'s: `%{family,
  galls, hosts, host_count, synonyms, path, held}`; a plant shows only
  that Gallformers holds it.
  """
  attr :identity, :map, required: true

  def review_identity(assigns) do
    ~H"""
    <span class="block text-meta text-ink-2" data-role="identity">
      <%= if @identity.galls do %>
        <span class="font-medium">{@identity.family || "Family not recorded"}</span>
        · {galls_text(@identity)}
      <% else %>
        <span :if={@identity.held}>In Gallformers</span>
      <% end %>
      <span :if={@identity.path}>
        ·
        <a href={@identity.path} target="_blank" rel="noopener" data-role="open">
          Open ↗
        </a>
      </span>
    </span>
    <span
      :if={@identity.synonyms != []}
      class="block text-caption text-muted"
      data-role="also-holds"
    >
      Also holds: {also_holds(@identity.synonyms)}
    </span>
    """
  end

  defp also_holds(names) when length(names) > 4,
    do: Enum.join(Enum.take(names, 4), ", ") <> "…"

  defp also_holds(names), do: Enum.join(names, ", ")

  defp galls_text(%{galls: 0}), do: "No Galls in Gallformers"

  defp galls_text(%{galls: n, hosts: hosts, host_count: count}) do
    galls = "#{n} #{if n == 1, do: "Gall", else: "Galls"} in Gallformers"

    case hosts do
      [] ->
        galls

      _ when count > length(hosts) ->
        "#{galls}, on #{and_list(hosts)} and #{count - length(hosts)} more"

      _ ->
        "#{galls}, on #{and_list(hosts)}"
    end
  end

  @doc """
  Whether a taxon answer already holds the Source's name, in a line:
  `holding` is `%{kind: :yes | :near | :no, text}`.
  """
  attr :holding, :map, required: true

  def review_alias(assigns) do
    ~H"""
    <span
      class={[
        "block text-meta font-medium",
        case @holding.kind do
          :yes -> "text-ok"
          :near -> "text-warn"
          :no -> "text-ink-2"
        end
      ]}
      data-role="alias"
      data-kind={@holding.kind}
    >
      {@holding.text}
    </span>
    """
  end

  @doc """
  What WCVP holds for a Host name (`Gallformers.Import.ReviewContext.host/2`):
  the name as written or its nearest spelling, its status and accepted name,
  and whether Gallformers holds that plant; with nothing in WCVP, links to
  search POWO and IPNI in a new tab. `host` is nil while it is read.
  """
  attr :id, :string, required: true
  attr :written, :string, required: true
  attr :host, :map, default: nil

  attr :line, :boolean,
    default: false,
    doc: "one plain line under a question (the one-at-a-time review), not a notice"

  def review_wcvp_panel(%{line: true} = assigns) do
    ~H"""
    <p id={@id} data-role="wcvp" class="text-meta text-ink-2">
      <%= cond do %>
        <% @host == nil -> %>
          <span class="italic text-muted">Looking “{@written}” up in WCVP…</span>
        <% @host.wcvp == nil -> %>
          WCVP doesn't have “{@written}” or a near spelling. Search
          <a
            href={"https://powo.science.kew.org/results?q=#{URI.encode_www_form(@written)}"}
            target="_blank"
            rel="noopener"
          >
            POWO ↗
          </a>
          or <a
            href={"https://www.ipni.org/?q=#{URI.encode_www_form(@written)}"}
            target="_blank"
            rel="noopener"
          >IPNI ↗</a>.
        <% true -> %>
          {wcvp_line(@host, @written)}
          <a
            :if={@host.held && @host.held[:taxon_id]}
            href={~p"/admin/taxonomy/#{@host.held.taxon_id}"}
            target="_blank"
            rel="noopener"
          >
            Open ↗
          </a>
      <% end %>
    </p>
    """
  end

  def review_wcvp_panel(assigns) do
    ~H"""
    <.notice id={@id} data-role="wcvp" kind={:info}>
      <b class="text-ink">WCVP</b>
      <%= cond do %>
        <% @host == nil -> %>
          <span class="italic text-muted">is being looked up…</span>
        <% @host.wcvp == nil -> %>
          doesn't hold “{@written}” or a near spelling. Search the web:
          <a
            href={"https://powo.science.kew.org/results?q=#{URI.encode_www_form(@written)}"}
            target="_blank"
            rel="noopener"
          >
            POWO ↗
          </a>
          ·
          <a
            href={"https://www.ipni.org/?q=#{URI.encode_www_form(@written)}"}
            target="_blank"
            rel="noopener"
          >
            IPNI ↗
          </a>
        <% true -> %>
          {wcvp_text(@host, @written)}
          <a
            :if={@host.held}
            href={~p"/admin/taxonomy/#{@host.held.taxon_id}"}
            target="_blank"
            rel="noopener"
          >
            Open ↗
          </a>
      <% end %>
    </.notice>
    """
  end

  defp wcvp_text(host, written) do
    record = full_name(host.wcvp.name, host.wcvp.authors)

    holds =
      if host.match == :exact,
        do: "holds #{record}",
        else: "doesn't hold “#{written}” as written. Nearest spelling: #{record}"

    status =
      case host do
        %{accepted: %{name: name, authors: authors}} ->
          ", a synonym of #{full_name(name, authors)}"

        %{wcvp: %{status: status}} when is_binary(status) ->
          " (#{status})"

        _ ->
          ""
      end

    held =
      case host.held do
        %{name: name} -> ", which Gallformers holds as #{name}."
        nil -> ", which Gallformers doesn't hold yet."
      end

    "#{holds}#{status}#{held}"
  end

  # "WCVP: Nabalus crepidineus DC. (Accepted). We don't have it yet."
  defp wcvp_line(host, written) do
    record = full_name(host.wcvp.name, host.wcvp.authors)

    found =
      if host.match == :exact,
        do: "WCVP: #{record}",
        else: "WCVP doesn't have “#{written}” as written. Nearest spelling: #{record}"

    status =
      case host do
        %{accepted: %{name: name, authors: authors}} ->
          ", a synonym of #{full_name(name, authors)}"

        %{wcvp: %{status: status}} when is_binary(status) ->
          " (#{status})"

        _ ->
          ""
      end

    held =
      case host.held do
        %{name: name} -> " We have it as #{name}."
        nil -> " We don't have it yet."
      end

    sentence = found <> status
    if String.ends_with?(sentence, "."), do: sentence <> held, else: "#{sentence}.#{held}"
  end

  defp full_name(name, nil), do: name
  defp full_name(name, authors), do: "#{name} #{authors}"

  @doc """
  A candidate Gall compared with what the Source says, field by field: the
  Source's side and the Gall's, each row marked ✓ agrees, ≠ differs,
  ⚠ conflicts or not stated, then the two descriptions; with the Gall's
  photos and Sources, Open ↗ to its admin page, and whether its description
  comes from this Source. `comparison` is
  `GallformersWeb.Admin.Review.Choice`'s.
  """
  attr :id, :string, required: true
  attr :comparison, :map, required: true

  def review_gall_comparison(assigns) do
    assigns = assign(assigns, th: @table_th, tr: @table_tr, td: @table_td)

    ~H"""
    <div id={@id} data-role="gall-comparison" class="grid gap-1">
      <span
        :if={@comparison.quoted_in}
        class="text-meta font-medium text-ok"
        data-role="quoted"
      >
        {@comparison.quoted_in}
      </span>
      <span class="text-meta text-ink-2" data-role="gall-meta">
        {@comparison.meta} · <a href={@comparison.path} target="_blank" rel="noopener">Open ↗</a>
      </span>
      <div class="overflow-x-auto rounded-panel border border-line bg-surface">
        <table class="w-full border-collapse text-ui text-ink">
          <thead>
            <tr>
              <th class={@th}></th>
              <th class={@th}>{@comparison.who}</th>
              <th class={@th}>{@comparison.gall}</th>
              <th class={@th}></th>
            </tr>
          </thead>
          <tbody>
            <tr :for={row <- @comparison.rows} data-mark={row.mark} class={@tr}>
              <td class={["font-medium text-ink-2", @td]}>{row.label}</td>
              <td class={@td}>{row.source || not_stated("not stated")}</td>
              <td class={@td}>{row.gall || not_stated("not recorded")}</td>
              <td class={["whitespace-nowrap", mark_class(row.mark), @td]} data-role="mark">
                {mark_text(row.mark)}
              </td>
            </tr>
            <tr class={@tr}>
              <td class={["font-medium text-ink-2", @td]}>Description</td>
              <td class={["font-serif text-ink-2", @td]}>
                {description_text(elem(@comparison.description, 0), "not stated")}
              </td>
              <td class={["text-ink-2", @td]} colspan="2">
                {description_text(elem(@comparison.description, 1), "no description")}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  defp not_stated(text),
    do: Phoenix.HTML.raw(~s(<span class="font-sans italic text-muted">#{text}</span>))

  defp mark_text(:agree), do: "✓ agrees"
  defp mark_text(:differ), do: "≠ differs"
  defp mark_text(:conflict), do: "⚠ conflicts"
  defp mark_text(_none), do: "not stated"

  defp mark_class(:agree), do: "text-ok"
  defp mark_class(:differ), do: "text-warn"
  defp mark_class(:conflict), do: "text-danger font-semibold"
  defp mark_class(_none), do: "text-muted"

  @description_length 220

  defp description_text(text, _none) when is_binary(text) do
    if String.length(text) > @description_length,
      do: "“#{String.slice(text, 0, @description_length)}…”",
      else: "“#{text}”"
  end

  defp description_text(_text, none), do: not_stated(none)

  @doc """
  A small set of radio choices in a row, for a follow-up within an option
  (keep or leave out a statement; what a synonym becomes). Each sends
  `on_pick` with `phx-value-key` (`key`) and `phx-value-value`.
  """
  attr :id, :string, required: true
  attr :key, :string, required: true
  attr :label, :string, required: true, doc: "what the choices are about, for screen readers"
  attr :options, :list, required: true, doc: "`{value, label}` pairs"
  attr :value, :any, default: nil, doc: "the chosen value"
  attr :recommended, :any, default: nil, doc: "the recommended value, marked \"rec.\""
  attr :on_pick, :any, required: true
  attr :target, :any, default: nil

  def review_segmented(assigns) do
    ~H"""
    <div id={@id} role="radiogroup" aria-label={@label} class="flex flex-wrap gap-1.5">
      <label
        :for={{value, label} <- @options}
        for={"#{@id}-#{value}"}
        class={[
          "inline-flex items-center gap-1.5 rounded-ctl border px-2.5 py-1 text-ui cursor-pointer",
          cond do
            @value == value -> "border-brand bg-brand/5 text-ink"
            @recommended == value -> "border-brand bg-surface text-brand"
            true -> "border-line-strong bg-surface text-ink-2 hover:border-brand"
          end
        ]}
        data-recommended={@recommended == value || nil}
      >
        <input
          type="radio"
          id={"#{@id}-#{value}"}
          name={@id}
          value={value}
          checked={@value == value}
          class="size-4 shrink-0 accent-brand-fill"
          phx-click={@on_pick}
          phx-value-key={@key}
          phx-value-value={value}
          phx-target={@target}
        />
        {label}
        <.chip :if={@recommended == value} variant={:recommended} size="sm">rec.</.chip>
      </label>
    </div>
    """
  end

  # -- a Source's steps (matter d213, Task 15) ---------------------------------

  @doc """
  The bar on every page of a Source's review: the overview and each step
  (`GallformersWeb.Admin.Review.Steps.summarize/1`), with what is left or a
  check, a dot on the steps holding approval, and at the right Approve or
  what it waits for.

  `approval` is `:approved`; `{:waiting, titles}`, what still holds it;
  `{:ready, later}`, nothing holds it and `later` names what stays open
  ("3 trait terms"); `:resolving`; or `:none`. With `confirm`, Approve asks
  first, in place. The events are `approve_ask`, `approve_cancel` and
  `approve`. It sticks under the admin top bar (`top-admin-bar`).
  """
  attr :id, :string, default: "step-bar"
  attr :base, :string, required: true, doc: "the overview's path; a step's is `base/slug`"
  attr :current, :atom, required: true, doc: "`:overview` or the step's id"
  attr :summaries, :list, required: true
  attr :approval, :any, required: true
  attr :confirm, :boolean, default: false

  def review_step_bar(assigns) do
    ~H"""
    <nav
      id={@id}
      aria-label="Steps for this Source"
      class="sticky top-admin-bar z-20 mt-4 py-2 bg-surface-2/95 backdrop-blur border-b border-line"
      data-sticky-chrome
    >
      <div class="flex flex-wrap items-center gap-x-3 gap-y-2">
        <div class="flex flex-wrap gap-1.5 flex-1 min-w-64">
          <.link
            id={"#{@id}-overview"}
            navigate={@base}
            aria-current={@current == :overview && "page"}
            class={step_class(@current == :overview)}
          >
            Overview
          </.link>
          <.link
            :for={s <- @summaries}
            id={"#{@id}-#{s.step.slug}"}
            navigate={"#{@base}/#{s.step.slug}"}
            aria-current={@current == s.step.id && "page"}
            class={step_class(@current == s.step.id)}
          >
            <span
              :if={s.holding > 0}
              data-role="holds"
              title="Holds approval"
              class="inline-block size-2 rounded-full bg-autumn"
            >
            </span>
            {s.step.n} · {s.step.title}
            <span
              :if={s.left > 0}
              data-role="left"
              class={[
                "px-1.5 rounded-full text-caption tabular-nums border",
                if(@current == s.step.id,
                  do: "border-on-fill/50",
                  else: "bg-surface-2 border-line text-ink-2"
                )
              ]}
            >
              {s.left}
            </span>
            <span
              :if={s.left == 0}
              data-role="done"
              aria-label="done"
              class={["font-bold", @current != s.step.id && "text-ok"]}
            >
              ✓
            </span>
          </.link>
          <.link
            id={"#{@id}-facts"}
            navigate={"#{@base}/facts"}
            aria-current={@current == :facts && "page"}
            title="Every Fact approving would write"
            class={[step_class(@current == :facts), "border-dashed"]}
          >
            <.icon name="ph-list" class="size-4" /> Facts
            <span class={["text-caption", @current != :facts && "text-muted"]}>optional</span>
          </.link>
        </div>
        <div id={"#{@id}-approve"} class="flex items-center gap-2 md:ml-auto">
          <%= case @approval do %>
            <% :approved -> %>
              <.chip variant={:ok}>Approved</.chip>
            <% {:waiting, titles} -> %>
              <span id="approve-wait" class="text-meta text-muted max-w-xs md:text-right">
                Approve appears once {and_list(titles)} {if length(titles) == 1,
                  do: "is",
                  else: "are"} settled
              </span>
            <% {:ready, _later} -> %>
              <.button id="approve-open" phx-click="approve_ask" variant="primary">
                Approve…
              </.button>
            <% :resolving -> %>
              <span class="text-meta text-muted">Resolving: Approve waits for it</span>
            <% :none -> %>
          <% end %>
        </div>
      </div>
      <p class="mt-1 flex items-center gap-1.5 text-caption text-muted">
        <span class="inline-block size-2 rounded-full bg-autumn" aria-hidden="true"></span>
        Holds approval until settled
      </p>
      <.notice
        :if={@confirm and match?({:ready, _}, @approval)}
        id="approve-confirm"
        kind={:warn}
        class="mt-2"
      >
        Approving applies this Source's Facts to Gallformers.{later_text(@approval)}
        <:action>
          <.button id="approve" phx-click="approve" variant="primary">Approve and apply</.button>
          <.button id="approve-cancel" phx-click="approve_cancel" variant="ghost">Cancel</.button>
        </:action>
      </.notice>
      <.notice :if={@approval == :approved} kind={:ok} class="mt-2">
        Approved: its Facts are applied by the import worker. Open Traits and Hedges stay on
        this Source's pages and can be settled any time.
      </.notice>
    </nav>
    """
  end

  @step_base "inline-flex items-center gap-1.5 px-2.5 py-1 whitespace-nowrap rounded-ctl border text-meta"

  # The current step keeps `gf-step-current` (its label stays white over the
  # brand fill, not link blue).
  defp step_class(true),
    do:
      "gf-step-current #{@step_base} bg-brand-fill border-brand-fill text-on-fill " <>
        "hover:no-underline"

  defp step_class(false),
    do: "#{@step_base} bg-surface border-line text-ink-2 hover:border-line-strong"

  defp later_text({:ready, []}), do: ""

  defp later_text({:ready, later}) do
    verb = if one?(later), do: "is", else: "are"
    " #{cap(and_list(later))} #{verb} still open; they stay here and can be settled after."
  end

  # "1 hedge" alone takes "is".
  defp one?([text]), do: String.starts_with?(text, "1 ")
  defp one?(_later), do: false

  @doc """
  A step page's head: which step of how many, whether it holds approval,
  its title and question, and a line introducing it (`intro`).
  """
  attr :step, :map, required: true
  attr :of, :integer, default: 5
  attr :intro, :string, default: nil

  def review_step_head(assigns) do
    ~H"""
    <div id="step-head" class="mt-4 grid gap-0.5">
      <h2 class="text-section text-ink">{@step.title}</h2>
      <span class="text-meta text-muted">
        Step {@step.n} of {@of} · {if @step.holds_approval,
          do: "holds approval",
          else: "doesn't hold approval"}
      </span>
      <p class="text-body text-ink-2">{@step.question}</p>
      <p :if={@intro} data-role="intro" class="text-ui text-ink-2 max-w-text">{@intro}</p>
    </div>
    """
  end

  @doc """
  A step page's foot: back to the step before (or the overview) and on to
  the next (or the overview). `prev` and `next` are `%{title, path}`.
  """
  attr :prev, :map, required: true
  attr :next, :map, required: true

  def review_step_foot(assigns) do
    ~H"""
    <div class="mt-4 flex flex-wrap items-center justify-between gap-2">
      <.button id="step-prev" navigate={@prev.path} variant="ghost">← {@prev.title}</.button>
      <.button id="step-next" navigate={@next.path} variant="secondary">
        {if @next.step?, do: "Next: #{@next.title} →", else: @next.title}
      </.button>
    </div>
    """
  end

  @doc "A settled step's panel: it is settled, and on to the next. `next` is `%{title, path, step?}`."
  attr :step, :map, required: true
  attr :next, :map, required: true

  def review_step_done(assigns) do
    ~H"""
    <.panel id="step-done" class="mt-4">
      <div class="flex flex-wrap items-center gap-3">
        <span class="flex-1 min-w-64 font-semibold text-ok">
          ✓ {@step.title} is settled.
        </span>
        <.button navigate={@next.path} variant="primary">
          {if @next.step?, do: "Next: #{@next.title} →", else: "Back to the overview"}
        </.button>
      </div>
    </.panel>
    """
  end

  @doc """
  A Source's head on its review pages: its short name, its title and
  citation, its kind and status, a link to the Source in Gallformers
  (`source_id`, when it holds it), and actions (Deny) and counts in slots.
  """
  attr :name, :string, required: true, doc: "the short name, \"Ashmead 1897\""
  attr :title, :string, default: nil
  attr :citation, :string, default: nil
  attr :kind, :string, default: nil
  attr :status, :string, default: nil
  attr :status_variant, :string, default: "info"
  attr :source_id, :integer, default: nil, doc: "the Source, when Gallformers holds it"
  slot :actions
  slot :inner_block, doc: "under the head: the Source's counts"

  def review_source_head(assigns) do
    ~H"""
    <.panel id="source-head" class="mt-2">
      <div class="flex flex-wrap items-start gap-3">
        <div class="flex-1 min-w-64">
          <p class="text-subsection font-semibold text-ink">{@title || @name}</p>
          <p :if={@citation && @citation != @title} class="text-meta text-muted">{@citation}</p>
          <div :if={@kind || @status} class="mt-1.5 flex flex-wrap gap-1.5">
            <.review_tag :if={@kind}>{@kind}</.review_tag>
            <.chip :if={@status} variant={chip_variant(@status_variant)}>{@status}</.chip>
          </div>
          <.review_source_link :if={@source_id} source_id={@source_id} class="mt-1.5" />
        </div>
        <div :if={@actions != []} class="flex gap-2">{render_slot(@actions)}</div>
      </div>
      {render_slot(@inner_block)}
    </.panel>
    """
  end

  # The old badge's variants, as chips'.
  defp chip_variant("success"), do: :ok
  defp chip_variant("warning"), do: :warn
  defp chip_variant(_info), do: :info

  @doc """
  A link from a Source's review to the Source in Gallformers
  (`/admin/sources/:id`).
  """
  attr :source_id, :integer, required: true
  attr :class, :any, default: nil

  def review_source_link(assigns) do
    ~H"""
    <p class={["text-meta", @class]}>
      <.link navigate={~p"/admin/sources/#{@source_id}"} class="text-link">
        The Source in Gallformers →
      </.link>
    </p>
    """
  end

  @doc """
  A link from a Source to its review in progress
  (`/admin/review/sources/:id`), saying how many questions are left: the
  open questions but what was set aside, as the review's Sources list
  counts them (`GallformersWeb.Admin.ReviewLive.Loader.sources/0`'s
  `to_decide`).
  """
  attr :review, :map, required: true, doc: "the Source's row of `Loader.sources/0`"
  attr :rest, :global

  def review_in_progress_link(assigns) do
    ~H"""
    <.link
      navigate={~p"/admin/review/sources/#{@review.source_id}"}
      class="text-link"
      {@rest}
    >
      {review_in_progress_text(@review.to_decide)}
    </.link>
    """
  end

  defp review_in_progress_text(0), do: "Being reviewed: no questions left"
  defp review_in_progress_text(1), do: "Being reviewed: 1 question left"
  defp review_in_progress_text(n), do: "Being reviewed: #{n} questions left"

  # -- one question (matter d213, Task 16) ---------------------------------------

  @doc """
  A question's row: a button (Enter and Space open it too) with a chevron
  that turns when open, the Source's words, an arrow and the answer; under
  it, what the inner block holds (an error, the notes), and when open the
  detail. `on_toggle` and `target` are the button's `phx-click` and
  `phx-target`.
  """
  attr :id, :string, required: true
  attr :open, :boolean, default: false
  attr :decided, :boolean, default: false
  attr :on_toggle, :any, required: true
  attr :target, :any, default: nil

  slot :written, required: true, doc: "the Source's words, with a line of context"
  slot :answer, required: true, doc: "the recommended or decided answer, or what there is instead"
  slot :detail, doc: "the question, shown under the row when open"
  slot :inner_block, doc: "shown under the row whether open or not (an error, the notes)"

  def review_question_row(assigns) do
    assigns =
      assign(assigns,
        q: %{chevron: @q_chevron, written: @q_written, arrow: @q_arrow, answer: @q_answer}
      )

    ~H"""
    <div id={@id} class={[@open && "bg-surface-2"]}>
      <button
        type="button"
        id={"#{@id}-row"}
        class={[
          "w-full text-left flex flex-wrap md:flex-nowrap gap-x-3 gap-y-1 items-start px-4 py-2",
          "hover:bg-sky-soft cursor-pointer group"
        ]}
        phx-click={@on_toggle}
        phx-target={@target}
        aria-expanded={to_string(@open)}
        title={if @open, do: "Close", else: "Open"}
      >
        <span
          data-role="chevron"
          class={["mt-1 transition-transform", @q.chevron, @open && "rotate-90"]}
        >
          <.icon
            name="ph-caret-right"
            class={[
              "size-4 group-hover:text-brand",
              if(@open, do: "text-brand", else: "text-muted")
            ]}
          />
        </span>
        <span class={["font-semibold text-ink break-words", @q.written]}>
          {render_slot(@written)}
        </span>
        <span class={["text-center text-muted", @q.arrow]} aria-hidden="true">→</span>
        <span data-role="answer" class={[@q.answer, @decided && "text-ok"]}>
          {render_slot(@answer)}
        </span>
      </button>
      {render_slot(@inner_block)}
      <div
        :if={@open and @detail != []}
        id={"#{@id}-detail"}
        class="grid gap-4 px-4 pt-3 pb-4 bg-surface border-t border-dashed border-line"
      >
        {render_slot(@detail)}
      </div>
    </div>
    """
  end

  @doc """
  The question, in plain words, with a line on what the answer covers, and
  beside it an action on the question ("Read the Source ▸").
  """
  attr :question, :string, required: true
  attr :scope, :string, default: nil
  slot :action, doc: "beside the question: `review_read_source/1`"

  def review_ask(assigns) do
    ~H"""
    <div class="flex flex-wrap items-start justify-between gap-x-4 gap-y-2">
      <div class="grid gap-0.5 min-w-0 flex-1 basis-80">
        <p data-role="question" class="text-subsection font-semibold text-ink">{@question}</p>
        <p :if={@scope} data-role="scope" class="text-ui text-ink-2">{@scope}</p>
      </div>
      <div :if={@action != []} class="shrink-0">{render_slot(@action)}</div>
    </div>
    """
  end

  @doc """
  The side of a Source's review (matter `6611`): the Source (linked to it
  in Gallformers, `source_id`, once it is there), how far along it is, the
  stages to move between, the hedged statements, what comes next, and
  Approve with why it waits. Every count comes from `tally`
  (`GallformersWeb.Admin.Review.Units.tally/1`); `stages` from
  `Units.stages/2`; `approval` is `ReviewLive.SourcePage.approval/3`'s.
  """
  attr :title, :string, required: true
  attr :source_id, :integer, default: nil, doc: "the Source in Gallformers, once it is there"
  attr :tally, :map, required: true
  attr :stages, :list, required: true
  attr :next, :list, default: [], doc: "the next units, one line each"
  attr :approval, :any, required: true
  attr :on_stage, :any, required: true
  attr :on_hedges, :any, required: true

  attr :on_missed, :any,
    default: nil,
    doc: "opens the other names mentioned in the Source (`tally.missed`)"

  attr :on_approve, :any, required: true
  attr :on_deny, :any, required: true
  attr :class, :any, default: nil, doc: "layout only"

  def review_rail(assigns) do
    ~H"""
    <aside
      aria-label="Review status"
      class={["flex flex-col gap-4 rounded-panel border border-line bg-surface p-panel", @class]}
    >
      <div class="flex flex-col gap-1">
        <p class="text-ui text-ink-2">{@title}</p>
        <.review_source_link :if={@source_id} source_id={@source_id} />
        <p data-role="answered" class="text-body text-ink">
          <span class="font-semibold tabular-nums">{@tally.done}</span> of {@tally.total} answered
        </p>
        <.progress_bar value={@tally.done} max={max(@tally.total, 1)} />
        <p :if={@tally.left > 0} data-role="to-go" class="text-meta text-ink-2">
          {@tally.left} to go.
          <span :if={@tally.holding > 0}>
            <span class="text-autumn-ink">{@tally.holding} of them</span>
            must be answered before you can approve.
          </span>
        </p>
      </div>

      <nav aria-label="Stages" class="flex flex-col">
        <button
          :for={stage <- @stages}
          type="button"
          phx-click={@on_stage}
          phx-value-id={stage.id}
          disabled={stage.left == 0}
          aria-current={stage.state == :current && "step"}
          class={[
            "flex items-center gap-2 rounded-ctl px-2 py-1.5 text-left text-ui",
            stage.state == :current && "bg-sky-soft font-semibold text-ink",
            stage.state == :todo && "text-ink-2 hover:bg-surface-2",
            stage.state == :done && "text-ok"
          ]}
        >
          <.icon :if={stage.state == :done} name="ph-check" class="size-4" />
          <span :if={stage.state == :current} class="inline-block size-2 rounded-full bg-autumn">
          </span>
          <span
            :if={stage.state == :todo}
            class="inline-block size-2 rounded-full border border-line-strong"
          >
          </span>
          <span class="flex-1">{stage.title}</span>
          <span class="text-meta tabular-nums text-muted">
            {if stage.left == 0, do: "done", else: "#{stage.left} left"}
          </span>
        </button>
      </nav>

      <button
        :if={@tally.hedged > 0}
        type="button"
        phx-click={@on_hedges}
        class="text-left text-meta text-link hover:underline"
      >
        {@tally.hedged} hedged {if @tally.hedged == 1, do: "statement was", else: "statements were"} left out. Review them
      </button>

      <button
        :if={@on_missed && Map.get(@tally, :missed, 0) > 0}
        type="button"
        phx-click={@on_missed}
        class="text-left text-meta text-link hover:underline"
      >
        {@tally.missed} other {if @tally.missed == 1, do: "name", else: "names"} mentioned in the Source. Look them over
      </button>

      <div :if={@next != []} data-role="next" class="flex flex-col gap-1 border-t border-line pt-3">
        <p class="text-meta text-muted">Up next</p>
        <p :for={line <- @next} class="text-meta text-ink-2">{line}</p>
      </div>

      <div class="flex flex-col gap-1 border-t border-line pt-3">
        <div :if={@approval != :approved} class="flex flex-wrap items-center gap-3">
          <.button
            variant="primary"
            phx-click={@on_approve}
            disabled={!match?({:ready, _}, @approval)}
          >
            Approve
          </.button>
          <.button variant="ghost" phx-click={@on_deny}>Deny…</.button>
        </div>
        <p :if={approve_why(@approval, @tally)} data-role="approve-why" class="text-meta text-muted">
          {approve_why(@approval, @tally)}
        </p>
      </div>
    </aside>
    """
  end

  defp approve_why({:ready, _later}, _tally), do: nil
  defp approve_why(:approved, _tally), do: "Approved."

  defp approve_why(:resolving, _tally),
    do: "The Source is still being read. You can approve once that's done."

  defp approve_why({:waiting, _}, %{holding: n}) when n > 0,
    do:
      "You can approve once the #{n} marked #{if n == 1, do: "question is", else: "questions are"} answered."

  defp approve_why({:waiting, _}, _tally),
    do: "A question about the Source itself must be answered first."

  defp approve_why(:none, _tally), do: "Nothing here is awaiting review."

  @doc """
  One unit of a Source's review, the one thing on the page (matter `6611`).
  `kind`:

    * `:question` and `:trait`: the kind of question (`section`, with
      "needed before you can approve" when it `holds`), **Affects** (`affects`:
      `%{name, undescribed, what}`), the question (`heading`, `scope`), the
      Source's words (`quotes`: `%{text, where}`, two at most, after what to
      look for in them, the `why` slot, each a
      `review_quote` with the `excerpt`, `passage` and `item` it carries, its
      passage showing when `open`), earlier
      `notes`, the answers (the inner block) and a footer: Add a note…
      (`on_note`, `phx-value-id` `item_id`, to `note_target`), Read the
      Source (`on_read`, with `item`, `item_id`), and Skip for now (`on_skip` with `phx-value-key` `skip_key`).
    * `:batch`: a section's suggested answers as a checklist (`rows`:
      `%{id, trait, term, answer, covers}`), ticked but for `unticked`;
      `stage` and `of` (the stage's questions left) say how many these are.
      A box sends `on_tick` with its id; the button `on_accept` with the
      ticked ids, comma-separated.
    * `:hedges`: the hedged statements (`groups`: `{title | nil, [%{id,
      text}]}`), each with Add it… (`on_add`), and Back to the questions
      (`on_back`); `heading`, `intro` and `add_label` make it another such
      list (the other names mentioned in the Source: "Look at it…").
    * `:facts`: what approving will add (the inner block: `ReviewLive.FactEdits`),
      a spinner while `loading`.
  """
  attr :id, :string, required: true
  attr :kind, :atom, default: :question, values: [:question, :trait, :batch, :hedges, :facts]
  attr :section, :string, default: nil, doc: "the kind of question, e.g. Host plants"
  attr :holds, :boolean, default: false, doc: "must be answered before approving"
  attr :affects, :list, default: []

  attr :known, :map,
    default: nil,
    doc:
      "(`:question`) what we already have and what is missing, `%{have: [text], missing: text}`, after the quotes"

  attr :heading, :string, default: nil
  attr :scope, :string, default: nil
  attr :quotes, :list, default: []
  attr :notes, :list, default: []
  attr :item_id, :any, default: nil
  attr :skip_key, :string, default: nil
  attr :on_note, :any, default: nil
  attr :note_target, :any, default: nil, doc: "where Add a note… goes (the card's component)"
  attr :on_read, :any, default: nil
  attr :on_skip, :any, default: nil
  attr :stage, :string, default: nil, doc: "(`:batch`) the stage's title"
  attr :of, :integer, default: 0, doc: "(`:batch`) the stage's questions left"
  attr :rows, :list, default: []
  attr :unticked, :any, default: MapSet.new()
  attr :on_tick, :any, default: nil
  attr :on_accept, :any, default: nil
  attr :groups, :list, default: []
  attr :on_add, :any, default: nil
  attr :on_back, :any, default: nil
  attr :add_label, :string, default: "Add it…", doc: "(`:hedges`) each row's action"

  attr :on_leave, :any,
    default: nil,
    doc: "(`:hedges`) a group's \"Leave the rest out\", sent with `ids`: its rows marked `leave`"

  attr :intro, :string, default: nil, doc: "(`:hedges`) the line under the heading"
  attr :loading, :boolean, default: false
  attr :class, :any, default: nil, doc: "layout only"
  slot :inner_block
  slot :note, doc: "the open note box, under the footer; (`:facts`) a line under the heading"

  slot :why,
    doc: "(`:question`) what to look for in the quotes, before them (a dispute's two sides)"

  def review_card(%{kind: :batch} = assigns) do
    ticked = Enum.reject(assigns.rows, &(&1.id in assigns.unticked))
    n = length(assigns.rows)

    assigns =
      assign(assigns,
        ticked: ticked,
        n: n,
        others: assigns.of - n,
        all?: length(ticked) == n
      )

    ~H"""
    <section id={@id} class={[card_class(), @class]}>
      <p data-role="kind" class="text-meta font-semibold text-muted">{@section}</p>
      <h2 class="font-brand text-section text-ink text-wrap">
        {if @others > 0,
          do: "#{@n} of the #{@of} #{@stage} questions have suggested answers",
          else: "All #{@n} #{@stage} questions have suggested answers"}
      </h2>
      <p data-role="intro" class="text-body text-ink-2">
        They look right to us. Untick any you want to check yourself.
        <span :if={@others > 0}>
          After these, the other {@others} come up one at a time, along with any you untick.
        </span>
      </p>
      <ul class="flex flex-col">
        <li :for={row <- @rows} data-id={row.id} class="border-b border-line">
          <label class="flex cursor-pointer items-baseline gap-3 py-2 text-body">
            <input
              type="checkbox"
              class="gf-checkbox shrink-0 translate-y-0.5"
              checked={row.id not in @unticked}
              phx-click={@on_tick}
              phx-value-id={row.id}
            />
            <span class={["min-w-0", row.id in @unticked && "text-muted"]}>
              <span :if={row.trait} class="text-muted">{row.trait}: </span>
              <span class={if row.id in @unticked, do: "text-muted", else: "text-ink"}>
                {row.term}
              </span>
              <span class="text-muted">→</span>
              <span class="text-ink-2">{row.answer}</span>
              <span :if={row.covers > 1} class="text-meta text-muted">
                ({row.covers} Galls)
              </span>
            </span>
          </label>
        </li>
      </ul>
      <div class="flex flex-wrap items-center gap-3">
        <.button
          variant="primary"
          phx-click={@on_accept}
          phx-value-ids={Enum.map_join(@ticked, ",", & &1.id)}
          disabled={@ticked == []}
        >
          {if @all?, do: "Accept all #{@n}", else: "Accept the #{length(@ticked)} ticked"}
        </.button>
        <.skip_link on_skip={@on_skip} skip_key={@skip_key} />
      </div>
    </section>
    """
  end

  def review_card(%{kind: :hedges} = assigns) do
    assigns =
      assigns
      |> assign(heading: assigns.heading || "Hedged statements")
      |> assign(
        intro:
          assigns.intro ||
            "The Source hedges these (“may”, “possibly”, “presumed”), so we left them out. " <>
              "Add any you think should go in."
      )

    ~H"""
    <section id={@id} class={[card_class(), @class]}>
      <div class="flex flex-wrap items-baseline justify-between gap-3">
        <h2 class="font-brand text-section text-ink text-wrap">{@heading}</h2>
        <button type="button" class="text-ui text-link hover:underline" phx-click={@on_back}>
          Back to the questions
        </button>
      </div>
      <p class="text-body text-ink-2">{@intro}</p>
      <div :for={{title, statements} <- @groups} class="flex flex-col">
        <% leave = for s <- statements, s[:leave], do: s.id %>
        <div
          :if={title}
          class="flex flex-wrap items-baseline justify-between gap-3 border-b border-line pb-1"
        >
          <h3 class="text-meta font-semibold text-muted">
            {title} <span class="font-normal tabular-nums">{length(statements)}</span>
          </h3>
          <button
            :if={@on_leave && leave != []}
            type="button"
            class="text-meta text-link hover:underline"
            phx-click={@on_leave}
            phx-value-ids={Enum.join(leave, ",")}
          >
            Leave the rest out ({length(leave)})
          </button>
        </div>
        <ul class="flex flex-col">
          <li
            :for={statement <- statements}
            data-id={statement.id}
            class="flex items-baseline justify-between gap-3 border-b border-line py-2"
          >
            <span class="min-w-0 text-body text-ink">{statement.text}</span>
            <button
              type="button"
              class="shrink-0 text-meta text-link hover:underline"
              phx-click={@on_add}
              phx-value-id={statement.id}
            >
              {@add_label}
            </button>
          </li>
        </ul>
      </div>
    </section>
    """
  end

  def review_card(%{kind: :facts} = assigns) do
    ~H"""
    <section id={@id} class={[card_class(), @class]}>
      <h2 class="font-brand text-section text-ink text-wrap">What approving will add</h2>
      {render_slot(@note)}
      <div :if={@loading} class="flex items-center gap-2 text-body text-ink-2">
        <.loading_spinner size="sm" label="Working out what approving will add" />
        Working out what approving will add…
      </div>
      <div :if={!@loading} data-role="answers" class="flex flex-col gap-3">
        {render_slot(@inner_block)}
      </div>
    </section>
    """
  end

  def review_card(assigns) do
    ~H"""
    <section id={@id} class={[card_class(), @class]}>
      <p data-role="kind" class="text-meta font-semibold text-muted">
        {@section}<span :if={@holds} class="font-normal text-autumn-ink"> · needed before you can approve</span>
      </p>

      <div
        :if={@affects != []}
        data-role="affects"
        class="flex flex-col gap-0.5 rounded-ctl bg-surface-2 px-3 py-2"
      >
        <p class="text-meta text-muted">Affects</p>
        <p :for={gall <- @affects} class="text-ui">
          <span class="text-ink"><.gall_name name={gall.name} undescribed={gall.undescribed} /></span>
          <span class="text-muted">· {gall.what}</span>
        </p>
      </div>

      <h2 class="font-brand text-section text-ink text-wrap">{@heading}</h2>
      <p :if={@scope} class="text-body text-ink-2">{@scope}</p>
      <div :if={@why != []} data-role="why" class="flex flex-col gap-2">{render_slot(@why)}</div>
      <.review_quote
        :for={quote <- Enum.take(@quotes, 2)}
        text={quote.text}
        where={quote.where}
        excerpt={quote[:excerpt] || []}
        passage={quote[:passage]}
        passage_open={quote[:open] == true}
        on_read={quote[:excerpt] && @on_read}
        item_id={@item_id}
        ref={quote[:item]}
      />
      <.review_note_list :if={@notes != []} id={"#{@id}-notes"} notes={@notes} />

      <div
        :if={@known}
        data-role="known"
        class="flex flex-col gap-1 rounded-ctl bg-surface-2 px-3 py-2"
      >
        <p class="text-meta font-semibold text-muted">What we already have</p>
        <ul class="flex flex-col gap-0.5 text-ui">
          <li :for={have <- @known.have} class="flex gap-2 text-ink-2">
            <.icon name="ph-check" class="mt-0.5 size-4 shrink-0 text-ok" />{have}
          </li>
          <li class="flex gap-2 text-ink">
            <.icon name="ph-x" class="mt-0.5 size-4 shrink-0 text-danger" />
            <span><b class="font-semibold">Missing:</b> {@known.missing}</span>
          </li>
        </ul>
      </div>

      <div data-role="answers" class="flex flex-col gap-2">{render_slot(@inner_block)}</div>

      <div class="flex flex-wrap items-center gap-4 text-ui">
        <button
          :if={@on_note}
          type="button"
          class="text-link hover:underline"
          phx-click={@on_note}
          phx-value-id={@item_id}
          phx-target={@note_target}
        >
          Add a note…
        </button>
        <button
          :if={@on_read}
          type="button"
          class="text-link hover:underline"
          phx-click={JS.push_focus() |> JS.push(@on_read, value: %{item: @item_id})}
        >
          Read the Source
        </button>
        <.skip_link on_skip={@on_skip} skip_key={@skip_key} />
      </div>
      {render_slot(@note)}
    </section>
    """
  end

  defp card_class, do: "flex flex-col gap-4 rounded-panel border border-line bg-surface p-6"

  attr :on_skip, :any, required: true
  attr :skip_key, :string, required: true, doc: "nil: nothing to skip to (no Skip)"

  defp skip_link(assigns) do
    ~H"""
    <button
      :if={@on_skip && @skip_key}
      type="button"
      class="ml-auto text-ui text-link hover:underline"
      phx-click={@on_skip}
      phx-value-key={@skip_key}
    >
      Skip for now
    </button>
    """
  end

  @doc """
  One option of a question, as a radio card: what it is (`label`), what it
  does (`summary`), "Recommended" with who recommends it (`by`) when it is
  the recommended answer, who chose it (`tally`, recommended or not), and
  its follow-up input (the `follow` slot), shown only once it is chosen. The radio sends `on_pick` with
  `phx-value-choice` set to `value`.

  With `use` (the one-at-a-time review, matter `6611`) the option is taken
  in one click: no radio, a button at its right. An option without a
  `follow` shows "Use this", sending `on_pick` with `phx-value-use="1"`
  (decide now); one with a `follow` shows `open_label` ("Search…"),
  sending `on_pick` without it, which picks the option and opens its
  `follow`. The recommended option is marked
  "Suggested" and its button is the primary one. A candidate says why it
  matches (`why`), lists its details beside what the Source says, each the
  Source states marked ✓ the same or ≠ not (`evidence`), and links to its
  page (`open_path`).
  """
  attr :id, :string, required: true
  attr :name, :string, required: true, doc: "the radio group's name"
  attr :value, :any, required: true
  attr :checked, :boolean, default: false
  attr :recommended, :boolean, default: false
  attr :by, :string, default: nil, doc: "who recommends it, or why"
  attr :label, :string, required: true
  attr :summary, :string, default: nil
  attr :on_pick, :any, required: true
  attr :target, :any, default: nil
  attr :tags, :list, default: [], doc: "`%{text, kind: :best | :conflict}` beside the label"

  attr :tally, :string,
    default: nil,
    doc: "who chose it, shown whether recommended or not; in place of `by`"

  attr :use, :boolean, default: false, doc: "taken in one click, with a button (see above)"

  attr :open_label, :string,
    default: "Search…",
    doc: "with `use`, the button of an option that needs input first"

  attr :why, :string, default: nil, doc: "with `use`, why a candidate matches"

  attr :evidence, :list,
    default: [],
    doc:
      "with `use`, a candidate's details beside the Source's: `%{label, value, mark}`, `mark` `:agree` (✓), `:differ` (≠) or nil"

  attr :open_path, :string,
    default: nil,
    doc: "with `use`, the candidate's page, opened in a new tab"

  slot :extra, doc: "what it shows besides, under it whether chosen or not (a comparison)"
  slot :follow, doc: "the input the option needs, shown once chosen"

  def review_option(%{use: true} = assigns) do
    ~H"""
    <div
      id={@id}
      data-recommended={@recommended}
      data-chosen={@checked}
      class={[
        "flex flex-col gap-2 rounded-ctl border p-3",
        if(@recommended or @checked, do: "border-brand", else: "border-line")
      ]}
    >
      <div class="flex items-center justify-between gap-4">
        <div class="flex min-w-0 flex-col gap-0.5">
          <span data-role="label" class="text-body text-ink">
            {@label}
            <.chip :if={@recommended} data-role="recommended" variant={:ok} size="sm" class="ml-1">
              Suggested
            </.chip>
            <.chip
              :for={tag <- @tags}
              data-role={"tag-#{tag.kind}"}
              variant={if tag.kind == :conflict, do: :danger, else: :info}
              size="sm"
              class="ml-1"
            >
              {tag.text}
            </.chip>
          </span>
          <span :if={@summary} data-role="summary" class="text-meta text-muted">{@summary}</span>
          <span :if={@tally} data-role="tally" class="text-meta text-muted">{@tally}</span>
          <span :if={!@tally and @recommended and @by} class="text-meta text-muted">{@by}</span>
        </div>
        <.button
          variant={if @recommended, do: "primary", else: "default"}
          class="shrink-0"
          phx-click={@on_pick}
          phx-value-choice={@value}
          phx-value-use={@follow == [] && "1"}
          phx-target={@target}
        >
          {if @follow == [], do: "Use this", else: @open_label}
        </.button>
      </div>
      <div
        :if={@why || @evidence != [] || @open_path}
        data-role="evidence"
        class="flex flex-col gap-1.5"
      >
        <p :if={@why} class="text-ui text-ink-2">{@why}</p>
        <.fact_list :if={@evidence != []} layout={:inline} columns={2} missing_label={nil}>
          <:item :for={row <- @evidence} label={row.label}>
            {row.value}
            <span
              :if={row.mark == :agree}
              class="whitespace-nowrap text-ok"
              title="The same as the Source"
            >
              ✓<span class="sr-only">the same as the Source</span>
            </span>
            <span
              :if={row.mark == :differ}
              class="whitespace-nowrap text-warn"
              title="Not what the Source says"
            >
              ≠<span class="sr-only">not what the Source says</span>
            </span>
          </:item>
        </.fact_list>
        <p :if={@open_path} class="flex gap-4 text-meta">
          <.link href={@open_path} target="_blank" rel="noopener">Open ↗</.link>
        </p>
      </div>
      <div :if={@extra != []}>{render_slot(@extra)}</div>
      <div :if={@checked and @follow != []} data-role="follow" class="grid gap-2">
        {render_slot(@follow)}
      </div>
    </div>
    """
  end

  def review_option(assigns) do
    ~H"""
    <.radio_card
      id={@id}
      name={@name}
      value={@value}
      checked={@checked}
      recommended={@recommended}
      summary={@summary}
      phx-click={@on_pick}
      phx-value-choice={@value}
      phx-target={@target}
    >
      <:label>
        {@label}
        <.chip
          :for={tag <- @tags}
          data-role={"tag-#{tag.kind}"}
          variant={if tag.kind == :conflict, do: :danger, else: :info}
          size="sm"
          class="ml-1"
        >
          {tag.text}
        </.chip>
      </:label>
      <:aside :if={@tally}><span data-role="tally">{@tally}</span></:aside>
      <:aside :if={!@tally and @recommended and @by}>{@by}</:aside>
      <:extra :if={@extra != []}>{render_slot(@extra)}</:extra>
      <:follow :if={@follow != []}>
        <div data-role="follow" class="grid gap-2">{render_slot(@follow)}</div>
      </:follow>
    </.radio_card>
    """
  end

  @doc """
  A Trait's values to choose from, each with its definition: radios for
  one (`type="radio"`), checkboxes for several. Each input sends `on_pick`
  with `phx-value-value` (and `params`, each as `phx-value-<key>`); `selected` are the values chosen, `noted` those
  marked with `note` ("a reader chose it"). Input ids are
  `<id>-<value>`. `compact` lays them out as the Trait card's columns of
  plain inputs, each definition in a `tooltip` on its value.
  """
  attr :id, :string, required: true
  attr :type, :string, default: "radio", values: ["radio", "checkbox"]
  attr :values, :list, required: true, doc: "`{value, definition}` pairs, in order"
  attr :selected, :list, default: []
  attr :noted, :list, default: []
  attr :note, :string, default: nil
  attr :on_pick, :any, required: true
  attr :target, :any, default: nil
  attr :params, :map, default: %{}, doc: "sent with each value too, as `phx-value-<key>`"

  attr :compact, :boolean,
    default: false,
    doc:
      "plain inputs in columns, each definition in a `tooltip` on its value (no underline: " <>
        "a dotted one is `fact_ref`'s), a line above saying so"

  def review_value_list(%{compact: true} = assigns) do
    assigns =
      assign(assigns, extra: for({key, value} <- assigns.params, do: {"phx-value-#{key}", value}))

    assigns = assign(assigns, defined?: Enum.any?(assigns.values, fn {_v, d} -> d end))

    ~H"""
    <p :if={@defined?} data-role="values-hint" class="text-meta text-muted">
      Hover a value to see its definition.
    </p>
    <div id={@id} class="grid grid-cols-2 gap-x-4 gap-y-1 sm:grid-cols-3" data-role="values">
      <p :if={@values == []} class="text-ui italic text-muted">No value matches.</p>
      <label
        :for={{value, definition} <- @values}
        for={"#{@id}-#{value}"}
        class="flex cursor-pointer items-center gap-2 text-ui text-ink"
      >
        <input
          type={@type}
          id={"#{@id}-#{value}"}
          name={if @type == "radio", do: @id, else: "#{@id}[]"}
          value={value}
          class={if @type == "radio", do: "gf-radio", else: "gf-checkbox"}
          checked={value in @selected}
          phx-click={@on_pick}
          phx-value-value={value}
          phx-target={@target}
          {@extra}
        />
        <.tooltip :if={definition} id={"#{@id}-#{value}-def"} text={definition}>
          <span class="cursor-help">{value}</span>
        </.tooltip>
        <span :if={!definition}>{value}</span>
        <span :if={@note && value in @noted} class="text-caption text-muted">{@note}</span>
      </label>
    </div>
    """
  end

  def review_value_list(assigns) do
    assigns =
      assign(assigns, extra: for({key, value} <- assigns.params, do: {"phx-value-#{key}", value}))

    ~H"""
    <div id={@id} class="grid gap-1 max-h-80 overflow-y-auto" data-role="values">
      <p :if={@values == []} class="text-ui italic text-muted">No value matches.</p>
      <.radio_card
        :for={{value, definition} <- @values}
        id={"#{@id}-#{value}"}
        name={if @type == "radio", do: @id, else: "#{@id}[]"}
        value={value}
        type={@type}
        checked={value in @selected}
        size={:sm}
        summary={definition}
        phx-click={@on_pick}
        phx-value-value={value}
        phx-target={@target}
        {@extra}
      >
        <:label>
          {value}
          <span :if={@note && value in @noted} class="ml-1 text-caption font-normal text-muted">
            {@note}
          </span>
        </:label>
      </.radio_card>
    </div>
    """
  end

  @doc """
  Decide, with what the chosen option will do (`effect`), or, while the
  answer isn't complete, what is missing, Decide disabled.
  """
  attr :id, :string, required: true
  attr :ok, :boolean, required: true
  attr :effect, :string, required: true
  attr :on_decide, :any, required: true
  attr :target, :any, default: nil

  def review_decide_bar(assigns) do
    ~H"""
    <div class="flex flex-wrap items-center justify-end gap-x-4 gap-y-2">
      <span
        id={"#{@id}-effect"}
        class={[
          "flex-1 min-w-64 text-ui",
          if(@ok, do: "text-ink-2", else: "italic text-muted")
        ]}
      >
        {@effect}
      </span>
      <.button
        id={"#{@id}-decide"}
        phx-click={@on_decide}
        phx-target={@target}
        variant="primary"
        disabled={not @ok}
      >
        Decide
      </.button>
    </div>
    """
  end

  @doc """
  What a decided question was decided as, and by whom; `action` at the
  right (Undo, on a review row).
  """
  attr :id, :string, required: true
  attr :text, :string, required: true
  attr :by, :string, default: nil

  slot :action, doc: "an action at the right: Undo"

  def review_decided(assigns) do
    ~H"""
    <.notice id={@id} kind={:ok} icon="ph-check">
      Decided: {@text}<span :if={@by}>, by {@by}</span>.
      <:action :if={@action != []}>{render_slot(@action)}</:action>
    </.notice>
    """
  end

  @doc "A question's notes, oldest first, each with who wrote it and when."
  attr :id, :string, required: true
  attr :notes, :list, required: true
  attr :class, :any, default: nil

  def review_note_list(assigns) do
    ~H"""
    <ul id={@id} class={["grid gap-1 text-ui text-ink-2", @class]} data-role="notes">
      <li :for={note <- @notes} class="rounded-ctl bg-sky-soft px-3 py-1.5">
        <span class="whitespace-pre-line">{note.text}</span>
        <span class="block text-caption text-muted">
          {note.author_name}<span :if={note.inserted_at}>, {GallformersWeb.UIComponents.format_date(note.inserted_at, :short)}</span>
        </span>
      </li>
    </ul>
    """
  end

  @doc """
  The notes of an open question, apart from the decision: its notes and a
  box to add one, saved on its own ("Save note"). `id` prefixes the ids
  (`<id>-notes`, `<id>-note-form`, `<id>-note`, `<id>-save-note`); the form
  sends `note_draft` on change and `save_note` on submit.
  """
  attr :id, :string, required: true
  attr :notes, :list, required: true
  attr :draft, :string, default: ""
  attr :target, :any, default: nil

  attr :placeholder, :string,
    default:
      "A note for the next curator: what you checked, what is still unclear. Saved on its " <>
        "own, not with the decision."

  def review_notes(assigns) do
    ~H"""
    <div class="grid gap-2 border-t border-line pt-3">
      <h3 class="text-subsection">Notes</h3>
      <.review_note_list :if={@notes != []} id={"#{@id}-notes"} notes={@notes} />
      <.form
        for={%{}}
        id={"#{@id}-note-form"}
        phx-change="note_draft"
        phx-submit="save_note"
        phx-target={@target}
        class="flex flex-wrap items-end gap-2"
      >
        <label for={"#{@id}-note"} class="sr-only">Note</label>
        <textarea
          id={"#{@id}-note"}
          name="note"
          rows="2"
          class="gf-textarea flex-1 min-w-64"
          placeholder={@placeholder}
        >{@draft}</textarea>
        <.button id={"#{@id}-save-note"} type="submit" variant="secondary">Save note</.button>
      </.form>
    </div>
    """
  end

  @doc "Details tucked away behind a summary line."
  attr :summary, :string, required: true
  attr :id, :string, default: nil
  slot :inner_block, required: true

  def review_disclosure(assigns) do
    ~H"""
    <details id={@id} class="text-ui text-ink-2">
      <summary class="cursor-pointer text-muted">{@summary}</summary>
      <div class="mt-2 grid gap-2">{render_slot(@inner_block)}</div>
    </details>
    """
  end

  # -- the Source in context (matter d213, Task 22) ------------------------------

  # The quoted words, or a quoted table row's; what the find box holds.
  @quoted_mark "bg-sky-soft font-semibold text-ink"
  @found_mark "bg-warn-bg text-warn rounded-ctl"

  @doc """
  The Source's passage around a quote (`Gallformers.Import.Passages.passage/2`):
  its blocks in order, headings as headings, a table as a table under its
  caption, the page in the margin where it changes. The quoted words are
  marked in the quoted block (`data-cited`), or a table's quoted rows; the
  whole block when `quote` is nil or the block doesn't hold it. Said so when
  the Source's text doesn't hold the passage.
  """
  attr :blocks, :list, required: true, doc: "`Gallformers.Import.Passages` blocks, with `cited?`"
  attr :quote, :string, default: nil, doc: "the quoted words"

  def review_passage(assigns) do
    ~H"""
    <div
      :if={@blocks != []}
      data-role="passage-text"
      class="@container grid grid-cols-1 gap-4 max-h-120 overflow-y-auto"
    >
      <.source_block
        :for={{block, page} <- paged(@blocks)}
        block={block}
        page={page}
        cited={block.cited?}
        quote={@quote}
      />
    </div>
    <p :if={@blocks == []} class="text-ui text-muted">The passage isn’t in the Source’s text.</p>
    """
  end

  @doc """
  "Read the Source ▸": opens the reader panel (`review_reader/1`) on a
  question, sending `on_read` with `item`.
  """
  attr :id, :string, required: true
  attr :item, :any, required: true
  attr :on_read, :any, required: true

  def review_read_source(assigns) do
    ~H"""
    <.button
      id={@id}
      type="button"
      size="sm"
      variant="secondary"
      phx-click={JS.push_focus() |> JS.push(@on_read, value: %{item: @item})}
    >
      Read the Source ▸
    </.button>
    """
  end

  @doc """
  The reader panel: the Source's whole text (`Gallformers.Import.Passages.blocks/1`)
  beside the questions, fixed to the right on a wide screen (the page makes
  room for it) and covering the page on a narrow one. Its head names the
  Source and the question it was opened on, with a find box and Back to the
  question, which returns the focus to what opened it.

  One of the question's `quotes` is marked at a time, the one `at` that
  place, as in a passage (`review_passage/1`); with several, Previous and
  Next step between them ("Quote 1 of 3"), each sending `on_quote` with
  `phx-value-at`. While the find box holds something, that is what is
  marked instead, wherever it appears, ignoring case, with how many blocks
  hold it. The `SourceReader` hook scrolls to the first mark on opening and
  as the quote or the find changes.

  `on_find` is the find form's `phx-change` (its field is `find`);
  `on_close` is the event Back to the question sends.
  """
  attr :id, :string, default: "source-reader"
  attr :title, :string, required: true, doc: "the Source's short name"
  attr :question, :string, default: nil, doc: "the question it was opened on"
  attr :blocks, :list, required: true, doc: "`Gallformers.Import.Passages` blocks"
  attr :quotes, :list, default: [], doc: "the question's quotes: `%{item: ref, text}` maps"
  attr :at, :integer, default: 0, doc: "which of them is marked, from 0"
  attr :find, :string, default: ""
  attr :on_find, :any, required: true
  attr :on_quote, :any, required: true
  attr :on_close, :any, required: true

  def review_reader(assigns) do
    find = String.trim(assigns.find || "")

    assigns =
      assign(assigns,
        needle: find,
        quote: Enum.at(assigns.quotes, assigns.at),
        count: length(assigns.quotes),
        hits: if(find == "", do: 0, else: Enum.count(assigns.blocks, &holds?(&1, find)))
      )

    ~H"""
    <aside
      id={@id}
      aria-label="The Source’s text"
      class="fixed inset-y-0 right-0 z-60 flex flex-col w-full lg:w-reader bg-surface border-l border-line-strong shadow-float"
    >
      <div class="flex flex-wrap items-center gap-x-3 gap-y-2 px-4 py-3 border-b border-line">
        <b data-role="title" class="flex-1 text-ink">{@title}</b>
        <.button
          type="button"
          size="sm"
          variant="secondary"
          data-role="close"
          phx-mounted={JS.focus()}
          phx-click={JS.push(@on_close) |> JS.pop_focus()}
        >
          Back to the question
        </.button>
        <span :if={@question} data-role="question" class="basis-full text-meta text-muted">
          {@question}
        </span>
        <div
          :if={@count > 1}
          id={"#{@id}-quotes"}
          class="flex items-center gap-1 text-ui text-ink-2"
        >
          <span class="mr-1 tabular-nums">Quote {@at + 1} of {@count}</span>
          <.button
            type="button"
            size="sm"
            variant="ghost"
            disabled={@at == 0}
            phx-click={@on_quote}
            phx-value-at={@at - 1}
          >
            Previous
          </.button>
          <.button
            type="button"
            size="sm"
            variant="ghost"
            disabled={@at == @count - 1}
            phx-click={@on_quote}
            phx-value-at={@at + 1}
          >
            Next
          </.button>
        </div>
        <form
          id={"#{@id}-find"}
          phx-change={@on_find}
          phx-submit={@on_find}
          class="flex-1 min-w-48"
        >
          <.search_field
            id={"#{@id}-find-input"}
            name="find"
            value={@find}
            label="Find in the Source"
            debounce="300"
          />
        </form>
        <span :if={@needle != ""} id={"#{@id}-hits"} class="basis-full text-meta text-muted">
          {hits_text(@hits)}
        </span>
      </div>
      <div
        id={"#{@id}-body"}
        phx-hook="SourceReader"
        data-find={@needle}
        data-cited={@quote && "#{@at} #{@quote.item}"}
        class="@container relative flex-1 overflow-y-auto grid grid-cols-1 content-start gap-4 px-4 pt-4 pb-16"
      >
        <.source_block
          :for={{block, page} <- paged(@blocks)}
          id={"#{@id}-#{block_id(block.ref)}"}
          block={block}
          page={page}
          cited={@quote != nil and block.ref == @quote.item}
          quote={@quote && @quote.text}
          find={@needle}
        />
      </div>
    </aside>
    """
  end

  attr :id, :string, default: nil
  attr :page, :any, default: nil, doc: "the page to give beside it, or nil"
  attr :rest, :global
  slot :inner_block, required: true

  # A piece of the Source's text with its page in the left margin, or above
  # it where there is no room for one.
  defp source_line(assigns) do
    ~H"""
    <div id={@id} class="flex flex-col gap-1 @md:flex-row @md:gap-4" {@rest}>
      <div class={["shrink-0 @md:w-10 @md:text-right", !@page && "hidden @md:block"]}>
        <span :if={@page} data-role="page" class="font-sans text-meta text-muted tabular-nums">
          p. {@page}
        </span>
      </div>
      <div class="min-w-0 flex-1 max-w-text font-serif text-body text-ink break-words">
        {render_slot(@inner_block)}
      </div>
    </div>
    """
  end

  attr :id, :string, default: nil
  attr :block, :map, required: true
  attr :page, :any, required: true
  attr :cited, :boolean, default: false
  attr :quote, :string, default: nil, doc: "the words quoted from it, when cited"
  attr :find, :string, default: ""
  attr :shown, :any, default: nil, doc: "the places of a table's rows to show; nil shows all"

  # One block of the Source's text, in a quote, a passage or the reader.
  defp source_block(assigns) do
    %{block: block, cited: cited, find: find} = assigns

    # What is looked for is marked alone: the quote is again once it is cleared.
    quoted = if cited and find == "", do: Passages.quoted(block, assigns.quote)
    assigns = assign(assigns, quoted: quoted)

    ~H"""
    <.source_line
      id={@id}
      page={@page}
      data-role="block"
      data-cited={@cited}
    >
      <h3 :if={@block.kind == :heading} data-heading class="m-0 text-subsection font-semibold">
        {words(@block.text, @quoted, @find)}
      </h3>
      <p :if={@block.kind == :caption} class="m-0 text-ui text-ink-2">
        {words(@block.text, @quoted, @find)}
      </p>
      <p :if={@block.kind == :text} class="m-0">{words(@block.text, @quoted, @find)}</p>
      <.source_table
        :if={@block.kind == :table}
        rows={@block.rows}
        quoted={@quoted}
        find={@find}
        shown={@shown}
      />
    </.source_line>
    """
  end

  attr :rows, :list, required: true
  attr :quoted, :any, required: true
  attr :find, :string, required: true
  attr :shown, :any, required: true

  # A table as the Source sets it. One wider than its place scrolls.
  defp source_table(assigns) do
    rows =
      for {row, i} <- Enum.with_index(assigns.rows),
          do: Map.merge(row, %{place: i, quoted: row_quoted(assigns.quoted, i)})

    {head, body} = Enum.split_while(rows, & &1.heading?)
    body = if assigns.shown, do: Enum.filter(body, &(&1.place in assigns.shown)), else: body
    assigns = assign(assigns, head: head, body: body)

    ~H"""
    <div class="overflow-x-auto">
      <table class="w-full border-collapse text-ui">
        <thead :if={@head != []}>
          <tr :for={row <- @head} data-quoted={row.quoted != nil} class="border-b border-line-strong">
            <th
              :for={cell <- row.cells}
              colspan={cell.span > 1 && cell.span}
              class="py-1.5 pr-4 text-left align-bottom font-semibold"
            >
              {words(cell.text, row.quoted, @find)}
            </th>
          </tr>
        </thead>
        <tbody>
          <tr
            :for={row <- @body}
            data-quoted={row.quoted != nil}
            class={["border-b border-line", row.quoted && "bg-sky-soft"]}
          >
            <td
              :for={cell <- row.cells}
              colspan={cell.span > 1 && cell.span}
              class={["py-1.5 pr-4 text-left align-top", row.heading? && "font-semibold"]}
            >
              {words(cell.text, row.quoted, @find)}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  # A quoted row is marked cell by cell, whichever of its words were quoted.
  defp row_quoted({:rows, rows}, i), do: if(i in rows, do: :all)
  defp row_quoted(nil, _i), do: nil
  defp row_quoted(_whole, _i), do: :all

  # A block's or a cell's words with what is quoted, or else looked for, marked.
  defp words(text, nil, find), do: marked(text, find)

  defp words(_text, {:text, {before, quoted, rest}}, _find),
    do: {:safe, [escape(before), mark(quoted, @quoted_mark), escape(rest)]}

  defp words(text, _all, _find), do: {:safe, mark(text, @quoted_mark)}

  # Each block with the page to give beside it: its own where it changes.
  defp paged(blocks) do
    {paged, _last} =
      Enum.map_reduce(blocks, :none, fn block, last ->
        page = block.page
        {{block, if(page != last, do: page)}, page}
      end)

    paged
  end

  defp holds?(%{rows: rows}, find) when is_list(rows),
    do: Enum.any?(rows, fn row -> Enum.any?(row.cells, &matches?(&1.text, find)) end)

  defp holds?(%{text: text}, find), do: matches?(text, find)

  defp matches?(text, find), do: String.contains?(String.downcase(text), String.downcase(find))

  # The text with every match of `find` (ignoring case) in a <mark>, escaped.
  defp marked(text, ""), do: text

  defp marked(text, find) do
    ~r/#{Regex.escape(find)}/iu
    |> Regex.split(text, include_captures: true)
    |> Enum.with_index()
    |> Enum.map(fn
      {part, i} when rem(i, 2) == 1 ->
        mark(part, @found_mark)

      {part, _i} ->
        escape(part)
    end)
    |> then(&{:safe, &1})
  end

  defp mark(text, class), do: ["<mark class=\"", class, "\">", escape(text), "</mark>"]

  defp escape(text), do: text |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()

  defp hits_text(0), do: "No passage holds it."
  defp hits_text(1), do: "1 passage"
  defp hits_text(n), do: "#{n} passages"

  # A block's ref as an id: "#/texts/42" is "texts-42".
  defp block_id(ref), do: ref |> String.trim_leading("#/") |> String.replace("/", "-")

  defp and_list([]), do: ""
  defp and_list([one]), do: one
  defp and_list(list), do: Enum.join(Enum.drop(list, -1), ", ") <> " and " <> List.last(list)

  defp cap(text) do
    {first, rest} = String.split_at(text, 1)
    String.upcase(first) <> rest
  end

  # -- inat_taxon_panel (matter `cb28`) -----------------------------------------------

  @inat_italic ~w(genus subgenus section species subspecies variety form hybrid)

  @doc """
  A taxon from iNaturalist, beside the page (matter `cb28`): in the rail's
  place on wide screens, a bottom sheet on phones (`gf-sheet`). The head,
  "From iNaturalist" and Close; then one of three steps:

    * `:find` — a search of iNaturalist ("A name, or an iNaturalist link or
      number"), each result with its rank, common name, observations, the
      synonym that matched, and "Look at it"; when iNaturalist has nothing,
      the names WCVP gives for it (`suggest`) as one-click searches;
    * `:loading` — "Reading it from iNaturalist…";
    * `:look` — the taxon (`plan`, `Gallformers.Import.InatTaxa.plan/2`)
      beside our tree: Where it goes (the ranks above the nearest we hold
      folded into one line until "Show them"), Under it on iNaturalist (the
      first 8 until "Show N more"), Names, Authorship (a field per taxon
      added), and the foot: how it is credited, the button saying what it
      does, Cancel, and with `answering` the taxon the question is
      answered with.

  It holds no state: the LiveComponent `GallformersWeb.Admin.InatTaxonPanel`
  does, and gets its events (`target`): `search` (`q`), `pick` (`id`,
  `matched`), `back`, `close`, `tick` (`key`), `more`, `higher`, `choose`
  (`rank`, `authorship`), `add`.
  """
  attr :id, :string, required: true
  attr :step, :atom, default: :find, values: [:find, :loading, :look]
  attr :query, :string, default: ""

  attr :results, :any,
    default: [],
    doc: "the search's results (`GallformersWeb.Choices.inat_taxa/2`); nil while searching"

  attr :suggest, :list, default: [], doc: "names WCVP gives for a name iNaturalist hasn't"
  attr :error, :string, default: nil
  attr :plan, :map, default: nil
  attr :ticked, :any, default: MapSet.new()
  attr :rank, :atom, default: nil, doc: "the rank chosen for a taxon of a rank we don't use"
  attr :authorship, :map, default: %{}, doc: "the authorship typed, by key"
  attr :more, :boolean, default: false, doc: "every child shown"
  attr :higher, :boolean, default: false, doc: "the ranks above unfolded"
  attr :back, :boolean, default: false, doc: "\"← Other results\" goes back"
  attr :answering, :boolean, default: false, doc: "a question is answered with the taxon"
  attr :credit, :string, default: nil, doc: "the Source credited (\"iNaturalist, accessed …\")"
  attr :target, :any, default: nil
  attr :class, :any, default: nil

  def inat_taxon_panel(assigns) do
    ~H"""
    <aside id={@id} class={["gf-sheet gap-4", @class]} aria-label="From iNaturalist">
      <div class="flex items-center justify-between gap-3">
        <h2 class="font-brand text-section text-ink">From iNaturalist</h2>
        <.button
          icon="ph-x"
          label="Close"
          icon_only
          variant="ghost"
          phx-click="close"
          phx-target={@target}
        />
      </div>
      <p :if={@error} data-role="inat-error" class="text-body text-danger">{@error}</p>
      <%= case @step do %>
        <% :look -> %>
          <.inat_look
            plan={@plan}
            ticked={@ticked}
            rank={@rank}
            authorship={@authorship}
            more={@more}
            higher={@higher}
            back={@back}
            answering={@answering}
            credit={@credit}
            target={@target}
          />
        <% :loading -> %>
          <p class="text-body text-ink-2">Reading it from iNaturalist…</p>
        <% :find -> %>
          <.inat_find
            id={@id}
            query={@query}
            results={@results}
            suggest={@suggest}
            answered?={is_nil(@error)}
            answering={@answering}
            target={@target}
          />
      <% end %>
    </aside>
    """
  end

  attr :id, :string, required: true
  attr :query, :string, required: true
  attr :results, :any, required: true
  attr :suggest, :list, required: true

  attr :answered?, :boolean,
    required: true,
    doc: "iNaturalist answered: no results are none it has"

  attr :answering, :boolean, required: true
  attr :target, :any, required: true

  defp inat_find(assigns) do
    ~H"""
    <.form
      for={%{}}
      id={"#{@id}-find"}
      phx-change="search"
      phx-submit="search"
      phx-target={@target}
      class="flex flex-col gap-1"
    >
      <.search_field
        id={"#{@id}-q"}
        name="q"
        value={@query}
        label="Search iNaturalist by name"
        debounce="400"
      />
      <p class="text-caption text-muted">A name, or an iNaturalist link or number.</p>
    </.form>
    <p :if={@results == nil} class="text-body text-ink-2">Searching iNaturalist…</p>
    <div
      :if={@results == [] and @answered? and Choices.inat_query?(@query)}
      class="flex flex-col gap-2"
    >
      <p class="text-body text-ink-2">
        iNaturalist has nothing by “{@query}”. {if @answering,
          do: "Try another name the Source might mean.",
          else: "Try another name."}
      </p>
      <p :if={@suggest != []} class="flex flex-wrap items-center gap-2 text-meta text-ink-2">
        Names WCVP gives for it:
        <.button
          :for={n <- @suggest}
          size="sm"
          phx-click="search"
          phx-value-q={n}
          phx-target={@target}
        >
          <span class="italic">{n}</span>
        </.button>
      </p>
    </div>
    <ul :if={@results not in [nil, []]} class="flex flex-col">
      <li
        :for={r <- @results}
        data-inat={r.inat_id}
        class="flex items-center justify-between gap-3 border-b border-line py-2"
      >
        <span class="flex min-w-0 flex-col">
          <span class="text-body text-ink">
            <span class={inat_italic?(r.rank) && "italic"}>{r.name}</span>
            <span class="text-meta text-muted">{r.rank}</span>
          </span>
          <span class="text-meta text-muted">
            {[r.common, inat_observations(r.observations)] |> Enum.filter(& &1) |> Enum.join(" · ")}
          </span>
          <span :if={r.matched} class="text-meta text-ink-2">
            {r.matched |> Choices.matched_by() |> cap()}
          </span>
        </span>
        <.button
          size="sm"
          phx-click="pick"
          phx-value-id={r.inat_id}
          phx-value-matched={r.matched || ""}
          phx-target={@target}
        >
          Look at it
        </.button>
      </li>
    </ul>
    """
  end

  attr :plan, :map, required: true
  attr :ticked, :any, required: true
  attr :rank, :atom, required: true
  attr :authorship, :map, required: true
  attr :more, :boolean, required: true
  attr :higher, :boolean, required: true
  attr :back, :boolean, required: true
  attr :answering, :boolean, required: true
  attr :credit, :string, required: true
  attr :target, :any, required: true

  defp inat_look(assigns) do
    %{plan: plan, ticked: ticked} = assigns
    {above, below} = Enum.split_while(plan.lineage, &(&1.state in [:higher, :skipped]))
    {above, below} = if assigns.higher, do: {[], plan.lineage}, else: {above, below}
    {added, moved, names} = InatTaxa.counts(plan, ticked)

    assigns =
      assign(assigns,
        above: above,
        rows: below,
        children: if(assigns.more, do: plan.children, else: Enum.take(plan.children, 8)),
        additions: InatTaxa.additions(plan, ticked, assigns.rank),
        ranks: InatTaxa.rank_choices(plan, ticked),
        label: inat_add_label(added, moved, names),
        ready?: plan.active? and (plan.held != nil or plan.ours != nil or assigns.rank != nil)
      )

    ~H"""
    <.button :if={@back} variant="link" size="sm" phx-click="back" phx-target={@target}>
      ← Other results
    </.button>

    <div class="flex flex-col gap-0.5">
      <p class="text-section text-ink">
        <span class={inat_italic?(@plan.rank) && "italic"}>{@plan.name}</span>
        <span class="text-meta text-muted">{@plan.rank}</span>
      </p>
      <p class="text-meta text-ink-2">
        {[@plan.inat.common, inat_observations(@plan.inat.observations)]
        |> Enum.filter(& &1)
        |> Enum.join(" · ")} ·
        <a href={@plan.inat.url} target="_blank" rel="noopener" class="text-link hover:underline">
          iNaturalist ↗
        </a>
      </p>
      <p :if={@plan.held} data-role="inat-held" class="text-meta text-ok">
        We have it: the import links it and adds what you tick.
      </p>
      <.form
        :if={!@plan.held and !@plan.ours}
        for={%{}}
        data-role="inat-rank"
        phx-change="choose"
        phx-target={@target}
        class="flex flex-col gap-1 text-meta text-ink-2"
      >
        <label for={"inat-rank-#{@plan.inat.id}"}>
          iNaturalist ranks it a {@plan.rank}, which we don't use. Add it as:
        </label>
        <select id={"inat-rank-#{@plan.inat.id}"} name="rank" class="gf-select">
          <option value="">Choose a rank</option>
          <option :for={r <- @ranks} value={r} selected={@rank == r}>{r}</option>
        </select>
      </.form>
    </div>

    <div :if={!@plan.active?} data-role="inat-inactive" class="flex flex-col gap-2">
      <p class="text-body text-ink-2">
        iNaturalist no longer uses this taxon: another has replaced it.
      </p>
      <.button
        :for={id <- Enum.take(@plan.replaced_by, 1)}
        size="sm"
        phx-click="pick"
        phx-value-id={id}
        phx-value-matched={@plan.name}
        phx-target={@target}
        class="self-start"
      >
        Look at the one that replaced it
      </.button>
    </div>

    <section :if={@plan.active?} class="flex flex-col gap-1">
      <h3 class="text-meta font-semibold text-muted">Where it goes</h3>
      <p :if={!@plan.held_any?} class="text-meta text-ink-2">
        We hold nothing above it: it goes in at the top of the tree, as our families do. Tick a rank above it to add that too.
      </p>
      <ol class="flex flex-col">
        <li
          :if={@above != []}
          data-role="inat-above"
          class="flex items-center justify-between gap-3 border-b border-line py-1 text-ui"
        >
          <span class="min-w-0 text-ink-2">
            {inat_fold(@above)}
            <span class="text-caption text-muted">
              {length(@above)} {if length(@above) == 1, do: "rank", else: "ranks"} above it we don't hold
            </span>
          </span>
          <.button variant="link" size="sm" phx-click="higher" phx-target={@target}>
            Show them
          </.button>
        </li>
        <li
          :for={r <- @rows}
          data-key={r.key}
          class="flex items-center justify-between gap-3 border-b border-line py-1 text-ui"
        >
          <span class={["min-w-0", r.state == :skipped && "text-muted"]}>
            <span class={inat_italic?(r.rank) && "italic"}>{r.name}</span>
            <span class="text-caption text-muted">{r.rank}</span>
          </span>
          <%= case r.state do %>
            <% :held -> %>
              <span class="text-caption text-ok">We have it</span>
            <% :skipped -> %>
              <span class="text-caption text-muted">A rank we don't use</span>
            <% _missing -> %>
              <label class="flex items-center gap-2 text-caption text-ink-2">
                <input
                  type="checkbox"
                  class="gf-checkbox"
                  checked={r.key in @ticked}
                  phx-click="tick"
                  phx-value-key={r.key}
                  phx-target={@target}
                />
                {if r.state == :needed, do: "Add: needed to attach it", else: "Add"}
              </label>
          <% end %>
        </li>
        <li class="flex items-center justify-between gap-3 py-1 text-ui font-semibold">
          <span>
            <span class={inat_italic?(@plan.rank) && "italic"}>{@plan.name}</span>
            <span class="text-caption font-normal text-muted">{@plan.rank}</span>
          </span>
          <span class="text-caption font-normal text-ink-2">
            {if @plan.held, do: "We have it", else: "Added"}
          </span>
        </li>
      </ol>
      <p :if={Enum.any?(@plan.lineage, &(&1.state == :higher))} class="text-caption text-muted">
        A rank above one we have would put that one, and its siblings we hold, under it: they stay where they are unless you move them.
      </p>
    </section>

    <section :if={@plan.active? and @plan.children != []} class="flex flex-col gap-1">
      <h3 class="text-meta font-semibold text-muted">
        Under it on iNaturalist <span class="font-normal">{length(@plan.children)}</span>
      </h3>
      <ul class="flex flex-col">
        <li
          :for={c <- @children}
          data-key={c.key}
          class="flex items-center justify-between gap-3 border-b border-line py-1 text-ui"
        >
          <span class={["min-w-0", c.state == :skipped && "text-muted"]}>
            <span class={inat_italic?(c.rank) && "italic"}>{c.name}</span>
            <span :if={c.state == :move} class="text-caption text-ink-2">
              {if c.held.parent,
                do: "we have it under #{c.held.parent}",
                else: "we have it at the top of the tree"}
            </span>
          </span>
          <%= case c.state do %>
            <% :held -> %>
              <span class="text-caption text-ok">We have it</span>
            <% :skipped -> %>
              <span class="text-caption text-muted">A rank we don't use</span>
            <% state -> %>
              <label class="flex items-center gap-2 text-caption text-ink-2">
                <input
                  type="checkbox"
                  class="gf-checkbox"
                  checked={c.key in @ticked}
                  phx-click="tick"
                  phx-value-key={c.key}
                  phx-target={@target}
                />
                {if state == :move, do: "Move here", else: "Add"}
              </label>
          <% end %>
        </li>
      </ul>
      <.button
        :if={!@more and length(@plan.children) > 8}
        variant="link"
        size="sm"
        phx-click="more"
        phx-target={@target}
      >
        Show {length(@plan.children) - 8} more
      </.button>
    </section>

    <section
      :if={@plan.active? and (@plan.synonyms != [] or @plan.commons != [])}
      class="flex flex-col gap-1"
    >
      <h3 class="text-meta font-semibold text-muted">Names</h3>
      <label :for={s <- @plan.synonyms} class="flex items-center gap-2 text-ui text-ink">
        <input
          type="checkbox"
          class="gf-checkbox"
          checked={s.key in @ticked}
          phx-click="tick"
          phx-value-key={s.key}
          phx-target={@target}
        />
        <span class="italic">{s.name}</span>
        <span class="text-caption text-muted">
          {if s.matched?, do: "synonym · the name that matched", else: "synonym"}
        </span>
      </label>
      <label :for={c <- @plan.commons} class="flex items-center gap-2 text-ui text-ink">
        <input
          type="checkbox"
          class="gf-checkbox"
          checked={c.key in @ticked}
          phx-click="tick"
          phx-value-key={c.key}
          phx-target={@target}
        />
        {c.name}
        <span class="text-caption text-muted">
          {if c.preferred?, do: "common name · iNaturalist's", else: "common name"}
        </span>
      </label>
    </section>

    <.form
      :if={@plan.active? and @additions != []}
      for={%{}}
      data-role="inat-authorship"
      phx-change="choose"
      phx-target={@target}
      class="flex flex-col gap-1"
    >
      <h3 class="text-meta font-semibold text-muted">Authorship</h3>
      <div :for={a <- @additions} class="flex flex-col gap-0.5">
        <label for={"inat-authorship-#{a.key}"} class="text-ui text-ink">
          <span class={inat_italic?(to_string(a.rank)) && "italic"}>{a.name}</span>
        </label>
        <input
          type="text"
          id={"inat-authorship-#{a.key}"}
          name={"authorship[#{a.key}]"}
          class="gf-input"
          value={@authorship[a.key]}
          placeholder="iNaturalist has no authors: add them if you know them"
          phx-debounce="300"
        />
        <span
          :if={@plan.authorship[a.key] && @authorship[a.key] == @plan.authorship[a.key]}
          class="text-caption text-muted"
        >
          From WCVP
        </span>
      </div>
    </.form>

    <div :if={@plan.active?} class="flex flex-col gap-2 border-t border-line pt-3">
      <p class="text-meta text-ink-2">
        {if @plan.plant?,
          do:
            "Marked as from iNaturalist, with its iNaturalist ID. Plants are edited directly, so no statements are recorded.",
          else: "Each is iNaturalist's statement (#{@credit}), accepted by you."}
      </p>
      <div class="flex flex-wrap items-center gap-3">
        <.button
          variant="primary"
          disabled={!@ready?}
          phx-click="add"
          phx-target={@target}
          data-role="inat-add"
        >
          {@label}
        </.button>
        <.button variant="ghost" phx-click="close" phx-target={@target}>Cancel</.button>
      </div>
      <p :if={!@ready?} class="text-caption text-muted">Choose the rank to add it as.</p>
      <p :if={@answering} class="text-caption text-muted">
        Then the question is answered with <span class={inat_italic?(@plan.rank) && "italic"}>{@plan.name}</span>.
      </p>
    </div>
    """
  end

  defp inat_italic?(rank), do: to_string(rank) in @inat_italic

  defp inat_fold([one]), do: one.name
  defp inat_fold([first, last]), do: "#{first.name} › #{last.name}"
  defp inat_fold([first | _] = rows), do: "#{first.name} › … › #{List.last(rows).name}"

  defp inat_observations(n) do
    count =
      n
      |> Integer.to_string()
      |> String.reverse()
      |> String.replace(~r/(\d{3})(?=\d)/, "\\1,")
      |> String.reverse()

    "#{count} #{if n == 1, do: "observation", else: "observations"}"
  end

  @doc """
  What `inat_taxon_panel`'s button says it does: "Add 2 taxa and 2 names",
  "Add 1 taxon, move 1 and 1 name", "Move 1 and add 2 names", "Use it" when
  it adds nothing.
  """
  @spec inat_add_label(non_neg_integer(), non_neg_integer(), non_neg_integer()) :: String.t()
  def inat_add_label(0, 0, 0), do: "Use it"

  def inat_add_label(added, moved, names) do
    # The names share the taxa's "add".
    names_verb = if added > 0, do: "", else: "add "

    [
      added > 0 && "add " <> inat_count(added, "taxon", "taxa"),
      moved > 0 && "move #{moved}",
      names > 0 && names_verb <> inat_count(names, "name", "names")
    ]
    |> Enum.filter(& &1)
    |> and_list()
    |> cap()
  end

  defp inat_count(1, one, _many), do: "1 " <> one
  defp inat_count(n, _one, many), do: "#{n} " <> many
end
