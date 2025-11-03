defmodule EmailSorterWeb.CategoryLive.Form do
  use EmailSorterWeb, :live_view

  alias EmailSorter.Categories
  alias EmailSorter.Categories.Category
  alias EmailSorter.Users
  alias EmailSorter.GmailSync

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} is_authenticated={@is_authenticated} user_email={@user_email}>
      <.header>
        {@page_title}
        <:subtitle>Use this form to manage category records in your database.</:subtitle>
      </.header>

      <.form for={@form} id="category-form" phx-change="validate" phx-submit="save">
        <.input field={@form[:name]} type="text" label="Name" />
        <.input field={@form[:description]} type="textarea" label="Description" />
        <footer>
          <.button phx-disable-with="Saving..." variant="primary">Save Category</.button>
          <.button navigate={return_path(@return_to, @category)}>Cancel</.button>
        </footer>
      </.form>
    </Layouts.app>
    """
  end

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     socket
     |> assign(:return_to, return_to(params["return_to"]))
     |> apply_action(socket.assigns.live_action, params)}
  end

  defp return_to("show"), do: "show"
  defp return_to(_), do: "index"

  defp apply_action(socket, :edit, %{"id" => id}) do
    category = Categories.get_category!(id)

    socket
    |> assign(:page_title, "Edit Category")
    |> assign(:category, category)
    |> assign(:form, to_form(Categories.change_category(category)))
  end

  defp apply_action(socket, :new, _params) do
    category = %Category{}

    socket
    |> assign(:page_title, "New Category")
    |> assign(:category, category)
    |> assign(:form, to_form(Categories.change_category(category)))
  end

  @impl true
  def handle_event("validate", %{"category" => category_params}, socket) do
    changeset = Categories.change_category(socket.assigns.category, category_params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"category" => category_params}, socket) do
    save_category(socket, socket.assigns.live_action, category_params)
  end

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

  defp save_category(socket, :edit, category_params) do
    case Categories.update_category(socket.assigns.category, category_params) do
      {:ok, category} ->
        {:noreply,
         socket
         |> put_flash(:info, "Category updated successfully")
         |> push_navigate(to: return_path(socket.assigns.return_to, category))}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_category(socket, :new, category_params) do
    case get_current_user_id(socket) do
      nil ->
        {:noreply,
         socket
         |> put_flash(:error, "User not found")}

      user_id ->
        attrs = Map.put(category_params, "user_id", user_id)

        case Categories.create_category(attrs) do
          {:ok, category} ->
            {:noreply,
             socket
             |> put_flash(:info, "Category created successfully")
             |> push_navigate(to: return_path(socket.assigns.return_to, category))}

          {:error, %Ecto.Changeset{} = changeset} ->
            {:noreply, assign(socket, form: to_form(changeset))}
        end
    end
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

  defp return_path("index", _category), do: ~p"/categories"
  defp return_path("show", category), do: ~p"/categories/#{category}"
end
