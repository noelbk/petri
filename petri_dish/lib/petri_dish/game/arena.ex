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

  # Constants for angular coordinate system
  @degrees_to_radians :math.pi / 180
  @radians_to_degrees 180 / :math.pi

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
    # Create a new blob with random position in angular coordinates
    blob_id = state.next_id
    blob = %{
      id: blob_id,
      latitude: :rand.uniform(180) - 90,  # Random latitude between -90 and 90 degrees
      longitude: :rand.uniform(360) - 180, # Random longitude between -180 and 180 degrees
      size: 30,                           # Visual size and collision radius
      direction: {0, 0},                  # Direction as {d_lat, d_lon} in degrees
      speed: 0.8,                         # Movement speed (0.8 degrees per second)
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
    # Create a new food blob with random position in angular coordinates
    food_id = state.next_id
    food = %{
      id: food_id,
      latitude: :rand.uniform(180) - 90,  # Random latitude between -90 and 90 degrees
      longitude: :rand.uniform(360) - 180, # Random longitude between -180 and 180 degrees
      size: 10,                           # Visual size and collision radius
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
      other_blob.id != blob.id && other_blob.size > blob.size
    end)

    # Find nearest smaller blob or food to pursue
    smaller_entities =
      # Smaller blobs
      Enum.filter(state.blobs, fn {_id, other_blob} ->
        other_blob.id != blob.id && other_blob.size < blob.size
      end)
      # Food
      |> Enum.concat(Enum.map(state.food, fn {id, food} -> {id, food} end))

    # Calculate avoidance vector (away from bigger blobs)
    avoidance_vector = calculate_avoidance_vector(blob, bigger_blobs)

    # Calculate pursuit vector (toward smaller blobs and food)
    pursuit_vector = calculate_pursuit_vector(blob, smaller_entities)

    # Combine vectors with weights
    {avoid_lat, avoid_lon} = avoidance_vector
    {pursue_lat, pursue_lon} = pursuit_vector

    # Prioritize avoidance over pursuit
    avoidance_weight = 1.5
    pursuit_weight = 1.0

    d_lat = avoid_lat * avoidance_weight + pursue_lat * pursuit_weight
    d_lon = avoid_lon * avoidance_weight + pursue_lon * pursuit_weight

    # Get current direction
    {current_d_lat, current_d_lon} = blob.direction

    # Apply smoothing to reduce jitter
    smoothing_factor = 0.8  # Higher values = more smoothing
    smoothed_lat = current_d_lat * smoothing_factor + d_lat * (1 - smoothing_factor)
    smoothed_lon = current_d_lon * smoothing_factor + d_lon * (1 - smoothing_factor)

    # Normalize the vector
    magnitude = :math.sqrt(smoothed_lat * smoothed_lat + smoothed_lon * smoothed_lon)
    if magnitude > 0 do
      {smoothed_lat / magnitude, smoothed_lon / magnitude}
    else
      # Random direction if no clear vector
      angle = :rand.uniform() * 360  # Random angle in degrees
      {
        :math.sin(deg_to_rad(angle)),  # Change in latitude
        :math.cos(deg_to_rad(angle))   # Change in longitude
      }
    end
  end

  defp calculate_avoidance_vector(blob, bigger_blobs) do
    # Calculate vector away from bigger blobs in angular coordinates
    Enum.reduce(bigger_blobs, {0, 0}, fn {_id, other_blob}, {acc_lat, acc_lon} ->
      # Calculate angular displacement
      d_lat = blob.latitude - other_blob.latitude
      d_lon = blob.longitude - other_blob.longitude

      # Handle longitude wrap-around
      d_lon = cond do
        d_lon > 180 -> d_lon - 360
        d_lon < -180 -> d_lon + 360
        true -> d_lon
      end

      # Calculate great-circle distance
      distance = great_circle_distance(blob.latitude, blob.longitude,
                                      other_blob.latitude, other_blob.longitude)

      # Skip if too far away
      if distance > 300 do
        {acc_lat, acc_lon}
      else
        # Weight by inverse square of distance and size difference
        # Use a more gradual falloff to reduce jitter
        weight = (other_blob.size / blob.size) / (distance + 50)

        # Normalize direction vector
        magnitude = :math.sqrt(d_lat * d_lat + d_lon * d_lon)
        if magnitude > 0 do
          norm_d_lat = d_lat / magnitude
          norm_d_lon = d_lon / magnitude

          # Add weighted vector to accumulator
          {acc_lat + norm_d_lat * weight, acc_lon + norm_d_lon * weight}
        else
          {acc_lat, acc_lon}
        end
      end
    end)
  end

  defp calculate_pursuit_vector(blob, smaller_entities) do
    # Calculate vector toward smaller blobs and food in angular coordinates
    Enum.reduce(smaller_entities, {0, 0}, fn {_id, entity}, {acc_lat, acc_lon} ->
      # Calculate angular displacement
      d_lat = entity.latitude - blob.latitude
      d_lon = entity.longitude - blob.longitude

      # Handle longitude wrap-around
      d_lon = cond do
        d_lon > 180 -> d_lon - 360
        d_lon < -180 -> d_lon + 360
        true -> d_lon
      end

      # Calculate great-circle distance
      distance = great_circle_distance(blob.latitude, blob.longitude,
                                      entity.latitude, entity.longitude)

      # Skip if too far away
      if distance > 200 do
        {acc_lat, acc_lon}
      else
        # Weight by inverse of distance and size ratio
        # Use a more gradual falloff to reduce jitter
        entity_size = Map.get(entity, :size, 10)  # Default to 10 for food
        weight = (blob.size / (entity_size + 1)) / (distance + 30)

        # Normalize direction vector
        magnitude = :math.sqrt(d_lat * d_lat + d_lon * d_lon)
        if magnitude > 0 do
          norm_d_lat = d_lat / magnitude
          norm_d_lon = d_lon / magnitude

          # Add weighted vector to accumulator
          {acc_lat + norm_d_lat * weight, acc_lon + norm_d_lon * weight}
        else
          {acc_lat, acc_lon}
        end
      end
    end)
  end

  defp move_blobs(state) do
    # Update positions of all blobs based on their angular direction and speed
    updated_blobs = Enum.map(state.blobs, fn {blob_id, blob} ->
      {d_lat, d_lon} = blob.direction

      # Calculate speed based on blob size (bigger = slower)
      adjusted_speed = Camera.calculate_speed(blob.speed, blob.size)

      # Check if we're near a pole (latitude close to +/- 90 degrees)
      # If so, we need to adjust the movement to prevent stopping
      near_pole = abs(blob.latitude) > 85

      # Update position in angular coordinates
      new_latitude = blob.latitude + d_lat * adjusted_speed
      new_longitude = if near_pole do
        # Near poles, longitude changes more rapidly as we move
        # This prevents blobs from getting stuck at poles
        blob.longitude + d_lon * adjusted_speed * (1 + (90 - abs(blob.latitude)) / 5)
      else
        blob.longitude + d_lon * adjusted_speed
      end

      # Handle wrap-around for longitude and clamp latitude
      new_longitude = normalize_longitude(new_longitude)
      new_latitude = clamp_latitude(new_latitude)

      # Update blob
      updated_blob = %{blob | latitude: new_latitude, longitude: new_longitude}
      {blob_id, updated_blob}
    end)
    |> Enum.into(%{})

    %{state | blobs: updated_blobs}
  end

  # Normalize longitude to range [-180, 180]
  defp normalize_longitude(lon) do
    cond do
      lon > 180 -> lon - 360
      lon < -180 -> lon + 360
      true -> lon
    end
  end

  # Clamp latitude to avoid poles (-90° to 90°)
  defp clamp_latitude(lat) do
    epsilon = 0.5  # Small buffer to avoid exactly at poles (in degrees)
    cond do
      lat > 90 - epsilon -> 90 - epsilon
      lat < -90 + epsilon -> -90 + epsilon
      true -> lat
    end
  end

  # Convert degrees to radians (for Math functions that require radians)
  defp deg_to_rad(degrees) do
    degrees * @degrees_to_radians
  end

  # Convert radians to degrees
  defp rad_to_deg(radians) do
    radians * @radians_to_degrees
  end

  defp check_collisions(state) do
    # Check for collisions between blobs
    blob_pairs = for {id1, blob1} <- state.blobs,
                     {id2, blob2} <- state.blobs,
                     id1 < id2, do: {{id1, blob1}, {id2, blob2}}

    # Process blob-blob collisions
    state_after_blob_collisions = Enum.reduce(blob_pairs, state, fn {{id1, blob1}, {id2, blob2}}, acc_state ->
      # Calculate great-circle distance between blobs
      distance = great_circle_distance(blob1.latitude, blob1.longitude, blob2.latitude, blob2.longitude)

      # Check if blobs are colliding
      if distance < blob1.size + blob2.size do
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
      # Calculate great-circle distance between blob and food
      distance = great_circle_distance(blob.latitude, blob.longitude, food.latitude, food.longitude)

      # Check if blob and food are colliding
      if distance < blob.size + food.size do
        handle_food_collision(acc_state, {blob_id, blob}, {food_id, food})
      else
        acc_state
      end
    end)
  end

  # Calculate great-circle distance between two points on the sphere
  defp great_circle_distance(lat1, lon1, lat2, lon2) do
    # Convert to radians for the formula
    lat1_rad = deg_to_rad(lat1)
    lon1_rad = deg_to_rad(lon1)
    lat2_rad = deg_to_rad(lat2)
    lon2_rad = deg_to_rad(lon2)

    # Haversine formula for distance on a sphere
    dlat = lat2_rad - lat1_rad
    dlon = lon2_rad - lon1_rad

    a = :math.sin(dlat/2) * :math.sin(dlat/2) +
        :math.cos(lat1_rad) * :math.cos(lat2_rad) *
        :math.sin(dlon/2) * :math.sin(dlon/2)

    c = 2 * :math.atan2(:math.sqrt(a), :math.sqrt(1-a))

    # Distance on a sphere with our arena radius
    @arena_radius * c
  end

  defp handle_blob_collision(state, {id1, blob1}, {id2, blob2}) do
    cond do
      # Blob 1 is bigger, it eats blob 2
      blob1.size > blob2.size * 1.1 ->
        eat_blob(state, {id1, blob1}, {id2, blob2})

      # Blob 2 is bigger, it eats blob 1
      blob2.size > blob1.size * 1.1 ->
        eat_blob(state, {id2, blob2}, {id1, blob1})

      # Blobs are similar size, they bounce off each other
      true ->
        bounce_blobs(state, {id1, blob1}, {id2, blob2})
    end
  end

  defp eat_blob(state, {predator_id, predator}, {prey_id, prey}) do
    # Calculate new size based on combined area
    predator_area = :math.pi() * predator.size * predator.size
    prey_area = :math.pi() * prey.size * prey.size
    new_area = predator_area + prey_area
    new_size = :math.sqrt(new_area / :math.pi())

    # Update predator blob with new size and increment blobs_eaten counter
    updated_predator = %{predator |
      size: new_size,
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
    # Calculate the angular displacement vector
    d_lat = blob2.latitude - blob1.latitude
    d_lon = blob2.longitude - blob1.longitude

    # Handle longitude wrap-around
    d_lon = cond do
      d_lon > 180 -> d_lon - 360
      d_lon < -180 -> d_lon + 360
      true -> d_lon
    end

    # Normalize the angular displacement
    magnitude = :math.sqrt(d_lat * d_lat + d_lon * d_lon)

    if magnitude > 0 do
      # Normalize to unit vector
      norm_d_lat = d_lat / magnitude
      norm_d_lon = d_lon / magnitude

      # Get current directions
      {v1_lat, v1_lon} = blob1.direction
      {v2_lat, v2_lon} = blob2.direction

      # Calculate dot products
      dot1 = v1_lat * norm_d_lat + v1_lon * norm_d_lon
      dot2 = v2_lat * norm_d_lat + v2_lon * norm_d_lon

      # Calculate new directions (angular reflection)
      new_dir1 = {v1_lat - 2 * dot1 * norm_d_lat, v1_lon - 2 * dot1 * norm_d_lon}
      new_dir2 = {v2_lat - 2 * dot2 * norm_d_lat, v2_lon - 2 * dot2 * norm_d_lon}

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
    # Calculate new size based on combined area
    blob_area = :math.pi() * blob.size * blob.size
    food_area = :math.pi() * food.size * food.size
    new_area = blob_area + food_area
    new_size = :math.sqrt(new_area / :math.pi())

    # Update blob and increment food_eaten counter
    updated_blob = %{blob |
      size: new_size,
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
      shrink_rate = 0.01 * (blob.size / 30)

      # Ensure blob doesn't shrink below minimum size
      new_size = max(15, blob.size - shrink_rate)

      # Update blob
      updated_blob = %{blob | size: new_size}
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
      size_category = trunc(blob.size / 10) * 10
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
