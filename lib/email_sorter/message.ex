defmodule EmailSorter.Message do
  use Ecto.Schema
  import Ecto.Changeset

  alias EmailSorter.Categories.Category

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "messages" do
    field :message_id, :string
    field :thread_id, :string
    field :subject, :string
    field :body, :string
    field :html, :string
    field :summary, :string
    field :unsubscribe_links, {:array, :string}

    belongs_to :category, Category, foreign_key: :category_id, type: :binary_id

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(message, attrs) do
    message
    |> cast(attrs, [
      :message_id,
      :thread_id,
      :subject,
      :body,
      :html,
      :summary,
      :category_id,
      :unsubscribe_links
    ])
    |> validate_required([:message_id, :thread_id, :body, :summary, :category_id])
  end
end
