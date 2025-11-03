defmodule EmailSorter.Google.EmailClientTest do
  use ExUnit.Case, async: true

  alias EmailSorter.GmailAuth

  describe "connection_from_token/1" do
    test "creates connection from access token" do
      access_token = "test_token_123"
      conn = GmailAuth.connection_from_token(access_token)

      # Verify it's a Tesla.Client struct
      assert is_map(conn)
      assert %Tesla.Client{} = conn
    end
  end

  # Note: The actual API functions (list_unread_messages, list_messages, get_message)
  # make real HTTP requests to Google's API. These would require:
  # 1. A valid OAuth token
  # 2. A mocking library like Mox or Bypass
  # 3. Or integration tests with real API credentials
  #
  # For now, we test the connection creation which is the main functionality
  # that doesn't require external dependencies.
end
