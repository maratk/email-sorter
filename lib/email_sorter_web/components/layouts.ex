defmodule EmailSorterWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use EmailSorterWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  attr :is_authenticated, :boolean, default: false, doc: "whether user is authenticated"
  attr :user_email, :string, default: nil, doc: "the current user's email"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="navbar px-4 sm:px-6 lg:px-8">
      <div class="flex-1">
        <a href="/" class="flex-1 flex w-fit items-center gap-2">
          <img src={~p"/images/logo.svg"} width="36" />
          <span class="text-sm font-semibold">Email Sorter</span>
        </a>
      </div>
      <div class="flex-none">
        <ul class="flex flex-column px-1 space-x-2 sm:space-x-4 items-center">
          <%= if @is_authenticated do %>
            <li>
              <.link
                navigate={~p"/categories/new"}
                class="group relative rounded-box px-4 py-2 sm:px-6 sm:py-3 text-xs sm:text-sm font-semibold leading-6 transition-all hover:scale-105"
              >
                <span class="absolute inset-0 rounded-box bg-base-200 transition group-hover:bg-primary/20">
                </span>
                <span class="relative flex items-center gap-2">
                  <.icon name="hero-plus" class="h-5 w-5 sm:h-6 sm:w-6" />
                  <span class="hidden sm:inline">Add Category</span>
                  <span class="sm:hidden">Add</span>
                </span>
              </.link>
            </li>
            <li>
              <.link
                navigate={~p"/categories"}
                class="group relative rounded-box px-4 py-2 sm:px-6 sm:py-3 text-xs sm:text-sm font-semibold leading-6 transition-all hover:scale-105"
              >
                <span class="absolute inset-0 rounded-box bg-base-200 transition group-hover:bg-primary/20">
                </span>
                <span class="relative flex items-center gap-2">
                  <.icon name="hero-folder" class="h-5 w-5 sm:h-6 sm:w-6" />
                  <span class="hidden sm:inline">Manage Categories</span>
                  <span class="sm:hidden">Manage</span>
                </span>
              </.link>
            </li>
            <li>
              <.link
                navigate={~p"/"}
                class="group relative rounded-box px-4 py-2 sm:px-6 sm:py-3 text-xs sm:text-sm font-semibold leading-6 transition-all hover:scale-105"
              >
                <span class="absolute inset-0 rounded-box bg-base-200 transition group-hover:bg-primary/20">
                </span>
                <span class="relative flex items-center gap-2">
                  <.icon name="hero-arrow-path" class="h-5 w-5 sm:h-6 sm:w-6" />
                  <span class="hidden sm:inline">Add Account (TBD)</span>
                  <span class="sm:hidden">Inbox</span>
                </span>
              </.link>
            </li>
            <li>
              <div class="flex items-center gap-2 text-sm text-base-content/80">
                <.icon name="hero-user-circle" class="size-5" />
                <span class="hidden sm:inline">{@user_email}</span>
              </div>
            </li>
            <li>
              <button
                phx-click="refresh"
                class="inline-flex items-center gap-1 rounded-lg bg-blue-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-blue-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 transition-colors"
              >
                <.icon name="hero-arrow-path" class="size-4" />
                <span class="hidden sm:inline">Refresh</span>
              </button>
            </li>
            <li>
              <form action={~p"/logout"} method="post" class="inline">
                <input type="hidden" name="_method" value="delete" />
                <input type="hidden" name="_csrf_token" value={get_csrf_token()} />
                <button
                  type="submit"
                  class="inline-flex items-center rounded-lg bg-red-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-red-500 focus:outline-none focus:ring-2 focus:ring-red-500 focus:ring-offset-2 transition-colors"
                >
                  Log out
                </button>
              </form>
            </li>
          <% else %>
            <li>
              <.link href={~p"/oauth/authorize"} class={["btn", "btn-primary"]}>
                <.icon name="hero-arrow-right-on-rectangle" class="size-5" />
                <span class="hidden sm:inline">Sign in with Google</span>
                <span class="sm:hidden">Sign in</span>
              </.link>
            </li>
          <% end %>
          <li>
            <.theme_toggle />
          </li>
        </ul>
      </div>
    </header>

    <main class="px-4 py-20 sm:px-6 lg:px-8">
      <div class="mx-auto max-w-2xl space-y-4">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
