# Petri Dish Game Roadmap

## Next Steps

 * Turn Mechanics: Players update direction anytime, but arena
   processes movement and collisions on tick events. Makes movement
   fair and easier to test.

 * 3d arena: Server sends arena state each turn, browser renders
   with WebGL.  Make the arena a sphere instead of a plane.  blobs are
   circular ellipsoids like water drops.

 * log analytics: display a side panel with Grafana logs and graphs
   in real time.  It should display:
    * number of blobs
    * blob size
    * blog age (longevity)
    * number of blobs/food eaten

## Project Overview

This Elixir application implements a multiplayer Petri Dish game where players control blobs that can eat smaller blobs and food to grow.

### Key Files

- **00-Development.md**: High-level goals and design style
- **01-Application.md**: Application description
- **Makefile**: Development commands (`build`, `run`, `demo`, `test`)
- **petri_dish/lib/petri_dish/game/arena.ex**: Core game logic
- **petri_dish/lib/petri_dish_web/live/game_live.ex**: LiveView interface

### Development Setup

1. Install Docker
2. Run `make build` to install dependencies
3. Run `make run` to start the server or `make demo` to start and open in browser
4. Access at http://localhost:4000

### Current Features

- Arena with blob movement and collision physics
- Food system with respawning
- AI-controlled blobs with basic behavior
- Canvas rendering of game state
- Multiplayer foundation
