defmodule GallformersWeb.Admin.ReviewLive.UndoTest do
  @moduledoc """
  Undo on a decided question's row (matter `f14c`, "Undo rule"): a decided
  row, opened, offers Undo beside what it was decided as; undoing opens the
  question again and the page loads again. When something since depends on
  the decision, the row says why and links to the record in the taxonomy
  admin, and nothing changes. On the cross-Source pages (`GallformersWeb.Admin.ReviewLive.ItemRow`).

  Not async: packages create Sources and the vocabularies are loaded.
  """
  use GallformersWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  import Gallformers.CatalogFixtures
  import Gallformers.DataCase, only: [audit_test_metadata: 1, test_actor: 0]
  import Gallformers.TaxaFixtures
  import GallformersWeb.AdminLiveHelpers

  alias Gallformers.Catalog
  alias Gallformers.Import
  alias Gallformers.Import.QueueItem
  alias Gallformers.Repo
  alias Gallformers.Taxa

  # Signing in makes the admin the test's actor, so it comes first.
  setup %{conn: conn} do
    {conn, _user} = log_in_admin(conn, "Rita Reviewer")
    %{conn: conn}
  end

  setup :audit_test_metadata

  defp open_row(view, item), do: view |> element("#item-#{item.id}-row") |> render_click()

  describe "the rename proposals" do
    test "Undo opens a decided proposal again, its Gall's name put back", %{conn: conn} do
      load_vocab!()
      source = source_fixture("Undowell", "1961")
      genus = taxon_fixture(rank: :genus, name: "Undometa", kingdom: "Animalia")
      species = taxon_fixture(name: "Undometa alba", parent: genus, kingdom: "Animalia")
      gall = gall_fixture(name: "Undometa alba (agamic)", generation: "agamic")

      {:ok, _} =
        Catalog.assert_relationship(
          test_actor(),
          %{type: "inducer_of", subject_taxon_id: species.id, object_gall_id: gall.id},
          confirm(source)
        )

      {:ok, _} = Taxa.rename(test_actor(), species, "Undometa nigra")
      [item] = Enum.filter(Import.list_gall_renames(), &(&1.subject["gall_id"] == gall.id))
      {:ok, _} = Import.decide_queue_item(test_actor(), item, %{"accept" => true})

      {:ok, view, _html} = live(conn, ~p"/admin/review/renames")
      view |> element("#show-decided") |> render_click()
      open_row(view, item)
      view |> element("#item-#{item.id}-undo") |> render_click()

      assert render(view) =~ "Decision undone."
      assert %QueueItem{status: :open} = Repo.get!(QueueItem, item.id)
      assert Catalog.get_gall!(gall.id).name == "Undometa alba (agamic)"
    end
  end
end
