defmodule PetriDish.Game.Camera do
  @moduledoc """
  Camera module for handling viewport calculations and positioning.
  Manages the player's view of the arena by centering on their blob.
  """

  @doc """
  Creates a new camera viewport centered on the given coordinates.

  ## Parameters

  - x: The x-coordinate to center on
  - y: The y-coordinate to center on
  - width: The viewport width (default: 1000)
  - height: The viewport height (default: 600)

  ## Returns

  A map containing the viewport configuration:
  - center_x: The x-coordinate of the viewport center
  - center_y: The y-coordinate of the viewport center
  - width: The viewport width
  - height: The viewport height
  """
  def create_viewport(x, y, width \\ 1000, height \\ 600) do
    %{
      center_x: x,
      center_y: y,
      width: width,
      height: height
    }
  end

  @doc """
  Updates the viewport to center on a specific entity (typically the player's blob).

  ## Parameters

  - viewport: The current viewport map
  - entity: The entity to center on (must have x and y coordinates)

  ## Returns

  An updated viewport map centered on the entity
  """
  def center_on_entity(viewport, entity) do
    %{
      center_x: entity.x,
      center_y: entity.y,
      width: viewport.width,
      height: viewport.height
    }
  end

  @doc """
  Calculates whether an entity is visible within the current viewport.

  ## Parameters

  - entity: The entity to check (must have x, y, and radius properties)
  - viewport: The current viewport map

  ## Returns

  Boolean indicating whether the entity is visible
  """
  def entity_visible?(entity, viewport) do
    screen_x = (entity.x - viewport.center_x) + viewport.width / 2
    screen_y = (entity.y - viewport.center_y) + viewport.height / 2

    screen_x + entity.radius >= 0 &&
    screen_x - entity.radius <= viewport.width &&
    screen_y + entity.radius >= 0 &&
    screen_y - entity.radius <= viewport.height
  end

  @doc """
  Converts game world coordinates to screen coordinates based on the viewport.

  ## Parameters

  - x: The x-coordinate in the game world
  - y: The y-coordinate in the game world
  - viewport: The current viewport map

  ## Returns

  A tuple {screen_x, screen_y} with the screen coordinates
  """
  def world_to_screen(x, y, viewport) do
    screen_x = (x - viewport.center_x) + viewport.width / 2
    screen_y = (y - viewport.center_y) + viewport.height / 2
    {screen_x, screen_y}
  end

  @doc """
  Converts screen coordinates to game world coordinates based on the viewport.

  ## Parameters

  - screen_x: The x-coordinate on the screen
  - screen_y: The y-coordinate on the screen
  - viewport: The current viewport map

  ## Returns

  A tuple {world_x, world_y} with the game world coordinates
  """
  def screen_to_world(screen_x, screen_y, viewport) do
    world_x = (screen_x - viewport.width / 2) + viewport.center_x
    world_y = (screen_y - viewport.height / 2) + viewport.center_y
    {world_x, world_y}
  end

  @doc """
  Calculates a direction vector from an entity to a target point.

  ## Parameters

  - entity: The source entity (must have x and y coordinates)
  - target_x: The target x-coordinate
  - target_y: The target y-coordinate

  ## Returns

  A normalized direction vector as a tuple {dx, dy}
  """
  def calculate_direction(entity, target_x, target_y) do
    # Calculate vector from entity to target
    dx = target_x - entity.x
    dy = target_y - entity.y

    # Calculate magnitude
    magnitude = :math.sqrt(dx * dx + dy * dy)

    # Normalize the vector
    if magnitude > 0 do
      {dx / magnitude, dy / magnitude}
    else
      {0, 0}
    end
  end

  @doc """
  Calculates the adjusted speed for an entity based on its size.
  Larger entities move slower than smaller ones.

  ## Parameters

  - base_speed: The base speed value
  - radius: The entity's radius
  - base_radius: The reference radius for the base speed (default: 30)

  ## Returns

  The adjusted speed value
  """
  def calculate_speed(base_speed, radius, base_radius \\ 30) do
    base_speed * (base_radius / radius)
  end
end
