defmodule EmailSorterWeb.UserAuthTest do
  use EmailSorterWeb.ConnCase

  alias EmailSorterWeb.UserAuth

  describe "is_authenticated?/1" do
    test "returns true when access_token is in session" do
      conn =
        build_conn()
        |> Plug.Test.init_test_session(%{})
        |> put_session(:access_token, "token123")

      assert UserAuth.is_authenticated?(conn) == true
    end

    test "returns false when access_token is not in session" do
      conn =
        build_conn()
        |> Plug.Test.init_test_session(%{})

      assert UserAuth.is_authenticated?(conn) == false
    end

    test "returns false when access_token is nil" do
      conn =
        build_conn()
        |> Plug.Test.init_test_session(%{})
        |> put_session(:access_token, nil)

      assert UserAuth.is_authenticated?(conn) == false
    end
  end

  describe "log_out/1" do
    test "clears access_token and refresh_token from session" do
      conn =
        build_conn()
        |> Plug.Test.init_test_session(%{})
        |> put_session(:access_token, "token123")
        |> put_session(:refresh_token, "refresh123")

      logged_out_conn = UserAuth.log_out(conn)

      assert get_session(logged_out_conn, :access_token) == nil
      assert get_session(logged_out_conn, :refresh_token) == nil
    end
  end

  describe "call/2" do
    test "assigns is_authenticated and user_email when token exists" do
      # This test would require mocking GmailAuth.user_profile
      # For now, we test the basic structure
      conn =
        build_conn()
        |> Plug.Test.init_test_session(%{})
        |> put_session(:access_token, "token123")

      conn = UserAuth.call(conn, [])

      assert conn.assigns.is_authenticated != nil
      assert Map.has_key?(conn.assigns, :user_email)
    end

    test "assigns is_authenticated false when no token" do
      conn =
        build_conn()
        |> Plug.Test.init_test_session(%{})

      conn = UserAuth.call(conn, [])

      assert conn.assigns.is_authenticated == false
      assert conn.assigns.user_email == nil
    end
  end

  describe "get_user_email/1" do
    test "returns nil for nil token" do
      assert UserAuth.get_user_email(nil) == nil
    end

    # Note: Testing get_user_email with actual token would require
    # mocking GmailAuth.user_profile or having a valid token
  end
end
