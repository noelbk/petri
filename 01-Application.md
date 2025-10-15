# Elixir Petri Dishes - Requirements

## Game Concept

Each player is a circular blob floating freely in a 2 dimensional
circular petri dish arena.  Blobs may move in any direction.  If a
blob collides with another, the bigger blob eats the smaller one and
becomes bigger proportionally to the size of the blob it just ate.
The area of the eating blob increases by the area of the blocb it just
ate.  Bigger blobs move more slowly than smaller ones.  Blobs shrink
slowly constantly while moving until they reach minimum size and die.
If two equal size blobs collide, they just bump against one another.

Players can join any available arena, from small (4 players) to
large (100+ players)

The game demonstrates Elixir's distributed capabilities and
performance characteristics at different scales while maintaining
simple, engaging gameplay.

## Core Features

1. **Multiplayer Interaction**
   - Multiple independent dishes of varying sizes that players can
     choose to join
   - Arena sizes range from small (4 players) to large (100+ players)
   - Different arena sizes offer different gameplay experiences and performance characteristics
   - Players can join/leave arenas at any time
   - Simple authentication and player identification
   - Arena listing and selection interface with size indicators
   - Show an overview hex grid os all currently running arenas

3. **Visual Interface**
   - Clean 2D graphics with basic animations
   - Real-time updates of game state
   - Visual indicators for node scaling and system events
   - Minimal UI showing player stats and available actions

## Technical Requirements

1. **Distributed Architecture**
   - Each arena and blob is a process
   - Arenas can be distributed across different nodes
   - Game map within each arena divided into sectors that can span multiple nodes
   - State synchronization across the distributed system

2. **Scalability**
   - Dynamic addition/removal of nodes during gameplay
   - New arenas can be created on new nodes as demand increases
   - Existing arenas can migrate between nodes for load balancing
   - Map size and player capacity adjusts with node count
   - Graceful handling of node failures

3. **Zero Downtime Operation**
   - Hot code reloading for game mechanics
   - Continuous operation during upgrades
   - No interruption to player experience during system changes

4. **Observability**
   - Runtime debugging capabilities
   - Comprehensive metrics collection comparing performance across different arena sizes
   - Specific performance metrics including:
     - Time to see the current game state when a player joins an arena
     - Time per turn for processing all blobs
     - Metrics for each blob: 
       - time alive
       - amount of other blobs eaten by number and by mass
       - distribution of blob sizes
     - Response latency for player actions at different arena scales
   - Metrics dashboard showing response times, resource usage, and player experience in different sized arenas
   - Visual representation of system state and load distribution
   - Performance monitoring across nodes with comparative analysis
   - Demonstration of how Elixir handles different scales of concurrent processes

5. **Deployment**
   - Docker containerization
   - Makefile for all operations
   - Simple setup for demonstration purposes

## Implementation Priorities

1. Core game mechanics and distributed architecture
2. Scaling and node management
3. Observability and metrics
4. Zero downtime upgrade demonstration
5. Visual polish and user experience

This document will be expanded with specific requirements for each component as development progresses.
