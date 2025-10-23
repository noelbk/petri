defmodule PetriDish.Game.Arena do
  @moduledoc """
  Arena GenServer that manages the game state for a single petri dish.
  Handles blob movement, collisions, and game loop.

  The arena uses a turn-based mechanic:
  - Players can update their direction at any time
  - Actual movement and collision processing happens only during update ticks
  - Each update tick processes movement for all blobs, then checks for collisions

  In the distributed architecture, each arena:
  - Has its own BlobSupervisor and FoodSupervisor
  - Manages blob and food processes rather than simple maps
  - Registers with the ArenaRegistry for discovery

  Configuration options:
  - update_interval: Time in milliseconds between automatic updates. Default: 50ms.
                    A value of 0 means manual-only mode where updates only occur
                    when update_tick/1 is explicitly called.
  - arena_radius: Radius of the arena. Default: 2000.
  - max_players: Maximum number of players allowed. Default: 20.
  - display_name: Human-readable name for the arena.
  """
  use GenServer
  alias PetriDish.Game.Camera
  alias PetriDish.Game.BlobServer
  alias PetriDish.Game.FoodServer
  alias PetriDish.Game.BlobSupervisor
  alias PetriDish.Game.FoodSupervisor
  alias PetriDish.Game.ArenaRegistry

  # Client API

  @doc """
  Starts the arena GenServer.
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets the current state of the arena.
  Returns a client-friendly view of the state with blob and food entities.
  """
  def get_state(pid \\ __MODULE__) do
    GenServer.call(pid, :get_state)
  end

  @doc """
  Adds a player to the arena.
  """
  def add_player(pid \\ __MODULE__, player_id) do
    GenServer.call(pid, {:add_player, player_id})
  end

  @doc """
  Removes a player from the arena.
  """
  def remove_player(pid \\ __MODULE__, player_id) do
    GenServer.call(pid, {:remove_player, player_id})
  end

  @doc """
  Updates the player's movement direction.
  Note: This only updates the direction. The actual movement will be processed
  during the next update tick.
  """
  def update_player_direction(pid \\ __MODULE__, player_id, direction) do
    GenServer.cast(pid, {:update_player_direction, player_id, direction})
  end

  @doc """
  Triggers a single game update tick manually.
  This processes one complete update cycle including movement and collisions.
  Useful for testing and for arenas started with update_interval: 0.
  """
  def update_tick(pid \\ __MODULE__) do
    GenServer.call(pid, :update_tick)
  end

  @doc """
  Sets a blob's position. Useful for testing collision scenarios.
  """
  def set_blob_position(pid \\ __MODULE__, blob_id, x, y) do
    GenServer.call(pid, {:set_blob_position, blob_id, x, y})
  end

  @doc """
  Sets a blob's size. Useful for testing eating mechanics.
  """
  def set_blob_size(pid \\ __MODULE__, blob_id, radius) do
    GenServer.call(pid, {:set_blob_size, blob_id, radius})
  end

  @doc """
  Adds food at a specific position. Useful for testing food consumption.
  Returns the food_id of the created food.
  """
  def add_food_at_position(pid \\ __MODULE__, x, y, opts \\ []) do
    GenServer.call(pid, {:add_food_at_position, x, y, opts})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    # Get configuration options
    arena_id = Keyword.get(opts, :name, __MODULE__)
    update_interval = Keyword.get(opts, :update_interval, 50)
    arena_radius = Keyword.get(opts, :arena_radius, 2000)
    max_players = Keyword.get(opts, :max_players, 20)
    display_name = Keyword.get(opts, :display_name, "Arena #{arena_id}")

    # Start blob and food supervisors
    {:ok, blob_supervisor} = BlobSupervisor.start_link(arena_id: arena_id)
    {:ok, food_supervisor} = FoodSupervisor.start_link(arena_id: arena_id)

    # Initialize arena state
    state = %{
      arena_id: arena_id,
      arena_radius: arena_radius,
      blob_processes: %{},  # Map of blob_id => pid
      food_processes: %{},  # Map of food_id => pid
      players: %{},         # Map of player_id => blob_id
      ai_blobs: [],         # List of AI-controlled blob IDs
      next_id: 1,           # Next available ID for blobs and food
      update_interval: update_interval,  # Store the update interval in state
      blob_supervisor: blob_supervisor,
      food_supervisor: food_supervisor,
      max_players: max_players
    }

    # Register with ArenaRegistry
    metadata = %{
      size: arena_radius,
      player_count: 0,
      max_players: max_players,
      name: display_name
    }
    ArenaRegistry.register_arena(arena_id, self(), metadata)

    # Initialize food
    state = spawn_initial_food(state)

    # Initialize AI blobs
    state = spawn_initial_ai_blobs(state)

    # Start the game loop (if not in manual-only mode)
    if state.update_interval > 0 do
      schedule_update(state.update_interval)
    end

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    # Return a view of the state suitable for clients
    client_state = get_client_state(state)
    {:reply, client_state, state}
  end

  @impl true
  def handle_call({:add_player, player_id}, _from, state) do
    # Check if we're at max capacity
    if map_size(state.players) >= state.max_players do
      {:reply, {:error, :arena_full}, state}
    else
      # Create a new blob for the player
      {blob_id, blob_pid, blob_state} = create_blob(state)

      # Update state
      state = %{state |
        blob_processes: Map.put(state.blob_processes, blob_id, blob_pid),
        players: Map.put(state.players, player_id, blob_id),
        next_id: state.next_id + 1
      }

      # Update arena metadata with new player count
      ArenaRegistry.update_arena_metadata(state.arena_id, %{
        player_count: map_size(state.players)
      })

      {:reply, {blob_id, blob_state}, state}
    end
  end

  @impl true
  def handle_call({:remove_player, player_id}, _from, state) do
    # Get the player's blob ID
    blob_id = Map.get(state.players, player_id)

    if blob_id do
      # Get the blob PID
      blob_pid = Map.get(state.blob_processes, blob_id)

      # Terminate the blob process
      if blob_pid do
        BlobSupervisor.terminate_blob(state.arena_id, blob_pid)
      end

      # Update state
      state = %{state |
        blob_processes: Map.delete(state.blob_processes, blob_id),
        players: Map.delete(state.players, player_id)
      }

      # Update arena metadata with new player count
      ArenaRegistry.update_arena_metadata(state.arena_id, %{
        player_count: map_size(state.players)
      })

      {:reply, :ok, state}
    else
      {:reply, {:error, :player_not_found}, state}
    end
  end

  @impl true
  def handle_call(:update_tick, _from, state) do
    # Process a single tick
    updated_state = update_game_state(state)

    # Broadcast the updated state
    broadcast_state(updated_state)

    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_call({:set_blob_position, blob_id, x, y}, _from, state) do
    blob_pid = Map.get(state.blob_processes, blob_id)

    if blob_pid do
      BlobServer.update_state(blob_pid, %{x: x, y: y})
      {:reply, :ok, state}
    else
      {:reply, {:error, :blob_not_found}, state}
    end
  end

  @impl true
  def handle_call({:set_blob_size, blob_id, radius}, _from, state) do
    blob_pid = Map.get(state.blob_processes, blob_id)

    if blob_pid do
      BlobServer.update_state(blob_pid, %{radius: radius})
      {:reply, :ok, state}
    else
      {:reply, {:error, :blob_not_found}, state}
    end
  end

  @impl true
  def handle_call({:add_food_at_position, x, y, opts}, _from, state) do
    food_id = state.next_id
    radius = Keyword.get(opts, :radius, 10)
    color = Keyword.get(opts, :color, "#00FF00")

    # Prepare food arguments
    food_args = [
      id: food_id,
      x: x,
      y: y,
      radius: radius,
      color: color,
      arena_pid: self(),
      arena_radius: state.arena_radius
    ]

    # Start the food process
    {:ok, food_pid} = FoodSupervisor.start_food(state.arena_id, food_id, food_args)

    # Update state
    updated_state = %{state |
      food_processes: Map.put(state.food_processes, food_id, food_pid),
      next_id: state.next_id + 1
    }

    {:reply, food_id, updated_state}
  end

  @impl true
  def handle_cast({:update_player_direction, player_id, direction}, state) do
    # Get the player's blob ID
    blob_id = Map.get(state.players, player_id)

    # Update the blob's direction
    if blob_id do
      blob_pid = Map.get(state.blob_processes, blob_id)
      if blob_pid do
        BlobServer.update_direction(blob_pid, direction)
      end
      {:noreply, state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:tick, state) do
    # Update game state for this tick
    updated_state = update_game_state(state)

    # Schedule the next update (unless in manual-only mode)
    if updated_state.update_interval > 0 do
      schedule_update(updated_state.update_interval)
    end

    # Broadcast the updated state to clients
    broadcast_state(updated_state)

    {:noreply, updated_state}
  end

  # Private functions

  defp create_blob(state) do
    # Create a new blob with random position
    blob_id = state.next_id

    # Generate random position within circular arena
    {x, y} = random_position_in_circle(state.arena_radius)

    # Prepare blob arguments
    blob_args = [
      id: blob_id,
      x: x,
      y: y,
      radius: 30,
      direction: {0, 0},
      speed: 5,
      color: random_color(),
      arena_pid: self(),
      arena_radius: state.arena_radius
    ]

    # Start the blob process
    {:ok, blob_pid} = BlobSupervisor.start_blob(state.arena_id, blob_id, blob_args)

    # Get the initial state
    blob_state = BlobServer.get_state(blob_pid)

    {blob_id, blob_pid, blob_state}
  end

  defp spawn_initial_food(state, count \\ 100) do
    Enum.reduce(1..count, state, fn _, acc_state ->
      {food_id, food_pid, _food_state} = create_food(acc_state)
      %{acc_state |
        food_processes: Map.put(acc_state.food_processes, food_id, food_pid),
        next_id: acc_state.next_id + 1
      }
    end)
  end

  defp create_food(state) do
    # Create a new food blob with random position
    food_id = state.next_id

    # Generate random position within circular arena
    {x, y} = random_position_in_circle(state.arena_radius)

    # Prepare food arguments
    food_args = [
      id: food_id,
      x: x,
      y: y,
      radius: 10,
      color: "#00FF00", # Green
      arena_pid: self(),
      arena_radius: state.arena_radius
    ]

    # Start the food process
    {:ok, food_pid} = FoodSupervisor.start_food(state.arena_id, food_id, food_args)

    # Get the initial state
    food_state = FoodServer.get_state(food_pid)

    {food_id, food_pid, food_state}
  end

  defp spawn_initial_ai_blobs(state, count \\ 20) do
    Enum.reduce(1..count, state, fn _, acc_state ->
      # Create a new blob with AI flag
      blob_id = acc_state.next_id

      # Generate random position within circular arena
      {x, y} = random_position_in_circle(acc_state.arena_radius)

      # Prepare blob arguments
      blob_args = [
        id: blob_id,
        x: x,
        y: y,
        radius: 30,
        direction: {0, 0},
        speed: 5,
        color: random_color(),
        arena_pid: self(),
        arena_radius: acc_state.arena_radius,
        is_ai: true
      ]

      # Start the blob process
      {:ok, blob_pid} = BlobSupervisor.start_blob(acc_state.arena_id, blob_id, blob_args)

      %{acc_state |
        blob_processes: Map.put(acc_state.blob_processes, blob_id, blob_pid),
        ai_blobs: [blob_id | acc_state.ai_blobs],
        next_id: acc_state.next_id + 1
      }
    end)
  end

  defp update_game_state(state) do
    # Execute the game update cycle
    updated_state = state
    |> update_ai_directions()
    |> move_blobs()
    |> check_collisions()
    |> shrink_blobs()
    |> respawn_food()
    |> emit_metrics()

    # Return the updated state
    updated_state
  end

  defp update_ai_directions(state) do
    # Get all blob states for AI decision making
    all_blob_states = get_all_blob_states(state)
    all_food_states = get_all_food_states(state)

    # Update AI blob directions based on their surroundings
    Enum.each(state.ai_blobs, fn blob_id ->
      blob_pid = Map.get(state.blob_processes, blob_id)

      if blob_pid do
        # Update AI direction based on surroundings
        BlobServer.update_ai_direction(blob_pid, all_blob_states, all_food_states)
      end
    end)

    state
  end

  # Get states of all blobs for AI decision making
  defp get_all_blob_states(state) do
    Enum.map(state.blob_processes, fn {_id, pid} ->
      BlobServer.get_state(pid)
    end)
  end

  # Get states of all food for AI decision making
  defp get_all_food_states(state) do
    Enum.map(state.food_processes, fn {_id, pid} ->
      FoodServer.get_state(pid)
    end)
  end

  defp calculate_ai_direction(blob, state) do
    # Find nearest bigger blob to avoid
    bigger_blobs = Enum.filter(state.blobs, fn {_id, other_blob} ->
      other_blob.id != blob.id && other_blob.radius > blob.radius
    end)

    # Find nearest smaller blob or food to pursue
    smaller_entities =
      # Smaller blobs
      Enum.filter(state.blobs, fn {_id, other_blob} ->
        other_blob.id != blob.id && other_blob.radius < blob.radius
      end)
      # Food
      |> Enum.concat(Enum.map(state.food, fn {id, food} -> {id, food} end))

    # Calculate avoidance vector (away from bigger blobs)
    avoidance_vector = calculate_avoidance_vector(blob, bigger_blobs)

    # Calculate pursuit vector (toward smaller blobs and food)
    pursuit_vector = calculate_pursuit_vector(blob, smaller_entities)

    # Combine vectors with weights
    {avoid_x, avoid_y} = avoidance_vector
    {pursue_x, pursue_y} = pursuit_vector

    # Prioritize avoidance over pursuit
    avoidance_weight = 1.5
    pursuit_weight = 1.0

    x = avoid_x * avoidance_weight + pursue_x * pursuit_weight
    y = avoid_y * avoidance_weight + pursue_y * pursuit_weight

    # Get current direction
    {current_dx, current_dy} = blob.direction

    # Apply smoothing to reduce jitter
    smoothing_factor = 0.8  # Higher values = more smoothing
    smoothed_x = current_dx * smoothing_factor + x * (1 - smoothing_factor)
    smoothed_y = current_dy * smoothing_factor + y * (1 - smoothing_factor)

    # Normalize the vector
    magnitude = :math.sqrt(smoothed_x * smoothed_x + smoothed_y * smoothed_y)
    if magnitude > 0 do
      {smoothed_x / magnitude, smoothed_y / magnitude}
    else
      # Random direction if no clear vector
      angle = :rand.uniform() * 2 * :math.pi()
      {:math.cos(angle), :math.sin(angle)}
    end
  end

  defp calculate_avoidance_vector(blob, bigger_blobs) do
    # Calculate vector away from bigger blobs
    Enum.reduce(bigger_blobs, {0, 0}, fn {_id, other_blob}, {acc_x, acc_y} ->
      # Vector from other blob to this blob
      dx = blob.x - other_blob.x
      dy = blob.y - other_blob.y

      # Distance between blobs
      distance = :math.sqrt(dx * dx + dy * dy)

      # Skip if too far away
      if distance > 300 do
        {acc_x, acc_y}
      else
        # Weight by inverse square of distance and size difference
        # Use a more gradual falloff to reduce jitter
        weight = (other_blob.radius / blob.radius) / (distance + 50)

        # Normalize direction vector
        if distance > 0 do
          nx = dx / distance
          ny = dy / distance

          # Add weighted vector to accumulator
          {acc_x + nx * weight, acc_y + ny * weight}
        else
          {acc_x, acc_y}
        end
      end
    end)
  end

  defp calculate_pursuit_vector(blob, smaller_entities) do
    # Calculate vector toward smaller blobs and food
    Enum.reduce(smaller_entities, {0, 0}, fn {_id, entity}, {acc_x, acc_y} ->
      # Vector from this blob to other entity
      dx = entity.x - blob.x
      dy = entity.y - blob.y

      # Distance between entities
      distance = :math.sqrt(dx * dx + dy * dy)

      # Skip if too far away
      if distance > 200 do
        {acc_x, acc_y}
      else
        # Weight by inverse of distance and size ratio
        # Use a more gradual falloff to reduce jitter
        weight = (blob.radius / (entity.radius + 1)) / (distance + 30)

        # Normalize direction vector
        if distance > 0 do
          nx = dx / distance
          ny = dy / distance

          # Add weighted vector to accumulator
          {acc_x + nx * weight, acc_y + ny * weight}
        else
          {acc_x, acc_y}
        end
      end
    end)
  end

  defp move_blobs(state) do
    # Update positions of all blobs
    updated_blob_processes = Enum.map(state.blob_processes, fn {blob_id, blob_pid} ->
      # Move the blob
      BlobServer.move(blob_pid, state.arena_radius)
      {blob_id, blob_pid}
    end)
    |> Enum.into(%{})

    %{state | blob_processes: updated_blob_processes}
  end

  defp keep_in_bounds(x, y, radius, arena_radius) do
    # Calculate distance from center
    distance = :math.sqrt(x * x + y * y)

    if distance + radius > arena_radius do
      # Blob is outside arena, move it back to the edge
      ratio = (arena_radius - radius) / distance
      {x * ratio, y * ratio}
    else
      {x, y}
    end
  end

  defp check_collisions(state) do
    # Get current states of all blobs and food
    blob_states = Enum.map(state.blob_processes, fn {id, pid} ->
      {id, BlobServer.get_state(pid)}
    end) |> Enum.into(%{})

    food_states = Enum.map(state.food_processes, fn {id, pid} ->
      {id, FoodServer.get_state(pid)}
    end) |> Enum.into(%{})

    # Check for collisions between blobs
    blob_pairs = for {id1, blob1} <- blob_states,
                     {id2, blob2} <- blob_states,
                     id1 < id2, do: {{id1, blob1}, {id2, blob2}}

    # Process blob-blob collisions
    state_after_blob_collisions = Enum.reduce(blob_pairs, state, fn {{id1, blob1}, {id2, blob2}}, acc_state ->
      # Calculate distance between blob centers
      dx = blob2.x - blob1.x
      dy = blob2.y - blob1.y
      distance = :math.sqrt(dx * dx + dy * dy)

      # Check if blobs are colliding
      if distance < blob1.radius + blob2.radius do
        handle_blob_collision(acc_state, {id1, blob1}, {id2, blob2})
      else
        acc_state
      end
    end)

    # Get updated blob states after blob-blob collisions
    updated_blob_states = Enum.map(state_after_blob_collisions.blob_processes, fn {id, pid} ->
      {id, BlobServer.get_state(pid)}
    end) |> Enum.into(%{})

    # Check for collisions between blobs and food
    blob_food_pairs = for {blob_id, blob} <- updated_blob_states,
                          {food_id, food} <- food_states,
                          do: {{blob_id, blob}, {food_id, food}}

    # Process blob-food collisions
    Enum.reduce(blob_food_pairs, state_after_blob_collisions, fn {{blob_id, blob}, {food_id, food}}, acc_state ->
      # Calculate distance between centers
      dx = food.x - blob.x
      dy = food.y - blob.y
      distance = :math.sqrt(dx * dx + dy * dy)

      # Check if blob and food are colliding
      if distance < blob.radius + food.radius do
        handle_food_collision(acc_state, {blob_id, blob}, {food_id, food})
      else
        acc_state
      end
    end)
  end

  defp handle_blob_collision(state, {id1, blob1}, {id2, blob2}) do
    cond do
      # Blob 1 is bigger, it eats blob 2
      blob1.radius > blob2.radius * 1.1 ->
        eat_blob(state, {id1, blob1}, {id2, blob2})

      # Blob 2 is bigger, it eats blob 1
      blob2.radius > blob1.radius * 1.1 ->
        eat_blob(state, {id2, blob2}, {id1, blob1})

      # Blobs are similar size, they bounce off each other
      true ->
        bounce_blobs(state, {id1, blob1}, {id2, blob2})
    end
  end

  defp eat_blob(state, {predator_id, predator}, {prey_id, prey}) do
    # Get the predator and prey PIDs
    predator_pid = Map.get(state.blob_processes, predator_id)
    prey_pid = Map.get(state.blob_processes, prey_id)

    if predator_pid && prey_pid do
      # Grow the predator by consuming the prey
      BlobServer.consume_blob(predator_pid, prey.radius)

      # Terminate the prey process
      BlobSupervisor.terminate_blob(state.arena_id, prey_pid)

      # Update state
      updated_blob_processes = Map.delete(state.blob_processes, prey_id)

      # Update AI blobs list if needed
      updated_ai_blobs = Enum.reject(state.ai_blobs, fn id -> id == prey_id end)

      # Update players map if needed
      updated_players = Enum.reduce(state.players, %{}, fn {player_id, blob_id}, acc ->
        if blob_id == prey_id do
          acc
        else
          Map.put(acc, player_id, blob_id)
        end
      end)

      # Update arena metadata if a player was eaten
      if Enum.any?(state.players, fn {_player_id, blob_id} -> blob_id == prey_id end) do
        ArenaRegistry.update_arena_metadata(state.arena_id, %{
          player_count: map_size(updated_players)
        })
      end

      # Return updated state
      %{state |
        blob_processes: updated_blob_processes,
        ai_blobs: updated_ai_blobs,
        players: updated_players
      }
    else
      state
    end
  end

  defp bounce_blobs(state, {id1, blob1}, {id2, blob2}) do
    # Get the blob PIDs
    blob_pid1 = Map.get(state.blob_processes, id1)
    blob_pid2 = Map.get(state.blob_processes, id2)

    if blob_pid1 && blob_pid2 do
      # Calculate collision normal
      dx = blob2.x - blob1.x
      dy = blob2.y - blob1.y
      distance = :math.sqrt(dx * dx + dy * dy)

      if distance > 0 do
        # Normalize collision vector
        nx = dx / distance
        ny = dy / distance

        # Calculate dot product of velocity and normal
        {vx1, vy1} = blob1.direction
        {vx2, vy2} = blob2.direction

        dot1 = vx1 * nx + vy1 * ny
        dot2 = vx2 * nx + vy2 * ny

        # Calculate new directions (simple reflection)
        new_dir1 = {vx1 - 2 * dot1 * nx, vy1 - 2 * dot1 * ny}
        new_dir2 = {vx2 - 2 * dot2 * nx, vy2 - 2 * dot2 * ny}

        # Update blob directions
        BlobServer.update_direction(blob_pid1, new_dir1)
        BlobServer.update_direction(blob_pid2, new_dir2)
      end
    end

    # Return state unchanged
    state
  end

  defp handle_food_collision(state, {blob_id, blob}, {food_id, food}) do
    # Get the blob and food PIDs
    blob_pid = Map.get(state.blob_processes, blob_id)
    food_pid = Map.get(state.food_processes, food_id)

    if blob_pid && food_pid do
      # Grow the blob by consuming the food
      BlobServer.consume(blob_pid, food.radius)

      # Terminate the food process
      FoodSupervisor.terminate_food(state.arena_id, food_pid)

      # Update state
      updated_food_processes = Map.delete(state.food_processes, food_id)

      # Return updated state
      %{state | food_processes: updated_food_processes}
    else
      state
    end
  end

  defp shrink_blobs(state) do
    # Gradually shrink all blobs over time
    Enum.each(state.blob_processes, fn {_blob_id, blob_pid} ->
      # Apply shrinking effect
      BlobServer.shrink(blob_pid)
    end)

    # Return state unchanged (blob states are updated in their own processes)
    state
  end

  defp respawn_food(state) do
    # Respawn food if below threshold
    target_food_count = 100
    current_food_count = map_size(state.food_processes)

    if current_food_count < target_food_count do
      # Calculate how many food items to spawn
      spawn_count = target_food_count - current_food_count

      # Spawn new food
      Enum.reduce(1..spawn_count, state, fn _, acc_state ->
        {food_id, food_pid, _food_state} = create_food(acc_state)
        %{acc_state |
          food_processes: Map.put(acc_state.food_processes, food_id, food_pid),
          next_id: acc_state.next_id + 1
        }
      end)
    else
      state
    end
  end

  defp schedule_update(interval) do
    Process.send_after(self(), :tick, interval)
  end

  defp broadcast_state(state) do
    # Broadcast the current state to all connected clients for this arena
    client_state = get_client_state(state)
    PetriDish.PubSub.broadcast_arena_update(state.arena_id, client_state)
  end

  defp get_client_state(state) do
    # Get current states of all blobs and food
    blob_states = Enum.map(state.blob_processes, fn {id, pid} ->
      {id, BlobServer.get_state(pid)}
    end) |> Enum.into(%{})

    food_states = Enum.map(state.food_processes, fn {id, pid} ->
      {id, FoodServer.get_state(pid)}
    end) |> Enum.into(%{})

    # Return a view of the state suitable for clients
    %{
      arena_id: state.arena_id,
      arena_radius: state.arena_radius,
      blobs: blob_states,
      food: food_states,
      # Add analytics data
      analytics: get_analytics_data(state, blob_states),
      # Include these for backward compatibility with tests
      update_interval: state.update_interval,
      next_id: state.next_id
    }
  end

  # Calculate analytics data for the client
  defp get_analytics_data(state, blob_states) do
    %{
      blob_count: map_size(state.blob_processes),
      food_count: map_size(state.food_processes),
      blob_sizes: calculate_blob_sizes(blob_states),
      blob_ages: calculate_blob_ages(blob_states, state.update_interval),
      consumption: calculate_consumption_stats(blob_states)
    }
  end

  # Calculate blob size distribution
  defp calculate_blob_sizes(blobs) do
    Enum.reduce(blobs, %{}, fn {_id, blob}, acc ->
      size_category = trunc(blob.radius / 10) * 10
      Map.update(acc, size_category, 1, &(&1 + 1))
    end)
  end

  # Calculate blob age distribution (in seconds)
  defp calculate_blob_ages(blobs, update_interval) do
    # Convert turns to seconds based on update_interval (in ms)
    seconds_per_turn = update_interval / 1000

    Enum.reduce(blobs, %{}, fn {_id, blob}, acc ->
      age_in_seconds = blob.turns_alive * seconds_per_turn
      age_category = trunc(age_in_seconds / 5) * 5  # Group by 5-second intervals
      Map.update(acc, age_category, 1, &(&1 + 1))
    end)
  end

  # Calculate consumption statistics
  defp calculate_consumption_stats(blobs) do
    Enum.reduce(blobs, %{total_food_eaten: 0, total_blobs_eaten: 0}, fn {_id, blob}, acc ->
      %{
        total_food_eaten: acc.total_food_eaten + blob.food_eaten,
        total_blobs_eaten: acc.total_blobs_eaten + blob.blobs_eaten
      }
    end)
  end

  # Emit metrics for telemetry
  defp emit_metrics(state) do
    # Get blob states for metrics
    blob_states = Enum.map(state.blob_processes, fn {id, pid} ->
      {id, BlobServer.get_state(pid)}
    end) |> Enum.into(%{})

    # Emit blob count metric
    :telemetry.execute(
      [:petri_dish, :arena, :blob_count],
      %{count: map_size(state.blob_processes)},
      %{arena_id: state.arena_id}
    )

    # Emit food count metric
    :telemetry.execute(
      [:petri_dish, :arena, :food_count],
      %{count: map_size(state.food_processes)},
      %{arena_id: state.arena_id}
    )

    # Emit consumption metrics
    consumption = calculate_consumption_stats(blob_states)
    :telemetry.execute(
      [:petri_dish, :arena, :consumption],
      %{
        food_eaten: consumption.total_food_eaten,
        blobs_eaten: consumption.total_blobs_eaten
      },
      %{arena_id: state.arena_id}
    )

    # Return the state unchanged
    state
  end

  # Generate a random position within a circular arena
  defp random_position_in_circle(radius) do
    # Use rejection sampling to get uniform distribution in circle
    # Generate random angle and distance
    angle = :rand.uniform() * 2 * :math.pi()
    # Use sqrt for uniform distribution (otherwise points cluster at center)
    distance = :math.sqrt(:rand.uniform()) * radius

    x = distance * :math.cos(angle)
    y = distance * :math.sin(angle)

    {x, y}
  end

  defp random_color do
    # Generate a random color
    r = :rand.uniform(200) + 55
    g = :rand.uniform(200) + 55
    b = :rand.uniform(200) + 55

    # Convert to hex
    "##{Integer.to_string(r, 16)}#{Integer.to_string(g, 16)}#{Integer.to_string(b, 16)}"
  end
end
