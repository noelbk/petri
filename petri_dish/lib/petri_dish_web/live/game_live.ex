defmodule PetriDishWeb.GameLive do
  @moduledoc """
  LiveView for the Petri Dish game.
  Handles rendering the game and user interactions.
  """
  use PetriDishWeb, :live_view
  alias PetriDish.Game.{Arena, Camera}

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
        |> assign(:viewport, Camera.create_viewport(blob.x, blob.y))

      # Log initial viewport
      IO.puts("Initial viewport: center_x=#{socket.assigns.viewport.center_x}, center_y=#{socket.assigns.viewport.center_y}")

      # Return the updated socket
      {:ok, socket}
    else
      # Return the default socket for non-connected mount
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
  end

  @impl true
  def handle_event("mousemove", %{"offsetX" => x, "offsetY" => y}, socket) do
    if socket.assigns.player_id && socket.assigns.blob do
      # Convert screen coordinates to world coordinates
      viewport = socket.assigns.viewport
      {world_x, world_y} = Camera.screen_to_world(x, y, viewport)

      # Calculate direction vector from blob to mouse position
      direction = Camera.calculate_direction(socket.assigns.blob, world_x, world_y)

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
          viewport = Camera.center_on_entity(socket.assigns.viewport, blob)

          # Log viewport update for debugging
          IO.puts("Viewport updated: center_x=#{viewport.center_x}, center_y=#{viewport.center_y}")

          socket
          |> assign(:blob, blob)
          |> assign(:viewport, viewport)
        else
          # Player blob was eaten, respawn
          player_id = socket.assigns.player_id
          {blob_id, blob} = Arena.add_player(player_id)

          # Create new viewport centered on the new blob
          viewport = Camera.create_viewport(blob.x, blob.y,
                                           socket.assigns.viewport.width,
                                           socket.assigns.viewport.height)

          # Log new viewport for debugging
          IO.puts("New viewport created: center_x=#{viewport.center_x}, center_y=#{viewport.center_y}")

          socket
          |> assign(:blob_id, blob_id)
          |> assign(:blob, blob)
          |> assign(:viewport, viewport)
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
    Camera.world_to_screen(x, y, viewport)
  end

  # Check if an entity is visible in the viewport
  defp visible?(x, y, radius, viewport) do
    entity = %{x: x, y: y, radius: radius}
    Camera.entity_visible?(entity, viewport)
  end
end
