# Elixir Defense Grid - Usage Guide

This document explains how to run, test, and interact with the Elixir Defense Grid demo application.

## Prerequisites

Before running the application, ensure you have the following installed:

- Docker
- Docker Compose

That's it! All Elixir operations are performed within Docker containers, so you don't need to install Elixir locally.

## Getting Started

The application includes a Makefile with various commands to simplify operations. To get started:

1. Initialize the application:

```bash
cd app
make build
```

This command checks for prerequisites and uses an Elixir Docker container to install dependencies and compile the application.

2. Start the application:

```bash
make start
```

This starts the main application node in a Docker container. Once started, you can access the game at [http://localhost:4000/game](http://localhost:4000/game).

## Playing the Game

1. **Select an Arena**: When you first access the game, you'll see a list of available arenas with different sizes. Click "Join" to enter an arena.

2. **Place Towers**: Once in an arena, you can place towers on the grid. Select a tower type from the right panel and click on a grid cell to place it. Each tower costs resources.

3. **Spawn Enemies**: You can also spawn enemies to attack other players' towers. Select an enemy type and click on a grid cell to spawn it.

4. **Leave Arena**: Click the "Leave Arena" button to exit the current arena and return to the arena selection screen.

## Demonstrating Elixir's Features

### Distributed Actor Architecture

The application uses Elixir's OTP to implement a distributed actor system:

- Each arena, tower, enemy, and player is a separate process (actor)
- Processes communicate via message passing
- The system is supervised by a hierarchy of supervisors

To see this in action, use the debug command to connect to a running node:

```bash
make debug
```

Once connected, you can use various Erlang/Elixir commands to inspect the system:

```elixir
# List all processes
:erlang.processes() |> length()

# Get information about the registry
Registry.count(App.Game.Registry)
Registry.lookup(App.Game.Registry, "Small Arena")

# Send a message to an arena
GenServer.call({:via, Registry, {App.Game.Registry, "Small Arena"}}, :get_state)
```

### Scaling Up and Down

You can add and remove nodes to demonstrate Elixir's scaling capabilities:

```bash
# Add a node
make scaleup

# Remove a node
make scaledown
```

When you add a node, new arenas can be created on it. The system automatically distributes the load across available nodes.

### Zero Downtime Upgrades

The application supports hot code reloading, allowing you to upgrade the system without downtime. This is a built-in feature of the Erlang VM.

To demonstrate this, you can modify code and reload it while the system is running:

1. Connect to a running node with `make debug`
2. Make changes to the code
3. Compile and load the new code:

```elixir
:c.c("path/to/module")
```

The system will continue running with the new code without interruption.

### Metrics and Observability

The application includes Prometheus and Grafana for metrics collection and visualization:

```bash
make metrics
```

This command starts Prometheus and Grafana containers and opens the Grafana dashboard in your browser. Default credentials are admin/admin.

Key metrics to observe:

- Response times for different arena sizes
- Time to see game state when joining an arena
- Time per turn for processing game elements
- Node resource usage

## Common Operations

### Stopping the Application

```bash
make stop
```

### Cleaning Up

```bash
make clean
```

This removes all containers and volumes.

### Getting Help

```bash
make help
```

This displays all available commands.

## Troubleshooting

### Connection Issues

If you experience connection issues between nodes:

1. Ensure all containers are running: `docker-compose ps`
2. Check the logs: `docker-compose logs app1`
3. Verify network connectivity: `docker network inspect app_app_net`

### Performance Issues

If the game is running slowly:

1. Check resource usage: `docker stats`
2. Look at the metrics dashboard for bottlenecks
3. Consider scaling up: `make scaleup`

## Advanced Usage

### Custom Node Configuration

You can modify the `docker-compose.yml` file to customize node configurations, such as memory limits, environment variables, etc.

### Running Custom Elixir Commands

The Makefile includes an `ELIXIR_RUN` macro that makes it easy to run Elixir commands in a Docker container. If you need to run custom Elixir commands, you can use this macro:

```bash
# Example: Run a custom Mix task
cd app
make -s custom CMD="$(ELIXIR_RUN) mix some.custom.task"

# Example: Run an Elixir script
cd app
make -s custom CMD="$(ELIXIR_RUN) elixir my_script.exs"
```

To support this, you can add the following to the Makefile:

```makefile
# Run a custom command
custom:
	@$(CMD)
```

### Persistent Data

The application uses Docker volumes for persistent data. You can inspect these volumes with:

```bash
docker volume ls | grep app
```

## Conclusion

This demo application showcases Elixir's powerful features for building distributed, fault-tolerant systems. By exploring the different aspects of the application, you can gain a better understanding of how Elixir and OTP can be used to build scalable, resilient applications.
