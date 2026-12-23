defmodule GallformersWeb.Admin.TaxonomyLive.WcvpDownTest.SlowLookup do
  @moduledoc "The test lookup, its search for \"Wcvptestu\" slower than reading a record."
  alias Gallformers.Wcvp.LookupStub

  def search(query, opts), do: slowly(query, &LookupStub.search(&1, opts))
  def search_contains(query, opts), do: slowly(query, &LookupStub.search_contains(&1, opts))

  defp slowly(query, search) do
    if query == "Wcvptestu", do: Process.sleep(300)
    search.(query)
  end

  defdelegate available?, to: LookupStub
  defdelegate built_at, to: LookupStub
  defdelegate get(plant_name_id), to: LookupStub
  defdelegate match_by_name(name, opts), to: LookupStub
end

defmodule GallformersWeb.Admin.TaxonomyLive.WcvpDownTest do
  @moduledoc """
  The taxonomy admin's WCVP searches when WCVP can't be reached (they say
  so, rather than that it has no such name) or is slow. Not async: these
  change the application's lookup.
  """
  use GallformersWeb.ConnCase, async: false

  import Gallformers.CatalogFixtures
  import GallformersWeb.AdminLiveHelpers
  import Phoenix.LiveViewTest

  setup %{conn: conn} do
    {conn, _user} = log_in_admin(conn)
    %{conn: conn}
  end

  test "adding a plant from WCVP", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/admin/taxonomy/new")
    wcvp_down()

    render_keyup(view, "search_wcvp", %{"value" => "Zzyzx"})
    render_async(view)
    assert has_element?(view, "#wcvp-picker-results", "WCVP couldn't be reached.")

    refute render_keyup(view, "search_wcvp", %{"value" => "Zz"}) =~ "be reached"
  end

  test "a slow search cleared before it ends leaves nothing behind", %{conn: conn} do
    use_wcvp(__MODULE__.SlowLookup)
    {:ok, view, _html} = live(conn, ~p"/admin/taxonomy/new")
    render_keyup(view, "search_wcvp", %{"value" => "Wcvptest"})
    render_async(view)

    render_keyup(view, "search_wcvp", %{"value" => "Wcvptestu"})
    view |> element("#wcvp-picker-results button") |> render_click()
    render_click(view, "clear_wcvp", %{})
    render_async(view, 1_000)

    refute has_element?(view, "#wcvp-search-loading")
    refute has_element?(view, "#wcvp-picker-results")
  end

  test "a slow search cut short by Continue doesn't show in the next one", %{conn: conn} do
    use_wcvp(__MODULE__.SlowLookup)
    plant = plant_fixture(name: "Nowhereus plantus")
    {:ok, view, _html} = live(conn, ~p"/admin/taxonomy/#{plant.id}")
    render_click(view, "refresh_from_wcvp", %{})
    render_async(view)
    render_click(view, "select_wcvp_nomatch", %{"id" => "700"})
    render_keyup(view, "wcvp_nomatch_search", %{"value" => "Wcvptestu"})
    assert has_element?(view, "#wcvp-nomatch-search", "Searching")
    render_click(view, "continue_wcvp_search", %{})
    render_async(view, 1_000)

    render_click(view, "refresh_from_wcvp", %{})
    render_async(view)
    assert has_element?(view, "#wcvp-nomatch-search")
    refute has_element?(view, "#wcvp-nomatch-search", "Searching")
  end

  test "a Host range's search for its WCVP record", %{conn: conn} do
    plant = plant_fixture(name: "Nowhereus plantus")
    {:ok, view, _html} = live(conn, ~p"/admin/taxonomy/#{plant.id}")
    wcvp_down()

    render_click(view, "refresh_from_wcvp", %{})
    render_async(view)
    assert has_element?(view, "#wcvp-nomatch-search", "WCVP couldn't be reached.")

    render_keyup(view, "wcvp_nomatch_search", %{"value" => "Zzyzx"})
    render_async(view)
    assert has_element?(view, "#wcvp-nomatch-search", "WCVP couldn't be reached.")
    refute has_element?(view, "#wcvp-nomatch-search", "No results found.")
  end
end
