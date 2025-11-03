defmodule EmailSorter.Repo.Migrations.ChangeUnsubscribeLinksToTextArray do
  use Ecto.Migration

  def up do
    execute("""
    ALTER TABLE messages
    ALTER COLUMN unsubscribe_links
    SET DATA TYPE text[]
    USING unsubscribe_links::text[];
    """)
  end

  def down do
    execute("""
    ALTER TABLE messages
    ALTER COLUMN unsubscribe_links
    SET DATA TYPE varchar[]
    USING unsubscribe_links::varchar[];
    """)
  end
end
