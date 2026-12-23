defmodule Gallformers.Import.NewNameDecisionsTest do
  @moduledoc """
  A name decided new creates its taxon when it is decided: usable at once,
  taken back by Undo and by denying the package, and the Source's own
  statements about it accepted when the package is approved.

  Not async: packages create Sources (unique titles) and the Catalog
  vocabularies are loaded.
  """
  use Gallformers.DataCase, async: false

  import Gallformers.CatalogFixtures
  import Gallformers.ImportFixtures
  import Gallformers.TaxaFixtures

  alias Gallformers.Facts
  alias Gallformers.Import
  alias Gallformers.Import.QueueItem
  alias Gallformers.Import.Replay
  alias Gallformers.Taxa

  setup :audit_test_metadata

  setup do
    load_vocab!()
    family = taxon_fixture(name: "Zzfixtidae", rank: :family, kingdom: "Animalia")
    genus = taxon_fixture(name: "Zzfixtus", rank: :genus, parent: family)
    %{family: family, genus: genus}
  end

  defp act(id, kind, fields) do
    Map.merge(
      %{
        "id" => id,
        "stance" => "confirm",
        "kind" => kind,
        "evidence" => [%{"item" => "#/texts/1", "quote" => "Andricus quercuscalifornicus"}]
      },
      fields
    )
  end

  # A taxonomy batch naming `taxa` ({ref, name, rank}), each `new` when given,
  # and stating `acts`.
  defp deliver(taxa, acts, new \\ nil) do
    taxonomy =
      taxonomy_batch()
      |> unique_batch_id()
      |> Map.put(
        "taxa",
        for(
          {ref, name, rank} <- taxa,
          do:
            Map.merge(
              %{"ref" => ref, "name_as_written" => name, "rank" => rank},
              if(new, do: %{"new" => new}, else: %{})
            )
        )
      )
      |> Map.put("acts", acts)

    package(gall: nil, taxonomy: taxonomy) |> with_review() |> deliver!()
  end

  defp one_name(name \\ "Zzfixtus ignotus"),
    do: deliver([{"t7", name, "species"}], [act("a1", "name", %{"taxon" => "t7"})])

  defp item(package, ref \\ "t7") do
    Enum.find(
      Import.list_queue_items(package, status: :all),
      &(&1.statement_ref == ref and &1.kind != :dispute)
    )
  end

  defp decide!(item, decision) do
    {:ok, item} = Import.decide_queue_item(test_actor(), item, decision)
    item
  end

  defp statement(package, ref \\ "t7") do
    package
    |> Import.list_batches()
    |> hd()
    |> Import.list_statements()
    |> Enum.find(&(&1.kind == :taxon and &1.ref == ref))
  end

  describe "deciding" do
    test "creates the taxon at once, under the parent chosen, with the decision", ctx do
      package = one_name()

      assert %QueueItem{decision: %{"new" => true, "parent_id" => _, "taxon_id" => id}} =
               decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})

      taxon = Taxa.get_taxon!(id)
      assert Taxa.accepted_name(taxon) == "Zzfixtus ignotus"
      assert {taxon.rank, taxon.parent_id} == {:species, ctx.genus.id}
      assert {taxon.kingdom, taxon.origin} == {"Animalia", :curated}
      assert %{resolution: :new, taxon_id: ^id, method: "decision"} = statement(package)

      # Resolving again, now that the tree holds the name, keeps it so.
      {:ok, package} = Import.resolve_package(test_actor(), package)
      assert %{resolution: :new, taxon_id: ^id, method: "decision"} = statement(package)
    end

    test "goes under the parent the Source gives, when the tree holds it", ctx do
      package =
        deliver([{"t7", "Zzfixtus ignotus", "species"}, {"t8", "Zzfixtus", "genus"}], [
          act("a1", "placement", %{"taxon" => "t7", "parent" => "t8"})
        ])

      %{decision: %{"taxon_id" => id}} = decide!(item(package), %{"new" => true})
      assert Taxa.get_taxon!(id).parent_id == ctx.genus.id
    end

    test "is refused for a name the tree holds at that rank", ctx do
      package = one_name()
      taxon_fixture(name: "Zzfixtus ignotus", parent: ctx.genus)

      assert {:error, changeset} =
               Import.decide_queue_item(test_actor(), item(package), %{
                 "new" => true,
                 "parent_id" => ctx.genus.id
               })

      assert {message, _} = changeset.errors[:decision]
      assert message =~ "already holds the species Zzfixtus ignotus"
    end
  end

  describe "approving" do
    test "creates nothing more, and accepts the Source's name for it", ctx do
      package = one_name()

      %{decision: %{"taxon_id" => id}} =
        decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})

      {:ok, package} = Import.approve_package(test_actor(), package)
      assert %{taxon_id: ^id} = statement(package)
      assert {:ok, %{id: ^id}} = Taxa.resolve_name("Zzfixtus ignotus")

      source_id = Import.get_package!(package.id).source_id
      assert [attribution] = Map.values(Facts.list_source_attributions(source_id, "taxon_"))
      assert %DateTime{} = attribution.accepted_at
    end

    test "places a taxon decided before the parent the Source gives it", ctx do
      package =
        deliver(
          [
            {"t7", "Zznovus ignotus", "species"},
            {"t8", "Zznovus", "genus"},
            {"t9", "Zzfixtidae", "family"}
          ],
          [
            act("a1", "placement", %{"taxon" => "t7", "parent" => "t8"}),
            act("a2", "placement", %{"taxon" => "t8", "parent" => "t9"})
          ]
        )

      %{decision: %{"taxon_id" => species}} = decide!(item(package), %{"new" => true})
      assert %{parent_id: nil, kingdom: "Animalia"} = Taxa.get_taxon!(species)
      %{decision: %{"taxon_id" => genus}} = decide!(item(package, "t8"), %{"new" => true})
      assert Taxa.get_taxon!(genus).parent_id == ctx.family.id

      {:ok, _} = Import.approve_package(test_actor(), package)
      assert Taxa.get_taxon!(species).parent_id == genus
    end
  end

  describe "approving a placement the tree must refuse" do
    test "asks about it, the taxon left unplaced", ctx do
      taxon_fixture(name: "Zzfixtus parens", parent: ctx.genus)

      package =
        deliver([{"t7", "Zznovus", "genus"}, {"t8", "Zzfixtus parens", "species"}], [
          act("a1", "placement", %{"taxon" => "t7", "parent" => "t8"})
        ])

      %{decision: %{"taxon_id" => id}} = decide!(item(package), %{"new" => true})
      {:ok, package} = Import.approve_package(test_actor(), package)

      assert [%{status: :applied}] = Import.list_batches(package)
      assert Taxa.get_taxon!(id).parent_id == nil
    end
  end

  describe "undo" do
    test "deletes the taxon and asks again", ctx do
      package = one_name()

      item = decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
      assert {:ok, %QueueItem{status: :open}} = Import.undo_decision(test_actor(), item)

      assert Taxa.get_taxon(item.decision["taxon_id"]) == nil
      assert %{resolution: :unresolved, taxon_id: nil} = statement(package)
    end
  end

  describe "denying the package" do
    test "deletes what its decisions created, the newest first" do
      package =
        deliver([{"t7", "Zznovus ignotus", "species"}, {"t8", "Zznovus", "genus"}], [
          act("a1", "placement", %{"taxon" => "t7", "parent" => "t8"})
        ])

      %{decision: %{"taxon_id" => genus}} = decide!(item(package, "t8"), %{"new" => true})
      %{decision: %{"taxon_id" => species}} = decide!(item(package), %{"new" => true})
      assert Taxa.get_taxon!(species).parent_id == genus

      {:ok, _} = Import.deny_package(test_actor(), package, "Not this one.")
      assert {Taxa.get_taxon(species), Taxa.get_taxon(genus)} == {nil, nil}
      assert %{status: :decided} = item(package)
    end

    test "keeps one something else uses since", ctx do
      package = one_name()

      %{decision: %{"taxon_id" => id}} =
        decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})

      # Another package's name resolves to it.
      other = one_name()
      assert %{taxon_id: ^id} = statement(other)

      {:ok, _} = Import.deny_package(test_actor(), package, "Not this one.")
      assert %{} = Taxa.get_taxon(id)
    end

    test "deny_batch deletes what the batch's decisions created", ctx do
      package = one_name()

      %{decision: %{"taxon_id" => id}} =
        decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})

      [batch] = Import.list_batches(package)
      {:ok, _} = Import.deny_batch(test_actor(), batch, "Not this one.")
      assert Taxa.get_taxon(id) == nil
    end
  end

  describe "denying one batch, then the rest" do
    # Both batches declare the name; it is decided once, on the taxonomy batch.
    defp shared_name do
      taxonomy =
        taxonomy_batch()
        |> unique_batch_id()
        |> put_in(["taxa", Access.at(0), "name_as_written"], "Zzfixtus ignotus")

      gall =
        batch()
        |> unique_batch_id()
        |> put_in(["taxa", Access.at(0), "name_as_written"], "Zzfixtus ignotus")

      package = package(gall: gall, taxonomy: taxonomy) |> with_review() |> deliver!()
      {package, Map.new(Import.list_batches(package), &{&1.batch_type, &1})}
    end

    test "deletes a taxon the other batch still named, once that is denied too", ctx do
      {package, batches} = shared_name()

      %{decision: %{"taxon_id" => id}} =
        decide!(item(package, "t1"), %{"new" => true, "parent_id" => ctx.genus.id})

      {:ok, _} = Import.deny_batch(test_actor(), batches.taxonomy, "No.")
      assert %{} = Taxa.get_taxon(id)
      {:ok, _} = Import.deny_batch(test_actor(), batches.gall, "No.")
      assert Taxa.get_taxon(id) == nil
    end

    test "leaves a taxon added by hand under the name since", ctx do
      gall = batch() |> unique_batch_id()

      taxonomy =
        taxonomy_batch()
        |> unique_batch_id()
        |> put_in(["taxa", Access.at(0), "name_as_written"], "Zzfixtus ignotus")

      package = package(gall: gall, taxonomy: taxonomy) |> with_review() |> deliver!()
      batches = Map.new(Import.list_batches(package), &{&1.batch_type, &1})

      [name] =
        for q <- Import.list_queue_items(package),
            q.batch_id == batches.taxonomy.id and q.statement_ref == "t1",
            do: q

      %{decision: %{"taxon_id" => id}} =
        decide!(name, %{"new" => true, "parent_id" => ctx.genus.id})

      {:ok, _} = Import.deny_batch(test_actor(), batches.taxonomy, "No.")
      assert Taxa.get_taxon(id) == nil

      by_hand = taxon_fixture(name: "Zzfixtus ignotus", parent: ctx.genus)
      {:ok, _} = Import.deny_package(test_actor(), package, "No.")
      assert %{} = Taxa.get_taxon(by_hand.id)
    end
  end

  describe "replay" do
    test "a taxon kept when its package was denied is kept, and the other package applies", ctx do
      {entries, _} =
        logged_and_undone(fn ->
          package = one_name()
          decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
          other = one_name()
          {:ok, _} = Import.deny_package(test_actor(), package, "No.")
          {:ok, _} = Import.approve_package(test_actor(), other)
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert {:ok, _taxon} = Taxa.resolve_name("Zzfixtus ignotus")
      assert_replays_again(entries, test_actor())
    end

    test "creates it again before the package is resolved, and approves the same", ctx do
      # Delivered inside, so the replay starts without it, as after the cutover.
      {entries, _} =
        logged_and_undone(fn ->
          files = one_name()
          decide!(item(files), %{"new" => true, "parent_id" => ctx.genus.id})
          {:ok, _} = Import.approve_package(test_actor(), files)
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      [key] = for %{kind: :batch_applied, key: %{"package" => key}} <- entries, do: key
      files = Import.get_package_by_key(key)
      assert %{method: "decision", taxon_id: id} = statement(files)
      assert Taxa.get_taxon!(id).parent_id == ctx.genus.id
      assert %{decision: %{"taxon_id" => ^id}} = item(files)
      assert_replays_again(entries, test_actor())
    end

    test "each answer about a name called new, with a guess at what it is, approves and replays" do
      for {epithet, answer} <- [{"zzmirabilis", :held}, {"zzpulchra", :new}, {"zzformosa", :skip}] do
        held = taxon_fixture(name: "Zzfixtcynips #{epithet}", kingdom: "Animalia")
        name = "Zzfixtbicus #{epithet}"

        {decision, left} =
          case answer do
            :held ->
              {%{"taxon_id" => held.id, "add_synonym" => true},
               {:resolved, "Zzfixtcynips #{epithet}"}}

            :new ->
              {%{"new" => true}, {:new, name}}

            :skip ->
              {%{"skip" => true}, {:unresolved, :none}}
          end

        {entries, _} =
          logged_and_undone(fn ->
            package =
              deliver(
                [{"t7", name, "species"}],
                [act("a1", "name", %{"taxon" => "t7"})],
                %{"status" => "sp. nov."}
              )

            assert %{kind: :unresolved_name, proposal: %{"best" => best}} = item(package)
            assert best == held.id
            assert {:error, _} = Import.approve_package(test_actor(), package)

            decide!(item(package), decision)
            {:ok, package} = Import.approve_package(test_actor(), package)
            assert outcome(package, name) == left
          end)

        assert {:ok, _} = Replay.run(entries, actor: test_actor())
        [key] = for %{kind: :batch_applied, key: %{"package" => key}} <- entries, do: key
        assert outcome(Import.get_package_by_key(key), name) == left
        assert_replays_again(entries, test_actor())
      end
    end

    # What approving left of the name: its statement, and the taxon it names.
    defp outcome(package, name) do
      s = statement(package)

      held =
        case Taxa.resolve_name(name) do
          {:ok, taxon} -> Taxa.accepted_name(taxon)
          none -> none
        end

      {s.resolution, held}
    end

    test "a denied package's taxon is gone, replayed once or again", ctx do
      package = one_name()

      {entries, _} =
        logged_and_undone(fn ->
          decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
          {:ok, _} = Import.deny_package(test_actor(), package, "Not this one.")
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert Taxa.resolve_name("Zzfixtus ignotus") == :none
      assert_replays_again(entries, test_actor())
      assert Taxa.resolve_name("Zzfixtus ignotus") == :none
    end

    test "a replayed decision keeps its edits in its own transaction, so later ones hold it",
         ctx do
      package = one_name()

      {entries, _} =
        logged_and_undone(fn ->
          decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
        end)

      # Another edit logged between the taxon's and the decision's.
      [create, decision] = entries
      other = %{kind: :taxonomy_edit, key: other_key(), payload: %{"kingdom" => "Animalia"}}
      assert {:ok, 3} = Replay.run([create, other, decision], actor: test_actor())

      %{decision: %{"taxon_id" => id}} = item = item(package)
      transaction_id = Import.Undo.decision_transaction(item.id)

      assert %{rows: [[1]]} =
               Repo.query!(
                 "SELECT count(*) FROM carbonite_default.changes WHERE transaction_id = $1 " <>
                   "AND table_name = 'taxa' AND op = 'insert' AND data->>'id' = $2",
                 [transaction_id, to_string(id)]
               )

      assert [%{"key" => %{"op" => "create_taxon", "name" => "Zzfixtus ignotus"}}] =
               List.last(Import.list_replay_entries()).payload["carried_out"]
    end

    defp other_key, do: %{"op" => "create_taxon", "name" => "Zzaliena", "rank" => "genus"}

    test "a package denied and delivered again replays, once and again", ctx do
      new = %{"new" => true, "parent_id" => ctx.genus.id}

      {entries, _} =
        logged_and_undone(fn ->
          first = one_name()
          decide!(item(first), new)
          {:ok, _} = Import.deny_package(test_actor(), first, "No.")
          second = one_name()
          decide!(item(second), new)
          {:ok, _} = Import.approve_package(test_actor(), second)
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert {:ok, %{parent_id: _}} = Taxa.resolve_name("Zzfixtus ignotus")
      assert_replays_again(entries, test_actor())
    end

    test "another package's answer naming the new taxon replays", ctx do
      {entries, _} =
        logged_and_undone(fn ->
          [first, second] = [one_name(), one_name()]

          %{decision: %{"taxon_id" => id}} =
            decide!(item(first), %{"new" => true, "parent_id" => ctx.genus.id})

          decide!(item(second), %{"taxon_id" => id})
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert_replays_again(entries, test_actor())
    end

    test "an undone decision ends undone", ctx do
      package = one_name()

      {entries, _} =
        logged_and_undone(fn ->
          item = decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
          {:ok, _} = Import.undo_decision(test_actor(), item)
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert Taxa.resolve_name("Zzfixtus ignotus") == :none
      assert %QueueItem{status: :open} = item(package)
    end

    # Decided new, undone and decided again, then what `last` does.
    defp decided_twice(ctx, second, last) do
      new = %{"new" => true, "parent_id" => ctx.genus.id}

      {entries, _} =
        logged_and_undone(fn ->
          package = one_name()
          {:ok, _} = Import.undo_decision(test_actor(), decide!(item(package), new))
          decide!(item(package), second || new)
          last.(package)
        end)

      entries
    end

    test "undone, decided again and denied, the taxon stays gone when replayed again", ctx do
      entries =
        decided_twice(ctx, nil, &({:ok, _} = Import.deny_package(test_actor(), &1, "No.")))

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert Taxa.resolve_name("Zzfixtus ignotus") == :none
      assert_replays_again(entries, test_actor())
      assert Taxa.resolve_name("Zzfixtus ignotus") == :none
    end

    test "undone, decided again and approved, replays again", ctx do
      entries = decided_twice(ctx, nil, &({:ok, _} = Import.approve_package(test_actor(), &1)))

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert {:ok, _taxon} = Taxa.resolve_name("Zzfixtus ignotus")
      assert_replays_again(entries, test_actor())
    end

    test "a replay stopped before an undo is finished by the next", ctx do
      entries = decided_twice(ctx, %{"skip" => true}, & &1)
      {first, [%{kind: :queue_decision_undone} | _]} = Enum.split(entries, 3)

      assert {:ok, 3} = Replay.run(first, actor: test_actor())
      assert {:ok, _taxon} = Taxa.resolve_name("Zzfixtus ignotus")

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert Taxa.resolve_name("Zzfixtus ignotus") == :none
      assert_replays_again(entries, test_actor())
    end

    test "a question only a later resolution asked is asked before its taxon is made", ctx do
      held = taxon_fixture(name: "Zzfixtus parens", parent: ctx.genus)
      {:ok, _} = Taxa.add_synonym(test_actor(), held.id, "Zzfixtus ignotus")

      {entries, key} =
        logged_and_undone(fn ->
          package =
            deliver(
              [{"t7", "Zzfixtus ignotus", "species"}, {"t8", "Zzalia una", "species"}],
              for(
                {id, ref} <- [{"a1", "t7"}, {"a2", "t8"}],
                do: act(id, "name", %{"taxon" => ref})
              )
            )

          decide!(item(package, "t8"), %{"skip" => true})
          [synonym] = Taxa.list_synonyms(Taxa.get_taxon!(held.id))
          {:ok, _} = Import.record_taxonomy_edit(test_actor(), {:remove_synonym, synonym})
          {:ok, package} = Import.resolve_package(test_actor(), package)
          decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
          {:ok, _} = Import.approve_package(test_actor(), package)
          package.key
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      package = Import.get_package_by_key(key)
      assert %{method: "decision", resolution: :new} = statement(package)
      assert %QueueItem{status: :decided} = item(package)
      assert_replays_again(entries, test_actor())
    end

    test "a synonym of the new taxon added and removed before the undo replays", ctx do
      {entries, _} =
        logged_and_undone(fn ->
          package = one_name()
          item = decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
          id = item.decision["taxon_id"]
          {:ok, _} = Import.record_synonym_added(test_actor(), id, "Zzfixtus ignota")
          [synonym] = Taxa.list_synonyms(Taxa.get_taxon!(id))
          {:ok, _} = Import.record_taxonomy_edit(test_actor(), {:remove_synonym, synonym})
          {:ok, _} = Import.undo_decision(test_actor(), item)
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert Taxa.resolve_name("Zzfixtus ignotus") == :none
      assert_replays_again(entries, test_actor())
    end

    test "the same answer made twice, its taxon placed the second time, from an earlier export",
         ctx do
      {entries, _} =
        logged_and_undone(fn ->
          package =
            deliver(
              [
                {"t7", "Zznovus ignotus", "species"},
                {"t8", "Zznovus", "genus"},
                {"t9", "Zzfixtidae", "family"}
              ],
              [
                act("a1", "placement", %{"taxon" => "t7", "parent" => "t8"}),
                act("a2", "placement", %{"taxon" => "t8", "parent" => "t9"})
              ]
            )

          item = decide!(item(package), %{"new" => true})
          {:ok, _} = Import.undo_decision(test_actor(), item)
          decide!(item(package, "t8"), %{"new" => true})
          decide!(item(package), %{"new" => true})
        end)

      assert {:ok, 3} = Replay.run(Enum.take(entries, 3), actor: test_actor())
      assert {:ok, %{parent_id: nil}} = Taxa.resolve_name("Zznovus ignotus")
      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert {:ok, %{id: genus}} = Taxa.resolve_name("Zznovus")
      assert {:ok, %{parent_id: ^genus}} = Taxa.resolve_name("Zznovus ignotus")
      assert ctx.family.id == Taxa.get_taxon!(genus).parent_id
    end

    test "an undo logged before the packages were emptied doesn't count as done", ctx do
      entries = decided_twice(ctx, nil, & &1)
      undo = Enum.find(entries, &(&1.kind == :queue_decision_undone))

      # As a database migrated again keeps it: older than its package.
      Repo.insert!(%Gallformers.Import.ReplayEntry{
        kind: undo.kind,
        key: undo.key,
        payload: Map.put(undo.payload, "replayed", true),
        inserted_at: ~U[2026-01-01 00:00:00Z]
      })

      {first, _} = Enum.split(entries, 3)
      assert {:ok, 3} = Replay.run(first, actor: test_actor())
      since = length(Import.list_replay_entries())
      assert {:ok, _} = Replay.run(entries, actor: test_actor())

      logged = Import.list_replay_entries() |> Enum.drop(since) |> Enum.map(& &1.kind)
      assert :queue_decision_undone in logged
    end

    # The log of a database migrated and replayed twice holds each entry twice.
    for {name, last, left?} <- [
          {"decided again and denied", :deny, false},
          {"left undone and denied", :undone, false},
          {"decided again and approved", :approve, true}
        ] do
      test "a log holding two rounds of the same work, #{name}, replays as one", ctx do
        new = %{"new" => true, "parent_id" => ctx.genus.id}

        {entries, _} =
          logged_and_undone(fn ->
            package = one_name()
            {:ok, _} = Import.undo_decision(test_actor(), decide!(item(package), new))
            if unquote(last) != :undone, do: decide!(item(package), new)

            if unquote(last) == :approve,
              do: {:ok, _} = Import.approve_package(test_actor(), package),
              else: {:ok, _} = Import.deny_package(test_actor(), package, "No.")
          end)

        assert {:ok, _} = Replay.run(entries ++ entries, actor: test_actor())
        assert Taxa.resolve_name("Zzfixtus ignotus") != :none == unquote(left?)
      end
    end

    test "an undo made by hand on a stopped replay doesn't count as done", ctx do
      new = %{"new" => true, "parent_id" => ctx.genus.id}

      {entries, keys} =
        logged_and_undone(fn ->
          package = one_name()
          other = one_name("Zzfixtus alter")
          item = decide!(item(package), new)
          decide!(item(other), new)
          {:ok, _} = Import.undo_decision(test_actor(), item)
          decide!(item(package), new)
          {package.key, other.key}
        end)

      {key, other_key} = keys
      assert {:ok, 4} = Replay.run(Enum.take(entries, 4), actor: test_actor())
      by_hand = item(Import.get_package_by_key(key))
      {:ok, _} = Import.undo_decision(test_actor(), by_hand)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert %QueueItem{status: :decided} = item(Import.get_package_by_key(other_key))
      assert %QueueItem{status: :decided} = item(Import.get_package_by_key(key))
    end

    # A log written when a name decided new got its taxon only at approval,
    # and a package's arrival wasn't logged.
    defp before_taxa(entries) do
      for e <- entries, e.kind not in [:package_delivered, :taxonomy_edit, :deletion] do
        payload = Map.delete(e.payload, "carried_out")

        payload =
          case payload do
            %{"decision" => decision} -> %{payload | "decision" => Map.delete(decision, "taxon")}
            %{"reverse" => _} -> %{payload | "reverse" => []}
            _ -> payload
          end

        %{kind: e.kind, key: e.key, payload: payload}
      end
    end

    for {name, last, left?} <- [
          {"undone", :undone, false},
          {"denied", :deny, false},
          {"undone, decided again and approved", :approve, true}
        ] do
      test "an older log, the name #{name}, replays as it was made", ctx do
        new = %{"new" => true, "parent_id" => ctx.genus.id}

        {entries, _} =
          logged_and_undone(fn ->
            package = one_name()
            item = decide!(item(package), new)

            if unquote(last) != :deny,
              do: {:ok, _} = Import.undo_decision(test_actor(), item)

            case unquote(last) do
              :undone ->
                :ok

              :deny ->
                {:ok, _} = Import.deny_package(test_actor(), package, "No.")

              :approve ->
                decide!(item(package), new)
                {:ok, _} = Import.approve_package(test_actor(), package)
            end
          end)

        assert {:ok, _} = Replay.run(before_taxa(entries), actor: test_actor())
        assert Taxa.resolve_name("Zzfixtus ignotus") != :none == unquote(left?)
      end
    end

    test "an older log, two packages deciding a name new, creates it once", ctx do
      new = %{"new" => true, "parent_id" => ctx.genus.id}

      [[decide, approve], [decide_too, approve_too]] =
        for _package <- 1..2 do
          {entries, _} =
            logged_and_undone(fn ->
              package = one_name()
              decide!(item(package), new)
              {:ok, _} = Import.approve_package(test_actor(), package)
            end)

          before_taxa(entries)
        end

      entries = [decide, decide_too, approve, approve_too]
      assert {:ok, 4} = Replay.run(entries, actor: test_actor())
      assert {:ok, _the_only_one} = Taxa.resolve_name("Zzfixtus ignotus")
    end

    test "an older log, a waiting question's name created by another approval, replays", ctx do
      new = %{"new" => true, "parent_id" => ctx.genus.id}

      {first, _} =
        logged_and_undone(fn ->
          package = one_name()
          decide!(item(package), new)
          {:ok, _} = Import.approve_package(test_actor(), package)
        end)

      {second, _} =
        logged_and_undone(fn ->
          package =
            deliver(
              [{"t7", "Zzfixtus ignotus", "species"}, {"t8", "Zzalia una", "species"}],
              for(
                {id, ref} <- [{"a1", "t7"}, {"a2", "t8"}],
                do: act(id, "name", %{"taxon" => ref})
              )
            )

          decide!(item(package, "t8"), %{"skip" => true})
          decide!(item(package), new)
          {:ok, _} = Import.approve_package(test_actor(), package)
        end)

      [skip | rest] = before_taxa(second)
      assert {:ok, 5} = Replay.run([skip | before_taxa(first)] ++ rest, actor: test_actor())
      assert {:ok, _the_only_one} = Taxa.resolve_name("Zzfixtus ignotus")
    end

    test "a taxon deleted before the package naming it came is deleted first", ctx do
      wrong = taxon_fixture(name: "Zzfixtus ignotus", parent: ctx.genus)

      {entries, _} =
        logged_and_undone(fn ->
          {:ok, _} = Import.record_deletion(test_actor(), {:taxon, wrong.id})
          decide!(item(one_name()), %{"new" => true, "parent_id" => ctx.genus.id})
        end)

      assert [:deletion, :package_delivered | _] = Enum.map(entries, & &1.kind)
      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert {:ok, %{id: id}} = Taxa.resolve_name("Zzfixtus ignotus")
      assert id != wrong.id
    end

    test "a package still waiting, nothing decided, waits again", _ctx do
      {entries, key} = logged_and_undone(fn -> one_name().key end)
      assert [%{kind: :package_delivered, key: %{"package" => ^key}}] = entries
      assert {:ok, 1} = Replay.run(entries, actor: test_actor())
      assert %{status: :awaiting_review} = Import.get_package_by_key(key)
      assert_replays_again(entries, test_actor())
    end

    test "a package's arrival is logged once, however often it is resolved", _ctx do
      {entries, _} =
        logged_and_undone(fn ->
          {:ok, _} = Import.resolve_package(test_actor(), one_name())
        end)

      assert [%{kind: :package_delivered}] = entries
    end

    test "a name whose spelling was added by hand elsewhere since it was asked replays", ctx do
      held = taxon_fixture(name: "Zzfixtus parens", parent: ctx.genus)

      {entries, _} =
        logged_and_undone(fn ->
          package = one_name()
          {:ok, _} = Import.record_synonym_added(test_actor(), held.id, "Zzfixtus ignotus")
          decide!(item(package), %{"new" => true, "parent_id" => ctx.genus.id})
          {:ok, _} = Import.approve_package(test_actor(), package)
        end)

      assert {:ok, _} = Replay.run(entries, actor: test_actor())
      assert_replays_again(entries, test_actor())
    end
  end
end
