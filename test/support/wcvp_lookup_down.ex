defmodule Gallformers.Wcvp.LookupDown do
  @moduledoc """
  A WCVP lookup whose database can't be reached: every search is empty, as
  `Gallformers.Wcvp.Lookup`'s are, and `available?/0` is false.
  """
  @behaviour Gallformers.Wcvp.LookupBehaviour

  @impl true
  def available?, do: false

  @impl true
  def built_at, do: nil

  @impl true
  def search(_query, _opts), do: []

  @impl true
  def search_contains(_query, _opts), do: []

  @impl true
  def match_by_name(_name, _opts), do: nil

  @impl true
  def get(_plant_name_id), do: nil

  @impl true
  def get_accepted_name(_plant_name_id), do: nil
end
