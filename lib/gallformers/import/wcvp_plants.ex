defmodule Gallformers.Import.WcvpPlants do
  @moduledoc """
  Which plant a WCVP record is: the record it stands for, whether that one
  can be added to the tree, and the tree's plants for it. The Host
  suggestions (`Gallformers.Import.HostSuggestions`) and the decision on a
  Host (`Gallformers.Import.NameDecisions`) both ask here, so what is
  suggested is what deciding does.

  A record stands for itself when WCVP accepts it, an artificial hybrid
  (accepted in itself) included, or leaves it Unplaced: a Host is always
  placed on a plant, so an Unplaced name is added like any other. Any other
  record (a synonym, an illegitimate name) stands for the one WCVP names as
  accepted for it, when there is one.

  Records are `Gallformers.Wcvp.WcvpName`s from the lookup, read as maps
  (Import's boundary does not reach Gallformers.Wcvp); `wcvp` is the lookup
  module, the configured `:wcvp_lookup` unless given.
  """
  alias Gallformers.Ranges.Wcvp, as: WcvpLinks
  alias Gallformers.Taxa

  @plantae "Plantae"

  @doc """
  The record `record` stands for (see the moduledoc): itself, or the one
  WCVP names for it, without its distribution; `record` too when WCVP names
  none, and nil when it has no such record.
  """
  @spec stands_for(map(), module()) :: map() | nil
  def stands_for(record, wcvp \\ lookup()) do
    if own?(record) or record.accepted_plant_name_id in [nil, ""],
      do: record,
      else: wcvp.get_accepted_name(record.plant_name_id)
  end

  @doc "Whether the tree can take `record` as a plant: it stands for itself, at a rank Gallformers has."
  @spec addable?(map() | nil) :: boolean()
  def addable?(nil), do: false
  def addable?(record), do: own?(record) and WcvpLinks.rank(record) != nil

  @doc "Whether WCVP leaves `record` unplaced."
  @spec unplaced?(map()) :: boolean()
  def unplaced?(record), do: record.taxon_status == "Unplaced"

  @doc """
  The record that WCVP ID `wcvp_id` stands for, read whole (with its
  distribution), or nil when it stands for none that is a plant of its own.
  """
  @spec fetch(term()) :: map() | nil
  def fetch(wcvp_id) when is_binary(wcvp_id) do
    wcvp = lookup()

    with %{} = record <- wcvp.get(wcvp_id),
         %{plant_name_id: id} <- stands_for(record, wcvp),
         %{} = whole <- if(id == wcvp_id, do: record, else: wcvp.get(id)),
         true <- own?(whole) do
      whole
    else
      _ -> nil
    end
  end

  def fetch(_wcvp_id), do: nil

  @doc """
  The tree's plants for `record`, one that stands for itself: those linked
  to it, else those it is the accepted name of, at its rank (a genus record
  is the genus, not a species of its name). Several when they are linked
  alike, or share the name.
  """
  @spec held(map()) :: [integer()]
  def held(record) do
    case WcvpLinks.linked_taxon_ids(record.plant_name_id) do
      [] -> named(record, :accepted)
      ids -> ids
    end
  end

  @doc "The tree's plants linked to `record`, and those it is the accepted name of."
  @spec linked_or_named(map()) :: [integer()]
  def linked_or_named(record),
    do: Enum.uniq(WcvpLinks.linked_taxon_ids(record.plant_name_id) ++ named(record, :accepted))

  @doc "The tree's plants that hold `record`'s name as a synonym, at its rank."
  @spec synonym_of(map()) :: [integer()]
  def synonym_of(record), do: named(record, :synonym)

  defp named(record, status) do
    for taxon <-
          Taxa.holding(record.taxon_name, rank: WcvpLinks.rank(record), kingdom: @plantae),
        taxon.matched_name.status == status,
        do: taxon.id
  end

  defp own?(%{taxon_status: status}) when status in ["Accepted", "Unplaced"], do: true
  defp own?(%{plant_name_id: id, accepted_plant_name_id: id}), do: true
  defp own?(_record), do: false

  defp lookup, do: Application.get_env(:gallformers, :wcvp_lookup, Gallformers.Wcvp.Lookup)
end
