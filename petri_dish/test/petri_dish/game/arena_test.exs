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

    # Set the blob to a known position using the public API
    :ok = Arena.set_blob_position(arena, blob_id, 0, 0)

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

    # Set the blob to a known position using the public API
    :ok = Arena.set_blob_position(arena, blob_id, 0, 0)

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
    assert state.blobs[blob_id].x > initial_x  # Should have moved significantly
  end

  test "blob collision and eating", %{arena: arena} do
    # Add two players with different sizes
    player1_id = "player1"
    player2_id = "player2"

    {blob1_id, _blob1} = Arena.add_player(arena, player1_id)
    {blob2_id, _blob2} = Arena.add_player(arena, player2_id)

    # Make blob1 much bigger than blob2 using the public API
    big_radius = 100
    small_radius = 20

    :ok = Arena.set_blob_size(arena, blob1_id, big_radius)
    :ok = Arena.set_blob_position(arena, blob1_id, 0, 0)

    :ok = Arena.set_blob_size(arena, blob2_id, small_radius)
    :ok = Arena.set_blob_position(arena, blob2_id, 50, 0)  # Close enough to collide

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

    # Make the blob bigger to ensure it can eat food using the public API
    big_radius = 50
    :ok = Arena.set_blob_size(arena, blob_id, big_radius)
    :ok = Arena.set_blob_position(arena, blob_id, 0, 0)

    # Get the updated blob
    state = Arena.get_state(arena)
    blob = state.blobs[blob_id]
    initial_radius = blob.radius

    # Add food at the blob's position using the public API
    test_food_id = Arena.add_food_at_position(arena, blob.x, blob.y, radius: 10)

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
