defmodule Gallformers.Import.InatDecisionsTest do
  @moduledoc """
  A question answered with a taxon from iNaturalist
  (`Gallformers.Import.decide_with_inat_taxon/5`): the import is part of the
  decision, so a refused one leaves nothing, Undo takes the import back,
  and replay makes both again.

  Not async: packages create Sources (unique titles) and the Catalog
  vocabularies are loaded.
  """
  use Gallformers.DataCase, async: false

  import Gallformers.CatalogFixtures
  import Gallformers.ImportFixtures
  import Gallformers.INaturalistFixtures
  import Gallformers.TaxaFixtures

  alias Gallformers.Import
  alias Gallformers.Import.QueueItem
  alias Gallformers.Import.Replay
  alias Gallformers.Sources
  alias Gallformers.Taxa

  setup :audit_test_metadata

  setup do
    load_vocab!()
    :ok
  end

  defp item(ref, change \\ & &1) do
    gall = batch() |> unique_batch_id() |> change.()
    package = package(gall: gall) |> with_review() |> deliver!()
    Enum.find(Import.list_queue_items(package), &(&1.statement_ref == ref))
  end

  defp host_item, do: item("t2", &put_in(&1, host_name(), "Rubus pensilvanicus"))
  defp host_name, do: ["taxa", Access.at(1), "name_as_written"]

  defp choices(plan, names) do
    keys = for c <- plan.children, c.name in names, do: c.key
    %{ticked: MapSet.union(plan.ticked, MapSet.new(keys)), rank: nil, authorship: %{}}
  end

  defp decide(item, plan, choices, decision \\ &%{"taxon_id" => &1, "add_synonym" => true}),
    do: Import.decide_with_inat_taxon(test_actor(), item, plan, choices, decision)

  defp deny!(item) do
    {:ok, _} = Import.deny_package(test_actor(), Import.get_package!(item.package_id), "No.")
  end

  # What the tree and its Facts hold, without the rows' own IDs and dates.
  defp tree do
    for {table, columns} <- [
          {"taxa", "id, parent_id, rank::text, kingdom, origin::text"},
          {"taxon_names", "taxon_id, name, status::text, sensu, authorship"},
          {"taxon_common_names", "taxon_id, name"},
          {"taxon_inaturalist", "taxon_id, inat_id"},
          {"facts", "id, kind, standing::text"},
          {"attributions", "id, fact_id, source_id"}
        ],
        into: %{} do
      {table, Enum.sort(Repo.query!("SELECT #{columns} FROM #{table}").rows)}
    end
  end

  defp plant_tree do
    rosaceae = plant_fixture(rank: :family, name: "Rosaceae")
    rubus = plant_fixture(rank: :genus, name: "Rubus", parent: rosaceae)
    %{rubus: rubus, frondosus: plant_fixture(name: "Rubus frondosus", parent: rubus)}
  end

  defp animal_tree do
    legacy = Sources.get_legacy_data_source()
    diptera = taxon_fixture(rank: :order, name: "Diptera", kingdom: "Animalia")
    elsewhere = taxon_fixture(rank: :family, name: "Elsewhereidae", kingdom: "Animalia")
    pipizinae = taxon_fixture(rank: :subfamily, name: "Pipizinae", parent: elsewhere)

    for t <- [diptera, elsewhere, pipizinae], t = Taxa.get_taxon!(t.id) do
      from = %{source_id: legacy.id, stance: :confirm, stated: nil}
      key = %{taxon_id: t.id, parent_id: t.parent_id}
      {:ok, _} = Taxa.assert_placement(test_actor(), key, from)
      name = %{taxon_id: t.id, name: Taxa.accepted_name(t), rank: t.rank}
      {:ok, _} = Taxa.assert_name(test_actor(), name, from)
    end

    %{elsewhere: elsewhere, pipizinae: pipizinae}
  end

  describe "a Host answered with a plant from iNaturalist" do
    setup do
      tree = plant_tree()
      plan = Import.plan_inat_taxon(inat_taxon(1_449_402), "Rubus pensilvanicus")
      Map.put(tree, :plan, plan)
    end

    test "brings it in and answers with it; Undo takes both back", ctx do
      item = host_item()
      before = tree()

      assert {:ok, [%QueueItem{status: :decided, decision: decision} = item]} =
               decide(item, ctx.plan, choices(ctx.plan, ["Rubus argutus", "Rubus frondosus"]))

      {:ok, arguti} = Taxa.resolve_name("Arguti")
      assert decision == %{"taxon_id" => arguti.id, "add_synonym" => true}
      assert Taxa.get_taxon!(ctx.frondosus.id).parent_id == arguti.id

      assert {:ok, %QueueItem{status: :open}} = Import.undo_decision(test_actor(), item)
      assert tree() == before
    end

    test "Undo takes it back when the answer itself changes nothing in the tree", ctx do
      item = host_item()
      before = tree()
      {:ok, [item]} = decide(item, ctx.plan, choices(ctx.plan, []), &%{"taxon_id" => &1})
      assert {:ok, %QueueItem{status: :open}} = Import.undo_decision(test_actor(), item)
      assert tree() == before
    end

    test "a refused answer leaves nothing", ctx do
      item = host_item()
      before = tree()
      logged = length(Import.list_replay_entries())

      assert {:error, %Ecto.Changeset{}} =
               decide(item, ctx.plan, choices(ctx.plan, []), fn _id -> %{"nonsense" => true} end)

      assert tree() == before
      assert length(Import.list_replay_entries()) == logged
      assert Import.get_queue_item!(item.id).status == :open
    end

    test "a refused import leaves the question open", ctx do
      item = host_item()
      plan = %{ctx.plan | active?: false}
      assert {:error, :inactive} = decide(item, plan, choices(plan, []))
      assert Import.get_queue_item!(item.id).status == :open
    end

    test "replays, once and again, and so does its undo", ctx do
      work = fn undo? ->
        {entries, _} =
          logged_and_undone(fn ->
            {:ok, [item]} =
              decide(host_item(), ctx.plan, choices(ctx.plan, ["Rubus frondosus"]))

            if undo?, do: {:ok, _} = Import.undo_decision(test_actor(), item)
          end)

        entries
      end

      before = tree()
      {done, undone} = {work.(false), work.(true)}

      assert {:ok, _} = Replay.run(undone, actor: test_actor())
      assert tree() == before
      assert_replays_again(undone, test_actor())

      assert {:ok, _} = Replay.run(done, actor: test_actor())
      assert {:ok, arguti} = Taxa.resolve_name("Arguti")
      assert Taxa.get_taxon!(ctx.frondosus.id).parent_id == arguti.id
      assert_replays_again(done, test_actor())
    end

    test "is taken back when the package is denied", ctx do
      item = host_item()
      {:ok, _} = decide(item, ctx.plan, choices(ctx.plan, []))
      deny!(item)
      assert Taxa.resolve_name("Arguti") == :none
    end

    test "is taken back whole when the package is denied, a plant it moved too, and replays so",
         ctx do
      before = tree()

      {entries, denied} =
        logged_and_undone(fn ->
          item = host_item()
          {:ok, _} = decide(item, ctx.plan, choices(ctx.plan, ["Rubus frondosus"]))
          deny!(item)
          tree()
        end)

      assert denied == before
      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert tree() == before
      assert_replays_again(entries, test_actor())
      assert tree() == before
    end

    # A second import in a lineage: every rank held is linked already, so it
    # only makes taxa.
    test "goes or stays whole when it only made taxa", ctx do
      for r <- ctx.plan.lineage, r.held, do: Taxa.set_inat(test_actor(), r.held.id, r.inat_id)
      plan = Import.plan_inat_taxon(inat_taxon(1_449_402), "Rubus pensilvanicus")
      before = tree()

      item = host_item()
      {:ok, _} = decide(item, plan, choices(plan, ["Rubus argutus"]))
      deny!(item)
      assert tree() == before

      item = host_item()
      {:ok, _} = decide(item, plan, choices(plan, ["Rubus argutus"]))
      {:ok, arguti} = Taxa.resolve_name("Arguti")
      kept = tree()
      other = item("t2", &put_in(&1, host_name(), "Rubus nescius"))
      {:ok, _} = Import.decide_queue_item(test_actor(), other, %{"taxon_id" => arguti.id})
      deny!(item)
      assert tree() == kept
    end

    test "stays whole when the package is denied but another names it", ctx do
      item = host_item()
      {:ok, _} = decide(item, ctx.plan, choices(ctx.plan, ["Rubus frondosus"]))
      {:ok, arguti} = Taxa.resolve_name("Arguti")
      kept = tree()
      logged = Import.list_replay_entries()
      other = item("t2", &put_in(&1, host_name(), "Rubus nescius"))
      {:ok, _} = Import.decide_queue_item(test_actor(), other, %{"taxon_id" => arguti.id})
      deny!(item)

      assert tree() == kept
      new = Enum.map(Import.list_replay_entries() -- logged, & &1.kind)
      assert new == [:package_delivered, :queue_decision, :package_denied]
    end

    test "a group's decisions are undone together", ctx do
      items =
        for name <- ["Rubus unus", "Rubus duo"], do: item("t2", &put_in(&1, host_name(), name))

      before = tree()
      [first, second] = items
      {:ok, [first]} = decide(first, ctx.plan, choices(ctx.plan, []))
      {:ok, arguti} = Taxa.resolve_name("Arguti")
      {:ok, second} = Import.decide_queue_item(test_actor(), second, %{"taxon_id" => arguti.id})

      assert {:ok, [%{id: a, status: :open}, %{id: b, status: :open}]} =
               Import.undo_decisions(test_actor(), [first, second])

      assert {a, b} == {first.id, second.id}
      assert tree() == before
    end
  end

  describe "another name answered with an animal from iNaturalist" do
    setup do
      tree = animal_tree()
      Map.put(tree, :plan, Import.plan_inat_taxon(inat_taxon(49_995), "Syrphidae"))
    end

    test "Undo takes iNaturalist's statements back with the taxa", ctx do
      item = item("t3")
      before = tree()

      assert {:ok, [item]} =
               decide(item, ctx.plan, choices(ctx.plan, ["Syrphinae", "Pipizinae"]))

      {:ok, syrphidae} = Taxa.resolve_name("Syrphidae")
      assert Taxa.get_taxon!(ctx.pipizinae.id).parent_id == syrphidae.id

      assert {:ok, %QueueItem{status: :open}} = Import.undo_decision(test_actor(), item)
      assert tree() == before
      assert Taxa.Sync.check() |> Enum.filter(&(&1.taxon_id == ctx.pipizinae.id)) == []
    end

    # One a pending package's decision made, say: only the tree places it.
    test "Undo puts back a moved animal no other statement places", ctx do
      bare = taxon_fixture(rank: :subfamily, name: "Syrphinae", parent: ctx.elsewhere)
      plan = Import.plan_inat_taxon(inat_taxon(49_995), "Syrphidae")
      item = item("t3")
      before = tree()
      {:ok, [item]} = decide(item, plan, choices(plan, ["Syrphinae"]))
      refute Taxa.get_taxon!(bare.id).parent_id == ctx.elsewhere.id

      assert {:ok, %QueueItem{status: :open}} = Import.undo_decision(test_actor(), item)
      assert tree() == before
    end

    test "is taken back whole when the package is denied, and replays so", ctx do
      before = tree()

      {entries, denied} =
        logged_and_undone(fn ->
          item = item("t3")
          {:ok, _} = decide(item, ctx.plan, choices(ctx.plan, ["Pipizinae"]))
          deny!(item)
          tree()
        end)

      assert denied == before
      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert tree() == before
      assert_replays_again(entries, test_actor())
    end

    test "replays, once and again, and so does its undo", ctx do
      work = fn undo? ->
        {entries, _} =
          logged_and_undone(fn ->
            {:ok, [item]} = decide(item("t3"), ctx.plan, choices(ctx.plan, ["Pipizinae"]))
            if undo?, do: {:ok, _} = Import.undo_decision(test_actor(), item)
          end)

        entries
      end

      {done, undone} = {work.(false), work.(true)}

      assert {:ok, _} = Replay.run(undone, actor: test_actor())
      assert Taxa.resolve_name("Syrphidae") == :none
      assert Taxa.get_taxon!(ctx.pipizinae.id).parent_id == ctx.elsewhere.id
      assert_replays_again(undone, test_actor())

      assert {:ok, _} = Replay.run(done, actor: test_actor())
      assert {:ok, syrphidae} = Taxa.resolve_name("Syrphidae")
      assert Taxa.get_taxon!(ctx.pipizinae.id).parent_id == syrphidae.id
      assert_replays_again(done, test_actor())
    end
  end
end
