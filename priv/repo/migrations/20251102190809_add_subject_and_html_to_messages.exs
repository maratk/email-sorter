defmodule EmailSorter.Repo.Migrations.AddSubjectAndHtmlToMessages do
  use Ecto.Migration

  def change do
    alter table(:messages) do
      add :subject, :text
      add :html, :text
    end
  end
end
