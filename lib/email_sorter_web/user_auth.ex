defmodule EmailSorterWeb.UserAuth do
  import Phoenix.LiveView
  import Plug.Conn

  def init(opts), do: opts

  @doc """
  Logs out the user by clearing session data.
  """
  def log_out(conn) do
    conn
    |> delete_session(:access_token)
    |> delete_session(:refresh_token)
  end

  @doc """
  Plug to assign current user info to the connection for layouts.
  """
  def call(conn, _opts) do
    assign_current_user(conn)
  end

  defp assign_current_user(conn) do
    access_token = get_session(conn, :access_token)
    is_authenticated = !is_nil(access_token)
    user_email = if is_authenticated, do: get_user_email(access_token), else: nil

    conn
    |> assign(:is_authenticated, is_authenticated)
    |> assign(:user_email, user_email)
  end

  def on_mount(:default, _params, session, socket) do
    access_token = session["access_token"] || session[:access_token]

    is_authenticated = !is_nil(access_token)

    if is_authenticated do
      {:cont, mount_user(socket, access_token)}
    else
      {:halt, redirect(socket, to: "/")}
    end
  end

  defp mount_user(socket, access_token) do
    user_email = get_user_email(access_token)
    socket = Phoenix.Component.assign(socket, :is_authenticated, true)
    socket = Phoenix.Component.assign(socket, :user_email, user_email)
    socket
  end

  def get_user_email(nil), do: nil

  def get_user_email(access_token) do
    case EmailSorter.GmailAuth.user_profile(access_token) do
      {:ok, profile} -> profile.emailAddress
      {:error, _} -> nil
    end
  end

  @doc """
  Returns true if the user is authenticated based on session.
  """
  def is_authenticated?(conn) do
    access_token = get_session(conn, :access_token)
    !is_nil(access_token)
  end
end
