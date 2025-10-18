# Camera & Movement Feature Documentation

This document describes the implementation of the Camera & Movement feature for the Petri Dish game, which was item #1 in the project roadmap.

## Overview

The Camera & Movement feature implements:

1. Camera centering on the player's blob
2. Direction vector calculation from player to mouse position without clicking
3. Speed limitation based on blob size (bigger blobs move slower)

## Implementation Details

### Camera Module

The core of this feature is the new `PetriDish.Game.Camera` module, which encapsulates all camera-related functionality:

- Viewport creation and management
- Coordinate transformations between world and screen space
- Entity visibility calculations
- Direction vector calculations
- Speed adjustment based on entity size

### Direction Vector Calculation

The direction vector is calculated as follows:

1. The client (browser) sends mouse position to the server via LiveView
2. The server converts screen coordinates to world coordinates
3. The server calculates a normalized direction vector from the player's blob to the mouse position
4. This direction vector is used to update the blob's movement direction

This approach ensures that:
- The player can change direction simply by moving the mouse (no clicking required)
- Direction calculation is consistent and accurate
- The server maintains authority over game state

### Speed Limitation

Blob speed is adjusted based on size using the formula:

```elixir
adjusted_speed = base_speed * (base_radius / blob_radius)
```

This creates a natural gameplay balance where:
- Smaller blobs are more agile and can move quickly
- Larger blobs are more powerful but move slower
- Players must balance the advantages of size against mobility

### Movement Smoothing

To prevent jittery movement, especially for AI-controlled blobs, we implemented several smoothing techniques:

1. **Direction Smoothing**: AI blob directions are smoothed using a weighted average of the current and new directions:
   ```elixir
   smoothed_x = current_dx * smoothing_factor + new_dx * (1 - smoothing_factor)
   smoothed_y = current_dy * smoothing_factor + new_dy * (1 - smoothing_factor)
   ```

2. **Gradual Falloff**: The influence of nearby entities is calculated with a more gradual falloff to prevent sudden direction changes:
   ```elixir
   # Instead of: weight = factor / distance
   weight = factor / (distance + buffer)
   ```

3. **Normalized Vectors**: All direction vectors are normalized to ensure consistent movement speed regardless of direction.

These techniques work together to create smooth, natural-looking movement for all blobs in the game.

### Visual Feedback

The implementation includes visual feedback to help players understand the movement mechanics:

- A direction indicator shows the current movement direction
- A dashed line shows the path from the player's blob to the mouse cursor
- The camera smoothly follows the player's blob

## Files Modified

1. `petri_dish/lib/petri_dish/game/camera.ex` (new file)
   - Core camera functionality
   - Coordinate transformations
   - Direction and speed calculations

2. `petri_dish/lib/petri_dish_web/live/game_live.ex`
   - Updated to use the Camera module
   - Improved direction vector handling

3. `petri_dish/lib/petri_dish/game/arena.ex`
   - Updated to use Camera.calculate_speed for consistent speed calculations

4. `petri_dish/assets/js/app.js`
   - Enhanced visual feedback
   - Improved mouse handling
   - Added direction indicators

## Testing

The implementation includes comprehensive unit tests in `petri_dish/test/petri_dish/game/camera_test.exs` that verify:

- Viewport creation and manipulation
- Coordinate transformations
- Entity visibility calculations
- Direction vector calculations
- Speed adjustment based on entity size

## Usage

Players can now control their blob by simply moving the mouse. The blob will:

1. Move in the direction of the mouse cursor
2. Automatically adjust speed based on size
3. Stay centered in the viewport as it moves

No clicking is required to change direction, making the controls more intuitive and responsive.

## Future Improvements

Potential future enhancements to this feature could include:

- Camera smoothing for more fluid transitions
- Zoom functionality based on blob size
- Minimap for better arena awareness
- Advanced direction prediction
