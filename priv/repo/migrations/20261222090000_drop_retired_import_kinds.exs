defmodule Gallformers.Repo.Migrations.DropRetiredImportKinds do
  @moduledoc """
  Two kinds left from Trait terms set aside Source by Source, which the
  vocabulary page replaced, go with the rows that still have them:

    * `queue_items.kind` loses `set_aside_term` (now `trait_term`). Its
      items go, with their notes, and so do the replay-log entries that
      decided or undid one: no item asks for them any more, so a replay
      could only fail on them.
    * `replay_log.kind` loses `term_mapping_added` (now `trait_term_edit`).

  Nothing has written either kind since. Down allows the kinds again; the
  rows aren't kept.
  """
  use Ecto.Migration

  @retired [
    {:queue_items, :queue_items_kind_check, "set_aside_term"},
    {:replay_log, :replay_log_kind_check, "term_mapping_added"}
  ]

  def up do
    # Both tables are audited: the deletions are recorded as this migration.
    Carbonite.Migrations.insert_migration_transaction("drop_retired_import_kinds",
      meta: %{
        actor: %{type: "system", name: "migration"},
        operation: "migration.drop_retired_import_kinds"
      }
    )

    Enum.each(delete_sql(), &execute/1)

    for {table, check, kind} <- @retired,
        do: replace_kind_check(table, check, current_kinds(check) -- [kind])
  end

  def down do
    for {table, check, kind} <- @retired,
        do: replace_kind_check(table, check, Enum.uniq(current_kinds(check) ++ [kind]))
  end

  @doc "The statements deleting the retired kinds' rows, in order."
  def delete_sql do
    [
      "DELETE FROM replay_log WHERE kind = 'term_mapping_added' OR " <>
        "(kind IN ('queue_decision', 'queue_decision_undone') AND key->>'kind' = 'set_aside_term')",
      "DELETE FROM queue_items WHERE kind = 'set_aside_term'"
    ]
  end

  defp current_kinds(check) do
    %{rows: [[definition]]} =
      repo().query!("SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = $1", [
        to_string(check)
      ])

    Regex.scan(~r/'([a-z_]+)'/, definition, capture: :all_but_first) |> List.flatten()
  end

  defp replace_kind_check(table, check, kinds) do
    drop constraint(table, check)
    create constraint(table, check, check: "kind IN (#{list(kinds)})")
  end

  defp list(values), do: Enum.map_join(values, ", ", &"'#{&1}'")
end
