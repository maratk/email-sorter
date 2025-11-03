defmodule EmailSorterWeb.PageControllerTest do
  use EmailSorterWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Sort your gmail out!"
  end
end
