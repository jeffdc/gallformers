defmodule Gallformers.Import.NameDecisionsTest do
  @moduledoc """
  Host decisions (`6611` Task 3): resolving an unresolved Host to a plant
  while adding the Source's spelling as its synonym, and adding the plant
  from WCVP (its accepted record, the spelling as a synonym when it
  differs). Both go through the Host-name step's recorders, so they replay.

  Not async: packages create Sources (unique titles) and the Catalog
  vocabularies are loaded.
  """
  use Gallformers.DataCase, async: false

  import Gallformers.CatalogFixtures
  import Gallformers.ImportFixtures
  import Gallformers.TaxaFixtures

  alias Gallformers.Catalog
  alias Gallformers.Import
  alias Gallformers.Import.NameDecisions
  alias Gallformers.Import.Queue
  alias Gallformers.Import.QueueItem
  alias Gallformers.Import.Replay
  alias Gallformers.Import.StableRef
  alias Gallformers.Ranges
  alias Gallformers.Ranges.Wcvp
  alias Gallformers.Taxa

  setup :audit_test_metadata

  setup do
    load_vocab!()
    quercus = plant_fixture(name: "Quercus", rank: :genus)
    lobata = plant_fixture(name: "Quercus lobata", parent: quercus)
    andricus = Taxa.get_by_legacy_id(:taxonomy, 33)
    wasp = taxon_fixture(name: "Andricus quercuscalifornicus", parent: andricus)
    taxon_fixture(name: "Torymus", rank: :genus, kingdom: "Animalia")
    legacy = source_fixture("Legacy", "1990")
    gall = gall_fixture(name: "Andricus quercuscalifornicus (agamic)", generation: "agamic")

    {:ok, _} =
      Catalog.assert_relationship(
        test_actor(),
        %{type: "inducer_of", subject_taxon_id: wasp.id, object_gall_id: gall.id},
        confirm(legacy)
      )

    %{quercus: quercus, lobata: lobata, wasp: wasp, gall: gall}
  end

  defp deliver(host_name, rank \\ "species") do
    gall =
      batch()
      |> unique_batch_id()
      |> put_in(["taxa", Access.at(1), "name_as_written"], host_name)
      |> put_in(["taxa", Access.at(1), "rank"], rank)

    package(gall: gall) |> with_review() |> deliver!()
  end

  defp host_item(package),
    do: Enum.find(Import.list_queue_items(package), &(&1.statement_ref == "t2"))

  defp gall_row(package), do: Enum.find(Import.list_batches(package), &(&1.file == "gall.json"))

  defp host_statement(package),
    do:
      package
      |> gall_row()
      |> Import.list_statements()
      |> Enum.find(&(&1.kind == :taxon and &1.ref == "t2"))

  defp synonyms(taxon), do: taxon |> Taxa.list_synonyms() |> Enum.map(& &1.name)

  defp entry_kinds(package_key, since) do
    for e <- Import.list_replay_entries(), e.id > since do
      if e.kind == :queue_decision, do: {e.kind, e.key["package"] == package_key}, else: e.kind
    end
  end

  defp last_entry_id, do: Enum.reduce(Import.list_replay_entries(), 0, &max(&1.id, &2))

  defp valid?(item, decision),
    do: Queue.validate_decision(Ecto.Changeset.change(item), item, decision).valid?

  describe "a plant, with the Source's spelling as its synonym" do
    test "resolves the Host, adds the synonym and frees the gall batch", ctx do
      package = deliver("Quercus lobatus")
      item = host_item(package)
      assert gall_row(package).status == :blocked
      since = last_entry_id()

      decision = %{"taxon_id" => ctx.lobata.id, "add_synonym" => true}

      assert {:ok, %QueueItem{decision: ^decision}} =
               Import.decide_queue_item(test_actor(), item, decision)

      assert "Quercus lobatus" in synonyms(ctx.lobata)
      assert %{resolution: :resolved, taxon_id: id} = host_statement(package)
      assert id == ctx.lobata.id
      assert gall_row(package).status == :ready
      assert entry_kinds(package.key, since) == [:synonym_added, {:queue_decision, true}]
    end

    test "an abbreviated spelling is added in full, under the plant's genus", ctx do
      package = deliver("Q. lobatus")
      item = host_item(package)

      {:ok, _} =
        Import.decide_queue_item(test_actor(), item, %{
          "taxon_id" => ctx.lobata.id,
          "add_synonym" => true
        })

      assert synonyms(ctx.lobata) == ["Quercus lobatus"]
    end

    test "a spelling the plant holds already is not added again", ctx do
      package = deliver("Quercus lobatus")
      {:ok, _} = Import.record_synonym_added(test_actor(), ctx.lobata.id, "Quercus lobatus")

      {:ok, _} =
        Import.decide_queue_item(test_actor(), host_item(package), %{
          "taxon_id" => ctx.lobata.id,
          "add_synonym" => true
        })

      assert synonyms(ctx.lobata) == ["Quercus lobatus"]
    end

    for {name, declared} <- [
          {"the batch", [%{"ref" => "t4", "name_as_written" => "Quercus", "rank" => "genus"}]},
          {"only the document", []}
        ] do
      test "a plant now under another genus is taken when it holds the name, the genus in #{name}",
           ctx do
        moved = plant_fixture(name: "Notholithocarpus lobatus", parent: ctx.quercus)

        for id <- [moved.id, ctx.lobata.id],
            do: {:ok, _} = Import.record_synonym_added(test_actor(), id, "Quercus lobatus")

        gall =
          batch()
          |> unique_batch_id()
          |> put_in(["taxa", Access.at(1), "name_as_written"], "Q. lobatus")
          |> update_in(["taxa"], &(&1 ++ unquote(Macro.escape(declared))))

        doc =
          put_in(
            Gallformers.DoclingFixtures.document(),
            ["texts", Access.at(0), "text"],
            "58 The Galls of Quercus"
          )

        item = package(gall: gall, doc: doc) |> with_review() |> deliver!() |> host_item()
        assert item.kind == :ambiguous_match
        decision = %{"taxon_id" => moved.id, "add_synonym" => true}
        assert {:ok, _} = Import.decide_queue_item(test_actor(), item, decision)
        assert synonyms(moved) == ["Quercus lobatus"]
      end
    end

    test "must be a plant, with add_synonym true", ctx do
      item = host_item(deliver("Quercus lobatus"))

      assert valid?(item, %{"taxon_id" => ctx.lobata.id, "add_synonym" => true})
      assert valid?(item, %{"taxon_id" => ctx.lobata.id})
      refute valid?(item, %{"taxon_id" => ctx.wasp.id, "add_synonym" => true})
      refute valid?(item, %{"taxon_id" => ctx.lobata.id, "add_synonym" => false})
      refute valid?(item, %{"add_synonym" => true})
      refute valid?(item, %{"skip" => true, "add_synonym" => true})

      name = %{item | kind: :unresolved_name, subject: Map.delete(item.subject, "host")}
      assert valid?(name, %{"taxon_id" => ctx.wasp.id, "add_synonym" => true})
      refute valid?(name, %{"taxon_id" => 0, "add_synonym" => true})
      refute valid?(name, %{"wcvp_id" => "500"})
      refute valid?(name, %{"wcvp_id" => "500", "taxon_id" => ctx.lobata.id})
    end
  end

  describe "a name that is no Host, with the Source's spelling as its synonym" do
    # The wasp named `name` (the batch's `t1`), `more` of it declared, and
    # another taxon of the batch `other`.
    defp wasp_item(name, more \\ %{}, other \\ "Torymus") do
      gall =
        batch()
        |> unique_batch_id()
        |> update_in(["taxa", Access.at(0)], &Map.merge(&1, more))
        |> put_in(["taxa", Access.at(0), "name_as_written"], name)
        |> put_in(["taxa", Access.at(2), "name_as_written"], other)

      package = package(gall: gall) |> with_review() |> deliver!()
      Enum.find(Import.list_queue_items(package), &(&1.statement_ref == "t1"))
    end

    defp decide_wasp(item, ctx) do
      decision = %{"taxon_id" => ctx.wasp.id, "add_synonym" => true}
      Import.decide_queue_item(test_actor(), item, decision)
    end

    test "adds it, so the next Source resolves, and Undo takes it back", ctx do
      item = wasp_item("Cynips quercuscalifornica")
      {:ok, item} = decide_wasp(item, ctx)
      assert synonyms(ctx.wasp) == ["Cynips quercuscalifornica"]
      assert wasp_item("Cynips quercuscalifornica") == nil

      {:ok, _} = Import.undo_decision(test_actor(), item)
      assert synonyms(ctx.wasp) == []
    end

    test "writes an abbreviated genus out with the taxon's own", ctx do
      {:ok, _} = decide_wasp(wasp_item("A. quercuscalifornica"), ctx)
      assert synonyms(ctx.wasp) == ["Andricus quercuscalifornica"]
    end

    test "or, under another genus, with the one the batch writes in full", ctx do
      {:ok, _} = decide_wasp(wasp_item("C. quercuscalifornica", %{}, "Cynips"), ctx)
      assert synonyms(ctx.wasp) == ["Cynips quercuscalifornica"]
    end

    test "of two genera of that initial, with the batch's", ctx do
      {:ok, _} = decide_wasp(wasp_item("A. quercuscalifornica", %{}, "Acraspis"), ctx)
      assert synonyms(ctx.wasp) == ["Acraspis quercuscalifornica"]
    end

    test "and never with the name of a taxon above genus" do
      family = taxon_fixture(name: "Zzynipidae", rank: :family, kingdom: "Animalia")
      decision = %{"taxon_id" => family.id, "add_synonym" => true}
      item = wasp_item("Z. quercuscalifornica")
      {:ok, _} = Import.decide_queue_item(test_actor(), item, decision)
      assert synonyms(family) == []
    end

    for name <- ["Cynips sp.", "Cynips sp. A", "Cynips n. sp.", "Cynips cf. alba"] do
      test "adds none for a species left unsettled, #{name}", ctx do
        {:ok, _} = decide_wasp(wasp_item(unquote(name)), ctx)
        assert synonyms(ctx.wasp) == []
      end
    end

    for {name, skip?} <- [{"left out", true}, {"another taxon", false}] do
      test "leaves the answer of another package waiting on the name, there #{name}", ctx do
        other = taxon_fixture(name: "Zzynips alia", kingdom: "Animalia")
        [first, second] = for _ <- 1..2, do: wasp_item("Cynips quercuscalifornica")
        answer = if unquote(skip?), do: %{"skip" => true}, else: %{"taxon_id" => other.id}
        {:ok, _} = Import.decide_queue_item(test_actor(), second, answer)
        {:ok, _} = decide_wasp(first, ctx)

        package = Import.get_package!(second.package_id)
        {:ok, package} = Import.resolve_package(test_actor(), package)

        statement =
          package |> gall_row() |> Import.list_statements() |> Enum.find(&(&1.ref == "t1"))

        if unquote(skip?) do
          assert %{resolution: :unresolved, taxon_id: nil} = statement
          assert "skipped" in statement.flags
        else
          assert {statement.resolution, statement.taxon_id} == {:resolved, other.id}
        end
      end
    end

    for {name, skip?} <- [{"left out", true}, {"another taxon", false}] do
      test "replays with another package waiting on the name, there #{name}", ctx do
        other = taxon_fixture(name: "Zzynips alia", kingdom: "Animalia")

        answer =
          if unquote(skip?),
            do: %{"skip" => true},
            else: %{"taxon_id" => other.id, "add_synonym" => true}

        {entries, _} =
          logged_and_undone(fn ->
            [first, second] = for _ <- 1..2, do: wasp_item("Cynips quercuscalifornica")
            {:ok, _} = decide_wasp(first, ctx)
            {:ok, _} = Import.decide_queue_item(test_actor(), second, answer)
          end)

        assert {:ok, _} = Replay.run(entries, actor: test_actor())
        assert_replays_again(entries, test_actor())
      end
    end

    test "and adds none when no genus of the batch fits", ctx do
      {:ok, item} = decide_wasp(wasp_item("C. quercuscalifornica"), ctx)
      assert item.status == :decided
      assert synonyms(ctx.wasp) == []
    end

    test "adds it in the sense the Source gives it", ctx do
      item = wasp_item("Cynips quercuscalifornica", %{"sensu" => "Weld 1959"})
      {:ok, _} = decide_wasp(item, ctx)

      assert [%{name: "Cynips quercuscalifornica", sensu: "Weld 1959"}] =
               Taxa.list_synonyms(ctx.wasp)
    end

    test "replays, once and again", ctx do
      {entries, _} =
        logged_and_undone(fn ->
          {:ok, _} = decide_wasp(wasp_item("Cynips quercuscalifornica"), ctx)
        end)

      assert {:ok, 3} = Replay.run(entries, actor: test_actor())
      assert synonyms(ctx.wasp) == ["Cynips quercuscalifornica"]
      assert_replays_again(entries, test_actor())
    end
  end

  describe "a plant added from WCVP" do
    test "adds the accepted record under its genus and family, with the spelling as a synonym" do
      package = deliver("Zzyzx wcvponli")
      item = host_item(package)

      assert %{"suggestions" => [%{"wcvp_id" => "500", "action" => "add_from_wcvp"}]} =
               item.proposal

      since = last_entry_id()

      assert {:ok, %QueueItem{decision: decision}} =
               Import.decide_queue_item(test_actor(), item, %{"wcvp_id" => "500"})

      assert [plant_id] = Wcvp.linked_taxon_ids("500")
      assert decision == %{"wcvp_id" => "500", "taxon_id" => plant_id}

      plant = Taxa.get_taxon!(plant_id)
      assert Taxa.accepted_name(plant) == "Zzyzx wcvponly"
      assert plant.kingdom == "Plantae"
      assert synonyms(plant) == ["Zzyzx wcvponli"]

      assert ["Testaceae", "Zzyzx", "Zzyzx wcvponly"] ==
               plant |> Taxa.lineage() |> Enum.map(& &1.name) |> Enum.take(-3)

      assert %{resolution: :resolved, taxon_id: ^plant_id} = host_statement(package)
      assert gall_row(package).status == :ready
      assert List.last(entry_kinds(package.key, since)) == {:queue_decision, true}
      assert :plant_added in entry_kinds(package.key, since)
      assert :synonym_added in entry_kinds(package.key, since)
    end

    test "uses the plant of its name, though another holds it as a synonym", ctx do
      genus = plant_fixture(name: "Zzyzx", rank: :genus)
      {:ok, _} = Import.record_synonym_added(test_actor(), ctx.lobata.id, "Zzyzx wcvponly")
      plant = plant_fixture(name: "Zzyzx wcvponly", parent: genus)
      item = host_item(deliver("Zzyzx wcvponli"))

      # The suggestion says it is held, too.
      assert [%{"wcvp_id" => "500", "taxon_id" => held}] = item.proposal["suggestions"]
      assert held == plant.id

      assert {:ok, %QueueItem{decision: %{"taxon_id" => id}}} =
               Import.decide_queue_item(test_actor(), item, %{"wcvp_id" => "500"})

      assert id == plant.id
    end

    test "uses the plant the tree already links to the record" do
      plant = plant_fixture(name: "Zzyzx wcvponly")

      {:ok, _} =
        Import.record_taxonomy_edit(test_actor(), {:set_wcvp, plant.id, %{wcvp_id: "500"}})

      package = deliver("Zzyzx wcvponli")

      {:ok, item} =
        Import.decide_queue_item(test_actor(), host_item(package), %{"wcvp_id" => "500"})

      assert item.decision["taxon_id"] == plant.id
      assert Wcvp.linked_taxon_ids("500") == [plant.id]
      assert synonyms(plant) == ["Zzyzx wcvponli"]
    end

    test "a synonym adds its accepted record, with that record's native range" do
      package = deliver("Wcvphybridus parentus var. crossus")

      {:ok, item} =
        Import.decide_queue_item(test_actor(), host_item(package), %{"wcvp_id" => "901"})

      plant = Taxa.get_taxon!(item.decision["taxon_id"])
      assert Taxa.accepted_name(plant) == "Wcvphybridus × crossus"
      assert Wcvp.linked_taxon_ids("900") == [plant.id]

      assert [%{code: "US-CA", distribution_type: "native"}] =
               Ranges.get_places_for_taxon_with_precision(plant.id)
    end

    test "a record accepted in itself, though not Accepted, can be added" do
      item = host_item(deliver("Wcvphybridus parentus var. crossus"))

      assert valid?(item, %{"wcvp_id" => "900"})
    end

    # Stephanomeria: the genus record was added as a species of its own
    # name under a genus of that name.
    test "a genus record adds the genus, under its family" do
      package = deliver("Wcvpgenerus", "genus")
      item = host_item(package)

      assert [%{"wcvp_id" => "920", "action" => "add_from_wcvp"}] = item.proposal["suggestions"]

      {:ok, item} = Import.decide_queue_item(test_actor(), item, %{"wcvp_id" => "920"})

      genus = Taxa.get_taxon!(item.decision["taxon_id"])
      assert genus.rank == :genus
      assert Taxa.accepted_name(genus) == "Wcvpgenerus"
      assert [%{status: :accepted, authorship: "Nutt."}] = genus.names

      assert [%{name: "Generaceae", rank: :family}, %{name: "Wcvpgenerus", rank: :genus}] =
               genus |> Taxa.lineage() |> Enum.take(-2)

      assert {:ok, %{id: id}} = Taxa.resolve_name("Wcvpgenerus", kingdom: "Plantae")
      assert id == genus.id
      assert Wcvp.linked_taxon_ids("920") == [genus.id]
      assert [%{code: "US-CA"}] = Ranges.get_places_for_taxon_with_precision(genus.id)
      assert synonyms(genus) == []
      assert %{resolution: :resolved, taxon_id: ^id} = host_statement(package)
    end

    test "a genus record uses the genus the tree holds, not a species of its name" do
      family = plant_fixture(name: "Generaceae", rank: :family)
      genus = plant_fixture(name: "Wcvpgenerus", rank: :genus, parent: family)
      plant_fixture(name: "Wcvpgenerus", rank: :species, parent: genus)
      package = deliver("Wcvpgeneros", "genus")

      {:ok, item} =
        Import.decide_queue_item(test_actor(), host_item(package), %{"wcvp_id" => "920"})

      assert item.decision["taxon_id"] == genus.id
      assert synonyms(genus) == ["Wcvpgeneros"]
    end

    test "a name WCVP leaves unplaced is added, for its synonym too, without a range" do
      item = host_item(deliver("Wcvpunplacedus vagus var. alter"))
      assert valid?(item, %{"wcvp_id" => "902"})

      {:ok, item} = Import.decide_queue_item(test_actor(), item, %{"wcvp_id" => "903"})

      plant = Taxa.get_taxon!(item.decision["taxon_id"])
      assert item.decision == %{"wcvp_id" => "903", "taxon_id" => plant.id}
      assert Taxa.accepted_name(plant) == "Wcvpunplacedus vagus"
      assert synonyms(plant) == ["Wcvpunplacedus vagus var. alter"]
      assert Wcvp.linked_taxon_ids("902") == [plant.id]
      assert Ranges.get_places_for_taxon_with_precision(plant.id) == []
    end

    test "a name WCVP gives no plant for cannot be added" do
      item = host_item(deliver("Wcvpunplacedus vagus var. alter"))

      refute valid?(item, %{"wcvp_id" => "911"})
    end

    test "of two plants of the record's name, one must be picked" do
      for _ <- 1..2, do: plant_fixture(name: "Zzyzx wcvponly")
      item = host_item(deliver("Zzyzx wcvponli"))

      refute valid?(item, %{"wcvp_id" => "500"})
    end

    test "a name held only as another plant's synonym is added as WCVP's plant", ctx do
      {:ok, _} = Import.record_synonym_added(test_actor(), ctx.lobata.id, "Zzyzx wcvponly")
      item = host_item(deliver("Zzyzx wcvponli"))

      assert [%{"taxon_id" => held}, %{"action" => "add_from_wcvp"}] =
               item.proposal["suggestions"]

      assert held == ctx.lobata.id
      {:ok, item} = Import.decide_queue_item(test_actor(), item, %{"wcvp_id" => "500"})
      assert Wcvp.linked_taxon_ids("500") == [item.decision["taxon_id"]]
      refute item.decision["taxon_id"] == ctx.lobata.id
    end

    test "replays an unplaced plant's decision" do
      {entries, _} =
        logged_and_undone(fn ->
          item = host_item(deliver("Wcvpunplacedus vagus var. alter"))
          {:ok, _} = Import.decide_queue_item(test_actor(), item, %{"wcvp_id" => "903"})
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert [plant_id] = Wcvp.linked_taxon_ids("902")
      assert synonyms(Taxa.get_taxon!(plant_id)) == ["Wcvpunplacedus vagus var. alter"]
      assert_replays_again(entries, test_actor())
    end

    test "needs a WCVP record, for a Host" do
      item = host_item(deliver("Zzyzx wcvponli"))

      assert valid?(item, %{"wcvp_id" => "500"})
      refute valid?(item, %{"wcvp_id" => "no such record"})
      refute valid?(item, %{"wcvp_id" => 500})

      name = %{item | kind: :unresolved_name, subject: Map.delete(item.subject, "host")}
      refute valid?(name, %{"wcvp_id" => "500"})
    end
  end

  describe "a new plant, made by hand" do
    setup ctx do
      new = %{
        "new" => true,
        "parent_id" => ctx.quercus.id,
        "range" => [{place_id("US-CA"), "exact", "native"}]
      }

      Map.put(ctx, :new, new)
    end

    defp message(item, decision) do
      assert {:error, changeset} = Import.decide_queue_item(test_actor(), item, decision)
      {message, _} = changeset.errors[:decision]
      message
    end

    test "is made with its Host range and answers the Host; Undo takes it back", ctx do
      package = deliver("Quercus zzignota")
      item = host_item(package)

      assert {:ok, %QueueItem{decision: decision} = item} =
               Import.decide_queue_item(test_actor(), item, ctx.new)

      assert %{"new" => true, "parent_id" => _, "taxon_id" => id} = decision
      refute is_map_key(decision, "range")
      plant = Taxa.get_taxon!(id)
      assert Taxa.accepted_name(plant) == "Quercus zzignota"

      assert {plant.rank, plant.kingdom, plant.parent_id} ==
               {:species, "Plantae", ctx.quercus.id}

      assert [%{code: "US-CA", precision: "exact"}] =
               Ranges.get_places_for_taxon_with_precision(id)

      assert synonyms(plant) == []
      assert %{taxon_id: ^id} = host_statement(package)
      assert gall_row(package).status == :ready

      assert {:ok, %QueueItem{status: :open}} = Import.undo_decision(test_actor(), item)
      assert Taxa.get_taxon(id) == nil
      assert gall_row(package).status == :blocked
    end

    test "takes the name and rank given, the Source's spelling its synonym", ctx do
      item = host_item(deliver("Q. zzignotus"))
      new = Map.merge(ctx.new, %{"name" => "Quercus zzignota var. nova", "rank" => "variety"})
      {:ok, %{decision: %{"taxon_id" => id}}} = Import.decide_queue_item(test_actor(), item, new)

      plant = Taxa.get_taxon!(id)
      assert {Taxa.accepted_name(plant), plant.rank} == {"Quercus zzignota var. nova", :variety}
      assert synonyms(plant) == ["Quercus zzignotus"]
    end

    test "under another genus than the Source abbreviates, takes no synonym", ctx do
      item = host_item(deliver("Z. zzignotus"))
      new = Map.put(ctx.new, "name", "Quercus zzignota")
      {:ok, %{decision: %{"taxon_id" => id}}} = Import.decide_queue_item(test_actor(), item, new)
      assert synonyms(Taxa.get_taxon!(id)) == []
    end

    test "from a log older than creating at once, is taken as it was decided", ctx do
      item = host_item(deliver("Q. zzignota"))
      name = %{item | kind: :unresolved_name}
      new = %{"new" => true, "parent_id" => ctx.quercus.id}

      assert %{valid?: true} =
               Queue.validate_decision(Ecto.Changeset.change(name), name, new, create: false)
    end

    test "is refused at species rank or below without its Host range", ctx do
      item = host_item(deliver("Quercus zzignota"))
      assert message(item, Map.delete(ctx.new, "range")) =~ "range entry"
      assert message(item, %{ctx.new | "range" => []}) =~ "range entry"
    end

    test "is refused for a plant held, though the Source uses the name in its own sense", ctx do
      gall =
        batch()
        |> unique_batch_id()
        |> put_in(["taxa", Access.at(1), "name_as_written"], "Quercus lobata")
        |> put_in(["taxa", Access.at(1), "sensu"], "Smith")

      item = host_item(package(gall: gall) |> with_review() |> deliver!())
      assert message(item, ctx.new) =~ "already holds"
    end

    test "above species rank takes no range", ctx do
      item = host_item(deliver("Zzquercus", "genus"))
      family = plant_fixture(name: "Zzfagaceae", rank: :family)
      new = %{"new" => true, "parent_id" => family.id}
      assert message(item, Map.put(new, "range", ctx.new["range"])) =~ "species rank"

      assert {:ok, %{decision: %{"taxon_id" => id}}} =
               Import.decide_queue_item(test_actor(), item, new)

      assert %{rank: :genus, kingdom: "Plantae"} = Taxa.get_taxon!(id)
    end

    test "needs a plant above it, and a name in full", ctx do
      item = host_item(deliver("Q. zzignota"))
      assert message(item, ctx.new) =~ "genus in full"
      named = Map.put(ctx.new, "name", "Quercus zzignota")
      assert message(item, Map.delete(named, "parent_id")) =~ "parent"
      torymus = Taxa.get_taxon!(elem(Taxa.resolve_name("Torymus"), 1).id)
      assert message(item, %{named | "parent_id" => torymus.id}) =~ "plant"
      assert message(item, %{named | "name" => "Quercus sp."}) =~ "no species"
      assert message(item, %{named | "name" => "Quercus lobata"}) =~ "already holds"
    end

    test "a genus the tree doesn't hold is added too, placed under the parent given", ctx do
      family = plant_fixture(name: "Zzfagaceae", rank: :family)
      package = deliver("Zzquercia nova")
      item = host_item(package)
      new = ctx.new |> Map.delete("parent_id") |> Map.put("genus", %{"parent_id" => family.id})

      assert {:ok, %QueueItem{decision: %{"taxon_id" => id}} = item} =
               Import.decide_queue_item(test_actor(), item, new)

      plant = Taxa.get_taxon!(id)
      genus = Taxa.get_taxon!(plant.parent_id)
      assert {Taxa.accepted_name(plant), plant.rank} == {"Zzquercia nova", :species}

      assert {Taxa.accepted_name(genus), genus.rank, genus.kingdom, genus.parent_id} ==
               {"Zzquercia", :genus, "Plantae", family.id}

      assert Ranges.get_places_for_taxon_with_precision(genus.id) == []

      # Undo takes both back.
      assert {:ok, %QueueItem{status: :open}} = Import.undo_decision(test_actor(), item)
      assert Taxa.get_taxon(id) == nil
      assert Taxa.get_taxon(genus.id) == nil
    end

    test "a genus to add needs a parent above it, the name's genus unheld, and no parent_id",
         ctx do
      family = plant_fixture(name: "Zzfagaceae", rank: :family)
      item = host_item(deliver("Zzquercia nova"))
      new = Map.delete(ctx.new, "parent_id")
      genus = &Map.put(new, "genus", &1)

      assert message(item, genus.(%{"parent_id" => family.id, "x" => 1})) =~ "genus"
      assert message(item, genus.(%{"parent_id" => ctx.quercus.id})) =~ "rank above"

      assert message(item, Map.put(genus.(%{"parent_id" => family.id}), "parent_id", 1)) =~
               "parent_id or genus"

      wasps = taxon_fixture(name: "Zztorymidae", rank: :family, kingdom: "Animalia")
      assert message(item, genus.(%{"parent_id" => wasps.id})) =~ "plant"

      held = host_item(deliver("Quercus zzignota"))
      assert message(held, genus.(%{"parent_id" => family.id})) =~ "already holds the genus"

      genus_item = host_item(deliver("Zzquercus", "genus"))
      assert message(genus_item, genus.(%{"parent_id" => family.id})) =~ "below a genus"
    end

    test "a genus added with it replays, once and again", ctx do
      family = plant_fixture(name: "Zzfagaceae", rank: :family)
      package = deliver("Zzquercia nova")

      new =
        ctx.new |> Map.delete("parent_id") |> Map.put("genus", %{"parent_id" => family.id})

      {entries, _} =
        logged_and_undone(fn ->
          {:ok, _} = Import.decide_queue_item(test_actor(), host_item(package), new)
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      {:ok, %{id: id}} = Taxa.resolve_name("Zzquercia nova")
      {:ok, %{id: genus_id}} = Taxa.resolve_name("Zzquercia")
      assert Taxa.get_taxon!(id).parent_id == genus_id
      assert Taxa.get_taxon!(genus_id).parent_id == family.id
      assert_replays_again(entries, test_actor())
    end

    test "replays, once and again", ctx do
      package = deliver("Quercus zzignota")

      {entries, after_decision} =
        logged_and_undone(fn ->
          {:ok, _} = Import.decide_queue_item(test_actor(), host_item(package), ctx.new)
          host_statement(package).resolution
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      {:ok, %{id: id}} = Taxa.resolve_name("Quercus zzignota")
      assert %{taxon_id: ^id, resolution: ^after_decision} = host_statement(package)
      assert [%{code: "US-CA"}] = Ranges.get_places_for_taxon_with_precision(id)
      assert_replays_again(entries, test_actor())
    end
  end

  describe "a Host declared by its common name (d213 Task 6)" do
    defp deliver_common(name) do
      gall =
        batch()
        |> unique_batch_id()
        |> put_in(["taxa", Access.at(1)], %{
          "ref" => "t2",
          "name_as_written" => name,
          "common_name" => true
        })

      package(gall: gall) |> with_review() |> deliver!()
    end

    test "a plant resolves the Host, without a synonym unless asked", ctx do
      package = deliver_common("the valley oak")
      item = host_item(package)
      assert %QueueItem{kind: :unresolved_host, subject: %{"common_name" => true}} = item
      assert gall_row(package).status == :blocked

      decision = %{"taxon_id" => ctx.lobata.id}

      assert {:ok, %QueueItem{decision: ^decision}} =
               Import.decide_queue_item(test_actor(), item, decision)

      assert synonyms(ctx.lobata) == []
      assert %{resolution: :resolved, taxon_id: id} = host_statement(package)
      assert id == ctx.lobata.id
      assert gall_row(package).status == :ready
    end

    test "only the genus puts the Host statements on the genus", ctx do
      package = deliver_common("the valley oak")
      decision = %{"taxon_id" => ctx.quercus.id}

      assert {:ok, _} = Import.decide_queue_item(test_actor(), host_item(package), decision)
      assert synonyms(ctx.quercus) == []
      assert %{resolution: :resolved, taxon_id: id} = host_statement(package)
      assert id == ctx.quercus.id
      assert gall_row(package).status == :ready
    end

    test "a section of the genus puts the Host statements on the section", ctx do
      {:ok, _} = Taxa.add_common_name(test_actor(), ctx.quercus, "Oaks")
      lobatae = plant_fixture(name: "Lobatae", rank: :section, parent: ctx.quercus)
      white = plant_fixture(name: "Quercus", rank: :section, parent: ctx.quercus)
      package = deliver_common("an unknown oak")
      item = host_item(package)

      assert item.proposal["genus"] == %{"taxon_id" => ctx.quercus.id, "name" => "Quercus"}

      assert Enum.map(item.proposal["sections"], & &1["taxon_id"]) == [lobatae.id, white.id]

      decision = %{"taxon_id" => lobatae.id}

      assert {:ok, %QueueItem{decision: ^decision}} =
               Import.decide_queue_item(test_actor(), item, decision)

      assert synonyms(lobatae) == []
      assert %{resolution: :resolved, taxon_id: id} = host_statement(package)
      assert id == lobatae.id
      assert gall_row(package).status == :ready
    end

    test "a new plant needs its name given, and takes the common name as its synonym", ctx do
      new = %{
        "new" => true,
        "parent_id" => ctx.quercus.id,
        "range" => [{place_id("US-CA"), "exact", "native"}]
      }

      item = host_item(deliver_common("the valley oak"))
      assert {:error, changeset} = Import.decide_queue_item(test_actor(), item, new)
      assert elem(changeset.errors[:decision], 0) =~ "common name"

      {:ok, %{decision: %{"taxon_id" => id}}} =
        Import.decide_queue_item(
          test_actor(),
          item,
          Map.merge(new, %{"name" => "Quercus zzignota", "rank" => "species"})
        )

      assert synonyms(Taxa.get_taxon!(id)) == ["the valley oak"]
    end

    test "a common name is added as a synonym only to a species", ctx do
      item = host_item(deliver_common("the valley oak"))

      assert valid?(item, %{"taxon_id" => ctx.lobata.id})
      assert valid?(item, %{"taxon_id" => ctx.lobata.id, "add_synonym" => true})

      decision = %{"taxon_id" => ctx.quercus.id, "add_synonym" => true}
      assert {:ok, _} = Import.decide_queue_item(test_actor(), item, decision)
      assert synonyms(ctx.quercus) == []
    end

    test "a species the curator maps it to takes it as a synonym, Undo taking it back", ctx do
      package = deliver_common("the valley oak")
      item = host_item(package)
      decision = %{"taxon_id" => ctx.lobata.id, "add_synonym" => true}

      assert {:ok, decided} = Import.decide_queue_item(test_actor(), item, decision)
      assert synonyms(ctx.lobata) == ["the valley oak"]
      assert NameDecisions.taxon(item, ctx.lobata.id) == decision

      assert {:ok, _} = Import.undo_decision(test_actor(), decided)
      assert synonyms(ctx.lobata) == []
    end

    test "a plant added from WCVP takes the common name as its synonym" do
      package = deliver_common("the zzyzx bush")

      {:ok, item} =
        Import.decide_queue_item(test_actor(), host_item(package), %{"wcvp_id" => "500"})

      plant = Taxa.get_taxon!(item.decision["taxon_id"])
      assert Taxa.accepted_name(plant) == "Zzyzx wcvponly"
      assert synonyms(plant) == ["the zzyzx bush"]
      assert %{resolution: :resolved} = host_statement(package)
    end
  end

  describe "replay" do
    test "both decisions replay to the same plants, synonyms and resolutions", ctx do
      lobatus = deliver("Quercus lobatus")
      wcvp = deliver("Zzyzx wcvponli")

      {entries, after_decisions} =
        logged_and_undone(fn ->
          {:ok, _} =
            Import.decide_queue_item(test_actor(), host_item(lobatus), %{
              "taxon_id" => ctx.lobata.id,
              "add_synonym" => true
            })

          {:ok, _} =
            Import.decide_queue_item(test_actor(), host_item(wcvp), %{"wcvp_id" => "500"})

          snapshot([lobatus, wcvp])
        end)

      assert snapshot([lobatus, wcvp]) != after_decisions
      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert_replays_again(entries, test_actor())
      assert snapshot([lobatus, wcvp]) == after_decisions
    end

    test "a decision whose synonym, replayed first, already resolves the Host is done", ctx do
      package = deliver("Quercus lobatus")

      {entries, _} =
        logged_and_undone(fn ->
          Import.decide_queue_item(test_actor(), host_item(package), %{
            "taxon_id" => ctx.lobata.id,
            "add_synonym" => true
          })
        end)

      [synonym, decision] = entries
      assert {:ok, 1} = Replay.run([synonym], actor: test_actor())
      assert_replays_again([synonym], test_actor())
      # Resolved again before the decision replays, the Host needs no one.
      {:ok, package} = Import.resolve_package(test_actor(), package)
      assert host_item(package) == nil

      assert {:ok, 1} = Replay.run([decision], actor: test_actor())
      assert_replays_again([decision], test_actor())
      assert %{resolution: :resolved, taxon_id: id} = host_statement(package)
      assert id == ctx.lobata.id
    end

    test "a genus record's decision replays to the genus, again and again" do
      package = deliver("Wcvpgenerus", "genus")

      {entries, _} =
        logged_and_undone(fn ->
          Import.decide_queue_item(test_actor(), host_item(package), %{"wcvp_id" => "920"})
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert_replays_again(entries, test_actor())
      assert_genus_host(package)
    end

    # The log the old bug left (Stephanomeria, a cutover rehearsal): the
    # genus record added as a species of the genus's name, under a genus
    # made for it, its range and link on the species, and the decision
    # naming the species.
    test "a log of the genus record added as a species replays to the genus, no species made" do
      package = deliver("Wcvpgenerus", "genus")
      {tree, [decision]} = Enum.split(old_genus_log(package), -1)

      assert {:ok, 5} = Replay.run(tree, actor: test_actor())
      assert_replays_again(tree, test_actor())
      {:ok, package} = Import.resolve_package(test_actor(), package)
      assert host_item(package) == nil

      assert {:ok, 1} = Replay.run([decision], actor: test_actor())
      assert_replays_again(tree ++ [decision], test_actor())
      assert_genus_host(package)
    end

    test "a log of the genus record added as a species decides the open Host on the genus" do
      package = deliver("Wcvpgenerus", "genus")
      entries = old_genus_log(package)

      assert {:ok, 6} = Replay.run(entries, actor: test_actor())
      assert_replays_again(entries, test_actor())
      assert_genus_host(package)
    end
  end

  defp old_genus_log(package) do
    statement = host_statement(package)
    batch = gall_row(package)
    species = %{"name" => "Wcvpgenerus", "rank" => "species", "kingdom" => "Plantae"}
    genus = %{"name" => "Wcvpgenerus", "rank" => "genus", "kingdom" => "Plantae"}
    family = %{"name" => "Generaceae", "rank" => "family", "kingdom" => "Plantae"}
    place = %{"code" => "US-CA", "precision" => "exact", "distribution_type" => "native"}

    [
      {:taxonomy_edit, %{"op" => "create_taxon", "name" => "Generaceae", "rank" => "family"},
       %{"parent" => nil, "kingdom" => "Plantae", "origin" => "powo"}},
      {:taxonomy_edit, %{"op" => "create_taxon", "name" => "Wcvpgenerus", "rank" => "genus"},
       %{"parent" => family, "kingdom" => "Plantae", "origin" => "powo"}},
      {:plant_added, %{"name" => "Wcvpgenerus", "rank" => "species"},
       %{"parent" => genus, "authorship" => "Nutt."}},
      {:taxonomy_edit, %{"op" => "set_host_range", "taxon" => species}, %{"places" => [place]}},
      {:taxonomy_edit, %{"op" => "set_wcvp", "taxon" => species},
       %{
         "wcvp_id" => "920",
         "powo_id" => "urn:lsid:ipni.org:names:test920",
         "wcvp_synced_at" => "2026-11-05T00:59:09Z"
       }},
      {:queue_decision,
       %{
         "kind" => "unresolved_host",
         "package" => package.key,
         "batch_id" => batch.producer_batch_id,
         "statement_ref" => statement.ref
       }, %{"decision" => %{"taxon" => species, "wcvp_id" => "920"}}}
    ]
    |> Enum.map(fn {kind, key, payload} -> %{kind: kind, key: key, payload: payload} end)
  end

  # The Host on the genus Wcvpgenerus, under its family, with the record's
  # range and link; no species of its name.
  defp assert_genus_host(package) do
    assert {:ok, genus_id} =
             StableRef.resolve_taxon(%{
               "name" => "Wcvpgenerus",
               "rank" => "genus",
               "kingdom" => "Plantae"
             })

    assert %{resolution: :resolved, taxon_id: ^genus_id} = host_statement(package)
    assert Taxa.resolve_name("Wcvpgenerus", rank: :species) == :none
    assert Wcvp.linked_taxon_ids("920") == [genus_id]
    assert [%{code: "US-CA"}] = Ranges.get_places_for_taxon_with_precision(genus_id)

    assert [%{name: "Generaceae", rank: :family}, %{name: "Wcvpgenerus", rank: :genus}] =
             genus_id |> Taxa.lineage() |> Enum.take(-2)
  end

  defp snapshot(packages) do
    for package <- packages do
      statement = host_statement(package)
      taxon = statement.taxon_id && Taxa.get_taxon!(statement.taxon_id)

      {statement.resolution, taxon && Taxa.accepted_name(taxon),
       taxon && Enum.sort(synonyms(taxon)),
       Enum.map(Import.list_queue_items(package, status: :all), &{&1.statement_ref, &1.status})}
    end
  end
end
