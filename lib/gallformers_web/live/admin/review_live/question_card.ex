defmodule GallformersWeb.Admin.ReviewLive.QuestionCard do
  @moduledoc """
  One question of a Source's review, as the one thing on the page (matter
  `6611`, Task 7): a `review_card` with its answers.

  A question's answers are `review_option`s with `use`: one click on "Use
  this" decides; an answer that needs input first ("Search…" for a name,
  "Choose…" for a value, "Add it…" for a taxon added by hand) opens it
  (`GallformersWeb.Admin.ReviewLive.Answer.picker/1`), and its own "Use
  this" decides once the input is complete. The suggested answer is marked
  "Suggested" (a firm proposal) or "Best guess" (a weak one). A question
  about a name we don't hold lists its suggestions, then Find it…, Add it
  by hand… (in place: a plant at species rank or below draws its range on
  the page's map, `range`) and Leave it out. An undescribed Gall lists the Galls it
  could be first ("Is it one of these Galls we already have?"), then "If
  not:" and the rest. A candidate Gall says in a sentence how it compares
  with what the Source says ("Agrees on 2 of 3: Host and where on the
  plant. Conflicts on generation and season."), the side-by-side behind
  "Compare".

  A disputed statement says, before its quotes, why it was flagged (each
  checker's position in a sentence) and why it was kept (the producer's
  answer), so the curator knows what to look for in them; the full
  arguments open below the two.

  A Trait term is answered for all its Galls at once, or Gall by Gall. At
  once: what its words mean here and in every Source from now on (a value
  the readers chose, another picked from the Trait's values, or several
  ticked: `place`), or else that it fits none of them (`no_fit`, which puts
  it on the superadmins' list) or stays text here (`keep`). A term used in
  more than one sense offers only "Keep as text" at once; a dispute about
  one is answered only Gall by Gall. Gall by Gall: for each Gall, the
  Source's words, what the import pipeline made of them, and two
  choices, "Keep “…” as text" or "Map it to <trait> values", which opens
  every value of the Trait as checkboxes, each value a reader chose marked
  and what most chose ticked to start with. "Use this for the other N
  Galls" copies one Gall's answer to the rest; Save waits until every Gall
  has one. A term decides `%{"categories" => %{gall_ref => [values] |
  nil}}`; a dispute (one Gall) is kept as text (`skip`), kept as the
  producer placed it (`keep`, exactly the producer's values), or decided as
  the values ticked (`values`, `c8c3` item 11).

  A suggestion can be rejected ("Not right? Reject the suggestion",
  `Gallformers.Import.reject_proposal/2`): its question stays open, no
  longer marked and out of the answers accepted together, until Undo
  restores it (`restore_proposal/2`); the page is told
  (`{__MODULE__, {:proposal, item}}`) and loads again.

  A Host named by its own name says in a line what WCVP has for it
  (`GallformersWeb.ReviewComponents.review_wcvp_panel/1`, `line`), read in
  the background, with POWO and IPNI to search when WCVP has nothing.

  "Find it…" searches iNaturalist too: "Look at
  it" on one of its taxa asks the page to open the import panel on it
  (`GallformersWeb.Admin.InatTaxonPanel`, matter `cb28`), and the taxon
  chosen there answers the question (`send_update/3` with `inat_chosen:
  {plan, choices}`), brought in with the decision; refused, the page is told
  (`{__MODULE__, {:inat_refused, reason}}`).

  "Add a note…" opens a note box (saved apart from the decision); earlier
  notes are listed under the quotes. Deciding tells the page
  (`{__MODULE__, {:decided, item}}`); a refusal shows in the card.

  Attributes: `entry` (`GallformersWeb.Admin.ReviewLive.Loader.entry/0`),
  `actor`, `definitions`, `source_name`, `affects` (the Galls and Facts it
  settles, for the card's Affects), `skip_key`, `document` (its package's,
  or nil: each quote's excerpt and passage, and "Read the Source").
  """
  use GallformersWeb, :live_component

  import GallformersWeb.Admin.ReviewLive.Answer, only: [picker: 1, keep_galls: 1]

  alias Gallformers.Import
  alias GallformersWeb.Admin.ReviewLive.Answer
  alias GallformersWeb.Admin.ReviewLive.Document
  alias GallformersWeb.Choices
  alias GallformersWeb.ReviewComponents

  @impl true
  def mount(socket),
    do: {:ok, assign(socket, state() ++ [trait: %{}, document: nil])}

  # The card's searches reach iNaturalist too (matter `cb28`).
  defp state, do: Answer.state() ++ [noting: false, inat: true, show_all: false]

  # The iNaturalist taxon chosen in the import panel answers the question.
  @impl true
  def update(%{inat_chosen: {plan, choices}}, socket),
    do: {:ok, Answer.decide_inat(socket, plan, choices, __MODULE__)}

  def update(assigns, socket) do
    fresh? =
      socket.assigns[:entry] == nil or socket.assigns.entry.item.id != assigns.entry.item.id

    socket = if fresh?, do: assign(socket, state()), else: socket
    socket = assign(socket, assigns)
    entry = socket.assigns.entry

    socket =
      if fresh?,
        do:
          assign(socket,
            notes: Import.notes_for(entry.item),
            trait: start_trait(entry),
            open: true
          )
          |> Answer.read_host(),
        else: socket

    {:ok,
     assign(socket,
       choices: Answer.visible_choices(entry),
       quotes: card_quotes(entry, socket.assigns.document),
       range: own_range(socket.assigns[:range], entry)
     )}
  end

  # The page's range is this card's once it adds a plant by hand.
  defp own_range(%{item_id: id} = range, %{item: %{id: id}}), do: range
  defp own_range(_range, _entry), do: nil

  # -- events ----------------------------------------------------------------------

  @impl true
  def handle_event("use", params, socket) do
    {:noreply, socket} = Answer.handle_event("pick", params, socket)

    # A plant added by hand draws its range on the page's map.
    if match?(%{picker: {:new, :plant}}, Answer.chosen(socket.assigns)),
      do: send(self(), {__MODULE__, {:range, socket.assigns.entry.item.id}})

    if params["use"] == "1", do: decide(socket), else: {:noreply, socket}
  end

  def handle_event("decide", _params, socket), do: decide(socket)

  # The candidates past the third, opened in place.
  def handle_event("show_all", _params, socket), do: {:noreply, assign(socket, show_all: true)}

  def handle_event("toggle_note", _params, socket),
    do: {:noreply, assign(socket, noting: not socket.assigns.noting)}

  def handle_event("trait_mode", %{"ref" => ref, "mode" => mode}, socket) do
    answer =
      case {mode, socket.assigns.trait[ref]} do
        {"text", _} -> :text
        {"values", %MapSet{} = set} -> set
        {"values", _} -> MapSet.new(suggested_start(socket.assigns.entry, ref))
      end

    {:noreply, assign(socket, trait: Map.put(socket.assigns.trait, ref, answer), error: nil)}
  end

  def handle_event("trait_value", %{"ref" => ref, "value" => value}, socket) do
    set =
      case socket.assigns.trait[ref] do
        %MapSet{} = set -> set
        _ -> MapSet.new()
      end

    set = if value in set, do: MapSet.delete(set, value), else: MapSet.put(set, value)
    {:noreply, assign(socket, trait: Map.put(socket.assigns.trait, ref, set), error: nil)}
  end

  def handle_event("trait_all", %{"ref" => ref}, socket) do
    answer = socket.assigns.trait[ref]

    trait =
      for g <- socket.assigns.entry.question.galls,
          into: socket.assigns.trait,
          do: {g.ref, answer}

    {:noreply, assign(socket, trait: trait, error: nil)}
  end

  def handle_event("trait_save", _params, socket) do
    case trait_decision(socket.assigns) do
      {:ok, decision} -> Answer.decide(socket, decision, __MODULE__)
      {:error, message} -> {:noreply, assign(socket, error: message)}
    end
  end

  def handle_event("search_" <> _what = event, params, socket),
    do: Answer.handle_event(event, params, socket)

  def handle_event(event, _params, socket) when event in ~w(reject restore),
    do: Answer.mark_proposal(socket, event, __MODULE__)

  def handle_event("save_note", params, socket) do
    {:noreply, socket} = Answer.handle_event("save_note", params, socket)
    {:noreply, assign(socket, noting: socket.assigns.error != nil)}
  end

  def handle_event(event, params, socket),
    do: Answer.handle_event(event, params, socket)

  @impl true
  def handle_async(name, result, socket), do: Answer.handle_async(name, result, socket)

  defp decide(socket) do
    case Answer.decision(socket.assigns) do
      {:ok, decision} -> Answer.decide(socket, decision, __MODULE__)
      {:error, message} -> {:noreply, assign(socket, error: message)}
    end
  end

  # -- a Trait term, Gall by Gall ------------------------------------------------------

  defp trait?(%{question: %{trait: trait, galls: [_ | _]}}) when is_binary(trait), do: true
  defp trait?(_entry), do: false

  defp dispute?(entry), do: entry.question.topic == :trait_dispute

  # Each Gall's answer to start with: what most of its readers chose.
  defp start_trait(entry) do
    if trait?(entry) and not dispute?(entry) do
      for g <- entry.question.galls,
          answer = start_answer(g.default),
          into: %{},
          do: {g.ref, answer}
    else
      %{}
    end
  end

  defp start_answer(:text), do: :text
  defp start_answer(nil), do: nil
  defp start_answer(values), do: MapSet.new(List.wrap(values))

  # Ticked when "Map it to values" is chosen with nothing ticked yet: what
  # most readers chose, else nothing (a dispute starts with nothing).
  defp suggested_start(entry, ref) do
    case Enum.find(entry.question.galls, &(&1.ref == ref)) do
      %{default: default} when is_binary(default) or is_list(default) -> List.wrap(default)
      _ -> []
    end
  end

  defp trait_decision(%{entry: entry, trait: trait}) do
    galls = entry.question.galls
    missing = Enum.count(galls, &(not answered?(trait[&1.ref])))

    cond do
      missing > 0 ->
        {:error, "Choose one of the two for each Gall first."}

      dispute?(entry) ->
        dispute_decision(entry, trait[hd(galls).ref])

      true ->
        {:ok, %{"categories" => Map.new(galls, &{&1.ref, category(trait[&1.ref])})}}
    end
  end

  defp answered?(:text), do: true
  defp answered?(%MapSet{} = set), do: MapSet.size(set) > 0
  defp answered?(_answer), do: false

  defp category(:text), do: nil
  defp category(set), do: set |> MapSet.to_list() |> Enum.sort()

  defp dispute_decision(_entry, :text), do: {:ok, %{"skip" => true}}

  # Exactly the producer's values keep it as the producer placed it; any
  # others (a checker's, or the curator's own) are decided as those values.
  defp dispute_decision(entry, set) do
    producer = producer_values(entry)

    if producer != [] and set == MapSet.new(producer),
      do: {:ok, %{"keep" => true}},
      else: {:ok, %{"values" => category(set)}}
  end

  defp producer_values(entry),
    do: entry.item.subject |> Map.get("suggestions") |> List.wrap() |> Enum.filter(&is_binary/1)

  # -- rendering --------------------------------------------------------------------

  @impl true
  def render(assigns) do
    entry = assigns.entry
    q = entry.question

    assigns =
      assign(assigns,
        q: q,
        item_id: entry.item.id,
        trait?: trait?(entry)
      )

    ~H"""
    <div id={@id}>
      <ReviewComponents.review_card
        id={"#{@id}-card"}
        kind={if @trait?, do: :trait, else: :question}
        section={@q.section.title}
        holds={@entry.holds}
        affects={@affects}
        heading={@q.question}
        scope={if @trait?, do: nil, else: @q.scope}
        quotes={if @trait?, do: [], else: @quotes}
        known={@q.known}
        notes={@notes}
        item_id={@item_id}
        skip_key={@skip_key}
        on_note="toggle_note"
        note_target={@myself}
        on_read={@document && "reader_open"}
        on_skip="skip"
      >
        <ReviewComponents.review_wcvp_panel
          :if={Answer.wcvp_panel?(@entry) and @host != :failed}
          id={"#{@id}-wcvp"}
          written={@q.written}
          host={if is_map(@host), do: @host}
          line
        />
        <:why :if={!@trait? and @q.sides}>
          <ReviewComponents.review_voices
            id={"#{@id}-sides"}
            checker={@q.sides.checker}
            producer={@q.sides.producer}
            checker_title="Why it was flagged"
            producer_title="Why it was kept"
          />
          <ReviewComponents.review_disclosure
            :if={@q.voices && (@q.voices.checker != [] or @q.voices.producer != [])}
            id={"#{@id}-arguments"}
            summary="The full arguments"
          >
            <ReviewComponents.review_voices checker={@q.voices.checker} producer={@q.voices.producer} />
          </ReviewComponents.review_disclosure>
        </:why>
        <.trait_answers :if={@trait?} ctx={ctx(assigns)} />
        <.answers :if={!@trait?} ctx={ctx(assigns)} />
        <Answer.reject_line
          :if={!@trait?}
          id={@id}
          rejectable={@entry.accept != nil}
          rejected={@entry.rejected}
          stays="the answers accepted together"
          target={@myself}
        />
        <.notice :if={@error} kind={:danger}>{@error}</.notice>
        <:note :if={@noting}>
          <.form
            for={%{}}
            id={"#{@id}-note-form"}
            phx-change="note_draft"
            phx-submit="save_note"
            phx-target={@myself}
            class="flex flex-wrap items-end gap-2"
          >
            <label for={"#{@id}-note"} class="sr-only">Note</label>
            <textarea
              id={"#{@id}-note"}
              name="note"
              rows="2"
              class="gf-textarea min-w-64 flex-1"
              placeholder="A note for the next curator: what you checked, what is still unclear."
            >{@note}</textarea>
            <.button type="submit" variant="secondary">Save note</.button>
          </.form>
        </:note>
      </ReviewComponents.review_card>
    </div>
    """
  end

  # What the answers read of the card: its state, as `Answer` reads it.
  defp ctx(assigns),
    do:
      assigns
      |> Map.take([
        :id,
        :choice,
        :choices,
        :pick,
        :galls,
        :unticked,
        :definitions,
        :source_name,
        :entry,
        :quotes,
        :document,
        :myself,
        :trait,
        :range,
        :show_all,
        :q
      ])

  attr :ctx, :map, required: true

  # The answers of a question that isn't a Trait term's.
  defp answers(assigns) do
    ctx = assigns.ctx
    indexed = Enum.with_index(ctx.choices)
    {galls, rest} = Enum.split_with(indexed, fn {c, _i} -> gall_choice?(c) end)
    candidates? = ctx.q.section.id == :undescribed_galls and galls != []

    first = if(candidates?, do: galls, else: indexed)
    {before, tail} = Enum.split_while(first, fn {c, _i} -> not c.later end)
    {later, then} = Enum.split_while(tail, fn {c, _i} -> c.later end)

    assigns =
      assign(assigns,
        candidates?: candidates?,
        before: before,
        later: later,
        then: then,
        rest: if(candidates?, do: rest, else: []),
        firm?: match?(%{firm: true}, ctx.q.proposal)
      )

    ~H"""
    <p :if={@candidates?} class="text-body text-ink">Is it one of these Galls we already have?</p>
    <.answer :for={{c, i} <- @before} c={c} i={i} firm?={@firm?} ctx={@ctx} />
    <.answer :for={{c, i} <- @later} :if={@ctx.show_all} c={c} i={i} firm?={@firm?} ctx={@ctx} />
    <button
      :if={@later != [] and not @ctx.show_all}
      type="button"
      class="w-fit text-ui text-link hover:underline"
      phx-click="show_all"
      phx-target={@ctx.myself}
    >
      Show the other {length(@later)}
    </button>
    <.answer :for={{c, i} <- @then} c={c} i={i} firm?={@firm?} ctx={@ctx} />
    <p :if={@candidates? and @rest != []} class="text-body text-ink">If not:</p>
    <.answer :for={{c, i} <- @rest} c={c} i={i} firm?={@firm?} ctx={@ctx} />
    """
  end

  attr :c, :any, required: true
  attr :i, :integer, required: true
  attr :firm?, :boolean, required: true
  attr :ctx, :map, required: true

  defp answer(assigns) do
    %{c: c, ctx: ctx} = assigns
    # A rejected suggestion is no longer marked.
    c = if ctx.entry.rejected, do: %{c | proposed: false}, else: c
    assigns = assign(assigns, c: c)
    needs_input? = not is_map(c.decision)

    assigns =
      assign(assigns,
        id: ctx.id,
        myself: ctx.myself,
        needs_input?: needs_input?,
        recommended: c.proposed and assigns.firm?,
        tags: answer_tags(c, assigns.firm?),
        effect: if(needs_input? and ctx.choice == assigns.i, do: Answer.effect(ctx))
      )

    ~H"""
    <ReviewComponents.review_option
      use
      id={"#{@id}-c#{@i}"}
      name={@id}
      value={@i}
      checked={@ctx.choice == @i}
      recommended={@recommended}
      tags={@tags}
      label={@c.label}
      summary={(@c.comparison && @c.comparison[:brief]) || @c.hint}
      tally={@c.tally}
      why={@c.holding && @c.holding.text}
      evidence={@c.evidence}
      open_path={@c.identity && @c.identity.path}
      open_label={open_label(@c.picker)}
      on_pick="use"
      target={@myself}
    >
      <:extra :if={@c.comparison}>
        <ReviewComponents.review_disclosure summary="Compare">
          <ReviewComponents.review_gall_comparison
            id={"#{@id}-compare-#{@i}"}
            comparison={@c.comparison}
          />
        </ReviewComponents.review_disclosure>
      </:extra>
      <:follow :if={@needs_input?}>
        <.keep_galls
          :if={@c.picker == :keep_galls}
          id={"#{@id}-members"}
          members={Map.get(@ctx.entry, :members, [])}
          unticked={@ctx.unticked}
          target={@myself}
          document={@ctx.document}
        />
        <.picker
          :if={@c.picker not in [:keep_galls, :galls]}
          id={"#{@id}-pick-#{@i}"}
          picker={@c.picker}
          pick={@ctx.pick}
          definitions={@ctx.definitions}
          choice={@c}
          entry={@ctx.entry}
          range={@ctx.range}
          target={@myself}
        />
        <div class="flex flex-wrap items-center gap-3">
          <.button
            variant="primary"
            disabled={!match?({true, _}, @effect)}
            phx-click="decide"
            phx-target={@myself}
          >
            Use this
          </.button>
          <span :if={@effect} data-role="effect" class="text-meta text-ink-2">
            {elem(@effect, 1)}
          </span>
        </div>
      </:follow>
    </ReviewComponents.review_option>
    """
  end

  # What an answer's button says when it needs input first: a search, or a
  # choice among values (a generation, a section, a reason…).
  defp open_label(picker) when picker in [:plant, :taxon, :gall, :place], do: "Search…"
  defp open_label({:reading, _}), do: "Search…"
  # A taxon added by hand: its name, rank, parent (and range) filled in.
  defp open_label({:new, _}), do: "Add it…"
  defp open_label(_picker), do: "Choose…"

  defp gall_choice?(%{base: %{"gall_id" => _}}), do: true
  defp gall_choice?(%{decision: %{"gall_id" => _}}), do: true
  defp gall_choice?(_choice), do: false

  # A weak suggestion is a best guess; a candidate's own tags follow.
  defp answer_tags(c, firm?) do
    best = if c.proposed and not firm?, do: [%{text: "Best guess", kind: :best}], else: []
    best ++ List.wrap(c.tags)
  end

  attr :ctx, :map, required: true

  defp trait_answers(assigns) do
    ctx = assigns.ctx
    entry = ctx.entry
    q = entry.question
    trait = q.trait
    n = length(q.galls)

    # A term's answers for all its Galls at once: what it means in every
    # Source (a value, another, several), or not (fits none, kept as text).
    {everywhere, once} =
      if dispute?(entry),
        do: {[], []},
        else:
          ctx.choices
          |> Enum.with_index()
          |> Enum.reject(fn {c, _i} -> c.picker == :galls end)
          |> Enum.split_with(fn {c, _i} -> places?(c) end)

    per_gall = Enum.find(ctx.choices, &(&1.picker == :galls))

    assigns =
      assign(assigns,
        everywhere: everywhere,
        once: once,
        per_gall: per_gall,
        firm?: match?(%{firm: true}, q.proposal),
        id: ctx.id,
        myself: ctx.myself,
        q: q,
        entry: entry,
        quotes: ctx.quotes,
        trait: ctx.trait,
        term: q.written || "",
        trait_name: Answer.humanize(trait),
        # Those the readers chose lead.
        values: &Choices.trait_values(ctx.definitions, trait, first: &1),
        n: n,
        ready?: Enum.all?(q.galls, &answered?(ctx.trait[&1.ref]))
      )

    ~H"""
    <p :if={@everywhere != []} class="text-body text-ink">
      What “{@term}” means, here and in every Source from now on:
    </p>
    <.answer :for={{c, i} <- @everywhere} c={c} i={i} firm?={@firm?} ctx={@ctx} />
    <p :if={@everywhere != [] and @once != []} class="text-body text-ink">Or:</p>
    <.answer :for={{c, i} <- @once} c={c} i={i} firm?={@firm?} ctx={@ctx} />
    <p
      :if={@per_gall}
      data-role="suggested"
      class="flex flex-wrap items-center gap-2 text-body text-ink"
    >
      <span>{@per_gall.label}</span>
      <.chip :if={@per_gall.proposed} variant={:ok} size="sm">Suggested</.chip>
      <span :if={@per_gall.tally} data-role="tally" class="text-meta text-muted">
        {@per_gall.tally}
      </span>
      <span class="text-meta text-ink-2">— choose for each Gall below.</span>
    </p>
    <div
      :for={g <- @q.galls}
      id={"#{@id}-gall-#{g.ref}"}
      data-gall={g.ref}
      class="flex flex-col gap-3 border-t border-line pt-4"
    >
      <% answer = @trait[g.ref] %>
      <p class="text-body font-semibold text-ink">{g.name}</p>
      <ReviewComponents.review_quote
        :for={quote <- List.wrap(@quotes[g.ref])}
        text={quote.text}
        where={quote[:where]}
        excerpt={quote[:excerpt] || []}
        passage={quote[:passage]}
        on_read={quote[:excerpt] && "reader_open"}
        item_id={@entry.item.id}
        ref={quote[:item]}
      />
      <p data-role="pipeline" class="text-body text-ink-2">{g.line}</p>
      <ReviewComponents.review_disclosure :if={g.said != []} summary="What each AI said">
        <p :for={line <- g.said}>{line}</p>
      </ReviewComponents.review_disclosure>
      <div role="radiogroup" aria-label={"#{g.name}: “#{@term}”"} class="grid gap-2">
        <.radio_card
          id={"#{@id}-#{g.ref}-text"}
          name={"#{@id}-#{g.ref}"}
          value="text"
          checked={answer == :text}
          summary="The Gall shows the Source's words. The ID tool can't filter on them."
          phx-click="trait_mode"
          phx-value-ref={g.ref}
          phx-value-mode="text"
          phx-target={@myself}
        >
          <:label>Keep “{@term}” as text</:label>
        </.radio_card>
        <.radio_card
          id={"#{@id}-#{g.ref}-values"}
          name={"#{@id}-#{g.ref}"}
          value="values"
          checked={is_struct(answer, MapSet)}
          summary="Tick every value that fits; most Galls take more than one."
          phx-click="trait_mode"
          phx-value-ref={g.ref}
          phx-value-mode="values"
          phx-target={@myself}
        >
          <:label>Map it to {@trait_name} values</:label>
          <:follow>
            <ReviewComponents.review_value_list
              id={"#{@id}-#{g.ref}-list"}
              type="checkbox"
              compact
              values={@values.(g.suggested)}
              selected={if is_struct(answer, MapSet), do: MapSet.to_list(answer), else: []}
              noted={g.suggested}
              note="suggested"
              on_pick="trait_value"
              params={%{ref: g.ref}}
              target={@myself}
            />
          </:follow>
        </.radio_card>
      </div>
      <button
        :if={@n > 1 and answered?(answer)}
        type="button"
        phx-click="trait_all"
        phx-value-ref={g.ref}
        phx-target={@myself}
        class="w-fit text-meta text-link hover:underline"
      >
        Use this for the other {@n - 1} {if @n == 2, do: "Gall", else: "Galls"}
      </button>
    </div>
    <div class="flex flex-wrap items-center gap-3 border-t border-line pt-4">
      <.button variant="primary" disabled={!@ready?} phx-click="trait_save" phx-target={@myself}>
        Save
      </.button>
      <span :if={!@ready?} class="text-meta text-muted">
        Choose one of the two for each Gall first.
      </span>
    </div>
    """
  end

  # An answer that places the term for every Source.
  defp places?(%{decision: %{"place" => _}}), do: true
  defp places?(%{as: "place"}), do: true
  defp places?(_choice), do: false

  # What the card quotes, placed in the document: a Trait term's by Gall
  # (`ref`), one each; the first place a name we didn't read appears, its
  # passage open, since the name alone says nothing; else the entry's own.
  defp card_quotes(%{item: %{kind: :missed_name}} = entry, %{} = doc) do
    for quote <- Document.placed(doc, entry |> Document.quotes() |> Enum.take(1)),
        do: Map.merge(quote, %{where: nil, open: true})
  end

  defp card_quotes(entry, doc) do
    if trait?(entry) do
      galls = for g <- entry.question.galls, quote <- gall_quote(g, entry), do: {g.ref, quote}
      placed = Document.placed(doc, Enum.map(galls, &elem(&1, 1)))
      galls |> Enum.map(&elem(&1, 0)) |> Enum.zip(placed) |> Map.new()
    else
      Document.placed(doc, entry.quotes)
    end
  end

  # A Gall's quote; a dispute's are the entry's own.
  defp gall_quote(%{quotes: [_ | _] = quotes}, _entry), do: Enum.take(quotes, 1)
  defp gall_quote(_gall, entry), do: Enum.take(entry.quotes, 1)
end
