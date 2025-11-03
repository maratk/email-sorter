defmodule EmailSorterWeb.Router do
  use EmailSorterWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug EmailSorterWeb.UserAuth, :assign_current_user
    plug :put_root_layout, html: {EmailSorterWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", EmailSorterWeb do
    pipe_through :browser

    delete "/logout", PageController, :logout

    # OAuth2 routes
    get "/oauth/authorize", OAuthController, :authorize
    get "/oauth/callback", OAuthController, :callback

    # Home page (doesn't require authentication)
    live_session :public, on_mount: [] do
      live "/", PageLive, :home
    end

    # Protected routes (require authentication)
    live_session :default, on_mount: [{EmailSorterWeb.UserAuth, :default}] do
      live "/categories", CategoryLive.Index, :home
      live "/categories/new", CategoryLive.Form, :new
      live "/categories/:id", CategoryLive.Show, :show
      live "/categories/:id/edit", CategoryLive.Form, :edit
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", EmailSorterWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:email_sorter, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: EmailSorterWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
