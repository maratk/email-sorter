defmodule EmailSorter.Google.EmailClient do
  @moduledoc """
  Gmail API client functions.

  Requires an OAuth2 access token to be passed in.
  """

  alias EmailSorter.GmailAuth
  alias GoogleApi.Gmail.V1.Api.Users
  alias GoogleApi.Gmail.V1.Model.ModifyMessageRequest

  @doc """
  List unread messages for the authenticated user ("me").

  ## Parameters

    - `access_token` - OAuth2 access token string
    - `params` - Optional keyword list of query parameters
  """
  def list_unread_messages(access_token, params \\ []) when is_binary(access_token) do
    conn = GmailAuth.connection_from_token(access_token)
    params = Keyword.merge([q: "is:unread"], params)
    Users.gmail_users_messages_list(conn, "me", params)
  end

  @doc """
  List messages for the authenticated user ("me").

  ## Parameters

    - `access_token` - OAuth2 access token string
    - `params` - Optional keyword list of query parameters
  """
  def list_messages(access_token, params \\ []) when is_binary(access_token) do
    conn = GmailAuth.connection_from_token(access_token)
    Users.gmail_users_messages_list(conn, "me", params)
  end

  @doc """
  Get a message by ID for the authenticated user ("me").

  ## Parameters

    - `access_token` - OAuth2 access token string
    - `message_id` - The ID of the message to retrieve
    - `params` - Optional keyword list of query parameters
  """
  def get_message(access_token, message_id, params \\ []) when is_binary(access_token) do
    conn = GmailAuth.connection_from_token(access_token)
    Users.gmail_users_messages_get(conn, "me", message_id, params)
  end

  @doc """
  Archives a message by removing the INBOX label for the authenticated user ("me").
  Archiving in Gmail is done by removing the INBOX label.

  ## Parameters

    - `access_token` - OAuth2 access token string
    - `message_id` - The ID of the message to archive
  """
  def archive_message(access_token, message_id) when is_binary(access_token) do
    conn = GmailAuth.connection_from_token(access_token)

    modify_request = %ModifyMessageRequest{
      removeLabelIds: ["INBOX"]
    }

    Users.gmail_users_messages_modify(conn, "me", message_id, body: modify_request)
  end
end
