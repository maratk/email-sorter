defmodule EmailSorterWeb.PageController do
  use EmailSorterWeb, :controller

  alias EmailSorterWeb.UserAuth
  alias EmailSorter.Users
  alias EmailSorter.GmailSync

  def home(conn, _params) do
    # Check if user is authenticated
    access_token = get_session(conn, :access_token)
    is_authenticated = UserAuth.is_authenticated?(conn)
    user_email = UserAuth.get_user_email(access_token)

    # Use the standard app layout with authentication info
    render(conn, :home,
      is_authenticated: is_authenticated,
      user_email: user_email
    )
  end

  def logout(conn, _params) do
    redirect(conn |> UserAuth.log_out(), to: ~p"/")
  end

  def refresh(conn, _params) do
    case UserAuth.get_user_email(get_session(conn, :access_token)) do
      nil ->
        conn
        |> put_flash(:error, "Not authenticated")
        |> redirect(to: ~p"/")

      user_email ->
        case Users.get_user_by_email(user_email) do
          nil ->
            conn
            |> put_flash(:error, "User not found in database")
            |> redirect(to: ~p"/")

          user ->
            case GmailSync.sync_user_messages(user) do
              {:ok, 0} ->
                conn
                |> put_flash(:info, "No new messages to process")
                |> redirect(to: ~p"/")

              {:ok, count} ->
                conn
                |> put_flash(:info, "Successfully processed #{count} message(s)")
                |> redirect(to: ~p"/")

              {:error, reason} ->
                conn
                |> put_flash(:error, "Failed to refresh messages: #{inspect(reason)}")
                |> redirect(to: ~p"/")
            end
        end
    end
  end
end
