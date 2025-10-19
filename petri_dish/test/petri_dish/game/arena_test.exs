defmodule PetriDish.Game.ArenaTest do
  use ExUnit.Case, async: true
  alias PetriDish.Game.Arena

  setup do
    # Start a test Arena with a unique name for each test
    arena_name = :"Arena#{:erlang.unique_integer([:positive])}"
    {:ok, pid} = Arena.start_link(name: arena_name)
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

    # Wait a bit for the update to be processed
    :timer.sleep(50)

    # Check that the direction was updated (direction might be normalized)
    state = Arena.get_state(arena)
    {dx, dy} = state.blobs[blob_id].direction
    {new_dx, new_dy} = new_direction
    assert dx != 0 or dy != 0  # Direction should no longer be {0, 0}
    assert dx * new_dx > 0  # Same sign in x direction
    assert dy * new_dy > 0  # Same sign in y direction
  end

  test "blob movement", %{arena: arena} do
    # Add a player
    player_id = "test_player"
    {blob_id, _blob} = Arena.add_player(arena, player_id)

    # Set a direction
    direction = {1, 0}  # Move right
    Arena.update_player_direction(arena, player_id, direction)

    # Get the initial position after setting the direction
    :timer.sleep(50)  # Wait for the direction update to be processed
    state = Arena.get_state(arena)
    initial_x = state.blobs[blob_id].x

    # Wait for a few ticks
    :timer.sleep(200)

    # Check that the blob moved
    state = Arena.get_state(arena)
    assert state.blobs[blob_id].x > initial_x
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

      # Update blob2 to be small
      blob2 = Map.get(blobs, blob2_id)
      blob2 = %{blob2 | radius: small_radius, x: blob1.x + 50, y: blob1.y}
      blobs = Map.put(blobs, blob2_id, blob2)

      %{state | blobs: blobs}
    end)

    # Wait for collision detection
    :timer.sleep(200)

    # Check that blob2 was eaten
    state = Arena.get_state(arena)
    refute Map.has_key?(state.blobs, blob2_id)

    # Check that blob1 grew
    assert state.blobs[blob1_id].radius > big_radius
  end

  test "blob eats food", %{arena: arena} do
    # Add a player
    player_id = "test_player"
    {_blob_id, blob} = Arena.add_player(arena, player_id)

    # Get the initial state
    initial_state = Arena.get_state(arena)
    initial_food_count = map_size(initial_state.food)

    # Create a new food item directly on top of the player blob
    :sys.replace_state(arena, fn state ->
      # Create a new food item
      food_id = state.next_id
      food = %{
        id: food_id,
        x: blob.x,
        y: blob.y,
        radius: 10,
        color: "#00FF00"
      }

      # Add the food to the state
      %{state |
        food: Map.put(state.food, food_id, food),
        next_id: state.next_id + 1
      }
    end)

    # Wait for collision detection
    :timer.sleep(500)

    # Check that the food was eaten (removed from the state)
    state = Arena.get_state(arena)
    assert map_size(state.food) <= initial_food_count
  end
end
