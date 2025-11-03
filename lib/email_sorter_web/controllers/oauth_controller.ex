defmodule EmailSorterWeb.OAuthController do
  use EmailSorterWeb, :controller

  alias EmailSorter.GmailAuth
  alias EmailSorter.Users

  @doc """
  Initiates OAuth2 flow by redirecting to Google's authorization page.
  """
  def authorize(conn, _params) do
    redirect_uri = redirect_uri()

    case GmailAuth.oauth_authorize_url(redirect_uri: redirect_uri) do
      {:ok, authorize_url, state} ->
        IO.inspect(%{redirect_uri: redirect_uri, state: state}, label: "oauth_params")

        # Store state in session for verification on callback
        conn
        |> put_session(:oauth_state, state)
        |> redirect(external: authorize_url)

      {:error, reason} ->
        conn
        |> put_flash(:error, "Failed to generate authorization URL: #{inspect(reason)}")
        |> redirect(to: ~p"/")
    end
  end

  @doc """
  Handles the OAuth2 callback from Google.
  Exchanges authorization code for access token.
  """
  def callback(conn, params) do
    case params do
      %{"code" => code, "state" => state} ->
        verify_and_exchange(conn, code, state)

      %{"error" => error} ->
        conn
        |> put_flash(:error, "OAuth authorization failed: #{error}")
        |> redirect(to: ~p"/")

      _ ->
        conn
        |> put_flash(:error, "Invalid OAuth callback parameters")
        |> redirect(to: ~p"/")
    end
  end

  defp verify_and_exchange(conn, code, state) do
    stored_state = get_session(conn, :oauth_state)

    if stored_state == state do
      redirect_uri = redirect_uri()

      case GmailAuth.exchange_authorization_code(code, redirect_uri) do
        {:ok, token_data} ->
          # Get user email from profile
          access_token = token_data["access_token"]

          case GmailAuth.user_profile(access_token) do
            {:ok, profile} ->
              expires_in = Map.get(token_data, "expires_in")

              expires_at =
                if expires_in do
                  DateTime.utc_now() |> DateTime.add(expires_in, :second)
                else
                  nil
                end

              # Store tokens in database
              user_attrs = %{
                email: profile.emailAddress,
                access_token: access_token,
                refresh_token: token_data["refresh_token"],
                token_expires_at: expires_at
              }

              case Users.create_or_update_user(user_attrs) do
                {:ok, _user} ->
                  # Also store in session for immediate use
                  conn
                  |> put_session(:access_token, access_token)
                  |> put_session(:refresh_token, token_data["refresh_token"])
                  |> delete_session(:oauth_state)
                  |> put_flash(:info, "Successfully authenticated with Google!")
                  |> redirect(to: ~p"/")

                {:error, _changeset} ->
                  conn
                  |> put_flash(:error, "Failed to save user information")
                  |> redirect(to: ~p"/")
              end

            {:error, _reason} ->
              conn
              |> put_flash(:error, "Failed to retrieve user profile")
              |> redirect(to: ~p"/")
          end

        {:error, reason} ->
          conn
          |> put_flash(:error, "Failed to exchange code for token: #{inspect(reason)}")
          |> redirect(to: ~p"/")
      end
    else
      conn
      |> put_flash(:error, "Invalid state parameter. Possible CSRF attack.")
      |> redirect(to: ~p"/")
    end
  end

  defp redirect_uri() do
    # Use endpoint URL configuration for more reliable redirect URI
    endpoint_url = EmailSorterWeb.Endpoint.url()
    IO.inspect(endpoint_url, label: "endpoint_url")
    "#{endpoint_url}/oauth/callback"
  end
end
