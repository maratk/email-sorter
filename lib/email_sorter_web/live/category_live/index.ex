defmodule EmailSorterWeb.CategoryLive.Index do
  use EmailSorterWeb, :live_view

  alias EmailSorter.Categories
  alias EmailSorter.Users
  alias EmailSorter.GmailSync
  alias EmailSorter.Messages

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} is_authenticated={@is_authenticated} user_email={@user_email}>
      <.header>
        Listing Categories
        <:actions>
          <.button variant="primary" navigate={~p"/categories/new"}>
            <.icon name="hero-plus" /> New Category
          </.button>
        </:actions>
      </.header>

      <.table
        id="categories"
        rows={@streams.categories}
        row_click={fn {_id, category} -> JS.navigate(~p"/categories/#{category}") end}
      >
        <:col :let={{_id, category}} label="Name">{category.name}</:col>
        <:col :let={{_id, category}} label="Description">{category.description}</:col>
        <:col :let={{_id, category}} label="Messages">
          <span class="inline-flex items-center gap-1 rounded-full bg-primary/10 px-2.5 py-0.5 text-xs font-medium text-primary">
            {@message_counts[category.id] || 0}
          </span>
        </:col>
        <:action :let={{_id, category}}>
          <div class="sr-only">
            <.link navigate={~p"/categories/#{category}"}>Show</.link>
          </div>
          <.link navigate={~p"/categories/#{category}/edit"}>Edit</.link>
        </:action>
        <:action :let={{id, category}}>
          <.link
            phx-click={JS.push("delete", value: %{id: category.id}) |> hide("##{id}")}
            data-confirm="Are you sure?"
          >
            Delete
          </.link>
        </:action>
      </.table>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    user_id = get_current_user_id(socket)
    categories = if user_id, do: list_categories(user_id), else: []
    message_counts = Messages.count_messages_by_category()

    {:ok,
     socket
     |> assign(:page_title, "Listing Categories")
     |> assign(:message_counts, message_counts)
     |> stream(:categories, categories)}
  end

  defp get_current_user_id(socket) do
    user_email = socket.assigns[:user_email]

    if is_nil(user_email) do
      nil
    else
      case Users.get_user_by_email(user_email) do
        nil -> nil
        user -> user.id
      end
    end
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    category = Categories.get_category!(id)
    {:ok, _} = Categories.delete_category(category)

    {:noreply, stream_delete(socket, :categories, category)}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    case Users.get_user_by_email(socket.assigns.user_email) do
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
            # Refresh message counts after syncing
            message_counts = Messages.count_messages_by_category()

            {:noreply,
             socket
             |> assign(:message_counts, message_counts)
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

  defp list_categories(user_id) do
    Categories.list_categories(user_id)
  end
end
