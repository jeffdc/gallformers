defmodule Gallformers.CatalogMigration.CuratedTest do
  @moduledoc """
  The data migration's curated inputs (`9449` Task 17): non-galls, stored
  gall ranges, aliases sorted by meaning and key couplets, each reported
  for curation and applied from a decision file in
  `priv/catalog_migration/`. A strict run (the default, and production's)
  stops on any row that needs a decision and has none; a lenient run
  (`pending: :skip`) skips and reports them.

  Not async: the migration rebuilds every new table inside the sandbox, and
  the Gallformers Source is unique.
  """
  use Gallformers.DataCase, async: false

  import Gallformers.CatalogFixtures, only: [gallformers_source: 0]
  import Gallformers.OldModelFixtures

  alias Gallformers.Articles
  alias Gallformers.Articles.Article
  alias Gallformers.Catalog
  alias Gallformers.Catalog.Gall
  alias Gallformers.Catalog.Vocab.GenerationGroupTaxon
  alias Gallformers.CatalogMigration
  alias Gallformers.CatalogMigration.AddedTaxa
  alias Gallformers.CatalogMigration.Curated
  alias Gallformers.CatalogMigration.GenerationGroupTaxa
  alias Gallformers.CatalogMigration.Kingdoms
  alias Gallformers.CatalogMigration.Old
  alias Gallformers.CatalogMigration.Placements
  alias Gallformers.CatalogMigration.PlantMerges
  alias Gallformers.CatalogMigration.Report
  alias Gallformers.CatalogMigration.TaxonMerges
  alias Gallformers.Import
  alias Gallformers.Taxa

  @files %{
    non_galls: {"non_galls.csv", "gall_id,name,decision,note"},
    range_decisions: {"range_decisions.csv", "gall_id,cause,decision,note"},
    aliases: {"aliases.csv", "owner,owner_id,alias_id,name,type,decision,target,note"},
    keys: {"keys.csv", "key,couplet,lead,species_id,decision,target_gall_id,note"},
    taxon_merges: {"taxon_merges.csv", "old_taxonomy_id,into_old_taxonomy_id,note"},
    plant_merges: {"plant_merges.csv", "species_id,into_species_id,note"},
    kingdoms: {"kingdoms.csv", "old_taxonomy_id,kingdom,note"},
    added_taxa: {"added_taxa.csv", "name,rank,kingdom,children,note"},
    placements: {"placements.csv", "taxon,rank,parent,parent_rank,note"},
    generation_group_taxa: {"generation_group_taxa.csv", "group,taxon,rank,note"}
  }

  # The seeds' own decisions, as `make test-db` converts them (Gall 101's
  # introduced-only host region, Gall 300's scientific alias): every decision
  # file here starts with them, so the seeds' rows are never pending.
  @seed_decisions Path.expand("../../support/fixtures/catalog_migration", __DIR__)

  setup do
    dir = Path.join(System.tmp_dir!(), "curated_test_#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf(dir) end)

    ctx = %{old: old_catalog_fixture(), dir: dir}
    for input <- Map.keys(@files), do: curated!(ctx, input, [])
    ctx
  end

  defp curated!(ctx, input, rows) do
    {file, header} = Map.fetch!(@files, input)

    [^header | seeds] =
      @seed_decisions |> Path.join(file) |> File.read!() |> String.split("\n", trim: true)

    File.write!(Path.join(ctx.dir, file), Enum.join([header | seeds ++ rows], "\n") <> "\n")
  end

  defp run(ctx, opts \\ []) do
    paths = for {input, {file, _header}} <- @files, do: {input, Path.join(ctx.dir, file)}
    CatalogMigration.run([actor: test_actor()] ++ paths ++ opts)
  end

  defp run!(ctx, opts \\ []) do
    assert {:ok, %Report{} = report} = run(ctx, opts)
    report
  end

  defp pending(report, input), do: for(%{input: ^input, key: key} <- report.pending, do: key)

  defp curation(report, name), do: Map.fetch!(report.curation, name).rows

  # -- non-galls ------------------------------------------------------------------

  describe "non-galls" do
    setup ctx do
      lookalike = gall!(880_250, "Fixturella lookalike", 33)
      trait!(lookalike, "form", "non-gall")
      gallhost!(lookalike, ctx.old.alba)
      %{lookalike: lookalike}
    end

    test "a non-gall without a decision stops a strict run, naming it, and writes nothing",
         ctx do
      assert {:error, {:pending_decisions, %Report{} = report}} = run(ctx)

      assert pending(report, "non_galls.csv") == [ctx.lookalike]
      assert [%{detail: detail}] = report.pending
      assert detail =~ "Fixturella lookalike"
      assert Catalog.get_gall(ctx.old.agamic) == nil
    end

    test "a lenient run migrates it and reports it pending", ctx do
      report = run!(ctx, pending: :skip)

      assert pending(report, "non_galls.csv") == [ctx.lookalike]
      assert %Gall{} = Catalog.get_gall(ctx.lookalike)
    end

    test "an excluded non-gall is not migrated; its ID is listed for redirects", ctx do
      curated!(ctx, :non_galls, ["#{ctx.lookalike},Fixturella lookalike,exclude,lookalike"])

      report = run!(ctx)

      assert report.pending == []
      assert Catalog.get_gall(ctx.lookalike) == nil
      assert %Gall{} = Catalog.get_gall(ctx.old.agamic)

      assert [%{"gall_id" => id, "decision" => "exclude"}] = curation(report, "non_galls")
      assert id == ctx.lookalike

      galls = Enum.find(report.reconciliation, &(&1.label == "Galls"))
      assert galls.old == galls.new + 1
      assert {"non-galls excluded (non_galls.csv)", 1} in galls.accounted
      assert Enum.reject(report.reconciliation, &Report.balanced?/1) == []
    end

    test "an excluded non-gall's old URL redirects to the gall-lookalikes Article", ctx do
      curated!(ctx, :non_galls, ["#{ctx.lookalike},Fixturella lookalike,exclude,lookalike"])

      report = run!(ctx)

      assert Enum.filter([ctx.lookalike, ctx.old.agamic], &Catalog.non_gall?/1) ==
               [ctx.lookalike]

      entry =
        Enum.find(
          report.reconciliation,
          &(&1.label == "Non-gall URLs (→ the gall-lookalikes Article)")
        )

      assert {entry.old, entry.new} == {1, 1}

      # A second run rebuilds the rows, not adding to them.
      run!(ctx)

      assert Repo.all(from(r in "non_gall_redirects", select: {r.species_id, r.name})) ==
               [{ctx.lookalike, "Fixturella lookalike"}]
    end

    test "the gall-lookalikes Article is created, published, only when missing", ctx do
      curated!(ctx, :non_galls, ["#{ctx.lookalike},Fixturella lookalike,exclude,lookalike"])
      Repo.delete_all(from(a in Article, where: a.slug == "gall-lookalikes"))

      report = run!(ctx)

      assert %Article{is_published: true, content: placeholder} =
               Articles.get_article_by_slug("gall-lookalikes")

      assert placeholder =~ "look like galls"
      assert {"gall-lookalikes Article created", 1} in report.counts

      {:ok, _} =
        Articles.update_article(Articles.get_article_by_slug("gall-lookalikes"), %{
          content: "Written by the curators."
        })

      report = run!(ctx)

      assert Articles.get_article_by_slug("gall-lookalikes").content == "Written by the curators."
      assert {"gall-lookalikes Article created", 0} in report.counts
    end

    test "a non-gall marked migrate is migrated", ctx do
      curated!(ctx, :non_galls, ["#{ctx.lookalike},Fixturella lookalike,migrate,"])

      assert run!(ctx).pending == []
      assert %Gall{} = Catalog.get_gall(ctx.lookalike)
      refute Catalog.non_gall?(ctx.lookalike)
    end

    test "an unknown decision is an error naming the row", ctx do
      curated!(ctx, :non_galls, ["#{ctx.lookalike},Fixturella lookalike,maybe,"])

      assert {:error, message} = run(ctx)
      assert message =~ "non_galls.csv row 2"
    end
  end

  # -- stored gall ranges --------------------------------------------------------------

  describe "stored gall ranges" do
    setup ctx do
      place!(880_901, "US-TX", "Texas", "US")
      place!(880_902, "US-NY", "New York", "US")
      place!(880_903, "CA-ON", "Ontario", "CA")

      quercus = ctx.old.quercus
      host_a = plant!(880_150, "Fixturquercus texana", quercus)
      host_b = plant!(880_151, "Fixturquercus ontariensis", quercus)
      host_c = plant!(880_152, "Fixturquercus mexicana", quercus)
      host_d = plant!(880_153, "Fixturquercus recens", quercus)
      host_e = plant!(880_154, "Fixturquercus incognita", quercus)

      for code <- ["US-CA", "US-TX", "US-NY"], do: host_range!(host_a, code)
      host_range!(host_b, "CA-ON")
      host_range!(host_c, "MX-JAL")
      host_range!(host_c, "RO-B", distribution_type: "introduced")
      for code <- ["US-CA", "US-NY"], do: host_range!(host_d, code)
      # Re-imported from WCVP after the Gall's range was last confirmed.
      host_traits!(host_d, wcvp_synced_at: ~U[2026-05-01 00:00:00Z])

      gall = fn id, label, opts ->
        gall!(id, "Andricus q-fixture-#{label}", 33, [undescribed: true] ++ opts)
      end

      # A curator removed US-NY from a copy of the host union.
      removed = gall.(880_260, "removed", [])
      gallhost!(removed, host_a)
      for code <- ["US-CA", "US-TX"], do: gall_range!(removed, code)

      # A copy of host_a's range; host_b was linked later.
      later = gall.(880_261, "later", [])
      gallhost!(later, host_a)
      gallhost!(later, host_b, inserted_at: ~U[2026-03-01 00:00:00Z])
      for code <- ["US-CA", "US-TX", "US-NY"], do: gall_range!(later, code)

      # Confirmed in February; host_d's range widened in May.
      widened = gall.(880_262, "widened", range_computed_at: ~U[2026-02-01 00:00:00Z])
      gallhost!(widened, host_d)
      gall_range!(widened, "US-CA")

      # The copy took native ranges only.
      introduced = gall.(880_263, "introduced", [])
      gallhost!(introduced, host_c)
      gall_range!(introduced, "MX-JAL")

      # Stored at country precision, plus a place no Host has.
      outside = gall.(880_264, "outside", [])
      gallhost!(outside, host_a)
      gall_range!(outside, "US", "country")
      gall_range!(outside, "BS")

      # Its Host has no range data.
      none = gall.(880_265, "none", [])
      gallhost!(none, host_e)
      gall_range!(none, "US-CA")

      # The same as the union: nothing to keep.
      same = gall.(880_266, "same", [])
      gallhost!(same, host_a)
      gall_range!(same, "US", "country")

      %{
        g: %{
          removed: removed,
          later: later,
          widened: widened,
          introduced: introduced,
          outside: outside,
          none: none,
          same: same
        }
      }
    end

    defp range_rows(report, galls) do
      ids = Map.values(galls)

      for %{"gall_id" => id} = row <- curation(report, "ranges"), id in ids, into: %{} do
        {{id, row["cause"]}, {row["places"], row["suggested"]}}
      end
    end

    defp range_facts(gall_id) do
      Old.rows(
        """
        SELECT r.adjustment, p.code, a.source_id, a.statement_text, a.stated_on
        FROM range_facts r
        JOIN place p ON p.id = r.place_id
        JOIN attributions a ON a.fact_id = r.fact_id
        WHERE r.gall_id = $1 ORDER BY r.adjustment, p.code
        """,
        [gall_id]
      )
    end

    defp codes(:everywhere), do: :everywhere
    defp codes(places), do: Enum.map(places, & &1.code)

    test "each difference is classified, telling drift apart from curator removals", ctx do
      report = run!(ctx, pending: :skip)
      g = ctx.g

      assert range_rows(report, g) == %{
               {g.removed, "removed"} => {["US-NY"], "exclude"},
               # A copy whose union a later Host widened is drift, not an exclusion.
               {g.later, "host_added_later"} => {["CA-ON"], "ignore"},
               {g.widened, "host_range_widened"} => {["US-NY"], "ignore"},
               {g.introduced, "introduced"} => {["RO-B"], "ignore"},
               # A Gall's range never leaves its Hosts' ranges.
               {g.outside, "outside"} => {["BS"], "ignore"},
               {g.none, "no_host_range"} => {["US-CA"], "only"}
             }

      assert Enum.sort(pending(report, "range_decisions.csv")) ==
               Enum.sort([
                 {g.removed, "removed"},
                 {g.later, "host_added_later"},
                 {g.widened, "host_range_widened"},
                 {g.introduced, "introduced"},
                 {g.outside, "outside"},
                 {g.none, "no_host_range"}
               ])

      # Pending rows make no Facts.
      assert range_facts(g.removed) == []

      # The seven above and the seeds' three.
      assert {"Galls with a stored range", 10} in report.counts
    end

    test "missing range decisions stop a strict run, naming the rows", ctx do
      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert {ctx.g.removed, "removed"} in pending(report, "range_decisions.csv")
      assert [_ | _] = Enum.filter(report.pending, &(&1.detail =~ "Andricus q-fixture-removed"))
      assert Catalog.get_gall(ctx.g.removed) == nil
    end

    test "decisions become range Facts: exclusions by Gallformers, only by the legacy Source",
         ctx do
      gallformers = gallformers_source()
      g = ctx.g

      curated!(ctx, :range_decisions, [
        "#{g.removed},removed,exclude,removed by a curator",
        "*,host_added_later,ignore,",
        "#{g.widened},host_range_widened,ignore,",
        "#{g.introduced},introduced,exclude,",
        "#{g.outside},outside,ignore,",
        "#{g.none},no_host_range,only,"
      ])

      report = run!(ctx)
      assert report.pending == []
      legacy = Gallformers.Sources.get_source_by_title("Gallformers legacy data")

      assert [%{adjustment: "exclude", code: "US-NY", source_id: source_id, stated_on: nil} = f] =
               range_facts(g.removed)

      assert source_id == gallformers.id
      assert codes(Catalog.potential_range(g.removed)) == ["US-CA", "US-TX"]

      # The row's note is a curation record, not part of the statement.
      refute f.statement_text =~ "removed by a curator"

      assert f.statement_text ==
               "Not in this Gall's range: the range Gallformers curators stored for it " <>
                 "before the catalog migration left this region out."

      assert codes(Catalog.potential_range(g.later)) == ["CA-ON", "US-CA", "US-NY", "US-TX"]
      assert range_facts(g.later) == []
      assert codes(Catalog.potential_range(g.introduced)) == ["MX-JAL"]

      # A stored place outside every Host's range is not kept.
      assert range_facts(g.outside) == []
      refute "BS" in codes(Catalog.potential_range(g.outside))

      assert [%{adjustment: "only", code: "US-CA", source_id: legacy_id}] = range_facts(g.none)
      assert legacy_id == legacy.id
      assert codes(Catalog.potential_range(g.none)) == ["US-CA"]

      assert range_facts(g.same) == []

      # exclude US-NY, RO-B; only US-CA.
      assert %{old: 3, new: 3} = Enum.find(report.reconciliation, &(&1.label =~ "Range Facts"))
      refute Enum.any?(report.counts, fn {label, _n} -> label =~ "include" end)
    end

    test "a written worksheet, its decisions filled in, is a decision file", ctx do
      gallformers_source()
      report = run!(ctx, pending: :skip)

      paths = Report.write_curation(report, Path.join(ctx.dir, "reports"))
      worksheet = Enum.find(paths, &String.ends_with?(&1, "ranges_report.csv"))

      [header | rows] =
        worksheet |> File.read!() |> NimbleCSV.RFC4180.parse_string(skip_headers: false)

      decision = Enum.find_index(header, &(&1 == "decision"))
      suggested = Enum.find_index(header, &(&1 == "suggested"))
      filled = for row <- rows, do: List.replace_at(row, decision, Enum.at(row, suggested))

      File.write!(
        Path.join(ctx.dir, "range_decisions.csv"),
        NimbleCSV.RFC4180.dump_to_iodata([header | filled])
      )

      assert run!(ctx).pending == []
      assert [%{adjustment: "exclude", code: "US-NY"}] = range_facts(ctx.g.removed)
    end

    test "a decision the cause cannot take is an error naming the row", ctx do
      curated!(ctx, :range_decisions, ["#{ctx.g.removed},removed,only,"])

      assert {:error, message} = run(ctx)
      assert message =~ "range_decisions.csv row 3"
    end

    test "include is no decision for any cause: a Gall's range never leaves its Hosts'", ctx do
      for cause <-
            ~w(removed host_added_later host_range_widened introduced outside no_host_range) do
        curated!(ctx, :range_decisions, ["#{ctx.g.outside},#{cause},include,"])

        assert {:error, message} = run(ctx)
        assert message =~ "range_decisions.csv row 3"
        assert message =~ ~s(got "include")
      end
    end
  end

  # -- range-confirmed Galls: scope and selectors ---------------------------------------

  describe "range decisions by scope, for range-confirmed Galls" do
    setup ctx do
      place!(880_901, "US-TX", "Texas", "US")
      place!(880_902, "US-NY", "New York", "US")
      place!(880_903, "CA-ON", "Ontario", "CA")

      quercus = ctx.old.quercus
      wide = plant!(880_155, "Fixturquercus lata", quercus)
      for code <- ~w(US-CA US-TX US-NY MX-JAL RO-B), do: host_range!(wide, code)
      host_range!(wide, "CA-ON", distribution_type: "introduced")

      copied = plant!(880_156, "Fixturquercus copiata", quercus)
      for code <- ~w(US-CA US-NY), do: host_range!(copied, code)

      southern = plant!(880_157, "Fixturquercus australis", quercus)
      host_range!(southern, "MX-JAL")
      host_range!(southern, "RO-B", distribution_type: "introduced")

      gall = fn id, label, opts ->
        gall!(id, "Andricus q-fixture-#{label}", 33, [undescribed: true] ++ opts)
      end

      # A curator confirmed this range. removed: MX-JAL, RO-B, US-NY;
      # introduced: CA-ON; outside: BS, CA-AB.
      confirmed = gall.(880_280, "confirmed", range_confirmed: true)
      gallhost!(confirmed, wide)
      for code <- ~w(US-CA US-TX CA-AB BS), do: gall_range!(confirmed, code)

      # Confirmed, a copy of `copied`; `southern` came later.
      # host_added_later: MX-JAL; introduced: RO-B.
      later = gall.(880_281, "confirmed-later", range_confirmed: true)
      gallhost!(later, copied)
      gallhost!(later, southern)
      for code <- ~w(US-CA US-NY), do: gall_range!(later, code)

      # Unconfirmed. removed: MX-JAL, RO-B, US-NY, US-TX; introduced: CA-ON;
      # outside: CA-AB.
      unconfirmed = gall.(880_282, "unconfirmed", [])
      gallhost!(unconfirmed, wide)
      for code <- ~w(US-CA CA-AB), do: gall_range!(unconfirmed, code)

      %{s: %{confirmed: confirmed, later: later, unconfirmed: unconfirmed}}
    end

    defp ranges!(ctx, rows) do
      File.write!(
        Path.join(ctx.dir, "range_decisions.csv"),
        Enum.join(["gall_id,cause,decision,scope,note" | rows], "\n") <> "\n"
      )
    end

    defp facts_by(gall_id), do: Enum.map(range_facts(gall_id), &{&1.adjustment, &1.code})

    test "the shipped decisions (option A): only confirmed Galls keep North-American exclusions",
         ctx do
      gallformers = gallformers_source()
      s = ctx.s

      File.cp!(
        Curated.default_path(:range_decisions),
        Path.join(ctx.dir, "range_decisions.csv")
      )

      # Strict: every difference has a decision.
      report = run!(ctx)
      assert pending(report, "range_decisions.csv") == []

      # Unconfirmed: its range is its Hosts' union, nothing else.
      assert range_facts(s.unconfirmed) == []

      assert codes(Catalog.potential_range(s.unconfirmed)) ==
               ~w(CA-ON MX-JAL RO-B US-CA US-NY US-TX)

      # Confirmed: exclusions inside US/CA/MX only — not RO-B, not the
      # introduced CA-ON; BS and CA-AB, outside the Hosts' union, are not
      # kept.
      assert facts_by(s.confirmed) == [{"exclude", "MX-JAL"}, {"exclude", "US-NY"}]
      assert facts_by(s.later) == [{"exclude", "MX-JAL"}]

      for fact <- range_facts(s.confirmed) ++ range_facts(s.later) do
        assert fact.source_id == gallformers.id
        assert fact.stated_on == nil
        assert fact.statement_text =~ "confirmed"
        # The decision row's note stays in the decision file.
        refute fact.statement_text =~ "Jeff"
      end

      assert codes(Catalog.potential_range(s.confirmed)) == ~w(CA-ON RO-B US-CA US-TX)
      assert codes(Catalog.potential_range(s.later)) == ~w(RO-B US-CA US-NY)
    end

    test "an explicit row wins over a confirmed row, which wins over a * row", ctx do
      gallformers_source()
      s = ctx.s

      ranges!(ctx, [
        "*,removed,exclude,,",
        "confirmed,removed,exclude,US CA MX,",
        "#{s.confirmed},removed,ignore,MX,its own row",
        "*,host_added_later,ignore,,",
        "*,introduced,ignore,,",
        "*,outside,ignore,,"
      ])

      report = run!(ctx)
      assert report.pending == []

      # MX-JAL: its own row (ignore); US-NY: the confirmed row (a country
      # code covers its subdivisions); RO-B: the * row.
      assert facts_by(s.confirmed) == [{"exclude", "RO-B"}, {"exclude", "US-NY"}]

      # A confirmed row never applies to an unconfirmed Gall.
      assert facts_by(s.unconfirmed) ==
               for(code <- ~w(MX-JAL RO-B US-NY US-TX), do: {"exclude", code})

      # No row for confirmed host_added_later, so the * row: ignore.
      assert range_facts(s.later) == []

      row =
        Enum.find(
          curation(report, "ranges"),
          &(&1["gall_id"] == s.confirmed and &1["cause"] == "removed")
        )

      assert row["decision"] == nil

      assert row["decided_by"] ==
               "#{s.confirmed} [MX] ignore: MX-JAL; confirmed [US CA MX] exclude: US-NY; " <>
                 "* exclude: RO-B"
    end

    test "places outside a row's scope fall to the next row, or stay pending", ctx do
      gallformers_source()
      s = ctx.s

      ranges!(ctx, [
        "confirmed,removed,exclude,US CA MX,",
        "confirmed,host_added_later,exclude,MX-JAL,",
        "*,introduced,ignore,,",
        "*,outside,ignore,,"
      ])

      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert Enum.sort(pending(report, "range_decisions.csv")) ==
               Enum.sort([{s.confirmed, "removed"}, {s.unconfirmed, "removed"}])

      [detail] =
        for %{key: {id, "removed"}, detail: detail} <- report.pending,
            id == s.confirmed,
            do: detail

      assert detail =~ "RO-B"
      refute detail =~ "US-NY"

      run!(ctx, pending: :skip)
      assert facts_by(s.confirmed) == [{"exclude", "MX-JAL"}, {"exclude", "US-NY"}]
      assert facts_by(s.later) == [{"exclude", "MX-JAL"}]
      assert range_facts(s.unconfirmed) == []
    end

    test "an unknown scope code is an error naming the row", ctx do
      ranges!(ctx, ["*,introduced,ignore,,", "confirmed,removed,exclude,US ZZ-NOPE MX,"])

      assert {:error, message} = run(ctx)
      assert message =~ "range_decisions.csv row 3"
      assert message =~ "ZZ-NOPE"
      assert Catalog.get_gall(ctx.old.agamic) == nil
    end

    test "a gall_id that is no ID, * or confirmed is an error naming the row", ctx do
      ranges!(ctx, ["*,introduced,ignore,,", "confirmd,removed,exclude,,"])

      assert {:error, message} = run(ctx)
      assert message =~ "range_decisions.csv row 3"
    end
  end

  # -- aliases -------------------------------------------------------------------------

  describe "aliases" do
    setup ctx do
      o = ctx.old
      alias!(880_501, "Cynips fixturoides", "scientific", species: o.agamic, species: o.sexgen)
      alias!(880_502, "q-alba-old-label", "scientific", species: o.undescribed)
      alias!(880_503, "Fixture oak", "common", species: o.alba)
      alias!(880_504, "Quercus fixturalba", "scientific", species: o.alba)
      alias!(880_505, "Fixturquercoides", "scientific", taxonomy: o.quercus)
      alias!(880_506, "Fixture apple gall", "common", species: o.agamic)
      alias!(880_507, "FXQ-12", "scientific", species: o.sexgen)
      :ok
    end

    defp alias_facts do
      Old.rows("""
      SELECT af.gall_id, af.name, af.kind, a.source_id
      FROM alias_facts af JOIN attributions a ON a.fact_id = af.fact_id
      ORDER BY af.gall_id, af.name
      """)
    end

    defp names_in_taxa(name),
      do: Repo.all(from(n in "taxon_names", where: n.name == ^name, select: n.status))

    defp resolves_to(name) do
      assert {:ok, taxon} = Taxa.resolve_name(name)
      {taxon.id, taxon.matched_name.status}
    end

    test "scientific aliases await a decision; common names follow the design", ctx do
      o = ctx.old
      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert Enum.sort(pending(report, "aliases.csv")) ==
               Enum.sort([
                 {"gall", o.agamic, 880_501},
                 {"gall", o.sexgen, 880_501},
                 {"gall", o.undescribed, 880_502},
                 {"plant", o.alba, 880_504},
                 {"taxonomy", o.quercus, 880_505},
                 {"gall", o.sexgen, 880_507}
               ])

      worksheet = curation(report, "aliases")

      assert %{"decision" => "common_name", "decided_by" => "mechanical"} =
               Enum.find(worksheet, &(&1["alias_id"] == 880_503))
    end

    test "decisions sort aliases by meaning; a former label never enters taxon_names", ctx do
      o = ctx.old

      curated!(ctx, :aliases, [
        "gall,#{o.agamic},880501,Cynips fixturoides,scientific,synonym,,",
        "gall,#{o.sexgen},880501,Cynips fixturoides,scientific,synonym,,",
        "gall,#{o.undescribed},880502,q-alba-old-label,scientific,former_label,,",
        "plant,*,*,,scientific,synonym,,all plant scientific aliases",
        "taxonomy,#{o.quercus},880505,Fixturquercoides,scientific,synonym,,",
        "gall,#{o.sexgen},880507,FXQ-12,scientific,code,,"
      ])

      report = run!(ctx)
      assert report.pending == []

      fixtura = Taxa.get_by_legacy_id(:gall_inducer, o.agamic)
      genus = Taxa.get_by_legacy_id(:taxonomy, o.quercus)

      assert resolves_to("Cynips fixturoides") == {fixtura.id, :synonym}
      assert resolves_to("Quercus fixturalba") == {o.alba, :synonym}
      assert resolves_to("Fixturquercoides") == {genus.id, :synonym}

      # Former labels and codes are the Gall's, never taxon names.
      assert names_in_taxa("q-alba-old-label") == []
      assert names_in_taxa("FXQ-12") == []
      assert Taxa.resolve_name("q-alba-old-label") == :none

      legacy = Gallformers.Sources.get_source_by_title("Gallformers legacy data").id

      # The seeds' gall aliases too (Galls 100, 300 and 304). The decision
      # is the alias Fact's kind.
      assert [
               %{
                 gall_id: 100,
                 name: "Oak Apple Gall Wasp",
                 kind: "common_name",
                 source_id: ^legacy
               },
               %{gall_id: 300, name: "seed oak apple", kind: "common_name", source_id: ^legacy},
               %{
                 gall_id: 304,
                 name: "Andricus q-seed-old-label",
                 kind: "former_label",
                 source_id: ^legacy
               },
               %{gall_id: 304, name: "q-seed-code", kind: "code", source_id: ^legacy},
               %{
                 gall_id: agamic,
                 name: "Fixture apple gall",
                 kind: "common_name",
                 source_id: ^legacy
               },
               %{gall_id: sexgen, name: "FXQ-12", kind: "code", source_id: ^legacy},
               %{
                 gall_id: undescribed,
                 name: "q-alba-old-label",
                 kind: "former_label",
                 source_id: ^legacy
               }
             ] = alias_facts()

      assert {agamic, sexgen, undescribed} == {o.agamic, o.sexgen, o.undescribed}

      assert "Fixture oak" in Enum.map(Taxa.list_common_names(o.alba), & &1.name)
      assert "White Oak" in Enum.map(Taxa.list_common_names(1), & &1.name)

      assert %{old: 7, new: 7} =
               Enum.find(report.reconciliation, &(&1.label =~ "Gall alias Facts"))
    end

    test "a decision that cannot apply stays pending", ctx do
      o = ctx.old
      alias!(880_508, "Not a label", "scientific", species: o.alba)

      curated!(ctx, :aliases, [
        "gall,*,*,,scientific,drop,,",
        "taxonomy,*,*,,scientific,drop,,",
        "plant,#{o.alba},880504,Quercus fixturalba,scientific,drop,,",
        "plant,#{o.alba},880508,Not a label,scientific,former_label,,"
      ])

      assert {:error, {:pending_decisions, report}} = run(ctx)
      assert [{"plant", alba, 880_508}] = pending(report, "aliases.csv")
      assert alba == o.alba
      assert [%{detail: detail}] = report.pending
      assert detail =~ "as former_label: former_label applies to Galls only"

      run!(ctx, pending: :skip)
      assert names_in_taxa("Not a label") == []
      refute Enum.any?(alias_facts(), &(&1.name == "Not a label"))
    end
  end

  # -- keys ----------------------------------------------------------------------------

  describe "keys" do
    setup ctx do
      o = ctx.old
      lookalike = gall!(880_250, "Fixturella lookalike", 33)
      trait!(lookalike, "form", "non-gall")
      curated!(ctx, :non_galls, ["#{lookalike},Fixturella lookalike,exclude,"])

      taxon = fn name, ids -> %{"type" => "taxon", "name" => name, "species_id" => ids} end

      key!(880_001, "fixture-key", %{
        "1" => %{
          "leads" => [
            %{
              "text" => "Galls in clusters.",
              "destination" => %{"type" => "couplet", "number" => "2"}
            },
            %{
              "text" => "Galls single.",
              "destination" => taxon.("Andricus fixtura", [o.agamic, o.sexgen])
            }
          ]
        },
        "2" => %{
          "leads" => [
            %{"text" => "On oak.", "destination" => taxon.("Fixturquercus alba", o.alba)},
            %{
              "text" => "Not a gall.",
              "destination" => taxon.("Lookalikes", [lookalike, 999_999])
            }
          ]
        }
      })

      %{lookalike: lookalike}
    end

    defp destination(couplet, lead),
      do:
        key_couplets(880_001)[couplet]["leads"] |> Enum.at(lead - 1) |> Map.fetch!("destination")

    test "links to Galls stay as they are; the rest await a decision", ctx do
      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert Enum.sort(pending(report, "keys.csv")) ==
               Enum.sort([
                 {"fixture-key", "2", 1, ctx.old.alba},
                 {"fixture-key", "2", 2, ctx.lookalike},
                 {"fixture-key", "2", 2, 999_999}
               ])

      whys = Map.new(curation(report, "keys"), &{&1["species_id"], &1["why"]})
      assert whys[ctx.old.alba] == "plant"
      assert whys[ctx.lookalike] == "non-gall (excluded)"
      assert whys[999_999] == "no such species"
    end

    test "decisions drop or re-target a couplet's links", ctx do
      o = ctx.old

      curated!(ctx, :keys, [
        "fixture-key,2,1,#{o.alba},drop,,the host page is not a gall page",
        "fixture-key,2,2,#{ctx.lookalike},retarget,#{o.sexgen},",
        "fixture-key,2,2,999999,drop,,"
      ])

      assert run!(ctx).pending == []

      assert destination("1", 2)["species_id"] == [o.agamic, o.sexgen]
      assert %{"name" => "Fixturquercus alba"} = dest = destination("2", 1)
      refute dest["species_id"]
      assert destination("2", 2)["species_id"] == o.sexgen

      # Applied decisions are not pending on a second run.
      assert run!(ctx).pending == []
      assert destination("2", 2)["species_id"] == o.sexgen
    end

    test "re-targeting to something that is not a Gall stays pending", ctx do
      o = ctx.old

      curated!(ctx, :keys, [
        "fixture-key,2,1,#{o.alba},drop,,",
        "fixture-key,2,2,#{ctx.lookalike},retarget,#{o.alba},",
        "fixture-key,2,2,999999,drop,,"
      ])

      assert {:error, {:pending_decisions, report}} = run(ctx)
      assert pending(report, "keys.csv") == [{"fixture-key", "2", 2, ctx.lookalike}]
      assert destination("2", 2)["species_id"] == [ctx.lookalike, 999_999]
    end
  end

  # -- taxon merges --------------------------------------------------------------------

  defp problems(report, category),
    do: for(%{category: ^category, detail: detail} <- report.problems, do: detail)

  defp higher_taxa(report),
    do: Enum.find(report.reconciliation, &(&1.label == "Higher taxa (taxonomy rows)"))

  describe "taxon merges" do
    setup do
      %{s: gall_family_fixture()}
    end

    defp merge_rows(s) do
      [
        "#{s.gall_family},#{s.family},one family (gall-forming mistletoe)",
        "#{s.gall_genus},#{s.genus},one genus"
      ]
    end

    test "without a merge, the twice-kept genus is a duplicate taxon key", ctx do
      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert [%{name: "Fixturphoradendron", rank: :genus, kingdom: "Plantae"}] =
               report.duplicates
    end

    test "a merged family and genus are no taxa of their own: they map onto their targets",
         ctx do
      s = ctx.s
      curated!(ctx, :taxon_merges, merge_rows(s))

      report = run!(ctx)
      assert report.duplicates == []
      assert report.pending == []

      family = Taxa.get_by_legacy_id(:taxonomy, s.family)
      genus = Taxa.get_by_legacy_id(:taxonomy, s.genus)
      assert {Taxa.accepted_name(family), family.rank} == {"Fixtursantalaceae", :family}
      assert {Taxa.accepted_name(genus), genus.parent_id} == {"Fixturphoradendron", family.id}

      # Old IDs and bookmarks of the merged rows resolve to the targets.
      assert Taxa.get_by_legacy_id(:taxonomy, s.gall_family).id == family.id
      assert Taxa.get_by_legacy_id(:taxonomy, s.gall_genus).id == genus.id
      assert Taxa.get_by_legacy_id(:taxonomy, s.placeholder).id == family.id
      assert Taxa.resolve_name("Fixtursantalaceae (gall)") == :none

      # Both keep kingdom Plantae.
      assert {family.kingdom, genus.kingdom} == {"Plantae", "Plantae"}

      # Children attach to the targets: the section, the Galls' Inducer links.
      section = Taxa.get_by_legacy_id(:taxonomy, s.section)
      assert {Taxa.accepted_name(section), section.parent_id} == {"Fixturvillosae", genus.id}

      inducer = Taxa.get_by_legacy_id(:gall_inducer, s.gall)

      assert {Taxa.accepted_name(inducer), inducer.parent_id, inducer.kingdom} ==
               {"Fixturphoradendron serotinum", genus.id, "Plantae"}

      assert Taxa.get_by_legacy_id(:gall_inducer, s.undescribed).id == family.id
      assert Taxa.get_taxon!(s.plant).parent_id == genus.id

      assert {"merged into another taxon (taxon_merges.csv)", 2} in higher_taxa(report).accounted
      assert Enum.reject(report.reconciliation, &Report.balanced?/1) == []
      assert problems(report, "taxon_merges.csv") == []
    end

    test "a merge across ranks is an error naming the row; nothing is written", ctx do
      s = ctx.s
      curated!(ctx, :taxon_merges, ["#{s.gall_family},#{s.genus},"])

      assert {:error, message} = run(ctx)
      assert message =~ "taxon_merges.csv row 2"
      assert message =~ "rank"
      assert Catalog.get_gall(ctx.old.agamic) == nil
    end

    test "a merge into itself or into a merged row is an error naming the row", ctx do
      s = ctx.s
      curated!(ctx, :taxon_merges, ["#{s.gall_genus},#{s.gall_genus},"])
      assert {:error, message} = run(ctx)
      assert message =~ "taxon_merges.csv row 2"

      curated!(ctx, :taxon_merges, merge_rows(s) ++ ["#{s.section},#{s.gall_genus},"])
      assert {:error, message} = run(ctx)
      assert message =~ "taxon_merges.csv row 4"
    end

    test "rows naming unknown taxonomy rows are reported, not used", ctx do
      s = ctx.s

      curated!(
        ctx,
        :taxon_merges,
        merge_rows(s) ++ ["999990,#{s.family},", "#{s.section},999991,"]
      )

      report = run!(ctx)

      assert problems(report, "taxon_merges.csv") == [
               "999990 into #{s.family}: 999990 is not a taxonomy row; the merge is not used",
               "#{s.section} into 999991: 999991 is not a taxonomy row; the merge is not used"
             ]

      assert Taxa.get_by_legacy_id(:taxonomy, s.section).rank == :section
    end

    test "a merged family's kingdom decision is reported, not used", ctx do
      s = ctx.s
      curated!(ctx, :taxon_merges, merge_rows(s))
      curated!(ctx, :kingdoms, ["#{s.gall_family},Fungi,"])

      report = run!(ctx)

      assert [detail] = problems(report, "kingdoms.csv")
      assert detail =~ "#{s.gall_family}"
      assert Taxa.get_by_legacy_id(:taxonomy, s.gall_family).kingdom == "Plantae"
    end
  end

  # -- plant merges ----------------------------------------------------------------------

  describe "plant merges" do
    defp hosts(gall_id), do: Enum.map(Catalog.gall_summary(gall_id).hosts, & &1.name)

    defp names(id),
      do: id |> Taxa.get_taxon!() |> Map.fetch!(:names) |> Enum.map(&{&1.name, &1.status})

    test "a plant kept twice is merged into the one kept: its Galls, names and old ID go with it",
         ctx do
      %{alba: alba, rubra: rubra, agamic: agamic, sexgen: sexgen} = ctx.old
      curated!(ctx, :plant_merges, ["#{alba},#{rubra},one plant"])

      report = run!(ctx)

      assert Taxa.get_taxon(alba) == nil
      assert Taxa.taxon_redirect(alba) == rubra
      assert {"Fixturquercus alba", :synonym} in names(rubra)
      assert "Fixturquercus rubra" in hosts(agamic)
      assert hosts(sexgen) == ["Fixturquercus rubra"]

      # A decision file, not a curator's change: nothing is logged for replay.
      assert Import.list_replay_entries() == []
      assert {"Plants kept twice, merged (plant_merges.csv)", 1} in report.counts
      assert problems(report, "plant_merges.csv") == []
    end

    test "a row naming no plant, or merging a plant into itself or a merged one, is an error naming the row; nothing is written",
         ctx do
      %{alba: alba, rubra: rubra, spp: spp, agamic: agamic} = ctx.old

      for rows <- [
            ["#{agamic},#{rubra},"],
            ["#{alba},#{alba},"],
            ["#{alba},#{rubra},", "#{rubra},#{spp},"]
          ] do
        curated!(ctx, :plant_merges, rows)
        assert {:error, message} = run(ctx)
        assert message =~ "plant_merges.csv row"
        assert Catalog.get_gall(agamic) == nil
      end
    end

    test "a row naming a species ID that is no row is reported, not used", ctx do
      curated!(ctx, :plant_merges, ["999990,#{ctx.old.rubra},"])

      report = run!(ctx)

      assert problems(report, "plant_merges.csv") == [
               "999990 into #{ctx.old.rubra}: 999990 is not a species row; the merge is not used"
             ]

      assert %{id: id} = Taxa.get_taxon(ctx.old.rubra)
      assert id == ctx.old.rubra
    end
  end

  # -- kingdoms ------------------------------------------------------------------------

  describe "kingdoms" do
    setup do
      %{k: kingdomless_family_fixture()}
    end

    defp no_kingdom(report, family_id) do
      for detail <- problems(report, "taxonomy"),
          detail =~ "#{family_id}" and detail =~ "has no kingdom",
          do: detail
    end

    test "a family whose type gives none has no kingdom, reported", ctx do
      report = run!(ctx)

      assert [_] = no_kingdom(report, ctx.k.family)
      assert Taxa.get_by_legacy_id(:taxonomy, ctx.k.family).kingdom == nil
    end

    test "a kingdom decision applies to the family and everything below it", ctx do
      k = ctx.k
      curated!(ctx, :kingdoms, ["#{k.family},Chromista,phylum Cercozoa"])

      report = run!(ctx)

      assert no_kingdom(report, k.family) == []
      family = Taxa.get_by_legacy_id(:taxonomy, k.family)
      genus = Taxa.get_by_legacy_id(:taxonomy, k.genus)
      inducer = Taxa.get_by_legacy_id(:gall_inducer, k.gall)

      assert {family.kingdom, family.origin} == {"Chromista", :curated}
      assert genus.kingdom == "Chromista"

      assert {Taxa.accepted_name(inducer), inducer.kingdom} ==
               {"Fixturphora brassicae", "Chromista"}

      assert problems(report, "kingdoms.csv") == []
    end

    test "an unknown kingdom is an error naming the row", ctx do
      curated!(ctx, :kingdoms, ["#{ctx.k.family},Protista,"])

      assert {:error, message} = run(ctx)
      assert message =~ "kingdoms.csv row 2"
    end

    test "a kingdom on a row that is not a family is an error naming the row", ctx do
      curated!(ctx, :kingdoms, ["#{ctx.k.family},Chromista,", "#{ctx.k.genus},Chromista,"])

      assert {:error, message} = run(ctx)
      assert message =~ "kingdoms.csv row 3"
    end

    test "rows naming unknown taxonomy rows are reported, not used", ctx do
      curated!(ctx, :kingdoms, ["999992,Fungi,"])

      report = run!(ctx)

      assert [detail] = problems(report, "kingdoms.csv")
      assert detail =~ "999992"
    end
  end

  # -- added taxa ----------------------------------------------------------------------

  defp group_mappings do
    Repo.all(
      from(m in GenerationGroupTaxon,
        join: g in assoc(m, :group),
        order_by: [g.name, m.taxon_id],
        select: {g.name, m.taxon_id}
      )
    )
  end

  describe "added taxa" do
    setup do
      family = taxonomy!(880_060, "Fixturpucciniaceae", "family", description: "Fungus")
      genus = taxonomy!(880_061, "Fixturpuccinia", "genus", parent: family)
      other = taxonomy!(880_062, "Fixturphragmidiaceae", "family", description: "Fungus")
      plants = taxonomy!(880_063, "Fixturuncinaceae", "family", description: "Plant")
      gall = gall!(880_273, "Fixturpuccinia sparganioides", genus)

      %{r: %{family: family, genus: genus, other: other, plants: plants, gall: gall}}
    end

    defp order_row(children, note \\ ""),
      do: "Fixturpucciniales,order,Fungi,#{Enum.join(children, ";")},#{note}"

    test "an added taxon is created above its children; the ancestry follows", ctx do
      r = ctx.r

      curated!(ctx, :added_taxa, [
        order_row(["Fixturpucciniaceae", " Fixturphragmidiaceae"], "the rusts")
      ])

      report = run!(ctx)
      assert report.pending == []

      assert [order] = Taxa.get_by_name("Fixturpucciniales", :order)

      assert {order.rank, order.kingdom, order.origin, order.parent_id} ==
               {:order, "Fungi", :curated, nil}

      assert Taxa.get_by_legacy_id(:taxonomy, r.family).parent_id == order.id
      assert Taxa.get_by_legacy_id(:taxonomy, r.other).parent_id == order.id

      inducer = Taxa.get_by_legacy_id(:gall_inducer, r.gall)

      assert Enum.map(Taxa.lineage(inducer), & &1.name) == [
               "Fixturpucciniales",
               "Fixturpucciniaceae",
               "Fixturpuccinia",
               "Fixturpuccinia sparganioides"
             ]

      assert length(Taxa.descendants(order)) == 4

      assert {"Taxa added above today's taxonomy (added_taxa.csv)", 1} in report.counts
      assert {"Taxa placed under an added taxon", 2} in report.counts
      assert Enum.reject(report.reconciliation, &Report.balanced?/1) == []
    end

    test "a generation group can be mapped to an added taxon", ctx do
      curated!(ctx, :added_taxa, [order_row(["Fixturpucciniaceae"])])
      curated!(ctx, :generation_group_taxa, ["rust_stages,Fixturpucciniales,order,"])

      assert run!(ctx).pending == []

      [order] = Taxa.get_by_name("Fixturpucciniales", :order)
      cynipini = Taxa.get_by_legacy_id(:taxonomy, 32)
      assert group_mappings() == [{"heterogony", cynipini.id}, {"rust_stages", order.id}]
    end

    test "a child that does not resolve stops a strict run; a lenient run leaves it out", ctx do
      curated!(ctx, :added_taxa, [
        order_row([
          "Fixturpucciniaceae",
          "Fixturmissingaceae",
          "Fixturuncinaceae",
          "Fixturpuccinia"
        ])
      ])

      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert pending(report, "added_taxa.csv") == [
               {"Fixturpucciniales", "Fixturmissingaceae"},
               {"Fixturpucciniales", "Fixturuncinaceae"},
               {"Fixturpucciniales", "Fixturpuccinia"}
             ]

      [missing, other_kingdom, placed] =
        for %{input: "added_taxa.csv", detail: d} <- report.pending, do: d

      assert missing =~ "no taxon in Fungi"
      assert other_kingdom =~ "no taxon in Fungi"
      assert placed =~ "already under Fixturpucciniaceae"
      assert Taxa.get_by_name("Fixturpucciniales", :order) == []

      report = run!(ctx, pending: :skip)
      assert length(pending(report, "added_taxa.csv")) == 3

      [order] = Taxa.get_by_name("Fixturpucciniales", :order)
      assert Taxa.get_by_legacy_id(:taxonomy, ctx.r.family).parent_id == order.id
      assert Taxa.get_by_legacy_id(:taxonomy, ctx.r.plants).parent_id == nil
      assert Taxa.get_by_legacy_id(:taxonomy, ctx.r.genus).parent_id != order.id
    end

    test "a rank or kingdom outside the contract's is an error naming the row", ctx do
      curated!(ctx, :added_taxa, ["Fixturpucciniales,ordo,Fungi,Fixturpucciniaceae,"])
      assert {:error, message} = run(ctx)
      assert message =~ "added_taxa.csv row 2"

      curated!(ctx, :added_taxa, ["Fixturpucciniales,order,Protista,Fixturpucciniaceae,"])
      assert {:error, message} = run(ctx)
      assert message =~ "added_taxa.csv row 2"
      assert Catalog.get_gall(ctx.old.agamic) == nil
    end

    test "a taxon added twice is an error naming the row", ctx do
      curated!(ctx, :added_taxa, [
        order_row(["Fixturpucciniaceae"]),
        order_row(["Fixturphragmidiaceae"])
      ])

      assert {:error, message} = run(ctx)
      assert message =~ "added_taxa.csv row 3"
    end
  end

  # -- placements ----------------------------------------------------------------------

  describe "placements" do
    # An oak gall wasp genus directly under its family (30, Cynipidae), as
    # today's Besbicus is, with an agamic Gall.
    setup do
      genus = taxonomy!(880_080, "Fixturbesbicus", "genus", parent: 30)
      gall = gall!(880_280, "Fixturbesbicus mirabilis (agamic)", genus)

      %{p: %{genus: genus, gall: gall}}
    end

    defp besbicus_row(note \\ ""), do: "Fixturbesbicus,genus,Cynipini,tribe,#{note}"

    defp placements_reconciled(report),
      do: Enum.find(report.reconciliation, &(&1.label =~ "placements.csv"))

    test "without a placement the genus stays under its family, and its Gall is flagged", ctx do
      run!(ctx)

      family = Taxa.get_by_legacy_id(:taxonomy, 30)
      assert Taxa.get_by_legacy_id(:taxonomy, ctx.p.genus).parent_id == family.id

      assert [%{gall_id: gall_id, reason: :no_groups, generation: "agamic"}] =
               Catalog.generation_group_flags()

      assert gall_id == ctx.p.gall
    end

    test "a placement moves the taxon under its parent; what is below it follows", ctx do
      curated!(ctx, :placements, [besbicus_row("an oak gall wasp")])

      report = run!(ctx)
      assert report.pending == []

      cynipini = Taxa.get_by_legacy_id(:taxonomy, 32)
      assert Taxa.get_by_legacy_id(:taxonomy, ctx.p.genus).parent_id == cynipini.id

      inducer = Taxa.get_by_legacy_id(:gall_inducer, ctx.p.gall)

      assert inducer |> Taxa.lineage() |> Enum.map(& &1.name) |> Enum.take(-3) == [
               "Cynipini",
               "Fixturbesbicus",
               "Fixturbesbicus mirabilis"
             ]

      # Heterogony (mapped to Cynipini) now applies to the agamic Gall.
      assert Catalog.generation_group_flags() == []

      assert %{old: 1, new: 1, accounted: []} = placements_reconciled(report)

      assert Enum.reject(report.reconciliation, &Report.balanced?/1) == []
    end

    test "a taxon can be placed under an added taxon", ctx do
      family = taxonomy!(880_087, "Fixturcoleosporiaceae", "family", description: "Fungus")
      curated!(ctx, :added_taxa, ["Fixturpucciniales,order,Fungi,,"])
      curated!(ctx, :placements, ["Fixturcoleosporiaceae,family,Fixturpucciniales,order,"])

      assert run!(ctx).pending == []

      [order] = Taxa.get_by_name("Fixturpucciniales", :order)
      assert Taxa.get_by_legacy_id(:taxonomy, family).parent_id == order.id
    end

    test "a placement that cannot be made stops a strict run; a lenient run leaves it out",
         ctx do
      rusts = taxonomy!(880_081, "Fixturgymnosporangiaceae", "family", description: "Fungus")
      taxonomy!(880_082, "Fixturgymnosporangium", "genus", parent: rusts)
      taxonomy!(880_083, "Fixturendocronartium", "genus", parent: rusts)
      taxonomy!(880_084, "Fixturdupliidae", "family", description: "Wasp")
      taxonomy!(880_085, "Fixturdupliidae", "family", description: "Plant")
      carya = taxonomy!(880_086, "Fixturcarya", "genus", parent: ctx.old.fagaceae)
      taxonomy!(880_088, "Fixturcaryasectio", "section", parent: carya)

      curated!(ctx, :placements, [
        besbicus_row(),
        "Fixturmissing,genus,Cynipini,tribe,",
        "Fixturgymnosporangium,genus,Fixturdupliidae,family,",
        "Fixturendocronartium,genus,Cynipini,tribe,",
        "Fixturquercus alba,species,Fixturcaryasectio,section,",
        "Andricus,genus,Cynipini,tribe,"
      ])

      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert pending(report, "placements.csv") == [
               {"Fixturmissing", :genus},
               {"Fixturgymnosporangium", :genus},
               {"Fixturendocronartium", :genus},
               {"Fixturquercus alba", :species}
             ]

      [missing, several, other_kingdom, section] =
        for %{input: "placements.csv", detail: d} <- report.pending, do: d

      assert missing =~ "no genus has the accepted name Fixturmissing"
      assert several =~ "2 taxa"
      assert other_kingdom =~ "Fungi"
      assert other_kingdom =~ "Animalia"
      assert section =~ "must be in the section's genus, Fixturcarya"
      assert Catalog.get_gall(ctx.p.gall) == nil

      report = run!(ctx, pending: :skip)
      assert length(pending(report, "placements.csv")) == 4

      # A row that changes nothing is reported, not pending.
      assert [already] = problems(report, "placements.csv")
      assert already =~ "Andricus (genus) is already under Cynipini"

      assert %{old: 6, new: 1, accounted: [{"already in place", 1}, {"pending", 4}]} =
               placements_reconciled(report)

      cynipini = Taxa.get_by_legacy_id(:taxonomy, 32)
      assert Taxa.get_by_legacy_id(:taxonomy, ctx.p.genus).parent_id == cynipini.id

      quercus = Taxa.get_by_legacy_id(:taxonomy, ctx.old.quercus)
      assert Taxa.get_taxon!(ctx.old.alba).parent_id == quercus.id
    end

    test "a rank outside the contract's, or not below the parent's, is an error naming the row",
         ctx do
      curated!(ctx, :placements, ["Fixturbesbicus,genus,Cynipini,tribus,"])
      assert {:error, message} = run(ctx)
      assert message =~ "placements.csv row 2"

      curated!(ctx, :placements, ["Fixturbesbicus,genus,Andricus,genus,"])
      assert {:error, message} = run(ctx)
      assert message =~ "placements.csv row 2"
      assert message =~ "below"
      assert Catalog.get_gall(ctx.old.agamic) == nil

      curated!(ctx, :placements, [",genus,Cynipini,tribe,"])
      assert {:error, message} = run(ctx)
      assert message =~ "placements.csv row 2"
    end

    test "a taxon placed twice is an error naming the row", ctx do
      curated!(ctx, :placements, [besbicus_row(), "Fixturbesbicus,genus,Cynipinae,subfamily,"])

      assert {:error, message} = run(ctx)
      assert message =~ "placements.csv row 3"
    end
  end

  # -- generation group taxa -----------------------------------------------------------

  describe "generation group taxa" do
    test "the seeds' mapping is written: heterogony on Cynipini, no generation outside it",
         ctx do
      report = run!(ctx)

      cynipini = Taxa.get_by_legacy_id(:taxonomy, 32)
      assert group_mappings() == [{"heterogony", cynipini.id}]

      # The fixture pair (agamic, sexgen) and the seeds' are all under Cynipini.
      assert Catalog.generation_group_flags() == []

      assert %{old: 1, new: 1} =
               Enum.find(report.reconciliation, &(&1.label =~ "Generation group taxa"))
    end

    test "a row naming no taxon, or several, stops a strict run; a lenient run skips it",
         ctx do
      taxonomy!(880_070, "Fixturaphididae", "family", description: "Aphid")
      taxonomy!(880_071, "Fixturaphididae", "family", description: "Plant")

      curated!(ctx, :generation_group_taxa, [
        "aphid_life_cycle,Fixturaphididae,family,",
        "seasonal,Fixturmissingidae,family,",
        "seasonal,Cynipini,genus,"
      ])

      assert {:error, {:pending_decisions, report}} = run(ctx)

      assert pending(report, "generation_group_taxa.csv") == [
               {"aphid_life_cycle", "Fixturaphididae", :family},
               {"seasonal", "Fixturmissingidae", :family},
               {"seasonal", "Cynipini", :genus}
             ]

      [several, none, wrong_rank] =
        for %{input: "generation_group_taxa.csv", detail: d} <- report.pending, do: d

      assert several =~ "2 taxa"
      assert none =~ "no taxon"
      assert wrong_rank =~ "no taxon"

      report = run!(ctx, pending: :skip)
      assert length(pending(report, "generation_group_taxa.csv")) == 3

      cynipini = Taxa.get_by_legacy_id(:taxonomy, 32)
      assert group_mappings() == [{"heterogony", cynipini.id}]

      assert %{old: 4, new: 1, accounted: [{"pending", 3}]} =
               Enum.find(report.reconciliation, &(&1.label =~ "Generation group taxa"))
    end

    test "an unknown group or rank is an error naming the row", ctx do
      curated!(ctx, :generation_group_taxa, ["galls,Cynipini,tribe,"])
      assert {:error, message} = run(ctx)
      assert message =~ "generation_group_taxa.csv row 3"
      assert message =~ ~s("galls")

      curated!(ctx, :generation_group_taxa, ["seasonal,Cynipini,tribus,"])
      assert {:error, message} = run(ctx)
      assert message =~ "generation_group_taxa.csv row 3"
    end

    test "a mapping listed twice is an error naming the row", ctx do
      curated!(ctx, :generation_group_taxa, ["heterogony,Cynipini,tribe,"])
      assert {:error, message} = run(ctx)
      assert message =~ "generation_group_taxa.csv row 3"
    end
  end

  test "the shipped decisions load" do
    assert {:ok, merges} = TaxonMerges.load(Curated.default_path(:taxon_merges))

    assert merges |> Map.values() |> Enum.map(&{&1.id, &1.into_id}) |> Enum.sort() ==
             [{984, 23}, {985, 202}]

    assert {:ok, plant_merges} = PlantMerges.load(Curated.default_path(:plant_merges))

    assert plant_merges |> Map.values() |> Enum.map(&{&1.id, &1.into_id}) |> Enum.sort() ==
             [{4863, 4878}, {5190, 4870}]

    assert {:ok, %{1140 => %{kingdom: "Chromista"}}} =
             Kingdoms.load(Curated.default_path(:kingdoms))

    assert {:ok, [%{name: "Pucciniales", rank: :order, kingdom: "Fungi", children: rusts}]} =
             AddedTaxa.load(Curated.default_path(:added_taxa))

    assert rusts == ~w(Coleosporiaceae Cronartiaceae Melampsoraceae Phragmidiaceae
                       Pileolariaceae Pucciniaceae Pucciniastraceae Raveneliaceae
                       Uropyxidaceae Zaghouaniaceae)

    assert {:ok, placements} = Placements.load(Curated.default_path(:placements))

    assert Enum.map(placements, &{&1.taxon, &1.rank, &1.parent, &1.parent_rank}) == [
             {"Besbicus", :genus, "Cynipini", :tribe}
           ]

    assert {:ok, mappings} =
             GenerationGroupTaxa.load(Curated.default_path(:generation_group_taxa))

    assert Enum.map(mappings, &{&1.group, &1.taxon, &1.rank}) == [
             {"heterogony", "Cynipini", :tribe},
             {"seasonal", "Cecidomyiidae", :family},
             {"seasonal", "Procecidochares", :genus},
             {"rust_stages", "Pucciniales", :order},
             {"aphid_life_cycle", "Aphididae", :family},
             {"aphid_life_cycle", "Phylloxeridae", :family},
             {"aphid_life_cycle", "Adelgidae", :family}
           ]
  end

  # -- the replay log and duplicate taxon keys -----------------------------------------

  test "a package's pending trait terms and statement edits don't stop the next run", ctx do
    run!(ctx)
    now = ~N[2026-01-01 00:00:00]
    source = gallformers_source()

    {:ok, _} =
      Gallformers.Audit.transaction(test_actor(), "test.import_rows", fn ->
        {1, [%{id: package_id}]} =
          Repo.insert_all(
            "import_packages",
            [
              %{
                key: "k",
                s3_prefix: "import/k/",
                submitter_name: "t",
                inserted_at: now,
                updated_at: now
              }
            ],
            returning: [:id]
          )

        {1, [%{id: batch_id}]} =
          Repo.insert_all(
            "import_batches",
            [
              %{
                package_id: package_id,
                file: "gall.json",
                batch_type: "gall",
                mode: "replace",
                producer_batch_id: "b",
                sha256: "x",
                content: %{},
                inserted_at: now,
                updated_at: now
              }
            ],
            returning: [:id]
          )

        Repo.insert_all("pending_trait_terms", [
          %{
            gall_id: ctx.old.agamic,
            source_id: source.id,
            package_id: package_id,
            batch_id: batch_id,
            trait: "color",
            term: "reddish",
            normalized_term: "reddish",
            inserted_at: now,
            updated_at: now
          }
        ])

        Repo.insert_all("package_statement_edits", [
          %{
            package_id: package_id,
            batch_id: batch_id,
            statement_ref: "f1",
            kind: "drop",
            author_name: "t",
            inserted_at: now,
            updated_at: now
          }
        ])
      end)

    run!(ctx)

    assert Old.count("SELECT count(*) FROM pending_trait_terms") == 0
    assert Old.count("SELECT count(*) FROM package_statement_edits") == 0
  end

  test "the migration never empties the replay log", ctx do
    entry = %{"taxon" => %{"name" => "X", "rank" => "species"}, "name" => "Y"}

    {:ok, _} =
      Gallformers.Audit.transaction(test_actor(), "test.replay_log", fn ->
        Repo.insert_all("replay_log", [
          %{
            kind: "synonym_added",
            key: entry,
            payload: %{},
            inserted_at: ~U[2026-01-01 00:00:00Z]
          }
        ])
      end)

    run!(ctx)

    assert [%{kind: :synonym_added, key: ^entry}] = Import.list_replay_entries()
  end

  test "duplicate taxon keys stop a strict run; a lenient run reports them", ctx do
    taxonomy!(880_030, "Fixturidae", "family", description: "Midge")
    taxonomy!(880_031, "Fixturidae", "family", description: "Midge")

    assert {:error, {:pending_decisions, report}} = run(ctx)
    assert [%{name: "Fixturidae"}] = report.duplicates
    assert Taxa.resolve_name("Fixturidae") == :none

    assert [%{name: "Fixturidae"}] = run!(ctx, pending: :skip).duplicates
  end
end
