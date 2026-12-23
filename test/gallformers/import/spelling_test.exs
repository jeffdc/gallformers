defmodule Gallformers.Import.SpellingTest do
  @moduledoc """
  A Source's spelling of a name: its abbreviated genus written out, and the
  spelling recorded as a synonym once.
  """
  use Gallformers.DataCase, async: true

  import Gallformers.CatalogFixtures

  alias Gallformers.Import.Spelling
  alias Gallformers.Taxa

  describe "written_out/2" do
    test "writes out an abbreviated genus with the one genus of its initial" do
      assert Spelling.written_out("Q.  lobata", ["Quercus", "Andricus"]) == "Quercus lobata"
      assert Spelling.written_out("Q.lobata var. alba", ["Quercus"]) == "Quercus lobata var. alba"
    end

    test "leaves a name alone when no genus fits, or more than one does" do
      assert Spelling.written_out("Q. lobata", ["Andricus"]) == "Q. lobata"
      assert Spelling.written_out("A. foo", ["Andricus", "Amphibolips"]) == "A. foo"
    end

    test "leaves a name written in full alone, but for its spacing" do
      assert Spelling.written_out(" Quercus   lobata ", ["Quercus"]) == "Quercus lobata"
    end
  end

  test "provisional?/1 tells a name that settles on no species" do
    for name <- [
          "Cynips sp.",
          "Cynips sp",
          "Cynips spp.",
          "Cynips sp. A",
          "Cynips species",
          "Cynips undescribed species",
          "Cynips sp. nr. alba",
          "Cynips n. sp.",
          "Cynips n.sp.",
          "Cynips sp.1",
          "Cynips cf. alba",
          "Cynips aff. alba",
          "Cynips nr alba",
          "Cynips alba?"
        ],
        do: assert(Spelling.provisional?(name), name)

    for name <- [
          "Cynips",
          "Cynips spinosa",
          "Cynips spp-alba",
          "Quercus alba ssp. nigra",
          "Quercus alba subsp. nigra",
          "Cynips affinis",
          "C. alba"
        ],
        do: refute(Spelling.provisional?(name), name)
  end

  test "genera/1 gives the genera a batch writes in full, each once, capitalised" do
    declared = [
      %{"name_as_written" => "QUERCUS alba"},
      %{"name_as_written" => "Q. nigra", "name_reading" => "Quercus nigra"},
      %{"name_as_written" => "A. foo"},
      %{"name_as_written" => "Black oak", "common_name" => true},
      %{"name_as_written" => "Andricus foo"}
    ]

    assert Spelling.genera(declared) == ["Quercus", "Andricus"]
  end

  describe "ensure_synonym/4" do
    setup do
      %{plant: plant_fixture(name: "Quercus lobata")}
    end

    defp synonyms(plant),
      do: plant.id |> Taxa.list_synonyms() |> Enum.map(&{&1.name, &1.sensu}) |> Enum.sort()

    test "adds the spelling once, and one of a Source's sense beside it", %{plant: plant} do
      for sensu <- [nil, nil, "Weld 1959", "Weld 1959"],
          do:
            assert(
              :ok =
                Spelling.ensure_synonym(test_actor(), plant.id, "Quercus hindsii", sensu: sensu)
            )

      assert synonyms(plant) == [{"Quercus hindsii", nil}, {"Quercus hindsii", "Weld 1959"}]
    end

    test "adds nothing for the taxon's own name", %{plant: plant} do
      assert :ok = Spelling.ensure_synonym(test_actor(), plant.id, "Quercus lobata")
      assert synonyms(plant) == []
    end
  end
end
