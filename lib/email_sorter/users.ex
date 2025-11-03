defmodule EmailSorter.Users do
  @moduledoc """
  The Users context.
  """

  import Ecto.Query, warn: false
  alias EmailSorter.Repo
  alias EmailSorter.User

  @doc """
  Gets a single user by email.

  Returns `nil` if the user does not exist.
  """
  def get_user_by_email(email) when is_binary(email) do
    Repo.get_by(User, email: email)
  end

  @doc """
  Gets a single user.

  Raises `Ecto.NoResultsError` if the User does not exist.
  """
  def get_user!(id), do: Repo.get!(User, id)

  @doc """
  Creates or updates a user with OAuth tokens.

  If a user with the email exists, updates it with new tokens.
  Otherwise, creates a new user.

  ## Examples

      iex> create_or_update_user(%{email: "user@example.com", access_token: "...", refresh_token: "..."})
      {:ok, %User{}}

      iex> create_or_update_user(%{email: "user@example.com", access_token: "..."})
      {:error, %Ecto.Changeset{}}

  """
  def create_or_update_user(attrs \\ %{}) do
    email = Map.get(attrs, :email)

    case get_user_by_email(email) do
      nil -> create_user(attrs)
      user -> update_user(user, attrs)
    end
  end

  @doc """
  Creates a user.

  ## Examples

      iex> create_user(%{email: "user@example.com"})
      {:ok, %User{}}

      iex> create_user(%{email: nil})
      {:error, %Ecto.Changeset{}}

  """
  def create_user(attrs \\ %{}) do
    %User{}
    |> User.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a user.

  ## Examples

      iex> update_user(user, %{email: "new@example.com"})
      {:ok, %User{}}

      iex> update_user(user, %{email: nil})
      {:error, %Ecto.Changeset{}}

  """
  def update_user(%User{} = user, attrs) do
    user
    |> User.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Gets all users with valid refresh tokens.
  """
  def list_users_with_tokens do
    from(u in User,
      where: not is_nil(u.refresh_token)
    )
    |> Repo.all()
  end

  @doc """
  Updates user tokens.
  """
  def update_user_tokens(user, access_token, refresh_token \\ nil, expires_in \\ nil) do
    token_expires_at =
      if expires_in do
        DateTime.utc_now()
        |> DateTime.add(expires_in, :second)
      else
        user.token_expires_at
      end

    attrs = %{
      access_token: access_token,
      token_expires_at: token_expires_at
    }

    attrs =
      if refresh_token do
        Map.put(attrs, :refresh_token, refresh_token)
      else
        attrs
      end

    update_user(user, attrs)
  end
end
