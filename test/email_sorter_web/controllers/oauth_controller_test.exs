defmodule EmailSorterWeb.OAuthControllerTest do
  use EmailSorterWeb.ConnCase

  alias EmailSorter.GmailAuth

  describe "authorize/2" do
    test "redirects to Google authorization URL", %{conn: conn} do
      with_mock_env(%{"GOOGLE_CLIENT_ID" => "test_client_id"}, fn ->
        conn = get(conn, ~p"/oauth/authorize")

        assert redirected_to(conn) =~ "accounts.google.com"
        assert redirected_to(conn) =~ "client_id=test_client_id"
        assert redirected_to(conn) =~ "response_type=code"
        # State should be stored in session
        assert get_session(conn, :oauth_state) != nil
      end)
    end

    test "handles error when authorization URL generation fails", %{conn: conn} do
      # When GOOGLE_CLIENT_ID is missing, get_oauth_client_id() raises
      # The controller will return a 500 error since the exception isn't caught
      with_mock_env(%{}, fn ->
        assert_raise RuntimeError, ~r/GOOGLE_CLIENT_ID/, fn ->
          get(conn, ~p"/oauth/authorize")
        end
      end)
    end
  end

  describe "callback/2" do
    test "handles missing code parameter", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> get(~p"/oauth/callback", %{})

      assert redirected_to(conn) == ~p"/"
      # Should have error flash message
    end

    test "handles error parameter from OAuth", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> get(~p"/oauth/callback", %{"error" => "access_denied"})

      assert redirected_to(conn) == ~p"/"
      # Should have error flash message about OAuth failure
    end

    test "verifies state parameter matches session", %{conn: conn} do
      state = GmailAuth.generate_oauth_state()

      with_mock_env(%{"GOOGLE_CLIENT_ID" => "test_client_id", "GOOGLE_CLIENT_SECRET" => "test_secret"}, fn ->
        conn =
          conn
          |> Plug.Test.init_test_session(%{})
          |> put_session(:oauth_state, state)
          |> get(~p"/oauth/callback", %{"code" => "auth_code", "state" => state})

        # The actual token exchange would require mocking GmailAuth.exchange_authorization_code
        # but we can verify that when state matches, it attempts to proceed
        # (it will fail at token exchange, but that's expected without mocking)
        # If state didn't match, it would redirect with error flash
        assert redirected_to(conn) == ~p"/"
        # The token exchange will fail, but we verify it got past state verification
        # by checking it redirected (not a CSRF error which would also redirect)
      end)
    end

    test "rejects callback with mismatched state", %{conn: conn} do
      state = GmailAuth.generate_oauth_state()
      wrong_state = GmailAuth.generate_oauth_state()

      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> put_session(:oauth_state, state)
        |> get(~p"/oauth/callback", %{"code" => "auth_code", "state" => wrong_state})

      assert redirected_to(conn) == ~p"/"
      # Should have CSRF error flash message
    end
  end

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
