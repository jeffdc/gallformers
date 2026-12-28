defmodule GallformersWeb.Admin.ReviewLive.QuestionCardTest do
  @moduledoc """
  A question's card in the one-at-a-time review (matter `6611`, Task 7):
  a Gall question's candidates, each with its comparison in a sentence and
  the side-by-side behind "Compare".

  Not async: packages create Sources (unique titles) and the Catalog
  vocabularies are loaded.
  """
  use GallformersWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  import Gallformers.CatalogFixtures
  import Gallformers.DataCase, only: [audit_test_metadata: 1, test_actor: 0]
  import Gallformers.ImportFixtures
  import Gallformers.INaturalistFixtures
  import Gallformers.TaxaFixtures
  import GallformersWeb.AdminLiveHelpers

  alias Gallformers.Catalog
  alias Gallformers.Import
  alias Gallformers.Import.QueueItem
  alias Gallformers.Taxa

  setup %{conn: conn} do
    {conn, _user} = log_in_admin(conn, "Rita Reviewer")
    %{conn: conn}
  end

  setup :audit_test_metadata

  setup do
    load_vocab!()
    quercus = plant_fixture(name: "Quercus", rank: :genus)
    nigra = plant_fixture(name: "Quercus nigra", parent: quercus)
    marilandica = plant_fixture(name: "Quercus marilandica", parent: quercus)
    andricus = taxon_fixture(name: "Andricus", rank: :genus, kingdom: "Animalia")
    wasp = taxon_fixture(name: "Andricus quercuscalifornicus", parent: andricus)
    taxon_fixture(name: "Torymus", rank: :genus, kingdom: "Animalia")
    legacy = source_fixture("Legacy", "1990")

    %{quercus: quercus, nigra: nigra, marilandica: marilandica, wasp: wasp, legacy: legacy}
  end

  # A Gall of the wasp, on `host` when given.
  defp wasp_gall!(ctx, name, opts) do
    gall = gall_fixture(Keyword.merge([name: name], Keyword.take(opts, [:generation])))

    {:ok, _} =
      Catalog.assert_relationship(
        test_actor(),
        %{type: "inducer_of", subject_taxon_id: ctx.wasp.id, object_gall_id: gall.id},
        confirm(ctx.legacy)
      )

    if host = opts[:host] do
      {:ok, _} =
        Catalog.assert_relationship(
          test_actor(),
          %{type: "host_of", subject_taxon_id: host.id, object_gall_id: gall.id},
          confirm(ctx.legacy)
        )
    end

    gall
  end

  # The fixture gall batch by Osten Sacken 1862: its Gall, of no
  # generation, on Quercus nigra, or on `host` (`{name, rank}`).
  defp deliver!, do: deliver_on!({"Quercus nigra", "species"})

  defp deliver_on!({name, rank}) do
    gall =
      batch()
      |> unique_batch_id()
      |> put_in(["source", "title"], "On the Cynipidae of the North American Oaks")
      |> put_in(["source", "authors"], ["Osten Sacken, C. R."])
      |> put_in(["source", "authored"], %{"date" => "1862", "as_written" => "1862"})
      |> put_in(["taxa", Access.at(1)], %{
        "ref" => "t2",
        "name_as_written" => name,
        "rank" => rank
      })
      |> update_in(["galls", Access.at(0), "identified_by"], &Map.delete(&1, "generation"))

    package(gall: gall) |> with_review() |> deliver!()
  end

  defp gall_item(package),
    do: Enum.find(Import.list_queue_items(package), &(&1.statement_ref == "g1"))

  defp review(conn, package, query),
    do: live(conn, "/admin/review/packages/#{package.id}#{query}")

  # Opens `item`'s question card in the Everything list.
  defp open(conn, package, item) do
    {:ok, view, _html} = review(conn, package, "?view=all")
    render_hook(view, "open_row", %{"id" => item.id})
    view
  end

  # The card's answer button whose label contains `label`.
  defp pick(view, item, label) do
    value =
      view
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#q-#{item.id} [id^='q-#{item.id}-c']")
      |> Enum.filter(&(&1 |> LazyHTML.attribute("id") |> hd() |> String.match?(~r/-c\d+$/)))
      |> Enum.find(&(LazyHTML.text(LazyHTML.query(&1, "[data-role=label]")) =~ label))
      |> LazyHTML.query("button")
      |> LazyHTML.attribute("phx-value-choice")
      |> hd()

    view |> element("#q-#{item.id} button[phx-value-choice='#{value}']") |> render_click()
  end

  defp search(view, item, what, query) do
    view |> with_target("#q-#{item.id}") |> render_hook("search_#{what}", %{"value" => query})
  end

  defp named_item(package, name) do
    Enum.find(Import.list_queue_items(package), &(&1.subject["name_as_written"] == name))
  end

  defp host_item(package),
    do: Enum.find(Import.list_queue_items(package), &(&1.kind == :unresolved_host))

  # A gall batch whose Host is `name` (`common_name: true` for a common
  # name) and whose Inducer is `inducer`.
  defp host_package!(name, opts \\ []) do
    gall =
      batch()
      |> unique_batch_id()
      |> put_in(["source", "title"], "On the Cynipidae of the North American Oaks")
      |> put_in(["source", "authors"], ["Osten Sacken, C. R."])
      |> put_in(["source", "authored"], %{"date" => "1862", "as_written" => "1862"})
      |> put_in(
        ["taxa", Access.at(0), "name_as_written"],
        opts[:inducer] || "Andricus quercuscalifornicus"
      )
      |> put_in(["taxa", Access.at(1), "name_as_written"], name)
      |> update_in(["galls", Access.at(0), "identified_by"], &Map.delete(&1, "generation"))
      |> then(fn gall ->
        case opts[:common_name] do
          true ->
            put_in(gall, ["taxa", Access.at(1)], %{
              "ref" => "t2",
              "name_as_written" => name,
              "common_name" => true
            })

          _ ->
            gall
        end
      end)

    package(gall: gall) |> with_review() |> deliver!()
  end

  # A taxonomy batch by Ashmead 1897 naming `name` as a valid species,
  # which the tree holds as a synonym of Fixtrhytis clarkei.
  defp synonym_package!(name) do
    andricus = taxon_fixture(name: "Fixtandricus", rank: :genus, kingdom: "Animalia")
    callirhytis = taxon_fixture(name: "Fixtrhytis", rank: :genus, kingdom: "Animalia")
    held = taxon_fixture(name: "Fixtrhytis clarkei", parent: callirhytis)
    other = taxon_fixture(name: "Fixtandricus dimorphus", parent: andricus)
    {:ok, _} = Taxa.add_synonym(test_actor(), held, "Fixtandricus wisliceni")
    {:ok, _} = Taxa.add_synonym(test_actor(), held, "Zzfixtus wisliceni")

    taxonomy =
      taxonomy_batch()
      |> unique_batch_id()
      |> put_in(["source", "title"], "Galls of the oaks")
      |> put_in(["source", "authors"], ["Ashmead, W. H."])
      |> put_in(["source", "authored"], %{"date" => "1897", "as_written" => "1897"})
      |> put_in(["taxa", Access.at(0), "name_as_written"], name)

    package = package(gall: nil, taxonomy: taxonomy) |> with_review() |> deliver!()
    [item] = Import.list_queue_items(package, kind: :taxonomy_disagreement)
    %{package: package, item: item, held: held, other: other, andricus: andricus}
  end

  # Two Galls of the wasp, both on another Host than the Source's: neither
  # is told apart, and the Source disagrees with both on the Host.
  defp two_galls!(ctx) do
    stem = wasp_gall!(ctx, "Andricus quercuscalifornicus stem gall", host: ctx.marilandica)
    elsewhere = wasp_gall!(ctx, "Andricus quercuscalifornicus bud gall", host: ctx.marilandica)
    {stem, elsewhere}
  end

  test "each candidate Gall says how it compares, the side-by-side behind Compare",
       %{conn: conn} = ctx do
    {stem, _bud} = two_galls!(ctx)
    package = deliver!()
    assert %QueueItem{kind: :ambiguous_match} = item = gall_item(package)

    {:ok, view, _html} = review(conn, package, "?stage=galls")
    card = "#q-#{item.id}"

    assert has_element?(view, "#{card} h2", "Which Gall does Osten Sacken 1862 mean by")
    assert has_element?(view, "#{card} [data-role=summary]", "Differs on Host")
    assert has_element?(view, "#{card} details summary", "Compare")
    assert has_element?(view, "#{card} details [data-role=gall-comparison] th", stem.name)
  end

  test "another generation's Gall: Choose… opens the generations, the held ones disabled",
       %{conn: conn} = ctx do
    wasp_gall!(ctx, "Andricus quercuscalifornicus (sexual)", generation: "sexual")
    wasp_gall!(ctx, "Andricus quercuscalifornicus twig gall", generation: "sexual")
    package = deliver!()
    item = gall_item(package)
    {:ok, view, _html} = review(conn, package, "?stage=galls")
    card = "#q-#{item.id}"

    option =
      view
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#{card} [id^='q-#{item.id}-c']")
      |> Enum.filter(&(&1 |> LazyHTML.attribute("id") |> hd() |> String.match?(~r/-c\d+$/)))
      |> Enum.find(&(LazyHTML.text(&1) =~ "It's another generation"))

    [choice] = option |> LazyHTML.query("button") |> LazyHTML.attribute("phx-value-choice")
    button = "#{card} button[phx-value-choice='#{choice}']"
    assert has_element?(view, button, "Choose…")

    view |> element(button) |> render_click()
    picker = "#{card} [data-role=follow] form"
    assert has_element?(view, "#{picker} option[value=sexual][disabled]")
    assert has_element?(view, "#{card} [data-role=effect]", "Choose its generation.")

    view |> form(picker, %{"value" => "agamic"}) |> render_change()
    assert has_element?(view, "#{card} [data-role=effect]", "agamic generation")

    view |> element("#{card} button[phx-click=decide]") |> render_click()
    decided = Import.get_queue_item!(item.id)
    assert decided.status == :decided
    assert decided.decision["generation"] == "agamic"
  end

  describe "a synonym question" do
    test "says what the tree holds, with its alias line and a link to it", %{conn: conn} do
      %{package: package, item: item, held: held} = synonym_package!("Fixtandricus wisliceni")
      view = open(conn, package, item)
      card = "#q-#{item.id}"

      assert has_element?(
               view,
               "#{card} h2",
               "Ashmead 1897 treats “Fixtandricus wisliceni” as a valid species. Gallformers " <>
                 "holds it as a synonym of Fixtrhytis clarkei."
             )

      assert has_element?(view, card, "No Source is recorded for Gallformers' synonymy")
      assert has_element?(view, card, "Follow Gallformers: it's Fixtrhytis clarkei")

      assert has_element?(
               view,
               "#{card} [data-role=evidence]",
               "✓ Already holds “Fixtandricus wisliceni” as a synonym"
             )

      assert has_element?(
               view,
               "#{card} a[href='/admin/taxonomy/#{held.id}'][target=_blank]",
               "Open ↗"
             )
    end

    test "Ashmead is right: a species of its own again", %{conn: conn} do
      %{package: package, item: item, andricus: andricus} =
        synonym_package!("Fixtandricus wisliceni")

      view = open(conn, package, item)
      card = "#q-#{item.id}"
      pick(view, item, "Ashmead 1897 is right: change the tree")

      assert has_element?(view, "#{card} button[phx-click=decide][disabled]")
      assert has_element?(view, "#{card} [data-role=effect]", "Choose what the name becomes.")

      view |> element("#{card} [data-role=follow] input[value=own]") |> render_click()

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Fixtandricus wisliceni becomes a species of its own again, no longer a synonym " <>
                 "of Fixtrhytis clarkei, in every Source."
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()
      assert has_element?(view, "#saved", "Saved:")

      assert %QueueItem{status: :decided, decision: %{"split" => true, "taxon_id" => id}} =
               Import.get_queue_item!(item.id)

      assert Taxa.get_taxon!(id).parent_id == andricus.id
    end

    test "Ashmead is right: a synonym of another species, picked", %{conn: conn} do
      %{package: package, item: item, other: other} = synonym_package!("Fixtandricus wisliceni")
      view = open(conn, package, item)
      card = "#q-#{item.id}"
      pick(view, item, "Ashmead 1897 is right: change the tree")
      view |> element("#{card} [data-role=follow] input[value=move]") |> render_click()

      assert has_element?(view, "#{card} [data-role=effect]", "Pick the species it belongs to.")

      search(view, item, "taxon", "Fixtandricus dim")

      view
      |> element("#{card} [data-typeahead-results] button", "Fixtandricus dimorphus")
      |> render_click()

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "becomes a synonym of Fixtandricus dimorphus instead of Fixtrhytis clarkei"
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert %QueueItem{status: :decided, decision: %{"synonym_of" => id}} =
               Import.get_queue_item!(item.id)

      assert id == other.id
    end

    test "a refused change says why in the card", %{conn: conn} do
      %{package: package, item: item} = synonym_package!("Zzfixtus wisliceni")
      view = open(conn, package, item)
      card = "#q-#{item.id}"
      pick(view, item, "Ashmead 1897 is right: change the tree")
      view |> element("#{card} [data-role=follow] input[value=own]") |> render_click()
      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert has_element?(view, card, "The decision was refused")
      assert has_element?(view, card, "Zzfixtus")
      assert Import.get_queue_item!(item.id).status == :open
    end
  end

  describe "adding a name by hand" do
    test "under the genus of that name, though another genus has it as a synonym",
         %{conn: conn} do
      genus = taxon_fixture(name: "Fixtnovandricus", rank: :genus, kingdom: "Animalia")
      other = taxon_fixture(name: "Fixtother", rank: :genus, kingdom: "Animalia")
      {:ok, _} = Taxa.add_synonym(test_actor(), other, "Fixtnovandricus")
      package = host_package!("Q. lobata", inducer: "Fixtnovandricus novus")
      item = named_item(package, "Fixtnovandricus novus")
      view = open(conn, package, item)
      card = "#q-#{item.id}"
      pick(view, item, "Add it by hand…")

      assert has_element?(view, "#{card} input[name=name][value='Fixtnovandricus novus']")

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Adds this species under Fixtnovandricus."
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()
      parent_id = genus.id

      assert %{"new" => true, "parent_id" => ^parent_id, "taxon_id" => id} =
               Import.get_queue_item!(item.id).decision

      assert Taxa.get_taxon!(id).parent_id == parent_id
      refute other.id == parent_id
    end

    test "a genus we don't hold is added with it, under the taxon found", %{conn: conn} do
      family = taxon_fixture(name: "Fixtnovidae", rank: :family, kingdom: "Animalia")
      package = host_package!("Q. lobata", inducer: "Fixtunheldus novus")
      item = named_item(package, "Fixtunheldus novus")
      view = open(conn, package, item)
      card = "#q-#{item.id}"
      pick(view, item, "Add it by hand…")

      assert has_element?(view, "#{card} [data-role=adds-genus]", "Fixtunheldus")

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Find where Fixtunheldus goes: the taxon it is placed under."
             )

      search(view, item, "parent", "Fixtnov")
      view |> element("#{card} [data-typeahead-results] button", "Fixtnovidae") |> render_click()

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Adds the genus Fixtunheldus under Fixtnovidae, and this species in it."
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()
      parent_id = family.id

      assert %{"genus" => %{"parent_id" => ^parent_id}, "taxon_id" => id} =
               Import.get_queue_item!(item.id).decision

      new_genus = Taxa.get_taxon!(Taxa.get_taxon!(id).parent_id)
      assert Taxa.accepted_name(new_genus) == "Fixtunheldus"
      assert new_genus.parent_id == parent_id
    end
  end

  describe "a Host" do
    test "adding it by hand writes out an abbreviated genus with the batch's", %{conn: conn} do
      package = host_package!("A. fixtlobata")
      host = host_item(package)
      view = open(conn, package, host)
      card = "#q-#{host.id}"
      pick(view, host, "Add it by hand…")

      assert has_element?(view, "#{card} input[name=name][value='Andricus fixtlobata']")
    end

    test "an abbreviated genus written out starts under the genus the tree holds by it",
         %{conn: conn} do
      genus = plant_fixture(name: "Fixtandricus", rank: :genus)
      package = host_package!("F. fixtlobata", inducer: "Fixtandricus quercuscalifornicus")
      host = host_item(package)
      view = open(conn, package, host)
      card = "#q-#{host.id}"
      pick(view, host, "Add it by hand…")

      assert has_element?(view, "#{card} input[name=name][value='Fixtandricus fixtlobata']")

      render_click(view, "toggle_region", %{"code" => "US-CA"})

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Adds this species under #{Taxa.accepted_name(genus)}, with a range of 1 place."
             )
    end

    test "an unnamed oak: a section of the genus first, picked from its sections",
         %{conn: conn, quercus: quercus} do
      lobatae = plant_fixture(name: "Lobatae", rank: :section, parent: quercus)
      white = plant_fixture(name: "Quercus", rank: :section, parent: quercus)
      plant_fixture(name: "Quercus fixtvelutina", parent: lobatae)
      plant_fixture(name: "Quercus fixtalba", parent: white)
      {:ok, _} = Taxa.add_common_name(test_actor(), quercus, "Oaks")
      {:ok, _} = Taxa.add_common_name(test_actor(), lobatae, "Red Oaks")

      package = host_package!("an unknown oak", common_name: true)
      host = host_item(package)
      view = open(conn, package, host)
      card = "#q-#{host.id}"

      labels =
        view
        |> render()
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("#{card} [id^='q-#{host.id}-c']")
        |> Enum.filter(&(&1 |> LazyHTML.attribute("id") |> hd() |> String.match?(~r/-c\d+$/)))
        |> Enum.map(
          &(&1
            |> LazyHTML.query("[data-role=label]")
            |> LazyHTML.text()
            |> String.trim())
        )

      assert labels == [
               "A section of Quercus",
               "Only the genus: Quercus",
               "Find it…",
               "Add it by hand…",
               "Leave it out"
             ]

      pick(view, host, "A section of Quercus")
      sections = "#{card} [id$='-sections']"
      assert has_element?(view, sections, "Lobatae")
      assert has_element?(view, sections, "Red Oaks")
      assert has_element?(view, sections, "Quercus")
      assert has_element?(view, "#{card} button[phx-click=decide][disabled]")
      assert has_element?(view, "#{card} [data-role=effect]", "Choose the section from the list.")

      view |> element("#{sections} input[value=Lobatae]") |> render_click()

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Host statements go on sect. Lobatae, not a species."
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()
      assert Import.get_queue_item!(host.id).decision == %{"taxon_id" => lobatae.id}
    end

    test "Only the genus… finds the genera of plants, and nothing else", %{conn: conn} do
      genus = plant_fixture(name: "Fixtquercus", rank: :genus)
      plant_fixture(name: "Fixtquercus alba", parent: genus)
      taxon_fixture(name: "Fixtquercusia", rank: :genus, kingdom: "Animalia")
      package = host_package!("some unknown tree", common_name: true)
      host = host_item(package)
      view = open(conn, package, host)
      card = "#q-#{host.id}"
      pick(view, host, "Only the genus…")

      search(view, host, "taxon", "Fixtquercus")
      results = "#{card} [data-typeahead-results] button"
      refute has_element?(view, results, "Fixtquercus alba")
      refute has_element?(view, results, "Fixtquercusia")

      view |> element(results, "Fixtquercus") |> render_click()
      view |> element("#{card} button[phx-click=decide]") |> render_click()
      assert Import.get_queue_item!(host.id).decision == %{"taxon_id" => genus.id}
    end

    test "the plant search finds a plant created after the page opened", %{conn: conn} do
      stub_inat_taxa()
      package = host_package!("Fixtrubus villosus var. frondosus")
      host = host_item(package)
      view = open(conn, package, host)
      card = "#q-#{host.id}"
      pick(view, host, "Find it…")

      plant = plant_fixture(name: "Fixtrubus frondosus")
      search(view, host, "plant", "Fixtrubus fron")
      render_async(view)

      view
      |> element("#{card} [data-typeahead-results] button", "Fixtrubus frondosus")
      |> render_click()

      view |> element("#{card} button[phx-click=decide]") |> render_click()
      assert Import.get_queue_item!(host.id).decision["taxon_id"] == plant.id
    end
  end

  describe "a disputed statement" do
    # g1's Host (f2) disputed: the checker's case and the producer's answer,
    # each with a one-sentence summary.
    defp host_dispute!(summaries? \\ true) do
      finding =
        %{
          "batch" => "gall.json",
          "id" => "f2",
          "problem" => "unsupported",
          "reason" => "The Host is only an unknown oak. The pairing is about another Gall.",
          "suggestion" => "drop the Host",
          "response" => %{
            "decision" => "disagree",
            "reason" => "The author uses oak for the genus throughout. He pairs it with Quercus."
          }
        }
        |> then(fn f ->
          if summaries?,
            do:
              f
              |> Map.put("summary", "An unnamed oak is never paired with a scientific name.")
              |> put_in(["response", "summary"], "The author uses oak for the genus."),
            else: f
        end)

      gall =
        batch()
        |> unique_batch_id()
        |> put_in(["taxa", Access.at(1), "name_as_written"], "Quercus lobata")

      package = package(gall: gall) |> with_review([finding], responded: true) |> deliver!()
      [dispute] = Import.list_queue_items(package, kind: :dispute)
      {package, dispute}
    end

    test "why it was flagged and why it was kept come before the quotes, the full arguments below",
         %{conn: conn} do
      {package, dispute} = host_dispute!()
      {:ok, view, _html} = review(conn, package, "?stage=disputes")
      card = "#q-#{dispute.id}"
      why = "#{card} [data-role=why]"

      assert has_element?(view, "#{why} h4", "Why it was flagged")
      assert has_element?(view, why, "An unnamed oak is never paired with a scientific name.")
      assert has_element?(view, "#{why} h4", "Why it was kept")
      assert has_element?(view, why, "The author uses oak for the genus.")

      # The full arguments, in their own words, behind a disclosure.
      assert has_element?(view, "#{why} details summary", "The full arguments")
      assert has_element?(view, "#{why} details", "The pairing is about another Gall.")
      assert has_element?(view, "#{why} details", "It suggests: drop the Host.")
      assert has_element?(view, "#{why} details", "He pairs it with Quercus.")

      # Flagged before kept, and both before the quotes.
      text = view |> element(card) |> render() |> LazyHTML.from_fragment() |> LazyHTML.text()
      {flagged, _} = :binary.match(text, "Why it was flagged")
      {kept, _} = :binary.match(text, "Why it was kept")
      {quote, _} = :binary.match(text, "Common on Q. lobata")
      assert flagged < kept and kept < quote
    end

    test "with no summaries, each side's first sentence", %{conn: conn} do
      {package, dispute} = host_dispute!(false)
      {:ok, view, _html} = review(conn, package, "?stage=disputes")
      why = "#q-#{dispute.id} [data-role=why]"

      assert has_element?(view, why, "The Host is only an unknown oak.")
      assert has_element?(view, why, "The author uses oak for the genus throughout.")
    end
  end

  # g1 and g2, each on Q. lobata (f2, f8), both disputed; and g1's color
  # term (f6) disputed too, by Ashmead 1897.
  defp dispute_package!(opts \\ []) do
    gall =
      batch()
      |> unique_batch_id()
      |> Map.put("format_version", 4)
      |> put_in(["source", "title"], "Galls of the oaks")
      |> put_in(["source", "authors"], ["Ashmead, W. H."])
      |> put_in(["source", "authored"], %{"date" => "1897", "as_written" => "1897"})
      |> then(fn gall ->
        case opts[:host] do
          nil ->
            gall

          {name, rank} ->
            put_in(gall, ["taxa", Access.at(1)], %{
              "ref" => "t2",
              "name_as_written" => name,
              "rank" => rank
            })
        end
      end)
      |> Map.update!("galls", fn galls ->
        galls ++
          [
            %{
              "ref" => "g2",
              "name_as_written" => "the small bud galls",
              "new" => true,
              "identified_by" => %{"inducer" => "t1"}
            }
          ]
      end)
      |> Map.update!("facts", fn facts ->
        facts ++
          [
            %{
              "id" => "f5",
              "stance" => "confirm",
              "kind" => "relationship",
              "type" => "inducer_of",
              "subject" => "t1",
              "object" => "g2",
              "evidence" => [%{"item" => "#/texts/1", "quote" => "Andricus quercuscalifornicus"}]
            },
            %{
              "id" => "f6",
              "stance" => "confirm",
              "kind" => "trait",
              "gall" => "g1",
              "trait" => "color",
              "term" => "pale tan",
              "category" => %{"value" => "tan"},
              "evidence" => [%{"item" => "#/texts/1", "quote" => "pale tan"}]
            },
            %{
              "id" => "f8",
              "stance" => "confirm",
              "kind" => "relationship",
              "type" => "host_of",
              "subject" => "t2",
              "object" => "g2",
              "evidence" => [
                %{"item" => "#/texts/2", "quote" => "earlier records from Q. douglasii"}
              ]
            }
          ]
      end)

    reason = "The Host is only an unknown oak. The red oak pairing is about another Gall."
    response = "Ashmead uses oak for the genus throughout. He pairs it with Quercus."

    findings =
      [
        finding("f2", reason, response,
          summary: "An unnamed oak is never paired with a scientific name."
        ),
        finding("f8", reason, response),
        finding("f6", "Only the dried gall is tan.", "Ashmead saw it so.")
      ]
      |> then(&if(opts[:single_host], do: Enum.reject(&1, fn f -> f["id"] == "f8" end), else: &1))

    package = package(gall: gall) |> with_review(findings, responded: true) |> deliver!()
    disputes = package |> Import.list_queue_items(kind: :dispute) |> Enum.sort_by(& &1.id)
    host = Enum.filter(disputes, &(&1.statement_ref in ["f2", "f8"]))
    [trait] = Enum.filter(disputes, &(&1.statement_ref == "f6"))
    %{package: package, host: host, trait: trait}
  end

  defp finding(id, reason, response, opts \\ []) do
    %{
      "batch" => "gall.json",
      "id" => id,
      "problem" => "unsupported",
      "reason" => reason,
      "reviewer" => "model-2",
      "response" => %{"decision" => "disagree", "reason" => response}
    }
    |> then(&if(opts[:summary], do: Map.put(&1, "summary", opts[:summary]), else: &1))
    |> then(fn f ->
      if opts[:answer],
        do: put_in(f, ["response", "summary"], opts[:answer]),
        else: f
    end)
  end

  describe "a group of disputes" do
    test "identical disputes are one question listing every Gall", %{conn: conn} do
      %{package: package, host: [first, second]} = dispute_package!()
      view = open(conn, package, first)
      card = "#q-#{first.id}"

      assert has_element?(
               view,
               "#{card} h2",
               "Should this statement go in for these 2 Galls: Q. lobata is the Host?"
             )

      refute has_element?(view, "#{card} [data-role=recommended]")
      pick(view, first, "Keep it: Q. lobata is the Host, for these 2 Galls")

      members = "#{card}-members"
      assert has_element?(view, "#{members}-#{first.id}", "the large stem galls")
      assert has_element?(view, "#{members}-#{first.id}", "Common on Q. lobata")
      assert has_element?(view, "#{members}-#{second.id}", "earlier records from Q. douglasii")
      assert has_element?(view, "#{members}-#{second.id}-tick[checked]")
      assert has_element?(view, "#{members} [data-role=passage]")
      assert has_element?(view, "#{card} [data-role=effect]", "It goes in for both Galls")
    end

    test "keeping it for every Gall but those unticked", %{conn: conn} do
      %{package: package, host: [first, second]} = dispute_package!()
      view = open(conn, package, first)
      card = "#q-#{first.id}"
      pick(view, first, "Keep it: Q. lobata is the Host, for these 2 Galls")
      members = "#{card}-members"

      view |> element("#{members}-#{second.id}-tick") |> render_click()
      refute has_element?(view, "#{members}-#{second.id}-tick[checked]")

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Kept for 1 of the 2 Galls; 1 dropped"
             )

      view |> element("#{members}-#{first.id}-tick") |> render_click()
      assert has_element?(view, "#{card} button[phx-click=decide][disabled]")

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "choose “Drop it for both” instead"
             )

      view |> element("#{members}-#{first.id}-tick") |> render_click()
      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert Import.get_queue_item!(first.id).decision == %{"keep" => true}
      assert Import.get_queue_item!(second.id).decision == %{"skip" => true}

      assert has_element?(
               view,
               "#row-#{first.id} [data-role=answer]",
               "Kept for 1 Gall; dropped for 1"
             )
    end

    test "dropping it for every Gall", %{conn: conn} do
      %{package: package, host: [first, second]} = dispute_package!()
      view = open(conn, package, first)
      pick(view, first, "Drop it for both")

      assert Import.get_queue_item!(first.id).decision == %{"skip" => true}
      assert Import.get_queue_item!(second.id).decision == %{"skip" => true}

      assert has_element?(view, "#row-#{first.id} [data-role=answer]", "Dropped for both Galls")
    end

    test "keeping it for every Gall, its Host read as another plant", %{conn: conn} do
      plant = plant_fixture(name: "Quercus fixtdouglasii")
      %{package: package, host: [first, second]} = dispute_package!()
      view = open(conn, package, first)
      card = "#q-#{first.id}"
      pick(view, first, "Keep it for these 2 Galls, as another plant")

      assert has_element?(view, "#{card} button[phx-click=decide][disabled]")

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Pick the plant meant from the search."
             )

      search(view, first, "plant", "fixtdouglasii")

      view
      |> element("#{card} [data-typeahead-results] button", "Quercus fixtdouglasii")
      |> render_click()

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "It goes in for every Gall, on Quercus fixtdouglasii."
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()

      reading = %{
        "name" => "Q. lobata",
        "taxon_id" => plant.id,
        "sensu" => "Ashmead 1897"
      }

      for item <- [first, second] do
        assert Import.get_queue_item!(item.id).decision == %{
                 "keep" => true,
                 "host_reading" => reading
               }
      end
    end

    test "a disputed Host that is a genus: its sections are listed first for the plant meant",
         %{conn: conn, quercus: quercus} do
      lobatae = plant_fixture(name: "Lobatae", rank: :section, parent: quercus)
      plant_fixture(name: "Quercus", rank: :section, parent: quercus)
      plant_fixture(name: "Quercus fixtvelutina", parent: lobatae)
      {:ok, _} = Taxa.add_common_name(test_actor(), lobatae, "Red Oaks")

      %{package: package, host: [first, second]} = dispute_package!(host: {"Quercus", "genus"})
      view = open(conn, package, first)
      card = "#q-#{first.id}"
      pick(view, first, "Keep it for these 2 Galls, as another plant")
      results = "#{card} [data-typeahead-results]"

      assert has_element?(view, results, "Lobatae")
      assert has_element?(view, results, "Red Oaks")

      search(view, first, "plant", "Lobatae")
      assert has_element?(view, "#{results} button", "Lobatae")

      view |> element("#{results} button", "Lobatae") |> render_click()

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "It goes in on Lobatae, for these 2 Galls only."
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()

      for item <- [first, second] do
        assert Import.get_queue_item!(item.id).decision == %{
                 "keep" => true,
                 "host_taxon_id" => lobatae.id
               }
      end

      assert Taxa.list_synonyms(lobatae.id) == []

      assert has_element?(
               view,
               "#row-#{first.id} [data-role=answer]",
               "Kept for both Galls, on sect. Lobatae"
             )
    end

    test "a single Host dispute kept as another plant says so once decided", %{conn: conn} do
      plant = plant_fixture(name: "Quercus fixtdouglasii")
      %{package: package, host: [single]} = dispute_package!(single_host: true)

      {:ok, _} =
        Import.decide_queue_item(test_actor(), single, %{
          "keep" => true,
          "host_reading" => %{"name" => "Q. lobata", "taxon_id" => plant.id}
        })

      {:ok, view, _html} = review(conn, package, "?view=all")

      assert has_element?(
               view,
               "#row-#{single.id} [data-role=answer]",
               "Kept, its Host read as Quercus fixtdouglasii"
             )
    end

    test "a single genus Host dispute kept on a section says so once decided", %{conn: conn} do
      quercus_taxa = Taxa.resolve_name("Quercus", rank: :genus, kingdom: "Plantae")
      {:ok, quercus} = quercus_taxa
      lobatae = plant_fixture(name: "Lobatae", rank: :section, parent: quercus)

      %{package: package, host: [single]} =
        dispute_package!(single_host: true, host: {"Quercus", "genus"})

      {:ok, _} =
        Import.decide_queue_item(test_actor(), single, %{
          "keep" => true,
          "host_taxon_id" => lobatae.id
        })

      {:ok, view, _html} = review(conn, package, "?view=all")

      assert has_element?(
               view,
               "#row-#{single.id} [data-role=answer]",
               "Kept, its Host set to sect. Lobatae"
             )
    end
  end

  describe "a dispute about a Trait term" do
    @words "The galls are ovoid and globular, attached by a small point."

    defp shape_doc do
      words = %{
        "self_ref" => "#/texts/5",
        "label" => "text",
        "content_layer" => "body",
        "text" => @words,
        "prov" => [%{"page_no" => 2, "bbox" => %{}, "charspan" => [0, 0]}],
        "children" => []
      }

      Gallformers.DoclingFixtures.document()
      |> Map.update!("texts", &(&1 ++ [words]))
      |> update_in(["body", "children"], &(&1 ++ [%{"$ref" => "#/texts/5"}]))
    end

    # The producer placed "globular" under globular; a checker disputes it.
    defp shape_dispute! do
      shape = %{
        "id" => "f6",
        "stance" => "confirm",
        "kind" => "trait",
        "gall" => "g1",
        "trait" => "shape",
        "term" => "globular",
        "category" => %{"value" => "globular"},
        "evidence" => [%{"item" => "#/texts/5", "quote" => "globular"}]
      }

      finding = %{
        "batch" => "gall.json",
        "id" => "f6",
        "problem" => "unsupported",
        "reason" => "the quote does not say so",
        "response" => %{"decision" => "disagree", "reason" => "it does"}
      }

      gall =
        batch()
        |> unique_batch_id()
        |> Map.put("format_version", 4)
        |> put_in(["taxa", Access.at(1), "name_as_written"], "Quercus lobata")
        |> Map.update!("facts", &(&1 ++ [shape]))

      package =
        package(gall: gall, doc: shape_doc())
        |> with_review([finding], responded: true)
        |> deliver!()

      [dispute] = Import.list_queue_items(package, kind: :dispute)
      {package, dispute}
    end

    defp map_to(view, card, values) do
      view |> element("#{card}-f6-values") |> render_click()
      for v <- values, do: view |> element("#{card}-f6-list-#{v}") |> render_click()
      view |> element("#{card} button[phx-click=trait_save]") |> render_click()
    end

    test "values other than the producer's are decided as those values", %{conn: conn} do
      {package, dispute} = shape_dispute!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      card = "#q-#{dispute.id}"

      assert has_element?(view, "#{card} [data-role=pipeline]", "The producer mapped")
      map_to(view, card, ["globular", "spindle"])

      assert Import.get_queue_item!(dispute.id).decision == %{"values" => ["globular", "spindle"]}
    end

    test "exactly the producer's values keep it as the producer placed it", %{conn: conn} do
      {package, dispute} = shape_dispute!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      map_to(view, "#q-#{dispute.id}", ["globular"])

      assert Import.get_queue_item!(dispute.id).decision == %{"keep" => true}
    end
  end
end
