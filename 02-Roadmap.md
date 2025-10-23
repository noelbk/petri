# Petri Dish Game Roadmap

## Development Guidelines (Important)

* **Docker First Approach**
  * Always use Docker containers for development, testing, and deployment
  * Use Makefile targets for all operations (not direct mix commands)
  * This ensures consistent environment and easier distributed testing
  * Docker-based workflow aligns with the project's goal of demonstrating distributed capabilities

* **Task Completion Process**
  * **At the start of every task**: Acknowledge that you understand the completion checklist requirements by stating: "I acknowledge the task completion checklist: run tests, verify docs, update roadmap/changelog"
  * Before claiming a task is complete, do this checklist and display that all items are checked:
    - [ ] Run all tests: make test_all
    - [ ] Verify documents are correct
    - [ ] Update roadmap and changelog
  * Create a checklist in the Roadmap for all steps of a task
  * Mark steps as completed as you progress through the task
  * Never claim a task is complete until all checklist items are checked

## Next Steps

### Core Elixir Features (High Priority)

* **Distributed Actor Architecture**
  * Implement multiple independent arenas of varying sizes
  * Make each arena and blob a separate process
  * Allow players to choose which arena to join
  * Add registry for managing multiple arenas

* **Scaling Capabilities**
  * Add functionality to scale up/down by adding/removing nodes
  * Implement arena migration between nodes
  * Create Makefile targets for scaling operations

* **Zero Downtime Upgrades**
  * Implement hot code reloading mechanisms
  * Add demonstration capabilities for upgrading while the game runs

### Game Enhancements (Medium Priority)

* **3D Arena**
  * Server sends arena state each turn, browser renders with WebGL
  * Make the arena a sphere instead of a plane
  * Render blobs as circular ellipsoids like water drops
  * Update collision detection for spherical geometry

* **Enhanced Debugging Capabilities**
  * Add runtime debugging tools
  * Implement a debug console or interface

### Testing Improvements (Immediate)

* ✅ **Isolated Test Environment**
  * [x] Created docker-compose.test.yml for isolated testing
  * [x] Updated Makefile to use isolated test configuration
  * [x] Fixed test cleanup to work even when tests fail
  * [x] Removed obsolete docker-compose version attribute
  * [x] Fixed MetricsControllerTest for multi-arena architecture
  * [x] All 33 tests pass with 0 failures

* **Metrics Testing**
  * Add unit tests for telemetry module
  * Add unit tests for metrics controller
  * Test metrics collection and reporting

* **Grafana Integration Testing**
  * Add functional tests for Grafana dashboard
  * Test Prometheus data collection
  * Verify metrics visualization

## Completed Features

* ✅ **Redesigned Home Screen with Automatic Arena Joining**
  * [x] Players automatically join a random arena on page load
  * [x] Added "Leave Arena" button to return to home screen
  * [x] Home screen displays all running arenas as clickable miniature thumbnails
  * [x] Clicking an arena thumbnail directly joins that arena
  * [x] Arena thumbnails show live miniature view with animated blobs and food
  * [x] Fixed GameLive tests to work with arena-specific element IDs
  * [x] Updated roadmap with task completion acknowledgment requirement

* ✅ **Documentation Structure and Development Guidelines**
  * [x] Add Docker First Approach guidelines to the roadmap
  * [x] Create simplified documentation structure with features/ directory
  * [x] Add concise feature documentation for core Elixir features
  * [x] Move camera_and_movement.md to features directory
  * [x] Run tests to verify changes don't break functionality
  * [x] Update ChangeLog.md with completed work

* ✅ **Log Analytics Dashboard**
  * Display a side panel with Grafana logs and graphs in real time
  * Show number of blobs and food
  * Track blob size distribution
  * Monitor blob age (longevity)
  * Count number of blobs/food eaten
  * Per-blob metrics for food eaten, blobs eaten, and age
  * Grafana dashboard with multiple panels
  * Prometheus integration for metrics collection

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
- Turn Mechanics: Players update direction anytime, but arena processes movement and collisions on tick events, making gameplay fair and easier to test
