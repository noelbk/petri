# Camera & Movement Feature

## Overview

The Camera & Movement feature implements camera centering on the player's blob, direction vector calculation from player to mouse position without clicking, and speed limitation based on blob size (bigger blobs move slower).

## Implementation Goals

- Create a camera system that centers on the player's blob
- Calculate direction vectors from player to mouse position
- Implement speed limitations based on blob size
- Add movement smoothing to prevent jittery movement

## Technical Design

### Camera Module

The core of this feature is the `PetriDish.Game.Camera` module, which handles:

- Viewport creation and management
- Coordinate transformations between world and screen space
- Entity visibility calculations
- Direction vector calculations
- Speed adjustment based on entity size

### Direction Vector Calculation

The direction vector is calculated by:
1. Converting screen coordinates to world coordinates
2. Calculating a normalized direction vector from the player's blob to the mouse position
3. Using this vector to update the blob's movement direction

### Speed Limitation

Blob speed is adjusted based on size using the formula:
```elixir
adjusted_speed = base_speed * (base_radius / blob_radius)
```

### Movement Smoothing

To prevent jittery movement, several techniques are implemented:
- Direction smoothing using weighted averages
- Gradual falloff for influence of nearby entities
- Normalized vectors for consistent movement speed

## Files Modified

- `petri_dish/lib/petri_dish/game/camera.ex` (new file)
- `petri_dish/lib/petri_dish_web/live/game_live.ex`
- `petri_dish/lib/petri_dish/game/arena.ex`
- `petri_dish/assets/js/app.js`

## Testing Strategy

Comprehensive unit tests in `petri_dish/test/petri_dish/game/camera_test.exs` verify:
- Viewport creation and manipulation
- Coordinate transformations
- Entity visibility calculations
- Direction vector calculations
- Speed adjustment based on entity size

## Usage

Players control their blob by moving the mouse. The blob will:
1. Move in the direction of the mouse cursor
2. Automatically adjust speed based on size
3. Stay centered in the viewport as it moves

## Future Enhancements

- Camera smoothing for more fluid transitions
- Zoom functionality based on blob size
- Minimap for better arena awareness
- Advanced direction prediction
