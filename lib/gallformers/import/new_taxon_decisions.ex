defmodule Gallformers.Import.NewTaxonDecisions do
  @moduledoc """
  A name decided new (`%{"new" => true}`, optionally with `"parent_id"`, a
  taxon ranked above it): its taxon is created when it is decided, as a tree
  edit (`Gallformers.Import.record_taxonomy_edit/2`), so it can be used
  straight away. The decision is stored with it (`"taxon_id"`).

  It goes under the parent chosen, else the one the Source places it under
  when the tree holds that, else unplaced. What the Source itself states
  about it (its name, its placement) is written and accepted when the
  package is approved (`Gallformers.Import.ApplyTaxonomy`): the Source has
  no record to credit before. Until then `Gallformers.Import.Undo` takes
  the taxon back, as denying the package does.

  A name the tree holds already, as an accepted name of that rank in the
  same kingdom, is refused: the taxon held is the answer. A taxon found by
  its name (the replay log's references) must be the only one.

  A Host is not created this way (an `:unresolved_host` comes from WCVP or
  the taxonomy admin), but a Host name that matched ambiguously may be.
  """
  import Ecto.Query, only: [from: 2]

  alias Gallformers.Audit.Actor
  alias Gallformers.Import
  alias Gallformers.Import.BatchStatement
  alias Gallformers.Import.GallDecisions
  alias Gallformers.Import.QueueItem
  alias Gallformers.Import.Spelling
  alias Gallformers.Repo
  alias Gallformers.Taxa
  alias Gallformers.Taxa.Rank

  @kinds [:ambiguous_match, :unresolved_name]

  @doc "Whether `item` asks about a name that may be decided new."
  @spec name?(QueueItem.t()) :: boolean()
  def name?(%QueueItem{kind: kind, statement_ref: "t" <> _}), do: kind in @kinds
  def name?(_item), do: false

  @doc "Whether `decision` created its taxon."
  @spec created?(map()) :: boolean()
  def created?(decision), do: decision["new"] == true and is_integer(decision["taxon_id"])

  # -- validating --------------------------------------------------------------

  @doc """
  Checks the choice of a decision (without its note) on a name `item`:
  `:ok`, `{:error, message}`, or `:other` when it doesn't decide it new.
  With `opts[:create]` false (`carry_out/4`) the tree may hold the name
  already: approving the package then finds it.
  """
  @spec check(QueueItem.t(), map(), keyword()) :: :ok | {:error, String.t()} | :other
  def check(item, choice, opts) do
    case Map.drop(choice, ["parent_id", "taxon_id"]) do
      %{"new" => true} = rest when map_size(rest) == 1 -> check_new(item, choice, opts)
      _ when is_map_key(choice, "parent_id") -> {:error, "parent_id goes only with new"}
      _ -> :other
    end
  end

  # Decided already (a decision replayed): its taxon was created before it.
  defp check_new(_item, %{"taxon_id" => id}, _opts) do
    if is_integer(id) and Taxa.get_taxon(id),
      do: :ok,
      else: {:error, "taxon_id must be the taxon created"}
  end

  defp check_new(item, choice, opts) do
    new = new_taxon(item, choice)

    with :ok <- check_rank(new),
         :ok <- check_parent(new, choice),
         do: if(opts[:create] == false, do: :ok, else: check_unheld(new))
  end

  defp check_rank(%{name: ""}), do: {:error, "the Source gives no name"}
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

  defp check_unheld(%{name: name, rank: rank} = new) do
    found =
      case Taxa.resolve_name(name, rank: rank, kingdom: new.kingdom, sensu: new.sensu) do
        {:ok, taxon} -> [taxon]
        {:ambiguous, taxa} -> taxa
        :none -> []
      end

    case Enum.find(found, &(&1.matched_name.status == :accepted)) do
      nil -> :ok
      held -> {:error, "Gallformers already holds the #{rank} #{held.matched_name.name}: pick it"}
    end
  end

  # -- carrying out ------------------------------------------------------------

  @doc """
  Creates the taxon a valid decision on `item` calls for, inside the
  caller's transaction. Returns the decision to store, with its
  `"taxon_id"`; one that carries it is done already. `opts[:create]` false
  leaves the taxon to be created when the package is approved
  (`Gallformers.Import.decide_queue_item/4`).
  """
  @spec carry_out(Actor.t(), QueueItem.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def carry_out(actor, item, %{"new" => true} = decision, opts) do
    if is_map_key(decision, "taxon_id") or opts[:create] == false do
      {:ok, decision}
    else
      attrs = item |> new_taxon(decision) |> Map.put(:origin, :curated)

      with {:ok, taxon} <- Import.record_taxonomy_edit(actor, {:create_taxon, attrs}),
           do: {:ok, Map.put(decision, "taxon_id", taxon.id)}
    end
  end

  # What the taxon is created with. Its kingdom is its parent's, else that of
  # the nearest taxon the tree holds above it as the Source places it.
  defp new_taxon(%QueueItem{} = item, choice) do
    content = GallDecisions.content(item)
    declared = declared(item, content)
    rank = Rank.parse(declared["rank"])
    line = stated_line(item, content)
    parent = parent(choice, rank, line)

    %{
      name: Spelling.tidy(declared["name_reading"] || declared["name_as_written"] || ""),
      rank: rank,
      sensu: declared["sensu"],
      parent_id: parent && parent.id,
      kingdom: kingdom(declared, parent || Enum.find(line, & &1))
    }
  end

  # The name as its batch declares it, over what the item keeps of it.
  defp declared(%QueueItem{subject: subject, statement_ref: ref}, content) do
    declared = Enum.find(List.wrap(content["taxa"]), %{}, &(&1["ref"] == ref))
    Map.merge(subject, declared)
  end

  defp parent(%{"parent_id" => id}, _rank, _line), do: if(is_integer(id), do: Taxa.get_taxon(id))

  defp parent(_choice, rank, [%{rank: above} = stated | _]) when rank != nil,
    do: if(Rank.below?(rank, above), do: stated)

  defp parent(_choice, _rank, _line), do: nil

  defp kingdom(%{"host" => true}, _above), do: "Plantae"
  defp kingdom(_declared, above), do: above && above.kingdom

  # The taxa the Source places the name under, nearest first: the tree's, or
  # nil for one it doesn't hold.
  defp stated_line(%QueueItem{batch_id: batch_id, statement_ref: ref}, content) do
    parents = placements(content)
    refs = refs_above(ref, parents, [])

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
