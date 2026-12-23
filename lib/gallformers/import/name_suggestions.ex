defmodule Gallformers.Import.NameSuggestions do
  @moduledoc """
  Taxa to suggest for a name that resolves to nothing (queue triage rule
  G): before a name is called new, or left unresolved, the tree is asked
  for it in other spellings. A hit is a proposal for a curator, never a
  resolution: fuzzy matching may only suggest, since resolving on it joined
  different species. Without it, an old Source's name the tree holds in another genus or spelling
  would be created again as a new taxon.

  Tried in order, stopping at the first that finds anything:

    1. For a 19th-century oak-gall name ("C. q. aciculata", "Cynips q.
       nigræ"): "Cynips X" and "Cynips quercus X" (method `"cynips_name"`),
       then the fused epithet *quercusX* in another ending, in any genus
       (`"spelling_variant"`).
    2. Otherwise the name with its last epithet in another ending or
       spelling (`Gallformers.Import.NameVariants`), in the genus as
       written or, for "D. vesicula", each genus of that initial the batch
       or document names (`"spelling_variant"`).
    3. The epithet alone, in any spelling, within the family of the genus
       as written ("ANDRICUS DASYDACTYLI" is *Heteroecus dasydactyli*,
       method `"epithet_in_family"`). A genus the tree does not hold takes
       its family from the tree's other names in it (`genus_families/2`);
       with no family, this step is skipped.

  With no family held for the genus and nothing found, the epithet alone, in
  any spelling, is looked for across the kingdom (`guesses/2`): "Besbicus
  mirabilis" is *Cynips mirabilis*. An epithet is used all over a kingdom, so
  those are only guesses: the name stays new, or unresolved.

  Also the family checks for rules C and H (`same_family?/2`).
  """

  alias Gallformers.Import.NameVariants
  alias Gallformers.Import.Spelling
  alias Gallformers.Taxa
  alias Gallformers.Taxa.NameNormalizer
  alias Gallformers.Taxa.Rank
  alias Gallformers.Taxa.Taxon

  @typedoc "Suggested taxa: how they were found, the names that found them, the family searched."
  @type suggestion :: %{
          method: String.t(),
          tried: [String.t()],
          taxa: [Taxon.t()],
          families: [String.t()]
        }

  @typedoc "Taxa a name may be, the likeliest first; `best` is the one ahead of the others, if one is."
  @type guess :: %{taxa: [Taxon.t()], best: Taxon.t() | nil}

  @plantae "Plantae"
  # What goes before a surname names no author.
  @particles ~w(van von der den del dos)

  @fused ~r/\A(?:\S+\s+(?:q\.|quercus[-\s]?)|[A-Z]\.\s*Q\.)\s*([a-z][a-z-]+)\z/i

  @doc """
  The taxa to suggest for declared taxon `t`, or nil. `context` is the
  resolver's (`Gallformers.Import.Resolver.context/2`, for the genera an
  abbreviation expands to), `opts` the resolution options
  (`Gallformers.Taxa.resolve_name/2`).
  """
  @spec suggest(map(), map(), keyword()) :: suggestion() | nil
  def suggest(t, context, opts) do
    [t["name_reading"], t["name_as_written"]]
    |> Enum.filter(&is_binary/1)
    |> Enum.map(&clean/1)
    |> Enum.uniq()
    |> Enum.find_value(fn name ->
      name |> stages(context) |> Enum.find_value(&run(&1, opts))
    end)
  end

  defp clean(name), do: name |> NameVariants.spell_ligatures() |> String.split() |> Enum.join(" ")

  # The steps for `name`, as {method, how, names}.
  defp stages(name, context) do
    cond do
      match = Regex.run(@fused, name) ->
        x = match |> List.last() |> String.downcase() |> String.replace("-", "")
        xs = [x | NameVariants.variants(x)]

        [
          {"cynips_name", :names,
           for(v <- xs, n <- ["Cynips #{v}", "Cynips quercus #{v}"], do: n)},
          {"spelling_variant", :epithets, for(v <- tl(xs), do: "quercus" <> v)},
          {"epithet_in_family", {:family, ["Cynips"]}, xs}
        ]

      match = Spelling.abbreviated(name, context.genera) ->
        {genera, rest} = match
        variant_stages(genera, String.split(rest))

      true ->
        case String.split(name) do
          [genus | [_ | _] = rest] -> variant_stages([genus], rest)
          _ -> []
        end
    end
  end

  # The name in `genera` with `rest` its words after the genus: the last
  # word's variants; for a binomial, the epithet within the family too.
  defp variant_stages([], _rest), do: []

  defp variant_stages(genera, rest) do
    {init, [last]} = Enum.split(rest, -1)
    epithet = NameNormalizer.normalize(last)
    variants = NameVariants.variants(epithet)
    prefixes = for g <- genera, do: Enum.join([g | init], " ")

    [{"spelling_variant", :names, for(p <- prefixes, v <- variants, do: "#{p} #{v}")}] ++
      if(init == [],
        do: [{"epithet_in_family", {:family, genera}, [epithet | variants]}],
        else: []
      )
  end

  defp run({_method, _how, []}, _opts), do: nil

  defp run({method, :names, names}, opts),
    do: found(method, names, &Taxa.holding(&1, opts), [])

  defp run({method, :epithets, epithets}, opts) do
    opts = Keyword.delete(opts, :rank)
    found(method, epithets, &taxa(Taxa.resolve_epithet(&1, opts)), [])
  end

  defp run({method, {:family, genera}, epithets}, opts) do
    families = genus_families(genera, opts[:kingdom])

    if map_size(families) > 0,
      do: found(method, epithets, &in_family(&1, families, opts), Map.values(families))
  end

  defp in_family(epithet, families, opts) do
    epithet |> Taxa.resolve_epithet(opts) |> taxa() |> Enum.filter(&in_families?(&1, families))
  end

  # The taxa each of `names` finds (`lookup`), as a suggestion, or nil.
  defp found(method, names, lookup, families) do
    hits = for name <- names, taxa = lookup.(name), taxa != [], do: {name, taxa}

    case hits do
      [] ->
        nil

      hits ->
        %{
          method: method,
          tried: Enum.map(hits, &elem(&1, 0)),
          taxa: hits |> Enum.flat_map(&elem(&1, 1)) |> Enum.uniq_by(& &1.id),
          families: families
        }
    end
  end

  defp taxa({:ok, taxon}), do: [taxon]
  defp taxa({:ambiguous, taxa}), do: taxa
  defp taxa(:none), do: []

  # -- guesses across the kingdom ----------------------------------------------

  @doc """
  For each of `names` (declared taxa, none a Host) that is a binomial whose
  genus the tree gives no family, by ref, the taxa of its kingdom with its
  epithet in any spelling; none for a name without any.

  The kingdom is the genus's own, else that of the nearest taxon held above
  it in the Source's placements, else any but plants. Those in the families
  of the genera `context` has come first, then those with the authorship the
  Source gives, then the epithet as written.
  """
  @spec guesses([map()], map()) :: %{String.t() => guess()}
  def guesses(names, context) do
    found = for t <- names, taxa = across_kingdom(t, context), taxa != [], do: {t, taxa}
    families = if found == [], do: %{}, else: genus_families(context.genera, nil)

    for {t, taxa} <- found, into: %{} do
      rank = &likelihood(&1, epithet(t), context.authorships[name_key(t)], families)
      {t["ref"], guess(taxa, rank)}
    end
  end

  @doc "The normalized name of declared taxon `t`: the resolver's context has what the Source says of it by this."
  @spec name_key(map()) :: String.t()
  def name_key(t), do: t |> name() |> NameNormalizer.normalize()

  defp name(t), do: t["name_reading"] || t["name_as_written"] || ""
  defp epithet(t), do: t |> name() |> clean() |> NameVariants.epithet()

  defp across_kingdom(t, context) do
    with {[_ | _] = genera, epithet} <- binomial(clean(name(t)), context),
         true <- genus_families(genera, nil) == %{} do
      kingdom = kingdom([name_key(t) | genera], genera, context.above)
      opts = [rank: t["rank"], sensu: t["sensu"], kingdom: kingdom]
      epithet = NameNormalizer.normalize(epithet)

      [epithet | NameVariants.variants(epithet)]
      |> Enum.flat_map(&taxa(Taxa.resolve_epithet(&1, opts)))
      |> Enum.uniq_by(& &1.id)
      |> Enum.reject(&(kingdom == nil and &1.kingdom == @plantae))
    else
      _ -> []
    end
  end

  defp binomial(name, context) do
    if not Regex.match?(@fused, name) and not Spelling.provisional?(name) do
      case Spelling.abbreviated(name, context.genera) || words(name) do
        {genera, rest} -> if(length(String.split(rest)) == 1, do: {genera, rest})
        [genus, epithet] -> {[genus], epithet}
        _ -> nil
      end
    end
  end

  # Normalized, so without a subgenus.
  defp words(name), do: name |> NameNormalizer.normalize() |> String.split()

  # The kingdom of the genus, or of the nearest taxon the tree holds above
  # the name or its genus in the Source's placements.
  defp kingdom(names, genera, above) do
    above = Enum.flat_map(names, &Map.get(above, NameNormalizer.normalize(&1), []))

    Enum.find_value(genera ++ above, fn name ->
      with %Taxon{kingdom: kingdom} <- Taxa.holder(name), do: kingdom
    end)
  end

  defp guess(taxa, rank) do
    case Enum.sort_by(taxa, &{rank.(&1), &1.id}) do
      [first, second | _] = taxa ->
        %{taxa: taxa, best: if(rank.(first) < rank.(second), do: first)}

      [only] ->
        %{taxa: [only], best: only}
    end
  end

  # Less is likelier.
  defp likelihood(%{matched_name: matched} = taxon, epithet, authorship, families) do
    {not in_families?(taxon, families), not same_author?(matched.authorship, authorship),
     NameVariants.epithet(matched.name) != epithet}
  end

  # Whether two authorships name an author in common, and no other year:
  # "(Kinsey) Weld, 1952" and "Weld".
  defp same_author?(a, b) when is_binary(a) and is_binary(b) do
    [{names_a, years_a}, {names_b, years_b}] = Enum.map([a, b], &author_words/1)

    not MapSet.disjoint?(names_a, names_b) and
      (years_a == [] or years_b == [] or Enum.any?(years_a, &(&1 in years_b)))
  end

  defp same_author?(_a, _b), do: false

  defp author_words(authorship) do
    {years, names} =
      authorship
      |> NameNormalizer.normalize_authorship()
      |> String.split(~r/[()\s]+/, trim: true)
      |> Enum.split_with(&(&1 =~ ~r/\A\d{4}\z/))

    # Nor do initials, "in", "et" and "al".
    {for(n <- names, String.length(n) > 2, n not in @particles, into: MapSet.new(), do: n), years}
  end

  defp in_families?(%Taxon{id: id}, families) do
    id |> family_ids() |> Enum.any?(&Map.has_key?(families, &1))
  end

  defp family_ids(id) do
    for %{rank: :family, taxon_id: family} <- Map.get(Taxa.lineages([id]), id, []), do: family
  end

  # -- families ----------------------------------------------------------------

  @doc """
  Whether the genus of a synonym (`genus`, a name) is in the family of
  `taxon` (rules C and H: a synonymy across families, such as a cynipid
  name held for a eulophid, is not trusted). False when either family is
  unknown, or when the genus's names point to more than one family.
  """
  @spec same_family?(String.t(), Taxon.t()) :: boolean()
  def same_family?(genus, %Taxon{} = taxon) do
    taxon_families = MapSet.new(family_ids(taxon.id))
    genus_families = genus |> List.wrap() |> genus_families(taxon.kingdom, taxon.id) |> Map.keys()

    MapSet.size(taxon_families) > 0 and genus_families != [] and
      Enum.all?(genus_families, &MapSet.member?(taxon_families, &1))
  end

  @doc """
  The families of `genera` (names), family ID to name: of each genus the
  tree holds (through its accepted name or a synonym), or, for a genus it
  does not hold, of the tree's taxa with a name in that genus (other than
  `exclude`, a taxon ID).
  """
  @spec genus_families([String.t()], String.t() | nil, integer() | nil) :: %{
          integer() => String.t()
        }
  def genus_families(genera, kingdom, exclude \\ nil) do
    ids = Enum.flat_map(genera, &genus_member_ids(&1, kingdom, exclude))

    for {_id, lineage} <- Taxa.lineages(ids),
        %{rank: :family, taxon_id: family, name: name} <- lineage,
        into: %{},
        do: {family, name}
  end

  defp genus_member_ids(genus, kingdom, exclude) do
    case Taxa.holding(genus, rank: :genus, kingdom: kingdom) do
      [] -> named_in(genus, kingdom, exclude)
      taxa -> Enum.map(taxa, & &1.id)
    end
  end

  # The taxa (but `exclude`) with a name, accepted or synonym, in `genus`.
  defp named_in(genus, kingdom, exclude) do
    word = NameNormalizer.normalize(genus)

    ids =
      genus
      |> Taxa.search_ids(ranks: Rank.species_and_below(), kingdom: kingdom)
      |> List.delete(exclude)

    synonyms = Taxa.list_synonyms_by_taxon(ids)
    lineages = Taxa.lineages(ids)

    Enum.filter(ids, fn id ->
      accepted = lineages |> Map.get(id, []) |> List.last()

      names =
        Enum.map(Map.get(synonyms, id, []), & &1.name) ++ List.wrap(accepted && accepted.name)

      Enum.any?(names, &(NameVariants.genus(&1) == word))
    end)
  end
end
