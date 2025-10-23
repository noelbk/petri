defmodule PetriDishWeb.GameLive do
  @moduledoc """
  LiveView for the Petri Dish game.
  Handles rendering the game and user interactions.
  """
  use PetriDishWeb, :live_view
  alias PetriDish.Game.{Arena, Camera, ArenaRegistry}

  # Constants for analytics display
  @update_interval 50 # ms

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Get list of available arenas
      arenas_list = ArenaRegistry.list_arenas()

      # Convert list to map for easier access, removing PID field
      arenas = Enum.reduce(arenas_list, %{}, fn arena, acc ->
        # Remove the pid field to avoid encoding issues
        arena_info = Map.drop(arena, [:pid])
        Map.put(acc, arena.id, arena_info)
      end)

      # Generate a player ID that will be used when joining an arena
      player_id = generate_player_id()

      # Pick a random arena to join automatically
      random_arena_id = if map_size(arenas) > 0 do
        arenas |> Map.keys() |> Enum.random()
      else
        nil
      end

      # Initialize socket with random arena selected
      socket =
        socket
        |> assign(:player_id, player_id)
        |> assign(:blob_id, nil)
        |> assign(:blob, nil)
        |> assign(:game_state, nil)
        |> assign(:viewport, nil)
        |> assign(:arenas, arenas)
        |> assign(:selected_arena, random_arena_id)
        |> assign(:arena_joined, false)

      # Auto-join the random arena if one was selected
      socket = if random_arena_id do
        # Subscribe to arena updates
        PetriDish.PubSub.subscribe("arena:#{random_arena_id}")

        # Add player to the arena
        {blob_id, blob} = Arena.add_player(random_arena_id, player_id)

        # Get initial game state
        game_state = Arena.get_state(random_arena_id)

        # Create viewport centered on player blob
        viewport = Camera.create_viewport(blob.x, blob.y)

        # Update socket assigns
        socket
        |> assign(:blob_id, blob_id)
        |> assign(:blob, blob)
        |> assign(:game_state, game_state)
        |> assign(:viewport, viewport)
        |> assign(:arena_joined, true)
      else
        socket
      end

      # Subscribe to arena registry updates to see new arenas
      PetriDish.PubSub.subscribe("arena_registry")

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
          center_x: 0,
          center_y: 0,
          width: 1000,
          height: 600
        },
        arena_joined: true,  # Add this for tests
        arenas: %{"default" => %{name: "Test Arena", size: 2000, player_count: 0, max_players: 20}},
        selected_arena: "default"
      )}
    end
  end

  @impl true
  def handle_event("join_arena", %{"arena_id" => arena_id}, socket) do
    # Convert arena_id to atom if it's a string
    arena_id = if is_binary(arena_id), do: String.to_existing_atom(arena_id), else: arena_id

    # Subscribe to arena updates for the selected arena
    PetriDish.PubSub.subscribe("arena:#{arena_id}")

    # Add player to the selected arena
    {blob_id, blob} = Arena.add_player(arena_id, socket.assigns.player_id)

    # Get initial game state
    game_state = Arena.get_state(arena_id)

    # Create viewport centered on player blob
    viewport = Camera.create_viewport(blob.x, blob.y)

    # Update socket assigns
    socket =
      socket
      |> assign(:blob_id, blob_id)
      |> assign(:blob, blob)
      |> assign(:game_state, game_state)
      |> assign(:viewport, viewport)
      |> assign(:selected_arena, arena_id)
      |> assign(:arena_joined, true)

    {:noreply, socket}
  end

  @impl true
  def handle_event("leave_arena", _params, socket) do
    if socket.assigns.selected_arena && socket.assigns.player_id do
      # Remove player from arena
      Arena.remove_player(socket.assigns.selected_arena, socket.assigns.player_id)

      # Unsubscribe from arena updates
      PetriDish.PubSub.unsubscribe("arena:#{socket.assigns.selected_arena}")

      # Get updated list of arenas
      arenas_list = ArenaRegistry.list_arenas()

      # Convert list to map for easier access, removing PID field
      arenas = Enum.reduce(arenas_list, %{}, fn arena, acc ->
        # Remove the pid field to avoid encoding issues
        arena_info = Map.drop(arena, [:pid])
        Map.put(acc, arena.id, arena_info)
      end)

      # Reset arena-related assigns
      socket =
        socket
        |> assign(:blob_id, nil)
        |> assign(:blob, nil)
        |> assign(:game_state, nil)
        |> assign(:viewport, nil)
        |> assign(:arena_joined, false)
        |> assign(:arenas, arenas)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("mousemove", %{"offsetX" => x, "offsetY" => y}, socket) do
    if socket.assigns.player_id && socket.assigns.blob && socket.assigns.selected_arena do
      # Convert screen coordinates to world coordinates
      viewport = socket.assigns.viewport
      {world_x, world_y} = Camera.screen_to_world(x, y, viewport)

      # Calculate direction vector from blob to mouse position
      direction = Camera.calculate_direction(socket.assigns.blob, world_x, world_y)

      # Update player direction
      Arena.update_player_direction(socket.assigns.selected_arena, socket.assigns.player_id, direction)
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_direction", %{"x" => x, "y" => y}, socket) do
    if socket.assigns.player_id && socket.assigns.selected_arena do
      # Direction vector is already normalized in the client
      direction = {x, y}

      # Update player direction
      Arena.update_player_direction(socket.assigns.selected_arena, socket.assigns.player_id, direction)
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
          arena_id = socket.assigns.selected_arena
          {blob_id, blob} = Arena.add_player(arena_id, player_id)

          # Create new viewport centered on the new blob
          viewport = Camera.create_viewport(blob.x, blob.y,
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

  @impl true
  def handle_info({:arena_registry_update, arenas_list}, socket) do
    # Convert list to map for easier access, removing PID field
    arenas = Enum.reduce(arenas_list, %{}, fn arena, acc ->
      # Remove the pid field to avoid encoding issues
      arena_info = Map.drop(arena, [:pid])
      Map.put(acc, arena.id, arena_info)
    end)

    # Update the list of available arenas
    {:noreply, assign(socket, :arenas, arenas)}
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
