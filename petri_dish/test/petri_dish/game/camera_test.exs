defmodule PetriDish.Game.CameraTest do
  use ExUnit.Case, async: true
  alias PetriDish.Game.Camera

  describe "viewport creation and manipulation" do
    test "create_viewport/4 creates a viewport with the correct properties" do
      viewport = Camera.create_viewport(100, 200, 800, 500)

      assert viewport.center_x == 100
      assert viewport.center_y == 200
      assert viewport.width == 800
      assert viewport.height == 500
    end

    test "create_viewport/2 uses default width and height" do
      viewport = Camera.create_viewport(100, 200)

      assert viewport.center_x == 100
      assert viewport.center_y == 200
      assert viewport.width == 1000
      assert viewport.height == 600
    end

    test "center_on_entity/2 centers the viewport on an entity" do
      viewport = Camera.create_viewport(0, 0, 800, 500)
      entity = %{x: 300, y: 400}

      updated_viewport = Camera.center_on_entity(viewport, entity)

      assert updated_viewport.center_x == 300
      assert updated_viewport.center_y == 400
      assert updated_viewport.width == 800
      assert updated_viewport.height == 500
    end
  end

  describe "coordinate transformations" do
    test "world_to_screen/3 converts world coordinates to screen coordinates" do
      viewport = Camera.create_viewport(100, 200, 800, 600)

      # Entity at the center of the viewport should be at the center of the screen
      {screen_x, screen_y} = Camera.world_to_screen(100, 200, viewport)
      assert screen_x == 400
      assert screen_y == 300

      # Entity to the right and below the center
      {screen_x, screen_y} = Camera.world_to_screen(300, 400, viewport)
      assert screen_x == 600
      assert screen_y == 500

      # Entity to the left and above the center
      {screen_x, screen_y} = Camera.world_to_screen(-100, 0, viewport)
      assert screen_x == 200
      assert screen_y == 100
    end

    test "screen_to_world/3 converts screen coordinates to world coordinates" do
      viewport = Camera.create_viewport(100, 200, 800, 600)

      # Center of the screen should map to the center of the viewport
      {world_x, world_y} = Camera.screen_to_world(400, 300, viewport)
      assert world_x == 100
      assert world_y == 200

      # Top-left corner of the screen
      {world_x, world_y} = Camera.screen_to_world(0, 0, viewport)
      assert world_x == -300
      assert world_y == -100

      # Bottom-right corner of the screen
      {world_x, world_y} = Camera.screen_to_world(800, 600, viewport)
      assert world_x == 500
      assert world_y == 500
    end

    test "world_to_screen/3 and screen_to_world/3 are inverse operations" do
      viewport = Camera.create_viewport(100, 200, 800, 600)
      original_world_x = 250
      original_world_y = 350

      {screen_x, screen_y} = Camera.world_to_screen(original_world_x, original_world_y, viewport)
      {world_x, world_y} = Camera.screen_to_world(screen_x, screen_y, viewport)

      assert_in_delta world_x, original_world_x, 0.001
      assert_in_delta world_y, original_world_y, 0.001
    end
  end

  describe "entity visibility" do
    test "entity_visible?/2 correctly determines if an entity is visible" do
      viewport = Camera.create_viewport(0, 0, 800, 600)

      # Entity at the center of the viewport
      entity = %{x: 0, y: 0, radius: 20}
      assert Camera.entity_visible?(entity, viewport)

      # Entity partially visible at the edge
      entity = %{x: 410, y: 0, radius: 30}
      assert Camera.entity_visible?(entity, viewport)

      # Entity just outside the viewport
      entity = %{x: 450, y: 0, radius: 20}
      refute Camera.entity_visible?(entity, viewport)

      # Large entity that extends into the viewport
      entity = %{x: 500, y: 0, radius: 100}
      assert Camera.entity_visible?(entity, viewport)
    end
  end

  describe "direction and speed calculations" do
    test "calculate_direction/3 returns a normalized direction vector" do
      entity = %{x: 100, y: 100}

      # Direction to the right
      {dx, dy} = Camera.calculate_direction(entity, 200, 100)
      assert_in_delta dx, 1.0, 0.001
      assert_in_delta dy, 0.0, 0.001

      # Direction to the top-left
      {dx, dy} = Camera.calculate_direction(entity, 0, 0)
      assert_in_delta dx, -0.7071, 0.001
      assert_in_delta dy, -0.7071, 0.001

      # Same position (no direction)
      {dx, dy} = Camera.calculate_direction(entity, 100, 100)
      assert dx == 0
      assert dy == 0
    end

    test "calculate_speed/3 adjusts speed based on entity size" do
      base_speed = 10
      base_radius = 30

      # Same as base radius - speed unchanged
      speed = Camera.calculate_speed(base_speed, base_radius)
      assert speed == base_speed

      # Larger radius - slower speed
      speed = Camera.calculate_speed(base_speed, 60)
      assert speed == 5

      # Smaller radius - faster speed
      speed = Camera.calculate_speed(base_speed, 15)
      assert speed == 20

      # Custom base radius
      speed = Camera.calculate_speed(base_speed, 40, 20)
      assert speed == 5
    end
  end
end
