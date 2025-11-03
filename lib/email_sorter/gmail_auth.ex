defmodule EmailSorter.GmailAuth do
  @moduledoc """
  OAuth2 authentication helpers for Gmail API.

  ## Configuration

  For OAuth2 user authentication, set:
  - **GOOGLE_CLIENT_ID** - OAuth2 Client ID from Google Cloud Console
  - **GOOGLE_CLIENT_SECRET** - OAuth2 Client Secret from Google Cloud Console

  ## Example

      # OAuth2 authorization URL
      {:ok, url, state} = EmailSorter.GmailAuth.oauth_authorize_url(redirect_uri: "http://localhost:4000/oauth/callback")

      # Exchange authorization code for token
      {:ok, token_data} = EmailSorter.GmailAuth.exchange_authorization_code(code, redirect_uri)
  """

  @google_authorize_url "https://accounts.google.com/o/oauth2/v2/auth"
  @google_token_url "https://oauth2.googleapis.com/token"
  @default_scope "https://www.googleapis.com/auth/gmail.readonly https://www.googleapis.com/auth/gmail.modify"

  alias GoogleApi.Gmail.V1.Connection

  @doc """
  Creates a Gmail API connection from an OAuth2 access token.

  ## Parameters

    - `access_token` - OAuth2 access token string

  ## Returns

    - `%GoogleApi.Gmail.V1.Connection{}` - A connection ready to use with Gmail API

  ## Examples

      conn = GmailAuth.connection_from_token(access_token)
      Users.gmail_users_messages_list(conn, "me", [])
  """
  def connection_from_token(access_token) when is_binary(access_token) do
    Connection.new(access_token)
  end

  @doc """
  Gets the user profile for the authenticated user ("me").
  """
  def user_profile(access_token) when is_binary(access_token) do
    conn = connection_from_token(access_token)
    GoogleApi.Gmail.V1.Api.Users.gmail_users_get_profile(conn, "me")
  end

  def user_profile(_), do: {:error, "Access token is required"}

  @doc """
  Generates an OAuth2 authorization URL for Google authentication.

  ## Options

    - `:redirect_uri` - The callback URI where Google will redirect after authorization (required)
    - `:scope` - OAuth scopes to request. Defaults to Gmail readonly and modify scopes
    - `:state` - Optional state token for CSRF protection. If not provided, one will be generated
    - `:client_id` - OAuth2 client ID. If not provided, uses `GOOGLE_CLIENT_ID` env var

  ## Returns

    - `{:ok, url, state}` - On success, returns the authorization URL and state token
    - `{:error, reason}` - On failure

  ## Examples

      {:ok, url, state} = GmailAuth.oauth_authorize_url(
        redirect_uri: "http://localhost:4000/oauth/callback"
      )
  """
  def oauth_authorize_url(opts \\ []) do
    client_id = Keyword.get(opts, :client_id) || get_oauth_client_id()
    redirect_uri = Keyword.fetch!(opts, :redirect_uri)
    scope = Keyword.get(opts, :scope, @default_scope)
    state = Keyword.get(opts, :state) || generate_oauth_state()

    params = %{
      client_id: client_id,
      redirect_uri: redirect_uri,
      response_type: "code",
      scope: scope,
      access_type: "offline",
      prompt: "consent",
      state: state
    }

    authorize_url = build_oauth_authorize_url(params)
    {:ok, authorize_url, state}
  end

  @doc """
  Exchanges an OAuth2 authorization code for an access token.

  ## Parameters

    - `code` - The authorization code received from Google OAuth callback
    - `redirect_uri` - The redirect URI used in the authorization request (must match exactly)
    - `opts` - Optional keyword list:
      - `:client_id` - OAuth2 client ID. If not provided, uses `GOOGLE_CLIENT_ID` env var
      - `:client_secret` - OAuth2 client secret. If not provided, uses `GOOGLE_CLIENT_SECRET` env var

  ## Returns

    - `{:ok, token_data}` - On success, returns a map containing:
      - `"access_token"` - The access token
      - `"refresh_token"` - The refresh token (if offline access was granted)
      - `"expires_in"` - Token expiration time in seconds
      - Other token metadata
    - `{:error, reason}` - On failure

  ## Examples

      {:ok, token_data} = GmailAuth.exchange_authorization_code(
        code,
        "http://localhost:4000/oauth/callback"
      )
  """
  def exchange_authorization_code(code, redirect_uri, opts \\ []) do
    client_id = Keyword.get(opts, :client_id) || get_oauth_client_id()
    client_secret = Keyword.get(opts, :client_secret) || get_oauth_client_secret()

    token_params = %{
      code: code,
      client_id: client_id,
      client_secret: client_secret,
      redirect_uri: redirect_uri,
      grant_type: "authorization_code"
    }

    request_oauth_token(token_params)
  end

  @doc """
  Generates a cryptographically secure state token for OAuth2 CSRF protection.

  ## Returns

    A base64-encoded random token string suitable for use as the `state` parameter
    in OAuth2 authorization requests.
  """
  def generate_oauth_state do
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
  end

  @doc """
  Gets the OAuth2 client ID from environment variables.

  ## Returns

    - Client ID string on success
    - Raises an error if `GOOGLE_CLIENT_ID` is not set

  ## Examples

      client_id = GmailAuth.get_oauth_client_id()
  """
  def get_oauth_client_id do
    System.get_env("GOOGLE_CLIENT_ID") ||
      raise """
      GOOGLE_CLIENT_ID environment variable is required for OAuth2.
      Get it from: https://console.cloud.google.com/apis/credentials
      """
  end

  @doc """
  Gets the OAuth2 client secret from environment variables.

  ## Returns

    - Client secret string on success
    - Raises an error if `GOOGLE_CLIENT_SECRET` is not set

  ## Examples

      client_secret = GmailAuth.get_oauth_client_secret()
  """
  def get_oauth_client_secret do
    System.get_env("GOOGLE_CLIENT_SECRET") ||
      raise """
      GOOGLE_CLIENT_SECRET environment variable is required for OAuth2.
      Get it from: https://console.cloud.google.com/apis/credentials
      """
  end

  @doc """
  Refreshes an OAuth2 access token using a refresh token.

  ## Parameters

    - `refresh_token` - The refresh token received during initial authorization
    - `opts` - Optional keyword list:
      - `:client_id` - OAuth2 client ID. If not provided, uses `GOOGLE_CLIENT_ID` env var
      - `:client_secret` - OAuth2 client secret. If not provided, uses `GOOGLE_CLIENT_SECRET` env var

  ## Returns

    - `{:ok, token_data}` - On success, returns a map containing:
      - `"access_token"` - The new access token
      - `"expires_in"` - Token expiration time in seconds
      - Other token metadata
    - `{:error, reason}` - On failure

  ## Examples

      {:ok, token_data} = GmailAuth.refresh_access_token(refresh_token)
  """
  def refresh_access_token(refresh_token, opts \\ []) when is_binary(refresh_token) do
    client_id = Keyword.get(opts, :client_id) || get_oauth_client_id()
    client_secret = Keyword.get(opts, :client_secret) || get_oauth_client_secret()

    token_params = %{
      refresh_token: refresh_token,
      client_id: client_id,
      client_secret: client_secret,
      grant_type: "refresh_token"
    }

    request_oauth_token(token_params)
  end

  # Private OAuth2 helper functions

  defp build_oauth_authorize_url(params) do
    query_string = URI.encode_query(params)
    "#{@google_authorize_url}?#{query_string}"
  end

  defp request_oauth_token(params) do
    headers = [{"Content-Type", "application/x-www-form-urlencoded"}]
    body = URI.encode_query(params)

    case Finch.build(:post, @google_token_url, headers, body)
         |> Finch.request(EmailSorter.Finch) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Jason.decode!(body)}

      {:ok, %{status: status, body: body}} ->
        {:error, "HTTP #{status}: #{body}"}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
