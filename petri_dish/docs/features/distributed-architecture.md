# Distributed Actor Architecture Feature

## Overview

The Distributed Actor Architecture feature implements a fully distributed system for the Petri Dish game, leveraging Elixir's OTP capabilities. This feature allows the game to run across multiple nodes, with each arena and blob operating as an independent process.

## Implementation Goals

- Create multiple independent arenas of varying sizes
- Make each arena and blob a separate process
- Allow players to choose which arena to join
- Add registry for managing multiple arenas
- Ensure fault tolerance and resilience

## Technical Design

### Arena Registry

A distributed registry will be implemented to track all active arenas in the system. This registry will:

- Allow dynamic creation and removal of arenas
- Provide discovery mechanisms for clients to find available arenas
- Track arena metadata (size, player count, etc.)
- Handle node failures gracefully

### Process Hierarchy

The system will use a supervision tree with the following structure:

```
Application Supervisor
├── Arena Registry
├── Arena Supervisor
│   ├── Arena 1
│   │   ├── Blob Supervisor 1
│   │   │   ├── Player Blob 1
│   │   │   ├── Player Blob 2
│   │   │   ├── AI Blob 1
│   │   │   └── ...
│   │   └── Food Supervisor 1
│   │       ├── Food Item 1
│   │       ├── Food Item 2
│   │       └── ...
│   ├── Arena 2
│   │   └── ...
│   └── ...
└── Player Session Supervisor
    ├── Player Session 1
    ├── Player Session 2
    └── ...
```

### Process Communication

- Arenas will broadcast state updates to subscribed clients
- Blobs will communicate with their parent arena for movement and collision detection
- The registry will use distributed Elixir features for cross-node communication
- Phoenix PubSub will be used for real-time updates to clients

## Implementation Plan

1. Refactor the existing Arena module to be a proper GenServer with supervision
2. Create a BlobServer module to represent individual blobs as processes
3. Implement the ArenaRegistry as a distributed registry
4. Update the LiveView interface to allow arena selection
5. Modify the supervision tree to support the new process hierarchy

## Files to Modify

- `petri_dish/lib/petri_dish/application.ex` - Update supervision tree
- `petri_dish/lib/petri_dish/game/arena.ex` - Refactor for distributed operation
- `petri_dish/lib/petri_dish/game/blob_server.ex` - New file for blob processes
- `petri_dish/lib/petri_dish/game/arena_registry.ex` - New file for arena registry
- `petri_dish/lib/petri_dish_web/live/game_live.ex` - Update for arena selection

## Testing Strategy

- Unit tests for each component (Arena, BlobServer, ArenaRegistry)
- Integration tests for process communication
- Distributed tests across multiple nodes
- Fault tolerance tests (process crashes, node failures)

## Future Enhancements

- Dynamic arena creation based on load
- Arena migration between nodes for load balancing
- Player persistence across sessions
- Arena specialization (different rules, environments)
