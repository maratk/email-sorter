defmodule EmailSorter.UsersTest do
  use EmailSorter.DataCase

  alias EmailSorter.Users

  describe "users" do
    alias EmailSorter.User

    @invalid_attrs %{email: ""}

    test "get_user_by_email/1 returns the user with given email" do
      user = insert(:user)
      assert Users.get_user_by_email(user.email) == user
    end

    test "get_user_by_email/1 returns nil when user does not exist" do
      assert Users.get_user_by_email("nonexistent@example.com") == nil
    end

    test "get_user!/1 returns the user with given id" do
      user = insert(:user)
      assert Users.get_user!(user.id) == user
    end

    test "get_user!/1 raises when user does not exist" do
      assert_raise Ecto.NoResultsError, fn ->
        Users.get_user!(Ecto.UUID.generate())
      end
    end

    test "create_user/1 with valid data creates a user" do
      valid_attrs = %{
        email: "user@example.com",
        access_token: "token123",
        refresh_token: "refresh123",
        token_expires_at: DateTime.utc_now() |> DateTime.add(3600, :second)
      }

      assert {:ok, %User{} = user} = Users.create_user(valid_attrs)
      assert user.email == "user@example.com"
      assert user.access_token == "token123"
      assert user.refresh_token == "refresh123"
      assert user.token_expires_at != nil
    end

    test "create_user/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Users.create_user(@invalid_attrs)
    end

    test "create_user/1 with missing email returns error changeset" do
      attrs = %{access_token: "token123"}
      assert {:error, %Ecto.Changeset{}} = Users.create_user(attrs)
    end

    test "update_user/2 with valid data updates the user" do
      user = insert(:user)
      update_attrs = %{email: "updated@example.com", access_token: "new_token"}

      assert {:ok, %User{} = user} = Users.update_user(user, update_attrs)
      assert user.email == "updated@example.com"
      assert user.access_token == "new_token"
    end

    test "update_user/2 with invalid data returns error changeset" do
      user = insert(:user)
      assert {:error, %Ecto.Changeset{}} = Users.update_user(user, @invalid_attrs)
      assert user == Users.get_user!(user.id)
    end

    test "create_or_update_user/1 creates a new user when email does not exist" do
      attrs = %{
        email: "newuser@example.com",
        access_token: "token123",
        refresh_token: "refresh123"
      }

      assert {:ok, %User{} = user} = Users.create_or_update_user(attrs)
      assert user.email == "newuser@example.com"
      assert user.access_token == "token123"
      assert user.refresh_token == "refresh123"
    end

    test "create_or_update_user/1 updates existing user when email exists" do
      existing_user = insert(:user, email: "existing@example.com")

      update_attrs = %{
        email: existing_user.email,
        access_token: "new_token",
        refresh_token: "new_refresh"
      }

      assert {:ok, %User{} = updated_user} = Users.create_or_update_user(update_attrs)
      assert updated_user.id == existing_user.id
      assert updated_user.email == existing_user.email
      assert updated_user.access_token == "new_token"
      assert updated_user.refresh_token == "new_refresh"
    end

    test "create_or_update_user/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Users.create_or_update_user(@invalid_attrs)
    end

    test "list_users_with_tokens/0 returns only users with refresh tokens" do
      user_with_token = insert(:user, refresh_token: "token123")
      user_without_token = insert(:user, refresh_token: nil)

      users = Users.list_users_with_tokens()
      assert user_with_token in users
      refute user_without_token in users
    end

    test "list_users_with_tokens/0 returns empty list when no users have tokens" do
      insert(:user, refresh_token: nil)
      assert Users.list_users_with_tokens() == []
    end

    test "update_user_tokens/4 updates access token and calculates expires_at" do
      user = insert(:user)
      new_token = "new_access_token"
      expires_in = 7200

      assert {:ok, %User{} = updated_user} =
               Users.update_user_tokens(user, new_token, nil, expires_in)

      assert updated_user.access_token == new_token
      assert updated_user.token_expires_at != nil
      assert DateTime.compare(updated_user.token_expires_at, DateTime.utc_now()) == :gt
    end

    test "update_user_tokens/4 updates refresh token when provided" do
      user = insert(:user)
      new_token = "new_access_token"
      new_refresh = "new_refresh_token"

      assert {:ok, %User{} = updated_user} =
               Users.update_user_tokens(user, new_token, new_refresh, nil)

      assert updated_user.access_token == new_token
      assert updated_user.refresh_token == new_refresh
    end

    test "update_user_tokens/4 preserves existing refresh token when not provided" do
      user = insert(:user, refresh_token: "existing_refresh")
      new_token = "new_access_token"

      assert {:ok, %User{} = updated_user} =
               Users.update_user_tokens(user, new_token, nil, nil)

      assert updated_user.access_token == new_token
      assert updated_user.refresh_token == "existing_refresh"
    end

    test "update_user_tokens/4 preserves existing expires_at when expires_in not provided" do
      expires_at = DateTime.utc_now() |> DateTime.add(1800, :second) |> DateTime.truncate(:second)
      user = insert(:user, token_expires_at: expires_at)
      new_token = "new_access_token"

      assert {:ok, %User{} = updated_user} =
               Users.update_user_tokens(user, new_token, nil, nil)

      assert updated_user.access_token == new_token
      # Truncate to seconds for comparison to avoid microsecond precision issues
      assert DateTime.truncate(updated_user.token_expires_at, :second) == expires_at
    end
  end
end
