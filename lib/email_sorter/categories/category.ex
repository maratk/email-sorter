defmodule EmailSorter.Categories.Category do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "categories" do
    field :name, :string
    field :description, :string
    field :user_id, :binary_id

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(category, attrs) do
    category
    |> cast(attrs, [:name, :description])
    |> maybe_put_user_id(attrs)
    |> validate_required([:name, :description, :user_id])
  end

  # Helper to set user_id from attrs if provided (for programmatic assignment)
  defp maybe_put_user_id(changeset, attrs) do
    case Map.get(attrs, :user_id) || Map.get(attrs, "user_id") do
      nil -> changeset
      user_id -> put_change(changeset, :user_id, user_id)
    end
  end
end
