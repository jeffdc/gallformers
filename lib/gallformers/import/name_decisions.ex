defmodule Gallformers.Import.NameDecisions do
  @moduledoc """
  Decisions on a name a package can't place (`name?/1`): an
  `:unresolved_name`, an `:unresolved_host`, or a name that matched
  ambiguously. Besides leaving it out (`%{"skip" => true}`) or a plain
  `%{"taxon_id" => id}`:

    * `%{"taxon_id" => id, "add_synonym" => true}` — the taxon `id` (a
      plant for a Host), with the Source's spelling added as its synonym, so
      the next Source that spells it so resolves on its own (or, when it
      treats the name as valid, asks about the synonymy instead).
    * `%{"wcvp_id" => id}` (a Host, `host?/1`) — the plant of WCVP record
      `id`: the record it stands for (`Gallformers.Import.WcvpPlants`: itself
      when accepted or left Unplaced, else its accepted record). The plant
      the tree links to that record, or holds by its name at the record's
      rank, when there is one (of several, one must be picked instead);
      else it is added as the taxonomy admin adds one
      (`Gallformers.Import.record_plant_added_from_wcvp/3`: at the
      record's rank, a genus under its WCVP family, a species or below under
      its WCVP genus and family, its native range, its WCVP link). A record
      at a rank Gallformers has none for (WCVP's Subvariety) is refused. The
      Source's spelling is added as its synonym when it differs. The
      decision is stored with the plant it resolved to, `"taxon_id"`.
    * `%{"new" => true}`, optionally with `"parent_id"`, a taxon ranked
      above it, or `"genus" => %{"parent_id" => id}`, its name's genus,
      which the tree doesn't hold, created first under the taxon `id`
      (ranked above a genus) and taken as its parent, and the `"name"` and
      `"rank"` to create it with when not the Source's — its taxon is
      created when it is decided, as a tree edit
      (`Gallformers.Import.record_taxonomy_edit/2`), so it can be used
      straight away. A plant at species rank or below also needs its Host
      range, `"range"` (`t:Gallformers.Import.TaxonomyAdmin.range_entry/0`s),
      and is added as the taxonomy admin adds one
      (`Gallformers.Import.record_taxon_created/4`). The decision is stored
      with the taxon (`"taxon_id"`), without the range, which is the
      plant's.

  ## The Source's spelling

  Its `name_reading`, else `name_as_written`, in the sense the Source gives
  it (`"sensu"`). An abbreviated genus ("Q. obtusiloba") is written out with
  the plant's genus for a Host, which must have that initial unless the
  plant holds the name already. Another name is often a combination under
  another genus ("C. saltatorius", now a Neuroterus): it is written out with
  the one genus of that initial the batch writes in full (of several, the
  taxon's own), else with the taxon's own, and not added when none fits. A
  spelling the taxon already holds is not added again, nor a name that
  settles on no species ("Cynips sp. A", "Cynips cf. alba").

  A Host the Source names only by a common name (`subject["common_name"]`,
  "the black oak") resolves to a plant, its genus, or one of the genus's
  sections (an unnamed oak is usually a section's). Mapped to a species
  (or a rank below), the species takes the Source's words as a synonym, as
  for any name, by `add_synonym`, from WCVP or added by hand; a genus or
  section takes none, `add_synonym` or not: the words name no one plant of
  it.

  ## A name decided new

  It goes under the parent chosen, else the one the Source places it under
  when the tree holds that, else unplaced. What the Source itself states
  about it (its name, its placement) is written and accepted when the
  package is approved (`Gallformers.Import.ApplyTaxonomy`): the Source has
  no record to credit before. Until then `Gallformers.Import.Undo` takes
  the taxon back, as denying the package does.

  A name the tree holds already, as an accepted name of that rank in the
  same kingdom, is refused: the taxon held is the answer. A plant, below
  family, needs a plant above it. A name given, and any plant's, is written in
  full and settles on a species; the Source's spelling is then added as a
  synonym where it differs. A taxon found by
  its name (the replay log's references) must be the only one.

  ## Replay

  What a decision changes is in the replay log before it. Replaying that
  first may resolve the name before its decision replays; the decision is
  then done (`Gallformers.Import.Replay`). Replaying the decision itself
  adds nothing again: the synonym is held, and a decision that brought its
  taxon in names it.
  """
  import Ecto.Query, only: [from: 2]

  alias Gallformers.Audit.Actor
  alias Gallformers.Import
  alias Gallformers.Import.BatchStatement
  alias Gallformers.Import.GallDecisions
  alias Gallformers.Import.QueueItem
  alias Gallformers.Import.Spelling
  alias Gallformers.Import.TaxonomyAdmin
  alias Gallformers.Import.WcvpPlants
  alias Gallformers.Ranges.Wcvp, as: WcvpLinks
  alias Gallformers.Repo
  alias Gallformers.Taxa
  alias Gallformers.Taxa.Rank

  @plantae "Plantae"
  @new_keys ~w(new parent_id genus name rank range taxon_id)
  @kinds [:ambiguous_match, :unresolved_name, :unresolved_host]

  @doc "Whether `item` asks which taxon a name is."
  @spec name?(QueueItem.t()) :: boolean()
  def name?(%QueueItem{kind: kind, statement_ref: "t" <> _}), do: kind in @kinds
  def name?(_item), do: false

  @doc "Whether `item` is about a Host name."
  @spec host?(QueueItem.t()) :: boolean()
  def host?(%QueueItem{kind: :unresolved_host}), do: true

  def host?(%QueueItem{kind: :ambiguous_match, statement_ref: "t" <> _, subject: subject}),
    do: subject["host"] == true

  def host?(_item), do: false

  @doc "Whether `decision` changes the tree: it adds a synonym or a plant, or created its taxon."
  @spec changes_tree?(map()) :: boolean()
  def changes_tree?(decision) do
    decision["add_synonym"] == true or is_binary(decision["wcvp_id"]) or
      (decision["new"] == true and is_integer(decision["taxon_id"]))
  end

  @doc """
  The decision that `item`'s name is the taxon `id`: with the Source's
  spelling as its synonym (a common name's only where `id` is a species),
  unless the item is another kind of question (a name the tree already
  holds as a synonym).
  """
  @spec taxon(QueueItem.t(), integer()) :: map()
  def taxon(item, id) do
    if name?(item),
      do: %{"taxon_id" => id, "add_synonym" => true},
      else: %{"taxon_id" => id}
  end

  # -- validating --------------------------------------------------------------

  @doc """
  Checks the choice of a decision (without its note) on a name `item`:
  `:ok`, `{:error, message}`, or `:other` when it is none of the shapes
  this module adds (the queue checks those). With `opts[:create]` false
  (`carry_out/4`) the tree may hold a name decided new already: approving
  the package then finds it.
  """
  @spec check(QueueItem.t(), map(), keyword()) :: :ok | {:error, String.t()} | :other
  def check(item, %{"new" => _} = choice, opts) do
    if choice["new"] == true and Map.drop(choice, @new_keys) == %{},
      do: check_new(item, choice, opts),
      else: {:error, "new must be true, with only a parent_id or genus, name, rank and range"}
  end

  def check(_item, %{"parent_id" => _}, _opts), do: {:error, "parent_id goes only with new"}

  def check(item, %{"taxon_id" => id, "add_synonym" => add} = choice, _opts)
      when map_size(choice) == 2 do
    cond do
      add != true ->
        {:error, "add_synonym must be true"}

      host?(item) and not plant?(id) ->
        {:error, "taxon_id must be a plant"}

      not taxon?(id) ->
        {:error, "taxon_id must be a taxon"}

      match?({:error, _}, spelling(item, id)) ->
        {:error, elem(spelling(item, id), 1)}

      true ->
        :ok
    end
  end

  def check(item, %{"wcvp_id" => id} = choice, _opts) when map_size(choice) == 1 do
    if host?(item),
      do: id |> WcvpPlants.fetch() |> check_record(),
      else: {:error, "wcvp_id goes only on a Host"}
  end

  def check(item, %{"wcvp_id" => id, "taxon_id" => taxon_id} = choice, _opts)
      when map_size(choice) == 2 do
    if host?(item) and is_binary(id) and plant?(taxon_id),
      do: :ok,
      else: {:error, "wcvp_id must come with the plant it resolved to"}
  end

  def check(_item, choice, _opts) do
    if Map.has_key?(choice, "add_synonym") or Map.has_key?(choice, "wcvp_id"),
      do: {:error, "add_synonym goes with taxon_id; wcvp_id alone"},
      else: :other
  end

  defp check_record(nil),
    do: {:error, "wcvp_id must be a WCVP record accepted, left unplaced, or a synonym of one"}

  defp check_record(record) do
    cond do
      not WcvpPlants.addable?(record) ->
        {:error, "WCVP's rank #{record.taxon_rank} has no rank in Gallformers"}

      match?([_, _ | _], WcvpPlants.held(record)) ->
        {:error, "Gallformers holds several plants named #{record.taxon_name}: pick one"}

      true ->
        :ok
    end
  end

  defp common_name?(%QueueItem{subject: subject}),
    do: is_map(subject) and subject["common_name"] == true

  defp taxon?(id), do: is_integer(id) and Taxa.get_taxon(id) != nil

  # A taxon at species rank or below, which a common name may be a synonym of.
  defp species?(id) do
    with true <- is_integer(id), %{rank: rank} <- Taxa.get_taxon(id) do
      rank in Rank.species_and_below()
    else
      _ -> false
    end
  end

  defp plant?(id), do: is_integer(id) and match?(%{kingdom: @plantae}, Taxa.get_taxon(id))

  # Decided already (a decision replayed): its taxon was created before it.
  defp check_new(_item, %{"taxon_id" => id}, _opts) do
    if is_integer(id) and Taxa.get_taxon(id),
      do: :ok,
      else: {:error, "taxon_id must be the taxon created"}
  end

  defp check_new(item, choice, opts) do
    new = new_taxon(item, choice)

    with :ok <- check_name(item, new, choice),
         :ok <- check_rank(new),
         :ok <- check_genus(new, choice),
         :ok <- check_parent(new, choice) do
      if opts[:create] == false, do: :ok, else: check_created(new, choice)
    end
  end

  defp check_created(new, choice) do
    with :ok <- check_in_full(new, choice),
         :ok <- check_plant_parent(new, choice),
         :ok <- check_unheld(new),
         :ok <- check_genus_unheld(new, choice),
         do: new |> TaxonomyAdmin.range_problem(List.wrap(choice["range"])) |> none()
  end

  defp none(nil), do: :ok
  defp none(problem), do: {:error, problem}

  defp check_name(item, %{name: name}, choice) do
    cond do
      common_name?(item) and not is_map_key(choice, "name") ->
        {:error, "the Source gives only a common name: give the plant's name"}

      name == "" ->
        {:error, "the Source gives no name"}

      true ->
        :ok
    end
  end

  # A name given, or a plant's.
  defp check_in_full(%{name: name, kingdom: kingdom}, choice) do
    cond do
      not is_map_key(choice, "name") and kingdom != @plantae -> :ok
      Spelling.abbreviated(name, []) != nil -> {:error, "write the genus in full"}
      Spelling.provisional?(name) -> {:error, "the name settles on no species"}
      true -> :ok
    end
  end

  defp check_rank(%{rank: nil}), do: {:error, "the name has no rank to create it at"}
  defp check_rank(_new), do: :ok

  defp check_parent(%{rank: rank}, %{"parent_id" => id}) do
    parent = is_integer(id) && Taxa.get_taxon(id)

    cond do
      !parent -> {:error, "parent_id must be a taxon"}
      Rank.below?(rank, parent.rank) -> :ok
      true -> {:error, "parent_id must rank above the new #{rank}"}
    end
  end

  defp check_parent(_new, _choice), do: :ok

  # The name's genus, added too: under a taxon ranked above a genus, for a
  # taxon below one, in place of a parent.
  defp check_genus(_new, %{"genus" => _, "parent_id" => _}),
    do: {:error, "give a parent_id or genus, not both"}

  defp check_genus(%{rank: rank} = new, %{"genus" => genus}) do
    parent = genus_parent(genus)

    cond do
      not (is_map(genus) and Map.keys(genus) == ["parent_id"]) ->
        {:error, "genus must be only its parent_id"}

      not Rank.below?(rank, :genus) or genus_name(new) == nil ->
        {:error, "a genus is added only with a taxon below a genus"}

      !parent ->
        {:error, "the genus's parent_id must be a taxon"}

      not Rank.below?(:genus, parent.rank) ->
        {:error, "the genus's parent_id must rank above a genus"}

      true ->
        :ok
    end
  end

  defp check_genus(_new, _choice), do: :ok

  defp genus_parent(%{"parent_id" => id}) when is_integer(id), do: Taxa.get_taxon(id)
  defp genus_parent(_genus), do: nil

  # The first word of a name of two or more.
  defp genus_name(%{name: name}) do
    case String.split(name) do
      [genus, _ | _] -> genus
      _ -> nil
    end
  end

  # Another taxon may wait unplaced for what the Source says of it. With a
  # genus added, the genus is its parent, and the genus needs a plant above.
  defp check_plant_parent(%{kingdom: @plantae}, %{"genus" => %{"parent_id" => id}}) do
    if plant?(id),
      do: :genus |> TaxonomyAdmin.parent_problem(id) |> none(),
      else: {:error, "the new genus's parent must be a plant"}
  end

  defp check_plant_parent(%{kingdom: @plantae, parent_id: id, rank: rank}, _choice) do
    if is_integer(id) and not plant?(id),
      do: {:error, "the new plant's parent must be a plant"},
      else: rank |> TaxonomyAdmin.parent_problem(id) |> none()
  end

  defp check_plant_parent(_new, _choice), do: :ok

  defp check_genus_unheld(new, %{"genus" => _}) do
    name = genus_name(new)

    case Taxa.holding(name, rank: :genus, kingdom: new.kingdom) do
      [%{matched_name: %{status: :accepted}} | _] ->
        {:error, "Gallformers already holds the genus #{name}: pick it as the parent"}

      _ ->
        :ok
    end
  end

  defp check_genus_unheld(_new, _choice), do: :ok

  defp check_unheld(%{name: name, rank: rank} = new) do
    case Taxa.holding(name, rank: rank, kingdom: new.kingdom, sensu: new.sensu) do
      [%{matched_name: %{status: :accepted} = held} | _] ->
        {:error, "Gallformers already holds the #{rank} #{held.name}: pick it"}

      _ ->
        :ok
    end
  end

  # -- carrying out ------------------------------------------------------------

  @doc """
  Makes the tree edits a valid decision on `item` needs, inside the
  caller's transaction: the synonym, the plant from WCVP, the new taxon.
  Returns the decision to store, with the taxon it brought in; one that
  carries it is done already. `opts[:create]` false leaves a new taxon to
  be created when the package is approved
  (`Gallformers.Import.decide_queue_item/4`).
  """
  @spec carry_out(Actor.t(), QueueItem.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def carry_out(actor, item, %{"new" => true} = decision, opts) do
    if is_map_key(decision, "taxon_id") or opts[:create] == false do
      {:ok, decision}
    else
      {range, decision} = Map.pop(decision, "range", [])
      new = new_taxon(item, decision)

      with {:ok, new} <- with_genus(actor, new, decision),
           {:ok, taxon} <- create(actor, new, range),
           :ok <- spelled(actor, item, taxon, new, decision),
           do: {:ok, Map.put(decision, "taxon_id", taxon.id)}
    end
  end

  def carry_out(actor, item, %{"add_synonym" => true, "taxon_id" => id} = decision, _opts) do
    with :ok <- ensure_synonym(actor, item, id), do: {:ok, decision}
  end

  def carry_out(actor, item, %{"wcvp_id" => wcvp_id} = decision, _opts) do
    with {:ok, plant_id} <- wcvp_plant(actor, wcvp_id, decision["taxon_id"]),
         :ok <- ensure_synonym(actor, item, plant_id) do
      {:ok, Map.put(decision, "taxon_id", plant_id)}
    end
  end

  def carry_out(_actor, _item, decision, _opts), do: {:ok, decision}

  # The name's genus, created first and placed, then the taxon's parent.
  defp with_genus(actor, new, %{"genus" => %{"parent_id" => parent_id}}) do
    genus = %{
      name: genus_name(new),
      rank: :genus,
      sensu: nil,
      parent_id: parent_id,
      kingdom: new.kingdom
    }

    with {:ok, taxon} <- create(actor, genus, []), do: {:ok, %{new | parent_id: taxon.id}}
  end

  defp with_genus(_actor, new, _decision), do: {:ok, new}

  # Plant data is editorial, a plant's range with it.
  defp create(actor, %{kingdom: @plantae} = new, range),
    do: Import.record_taxon_created(actor, new, [], range)

  defp create(actor, new, _range),
    do: Import.record_taxonomy_edit(actor, {:create_taxon, Map.put(new, :origin, :curated)})

  # Created under another name than the Source's, or a plant's, which has no
  # sensu of its own: the Source's spelling is its synonym, unless its
  # abbreviated genus is another.
  defp spelled(actor, item, taxon, new, decision) do
    if (new.kingdom == @plantae or is_map_key(decision, "name")) and
         not match?({:error, _}, spelling(item, taxon.id)),
       do: ensure_synonym(actor, item, taxon.id),
       else: :ok
  end

  # A common name ("the black oak") is a synonym only of a species.
  defp ensure_synonym(actor, item, taxon_id) do
    if common_name?(item) and not species?(taxon_id),
      do: :ok,
      else: add_spelling(actor, item, taxon_id)
  end

  defp add_spelling(actor, item, taxon_id) do
    case spelling(item, taxon_id) do
      {:ok, name} ->
        Spelling.ensure_synonym(actor, taxon_id, name, sensu: item.subject["sensu"])

      :none ->
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # The Source's spelling, its abbreviated genus written out (see the
  # moduledoc), or `:none` when there is nothing to add.
  defp spelling(%QueueItem{subject: subject} = item, taxon_id) do
    name = Spelling.tidy(subject["name_reading"] || subject["name_as_written"] || "")

    cond do
      name == "" -> {:error, "the Source gives no name"}
      Spelling.provisional?(name) -> :none
      Spelling.abbreviated(name, []) == nil -> {:ok, name}
      true -> written_out(item, name, Taxa.get_taxon!(taxon_id))
    end
  end

  defp written_out(item, name, taxon) do
    {own, _rest} = Spelling.abbreviated(name, own_genus(taxon))
    batch = item |> GallDecisions.content() |> Map.get("taxa") |> List.wrap() |> Spelling.genera()
    {fitting, _rest} = Spelling.abbreviated(name, batch)

    case {host?(item), own, fitting} do
      {true, [_], _} ->
        {:ok, Spelling.written_out(name, own)}

      {true, [], _} ->
        # A plant since moved to another genus may hold the name already.
        if Enum.any?(taxon.names, &GallDecisions.same_name?(name, &1.name)),
          do: :none,
          else: {:error, "the Source's abbreviated genus is not the plant's"}

      {false, [_], []} ->
        {:ok, Spelling.written_out(name, own)}

      {false, _, [_]} ->
        {:ok, Spelling.written_out(name, fitting)}

      {false, [genus], _} ->
        if genus in fitting, do: {:ok, Spelling.written_out(name, own)}, else: :none

      {false, [], _} ->
        :none
    end
  end

  # The genus in the taxon's name; none for a taxon above genus.
  defp own_genus(%{rank: rank} = taxon) do
    if rank == :genus or Rank.below?(rank, :genus),
      do: taxon |> Taxa.accepted_name() |> String.split() |> Enum.take(1),
      else: []
  end

  # -- a plant from WCVP --------------------------------------------------------

  defp wcvp_plant(_actor, _wcvp_id, plant_id) when is_integer(plant_id), do: {:ok, plant_id}

  defp wcvp_plant(actor, wcvp_id, nil) do
    case WcvpPlants.fetch(wcvp_id) do
      nil -> {:error, {:no_accepted_wcvp_record, wcvp_id}}
      record -> record |> WcvpPlants.held() |> plant_or_add(actor, record)
    end
  end

  defp plant_or_add([id | _], _actor, _record), do: {:ok, id}

  defp plant_or_add([], actor, record) do
    {entries, _native, _introduced} = WcvpLinks.range_entries(record)
    native = Enum.filter(entries, &(elem(&1, 2) == "native"))

    with {:ok, plant} <- Import.record_plant_added_from_wcvp(actor, record, native),
         do: {:ok, plant.id}
  end

  @doc """
  The tree's plants for the record WCVP record `wcvp_id` stands for: those
  linked to it, and those holding its name at its rank. None when it stands
  for none (or cannot be read).
  """
  @spec plant_ids(String.t()) :: [integer()]
  def plant_ids(wcvp_id) do
    case WcvpPlants.fetch(wcvp_id) do
      nil -> []
      record -> WcvpPlants.linked_or_named(record)
    end
  end

  # -- a new taxon -------------------------------------------------------------

  # What the taxon is created with. Its kingdom is its parent's, else that of
  # the nearest taxon the tree holds above it as the Source places it.
  defp new_taxon(%QueueItem{} = item, choice) do
    content = GallDecisions.content(item)
    declared = declared(item, content)
    rank = Rank.parse(choice["rank"] || declared["rank"])
    line = stated_line(item, content)
    parent = parent(choice, rank, line)
    above = parent || genus_parent(choice["genus"]) || Enum.find(line, & &1)

    kingdom = if host?(item), do: @plantae, else: kingdom(declared, above)

    %{
      name: Spelling.tidy(choice["name"] || written(declared)),
      rank: rank,
      sensu: sensu(choice, kingdom, declared),
      parent_id: parent && parent.id,
      kingdom: kingdom
    }
  end

  defp written(declared), do: declared["name_reading"] || declared["name_as_written"] || ""

  # The Source's sense is of its own spelling, and a plant has none.
  defp sensu(%{"name" => _}, _kingdom, _declared), do: nil
  defp sensu(_choice, @plantae, _declared), do: nil
  defp sensu(_choice, _kingdom, declared), do: declared["sensu"]

  # The name as its batch declares it, over what the item keeps of it.
  defp declared(%QueueItem{subject: subject, statement_ref: ref}, content) do
    declared = Enum.find(List.wrap(content["taxa"]), %{}, &(&1["ref"] == ref))
    Map.merge(subject, declared)
  end

  defp parent(%{"parent_id" => id}, _rank, _line), do: if(is_integer(id), do: Taxa.get_taxon(id))
  defp parent(%{"genus" => _}, _rank, _line), do: nil

  defp parent(_choice, rank, [%{rank: above} = stated | _]) when rank != nil,
    do: if(Rank.below?(rank, above), do: stated)

  defp parent(_choice, _rank, _line), do: nil

  defp kingdom(%{"host" => true}, _above), do: "Plantae"
  defp kingdom(_declared, above), do: above && above.kingdom

  # The taxa the Source places the name under, nearest first: the tree's, or
  # nil for one it doesn't hold.
  defp stated_line(%QueueItem{batch_id: batch_id, statement_ref: ref}, content) do
    parents = placements(content)
    refs = refs_above(ref, parents)

    held =
      if refs == [],
        do: %{},
        else:
          from(s in BatchStatement,
            where:
              s.batch_id == ^batch_id and s.kind == :taxon and s.ref in ^refs and
                s.resolution in [:resolved, :new] and not is_nil(s.taxon_id),
            select: {s.ref, s.taxon_id}
          )
          |> Repo.all()
          |> Map.new()

    for ref <- refs, do: held[ref] && Taxa.get_taxon(held[ref])
  end

  @doc "The refs above `ref` in `parents` (`placements/1`), nearest first."
  @spec refs_above(String.t(), %{String.t() => String.t()}) :: [String.t()]
  def refs_above(ref, parents), do: refs_above(ref, parents, [])

  defp refs_above(ref, parents, above) do
    case parents[ref] do
      nil ->
        Enum.reverse(above)

      parent ->
        if parent in above,
          do: Enum.reverse(above),
          else: refs_above(parent, parents, [parent | above])
    end
  end

  @doc "The parent each taxon's confirmed placement act in batch `content` names, by ref."
  @spec placements(map()) :: %{String.t() => String.t()}
  def placements(content) do
    for %{"kind" => "placement", "stance" => "confirm"} = act <- List.wrap(content["acts"]),
        reduce: %{},
        do: (acc -> Map.put_new(acc, act["taxon"], act["parent"]))
  end
end
