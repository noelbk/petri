# 3D Arena on a Sphere

This document outlines the implementation of a 3D spherical arena for the Petri Dish game.

## Overview

The game arena will be transformed from a 2D plane to the surface of a 3D sphere. Blobs will move on the sphere's surface, with positions represented using latitude and longitude coordinates in degrees.

## Coordinate System

- **Latitude**: Range from -90° (South pole) to 90° (North pole)
- **Longitude**: Range from -180° to 180°, with 0° at the prime meridian

All positions and movements will be handled in these angular coordinates, with conversion to 3D Cartesian coordinates only for rendering purposes.

## Game Mechanics Changes

### Blob Structure

Blobs will be represented with the following structure:

```elixir
blob = %{
  id: blob_id,
  latitude: latitude,     # Range: [-90, 90] degrees
  longitude: longitude,   # Range: [-180, 180] degrees
  size: size,             # Visual size and collision radius
  direction: {d_lat, d_lon}, # Change in latitude and longitude per update (in degrees)
  speed: speed,           # Base speed factor
  color: color,
  turns_alive: turns_alive,
  food_eaten: food_eaten,
  blobs_eaten: blobs_eaten
}
```

### Movement

Movement will be handled directly in angular coordinates:

1. Blobs have a direction vector in angular space (d_lat, d_lon)
2. Speed is adjusted based on blob size
3. New position is calculated by adding the direction vector multiplied by speed
4. Longitude wraps around at ±180°
5. Latitude is clamped to avoid the poles (±90°)

### Collision Detection

Collisions will be detected using great-circle distance:

1. Calculate the angular distance between blobs using the Haversine formula
2. Compare this distance to the sum of blob radii
3. If distance is less than the sum of radii, a collision has occurred

### Collision Response

When blobs collide:

1. If one blob is significantly larger, it eats the smaller one
2. If blobs are similar in size, they bounce off each other
3. Bouncing is calculated as a reflection in angular space

## Rendering

The game will be rendered using WebGL (Three.js):

1. The arena will be visualized as a sphere
2. Blobs will be rendered as spherical objects on the arena surface
3. Angular coordinates will be converted to 3D Cartesian coordinates for rendering
4. The camera will follow the player's blob, providing a view of the surrounding area

## User Interface

1. Mouse movement will be mapped to angular direction changes
2. The viewport will show a portion of the sphere around the player's blob
3. A grid of latitude and longitude lines will help with orientation

## Implementation Steps

1. Update the Arena module to use angular coordinates
2. Modify the blob data structure
3. Implement movement and collision mechanics for the sphere
4. Add WebGL rendering with Three.js
5. Update the user interface for 3D interaction
