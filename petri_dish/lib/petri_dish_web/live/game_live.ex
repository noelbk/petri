defmodule PetriDishWeb.GameLive do
  @moduledoc """
  LiveView for the Petri Dish game.
  Handles rendering the game and user interactions.
  """
  use PetriDishWeb, :live_view
  alias PetriDish.Game.{Arena, Camera}

  # Constants for analytics display
  @update_interval 50 # ms

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to arena updates
      PetriDish.PubSub.subscribe("arena")

      # The arena is already started by the application supervisor
      # No need to start it here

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
        |> assign(:viewport, Camera.create_viewport(blob.latitude, blob.longitude))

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
          food: %{},
          update_interval: @update_interval,
          analytics: %{
            blob_count: 0,
            food_count: 0,
            blob_sizes: %{},
            blob_ages: %{},
            consumption: %{
              total_food_eaten: 0,
              total_blobs_eaten: 0
            }
          }
        },
        viewport: %{
          center_lat: 0,
          center_lon: 0,
          width: 1000,
          height: 600
        }
      )}
    end
  end

  @impl true
  def handle_event("mousemove", %{"offsetX" => x, "offsetY" => y}, socket) do
    if socket.assigns.player_id && socket.assigns.blob do
      # Convert screen coordinates to angular coordinates
      viewport = socket.assigns.viewport
      {target_lat, target_lon} = Camera.screen_to_world(x, y, viewport)

      # Calculate direction vector from blob to mouse position in angular space
      direction = Camera.calculate_direction(socket.assigns.blob, target_lat, target_lon)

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

          socket
          |> assign(:blob, blob)
          |> assign(:viewport, viewport)
        else
          # Player blob was eaten, respawn
          player_id = socket.assigns.player_id
          {blob_id, blob} = Arena.add_player(player_id)

          # Create new viewport centered on the new blob
          viewport = Camera.create_viewport(blob.latitude, blob.longitude,
                                           socket.assigns.viewport.width,
                                           socket.assigns.viewport.height)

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

  # Convert angular coordinates to screen coordinates
  defp to_screen_coords(latitude, longitude, viewport) do
    Camera.world_to_screen(latitude, longitude, viewport)
  end

  # Check if an entity is visible in the viewport
  defp visible?(latitude, longitude, size, viewport) do
    entity = %{latitude: latitude, longitude: longitude, size: size}
    Camera.entity_visible?(entity, viewport)
  end

  # Format time from turns to a readable string
  defp format_time(turns, update_interval \\ @update_interval) do
    # Convert turns to seconds
    seconds = (turns * update_interval) / 1000

    cond do
      seconds < 60 -> "#{round(seconds)}s"
      seconds < 3600 ->
        minutes = floor(seconds / 60)
        remaining_seconds = round(seconds - minutes * 60)
        "#{minutes}m #{remaining_seconds}s"
      true ->
        hours = floor(seconds / 3600)
        remaining_minutes = floor((seconds - hours * 3600) / 60)
        "#{hours}h #{remaining_minutes}m"
    end
  end

  # Generate a color for size chart bars
  defp size_to_color(size) do
    # Smaller blobs are blue, larger are red
    hue = max(0, 200 - size / 2)
    "hsl(#{hue}, 80%, 50%)"
  end

  # Generate a color for age chart bars
  defp age_to_color(age) do
    # Younger blobs are green, older are purple
    hue = min(300, 120 + age * 2)
    "hsl(#{hue}, 80%, 50%)"
  end
end
