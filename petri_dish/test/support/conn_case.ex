defmodule PetriDishWeb.ConnCase do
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
  by setting `use PetriDishWeb.ConnCase, async: true`, although
  this option is not recommended for other databases.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      # The default endpoint for testing
      @endpoint PetriDishWeb.Endpoint

      use PetriDishWeb, :verified_routes

      # Import conveniences for testing with connections
      import Plug.Conn
      import Phoenix.ConnTest
      import Phoenix.LiveViewTest
      import PetriDishWeb.ConnCase
    end
  end

  setup _tags do
    # Use a hardcoded secret_key_base for tests that's at least 64 bytes
    secret_key_base = "Yx9Hl5TzXYZ1234567890abcdefghijklmnopqrstuvwxyz1234567890TESTKEY1234567890abcdefghijklmnopqrstuvwxyz"

    conn = Phoenix.ConnTest.build_conn()
           |> Plug.Conn.put_req_header("accept", "text/html")
           |> Plug.Test.init_test_session(%{})
           |> Map.put(:secret_key_base, secret_key_base)

    {:ok, conn: conn}
  end
end
