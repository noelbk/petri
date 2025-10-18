# Petri Dish Game Roadmap

## Next Steps

 * **Camera & Movement**: Center camera on player blob. Direction
   vector from player to mouse position without clicking. Speed
   limited by blob size (bigger = slower).

 * blob movement in the demo is currently jittery.  The blob shakes
     for quite a while before moving towards food or another blob.

 * **Turn Mechanics**: Players update direction anytime, but arena
   processes movement and collisions on tick events. Makes movement
   fair and easier to test.

 * **Rendering**: Server sends arena state each turn, browser
   renders with WebGL.

 * log analytics: display a side panel with Grafana logs and graphs
   in real time.  It should display:
    * number of blobs
    * blob size
    * blog age (longevity)
    * number of blobs/food eaten

 *  make build: replace make init with build that should download and
    compile all resources ready to run.  That should be a
    prerequisite for make start.  Actually rename make start to make
    run.  Make run is a prerequisite for make demo.

## Project Overview

This Elixir application implements a multiplayer Petri Dish game where players control blobs that can eat smaller blobs and food to grow.

### Key Files

- **00-Development.md**: High-level goals and design style
- **01-Application.md**: Application description
- **Makefile**: Development commands (`init`, `start`, `demo`, `test`)
- **petri_dish/lib/petri_dish/game/arena.ex**: Core game logic
- **petri_dish/lib/petri_dish_web/live/game_live.ex**: LiveView interface

### Development Setup

1. Install Docker
2. Run `make init` to install dependencies
3. Run `make demo` to start the server and open in browser
4. Access at http://localhost:4000

### Current Features

- Arena with blob movement and collision physics
- Food system with respawning
- AI-controlled blobs with basic behavior
- Canvas rendering of game state
- Multiplayer foundation
