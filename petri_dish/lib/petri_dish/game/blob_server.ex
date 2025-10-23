defmodule PetriDish.Game.BlobServer do
  @moduledoc """
  GenServer representing an individual blob in the Petri Dish game.
  Each blob is a separate process, allowing for distributed operation.
  """
  use GenServer
  alias PetriDish.Game.Camera

  # Client API

  @doc """
  Starts a new blob process.

  ## Options

  * `:id` - The blob's unique identifier
  * `:x` - Initial x position (random if not provided)
  * `:y` - Initial y position (random if not provided)
  * `:radius` - Initial radius (defaults to 30)
  * `:direction` - Initial direction vector (defaults to {0, 0})
  * `:speed` - Movement speed (defaults to 5)
  * `:color` - Blob color (random if not provided)
  * `:arena_pid` - PID of the parent arena
  * `:arena_radius` - Radius of the arena (for boundary calculations)
  * `:is_ai` - Whether this is an AI-controlled blob
  """
  def start_link(args) do
    GenServer.start_link(__MODULE__, args)
  end

  @doc """
  Updates the blob's direction.
  """
  def update_direction(pid, direction) do
    GenServer.cast(pid, {:update_direction, direction})
  end

  @doc """
  Updates the blob's state with the given attributes.
  Used primarily for testing.
  """
  def update_state(pid, attrs) do
    GenServer.call(pid, {:update_state, attrs})
  end

  @doc """
  Gets the current state of the blob.
  """
  def get_state(pid) do
    GenServer.call(pid, :get_state)
  end

  @doc """
  Processes a movement tick for the blob.
  Returns the updated blob state.
  """
  def move(pid, arena_radius) do
    GenServer.call(pid, {:move, arena_radius})
  end

  @doc """
  Grows the blob by consuming another entity (blob or food).
  """
  def consume(pid, entity_radius) do
    GenServer.call(pid, {:consume, entity_radius, :food})
  end

  @doc """
  Grows the blob by consuming another blob.
  """
  def consume_blob(pid, entity_radius) do
    GenServer.call(pid, {:consume, entity_radius, :blob})
  end

  @doc """
  Applies the shrinking effect that happens over time.
  """
  def shrink(pid) do
    GenServer.call(pid, :shrink)
  end

  @doc """
  Updates the AI blob's direction based on surroundings.
  """
  def update_ai_direction(pid, nearby_blobs, nearby_food) do
    GenServer.cast(pid, {:update_ai_direction, nearby_blobs, nearby_food})
  end

  # Server Callbacks

  @impl true
  def init(args) do
    arena_radius = Keyword.get(args, :arena_radius, 2000)

    # Initialize blob state
    blob = %{
      id: Keyword.get(args, :id),
      x: Keyword.get(args, :x) || :rand.uniform(arena_radius * 2) - arena_radius,
      y: Keyword.get(args, :y) || :rand.uniform(arena_radius * 2) - arena_radius,
      radius: Keyword.get(args, :radius, 30),
      direction: Keyword.get(args, :direction, {0, 0}),
      speed: Keyword.get(args, :speed, 5),
      color: Keyword.get(args, :color) || random_color(),
      turns_alive: 0,
      food_eaten: 0,
      blobs_eaten: 0,
      arena_pid: Keyword.get(args, :arena_pid),
      is_ai: Keyword.get(args, :is_ai, false)
    }

    {:ok, blob}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call({:update_state, attrs}, _from, state) do
    # Update the state with the given attributes
    updated_state = Map.merge(state, attrs)
    {:reply, :ok, updated_state}
  end

  @impl true
  def handle_cast({:update_ai_direction, nearby_blobs, nearby_food}, blob) do
    if blob.is_ai do
      # Calculate avoidance vector (away from bigger blobs)
      avoidance_vector = calculate_avoidance_vector(blob, nearby_blobs)

      # Calculate pursuit vector (toward smaller blobs and food)
      pursuit_vector = calculate_pursuit_vector(blob, nearby_blobs, nearby_food)

      # Combine vectors with weights
      {avoid_x, avoid_y} = avoidance_vector
      {pursue_x, pursue_y} = pursuit_vector

      # Prioritize avoidance over pursuit
      avoidance_weight = 2.0
      pursuit_weight = 1.0

      x = avoid_x * avoidance_weight + pursue_x * pursuit_weight
      y = avoid_y * avoidance_weight + pursue_y * pursuit_weight

      # Get current direction
      {current_dx, current_dy} = blob.direction

      # Apply lighter smoothing to allow more responsive movement
      smoothing_factor = 0.3  # Lower values = more responsive
      smoothed_x = current_dx * smoothing_factor + x * (1 - smoothing_factor)
      smoothed_y = current_dy * smoothing_factor + y * (1 - smoothing_factor)

      # Normalize the vector
      magnitude = :math.sqrt(smoothed_x * smoothed_x + smoothed_y * smoothed_y)
      new_direction = if magnitude > 0.01 do
        {smoothed_x / magnitude, smoothed_y / magnitude}
      else
        # Keep current direction if magnitude is too small to avoid jitter
        blob.direction
      end

      {:noreply, %{blob | direction: new_direction}}
    else
      # Not an AI blob, ignore direction update
      {:noreply, blob}
    end
  end

  @impl true
  def handle_cast({:update_direction, direction}, blob) do
    # Update the blob's direction
    {:noreply, %{blob | direction: direction}}
  end

  @impl true
  def handle_call({:move, arena_radius}, _from, blob) do
    # Calculate new position based on direction and speed
    {dx, dy} = blob.direction
    adjusted_speed = Camera.calculate_speed(blob.speed, blob.radius)

    new_x = blob.x + dx * adjusted_speed
    new_y = blob.y + dy * adjusted_speed

    # Keep blob within arena bounds
    {bounded_x, bounded_y} = keep_in_bounds(new_x, new_y, blob.radius, arena_radius)

    # Update blob with new position and increment turns alive
    updated_blob = %{blob |
      x: bounded_x,
      y: bounded_y,
      turns_alive: blob.turns_alive + 1
    }

    {:reply, updated_blob, updated_blob}
  end

  @impl true
  def handle_call({:consume, entity_radius, entity_type}, _from, blob) do
    # Calculate new radius based on combined area
    blob_area = :math.pi() * blob.radius * blob.radius
    entity_area = :math.pi() * entity_radius * entity_radius
    new_area = blob_area + entity_area
    new_radius = :math.sqrt(new_area / :math.pi())

    # Update counters based on what was consumed
    updated_blob = case entity_type do
      :food -> %{blob | radius: new_radius, food_eaten: blob.food_eaten + 1}
      :blob -> %{blob | radius: new_radius, blobs_eaten: blob.blobs_eaten + 1}
    end

    {:reply, updated_blob, updated_blob}
  end

  @impl true
  def handle_call(:shrink, _from, blob) do
    # Calculate shrink rate based on size (bigger blobs shrink faster)
    shrink_rate = 0.01 * (blob.radius / 30)

    # Ensure blob doesn't shrink below minimum size
    new_radius = max(15, blob.radius - shrink_rate)

    # Update blob
    updated_blob = %{blob | radius: new_radius}

    {:reply, updated_blob, updated_blob}
  end

  # Private helper functions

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

  defp calculate_avoidance_vector(blob, bigger_blobs) do
    # Calculate vector away from bigger blobs
    Enum.reduce(bigger_blobs, {0, 0}, fn other_blob, {acc_x, acc_y} ->
      # Skip if this is the same blob or if other blob is smaller
      if other_blob.id == blob.id || other_blob.radius <= blob.radius do
        {acc_x, acc_y}
      else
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
      end
    end)
  end

  defp calculate_pursuit_vector(blob, smaller_blobs, food) do
    # Combine smaller blobs and food into one list of entities to pursue
    smaller_entities = Enum.filter(smaller_blobs, fn other_blob ->
      other_blob.id != blob.id && other_blob.radius < blob.radius
    end) ++ food

    # Calculate vector toward smaller blobs and food
    Enum.reduce(smaller_entities, {0, 0}, fn entity, {acc_x, acc_y} ->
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

  defp random_color do
    # Generate a random color
    r = :rand.uniform(200) + 55
    g = :rand.uniform(200) + 55
    b = :rand.uniform(200) + 55

    # Convert to hex
    "##{Integer.to_string(r, 16)}#{Integer.to_string(g, 16)}#{Integer.to_string(b, 16)}"
  end
end
