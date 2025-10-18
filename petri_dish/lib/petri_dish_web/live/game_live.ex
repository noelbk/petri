defmodule PetriDishWeb.GameLive do
  @moduledoc """
  LiveView for the Petri Dish game.
  Handles rendering the game and user interactions.
  """
  use PetriDishWeb, :live_view
  alias PetriDish.Game.Arena

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to arena updates
      PetriDish.PubSub.subscribe("arena")

      # Start the arena if not already started
      unless Process.whereis(Arena) do
        {:ok, _pid} = Arena.start_link()
      end

      # Add player to arena
      player_id = generate_player_id()
      {blob_id, blob} = Arena.add_player(player_id)

      # Initialize socket assigns
      socket =
        socket
        |> assign(:player_id, player_id)
        |> assign(:blob_id, blob_id)
        |> assign(:blob, blob)
        |> assign(:game_state, Arena.get_state())
        |> assign(:viewport, %{
          center_x: blob.x,
          center_y: blob.y,
          width: 1000,
          height: 600
        })
    end

    {:ok, assign(socket,
      player_id: nil,
      blob_id: nil,
      blob: nil,
      game_state: %{
        arena_radius: 2000,
        blobs: %{},
        food: %{}
      },
      viewport: %{
        center_x: 0,
        center_y: 0,
        width: 1000,
        height: 600
      }
    )}
  end

  @impl true
  def handle_event("mousemove", %{"offsetX" => x, "offsetY" => y}, socket) do
    if socket.assigns.player_id do
      # Convert screen coordinates to direction vector
      viewport = socket.assigns.viewport
      center_x = viewport.width / 2
      center_y = viewport.height / 2

      # Calculate direction vector from center to mouse position
      dx = x - center_x
      dy = y - center_y

      # Normalize the vector
      magnitude = :math.sqrt(dx * dx + dy * dy)
      direction =
        if magnitude > 0 do
          {dx / magnitude, dy / magnitude}
        else
          {0, 0}
        end

      # Update player direction
      Arena.update_player_direction(socket.assigns.player_id, direction)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_direction", %{"x" => x, "y" => y}, socket) do
    if socket.assigns.player_id do
      # Direction vector is already normalized in the client
      direction = {x, y}

      # Update player direction
      Arena.update_player_direction(socket.assigns.player_id, direction)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:arena_update, game_state}, socket) do
    # Update game state
    socket = assign(socket, :game_state, game_state)

    # Update player blob
    socket =
      if socket.assigns.blob_id do
        blob = Map.get(game_state.blobs, socket.assigns.blob_id)

        if blob do
          # Update viewport to center on player blob
          viewport = %{
            center_x: blob.x,
            center_y: blob.y,
            width: socket.assigns.viewport.width,
            height: socket.assigns.viewport.height
          }

          socket
          |> assign(:blob, blob)
          |> assign(:viewport, viewport)
        else
          # Player blob was eaten, respawn
          player_id = socket.assigns.player_id
          {blob_id, blob} = Arena.add_player(player_id)

          socket
          |> assign(:blob_id, blob_id)
          |> assign(:blob, blob)
        end
      else
        socket
      end

    {:noreply, socket}
  end

  # Private functions

  defp generate_player_id do
    # Generate a random player ID
    :crypto.strong_rand_bytes(8) |> Base.encode16()
  end

  # View helpers

  # Convert game coordinates to screen coordinates
  defp to_screen_coords(x, y, viewport) do
    screen_x = (x - viewport.center_x) + viewport.width / 2
    screen_y = (y - viewport.center_y) + viewport.height / 2
    {screen_x, screen_y}
  end

  # Check if an entity is visible in the viewport
  defp visible?(x, y, radius, viewport) do
    {screen_x, screen_y} = to_screen_coords(x, y, viewport)

    screen_x + radius >= 0 &&
    screen_x - radius <= viewport.width &&
    screen_y + radius >= 0 &&
    screen_y - radius <= viewport.height
  end
end
