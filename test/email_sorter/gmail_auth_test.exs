defmodule EmailSorter.GmailAuthTest do
  use ExUnit.Case, async: true

  alias EmailSorter.GmailAuth

  describe "oauth_authorize_url/1" do
    test "generates authorization URL with required parameters" do
      with_mock_env(%{"GOOGLE_CLIENT_ID" => "test_client_id"}, fn ->
        assert {:ok, url, state} =
                 GmailAuth.oauth_authorize_url(
                   redirect_uri: "http://localhost:4000/oauth/callback"
                 )

        assert is_binary(url)
        assert is_binary(state)
        assert url =~ "accounts.google.com"
        assert url =~ "client_id=test_client_id"
        assert url =~ "redirect_uri=http%3A%2F%2Flocalhost%3A4000%2Foauth%2Fcallback"
        assert url =~ "response_type=code"
        assert url =~ "access_type=offline"
        assert url =~ "prompt=consent"
        assert url =~ "state=#{state}"
      end)
    end

    test "uses custom state when provided" do
      with_mock_env(%{"GOOGLE_CLIENT_ID" => "test_client_id"}, fn ->
        custom_state = "custom_state_123"

        assert {:ok, url, state} =
                 GmailAuth.oauth_authorize_url(
                   redirect_uri: "http://localhost:4000/oauth/callback",
                   state: custom_state
                 )

        assert state == custom_state
        assert url =~ "state=#{custom_state}"
      end)
    end

    test "uses custom scope when provided" do
      with_mock_env(%{"GOOGLE_CLIENT_ID" => "test_client_id"}, fn ->
        custom_scope = "https://www.googleapis.com/auth/gmail.readonly"

        assert {:ok, url, _state} =
                 GmailAuth.oauth_authorize_url(
                   redirect_uri: "http://localhost:4000/oauth/callback",
                   scope: custom_scope
                 )

        # URL encoding converts : to %3A and / to %2F
        assert url =~ "scope="
        # Check for URL-encoded version (URI.encode_query encodes differently than URI.encode)
        assert url =~ "https%3A%2F%2Fwww.googleapis.com%2Fauth%2Fgmail.readonly"
      end)
    end

    test "raises error when GOOGLE_CLIENT_ID is not set" do
      with_mock_env(%{}, fn ->
        assert_raise RuntimeError, ~r/GOOGLE_CLIENT_ID/, fn ->
          GmailAuth.oauth_authorize_url(redirect_uri: "http://localhost:4000/oauth/callback")
        end
      end)
    end

    test "raises error when redirect_uri is missing" do
      with_mock_env(%{"GOOGLE_CLIENT_ID" => "test_client_id"}, fn ->
        assert_raise KeyError, fn ->
          GmailAuth.oauth_authorize_url([])
        end
      end)
    end
  end

  describe "generate_oauth_state/0" do
    test "generates a unique state token" do
      state1 = GmailAuth.generate_oauth_state()
      state2 = GmailAuth.generate_oauth_state()

      assert is_binary(state1)
      assert is_binary(state2)
      assert state1 != state2
      assert String.length(state1) > 0
    end

    test "generates URL-safe base64 encoded state" do
      state = GmailAuth.generate_oauth_state()
      # URL-safe base64 should not contain +, /, or = characters
      refute String.contains?(state, "+")
      refute String.contains?(state, "/")
      refute String.contains?(state, "=")
    end

    test "generates unique states for multiple calls" do
      state1 = GmailAuth.generate_oauth_state()
      state2 = GmailAuth.generate_oauth_state()

      assert is_binary(state1)
      assert is_binary(state2)
      assert state1 != state2
    end
  end

  describe "connection_from_token/1" do
    test "creates a connection from access token" do
      access_token = "test_access_token"
      conn = GmailAuth.connection_from_token(access_token)

      # Verify it's a struct (Tesla.Client)
      assert is_map(conn)
      # The connection is a Tesla.Client struct that contains the token in headers
      assert %Tesla.Client{} = conn
    end
  end

  describe "get_oauth_client_id/0" do
    test "returns client ID from environment" do
      with_mock_env(%{"GOOGLE_CLIENT_ID" => "test_client_123"}, fn ->
        assert GmailAuth.get_oauth_client_id() == "test_client_123"
      end)
    end

    test "raises error when not set" do
      with_mock_env(%{}, fn ->
        assert_raise RuntimeError, ~r/GOOGLE_CLIENT_ID/, fn ->
          GmailAuth.get_oauth_client_id()
        end
      end)
    end
  end

  describe "get_oauth_client_secret/0" do
    test "returns client secret from environment" do
      with_mock_env(%{"GOOGLE_CLIENT_SECRET" => "test_secret_123"}, fn ->
        assert GmailAuth.get_oauth_client_secret() == "test_secret_123"
      end)
    end

    test "raises error when not set" do
      with_mock_env(%{}, fn ->
        assert_raise RuntimeError, ~r/GOOGLE_CLIENT_SECRET/, fn ->
          GmailAuth.get_oauth_client_secret()
        end
      end)
    end
  end

  describe "user_profile/1" do
    test "returns error when access_token is nil" do
      assert {:error, "Access token is required"} = GmailAuth.user_profile(nil)
    end

    test "returns error when access_token is not a binary" do
      assert {:error, "Access token is required"} = GmailAuth.user_profile(123)
    end

    # Note: Testing successful user_profile would require:
    # - A valid OAuth token, or
    # - Mocking GoogleApi.Gmail.V1.Api.Users.gmail_users_get_profile/2
  end

  # Note: Testing exchange_authorization_code and refresh_access_token
  # would require mocking HTTP requests (Finch/Req calls to Google's token endpoint)
  # Consider using Bypass or similar for integration testing

  # Helper function to temporarily set environment variables
  defp with_mock_env(env_vars, fun) do
    original_env =
      Enum.map(env_vars, fn {key, _value} ->
        {key, System.get_env(key)}
      end)

    try do
      Enum.each(env_vars, fn {key, value} ->
        System.put_env(key, value)
      end)

      fun.()
    after
      Enum.each(original_env, fn
        {key, nil} -> System.delete_env(key)
        {key, value} -> System.put_env(key, value)
      end)
    end
  end
end
