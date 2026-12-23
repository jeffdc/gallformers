defmodule Gallformers.Taxa.RankTest do
  @moduledoc "Reading a rank from text (a form, a batch, iNaturalist)."
  use ExUnit.Case, async: true

  alias Gallformers.Taxa.Rank

  test "parse/1 gives the rank a text names" do
    for rank <- Rank.all(), do: assert(Rank.parse(Atom.to_string(rank)) == rank)
  end

  test "parse/1 is nil for anything else, a word that is some other atom included" do
    for text <- ["", "Species", "nil", "hybrid", nil, 3], do: assert(Rank.parse(text) == nil)
  end
end
