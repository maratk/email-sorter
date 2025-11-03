defmodule EmailSorterWeb.PageLive do
  use EmailSorterWeb, :live_view

  alias EmailSorter.Users
  alias EmailSorter.GmailSync

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} is_authenticated={@is_authenticated} user_email={@user_email}>
      <div class="px-4 py-10 sm:px-6 sm:py-16 lg:px-8">
        <div class="mx-auto max-w-2xl">
          <div class="text-center">
            <h1 class="text-[2rem] font-semibold leading-10 tracking-tighter text-balance">
              Sort your gmail out!
            </h1>
            <p class="mt-4 leading-7 text-base-content/70">
              Organize your Gmail with intelligent categorization powered by AI. Get your inbox sorted automatically and
              never lose track of important emails again.
            </p>
          </div>

          <div class="flex">
            <div class="w-full sm:w-auto">
              <div class="mt-10 grid grid-cols-1 gap-x-6 gap-y-4 sm:grid-cols-3">
                <div class="group relative rounded-box px-6 py-4 text-sm font-semibold leading-6 sm:py-6 opacity-50 cursor-not-allowed">
                  <span class="absolute inset-0 rounded-box bg-base-200 transition"></span>
                  <span class="relative flex items-center gap-4 sm:flex-col text-base-content">
                    <.icon name="hero-link" class="h-6 w-6" /> Connect another Inbox
                  </span>
                </div>
                <.link
                  navigate={~p"/categories"}
                  class="group relative rounded-box px-6 py-4 text-sm font-semibold leading-6 sm:py-6 transition-all"
                >
                  <span class="absolute inset-0 rounded-box bg-base-200 transition group-hover:bg-base-300 sm:group-hover:scale-105">
                  </span>
                  <span class="relative flex items-center gap-4 sm:flex-col text-base-content">
                    <.icon name="hero-folder" class="h-6 w-6" /> Categories
                  </span>
                </.link>
                <.link
                  navigate={~p"/categories/new"}
                  class="group relative rounded-box px-6 py-4 text-sm font-semibold leading-6 sm:py-6 transition-all"
                >
                  <span class="absolute inset-0 rounded-box bg-base-200 transition group-hover:bg-base-300 sm:group-hover:scale-105">
                  </span>
                  <span class="relative flex items-center gap-4 sm:flex-col text-base-content">
                    <.icon name="hero-plus" class="h-6 w-6" /> Add Category
                  </span>
                </.link>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, session, socket) do
    access_token = session["access_token"] || session[:access_token]
    is_authenticated = !is_nil(access_token)
    user_email = if is_authenticated, do: get_user_email(access_token), else: nil

    {:ok,
     socket
     |> assign(:page_title, "Email Sorter")
     |> assign(:is_authenticated, is_authenticated)
     |> assign(:user_email, user_email)}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    user_email = socket.assigns[:user_email]

    cond do
      is_nil(user_email) ->
        {:noreply,
         socket
         |> put_flash(:error, "Not authenticated")}

      true ->
        case Users.get_user_by_email(user_email) do
          nil ->
            {:noreply,
             socket
             |> put_flash(:error, "User not found in database")}

          user ->
            case GmailSync.sync_user_messages(user) do
              {:ok, 0} ->
                {:noreply,
                 socket
                 |> put_flash(:info, "No new messages to process")}

              {:ok, count} ->
                # Push notification event to trigger browser notification
                {:noreply,
                 socket
                 |> put_flash(:info, "Successfully processed #{count} message(s)")
                 |> push_event("notify", %{
                   title: "Messages Processed",
                   body: "Successfully processed #{count} message(s)",
                   icon: "/images/logo.svg"
                 })}

              {:error, reason} ->
                {:noreply,
                 socket
                 |> put_flash(:error, "Failed to refresh messages: #{inspect(reason)}")}
            end
        end
    end
  end

  defp get_user_email(access_token) do
    case EmailSorter.GmailAuth.user_profile(access_token) do
      {:ok, profile} -> profile.emailAddress
      {:error, _} -> nil
    end
  end
end
