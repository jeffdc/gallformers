defmodule GallformersWeb.Admin.ReviewLive.ReviewTest do
  @moduledoc """
  One Source's review, one thing at a time (matter `6611`, Task 8): the
  first question and the rail, deciding in one click and moving on with
  Undo, skipping, the hedged statements, the Everything list, what
  approving will add, Approve and Deny, and a Trait term answered Gall by
  Gall.

  Not async: packages create Sources (unique titles) and the Catalog
  vocabularies are loaded.
  """
  use GallformersWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  import Gallformers.CatalogFixtures
  import Gallformers.AuditFixtures, only: [curator_change: 4]
  import Gallformers.DataCase, only: [audit_test_metadata: 1, test_actor: 0]
  import Gallformers.ImportFixtures
  import Gallformers.INaturalistFixtures
  import Gallformers.TaxaFixtures
  import GallformersWeb.AdminLiveHelpers

  alias Gallformers.Catalog
  alias Gallformers.DoclingFixtures
  alias Gallformers.Import
  alias Gallformers.Import.Package
  alias Gallformers.Import.QueueItem
  alias Gallformers.Repo
  alias Gallformers.Storage.Private
  alias Gallformers.Storage.PrivateStub

  setup %{conn: conn} do
    {conn, _user} = log_in_admin(conn, "Rita Reviewer")
    %{conn: conn}
  end

  setup :audit_test_metadata

  @unmapped %{
    "term" => "lignified",
    "slot" => "other",
    "gall" => "g1",
    "evidence" => [%{"item" => "#/texts/3", "quote" => "an external parasitoid"}],
    "note" => "for one Host only"
  }

  # A package awaiting review, by Ashmead: its Host and names wait (holding
  # approval), a hedged statement apart.
  defp awaiting!(unmapped \\ [@unmapped]) do
    load_vocab!()

    gall =
      batch()
      |> unique_batch_id()
      |> put_in(["source", "title"], "Galls of the oaks")
      |> put_in(["source", "authored"], %{"date" => "1897", "as_written" => "1897"})
      |> put_in(["source", "authors"], ["Ashmead, W. H."])
      |> Map.put("unmapped", unmapped)

    package(gall: gall) |> with_review() |> deliver!()
  end

  # A package whose names all resolve: only its hedged statement is open.
  defp settled! do
    plant_fixture(name: "Quercus lobata")
    taxon_fixture(name: "Andricus quercuscalifornicus", kingdom: "Animalia")
    taxon_fixture(name: "Torymus", rank: :genus, kingdom: "Animalia")
    load_vocab!()

    gall =
      batch()
      |> unique_batch_id()
      |> put_in(["source", "title"], "A ready paper")
      |> put_in(["source", "authors"], ["Ashmead, W. H."])
      |> put_in(["taxa", Access.at(1), "name_as_written"], "Quercus lobata")
      |> put_in(["galls", Access.at(0), "new"], true)
      |> Map.put("unmapped", [@unmapped])

    package(gall: gall) |> with_review() |> deliver!()
  end

  @words "The galls are pale tan, rough; the bud galls pale tan and lumpy, tannish all over."

  defp doc do
    words = %{
      "self_ref" => "#/texts/5",
      "label" => "text",
      "content_layer" => "body",
      "text" => @words,
      "prov" => [%{"page_no" => 2, "bbox" => %{}, "charspan" => [0, 0]}],
      "children" => []
    }

    DoclingFixtures.document()
    |> Map.update!("texts", &(&1 ++ [words]))
    |> update_in(["body", "children"], &(&1 ++ [%{"$ref" => "#/texts/5"}]))
  end

  defp trait(id, gall, quote, term \\ "pale tan") do
    %{
      "id" => id,
      "stance" => "confirm",
      "kind" => "trait",
      "gall" => gall,
      "trait" => "color",
      "term" => term,
      "category" => %{"value" => "tan"},
      "evidence" => [%{"item" => "#/texts/5", "quote" => quote}]
    }
  end

  # g1 and g2 with the color term "pale tan": the producer says tan for
  # both; the checker white for g1 (with its reason) and tan for g2.
  defp delivered!(placements \\ nil, findings \\ [], more \\ []) do
    gall =
      batch()
      |> unique_batch_id()
      |> Map.put("format_version", 4)
      |> put_in(["source", "title"], "Galls of the oaks")
      |> put_in(["source", "authors"], ["Ashmead, W. H."])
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
            trait("f6", "g1", "pale tan, rough"),
            trait("f7", "g2", "pale tan and lumpy")
          ] ++ more
      end)

    placements =
      placements ||
        [
          %{"id" => "f6", "category" => %{"value" => "white"}, "reason" => "pale reads as white"},
          %{"id" => "f7", "category" => %{"value" => "tan"}}
        ]

    package =
      package(gall: gall, doc: doc())
      |> with_review(findings, placements: placements, responded: true)
      |> deliver!()

    [item | _] = Import.list_queue_items(package, kind: :trait_term)
    %{package: package, item: item}
  end

  # Two new color terms most readers placed under tan (the producer and
  # checker 1; checker 2 says white): two suggested answers, the readers'
  # own, not a proposal the back end stored.
  defp agreed_terms! do
    placements =
      for id <- ["f6", "f7", "f8"], {reviewer, c} <- [{"model-1", "tan"}, {"model-2", "white"}] do
        %{"id" => id, "reviewer" => reviewer, "category" => %{"value" => c}}
      end

    %{package: package} =
      delivered!(placements, [], [trait("f8", "g1", "tannish all over", "tannish")])

    {package, Import.list_queue_items(package, kind: :trait_term)}
  end

  defp review(conn, package, query \\ ""),
    do: live(conn, "/admin/review/packages/#{package.id}#{query}")

  defp open_items(package),
    do: package |> Import.list_queue_items() |> Enum.filter(&(&1.status == :open))

  # The question on the page: its item's ID, from the card's id.
  defp current_id(view) do
    view
    |> render()
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[id^=q-][id$=-card]")
    |> LazyHTML.attribute("id")
    |> List.first()
    |> then(&(&1 && &1 |> String.trim_leading("q-") |> String.trim_trailing("-card")))
  end

  # The one-click answer labelled `label` on the current card.
  defp use_answer(view, label, id \\ nil) do
    id = id || current_id(view)

    option =
      view
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("[id^='q-#{id}-c']")
      |> Enum.filter(&(&1 |> LazyHTML.attribute("id") |> hd() |> String.match?(~r/-c\d+$/)))
      |> Enum.find(&(LazyHTML.text(LazyHTML.query(&1, "[data-role=label]")) =~ label))

    assert option, "no answer “#{label}” on question #{id}"
    value = option |> LazyHTML.query("button") |> LazyHTML.attribute("phx-value-choice") |> hd()
    view |> element("#q-#{id} button[phx-value-choice='#{value}']") |> render_click()
    id
  end

  describe "one at a time" do
    test "opens on the first question, the rail saying how far along", %{conn: conn} do
      package = awaiting!()
      open = open_items(package)
      {:ok, view, _html} = review(conn, package)

      assert has_element?(view, "h1", "Ashmead 1897")
      assert current_id(view) != nil
      assert has_element?(view, "[data-role=answered]", "0 of")
      assert has_element?(view, "button[phx-click=approve][disabled]")
      assert has_element?(view, "[data-role=approve-why]", "marked questions")
      assert has_element?(view, "nav[aria-label=Stages] [aria-current=step]", "Names")
      assert length(open) > 1
    end

    test "asks “Which Source this is” first, answered in one click", %{conn: conn} do
      package = awaiting!()
      [batch] = Import.list_batches(package)
      held = source_fixture("Galls of the oaks, again", "1897")

      item =
        %QueueItem{}
        |> QueueItem.create_changeset(%{
          package_id: package.id,
          batch_id: batch.id,
          kind: :ambiguous_match,
          statement_ref: "source",
          subject: %{"title" => "Galls of the oaks", "citation" => "Ashmead 1897."},
          proposal: %{"candidate_ids" => [held.id]}
        })
        |> Repo.insert!()

      {:ok, view, _html} = review(conn, package)

      assert current_id(view) == "#{item.id}"
      assert has_element?(view, "#q-#{item.id} h2", "a Source we already have")

      use_answer(view, held.title)
      assert Import.get_queue_item!(item.id).decision == %{"source_id" => held.id}
    end

    test "a Host question says in a line what WCVP has for the name", %{conn: conn} do
      package = awaiting!()
      host = Enum.find(open_items(package), &(&1.kind == :unresolved_host))
      {:ok, view, _html} = review(conn, package)

      assert current_id(view) == "#{host.id}"
      render_async(view)
      assert has_element?(view, "#q-#{host.id} p[data-role=wcvp]", "WCVP")
      assert has_element?(view, "#q-#{host.id} [data-role=known]", "Missing:")
    end

    test "what we already have counts a genus's species in its sections too", %{conn: conn} do
      genus =
        plant_fixture(name: "Fixtquercus#{System.unique_integer([:positive])}", rank: :genus)

      section = plant_fixture(name: "Fixtsectio", rank: :section, parent: genus)
      plant_fixture(name: "#{Gallformers.Taxa.accepted_name(genus)} alba", parent: section)
      plant_fixture(name: "#{Gallformers.Taxa.accepted_name(genus)} rubra", parent: genus)
      package = awaiting!()
      host = Enum.find(open_items(package), &(&1.kind == :unresolved_host))
      name = "#{Gallformers.Taxa.accepted_name(genus)} zzlobata"

      {:ok, _} =
        host
        |> Ecto.Changeset.change(subject: %{host.subject | "name_as_written" => name})
        |> Repo.update()

      {:ok, view, _html} = review(conn, package)

      assert has_element?(
               view,
               "#q-#{host.id} [data-role=known]",
               "Genus #{Gallformers.Taxa.accepted_name(genus)}, with 2 species"
             )
    end

    test "Skip for now moves on to the next question, the skipped one last", %{conn: conn} do
      package = awaiting!()
      {:ok, view, _html} = review(conn, package)
      first = current_id(view)

      view |> element("#q-#{first} button[phx-click=skip]") |> render_click()

      refute current_id(view) == first
    end

    test "a refused Undo on the answer just given says why, and links to the record to change",
         %{conn: conn} do
      stub_inat_taxa()
      package = awaiting!()
      host = Enum.find(open_items(package), &(&1.kind == :unresolved_host))
      plant = plant_fixture(name: "Quercus douglasii")
      {:ok, view, _html} = review(conn, package)
      card = "#q-#{host.id}"

      use_answer(view, "Find it…", host.id)
      view |> with_target(card) |> render_hook("search_plant", %{"value" => "Quercus doug"})
      render_async(view)

      view
      |> element("#{card} [data-typeahead-results] button", "Quercus douglasii")
      |> render_click()

      view |> element("#{card} button[phx-click=decide]") |> render_click()
      [synonym] = Gallformers.Taxa.list_synonyms(plant)

      curator_change("Bea Curator", "test.edit", -1, [
        {"taxon_names", "update",
         %{"id" => synonym.id, "taxon_id" => plant.id, "name" => synonym.name}}
      ])

      view |> element("#saved button", "Undo") |> render_click()

      assert has_element?(view, "#undo-refusal", "was edited by Bea Curator")

      assert has_element?(
               view,
               "#undo-refusal a[href='/admin/taxonomy/#{plant.id}']"
             )
    end

    test "an answer is taken in one click; the page says so, moves on, and can undo it",
         %{conn: conn} do
      package = awaiting!()
      {:ok, view, _html} = review(conn, package)

      id = use_answer(view, "Leave it out")

      assert Import.get_queue_item!(String.to_integer(id)).status == :decided
      assert has_element?(view, "#saved", "Saved:")
      refute current_id(view) == id

      view |> element("#saved button", "Undo") |> render_click()

      assert Import.get_queue_item!(String.to_integer(id)).status == :open
      refute has_element?(view, "#saved")
    end

    test "the hedged statements open from the rail, and Back returns", %{conn: conn} do
      package = awaiting!()
      {:ok, view, _html} = review(conn, package)

      view |> element("button[phx-click=hedges]") |> render_click()
      assert_patched(view, "/admin/review/packages/#{package.id}?hedges=")
      assert has_element?(view, "#unit h2", "Hedged statements")
      assert has_element?(view, "#unit li", "lignified")

      view |> element("#unit button", "Back to the questions") |> render_click()
      assert current_id(view) != nil
    end

    test "an item settled elsewhere says so", %{conn: conn} do
      stub_inat_taxa()
      package = awaiting!()
      host = Enum.find(open_items(package), &(&1.kind == :unresolved_host))
      plant_fixture(name: "Quercus douglasii")
      {:ok, view, _html} = review(conn, package)
      card = "#q-#{host.id}"

      use_answer(view, "Find it…", host.id)
      view |> with_target(card) |> render_hook("search_plant", %{"value" => "Quercus doug"})
      render_async(view)

      view
      |> element("#{card} [data-typeahead-results] button", "Quercus douglasii")
      |> render_click()

      Repo.delete!(host)
      html = view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert html =~ "Another decision settled this item"
    end

    test "a note saves on its own, without deciding", %{conn: conn} do
      package = awaiting!()
      hedge = Enum.find(open_items(package), &(&1.subject["term"] == "lignified"))
      {:ok, view, _html} = review(conn, package, "?hedges")
      view |> element("#unit li[data-id='#{hedge.id}'] button", "Add it…") |> render_click()
      card = "#q-#{hedge.id}"

      view |> element("#{card}-card button", "Add a note…") |> render_click()
      form = "#{card}-note-form"

      view |> form(form, %{"note" => "   "}) |> render_submit()
      assert has_element?(view, card, "Write the note first.")
      assert Import.list_notes(hedge) == []

      view |> form(form, %{"note" => "Woody, but no value fits."}) |> render_submit()

      assert has_element?(view, "#{card}-card-notes", "Woody, but no value fits.")
      assert has_element?(view, "#{card}-card-notes", "Rita Reviewer")
      assert [%{text: "Woody, but no value fits."}] = Import.list_notes(hedge)
      assert %QueueItem{status: :open, decision: nil} = Import.get_queue_item!(hedge.id)

      use_answer(view, "Leave it out", hedge.id)

      assert Import.get_queue_item!(hedge.id).decision == %{"keep" => true}
      assert [%{text: "Woody, but no value fits."}] = Import.list_notes(hedge)
    end

    test "a statement set aside for its place: the place picked is recorded", %{conn: conn} do
      hills = %{@unmapped | "term" => "the hills", "slot" => "place"}
      package = awaiting!([hills])
      hedge = Enum.find(open_items(package), &(&1.subject["term"] == "the hills"))
      {:ok, view, _html} = review(conn, package, "?hedges")
      view |> element("#unit li[data-id='#{hedge.id}'] button", "Add it…") |> render_click()
      card = "#q-#{hedge.id}"
      use_answer(view, "Add it…", hedge.id)
      results = "#{card} [data-typeahead-results] button"

      view |> with_target(card) |> render_hook("search_place", %{"value" => "Canada"})
      refute has_element?(view, results)

      view |> with_target(card) |> render_hook("search_place", %{"value" => "Albert"})
      assert has_element?(view, results, "Canada")

      view |> element(results, "Alberta") |> render_click()
      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert inspect(Import.get_queue_item!(hedge.id).decision) =~ "CA-AB"
    end

    test "Read the Source opens the whole text, the question's quotes marked; Back shuts it",
         %{conn: conn} do
      package = awaiting!()
      host = Enum.find(open_items(package), &(&1.kind == :unresolved_host))
      {:ok, view, _html} = review(conn, package)
      card = "#q-#{host.id}"
      refute has_element?(view, "#source-reader")

      view |> element("#{card}-card button", "Read the Source") |> render_click()

      assert has_element?(view, "aside#source-reader")
      assert has_element?(view, "#source-reader [data-role=question]", "Q. lobata")
      assert has_element?(view, "#source-reader-body [data-cited]", "Common on Q. lobata")
      refute has_element?(view, "#source-reader-body [data-cited]", "external parasitoid")
      assert has_element?(view, "#source-reader-body [data-role=block]", "external parasitoid")
      assert has_element?(view, "#review[data-reading]")

      view |> element("#source-reader button", "Back to the question") |> render_click()
      refute has_element?(view, "#source-reader")
      refute has_element?(view, "#review[data-reading]")
    end

    test "without the Source's text, no quote has a passage and no question has Read the Source",
         %{conn: conn} do
      package = awaiting!()
      :ok = Private.put(package.s3_prefix <> "document.json", "not json")
      host = Enum.find(open_items(package), &(&1.kind == :unresolved_host))
      {:ok, view, _html} = review(conn, package)
      card = "#q-#{host.id}"

      assert has_element?(view, card, "Common on Q. lobata")
      refute has_element?(view, "#{card} [data-role=passage]")
      refute has_element?(view, "#{card}-card button", "Read the Source")
    end

    test "a hedged statement's Add it… opens its question", %{conn: conn} do
      package = awaiting!()
      hedge = Enum.find(open_items(package), &(&1.subject["term"] == "lignified"))
      {:ok, view, _html} = review(conn, package, "?hedges")

      refute has_element?(view, "#q-#{hedge.id}-card")
      view |> element("#unit li[data-id='#{hedge.id}'] button", "Add it…") |> render_click()

      assert has_element?(view, "#q-#{hedge.id}-card [data-role=label]", "Leave it out")
    end

    test "a group's Leave the rest out leaves its open hedged statements out, with Undo",
         %{conn: conn} do
      package = awaiting!()
      hedge = Enum.find(open_items(package), &(&1.subject["term"] == "lignified"))
      {:ok, view, _html} = review(conn, package, "?hedges")

      view |> element("#unit li[data-id='#{hedge.id}'] button", "Add it…") |> render_click()
      view |> element("#unit button", "Leave the rest out (1)") |> render_click()

      assert Import.get_queue_item!(hedge.id).status == :decided
      refute has_element?(view, "#q-#{hedge.id}-card")
      assert has_element?(view, "#saved", "Left 1 hedged statement out.")
      refute has_element?(view, "#unit li[data-id='#{hedge.id}']")

      view |> element("#saved button", "Undo") |> render_click()
      assert Import.get_queue_item!(hedge.id).status == :open
    end

    test "a suggestion can be rejected, keeping its question open; Undo restores it",
         %{conn: conn} do
      package = awaiting!()
      hedge = Enum.find(open_items(package), &(&1.subject["term"] == "lignified"))
      {:ok, view, _html} = review(conn, package, "?hedges")
      view |> element("#unit li[data-id='#{hedge.id}'] button", "Add it…") |> render_click()
      card = "#q-#{hedge.id}"

      view |> element("#{card}-reject", "Reject the suggestion") |> render_click()

      assert %{status: :open, proposal_rejected_at: %DateTime{}} =
               Import.get_queue_item!(hedge.id)

      assert has_element?(view, card, "You rejected the suggestion.")
      refute has_element?(view, "#{card}-reject")
      refute has_element?(view, "#{card} [data-role=recommended]")
      refute has_element?(view, "#{card} [data-role=tag-best]")

      view |> element("#{card}-restore", "Undo") |> render_click()
      assert %{proposal_rejected_at: nil} = Import.get_queue_item!(hedge.id)
      assert has_element?(view, "#{card}-reject")
    end

    test "with nothing left, it shows what approving will add, and Approve applies",
         %{conn: conn} do
      package = settled!()
      {:ok, view, _html} = review(conn, package)

      assert has_element?(view, "#unit h2", "What approving will add")
      render_async(view, 5_000)
      assert has_element?(view, "#facts")

      refute has_element?(view, "button[phx-click=approve][disabled]")
      view |> element("button[phx-click=approve]") |> render_click()

      assert Import.get_package!(package.id).status in [:approved, :applying, :applied]
    end

    test "says so when the Source's files can't be read", %{conn: conn} do
      package = settled!()
      PrivateStub.fail_reads(:timeout)

      {:ok, view, _html} = review(conn, package)
      render_async(view, 5_000)
      assert has_element?(view, "#unit", "couldn't be worked out")
    end

    test "says the list is incomplete when a batch can't be worked out", %{conn: conn} do
      package = settled!()
      {:ok, _} = package |> Ecto.Changeset.change(s3_prefix: "gone/") |> Repo.update()

      {:ok, view, _html} = review(conn, package)
      render_async(view, 5_000)
      assert has_element?(view, "#facts-incomplete", "this isn't everything")
      refute has_element?(view, "#unit", "Approving adds nothing new")
    end

    test "Deny asks for a reason, then denies the Source", %{conn: conn} do
      package = awaiting!()
      {:ok, view, _html} = review(conn, package)

      view |> element("button[phx-click=deny_open]") |> render_click()
      assert has_element?(view, "#deny-modal")

      view |> form("#deny-form", deny: %{reason: "Not a gall paper"}) |> render_submit()

      assert %Package{status: :denied} = Import.get_package!(package.id)
    end
  end

  describe "a Trait term" do
    test "is answered Gall by Gall, what most readers chose ticked to start with",
         %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      card = "#q-#{item.id}"

      assert has_element?(view, "#{card} h2", "What does “pale tan” mean for these 2 Galls?")
      assert has_element?(view, "#{card}-gall-g1 [data-role=pipeline]", "couldn't agree")
      assert has_element?(view, "#{card}-gall-g2 [data-role=pipeline]", "suggests tan")
      assert has_element?(view, "#{card}-g2-values[checked]")
      assert has_element?(view, "#{card}-g2-list-tan[checked]")
      assert has_element?(view, "#{card} button[phx-click=trait_save][disabled]")

      view |> element("#{card}-g1-values") |> render_click()
      view |> element("#{card}-g1-list-white") |> render_click()
      view |> element("#{card} button[phx-click=trait_save]") |> render_click()

      decided = Import.get_queue_item!(item.id)
      assert decided.status == :decided
      assert decided.decision == %{"categories" => %{"g1" => ["white"], "g2" => ["tan"]}}
    end

    test "a Gall's quote is read in the Source, and the next Gall's from there", %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      gall = "#q-#{item.id}-gall-g2"

      assert has_element?(view, "#{gall} [data-role=excerpt]", "“pale tan and lumpy”")
      assert has_element?(view, "#{gall} [data-role=passage] mark", "pale tan and lumpy")

      # Both quotes are from one block: only the one asked for is marked.
      view |> element("#{gall} [data-role=look]") |> render_click()
      assert has_element?(view, "#source-reader-quotes", "Quote 2 of 2")
      assert has_element?(view, "#source-reader-body mark", "pale tan and lumpy")
      refute has_element?(view, "#source-reader-body mark", "pale tan, rough")

      view |> element("#source-reader-find") |> render_change(%{"find" => "lumpy"})
      view |> element("#source-reader-quotes button", "Previous") |> render_click()
      assert has_element?(view, "#source-reader-quotes", "Quote 1 of 2")
      assert has_element?(view, "#source-reader-body mark", "pale tan, rough")
      # Stepping leaves the find.
      refute has_element?(view, "#source-reader-hits")
    end

    test "one Gall's answer can be used for the others", %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      card = "#q-#{item.id}"

      view
      |> element("#{card}-gall-g2 button[phx-click=trait_all]", "Use this for the other 1 Gall")
      |> render_click()

      assert has_element?(view, "#{card}-g1-list-tan[checked]")
      view |> element("#{card} button[phx-click=trait_save]") |> render_click()

      assert Import.get_queue_item!(item.id).status == :decided
    end

    test "a reader's value places the term for every Source, in one click", %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")

      assert has_element?(
               view,
               "#q-#{item.id} p",
               "What “pale tan” means, here and in every Source from now on"
             )

      use_answer(view, "tan", item.id)

      assert Import.get_queue_item!(item.id).decision == %{"place" => "tan"}
      assert %{status: :placed, categories: ["tan"]} = Catalog.get_term("color", "pale tan")
    end

    test "another value, searched", %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      card = "#q-#{item.id}"

      use_answer(view, "Another color", item.id)

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Choose a color value from the list."
             )

      view |> element("#{card} form[phx-change=filter_values]") |> render_change(%{"q" => "bro"})
      pick = "#{card} [id^='q-#{item.id}-pick-']"
      refute has_element?(view, "#{pick} input[value=red]")
      view |> element("#{pick} input[value=brown]") |> render_click()

      assert has_element?(view, "#{card} [data-role=effect]", "The 2 Galls here get brown.")
      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert Import.get_queue_item!(item.id).decision == %{"place" => "brown"}

      assert %{status: :placed, categories: ["brown"], placed_by: :curator} =
               Catalog.get_term("color", "pale tan")
    end

    test "more than one value: the readers' ticked first, at least two", %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      card = "#q-#{item.id}"

      use_answer(view, "More than one color", item.id)
      pick = "#{card} [id^='q-#{item.id}-pick-']"
      assert has_element?(view, "#{pick} input[value=tan][checked]")
      assert has_element?(view, "#{pick} input[value=white][checked]")

      view |> element("#{pick} input[value=white]") |> render_click()
      assert has_element?(view, "#{card} button[phx-click=decide][disabled]")
      view |> element("#{pick} input[value=brown]") |> render_click()
      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert %{"place" => placed} = Import.get_queue_item!(item.id).decision
      assert Enum.sort(placed) == ["brown", "tan"]
    end

    test "a term that fits no value goes to the superadmins", %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")

      use_answer(view, "Fits no color", item.id)

      assert Import.get_queue_item!(item.id).decision == %{"no_fit" => true}
      assert %{status: :no_fit} = Catalog.get_term("color", "pale tan")
    end

    test "a term whose readers chose differently per Gall shows their suggestion and tally",
         %{conn: conn} do
      placements =
        for {id, value} <- [{"f6", "tan"}, {"f7", "white"}],
            reviewer <- ["model-1", "model-2"],
            do: %{"id" => id, "reviewer" => reviewer, "category" => %{"value" => value}}

      %{package: package, item: item} = delivered!(placements)
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      card = "#q-#{item.id}"

      assert has_element?(view, "#{card} [data-role=suggested]", "It depends on the Gall")

      assert has_element?(
               view,
               "#{card} [data-role=suggested] [data-role=tally]",
               "The readers chose differently for different Galls"
             )

      assert has_element?(view, "#{card}-g1-list-tan[checked]")
      assert has_element?(view, "#{card}-g2-list-white[checked]")

      view |> element("#{card} button[phx-click=trait_save]") |> render_click()

      assert Import.get_queue_item!(item.id).decision == %{
               "categories" => %{"g1" => ["tan"], "g2" => ["white"]}
             }
    end

    test "a Trait term kept as text for one Gall records nil for it", %{conn: conn} do
      %{package: package, item: item} = delivered!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")
      card = "#q-#{item.id}"

      view |> element("#{card}-g1-text") |> render_click()
      view |> element("#{card} button[phx-click=trait_save]") |> render_click()

      assert Import.get_queue_item!(item.id).decision == %{
               "categories" => %{"g1" => nil, "g2" => ["tan"]}
             }
    end
  end

  describe "the way in" do
    # A delivered package of `source`, which Gallformers holds.
    defp matched!(source) do
      gall =
        batch()
        |> unique_batch_id()
        |> put_in(["source", "title"], "Galls of the oaks")
        |> put_in(["source", "citation"], source.citation)

      package = package(gall: gall) |> with_review() |> deliver!()
      assert package.source_id == source.id
      package
    end

    # Open questions that count as left: all but what was set aside.
    defp questions_left(package) do
      Enum.count(
        Import.list_queue_items(package),
        &(&1.status == :open and
            &1.kind not in [:set_aside_statement, :trait_term])
      )
    end

    test "the Sources list and the Source's page link to its review, with the questions left",
         %{conn: conn} do
      source = source_fixture("Ashmead, W. H. 1897. Galls of the oaks", "1897")
      package = matched!(source)
      left = questions_left(package)
      assert left > 1

      {:ok, view, _html} = live(conn, ~p"/admin/sources")
      view |> form("#source-search-form", %{query: source.title}) |> render_change()

      assert has_element?(
               view,
               "#source-#{source.id} a[href='/admin/review/sources/#{source.id}']",
               "Being reviewed: #{left} questions left"
             )

      {:ok, view, _html} = live(conn, ~p"/admin/sources/#{source.id}")

      assert has_element?(
               view,
               "#source-review a[href='/admin/review/sources/#{source.id}']",
               "Being reviewed: #{left} questions left"
             )

      {:ok, view, _html} = live(conn, ~p"/admin/review/sources/#{source.id}")
      assert has_element?(view, "h1", "Weld 1897")
      assert has_element?(view, "aside a[href='/admin/sources/#{source.id}']")
    end

    test "the Gallformers notes Source opens its notes page", %{conn: conn} do
      gallformers = Gallformers.Sources.get_gallformers_source()

      assert {:error, {:live_redirect, %{to: "/admin/review/notes"}}} =
               live(conn, ~p"/admin/review/sources/#{gallformers.id}")
    end
  end

  describe "a batch of suggested answers" do
    test "Accept all decides each as suggested", %{conn: conn} do
      {package, [_, _] = items} = agreed_terms!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")

      assert has_element?(view, "#unit h2", "have suggested answers")
      view |> element("#unit button[phx-click=accept_batch]", "Accept all 2") |> render_click()

      for item <- items do
        assert %{status: :decided, decision: %{"place" => "tan"}} =
                 Import.get_queue_item!(item.id)
      end

      assert has_element?(view, "#saved", "Accepted 2 suggested answers.")
    end

    test "an unticked one isn't accepted and comes next on its own", %{conn: conn} do
      {package, [first, second]} = agreed_terms!()
      {:ok, view, _html} = review(conn, package, "?stage=traits")

      view |> element("#unit input[phx-value-id='#{second.id}']") |> render_click()

      view
      |> element("#unit button[phx-click=accept_batch]", "Accept the 1 ticked")
      |> render_click()

      assert Import.get_queue_item!(first.id).status == :decided
      assert Import.get_queue_item!(second.id).status == :open
      assert current_id(view) == "#{second.id}"
    end
  end

  describe "the other names mentioned in the Source" do
    # A name the Source prints, a plant we hold with a Gall on it, that no
    # batch declares (`c8c3` item 12).
    defp missed!(package) do
      [batch] = Import.list_batches(package)
      alba = plant_fixture(name: "Quercus alba")
      gall = gall_fixture(name: "Quercus alba bullet gall")
      legacy = source_fixture("Legacy", "1990")

      {:ok, _} =
        Gallformers.Catalog.assert_relationship(
          Gallformers.DataCase.test_actor(),
          %{type: "host_of", subject_taxon_id: alba.id, object_gall_id: gall.id},
          confirm(legacy)
        )

      item =
        %QueueItem{}
        |> QueueItem.create_changeset(%{
          package_id: package.id,
          batch_id: batch.id,
          kind: :missed_name,
          statement_ref: "n:quercus alba",
          subject: %{
            "name" => "Quercus alba",
            "normalized" => "quercus alba",
            "taxon_ids" => [alba.id],
            "items" => ["#/texts/3"],
            "pages" => [12]
          }
        })
        |> Repo.insert!()

      %{item: item, alba: alba, gall: gall}
    end

    test "are a line in the rail, and a list to look over", %{conn: conn} do
      package = awaiting!()
      %{item: item} = missed!(package)
      {:ok, view, _html} = review(conn, package)

      refute current_id(view) == "#{item.id}"

      view
      |> element("button[phx-click=missed]", "1 other name mentioned in the Source")
      |> render_click()

      assert has_element?(view, "#unit h2", "Other names mentioned in the Source")

      assert has_element?(
               view,
               "#unit p",
               "Checking them is optional and doesn't hold up approval"
             )

      assert has_element?(view, "#unit li[data-id='#{item.id}']", "Quercus alba · p. 12")

      view |> element("#unit li[data-id='#{item.id}'] button", "Look at it…") |> render_click()

      # Where the Source prints it is open to read, and to look at in place.
      assert has_element?(view, "#q-#{item.id} button[aria-expanded=true]", "Hide the passage")
      assert has_element?(view, "#q-#{item.id} [data-role=passage] [data-cited]", "parasitoid")
      view |> element("#q-#{item.id} [data-role=look]") |> render_click()
      assert has_element?(view, "#source-reader-body [data-cited]", "parasitoid")

      use_answer(view, "Not needed")

      assert Import.get_queue_item!(item.id).decision == %{"dismiss" => true}
    end

    test "Add a statement… offers the plant's Galls first, and states it", %{conn: conn} do
      package = awaiting!()
      %{item: item, alba: alba, gall: gall} = missed!(package)
      {:ok, view, _html} = review(conn, package, "?missed")

      view |> element("#unit li[data-id='#{item.id}'] button", "Look at it…") |> render_click()
      use_answer(view, "Add a statement…")

      card = "#q-#{item.id}"
      assert has_element?(view, "#{card} [data-role=follow]", gall.name)
      view |> element("#{card} [data-role=follow] [phx-value-id='#{gall.id}']") |> render_click()
      assert has_element?(view, "#{card} [data-role=effect]", "Quercus alba is a Host of")
      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert Import.get_queue_item!(item.id).decision == %{
               "state" => %{
                 "kind" => "host_of",
                 "taxon_id" => alba.id,
                 "gall_id" => gall.id,
                 "items" => ["#/texts/3"]
               }
             }
    end

    test "the last step says how many are left to look over", %{conn: conn} do
      package = settled!()
      missed!(package)
      {:ok, view, _html} = review(conn, package)

      assert has_element?(view, "#unit h2", "What approving will add")

      assert has_element?(
               view,
               "#unit button[phx-click=missed]",
               "1 other name mentioned in the Source"
             )
    end
  end

  describe "a taxon's candidates" do
    test "three show, then Show the other 1 opens the rest in place; each opens its page",
         %{conn: conn} do
      package = awaiting!()
      item = Enum.find(open_items(package), &(&1.subject["name_as_written"] == "Torymus"))

      [a | _] =
        taxa =
        for n <- ~w(alpha beta gamma delta),
            do: taxon_fixture(name: "Candidus #{n}", kingdom: "Animalia")

      ids = Enum.map(taxa, & &1.id)

      {:ok, _} =
        item |> Ecto.Changeset.change(proposal: %{"candidate_ids" => ids}) |> Repo.update()

      {:ok, view, _html} = review(conn, package, "?view=all")
      view |> element("#row-#{item.id} button") |> render_click()
      card = "#q-#{item.id}"

      assert has_element?(view, "#{card} [data-role=label]", "Use Candidus alpha")
      refute has_element?(view, "#{card} [data-role=label]", "Use Candidus delta")
      assert has_element?(view, "#{card} a[href='/admin/taxonomy/#{a.id}']", "Open ↗")

      view |> element("#{card} button", "Show the other 1") |> render_click()
      assert has_element?(view, "#{card} [data-role=label]", "Use Candidus delta")
      refute has_element?(view, "#{card} button", "Show the other")

      # The fourth says why it matches, as the first three do.
      whys =
        view
        |> element(card)
        |> render()
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("[data-role=evidence] p.text-ui")

      assert Enum.count(whys) == 4
    end
  end

  describe "adding a name by hand" do
    test "a taxon: its name and rank in place, Use this waiting for where it goes",
         %{conn: conn} do
      family = taxon_fixture(name: "Fixtorymidae", rank: :family, kingdom: "Animalia")
      package = awaiting!()
      item = Enum.find(open_items(package), &(&1.subject["name_as_written"] == "Torymus"))
      {:ok, view, _html} = review(conn, package, "?view=all")
      view |> element("#row-#{item.id} button") |> render_click()
      card = "#q-#{item.id}"

      assert has_element?(view, "#{card} button", "Add it…")
      use_answer(view, "Add it by hand…", item.id)

      assert has_element?(view, "#{card} input[name=name][value=Torymus]")
      assert has_element?(view, "#{card} select[name=rank] option[value=genus][selected]")
      assert has_element?(view, "#{card} [data-role=effect]", "Find the taxon it goes under.")
      assert has_element?(view, "#{card} button[phx-click=decide][disabled]")

      view |> with_target(card) |> render_hook("search_parent", %{"value" => "Fixtorym"})

      view
      |> element("#{card} [data-typeahead-results] button", "Fixtorymidae")
      |> render_click()

      # What it does is said once, under Use this.
      follow = view |> element("#{card} [data-role=follow]") |> render()
      assert length(String.split(follow, "Adds this genus under Fixtorymidae.")) == 2

      view |> element("#{card} button[phx-click=decide]") |> render_click()

      parent_id = family.id

      assert %{"new" => true, "rank" => "genus", "parent_id" => ^parent_id, "taxon_id" => id} =
               Import.get_queue_item!(item.id).decision

      assert Gallformers.Taxa.get_taxon!(id).parent_id == parent_id
    end

    test "a family waits for where it goes too: nothing is added unplaced", %{conn: conn} do
      order = taxon_fixture(name: "Fixtdiptera", rank: :order, kingdom: "Animalia")
      package = awaiting!()
      item = Enum.find(open_items(package), &(&1.subject["name_as_written"] == "Torymus"))

      {:ok, _} =
        item
        |> Ecto.Changeset.change(
          subject: %{item.subject | "name_as_written" => "Fixtsyrphidae", "rank" => "family"}
        )
        |> Repo.update()

      {:ok, view, _html} = review(conn, package, "?view=all")
      view |> element("#row-#{item.id} button") |> render_click()
      card = "#q-#{item.id}"
      use_answer(view, "Add it by hand…", item.id)

      assert has_element?(view, "#{card} select[name=rank] option[value=family][selected]")
      assert has_element?(view, "#{card} [data-role=effect]", "Find the taxon it goes under.")
      assert has_element?(view, "#{card} button[phx-click=decide][disabled]")

      view |> with_target(card) |> render_hook("search_parent", %{"value" => "Fixtdipt"})
      view |> element("#{card} [data-typeahead-results] button", "Fixtdiptera") |> render_click()
      view |> element("#{card} button[phx-click=decide]") |> render_click()

      parent_id = order.id

      assert %{"rank" => "family", "parent_id" => ^parent_id} =
               Import.get_queue_item!(item.id).decision
    end

    test "a Host: its range drawn on the map, under the genus its name gives", %{conn: conn} do
      genus =
        plant_fixture(name: "Fixtquercus#{System.unique_integer([:positive])}", rank: :genus)

      name = "#{Gallformers.Taxa.accepted_name(genus)} lobata"
      package = awaiting!()
      host = Enum.find(open_items(package), &(&1.kind == :unresolved_host))
      {:ok, view, _html} = review(conn, package)
      card = "#q-#{host.id}"

      use_answer(view, "Add it by hand…", host.id)
      assert has_element?(view, "#{card} input[name=name][value='Q. lobata']")
      assert has_element?(view, "#{card} #host-range-map")

      view
      |> element("#{card} form[phx-change=new_change]")
      |> render_change(%{"name" => name, "rank" => "species"})

      assert has_element?(view, "#{card} [data-role=effect]", "Draw its range on the map.")

      render_click(view, "toggle_region", %{"code" => "US-CA"})

      assert has_element?(
               view,
               "#{card} [data-role=effect]",
               "Adds this species under #{Gallformers.Taxa.accepted_name(genus)}, with a range of 1 place."
             )

      view |> element("#{card} button[phx-click=decide]") |> render_click()

      assert %{"new" => true, "name" => ^name, "taxon_id" => id} =
               Import.get_queue_item!(host.id).decision

      plant = Gallformers.Taxa.get_taxon!(id)
      assert plant.parent_id == genus.id

      assert [%{code: "US-CA"}] =
               Gallformers.Ranges.get_places_for_taxon_with_precision(plant.id)
    end
  end

  describe "everything" do
    test "lists every open question by section; a row opens its card", %{conn: conn} do
      package = awaiting!()
      [item | _] = open_items(package)
      {:ok, view, _html} = review(conn, package, "?view=all")

      assert has_element?(view, "#everything")
      assert has_element?(view, "#row-#{item.id}")
      refute has_element?(view, "#q-#{item.id}-card")

      view |> element("#row-#{item.id} button") |> render_click()
      assert has_element?(view, "#q-#{item.id}-card")
    end
  end

  describe "undoing an older answer" do
    setup do
      load_vocab!()
      quercus = plant_fixture(name: "Quercus", rank: :genus)
      lobata = plant_fixture(name: "Quercus lobata", parent: quercus)

      gall =
        batch()
        |> unique_batch_id()
        |> put_in(["taxa", Access.at(1), "name_as_written"], "Quercus lobatus")

      package = package(gall: gall) |> with_review() |> deliver!()
      host = Enum.find(Import.list_queue_items(package), &(&1.statement_ref == "t2"))

      {:ok, _} =
        Import.decide_queue_item(test_actor(), host, %{
          "taxon_id" => lobata.id,
          "add_synonym" => true
        })

      %{package: package, host: host, lobata: lobata}
    end

    test "an answered question is listed under its section; its Undo opens it again",
         %{conn: conn} = ctx do
      {:ok, view, _html} = review(conn, ctx.package, "?view=all")
      row = "#row-#{ctx.host.id}"

      assert has_element?(view, "#all-hosts #{row} [data-role=answer]", "Quercus lobata")
      refute has_element?(view, "#{row}-undo")

      view |> element("#{row} button") |> render_click()
      assert has_element?(view, "#{row}-decided", "Rita Reviewer")
      view |> element("#{row}-undo") |> render_click()

      assert %QueueItem{status: :open} = Repo.get!(QueueItem, ctx.host.id)
      assert Gallformers.Taxa.list_synonyms(ctx.lobata) == []
      refute has_element?(view, "#{row}-decided")
      refute has_element?(view, "#{row} [data-role=answer] .ph-check")

      # A second press, or another tab's, names a question no longer on the page.
      render_click(view, "undo_row", %{"id" => "0"})
      assert has_element?(view, row)
    end

    test "a refused Undo says why, and links to the record to change instead",
         %{conn: conn} = ctx do
      [synonym] = Gallformers.Taxa.list_synonyms(ctx.lobata)

      curator_change("Bea Curator", "test.edit", -1, [
        {"taxon_names", "update",
         %{"id" => synonym.id, "taxon_id" => ctx.lobata.id, "name" => "Quercus lobatus"}}
      ])

      {:ok, view, _html} = review(conn, ctx.package, "?view=all")
      row = "#row-#{ctx.host.id}"
      view |> element("#{row} button") |> render_click()
      view |> element("#{row}-undo") |> render_click()

      assert view |> element("#{row}-undo-refusal") |> render() =~ "was edited by Bea Curator"
      assert has_element?(view, "#{row}-undo-refusal a[href='/admin/taxonomy/#{ctx.lobata.id}']")
      assert %QueueItem{status: :decided} = Repo.get!(QueueItem, ctx.host.id)
    end
  end
end
