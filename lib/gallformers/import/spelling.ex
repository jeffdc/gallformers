defmodule Gallformers.Import.Spelling do
  @moduledoc """
  A Source's spelling of a scientific name: the genus it abbreviates
  ("Q. lobata") written out, and the spelling recorded as a synonym of the
  taxon it names, once.

  Which genera an abbreviation may stand for is the caller's: the plant's
  own, those a batch writes in full (`genera/1`), or those of them the tree
  holds (`Gallformers.Import.Resolver.genera/2`).
  """
  alias Gallformers.Audit.Actor
  alias Gallformers.Import
  alias Gallformers.Taxa
  alias Gallformers.Taxa.NameNormalizer
  alias Gallformers.Taxa.Taxon

  @provisional ~r/(?:\A|[\s.])(?:spp?|species|undescribed|cf|aff|nr)(?:[\s.\d]|\z)|\?/i
  @abbreviation ~r/\A([A-Z])\.\s*(.+)\z/

  @doc "`name` with single spaces between its words and none around it."
  @spec tidy(String.t()) :: String.t()
  def tidy(name), do: name |> String.split() |> Enum.join(" ")

  @doc """
  Whether `name` settles on no species: one left unnamed ("Cynips sp.",
  "sp. A", "n. sp."), only compared ("cf.", "aff.", "nr.") or doubted ("?").
  """
  @spec provisional?(String.t()) :: boolean()
  def provisional?(name), do: Regex.match?(@provisional, name)

  @doc """
  Of `genera`, those the abbreviated genus of `name` may stand for, with the
  rest of the name; nil for a name whose genus is not abbreviated.
  """
  @spec abbreviated(String.t(), [String.t()]) :: {[String.t()], String.t()} | nil
  def abbreviated(name, genera) do
    case Regex.run(@abbreviation, tidy(name)) do
      [_, initial, rest] -> {Enum.filter(genera, &String.starts_with?(&1, initial)), rest}
      nil -> nil
    end
  end

  @doc """
  `name` with its abbreviated genus written out when exactly one of `genera`
  fits it; else as written (`tidy/1`).
  """
  @spec written_out(String.t(), [String.t()]) :: String.t()
  def written_out(name, genera) do
    case abbreviated(name, genera) do
      {[genus], rest} -> "#{genus} #{rest}"
      _ -> tidy(name)
    end
  end

  @doc """
  The genera `declared` (a batch's taxa, decoded) writes in full, each once,
  capitalised, in the batch's order. A common name gives none.
  """
  @spec genera([map()]) :: [String.t()]
  def genera(declared) do
    for t <- declared,
        is_map(t),
        t["common_name"] != true,
        name = t["name_reading"] || t["name_as_written"],
        is_binary(name),
        [genus | _] <- [String.split(name)],
        String.length(genus) > 1,
        not String.contains?(genus, "."),
        uniq: true,
        do: String.capitalize(genus)
  end

  @doc """
  Whether `taxon` (its names loaded) holds `name`, accepted or a synonym, in
  the sense of `sensu`: nil is the name in no one's particular sense.
  """
  @spec holds?(Taxon.t(), String.t(), String.t() | nil) :: boolean()
  def holds?(taxon, name, sensu \\ nil) do
    normalized = NameNormalizer.normalize(name)
    Enum.any?(taxon.names, &(&1.normalized_name == normalized and &1.sensu == sensu))
  end

  @doc """
  Makes `name` a name of `taxon_id`, in the sense of `opts[:sensu]` when
  given: added as its synonym (with `opts[:authorship]`), and to the replay
  log, unless the taxon already holds it in that sense.
  """
  @spec ensure_synonym(Actor.t(), integer(), String.t(), keyword()) ::
          :ok | {:error, term()}
  def ensure_synonym(actor, taxon_id, name, opts \\ []) do
    if holds?(Taxa.get_taxon!(taxon_id), name, opts[:sensu]) do
      :ok
    else
      with {:ok, _name} <- Import.record_synonym_added(actor, taxon_id, name, opts),
           do: :ok
    end
  end
end
