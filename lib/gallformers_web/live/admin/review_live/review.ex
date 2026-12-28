defmodule GallformersWeb.Admin.ReviewLive.Review do
  @moduledoc """
  One Source's review (matter `6611`, Task 8): `/admin/review/sources/:id`
  (the Source's packages under review together) and
  `/admin/review/packages/:package_id` (one package: one not matched to a
  Source yet, or one Gallformers note). The Gallformers Source's own page,
  its notes, is `/admin/review/notes` (`GallformersWeb.Admin.ReviewLive.Source`).

  **One at a time** (the default) shows one unit of work
  (`GallformersWeb.Admin.Review.Units`) in a `review_card`: a section's
  suggested answers to accept together, one question
  (`GallformersWeb.Admin.ReviewLive.QuestionCard`), or, once nothing is
  left, what approving will add (the approval's dry run,
  `SourcePage.preview/2`, computed in the background and again after each
  answer or edit, what it showed staying meanwhile), each Fact with its
  edits (`GallformersWeb.Admin.ReviewLive.FactEdits`); once approved, a
  link to the Source's page and its applied Facts. The
  `review_rail` beside it says how far along the review is, moves between
  stages, opens the hedged statements, lists what comes next, and holds
  Approve (`SourcePage.approval/3`) and Deny. After each decision the page
  loads again and moves on; the answer just given says so above the card
  ("Saved: …"), with Undo.

  **Everything** lists every question by section: the open ones first, each
  with its suggestion and Accept, opening onto its card; then the answered
  ones, each opening onto what it was decided as, with Undo (a group of
  disputes all together). An Undo refused says why, with the record to
  change instead.

  A question's "Look at it" on an iNaturalist taxon opens the import
  panel (`GallformersWeb.Admin.InatTaxonPanel`, matter `cb28`) in the
  rail's place; the taxon chosen there answers the question, brought in with
  the decision, and the review moves on as after any answer; a refusal shows
  in the panel, which stays.

  Params: `view=all`, `stage=<step>` (that stage's work first), `hedges`
  (the hedged statements), `facts` (what approving will add).
  """
  use GallformersWeb, :live_view

  alias Gallformers.Import
  alias GallformersWeb.Admin.CountryDrillDown
  alias GallformersWeb.Admin.InatTaxonPanel
  alias GallformersWeb.Admin.PowoDiffReview
  alias GallformersWeb.Admin.Review.Questions
  alias GallformersWeb.Admin.Review.Steps
  alias GallformersWeb.Admin.Review.Units
  alias GallformersWeb.Admin.ReviewLive.Answer
  alias GallformersWeb.Admin.ReviewLive.Document
  alias GallformersWeb.Admin.ReviewLive.FactEdits
  alias GallformersWeb.Admin.ReviewLive.Loader
  alias GallformersWeb.Admin.ReviewLive.QuestionCard
  alias GallformersWeb.Admin.ReviewLive.SourcePage
  alias GallformersWeb.Admin.TaxonomyLive.RangeEditor
  alias GallformersWeb.ReviewComponents

  @deniable [:received, :invalid, :validated, :resolving, :awaiting_review]

  @hedges Steps.get("hedges").sections

  @impl true
  def mount(params, _session, socket) do
    mode = SourcePage.mode(params)

    if notes_source?(mode) do
      {:ok, push_navigate(socket, to: ~p"/admin/review/notes")}
    else
      {:ok,
       socket
       |> assign(
         mode: mode,
         base: SourcePage.base_path(mode),
         keep: [],
         skipped: [],
         unticked: MapSet.new(),
         saved: nil,
         open_row: nil,
         undo_refused: nil,
         open_hedge: nil,
         open_missed: nil,
         deny_form: nil,
         preview: nil,
         updating: false,
         inat: nil,
         range_item: nil
       )
       |> SourcePage.load()
       |> taxonomy_open()
       |> Document.mount()}
    end
  end

  # The Source in Gallformers (once matched), and its taxonomic statements
  # waiting in the taxonomy queue (matter
  # `f923`): they come after approval and hold none.
  defp taxonomy_open(socket) do
    id =
      case socket.assigns.mode do
        {:source, id} -> id
        {:package, _id} -> Enum.find_value(socket.assigns.packages, & &1.package.source_id)
      end

    assign(socket,
      source_id: id,
      taxonomy_open: if(id, do: Import.count_taxonomy_questions(id), else: 0)
    )
  end

  defp notes_source?({:source, id}), do: Loader.notes_page(id) != nil
  defp notes_source?(_mode), do: false

  @impl true
  def handle_params(params, _url, socket) do
    stage = Enum.find(Steps.all(), &(Atom.to_string(&1.id) == params["stage"]))

    {:noreply,
     socket
     |> assign(
       view: if(params["view"] == "all", do: "all", else: "one"),
       stage: stage && stage.id,
       hedges?: Map.has_key?(params, "hedges"),
       missed?: Map.has_key?(params, "missed"),
       facts?: Map.has_key?(params, "facts"),
       inat: nil
     )
     |> preview()}
  end

  # -- events ------------------------------------------------------------------

  @impl true
  def handle_event("view", %{"value" => view}, socket),
    do: {:noreply, push_patch(socket, to: review_path(socket, view: view))}

  def handle_event("stage", %{"id" => id}, socket),
    do:
      {:noreply, socket |> assign(skipped: []) |> push_patch(to: review_path(socket, stage: id))}

  def handle_event("hedges", _params, socket) do
    hedges = if socket.assigns.hedges?, do: nil, else: true
    {:noreply, push_patch(socket, to: review_path(socket, hedges: hedges, missed: nil))}
  end

  # The names we didn't read (`c8c3` item 12), and one of them opened.
  def handle_event("missed", _params, socket) do
    missed = if socket.assigns.missed?, do: nil, else: true

    {:noreply,
     push_patch(socket, to: review_path(socket, missed: missed, hedges: nil, facts: nil))}
  end

  def handle_event("open_missed", %{"id" => id}, socket),
    do: {:noreply, assign(socket, open_missed: String.to_integer(id), inat: nil)}

  # A hedged statement's own question, to add it as a Fact.
  def handle_event("add_hedge", %{"id" => id}, socket),
    do: {:noreply, assign(socket, open_hedge: String.to_integer(id), inat: nil)}

  def handle_event("skip", %{"key" => key}, socket),
    do: {:noreply, assign(socket, skipped: (socket.assigns.skipped -- [key]) ++ [key], inat: nil)}

  # A suggestion taken out of its batch (it comes next on its own), or back in.
  def handle_event("tick", %{"id" => id}, socket) do
    id = String.to_integer(id)
    unticked = socket.assigns.unticked

    unticked =
      if MapSet.member?(unticked, id),
        do: MapSet.delete(unticked, id),
        else: MapSet.put(unticked, id)

    {:noreply, assign(socket, unticked: unticked)}
  end

  # A group of hedged statements left out, each as suggested.
  def handle_event("leave_rest", %{"ids" => ids}, socket) do
    ids = ids |> String.split(",", trim: true) |> Enum.map(&String.to_integer/1)
    accept(socket, Enum.filter(socket.assigns.entries, &(&1.item.id in ids)), &left_text/1)
  end

  def handle_event("accept_batch", %{"ids" => ids}, socket) do
    ids = ids |> String.split(",", trim: true) |> Enum.map(&String.to_integer/1)
    accept(socket, Enum.filter(socket.assigns.entries, &(&1.item.id in ids)))
  end

  # One row's suggestion, accepted from the Everything list.
  def handle_event("accept", %{"id" => id}, socket) do
    id = String.to_integer(id)
    accept(socket, Enum.filter(socket.assigns.entries, &(&1.item.id == id)))
  end

  def handle_event("open_row", %{"id" => id}, socket) do
    id = if is_integer(id), do: id, else: String.to_integer(id)
    open = if socket.assigns.open_row == id, do: nil, else: id
    {:noreply, assign(socket, open_row: open, inat: nil, undo_refused: nil)}
  end

  # An answered question from the Everything list, undone: it opens again.
  def handle_event("undo_row", %{"id" => id}, socket) do
    id = String.to_integer(id)
    %{actor: actor, entries: entries} = socket.assigns
    entry = Enum.find(entries, &(&1.item.id == id))

    # A second press, or another tab's, can name a question undoing replaced.
    case entry &&
           Import.undo_decisions(
             actor,
             entry |> Map.get(:members, [entry]) |> Enum.map(& &1.item)
           ) do
      nil ->
        {:noreply, SourcePage.load(socket)}

      {:ok, _items} ->
        {:noreply,
         socket
         |> assign(saved: nil, open_row: nil, undo_refused: nil)
         |> SourcePage.load()
         |> preview()}

      {:error, reason} ->
        {:noreply, assign(socket, undo_refused: {id, Import.undo_refusal(reason)})}
    end
  end

  # The answer just given, undone: its question opens again.
  def handle_event("undo", _params, socket) do
    %{actor: actor, saved: saved} = socket.assigns

    case saved && Import.undo_decisions(actor, saved.items) do
      {:ok, _items} ->
        {:noreply, socket |> assign(saved: nil) |> SourcePage.load()}

      {:error, reason} ->
        {:noreply, assign(socket, saved: %{saved | refusal: Import.undo_refusal(reason)})}

      nil ->
        {:noreply, socket}
    end
  end

  def handle_event("approve", _params, socket),
    do: {:noreply, socket |> SourcePage.approve() |> SourcePage.load() |> preview()}

  def handle_event("deny_open", _params, socket),
    do: {:noreply, assign(socket, deny_form: deny_form())}

  def handle_event("deny_cancel", _params, socket),
    do: {:noreply, assign(socket, deny_form: nil)}

  def handle_event("deny", %{"deny" => %{"reason" => reason}}, socket) do
    %{actor: actor, packages: packages} = socket.assigns

    result =
      packages
      |> Enum.filter(&deniable?/1)
      |> Enum.reduce_while(:ok, fn p, :ok ->
        case Import.deny_package(actor, p.package, reason) do
          {:ok, _denied} -> {:cont, :ok}
          error -> {:halt, error}
        end
      end)

    case result do
      :ok ->
        {:noreply,
         socket
         |> assign(deny_form: nil)
         |> put_flash(:info, "The Source was denied. Nothing of it is applied.")
         |> SourcePage.load()
         |> preview()}

      {:error, %Ecto.Changeset{errors: errors}} ->
        errors = for {:denied_reason, error} <- errors, do: {:reason, error}
        {:noreply, assign(socket, deny_form: deny_form(reason, errors))}

      {:error, :not_deniable} ->
        {:noreply,
         socket
         |> assign(deny_form: nil)
         |> put_flash(:error, "This can no longer be denied.")
         |> SourcePage.load()}
    end
  end

  def handle_event("reader_" <> _ = event, params, socket),
    do: {:noreply, Document.handle_event(event, params, socket)}

  # The range of a plant added by hand, drawn on the map in its card.
  def handle_event(event, params, socket) when event in ~w(toggle_region toggle_country) do
    if socket.assigns.range_item,
      do: {:noreply, RangeEditor.handle_event(event, params, socket)},
      else: {:noreply, socket}
  end

  @impl true
  # A question's iNaturalist taxon: the import panel opens on it.
  def handle_info({Answer, {:inat_open, item_id, inat_id, matched}}, socket),
    do: {:noreply, assign(socket, inat: %{item_id: item_id, start: {:taxon, inat_id, matched}})}

  def handle_info({InatTaxonPanel, :close}, socket), do: {:noreply, assign(socket, inat: nil)}

  # A Fact edited, or an edit undone: what approving will add changes.
  def handle_info({FactEdits, :edited}, socket), do: {:noreply, preview(socket)}

  # Chosen: its question is answered with it, which brings it in.
  def handle_info({InatTaxonPanel, {:chosen, chosen}}, %{assigns: %{inat: %{}}} = socket) do
    send_update(QuestionCard, id: "q-#{socket.assigns.inat.item_id}", inat_chosen: chosen)
    {:noreply, socket}
  end

  # A second press of Add, once the first has answered the question.
  def handle_info({InatTaxonPanel, {:chosen, _chosen}}, socket), do: {:noreply, socket}

  # A card adding a plant by hand: the map starts empty for it (the page
  # holds one range at a time, the editor's ids being fixed).
  def handle_info({QuestionCard, {:range, item_id}}, socket) do
    socket =
      if Map.has_key?(socket.assigns, :all_places), do: socket, else: RangeEditor.init(socket)

    if socket.assigns.range_item == item_id,
      do: {:noreply, socket},
      else: {:noreply, socket |> RangeEditor.load([]) |> assign(range_item: item_id)}
  end

  # A suggestion rejected or restored: no longer marked, or marked again.
  def handle_info({QuestionCard, {:proposal, _item}}, socket),
    do: {:noreply, socket |> SourcePage.load() |> preview()}

  def handle_info({QuestionCard, {:inat_refused, reason}}, socket) do
    send_update(InatTaxonPanel, id: "inat-taxon", refused: reason)
    {:noreply, socket}
  end

  def handle_info({QuestionCard, {:decided, item}}, socket) do
    entry = Enum.find(socket.assigns.entries, &(&1.item.id == item.id))
    items = if entry, do: decided_items(entry, item), else: [item]

    {:noreply,
     socket
     |> assign(saved: saved(entry, items), inat: nil)
     |> assign(open_row: nil, open_hedge: nil, open_missed: nil, range_item: nil)
     |> SourcePage.load()
     |> preview()}
  end

  # The map's country drill-down, in a card adding a plant by hand.
  def handle_info({module, _} = message, socket)
      when module in [CountryDrillDown, PowoDiffReview] do
    if socket.assigns.range_item,
      do: {:noreply, RangeEditor.handle_info(message, socket)},
      else: {:noreply, socket}
  end

  # The range the card adding a plant by hand draws: the editor's assigns,
  # and its places as `Gallformers.Import.Queue` takes them.
  defp card_range(%{range_item: nil}), do: nil

  defp card_range(assigns) do
    assigns
    |> Map.take(~w(range_taxon_name range_entries all_places place_by_code in_range
                   inherited_range introduced_range range_bounds)a)
    |> Map.merge(%{item_id: assigns.range_item, entries: RangeEditor.entries_for_save(assigns)})
  end

  @impl true
  # Worked out before the Source was approved or denied: nothing is left
  # awaiting review, so there is nothing to show.
  def handle_async(:preview, _result, %{assigns: %{preview: :none}} = socket),
    do: {:noreply, assign(socket, updating: false)}

  def handle_async(:preview, {:ok, {:ok, preview}}, socket),
    do: {:noreply, assign(socket, preview: preview, updating: false)}

  # A package's files couldn't be read, or the task died.
  def handle_async(:preview, _failed, socket),
    do: {:noreply, assign(socket, preview: :failed, updating: false)}

  # The suggested answers of `entries`, each decided as the page shows it
  # (`Answer.settle/3`). A Trait term's suggestion is the readers'
  # majority, worked out for the page (`Questions`), not a proposal the back
  # end stores, so `Import.accept_proposals/2` would take none of them. One
  # refused comes up on its own, as an unticked one does.
  defp accept(socket, entries, text \\ &accepted_text/1) do
    %{actor: actor} = socket.assigns

    {decided, refused} =
      Enum.reduce(entries, {[], []}, fn e, {decided, refused} ->
        case Answer.settle(actor, e, e.question.proposal.decision) do
          {:ok, items} -> {[items | decided], refused}
          {:error, reason} -> {decided, [{e.item, Answer.refusal(reason)} | refused]}
        end
      end)

    socket =
      case refused do
        [] ->
          socket

        [{_item, why} | _] ->
          put_flash(
            socket,
            :error,
            "#{length(refused)} could not be accepted (#{why}). Each comes up on its own."
          )
      end

    items = decided |> Enum.reverse() |> List.flatten()

    saved =
      if items != [] do
        %{text: text.(length(decided)), items: items, refusal: nil}
      end

    unticked = MapSet.union(socket.assigns.unticked, MapSet.new(refused, fn {i, _} -> i.id end))

    # An open card from elsewhere stays open unless its own item was decided.
    open = fn id -> if id && not Enum.any?(items, &(&1.id == id)), do: id end

    {:noreply,
     socket
     |> assign(
       saved: saved,
       unticked: unticked,
       open_row: open.(socket.assigns.open_row),
       open_hedge: open.(socket.assigns.open_hedge),
       open_missed: open.(socket.assigns.open_missed)
     )
     |> SourcePage.load()
     |> preview()}
  end

  defp accepted_text(1), do: "Accepted 1 suggested answer."
  defp accepted_text(n), do: "Accepted #{n} suggested answers."

  defp left_text(1), do: "Left 1 hedged statement out."
  defp left_text(n), do: "Left #{n} hedged statements out."

  # The items a decision settled: a group of identical disputes all at once.
  defp decided_items(%{members: [_ | _] = members}, _item), do: Enum.map(members, & &1.item)
  defp decided_items(_entry, item), do: [item]

  defp saved(nil, items), do: %{text: "Saved.", items: items, refusal: nil}

  defp saved(entry, items),
    do: %{
      text: "Saved: #{entry.question.written || entry.question.question}",
      items: items,
      refusal: nil
    }

  # What approving will add, worked out in the background once the review
  # reaches it (every package awaiting review; none once approved). What
  # it showed stays while it is worked out again, so the page keeps its
  # place.
  defp preview(socket) do
    %{actor: actor} = socket.assigns

    case facts_now?(socket.assigns) && awaiting(socket.assigns) do
      false ->
        socket

      [] ->
        assign(socket, preview: :none, updating: false)

      # A package that came to await review since, past `:none`, which
      # would drop the result.
      awaiting ->
        socket
        |> assign(updating: true)
        |> update(:preview, &if(&1 == :none, do: nil, else: &1))
        |> start_async(:preview, fn -> SourcePage.preview(awaiting, actor) end)
    end
  end

  defp awaiting(assigns),
    do: for(p <- assigns.packages, p.package.status == :awaiting_review, do: p.package)

  # A batch the preview could not apply leaves its Facts out.
  defp incomplete?(preview), do: is_map(preview) and preview.errors != []

  defp facts_now?(%{facts?: true}), do: true

  defp facts_now?(assigns),
    do:
      assigns[:view] == "one" and not assigns[:hedges?] and not assigns[:missed?] and
        units(assigns) == [:facts]

  defp deny_form(reason \\ "", errors \\ []),
    do: to_form(%{"reason" => reason}, as: :deny, errors: errors)

  defp deniable?(%{package: package, batches: batches}),
    do: package.status in @deniable and not Enum.any?(batches, &(&1.status == :applied))

  # The page's URL with `changes` to its params (nil drops one).
  defp review_path(socket, changes) do
    a = socket.assigns

    params =
      [
        view: if(a.view == "all", do: "all"),
        stage: a.stage && Atom.to_string(a.stage),
        hedges: if(a.hedges?, do: true),
        missed: if(a.missed?, do: true),
        facts: if(a.facts?, do: true)
      ]
      |> Keyword.merge(changes)
      |> Keyword.update!(:view, &if(&1 == "one", do: nil, else: &1))
      |> Enum.reject(fn {_key, value} -> value in [nil, false] end)
      |> Enum.map(fn
        {key, true} -> {key, ""}
        pair -> pair
      end)

    if params == [], do: a.base, else: "#{a.base}?#{URI.encode_query(params)}"
  end

  # -- what the page shows ---------------------------------------------------------

  defp units(assigns) do
    Units.units(assigns.entries,
      unticked: assigns.unticked,
      skipped: assigns.skipped,
      stage: assigns.stage
    )
  end

  defp current(assigns) do
    cond do
      assigns.hedges? -> :hedges
      assigns.missed? -> :missed
      assigns.facts? -> :facts
      true -> assigns |> units() |> List.first()
    end
  end

  # The item of the question whose card is on the page, if one is.
  defp shown(%{view: "all", open_row: id}, _current), do: id
  defp shown(assigns, :hedges), do: assigns.open_hedge
  defp shown(assigns, :missed), do: assigns.open_missed
  defp shown(_assigns, {:one, _section, entry}), do: entry.item.id
  defp shown(_assigns, _current), do: nil

  defp hedge_groups(entries) do
    entries
    |> Enum.filter(&(&1.item.status == :open and &1.question.section.id in @hedges))
    |> Enum.group_by(& &1.question.section.title)
    |> Enum.map(fn {title, entries} ->
      {title,
       Enum.map(
         entries,
         &%{
           id: &1.item.id,
           text: &1.question.written || &1.question.question,
           leave: suggestion(&1) != nil
         }
       )}
    end)
  end

  defp batch_rows(entries) do
    for e <- entries,
        do: %{
          id: e.item.id,
          trait: e.question.trait && Answer.humanize(e.question.trait),
          term: e.question.written || e.question.question,
          answer: e.question.proposal.label,
          covers: e.question.covers || 1
        }
  end

  # The stage a section is in, and how many of its questions are left.
  defp stage_of(section, stages) do
    step = Steps.step_of(section.id)
    Enum.find(stages, &(&1.id == step)) || %{title: section.title, left: 0}
  end

  # The Galls (and their Facts) a question settles, from the dry run, when
  # there is one.
  defp affects(preview, item_id) when is_map(preview) do
    for g <- preview.galls,
        facts = waiting_on(g, item_id),
        match?(%{id: ^item_id}, g.question) or facts != [] do
      %{
        name: g.name || "a Gall",
        undescribed: undescribed?(g),
        what:
          if(facts == [],
            do: "the Gall itself",
            else: facts |> Enum.map(&what/1) |> Enum.uniq() |> Enum.join(", ")
          )
      }
    end
  end

  defp affects(_preview, _item_id), do: []

  defp waiting_on(gall, id) do
    for {category, entries} <- gall.facts,
        e <- fact_entries(category, entries),
        match?(%{id: ^id}, e.question),
        do: e
  end

  defp fact_entries(:traits, by_trait), do: Enum.flat_map(by_trait, fn {_t, es} -> es end)
  defp fact_entries(_category, entries), do: entries

  # A coded name: "Antistrophus s-gracile-flower-gall", "Unknown (Cynipidae) q-…".
  defp undescribed?(%{name: name}) when is_binary(name),
    do: String.match?(name, ~r/^(Unknown \([^)]+\)|[A-Z][a-z]+) [a-z]+-/)

  defp undescribed?(_gall), do: false

  defp what(%{category: :hosts}), do: "its Host"
  defp what(%{category: :inducer}), do: "its Inducer"
  defp what(%{category: :traits, value: %{trait: t}}), do: "its #{Answer.humanize(t)}"
  defp what(%{category: :range}), do: "its range"
  defp what(%{category: :aliases}), do: "a common name"
  defp what(%{category: c}), do: "its #{c}"

  defp suggestion(%{question: %{proposal: %{firm: true}}, rejected: false}), do: :suggested
  defp suggestion(%{question: %{proposal: %{}}, rejected: false}), do: :guess
  defp suggestion(_entry), do: nil

  # Every section with a question open or answered, in the units' order:
  # its open questions as the units take them, then its answered ones.
  defp sections(entries) do
    open = open_sections(entries)

    answered =
      entries
      |> Enum.filter(&(&1.item.status == :decided))
      |> Enum.group_by(& &1.question.section.id)

    entries
    |> Units.in_order()
    |> Enum.map(& &1.question.section)
    |> Enum.uniq_by(& &1.id)
    |> Enum.filter(&(Map.has_key?(open, &1.id) or Map.has_key?(answered, &1.id)))
    |> Enum.map(&{&1, Map.get(open, &1.id, []), Map.get(answered, &1.id, [])})
  end

  defp open_sections(entries) do
    entries
    |> Enum.filter(&(&1.item.status == :open and &1.question.section.id not in @hedges))
    |> Units.units()
    |> Enum.flat_map(fn
      {:batch, _section, es} -> es
      {:one, _section, e} -> [e]
      :facts -> []
    end)
    |> Enum.group_by(& &1.question.section.id)
  end

  # -- rendering ----------------------------------------------------------------------

  @impl true
  def render(assigns) do
    units = units(assigns)
    current = current(assigns)

    assigns =
      assign(assigns,
        units: units,
        current: current,
        tally: Units.tally(assigns.entries),
        # Gone with its question, whatever took that off the page. Under
        # another name than `inat`: one changed here isn't tracked.
        panel:
          if(assigns.inat && assigns.inat.item_id == shown(assigns, current), do: assigns.inat),
        stages:
          Units.stages(assigns.entries, if(current in [:hedges, :missed], do: nil, else: current)),
        next: units |> Units.next() |> Enum.map(&Units.label/1)
      )

    ~H"""
    <Layouts.admin flash={@flash} current_user={@current_user}>
      <.page_header>
        <:crumb navigate={~p"/admin/review"}>Sources to review</:crumb>
        <:title>{@name}</:title>
      </.page_header>

      <div
        id="review"
        data-reading={@reader != nil}
        class={[
          "gf-density-reading grid items-start gap-section pb-section lg:grid-cols-12",
          @reader && "lg:mr-reader"
        ]}
      >
        <div class="flex min-w-0 flex-col gap-block lg:col-span-8">
          <.segmented_switch label="View" value={@view} event="view" class="self-start">
            <:option value="one" id="view-one">One at a time</:option>
            <:option value="all" id="view-all">Everything</:option>
          </.segmented_switch>

          <.notice :if={@saved} id="saved" kind={:ok}>
            {@saved.text}
            <:action>
              <.button size="sm" variant="ghost" phx-click="undo">Undo</.button>
            </:action>
          </.notice>
          <.undo_refusal
            :if={@saved && @saved.refusal}
            id="undo-refusal"
            refusal={@saved.refusal}
          />

          <.notice :if={@taxonomy_open > 0} id="taxonomy-questions-open" kind={:info}>
            {@taxonomy_open} taxonomy {if @taxonomy_open == 1, do: "question", else: "questions"} open: this Source's taxonomic statements that are newer than the tree, to accept or decline. They don't hold approval.
            <:action>
              <.link navigate={~p"/admin/review/taxonomy?#{[source: @source_id]}"}>
                Open them
              </.link>
            </:action>
          </.notice>

          <%= if @view == "one" do %>
            <.unit
              current={@current}
              entries={@entries}
              stages={@stages}
              unticked={@unticked}
              preview={@preview}
              actor={@actor}
              definitions={@definitions}
              name={@name}
              documents={@documents}
              open_hedge={@open_hedge}
              open_missed={@open_missed}
              missed={@tally.missed}
              updating={@updating}
              packages={@packages}
              approval={@approval}
              source_id={@source_id}
              range={card_range(assigns)}
            />
          <% else %>
            <.everything
              entries={@entries}
              open_row={@open_row}
              undo_refused={@undo_refused}
              preview={@preview}
              actor={@actor}
              definitions={@definitions}
              name={@name}
              documents={@documents}
              range={card_range(assigns)}
            />
          <% end %>
        </div>

        <.live_component
          :if={@panel}
          module={InatTaxonPanel}
          id="inat-taxon"
          actor={@actor}
          start={@panel.start}
          back
          answering
          class="lg:col-span-4"
        />

        <ReviewComponents.review_rail
          :if={!@panel}
          title={@summary.title}
          source_id={@source_id}
          tally={@tally}
          stages={@stages}
          next={@next}
          approval={@approval}
          on_stage="stage"
          on_hedges="hedges"
          on_missed="missed"
          on_approve="approve"
          on_deny="deny_open"
          class="lg:sticky lg:top-4 lg:col-span-4"
        />
      </div>

      <ReviewComponents.review_reader
        :if={@reader}
        title={@name}
        question={@reader.question}
        blocks={@reader.blocks}
        quotes={@reader.quotes}
        at={@reader.at}
        find={@reader.find}
        on_find="reader_find"
        on_quote="reader_quote"
        on_close="reader_close"
      />

      <.dialog
        :if={@deny_form}
        id="deny-modal"
        title={"Deny #{@summary.title}"}
        show
        on_cancel={JS.push("deny_cancel")}
      >
        <.form for={@deny_form} id="deny-form" phx-submit="deny" class="flex flex-col gap-block">
          <p class="text-meta text-ink-2">
            Nothing of a denied Source is applied. The reason is kept with it.
          </p>
          <.input field={@deny_form[:reason]} type="textarea" label="Reason" required />
        </.form>
        <:actions>
          <.button type="button" phx-click="deny_cancel">Cancel</.button>
          <.button type="submit" form="deny-form" variant="danger">Deny</.button>
        </:actions>
      </.dialog>
    </Layouts.admin>
    """
  end

  attr :current, :any, required: true
  attr :entries, :list, required: true
  attr :stages, :list, required: true
  attr :unticked, :any, required: true
  attr :preview, :any, required: true
  attr :actor, :any, required: true
  attr :definitions, :map, required: true
  attr :name, :string, required: true
  attr :documents, :map, required: true
  attr :open_hedge, :any, default: nil
  attr :open_missed, :any, default: nil
  attr :missed, :integer, default: 0
  attr :range, :map, default: nil, doc: "the range a card adding a plant by hand draws"
  attr :updating, :boolean, default: false, doc: "what approving will add, being worked out again"
  attr :packages, :list, default: []
  attr :approval, :any, default: nil
  attr :source_id, :integer, default: nil

  defp unit(%{current: :hedges} = assigns) do
    assigns =
      assign(assigns,
        groups: hedge_groups(assigns.entries),
        hedge: Enum.find(assigns.entries, &(&1.item.id == assigns.open_hedge))
      )

    ~H"""
    <.live_component
      :if={@hedge}
      module={QuestionCard}
      id={"q-#{@hedge.item.id}"}
      entry={@hedge}
      actor={@actor}
      definitions={@definitions}
      source_name={@name}
      affects={[]}
      skip_key={nil}
      document={Document.for_item(@documents, @hedge.item)}
      range={@range}
    />
    <ReviewComponents.review_card
      id="unit"
      kind={:hedges}
      groups={@groups}
      on_add="add_hedge"
      on_leave="leave_rest"
      on_back="hedges"
    />
    """
  end

  defp unit(%{current: :missed} = assigns) do
    entries =
      Enum.filter(
        assigns.entries,
        &(&1.item.status == :open and &1.question.section.id == :missed_names)
      )

    rows =
      for e <- entries,
          do: %{
            id: e.item.id,
            text: Enum.join(Enum.filter([e.question.written, e.question.context], & &1), " · ")
          }

    open = Enum.find(entries, &(&1.item.id == assigns.open_missed))

    assigns =
      assign(assigns,
        rows: rows,
        open: open,
        section: Questions.section(:missed_names, assigns.name)
      )

    ~H"""
    <.live_component
      :if={@open}
      module={QuestionCard}
      id={"q-#{@open.item.id}"}
      entry={@open}
      actor={@actor}
      definitions={@definitions}
      source_name={@name}
      affects={[]}
      skip_key={nil}
      document={Document.for_item(@documents, @open.item)}
      range={@range}
    />
    <ReviewComponents.review_card
      id="unit"
      kind={:hedges}
      heading={@section.title}
      intro={@section.explanation}
      add_label="Look at it…"
      groups={if @rows == [], do: [], else: [{nil, @rows}]}
      on_add="open_missed"
      on_back="missed"
    />
    """
  end

  defp unit(%{current: :facts} = assigns) do
    ~H"""
    <ReviewComponents.review_card id="unit" kind={:facts} loading={@preview == nil}>
      <:note :if={@missed > 0}>
        <p class="text-body text-ink-2">
          Before you approve:
          <button type="button" phx-click="missed" class="text-link hover:underline">
            {@missed} other {if @missed == 1, do: "name", else: "names"} mentioned in the Source. Look them over
          </button>
        </p>
      </:note>
      <p :if={@preview == :failed} class="text-body text-ink-2">
        What approving will add couldn't be worked out. Reload to try again.
      </p>
      <p :if={@updating and is_map(@preview)} id="facts-updating" class="text-caption text-muted">
        <.loading_spinner size="sm" label="Updating" /> Updating…
      </p>
      <.notice :if={incomplete?(@preview)} id="facts-incomplete" kind={:danger}>
        Part of this Source couldn't be worked out, so this isn't everything approving will add.
      </.notice>
      <.notice :if={@preview == :none} id="facts-applied" kind={:ok}>
        <%= if @approval == :approved and @source_id do %>
          This Source is approved: its Facts in Gallformers are on <.link
            navigate={~p"/admin/sources/#{@source_id}"}
            class="text-link hover:underline"
          >
            the Source's page
          </.link>.
        <% else %>
          Nothing here is awaiting review.
        <% end %>
      </.notice>
      <.live_component
        :if={is_map(@preview)}
        module={FactEdits}
        id="fact-edits"
        preview={@preview}
        packages={for p <- @packages, p.package.status == :awaiting_review, do: p.package}
        actor={@actor}
        definitions={@definitions}
        documents={@documents}
        batch_package={for p <- @packages, b <- p.batches, into: %{}, do: {b.id, p.package.id}}
        empty={if !incomplete?(@preview), do: "Approving adds nothing new."}
      />
    </ReviewComponents.review_card>
    """
  end

  defp unit(%{current: {:batch, section, entries}} = assigns) do
    stage = stage_of(section, assigns.stages)
    assigns = assign(assigns, section: section, rows: batch_rows(entries), stage: stage)

    ~H"""
    <ReviewComponents.review_card
      id="unit"
      kind={:batch}
      section={@section.title}
      stage={@stage.title}
      of={@stage.left}
      rows={@rows}
      unticked={@unticked}
      skip_key={Units.key(@current)}
      on_tick="tick"
      on_accept="accept_batch"
      on_skip="skip"
    />
    """
  end

  defp unit(%{current: {:one, _section, entry}} = assigns) do
    assigns = assign(assigns, entry: entry)

    ~H"""
    <.live_component
      module={QuestionCard}
      id={"q-#{@entry.item.id}"}
      entry={@entry}
      actor={@actor}
      definitions={@definitions}
      source_name={@name}
      affects={affects(@preview, @entry.item.id)}
      skip_key={Units.key(@current)}
      document={Document.for_item(@documents, @entry.item)}
      range={@range}
    />
    """
  end

  defp unit(assigns) do
    ~H"""
    <section id="unit" class="flex flex-col gap-3 rounded-panel border border-line bg-surface p-6">
      <h2 class="font-brand text-section text-ink">Nothing here is awaiting review</h2>
    </section>
    """
  end

  attr :entries, :list, required: true
  attr :open_row, :any, required: true
  attr :undo_refused, :any, default: nil, doc: "`{item_id, refusal}`: an Undo refused, and why"
  attr :preview, :any, required: true
  attr :actor, :any, required: true
  attr :definitions, :map, required: true
  attr :name, :string, required: true
  attr :documents, :map, required: true
  attr :range, :map, default: nil, doc: "the range a card adding a plant by hand draws"

  defp everything(assigns) do
    sections = sections(assigns.entries)

    assigns =
      assign(assigns, sections: sections, done?: Enum.all?(sections, &(elem(&1, 1) == [])))

    ~H"""
    <section id="everything" class="flex flex-col gap-block">
      <p :if={@done?} class="text-body text-ink-2">Nothing left to answer.</p>
      <div
        :for={{section, entries, answered} <- @sections}
        id={"all-#{section.id}"}
        class="flex flex-col"
      >
        <h2 class="border-b border-line pb-1 text-meta font-semibold text-muted">
          {section.title}
          <span :if={entries != []} class="font-normal tabular-nums">{length(entries)}</span>
          <span :if={answered != []} class="font-normal tabular-nums">
            · {length(answered)} answered
          </span>
        </h2>
        <ReviewComponents.review_question_row
          :for={e <- entries}
          id={"row-#{e.item.id}"}
          open={@open_row == e.item.id}
          on_toggle={JS.push("open_row", value: %{id: e.item.id})}
        >
          <:written>{e.question.written || e.question.question}</:written>
          <:answer>
            <span class="flex flex-wrap items-center gap-2">
              <span :if={e.question.proposal} class="text-ink-2">{e.question.proposal.label}</span>
              <.chip :if={suggestion(e) == :suggested} variant={:ok} size="sm">Suggested</.chip>
              <.chip :if={suggestion(e) == :guess} variant={:info} size="sm">Best guess</.chip>
            </span>
          </:answer>
          <:detail>
            <.live_component
              module={QuestionCard}
              id={"q-#{e.item.id}"}
              entry={e}
              actor={@actor}
              definitions={@definitions}
              source_name={@name}
              affects={affects(@preview, e.item.id)}
              skip_key={Units.key({:one, e.question.section, e})}
              document={Document.for_item(@documents, e.item)}
              range={@range}
            />
          </:detail>
          <div :if={suggestion(e) != nil} class="flex justify-end pb-2">
            <.button size="sm" phx-click="accept" phx-value-id={e.item.id}>Accept</.button>
          </div>
        </ReviewComponents.review_question_row>
        <ReviewComponents.review_question_row
          :for={e <- answered}
          id={"row-#{e.item.id}"}
          open={@open_row == e.item.id}
          decided
          on_toggle={JS.push("open_row", value: %{id: e.item.id})}
        >
          <:written>{e.question.written || e.question.question}</:written>
          <:answer>
            <.icon name="ph-check" class="inline size-4" /> {e.decided || "Decided"}
          </:answer>
          <:detail>
            <ReviewComponents.review_decided
              id={"row-#{e.item.id}-decided"}
              text={e.decided || "Decided"}
              by={e.item.decided_by_name}
            >
              <:action>
                <.button
                  id={"row-#{e.item.id}-undo"}
                  size="sm"
                  variant="ghost"
                  phx-click="undo_row"
                  phx-value-id={e.item.id}
                >
                  Undo
                </.button>
              </:action>
            </ReviewComponents.review_decided>
            <.undo_refusal
              :if={match?({id, _} when id == e.item.id, @undo_refused)}
              id={"row-#{e.item.id}-undo-refusal"}
              refusal={elem(@undo_refused, 1)}
            />
          </:detail>
        </ReviewComponents.review_question_row>
      </div>
    </section>
    """
  end

  attr :id, :string, required: true
  attr :refusal, :map, required: true, doc: "`Gallformers.Import.undo_refusal/1`'s"

  # Why an Undo was refused, with the record to change instead.
  defp undo_refusal(assigns) do
    ~H"""
    <.notice id={@id} kind={:warn}>
      {@refusal.text}
      <:action :if={@refusal.link}>
        <.button size="sm" navigate={Answer.record_path(@refusal.link)}>
          {Answer.record_label(@refusal.link)}
        </.button>
      </:action>
    </.notice>
    """
  end
end
