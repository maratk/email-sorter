defmodule EmailSorterWeb.ConnCase do
  @moduledoc """
  This module defines the test case to be used by
  tests that require setting up a connection.

  Such tests rely on `Phoenix.ConnTest` and also
  import other functionality to make it easier
  to build common data structures and query the data layer.

  Finally, if the test case interacts with the database,
  we enable the SQL sandbox, so changes done to the database
  are reverted at the end of every test. If you are using
  PostgreSQL, you can even run database tests asynchronously
  by setting `use EmailSorterWeb.ConnCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  import Plug.Conn
  import EmailSorter.Factory

  using do
    quote do
      # The default endpoint for testing
      @endpoint EmailSorterWeb.Endpoint

      use EmailSorterWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import EmailSorterWeb.ConnCase
      import EmailSorter.Factory
    end
  end

  setup tags do
    EmailSorter.DataCase.setup_sandbox(tags)
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end

  @doc """
  Creates an authenticated connection for testing.
  """
  def conn_with_user(conn \\ Phoenix.ConnTest.build_conn(), user \\ nil) do
    user = user || insert(:user)

    conn
    |> Plug.Test.init_test_session(%{})
    |> put_session(:access_token, user.access_token)
    |> put_session(:refresh_token, user.refresh_token)
  end
end
