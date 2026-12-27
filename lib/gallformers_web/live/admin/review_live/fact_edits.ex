defmodule GallformersWeb.Admin.ReviewLive.FactEdits do
  @moduledoc """
  What approving will add, on the review's last step
  (`GallformersWeb.Admin.ReviewLive.Review`), each Fact with its edits:
  the counts as filter chips, the taxonomy changes, then the Facts by Gall
  and category (`GallformersWeb.FactsComponents`), each marked new, held,
  in conflict, waiting or dropped.

  Each Fact has a small menu of edits (`Gallformers.Import.edit_fact/5`):
  Drop, Change Host (a plant of any rank, sections too), Change value (one
  or several of its Trait's values), Note. The edit's form opens under its
  Fact (`fact_editor`); each edit made shows under its Fact, with Undo
  (`Gallformers.Import.remove_fact_edit/2`). A saved or undone edit tells
  the page (`{__MODULE__, :edited}`), which works out the preview again.

  Assigns: `preview` (`GallformersWeb.Admin.ReviewLive.SourcePage.preview/2`'s),
  `packages` (those awaiting review, whose edits are undone), `actor`,
  `definitions` (the Traits' values), `documents` (the packages' documents
  by package ID) and `batch_package` (each batch's package ID), for a
  quote's passage on request, and `empty`, said when there are no Facts.
  """
  use GallformersWeb, :live_component

  import GallformersWeb.FactsComponents

  alias Gallformers.Import
  alias GallformersWeb.Admin.ReviewLive.Document
  alias GallformersWeb.Choices

  @results 10
  @statuses ~w(new held conflict waiting dropped)

  @impl true
  def mount(socket) do
    {:ok,
     assign(socket,
       filter: nil,
       editing: nil,
       edit_kind: nil,
       pick: empty_pick(),
       edit_error: nil,
       passages: %{}
     )}
  end

  # -- events ------------------------------------------------------------------------

  @impl true
  def handle_event("filter", %{"status" => status}, socket) do
    filter =
      cond do
        status not in @statuses -> nil
        socket.assigns.filter == String.to_existing_atom(status) -> nil
        true -> String.to_existing_atom(status)
      end

    {:noreply, assign(socket, filter: filter)}
  end

  # The passage around a quote, read from the package's document on request.
  def handle_event("fact_passage", %{"key" => key}, socket) do
    with [batch_id, item] <- String.split(key, "|", parts: 2),
         {batch_id, ""} <- Integer.parse(batch_id),
         package_id when is_integer(package_id) <- socket.assigns.batch_package[batch_id],
         %{} = doc <- socket.assigns.documents[package_id] do
      blocks = Document.passage(doc, %{item: item})
      {:noreply, update(socket, :passages, &Map.put(&1, key, blocks))}
    else
      _ -> {:noreply, socket}
    end
  end

  def handle_event("edit_open", %{"key" => key, "kind" => kind}, socket)
      when kind in ~w(drop host values note) do
    case entry(socket, key) do
      nil ->
        {:noreply, socket}

      entry ->
        pick = %{
          empty_pick()
          | values: current_values(socket, entry),
            note: current_note(entry, kind)
        }

        {:noreply, assign(socket, editing: key, edit_kind: kind, pick: pick, edit_error: nil)}
    end
  end

  def handle_event("edit_cancel", _params, socket), do: {:noreply, close_editor(socket)}

  def handle_event("search_plant", %{"value" => query}, socket) do
    query = String.trim(query)
    results = Choices.hosts(query, @results)
    {:noreply, update(socket, :pick, &%{&1 | query: query, results: results})}
  end

  def handle_event("select_plant", %{"id" => id}, socket) do
    selected = Enum.find(socket.assigns.pick.results, &(to_string(&1.id) == id))

    {:noreply,
     socket
     |> update(:pick, &%{&1 | selected: selected, query: "", results: []})
     |> assign(edit_error: nil)}
  end

  def handle_event("clear_plant", _params, socket),
    do: {:noreply, update(socket, :pick, &%{&1 | selected: nil, query: "", results: []})}

  def handle_event("toggle_value", %{"value" => value}, socket),
    do:
      {:noreply,
       socket |> update(:pick, &toggle_pick_value(&1, value)) |> assign(edit_error: nil)}

  def handle_event("edit_save", params, socket) do
    %{editing: key, edit_kind: kind, pick: pick} = socket.assigns
    note = params |> Map.get("note", "") |> String.trim()
    pick = %{pick | note: note}

    with %{} = entry <- entry(socket, key),
         {:ok, edit} <- edit(kind, pick, note),
         batch = Import.get_batch!(entry.batch_id),
         package = Import.get_package!(batch.package_id),
         {:ok, _stored} <-
           Import.edit_fact(socket.assigns.actor, package, batch, base_ref(entry.ref), edit) do
      send(self(), {__MODULE__, :edited})
      {:noreply, socket |> close_editor() |> put_flash(:info, "Edit saved.")}
    else
      nil ->
        {:noreply, close_editor(socket)}

      {:error, reason} ->
        {:noreply, assign(socket, pick: pick, edit_error: refusal(reason))}
    end
  end

  def handle_event("edit_undo", %{"id" => id}, socket) do
    id = String.to_integer(id)

    edit =
      Enum.find_value(socket.assigns.packages, fn package ->
        Enum.find(Import.list_fact_edits(package), &(&1.id == id))
      end)

    case edit && Import.remove_fact_edit(socket.assigns.actor, edit) do
      {:ok, _removed} ->
        send(self(), {__MODULE__, :edited})
        {:noreply, put_flash(socket, :info, "Edit undone.")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "The edit could not be undone: #{refusal(reason)}")}

      nil ->
        send(self(), {__MODULE__, :edited})
        {:noreply, socket}
    end
  end

  defp close_editor(socket),
    do: assign(socket, editing: nil, edit_kind: nil, pick: empty_pick(), edit_error: nil)

  defp empty_pick, do: %{query: "", results: [], selected: nil, values: [], note: ""}

  # The edit as `Gallformers.Import.edit_fact/5` takes it.
  defp edit(kind, pick, note) do
    edit =
      case kind do
        "drop" -> {:ok, %{"drop" => true}}
        "host" when pick.selected != nil -> {:ok, %{"host_taxon_id" => pick.selected.id}}
        "host" -> {:error, "Pick a plant from the search."}
        "values" when pick.values != [] -> {:ok, %{"values" => pick.values}}
        "values" -> {:error, "Pick one value or more."}
        "note" when note != "" -> {:ok, %{}}
        "note" -> {:error, "Write the note first."}
      end

    with {:ok, edit} <- edit do
      {:ok, if(note != "", do: Map.put(edit, "note", note), else: edit)}
    end
  end

  defp refusal(:not_editable), do: "This Source can no longer be edited here."
  defp refusal(:no_statement), do: "This Fact is no longer in the Source."
  defp refusal(:not_found), do: "The edit is gone."
  defp refusal(reason) when is_binary(reason), do: reason
  defp refusal(%Ecto.Changeset{} = changeset), do: inspect(changeset.errors)
  defp refusal(reason), do: inspect(reason)

  # A Trait entry's ref ("f6+globular") names its statement ("f6").
  defp base_ref(ref), do: ref |> String.split("+") |> hd()

  defp entry(socket, key) do
    preview = socket.assigns.preview
    Enum.find(entries(preview.galls) ++ preview.taxonomy.acts, &(fact_key(&1) == key))
  end

  # The values a Trait statement is written on now: each of its entries'.
  defp current_values(socket, %{kind: :trait, ref: ref, batch_id: batch_id}) do
    base = base_ref(ref)

    for e <- entries(socket.assigns.preview.galls),
        e.batch_id == batch_id,
        is_binary(e.ref),
        base_ref(e.ref) == base,
        v = e.value[:value] || e.value[:suggested],
        is_binary(v),
        uniq: true,
        do: v
  end

  defp current_values(_socket, _entry), do: []

  defp current_note(entry, "note"),
    do: Enum.find_value(entry.edits, "", &(&1.kind == :note && &1.note))

  defp current_note(_entry, _kind), do: ""

  defp editor_title("drop"), do: "Drop this Fact: approving won't write it."
  defp editor_title("host"), do: "Change the Host: the plant this Fact is written on."
  defp editor_title("values"), do: "Change the value: one or several of the Trait's values."
  defp editor_title("note"), do: "A note on this Fact."

  defp save_text("drop"), do: "Drop it"
  defp save_text("note"), do: "Save the note"
  defp save_text(_kind), do: "Save"

  # -- rendering -------------------------------------------------------------------------

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns,
        on_passage:
          if(assigns.documents != %{}, do: JS.push("fact_passage", target: assigns.myself))
      )

    ~H"""
    <div id={@id} class="grid gap-3">
      <.facts_filter
        counts={@preview.counts}
        filter={@filter}
        on_filter={JS.push("filter", target: @myself)}
      />
      <.facts_taxonomy
        taxonomy={@preview.taxonomy}
        editable
        filter={@filter}
        editing={@editing}
        passages={@passages}
        on_passage={@on_passage}
        target={@myself}
      >
        <:editor :let={entry}>
          <.edit_form
            entry={entry}
            kind={@edit_kind}
            pick={@pick}
            error={@edit_error}
            definitions={@definitions}
            target={@myself}
          />
        </:editor>
      </.facts_taxonomy>
      <.facts_view
        id="facts"
        galls={@preview.galls}
        mode={:preview}
        editable
        filter={@filter}
        editing={@editing}
        passages={@passages}
        on_passage={@on_passage}
        target={@myself}
        empty={if @filter, do: "No Facts here.", else: @empty}
      >
        <:editor :let={entry}>
          <.edit_form
            entry={entry}
            kind={@edit_kind}
            pick={@pick}
            error={@edit_error}
            definitions={@definitions}
            target={@myself}
          />
        </:editor>
      </.facts_view>
    </div>
    """
  end

  # The open edit's form, under its Fact.
  attr :entry, :map, required: true
  attr :kind, :string, required: true
  attr :pick, :map, required: true
  attr :error, :string, default: nil
  attr :definitions, :map, required: true
  attr :target, :any, required: true

  defp edit_form(assigns) do
    ~H"""
    <.fact_editor
      id="fact-editor"
      title={editor_title(@kind)}
      on_submit="edit_save"
      target={@target}
      pick={@pick}
      search_label={if @kind == "host", do: "The plant: species and below, genera, sections"}
      search_id="fact-editor-plant"
      search_event="search_plant"
      select_event="select_plant"
      clear_event="clear_plant"
      values={if @kind == "values", do: Choices.trait_values(@definitions, @entry.value.trait)}
      note_label={if @kind == "note", do: "Note", else: "Note (optional)"}
      error={@error}
      save_text={save_text(@kind)}
    />
    """
  end
end
