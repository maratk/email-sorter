defmodule EmailSorter.Repo.Migrations.AddTokensToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add :access_token, :text
      add :refresh_token, :text
      add :token_expires_at, :utc_datetime
    end
  end
end
