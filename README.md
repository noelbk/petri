# Elixir Petri Dish Game

A demonstration of Elixir's distributed capabilities through a simple Petri dish simulation game.

## Game Concept

Players control circular blobs in a 2D petri dish arena. Bigger blobs eat smaller ones and grow larger. Blobs constantly shrink while moving until they reach minimum size. The game features:

- AI-controlled blobs that avoid bigger blobs and pursue smaller ones
- Stationary food blobs that respawn periodically
- Player-centered viewport with mouse controls
- Multiplayer support

## Features

- **Core Game Mechanics**
  - Blob movement and collision physics
  - Size-based eating mechanics
  - Shrinking over time
  - Food respawning

- **AI Behavior**
  - Avoidance of larger blobs
  - Pursuit of smaller blobs and food
  - Dynamic decision making

- **Web Interface**
  - Real-time visualization using Canvas
  - Player-centered viewport
  - Mouse-based controls

- **Technical Features**
  - Phoenix LiveView for real-time updates
  - GenServer-based game state management
  - Telemetry metrics for performance monitoring
  - Docker containerization

## Prerequisites

- Docker and Docker Compose (for containerized deployment)

## Getting Started

### Setup

1. Clone the repository:
   ```
   git clone <repository-url>
   cd petri_dish
   ```

2. Create the Phoenix project structure:
   ```
   make setup
   ```

3. Initialize the project:
   ```
   make init
   ```

### Running the Game

1. Start the application:
   ```
   make up
   ```

2. Open your browser and navigate to [http://localhost:4000](http://localhost:4000)

3. Control your blob by moving your mouse - your blob will follow the cursor

4. Eat smaller blobs and food to grow larger

5. Avoid larger blobs or they will eat you!

6. Stop the application when done:
   ```
   make down
   ```

### Testing

Run the test suite:
```
make test
```

## Project Structure

- `lib/petri_dish/game/arena.ex` - Arena GenServer that manages the game state
- `lib/petri_dish_web/live/game_live.ex` - LiveView for the game interface
- `lib/petri_dish_web/live/game_live.html.heex` - HTML template for the game
- `lib/petri_dish/pub_sub.ex` - PubSub module for broadcasting game state updates

## Makefile Commands

Run `make help` to see all available commands:

- `make setup` - Create a new Phoenix project with LiveView
- `make init` - Initialize the project (install dependencies)
- `make start` - Start the Phoenix server using Docker Compose
- `make stop` - Stop the Phoenix server
- `make up` - Start all services using Docker Compose
- `make down` - Stop and remove all services
- `make logs` - View logs from all services
- `make ps` - List running services
- `make test` - Run tests
- `make clean` - Remove generated files

## Future Enhancements

See the [ROADMAP.md](petri_dish/ROADMAP.md) file for a detailed development roadmap, including:

- Multiple arenas with different themes and mechanics
- Distributed architecture for handling more players
- Player authentication and persistent profiles
- Leaderboards and tournaments
- Power-ups and different game modes
- Mobile-friendly interface
- Zero-downtime deployments
