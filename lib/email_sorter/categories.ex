defmodule EmailSorter.Categories do
  @moduledoc """
  The Categories context.
  """

  import Ecto.Query, warn: false
  alias EmailSorter.Repo

  alias EmailSorter.Categories.Category

  @doc """
  Returns the list of categories for a given user.

  ## Examples

      iex> list_categories(user_id)
      [%Category{}, ...]

  """
  def list_categories(user_id) when is_binary(user_id) do
    from(c in Category,
      where: c.user_id == ^user_id
    )
    |> Repo.all()
  end

  def list_categories(_), do: []

  @doc """
  Gets a single category.

  Raises `Ecto.NoResultsError` if the Category does not exist.

  ## Examples

      iex> get_category!(123)
      %Category{}

      iex> get_category!(456)
      ** (Ecto.NoResultsError)

  """
  def get_category!(id), do: Repo.get!(Category, id)

  @doc """
  Gets a single category by name for a given user.

  Returns `nil` if the Category does not exist.

  ## Examples

      iex> get_category_by_name("Work", user_id)
      %Category{}

      iex> get_category_by_name("Nonexistent", user_id)
      nil

  """
  def get_category_by_name(name, user_id) when is_binary(name) and is_binary(user_id) do
    Repo.get_by(Category, name: name, user_id: user_id)
  end

  def get_category_by_name(_, _), do: nil

  @doc """
  Creates a category.

  ## Examples

      iex> create_category(%{name: "Work", description: "Work emails", user_id: user_id})
      {:ok, %Category{}}

      iex> create_category(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_category(attrs) do
    %Category{}
    |> Category.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a category.

  ## Examples

      iex> update_category(category, %{field: new_value})
      {:ok, %Category{}}

      iex> update_category(category, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_category(%Category{} = category, attrs) do
    category
    |> Category.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a category.

  ## Examples

      iex> delete_category(category)
      {:ok, %Category{}}

      iex> delete_category(category)
      {:error, %Ecto.Changeset{}}

  """
  def delete_category(%Category{} = category) do
    Repo.delete(category)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking category changes.

  ## Examples

      iex> change_category(category)
      %Ecto.Changeset{data: %Category{}}

  """
  def change_category(%Category{} = category, attrs \\ %{}) do
    Category.changeset(category, attrs)
  end
end
