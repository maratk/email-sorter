defmodule EmailSorter.Repo.Migrations.AddUnsubscribeLinksToMessages do
  use Ecto.Migration

  def change do
    alter table(:messages) do
      add :unsubscribe_links, {:array, :string}
    end
  end
end
