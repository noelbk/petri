defmodule PetriDish.Game.Arena do
  @moduledoc """
  Arena GenServer that manages the game state for a single petri dish.
  Handles blob movement, collisions, and game loop.

  The arena uses a turn-based mechanic:
  - Players can update their direction at any time
  - Actual movement and collision processing happens only during update ticks
  - Each update tick processes movement for all blobs, then checks for collisions

  Configuration options:
  - update_interval: Time in milliseconds between automatic updates. Default: 50ms.
                    A value of 0 means manual-only mode where updates only occur
                    when update_tick/1 is explicitly called.
  """
  use GenServer
  alias PetriDish.Game.Camera

  # Arena configuration
  @arena_radius 2000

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

  # Server Callbacks

  @impl true
  def init(opts) do
    # Get configuration options
    update_interval = Keyword.get(opts, :update_interval, 50)

    # Initialize arena state
    state = %{
      arena_radius: @arena_radius,
      blobs: %{},  # Map of blob_id => blob_state
      food: %{},   # Map of food_id => food_state
      players: %{}, # Map of player_id => blob_id
      ai_blobs: [], # List of AI-controlled blob IDs
      next_id: 1,   # Next available ID for blobs and food
      update_interval: update_interval  # Store the update interval in state
    }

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
    # Create a new blob for the player
    {blob_id, blob} = create_blob(state)

    # Update state
    state = %{state |
      blobs: Map.put(state.blobs, blob_id, blob),
      players: Map.put(state.players, player_id, blob_id),
      next_id: state.next_id + 1
    }

    {:reply, {blob_id, blob}, state}
  end

  @impl true
  def handle_call({:remove_player, player_id}, _from, state) do
    # Get the player's blob ID
    blob_id = Map.get(state.players, player_id)

    # Update state
    state = %{state |
      blobs: Map.delete(state.blobs, blob_id),
      players: Map.delete(state.players, player_id)
    }

    {:reply, :ok, state}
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
  def handle_cast({:update_player_direction, player_id, direction}, state) do
    # Get the player's blob ID
    blob_id = Map.get(state.players, player_id)

    # Update the blob's direction
    if blob_id do
      blob = Map.get(state.blobs, blob_id)
      updated_blob = %{blob | direction: direction}
      state = %{state | blobs: Map.put(state.blobs, blob_id, updated_blob)}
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
    blob = %{
      id: blob_id,
      x: :rand.uniform(state.arena_radius * 2) - state.arena_radius,
      y: :rand.uniform(state.arena_radius * 2) - state.arena_radius,
      radius: 30,
      direction: {0, 0},
      speed: 5,
      color: random_color(),
      # Add tracking for analytics
      turns_alive: 0,
      food_eaten: 0,
      blobs_eaten: 0
    }
    {blob_id, blob}
  end

  defp spawn_initial_food(state, count \\ 100) do
    Enum.reduce(1..count, state, fn _, acc_state ->
      {food_id, food} = create_food(acc_state)
      %{acc_state |
        food: Map.put(acc_state.food, food_id, food),
        next_id: acc_state.next_id + 1
      }
    end)
  end

  defp create_food(state) do
    # Create a new food blob with random position
    food_id = state.next_id
    food = %{
      id: food_id,
      x: :rand.uniform(state.arena_radius * 2) - state.arena_radius,
      y: :rand.uniform(state.arena_radius * 2) - state.arena_radius,
      radius: 10,
      color: "#00FF00" # Green
    }
    {food_id, food}
  end

  defp spawn_initial_ai_blobs(state, count \\ 20) do
    Enum.reduce(1..count, state, fn _, acc_state ->
      {blob_id, blob} = create_blob(acc_state)
      %{acc_state |
        blobs: Map.put(acc_state.blobs, blob_id, blob),
        ai_blobs: [blob_id | acc_state.ai_blobs],
        next_id: acc_state.next_id + 1
      }
    end)
  end

  defp update_game_state(state) do
    # Increment turn counter for all blobs
    state_with_incremented_turns = increment_blob_turns(state)

    # Execute the game update cycle
    updated_state = state_with_incremented_turns
    |> update_ai_directions()
    |> move_blobs()
    |> check_collisions()
    |> shrink_blobs()
    |> respawn_food()
    |> emit_metrics()

    # Return the updated state
    updated_state
  end

  # Increment the turns_alive counter for all blobs
  defp increment_blob_turns(state) do
    updated_blobs = Enum.map(state.blobs, fn {blob_id, blob} ->
      updated_blob = Map.update(blob, :turns_alive, 0, &(&1 + 1))
      {blob_id, updated_blob}
    end)
    |> Enum.into(%{})

    %{state | blobs: updated_blobs}
  end

  defp update_ai_directions(state) do
    # Update AI blob directions based on their surroundings
    ai_blobs = Enum.reduce(state.ai_blobs, %{}, fn blob_id, acc ->
      blob = Map.get(state.blobs, blob_id)

      if blob do
        # Calculate new direction based on AI logic
        direction = calculate_ai_direction(blob, state)
        updated_blob = %{blob | direction: direction}
        Map.put(acc, blob_id, updated_blob)
      else
        acc
      end
    end)

    # Merge updated AI blobs into state
    %{state | blobs: Map.merge(state.blobs, ai_blobs)}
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
    # Update positions of all blobs based on their direction and speed
    updated_blobs = Enum.map(state.blobs, fn {blob_id, blob} ->
      {dx, dy} = blob.direction

      # Calculate speed based on blob size (bigger = slower)
      adjusted_speed = Camera.calculate_speed(blob.speed, blob.radius)

      # Update position
      new_x = blob.x + dx * adjusted_speed
      new_y = blob.y + dy * adjusted_speed

      # Keep blob within arena bounds
      {bounded_x, bounded_y} = keep_in_bounds(new_x, new_y, blob.radius, state.arena_radius)

      # Update blob
      updated_blob = %{blob | x: bounded_x, y: bounded_y}
      {blob_id, updated_blob}
    end)
    |> Enum.into(%{})

    %{state | blobs: updated_blobs}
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
    # Check for collisions between blobs
    blob_pairs = for {id1, blob1} <- state.blobs,
                     {id2, blob2} <- state.blobs,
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

    # Check for collisions between blobs and food
    blob_food_pairs = for {blob_id, blob} <- state_after_blob_collisions.blobs,
                          {food_id, food} <- state_after_blob_collisions.food,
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
    # Calculate new radius based on combined area
    predator_area = :math.pi() * predator.radius * predator.radius
    prey_area = :math.pi() * prey.radius * prey.radius
    new_area = predator_area + prey_area
    new_radius = :math.sqrt(new_area / :math.pi())

    # Update predator blob with new radius and increment blobs_eaten counter
    updated_predator = %{predator |
      radius: new_radius,
      blobs_eaten: predator.blobs_eaten + 1
    }

    # Remove prey blob
    updated_blobs = state.blobs
                    |> Map.put(predator_id, updated_predator)
                    |> Map.delete(prey_id)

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

    %{state |
      blobs: updated_blobs,
      ai_blobs: updated_ai_blobs,
      players: updated_players
    }
  end

  defp bounce_blobs(state, {id1, blob1}, {id2, blob2}) do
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

      # Update blobs
      updated_blob1 = %{blob1 | direction: new_dir1}
      updated_blob2 = %{blob2 | direction: new_dir2}

      updated_blobs = state.blobs
                      |> Map.put(id1, updated_blob1)
                      |> Map.put(id2, updated_blob2)

      %{state | blobs: updated_blobs}
    else
      # Avoid division by zero
      state
    end
  end

  defp handle_food_collision(state, {blob_id, blob}, {food_id, food}) do
    # Calculate new radius based on combined area
    blob_area = :math.pi() * blob.radius * blob.radius
    food_area = :math.pi() * food.radius * food.radius
    new_area = blob_area + food_area
    new_radius = :math.sqrt(new_area / :math.pi())

    # Update blob and increment food_eaten counter
    updated_blob = %{blob |
      radius: new_radius,
      food_eaten: blob.food_eaten + 1
    }
    updated_blobs = Map.put(state.blobs, blob_id, updated_blob)

    # Remove food
    updated_food = Map.delete(state.food, food_id)

    %{state | blobs: updated_blobs, food: updated_food}
  end

  defp shrink_blobs(state) do
    # Gradually shrink all blobs over time
    updated_blobs = Enum.map(state.blobs, fn {blob_id, blob} ->
      # Calculate shrink rate based on size (bigger blobs shrink faster)
      shrink_rate = 0.01 * (blob.radius / 30)

      # Ensure blob doesn't shrink below minimum size
      new_radius = max(15, blob.radius - shrink_rate)

      # Update blob
      updated_blob = %{blob | radius: new_radius}
      {blob_id, updated_blob}
    end)
    |> Enum.into(%{})

    %{state | blobs: updated_blobs}
  end

  defp respawn_food(state) do
    # Respawn food if below threshold
    target_food_count = 100
    current_food_count = map_size(state.food)

    if current_food_count < target_food_count do
      # Calculate how many food items to spawn
      spawn_count = target_food_count - current_food_count

      # Spawn new food
      Enum.reduce(1..spawn_count, state, fn _, acc_state ->
        {food_id, food} = create_food(acc_state)
        %{acc_state |
          food: Map.put(acc_state.food, food_id, food),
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
    # Broadcast the current state to all connected clients
    # This will be implemented with Phoenix PubSub
    PetriDish.PubSub.broadcast("arena", {:arena_update, get_client_state(state)})
  end

  defp get_client_state(state) do
    # Return a view of the state suitable for clients
    %{
      arena_radius: state.arena_radius,
      blobs: state.blobs,
      food: state.food,
      # Add analytics data
      analytics: get_analytics_data(state)
    }
  end

  # Calculate analytics data for the client
  defp get_analytics_data(state) do
    %{
      blob_count: map_size(state.blobs),
      food_count: map_size(state.food),
      blob_sizes: calculate_blob_sizes(state.blobs),
      blob_ages: calculate_blob_ages(state.blobs, state.update_interval),
      consumption: calculate_consumption_stats(state.blobs)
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
    # Emit blob count metric
    :telemetry.execute(
      [:petri_dish, :arena, :blob_count],
      %{count: map_size(state.blobs)},
      %{arena_id: self()}
    )

    # Emit food count metric
    :telemetry.execute(
      [:petri_dish, :arena, :food_count],
      %{count: map_size(state.food)},
      %{arena_id: self()}
    )

    # Emit consumption metrics
    consumption = calculate_consumption_stats(state.blobs)
    :telemetry.execute(
      [:petri_dish, :arena, :consumption],
      %{
        food_eaten: consumption.total_food_eaten,
        blobs_eaten: consumption.total_blobs_eaten
      },
      %{arena_id: self()}
    )

    # Return the state unchanged
    state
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
