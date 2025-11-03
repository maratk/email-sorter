defmodule EmailSorter.Messages do
  @moduledoc """
  The Messages context.
  """

  import Ecto.Query, warn: false
  alias EmailSorter.Repo

  alias EmailSorter.Message
  alias EmailSorter.Categories

  @doc """
  Returns the list of messages for a given category.

  ## Examples

      iex> list_messages_by_category(category_id)
      [%Message{}, ...]
  """
  def list_messages_by_category(category_id) do
    Message
    |> where([m], m.category_id == ^category_id)
    |> order_by([m], desc: m.inserted_at)
    |> Repo.all()
  end

  @doc """
  Returns the list of messages.

  ## Examples

      iex> list_messages()
      [%Message{}, ...]
  """
  def list_messages do
    Repo.all(Message)
  end

  @doc """
  Gets a single message.

  Raises `Ecto.NoResultsError` if the Message does not exist.

  ## Examples

      iex> get_message!(123)
      %Message{}

      iex> get_message!(456)
      ** (Ecto.NoResultsError)
  """
  def get_message!(id), do: Repo.get!(Message, id)

  @doc """
  Creates a message.

  ## Examples

      iex> create_message(%{field: value})
      {:ok, %Message{}}

      iex> create_message(%{field: value}, user_id)
      {:ok, %Message{}}

      iex> create_message(%{field: bad_value})
      {:error, %Ecto.Changeset{}}
  """
  def create_message(attrs, user_id \\ nil) do
    %Message{}
    |> Message.changeset(attrs)
    |> validate_category_ownership(user_id)
    |> Repo.insert()
  end

  defp validate_category_ownership(changeset, nil), do: changeset

  defp validate_category_ownership(changeset, user_id) when is_binary(user_id) do
    case Ecto.Changeset.get_change(changeset, :category_id) do
      nil ->
        changeset

      category_id ->
        case Repo.get(Categories.Category, category_id) do
          nil ->
            # Category doesn't exist - let foreign key constraint handle this
            changeset

          category ->
            if category.user_id == user_id do
              changeset
            else
              Ecto.Changeset.add_error(changeset, :category_id, "does not belong to user")
            end
        end
    end
  end

  defp validate_category_ownership(changeset, _), do: changeset

  @doc """
  Updates a message.

  ## Examples

      iex> update_message(message, %{field: new_value})
      {:ok, %Message{}}

      iex> update_message(message, %{field: bad_value})
      {:error, %Ecto.Changeset{}}
  """
  def update_message(%Message{} = message, attrs) do
    message
    |> Message.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a message.

  ## Examples

      iex> delete_message(message)
      {:ok, %Message{}}

      iex> delete_message(message)
      {:error, %Ecto.Changeset{}}
  """
  def delete_message(%Message{} = message) do
    Repo.delete(message)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking message changes.

  ## Examples

      iex> change_message(message)
      %Ecto.Changeset{data: %Message{}}
  """
  def change_message(%Message{} = message, attrs \\ %{}) do
    Message.changeset(message, attrs)
  end

  @doc """
  Returns a map of category_id to message count for all categories.

  ## Examples

      iex> count_messages_by_category()
      %{category_id => count, ...}
  """
  def count_messages_by_category do
    from(m in Message,
      group_by: m.category_id,
      select: {m.category_id, count(m.id)}
    )
    |> Repo.all()
    |> Map.new()
  end
end
