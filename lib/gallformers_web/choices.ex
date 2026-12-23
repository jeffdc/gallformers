defmodule GallformersWeb.Choices do
  @moduledoc """
  The one place that runs and words a search for a name, for every page that
  picks a taxon, a Gall, a Host or a Fact's place. Each result is a map as a
  `typeahead` takes it, `%{id, name, meta, group}`, grouped by `group`.

  Three places are searched:

    * Gallformers: `hosts/3` (the plants a Gall's Host may be: species and
      below, then genera, subgenera and sections), `plants/2` (species and
      below), `taxa/2` (of any rank and kingdom, or of some), `galls/2`, and
      `places/3`. By accepted name, synonym or common name, from two letters.
      `meta` is the rank and up to three aliases ("species · also Quercus
      borealis"), `id` the record's own;
    * WCVP: `wcvp_plants/2`, its plants of their own, by scientific name;
    * iNaturalist: `inat_taxa/2`.

  The last two are elsewhere: a page reads them in the background
  (`start_async`) and joins their results to ours with `merge/2`. Each gives
  `{:error, :unreachable}` when it can't be searched, never taken for a name
  it hasn't, and `unreachable/1` is the line that says so.

  With `genera:` (those a batch writes in full,
  `Gallformers.Import.Spelling.genera/1`), an abbreviated genus is searched
  as each of them it may stand for: "Q. alba" as "Quercus alba".
  """
  alias Gallformers.Catalog
  alias Gallformers.Import
  alias Gallformers.Import.Spelling
  alias Gallformers.Import.WcvpPlants
  alias Gallformers.Places
  alias Gallformers.Taxa

  @typedoc "A result, as a `typeahead` takes it; WCVP's and iNaturalist's say more (`wcvp_plants/2`, `inat_taxa/2`)."
  @type choice :: %{
          required(:id) => integer() | String.t(),
          required(:name) => String.t(),
          required(:meta) => String.t() | nil,
          required(:group) => String.t() | nil,
          optional(atom()) => term()
        }

  @min_letters 2
  # WCVP and iNaturalist hold far more names than we do.
  @min_letters_elsewhere 3
  @limit 10

  @wcvp "WCVP"
  @inat "On iNaturalist"
  # Where each group goes, ours first.
  @elsewhere [@wcvp, @inat]

  # -- Gallformers -----------------------------------------------------------------

  @doc """
  The Host choices matching `query`, up to `limit` of each group: "Plants",
  then "Genera and sections", or all under `group:`. Options: `:group`,
  `:genera`.
  """
  @spec hosts(String.t(), pos_integer(), keyword()) :: [choice()]
  def hosts(query, limit, opts \\ []) when is_binary(query) do
    query
    |> ours(opts, &Taxa.host_choices(&1, limit))
    |> Enum.sort_by(&(&1.group != :plants))
    |> Enum.map(&ours_choice(&1, opts[:group] || host_group(&1.group)))
  end

  @doc "The plants at species rank or below matching `query`. Options: `:limit` (#{@limit}), `:group`, `:genera`."
  @spec plants(String.t(), keyword()) :: [choice()]
  def plants(query, opts \\ []) when is_binary(query) do
    limit = Keyword.get(opts, :limit, @limit)

    query
    |> ours(opts, &Taxa.search_plants(&1, limit))
    |> Enum.take(limit)
    |> Enum.map(&ours_choice(&1, opts[:group]))
  end

  @doc """
  The taxa matching `query`. Options: `:ranks` (only these), `:kingdom`,
  `:limit` (#{@limit}), `:group`, `:genera`.
  """
  @spec taxa(String.t(), keyword()) :: [choice()]
  def taxa(query, opts \\ []) when is_binary(query) do
    query
    |> ours(opts, &Taxa.search(&1, Keyword.take(opts, [:ranks, :kingdom])))
    |> Enum.take(Keyword.get(opts, :limit, @limit))
    |> Enum.map(&ours_choice(&1, opts[:group]))
  end

  @doc "The Galls matching `query` by name, Inducer or Host, up to `limit`."
  @spec galls(String.t(), pos_integer()) :: [choice()]
  def galls(query, limit) when is_binary(query) do
    query
    |> ours([], &Catalog.search_galls/1)
    |> Enum.take(limit)
    |> Enum.map(&%{id: &1.id, name: &1.name, meta: also(&1.aliases), group: nil})
  end

  @doc """
  The places matching `query` that a Fact of `kind` (`:occurrence`,
  `:range`) may name, up to `limit`, each with the place it is in ("Alberta",
  "Canada").
  """
  @spec places(String.t(), :occurrence | :range, pos_integer()) :: [choice()]
  def places(query, kind, limit) when is_binary(query) do
    for p <- ours(query, [], &Places.search_fact_places(&1, kind, limit)),
        do: %{id: p.id, name: p.name, meta: p.parent_name, group: p.group}
  end

  defp ours(query, opts, search) do
    if long?(query, @min_letters),
      do: query |> written(opts) |> Enum.flat_map(search) |> Enum.uniq_by(& &1.id),
      else: []
  end

  defp ours_choice(hit, group),
    do: %{id: hit.id, name: hit.name, meta: joined([hit.rank, also(hit.aliases)]), group: group}

  defp host_group(:plants), do: "Plants"
  defp host_group(:genera_and_sections), do: "Genera and sections"

  defp also([]), do: nil
  defp also(aliases), do: "also " <> Enum.join(Enum.take(aliases, 3), ", ")

  # -- WCVP ------------------------------------------------------------------------

  @doc """
  WCVP's plants whose name starts with `query`, from three letters: those it
  accepts, hybrids too, and those it leaves unplaced, which say so; never a
  synonym. Each also has its `wcvp_id`; its `meta` is its authors and family.

  Options: `:contains` (from two letters, every word of `query` anywhere in
  the name: "Alnus sinuata" finds *Alnus alnobetula* subsp. *sinuata*),
  `:unless_held` (leaves out the plants Gallformers holds, by their WCVP link
  or accepted name), `:limit` (#{@limit}), `:genera`, and `:wcvp` (the lookup
  module, the configured `:wcvp_lookup` unless given).
  """
  @spec wcvp_plants(String.t(), keyword()) :: {:ok, [choice()]} | {:error, :unreachable}
  def wcvp_plants(query, opts \\ []) when is_binary(query) do
    wcvp = Keyword.get_lazy(opts, :wcvp, &wcvp_lookup/0)
    min = if opts[:contains], do: @min_letters, else: @min_letters_elsewhere

    records =
      if long?(query, min),
        do: query |> written(opts) |> Enum.flat_map(&wcvp_records(wcvp, &1, opts)),
        else: []

    # A search WCVP can't run is empty too.
    if records == [] and long?(query, min) and not wcvp.available?(),
      do: {:error, :unreachable},
      else: {:ok, wcvp_choices(records, opts)}
  end

  # Room for the plants held, which are left out.
  @wcvp_read 50

  defp wcvp_records(wcvp, query, opts) do
    limit = max(Keyword.get(opts, :limit, @limit), @wcvp_read)

    if opts[:contains],
      do: wcvp.search_contains(query, limit: limit),
      else: wcvp.search(query, limit: limit)
  end

  defp wcvp_choices(records, opts) do
    records
    |> Stream.filter(&WcvpPlants.addable?/1)
    |> Stream.reject(&(opts[:unless_held] == true and WcvpPlants.held(&1) != []))
    |> Enum.take(Keyword.get(opts, :limit, @limit))
    |> Enum.map(fn record ->
      unplaced = if WcvpPlants.unplaced?(record), do: "WCVP leaves it unplaced"

      %{
        id: "wcvp:#{record.plant_name_id}",
        wcvp_id: record.plant_name_id,
        name: record.taxon_name,
        meta: joined([record.taxon_authors, record.family, unplaced]),
        group: @wcvp
      }
    end)
  end

  defp wcvp_lookup, do: Application.get_env(:gallformers, :wcvp_lookup, Gallformers.Wcvp.Lookup)

  # -- iNaturalist -----------------------------------------------------------------

  @doc """
  iNaturalist's taxa for `query`: a name, scientific or common, from three
  letters, or an iNaturalist link or number. Each also has its `inat_id`,
  `rank`, `common` name, `observations`, `look: true` (picking it opens it
  beside our tree, `GallformersWeb.Admin.InatTaxonPanel`) and, when it was
  found by another name than its own, that name, `matched`. Options:
  `:genera`.
  """
  @spec inat_taxa(String.t(), keyword()) :: {:ok, [choice()]} | {:error, :unreachable}
  def inat_taxa(query, opts \\ []) when is_binary(query) do
    if inat_query?(query),
      do: query |> written(opts) |> inat_search([]),
      else: {:ok, []}
  end

  defp inat_search([], found), do: {:ok, Enum.uniq_by(found, & &1.id)}

  defp inat_search([query | rest], found) do
    case Import.search_inat_taxa(query) do
      {:ok, taxa} -> inat_search(rest, found ++ Enum.map(taxa, &inat_choice/1))
      {:error, _reason} -> {:error, :unreachable}
    end
  end

  defp inat_choice(taxon) do
    matched = if taxon.matched != taxon.name, do: taxon.matched

    %{
      id: "inat:#{taxon.id}",
      inat_id: taxon.id,
      name: taxon.name,
      rank: taxon.rank,
      common: taxon.common,
      observations: taxon.observations,
      matched: matched,
      meta: joined([taxon.rank, taxon.common, matched && matched_by(matched)]),
      group: @inat,
      look: true
    }
  end

  @doc "How an iNaturalist taxon found by another of its names (`matched`) says so."
  @spec matched_by(String.t()) :: String.t()
  def matched_by(name), do: "matched “#{name}”"

  @doc "Whether iNaturalist is asked for `query`: three letters, or a link or number."
  @spec inat_query?(String.t()) :: boolean()
  def inat_query?(query),
    do: long?(query, @min_letters_elsewhere) or Import.parse_inat_taxon_id(query) != :error

  # -- joining them ----------------------------------------------------------------

  @doc """
  `results` with one place's `found` joined to them, in place of what that
  place gave before: ours first, then WCVP's, then iNaturalist's.
  """
  @spec merge([choice()], [choice()]) :: [choice()]
  def merge(results, []), do: results

  def merge(results, [%{group: group} | _] = found) do
    results
    |> Enum.reject(&(&1.group == group))
    |> Enum.concat(found)
    |> Enum.sort_by(&(Enum.find_index(@elsewhere, fn g -> g == &1.group end) || -1))
  end

  @doc "The line for the places (`:wcvp`, `:inat`) that couldn't be searched, or nil for none."
  @spec unreachable([:wcvp | :inat]) :: String.t() | nil
  def unreachable([]), do: nil

  def unreachable(places) do
    names = for {place, name} <- [wcvp: "WCVP", inat: "iNaturalist"], place in places, do: name
    Enum.join(names, " and ") <> " couldn't be reached."
  end

  # -- the query -------------------------------------------------------------------

  defp long?(query, letters), do: String.length(String.trim(query)) >= letters

  # What is searched: `query`, or it with its abbreviated genus written out.
  defp written(query, opts) do
    query = String.trim(query)

    case Spelling.abbreviated(query, opts[:genera] || []) do
      {[_ | _] = genera, rest} -> Enum.map(genera, &"#{&1} #{rest}")
      _ -> [query]
    end
  end

  defp joined(parts), do: parts |> Enum.reject(&(&1 in [nil, ""])) |> Enum.join(" · ")
end
