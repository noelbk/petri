defmodule PetriDish.Game.ArenaTest do
  use ExUnit.Case, async: true
  alias PetriDish.Game.Arena

  setup do
    # Start a test Arena with a unique name and manual-only mode (update_interval: 0)
    arena_name = :"Arena#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = Arena.start_link(name: arena_name, update_interval: 0)
    %{arena: arena_name, pid: pid}
  end

  test "arena initialization", %{arena: arena} do
    state = Arena.get_state(arena)

    # Check that the arena has the expected structure
    assert is_map(state)
    assert is_map(state.blobs)
    assert is_map(state.food)
    assert state.arena_radius > 0

    # Check that food and AI blobs were spawned
    assert map_size(state.food) > 0
    assert map_size(state.blobs) > 0
  end

  test "adding and removing a player", %{arena: arena} do
    # Add a player
    player_id = "test_player"
    {blob_id, _blob} = Arena.add_player(arena, player_id)

    # Check that the player was added
    state = Arena.get_state(arena)
    assert Map.has_key?(state.blobs, blob_id)
    assert state.blobs[blob_id].id == blob_id

    # Remove the player
    :ok = Arena.remove_player(arena, player_id)

    # Check that the player was removed
    state = Arena.get_state(arena)
    refute Map.has_key?(state.blobs, blob_id)
  end

  test "updating player direction", %{arena: arena} do
    # Add a player
    player_id = "test_player"
    {blob_id, _blob} = Arena.add_player(arena, player_id)

    # Initial direction should be {0, 0}
    state = Arena.get_state(arena)
    assert state.blobs[blob_id].direction == {0, 0}

    # Update direction
    new_direction = {0.5, -0.5}
    Arena.update_player_direction(arena, player_id, new_direction)

    # Check that the direction was updated immediately (no tick needed)
    state = Arena.get_state(arena)
    assert state.blobs[blob_id].direction == new_direction
  end

  test "direction updates are immediate but movement only happens during ticks", %{arena: arena} do
    # Add a player
    player_id = "test_player"
    {blob_id, _blob} = Arena.add_player(arena, player_id)

    # Force the blob to a specific position and direction
    :sys.replace_state(arena, fn state ->
      blob = Map.get(state.blobs, blob_id)
      # Place the blob at the center and set a specific speed
      updated_blob = %{blob |
        x: 0,
        y: 0,
        direction: {0, 0},
        speed: 10  # Ensure speed is high enough to see movement
      }
      %{state | blobs: Map.put(state.blobs, blob_id, updated_blob)}
    end)

    # Get the initial position
    state = Arena.get_state(arena)
    initial_x = state.blobs[blob_id].x
    initial_y = state.blobs[blob_id].y

    # Set a direction - explicitly move right
    direction = {1.0, 0.0}
    Arena.update_player_direction(arena, player_id, direction)

    # Verify direction was updated but position hasn't changed
    state = Arena.get_state(arena)
    assert state.blobs[blob_id].direction == direction
    assert state.blobs[blob_id].x == initial_x
    assert state.blobs[blob_id].y == initial_y

    # Trigger an update tick manually
    Arena.update_tick(arena)

    # Check that the blob moved after the update tick
    state = Arena.get_state(arena)
    assert state.blobs[blob_id].x > initial_x, "Blob should have moved right"
    assert state.blobs[blob_id].y == initial_y, "Blob should not have moved vertically"
  end

  test "blob movement with multiple ticks", %{arena: arena} do
    # Add a player
    player_id = "test_player"
    {blob_id, _blob} = Arena.add_player(arena, player_id)

    # Set a direction
    direction = {1, 0}  # Move right
    Arena.update_player_direction(arena, player_id, direction)

    # Get the initial position
    state = Arena.get_state(arena)
    initial_x = state.blobs[blob_id].x

    # Trigger multiple update ticks
    Arena.update_tick(arena)
    Arena.update_tick(arena)
    Arena.update_tick(arena)

    # Check that the blob moved further with multiple ticks
    state = Arena.get_state(arena)
    assert state.blobs[blob_id].x > initial_x + 10  # Should have moved significantly
  end

  test "blob collision and eating", %{arena: arena} do
    # Add two players with different sizes
    player1_id = "player1"
    player2_id = "player2"

    {blob1_id, _blob1} = Arena.add_player(arena, player1_id)
    {blob2_id, _blob2} = Arena.add_player(arena, player2_id)

    # Make blob1 much bigger than blob2
    big_radius = 100
    small_radius = 20

    # Manually update blob sizes (this is a bit of a hack for testing)
    :sys.replace_state(arena, fn state ->
      blobs = state.blobs

      # Update blob1 to be big
      blob1 = Map.get(blobs, blob1_id)
      blob1 = %{blob1 | radius: big_radius}
      blobs = Map.put(blobs, blob1_id, blob1)

      # Update blob2 to be small and close enough to collide
      blob2 = Map.get(blobs, blob2_id)
      blob2 = %{blob2 | radius: small_radius, x: blob1.x + 50, y: blob1.y}
      blobs = Map.put(blobs, blob2_id, blob2)

      %{state | blobs: blobs}
    end)

    # Check both blobs exist before tick
    state = Arena.get_state(arena)
    assert Map.has_key?(state.blobs, blob1_id)
    assert Map.has_key?(state.blobs, blob2_id)

    # Trigger a tick manually
    Arena.update_tick(arena)

    # Check that blob2 was eaten
    state = Arena.get_state(arena)
    refute Map.has_key?(state.blobs, blob2_id)

    # Check that blob1 grew
    assert state.blobs[blob1_id].radius > big_radius
  end

  test "blob eats food", %{arena: arena} do
    # Add a player
    player_id = "test_player"
    {blob_id, _blob} = Arena.add_player(arena, player_id)

    # Make the blob bigger to ensure it can eat food
    big_radius = 50
    :sys.replace_state(arena, fn state ->
      blob = Map.get(state.blobs, blob_id)
      updated_blob = %{blob | radius: big_radius}
      %{state | blobs: Map.put(state.blobs, blob_id, updated_blob)}
    end)

    # Get the updated blob
    state = Arena.get_state(arena)
    blob = state.blobs[blob_id]
    initial_radius = blob.radius

    # Create a new food item directly on top of the player blob
    # We'll use a reference to track the food item
    food_x = blob.x
    food_y = blob.y

    # Create the food at the blob's position
    :sys.replace_state(arena, fn state ->
      # Use the next available ID from the state
      food_id = state.next_id

      food = %{
        id: food_id,
        x: food_x,
        y: food_y,
        radius: 10,
        color: "#00FF00"
      }

      # Add the test food to the state
      %{state |
        food: Map.put(state.food, food_id, food),
        next_id: state.next_id + 1
      }
    end)

    # Get the state after adding the food
    state_before = Arena.get_state(arena)

    # Find the food ID by position
    test_food_id = Enum.find_value(state_before.food, fn {id, food} ->
      if food.x == food_x and food.y == food_y, do: id, else: nil
    end)

    # Verify the food was added
    state_before = Arena.get_state(arena)
    assert Map.has_key?(state_before.food, test_food_id), "Test food should be in the arena"

    # Trigger a tick manually
    Arena.update_tick(arena)

    # Check that the specific food we placed was eaten
    state_after = Arena.get_state(arena)
    refute Map.has_key?(state_after.food, test_food_id), "The test food should be eaten"

    # Check that the blob grew
    assert state_after.blobs[blob_id].radius > initial_radius, "Blob should grow after eating food"
  end
end
