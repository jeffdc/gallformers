defmodule Gallformers.Migrations.DropRetiredImportKindsTest do
  @moduledoc """
  The queue kind `set_aside_term` and the replay kind `term_mapping_added`
  are gone, with their rows: the migration's deletions are run on rows of
  each kind, put back with the kind checks lifted.
  """
  # The migration module is loaded by Code.require_file/2 in setup_all
  # (priv/repo/migrations is not on the Mix elixir paths), so its functions
  # are called with apply/3.
  # credo:disable-for-this-file Credo.Check.Refactor.Apply
  use Gallformers.DataCase, async: false

  import Gallformers.AuditFixtures, only: [package_for: 1]
  import Gallformers.CatalogFixtures

  alias Gallformers.Audit
  alias Gallformers.Import.QueueItem
  alias Gallformers.Import.ReplayEntry

  @migration_path "priv/repo/migrations/20261222090000_drop_retired_import_kinds.exs"
  @migration_module Gallformers.Repo.Migrations.DropRetiredImportKinds

  setup_all do
    # Running the migrations (the `mix test` alias) may have loaded it already.
    unless Code.ensure_loaded?(@migration_module),
      do: Code.require_file(@migration_path, File.cwd!())

    :ok
  end

  test "the database allows exactly the kinds the code knows" do
    assert allowed("queue_items_kind_check") == known(QueueItem)
    assert allowed("replay_log_kind_check") == known(ReplayEntry)
  end

  test "deletes the retired kinds' rows, and the log's entries about them, and no others" do
    Repo.query!("ALTER TABLE queue_items DROP CONSTRAINT queue_items_kind_check")
    Repo.query!("ALTER TABLE replay_log DROP CONSTRAINT replay_log_kind_check")
    source = source_fixture("Weld", "1959")

    {:ok, package} =
      Audit.transaction(test_actor(), "test.retired_kinds", fn ->
        package = package_for(source)

        for kind <- ["set_aside_term", "trait_term"] do
          %{rows: [[id]]} =
            Repo.query!(
              "INSERT INTO queue_items (package_id, kind, inserted_at, updated_at) " <>
                "VALUES ($1, $2, now(), now()) RETURNING id",
              [package.id, kind]
            )

          Repo.query!(
            "INSERT INTO queue_item_notes (queue_item_id, text, author_name, inserted_at) " <>
              "VALUES ($1, $2, 'Curator', now())",
            [id, "about a #{kind}"]
          )
        end

        for {kind, about} <- [
              {"term_mapping_added", nil},
              {"queue_decision", "set_aside_term"},
              {"queue_decision_undone", "set_aside_term"},
              {"queue_decision", "trait_term"},
              {"trait_term_edit", nil}
            ] do
          Repo.query!(
            "INSERT INTO replay_log (kind, key, inserted_at) VALUES ($1, $2, now())",
            [kind, %{"kind" => about}]
          )
        end

        Enum.each(apply(@migration_module, :delete_sql, []), &Repo.query!/1)
        package
      end)

    assert %{rows: [["trait_term"]]} =
             Repo.query!("SELECT kind FROM queue_items WHERE package_id = $1", [package.id])

    assert %{rows: [["about a trait_term"]]} = Repo.query!("SELECT text FROM queue_item_notes")

    assert %{rows: [["queue_decision", "trait_term"], ["trait_term_edit", nil]]} =
             Repo.query!("SELECT kind, key->>'kind' FROM replay_log ORDER BY id")
  end

  defp allowed(check) do
    %{rows: [[definition]]} =
      Repo.query!("SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = $1", [
        check
      ])

    ~r/'([a-z_]+)'/
    |> Regex.scan(definition, capture: :all_but_first)
    |> List.flatten()
    |> Enum.sort()
  end

  defp known(schema), do: schema |> Ecto.Enum.dump_values(:kind) |> Enum.sort()
end
