defmodule GallformersWeb.ChoicesTest do
  @moduledoc """
  The shared pickers' results as a `typeahead` shows them (matter `87a1`,
  task 6): the names in Gallformers, WCVP and on iNaturalist, and a Fact's
  places (`Gallformers.Places.search_fact_places/3`).
  """
  use Gallformers.DataCase, async: true

  import Gallformers.INaturalistFixtures
  import Gallformers.TaxaFixtures

  alias Gallformers.Ranges.TaxonWcvp
  alias Gallformers.Taxa
  alias GallformersWeb.Choices

  defp plant(attrs), do: taxon_fixture(Map.merge(%{kingdom: "Plantae", origin: :powo}, attrs))

  defp ids(choices), do: Enum.map(choices, & &1.id)

  describe "hosts/3" do
    test "grouped Plants, then Genera and sections, each with its rank and aliases" do
      genus = plant(%{rank: :genus, name: "Qwebicus"})
      rubra = plant(%{name: "Qwebicus rubra", parent: genus})
      {:ok, _} = Taxa.add_synonym(test_actor(), rubra, "Qwebicus borealis")

      assert Choices.hosts("qwebicus", 10) == [
               %{
                 id: rubra.id,
                 name: "Qwebicus rubra",
                 rank: :species,
                 meta: "species · also Qwebicus borealis",
                 group: "Plants"
               },
               %{
                 id: genus.id,
                 name: "Qwebicus",
                 rank: :genus,
                 meta: "genus",
                 group: "Genera and sections"
               }
             ]
    end

    test "under one heading when asked, beside other places' results" do
      genus = plant(%{rank: :genus, name: "Qwebicus"})
      rubra = plant(%{name: "Qwebicus rubra", parent: genus})

      assert [
               %{id: first, group: "In Gallformers"},
               %{id: second, group: "In Gallformers"}
             ] = Choices.hosts("qwebicus", 10, group: "In Gallformers")

      assert {first, second} == {rubra.id, genus.id}
    end

    test "nothing for under two letters" do
      plant(%{name: "Qwebicus alba"})

      assert Choices.hosts("q", 10) == []
    end
  end

  describe "an abbreviated genus" do
    test "is searched as each of the genera given that it may stand for" do
      alba = plant(%{name: "Qwebicus alba"})
      other = plant(%{name: "Qwertyus alba"})
      genera = ["Qwebicus", "Qwertyus", "Rwebicus"]

      assert [alba.id, other.id] == ids(Choices.hosts("Q. alba", 10, genera: genera))
      assert [alba.id] == ids(Choices.plants("Q. alba", genera: ["Qwebicus"]))
      assert [other.id] == ids(Choices.taxa("Q. alba", genera: ["Qwertyus"]))

      assert {:ok, [%{name: "Wcvptestus alpinus"}]} =
               Choices.wcvp_plants("W. alp", genera: ["Wcvptestus", "Wcvpseedus"])
    end

    test "is searched as typed when none of them fits it" do
      plant(%{name: "Qwebicus alba"})

      assert Choices.hosts("Q. alba", 10, genera: ["Rosa"]) == []
      assert Choices.hosts("Q. alba", 10) == []
    end
  end

  describe "taxa/2" do
    test "each with its rank and aliases, of the ranks and kingdom asked for" do
      genus = plant(%{rank: :genus, name: "Qwebicus"})
      section = plant(%{rank: :section, name: "Qwebicus", parent: genus})
      {:ok, _} = Taxa.add_synonym(test_actor(), section, "Qwebicoides")

      assert Choices.taxa("qwebic", ranks: [:section], kingdom: "Plantae", group: "Sections") == [
               %{
                 id: section.id,
                 name: "Qwebicus",
                 rank: :section,
                 kingdom: "Plantae",
                 meta: "section · also Qwebicoides",
                 group: "Sections"
               }
             ]

      assert Choices.taxa("qwebic", kingdom: "Animalia") == []
      assert length(Choices.taxa("qwebic", limit: 1)) == 1
      assert Choices.taxa("q") == []
    end

    test "without those left out, before the limit" do
      oak = plant(%{name: "Qwebicus alba"})
      wasp = taxon_fixture(name: "Qwebicus wasp", kingdom: "Animalia")
      unknown = taxon_fixture(name: "Qwebicus zunknown", kingdom: nil)

      assert ids(Choices.taxa("qwebicus", except: [oak.id], limit: 1)) == [wasp.id]
      assert ids(Choices.taxa("qwebicus", except_kingdom: "Plantae")) == [wasp.id, unknown.id]
    end
  end

  describe "plants/2" do
    test "species and below, without those left out, before the limit" do
      genus = plant(%{rank: :genus, name: "Qwebicus"})
      alba = plant(%{name: "Qwebicus alba", parent: genus})
      rubra = plant(%{name: "Qwebicus rubra", parent: genus})

      assert ids(Choices.plants("qwebicus")) == [alba.id, rubra.id]
      assert ids(Choices.plants("qwebicus", except: [alba.id], limit: 1)) == [rubra.id]
      assert Choices.plants(" q ") == []
    end
  end

  describe "parents/3" do
    setup do
      family = plant(%{rank: :family, name: "Qwebaceae"})
      genus = plant(%{rank: :genus, name: "Qwebicus", parent: family})
      species = plant(%{name: "Qwebicus alba", parent: genus})
      %{family: family, genus: genus, species: species}
    end

    test "the taxa of a rank above", %{family: family, genus: genus} do
      assert ids(Choices.parents("qweb", :species)) == [family.id, genus.id]
      assert ids(Choices.parents("qweb", :genus)) == [family.id]
      assert [%{rank: :family, kingdom: "Plantae"}] = Choices.parents("qweb", :genus)
    end

    test "above every one of several ranks; of any with none chosen", ctx do
      assert ids(Choices.parents("qweb", [:species, :genus])) == [ctx.family.id]

      assert ids(Choices.parents("qweb", nil)) == [ctx.family.id, ctx.genus.id, ctx.species.id]
    end

    test "takes the options of a search for taxa", %{family: family, genus: genus} do
      assert ids(Choices.parents("qweb", :species, except: [family.id])) == [genus.id]
      assert Choices.parents("qweb", :species, kingdom: "Animalia") == []
      assert length(Choices.parents("qweb", :species, kingdom: nil)) == 2
      assert Choices.parents("q", :species) == []
    end
  end

  describe "galls/2" do
    test "by name, without those left out, before the limit" do
      one = Gallformers.CatalogFixtures.gall_fixture(name: "Qwebicus one")
      two = Gallformers.CatalogFixtures.gall_fixture(name: "Qwebicus two")

      assert [%{name: "Qwebicus one", meta: nil, group: nil}, _two] = Choices.galls("qwebicus")
      assert ids(Choices.galls("qwebicus", except: [one.id], limit: 1)) == [two.id]
      assert Choices.galls("q") == []
    end
  end

  describe "trait_values/3" do
    @definitions %{"color" => %{"tan" => "Pale brown", "brown" => nil, "Red" => "Red"}}

    test "a Trait's values by name, each with its definition" do
      assert Choices.trait_values(@definitions, "color") ==
               [{"Red", "Red"}, {"brown", nil}, {"tan", "Pale brown"}]

      assert Choices.trait_values(@definitions, "shape") == []
    end

    test "those the query is in, and some first in the order given" do
      assert Choices.trait_values(@definitions, "color", query: " re ") == [{"Red", "Red"}]

      assert [{"tan", _}, {"brown", _}, {"Red", _}] =
               Choices.trait_values(@definitions, "color", first: ["tan", "brown"])
    end
  end

  describe "wcvp_plants/2" do
    test "its plants by the start of the name, with their authors and family" do
      assert Choices.wcvp_plants("wcvptest") ==
               {:ok,
                [
                  %{
                    id: "wcvp:700",
                    wcvp_id: "700",
                    name: "Wcvptestus alpinus",
                    meta: "Test · Testaceae",
                    group: "WCVP"
                  }
                ]}
    end

    test "a hybrid it accepts and a name it leaves unplaced, which says so; no synonym" do
      assert {:ok, [%{name: "Wcvphybridus × crossus"}]} = Choices.wcvp_plants("wcvphybridus")

      assert {:ok, [%{wcvp_id: "902", meta: meta}]} = Choices.wcvp_plants("wcvpunplacedus")
      assert meta == "Test · Hybridaceae · WCVP leaves it unplaced"
    end

    test "nothing for under three letters; any two when a part of the name is enough" do
      assert Choices.wcvp_plants("wc") == {:ok, []}

      assert {:ok, [%{name: "Zzyzx wcvponly"}]} =
               Choices.wcvp_plants("zy only", contains: true)

      assert {:ok, [_ | _]} = Choices.wcvp_plants("zy", contains: true)
      assert Choices.wcvp_plants("z", contains: true) == {:ok, []}
    end

    test "leaves out the plants Gallformers holds when asked to, before the limit" do
      held = plant(%{name: "Rubus", rank: :genus})
      assert {:ok, [%{name: "Rubus"}]} = Choices.wcvp_plants("rubus", limit: 1)

      assert {:ok, [%{name: "Rubus frondosus"}]} =
               Choices.wcvp_plants("rubus", limit: 1, unless_held: true)

      Repo.insert!(%TaxonWcvp{taxon_id: held.id, wcvp_id: "931"})
      assert {:ok, []} = Choices.wcvp_plants("rubus fr", unless_held: true)
    end

    test "still offers a plant whose name Gallformers holds only as another's synonym" do
      other = plant(%{name: "Qwebicus alba"})
      {:ok, _} = Taxa.add_synonym(test_actor(), other, "Wcvptestus alpinus")

      assert {:ok, [%{wcvp_id: "700"}]} = Choices.wcvp_plants("wcvptestus", unless_held: true)
    end

    test "WCVP out of reach is told from a name it hasn't" do
      assert Choices.wcvp_plants("nowhereus") == {:ok, []}

      assert Choices.wcvp_plants("nowhereus", wcvp: Gallformers.Wcvp.LookupDown) ==
               {:error, :unreachable}

      assert Choices.unreachable([]) == nil
      assert Choices.unreachable([:wcvp]) == "WCVP couldn't be reached."

      assert Choices.unreachable([:inat, :wcvp]) ==
               "WCVP and iNaturalist couldn't be reached."
    end
  end

  describe "inat_taxa/2" do
    setup do
      stub_inat_taxa(self())
      :ok
    end

    test "its taxa, with the name that matched when it is another" do
      assert {:ok, [arguti | _]} = Choices.inat_taxa("Rubus pensilvanicus")

      assert %{
               id: "inat:1449402",
               inat_id: 1_449_402,
               name: "Arguti",
               rank: "section",
               matched: "Rubus pensilvanicus",
               group: "On iNaturalist",
               look: true
             } = arguti

      assert arguti.meta ==
               "section · Field Highbush Blackberries · matched “Rubus pensilvanicus”"

      assert {:ok, [%{name: "Syrphidae", matched: nil, meta: "family · Hover Flies"} | _]} =
               Choices.inat_taxa("Syrphidae")
    end

    test "asks nothing for under three letters, but takes a number of any length" do
      assert Choices.inat_taxa("ru") == {:ok, []}
      refute_received {:inat_request, _path, _query}

      assert Choices.inat_taxa("12") == {:ok, []}
      assert_received {:inat_request, "/v1/taxa/12", _query}
    end

    test "an abbreviated genus is written out" do
      assert {:ok, [_ | _]} = Choices.inat_taxa("R. pensilvanicus", genera: ["Rubus"])
      assert_received {:inat_request, _path, %{"q" => "Rubus pensilvanicus"}}
      refute_received {:inat_request, _path, _query}
    end

    @tag :capture_log
    test "iNaturalist out of reach" do
      stub_inat_down()
      assert Choices.inat_taxa("Syrphidae") == {:error, :unreachable}
    end
  end

  describe "merge/2" do
    test "puts a place's results in its order, in place of what it gave before" do
      ours = [%{id: 1, name: "A", group: "In Gallformers"}]
      wcvp = [%{id: "wcvp:1", name: "B", group: "WCVP"}]
      inat = [%{id: "inat:1", name: "C", group: "On iNaturalist"}]

      assert ours |> Choices.merge(inat) |> Choices.merge(wcvp) == ours ++ wcvp ++ inat

      again = [%{id: "wcvp:2", name: "D", group: "WCVP"}]
      assert Choices.merge(ours ++ wcvp ++ inat, again) == ours ++ again ++ inat
      assert Choices.merge(ours, []) == ours
    end
  end

  describe "places/3" do
    test "each place with the place it is in, grouped" do
      assert [
               %{
                 name: "Alberta",
                 meta: "Canada",
                 group: "States & Provinces",
                 code: "CA-AB",
                 id: id
               }
             ] =
               Choices.places("albert", :occurrence, 10)

      assert id == Gallformers.CatalogFixtures.place_id("CA-AB")
    end
  end
end
