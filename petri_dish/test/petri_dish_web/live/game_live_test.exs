defmodule PetriDishWeb.GameLiveTest do
  use PetriDishWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  # Set up a long enough secret_key_base for the tests
  setup %{conn: conn} do
    secret_key_base = "Yx9Hl5TzXYZ1234567890abcdefghijklmnopqrstuvwxyz1234567890TESTKEY1234567890abcdefghijklmnopqrstuvwxyz"
    conn = conn
           |> Map.put(:secret_key_base, secret_key_base)
    {:ok, conn: conn}
  end

  test "disconnected and connected render", %{conn: conn} do
    # Test initial render
    {:ok, page_live, disconnected_html} = live(conn, "/")
    assert disconnected_html =~ "game-container"
    assert render(page_live) =~ "game-canvas"
  end

  test "game info is displayed", %{conn: conn} do
    {:ok, page_live, _html} = live(conn, "/")

    # Check for game info elements
    assert has_element?(page_live, ".game-info")
    assert has_element?(page_live, ".player-stats")
    assert has_element?(page_live, ".instructions")

    # Check for instructions text
    assert render(page_live) =~ "Move your blob with the mouse"
    assert render(page_live) =~ "Eat smaller blobs and food to grow"
    assert render(page_live) =~ "Avoid larger blobs"
  end

  test "canvas has correct attributes", %{conn: conn} do
    {:ok, page_live, _html} = live(conn, "/")

    # Check canvas attributes - canvas ID includes arena name
    html = render(page_live)
    assert html =~ ~r/id="game-canvas-\w+"/
    assert html =~ ~r/width="1000"/
    assert html =~ ~r/height="600"/
    assert html =~ ~r/phx-update="ignore"/
  end

  test "game hook is properly set up", %{conn: conn} do
    {:ok, page_live, _html} = live(conn, "/")

    # Check for game hook
    assert has_element?(page_live, ".game-container[phx-hook='GameHook']")
  end

  test "mousemove event handling", %{conn: conn} do
    # The Arena GenServer is already started by the application
    # If it's not running, start it
    case Process.whereis(PetriDish.Game.Arena) do
      nil -> {:ok, _pid} = PetriDish.Game.Arena.start_link()
      pid when is_pid(pid) -> :already_started
    end

    {:ok, page_live, _html} = live(conn, "/")

    # Get the actual game container ID from the rendered HTML
    html = render(page_live)
    [_, arena_id] = Regex.run(~r/id="game-container-(\w+)"/, html)
    container_id = "#game-container-#{arena_id}"

    # Simulate a mousemove event
    # Note: This is a bit tricky to test fully since the JavaScript hook
    # is what actually captures and sends the event, but we can at least
    # verify the LiveView handles the event without errors
    assert page_live
           |> element(container_id)
           |> render_hook("mousemove", %{"offsetX" => 100, "offsetY" => 100})

    # The test passes if no error is raised
  end
end
