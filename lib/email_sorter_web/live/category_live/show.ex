defmodule EmailSorterWeb.CategoryLive.Show do
  use EmailSorterWeb, :live_view

  alias EmailSorter.Categories
  alias EmailSorter.Messages
  alias EmailSorter.Users
  alias EmailSorter.GmailSync
  alias EmailSorter.Unsubscribe

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} is_authenticated={@is_authenticated} user_email={@user_email}>
      <.header>
        {@category.name}
        <:subtitle>{@category.description}</:subtitle>
        <:actions>
          <.button navigate={~p"/categories"}>
            <.icon name="hero-arrow-left" /> Back
          </.button>
          <.button variant="primary" navigate={~p"/categories/#{@category}/edit?return_to=show"}>
            <.icon name="hero-pencil-square" /> Edit category
          </.button>
        </:actions>
      </.header>

      <div class="mt-6">
        <h2 class="text-lg font-semibold mb-4">Messages</h2>

        <div
          :if={@messages_empty?}
          class="flex items-center justify-center py-12 text-base-content/50"
        >
          <div class="text-center">
            <.icon name="hero-inbox" class="size-12 mx-auto mb-2 opacity-50" />
            <p class="text-sm">No messages in this category yet.</p>
          </div>
        </div>

        <div
          id="messages"
          phx-update="stream"
          class="space-y-4"
        >
          <div
            :for={{id, message} <- @streams.messages}
            id={id}
            class="rounded-lg border border-base-300 bg-base-100 p-4 hover:shadow-md transition-shadow"
          >
            <div class="flex flex-col gap-2">
              <div class="flex items-start justify-between gap-4">
                <div class="flex-1 min-w-0">
                  <div class="flex items-center gap-2 text-sm text-base-content/70 mb-1">
                    <span class="font-mono text-xs">
                      {String.slice(message.message_id, 0, 16)}...
                    </span>
                    <span>•</span>
                    <span>
                      {format_datetime(message.inserted_at)}
                    </span>
                  </div>
                  <div class="text-sm font-medium text-base-content/90 mb-2">
                    Thread ID: <span class="font-mono text-xs">{message.thread_id}</span>
                  </div>
                  <div :if={message.summary} class="mt-2">
                    <p class="text-sm text-base-content/80 line-clamp-3">{message.summary}</p>
                  </div>
                </div>
              </div>
              <details class="mt-2">
                <summary class="cursor-pointer text-sm text-primary hover:text-primary-focus">
                  View full body
                </summary>
                <div class="mt-2 p-3 bg-base-200 rounded text-sm break-words max-h-64 overflow-y-auto">
                  <%= if message.html do %>
                    {raw(message.html)}
                  <% else %>
                    {message.body}
                  <% end %>
                </div>
              </details>
              <div
                :if={message.unsubscribe_links && length(message.unsubscribe_links) > 0}
                class="mt-3 flex gap-2"
              >
                <button
                  phx-click="unsubscribe"
                  phx-value-message-id={message.id}
                  class="inline-flex items-center gap-1 rounded-lg bg-orange-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-orange-500 focus:outline-none focus:ring-2 focus:ring-orange-500 focus:ring-offset-2 transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                  phx-disable-with="Unsubscribing..."
                >
                  <.icon name="hero-x-circle" class="size-4" /> Unsubscribe
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    category = Categories.get_category!(id)
    messages = Messages.list_messages_by_category(id)

    {:ok,
     socket
     |> assign(:page_title, "Category: #{category.name}")
     |> assign(:category, category)
     |> assign(:messages_empty?, messages == [])
     |> stream(:messages, messages)}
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

  @impl true
  def handle_event("unsubscribe", %{"message-id" => message_id}, socket) do
    # Fetch message from database since streams aren't enumerable
    try do
      message = Messages.get_message!(message_id)

      case message do
        %{unsubscribe_links: unsubscribe_links}
        when is_list(unsubscribe_links) and length(unsubscribe_links) > 0 ->
          # Process unsubscribe requests in the background
          case Unsubscribe.unsubscribe(unsubscribe_links) do
            {:ok, %{success: success_count, failed: failed_count, errors: errors}} ->
              flash_message =
                cond do
                  success_count > 0 and failed_count == 0 ->
                    "Successfully unsubscribed from #{success_count} link(s)"

                  success_count > 0 and failed_count > 0 ->
                    "Unsubscribed from #{success_count} link(s), #{failed_count} failed"

                  failed_count > 0 ->
                    error_details =
                      if length(errors) > 0 do
                        ": #{inspect(hd(errors).reason)}"
                      else
                        ""
                      end

                    "Failed to unsubscribe from #{failed_count} link(s)#{error_details}"
                end

              flash_kind = if failed_count == 0, do: :info, else: :error

              {:noreply,
               socket
               |> put_flash(flash_kind, flash_message)}

            {:error, reason} ->
              {:noreply,
               socket
               |> put_flash(:error, "Failed to unsubscribe: #{inspect(reason)}")}
          end

        _ ->
          {:noreply,
           socket
           |> put_flash(:error, "Message has no unsubscribe links")}
      end
    rescue
      Ecto.NoResultsError ->
        {:noreply,
         socket
         |> put_flash(:error, "Message not found")}
    end
  end

  defp format_datetime(datetime) do
    datetime
    |> DateTime.to_date()
    |> Date.to_string()
  end
end
