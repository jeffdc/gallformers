defmodule Gallformers.Repo.Migrations.AddPackageDeliveredReplayKind do
  @moduledoc """
  `replay_log.kind` gains `package_delivered`: a package's arrival, so that
  on replay it asks what it asked on preview. The kind check is rebuilt from
  the kinds it allows now plus this one.
  """
  use Ecto.Migration

  @kinds ["package_delivered"]

  def up do
    replace_kind_check(Enum.uniq(current_kinds() ++ @kinds))
  end

  def down do
    Carbonite.Migrations.insert_migration_transaction("drop_package_delivered_replay_kind",
      meta: %{
        actor: %{type: "system", name: "migration"},
        operation: "migration.drop_package_delivered_replay_kind"
      }
    )

    execute "DELETE FROM replay_log WHERE kind IN (#{list(@kinds)})"
    replace_kind_check(current_kinds() -- @kinds)
  end

  defp current_kinds do
    %{rows: [[definition]]} =
      repo().query!(
        "SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'replay_log_kind_check'"
      )

    Regex.scan(~r/'([a-z_]+)'/, definition, capture: :all_but_first) |> List.flatten()
  end

  defp replace_kind_check(kinds) do
    drop constraint(:replay_log, :replay_log_kind_check)
    create constraint(:replay_log, :replay_log_kind_check, check: "kind IN (#{list(kinds)})")
  end

  defp list(values), do: Enum.map_join(values, ", ", &"'#{&1}'")
end
