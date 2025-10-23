defmodule PetriDish.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Start the Registry for distributed processes
      {Registry, keys: :unique, name: PetriDish.Registry},
      # Start the Telemetry supervisors
      PetriDishWeb.Telemetry,
      PetriDish.Telemetry,
      # Start the PubSub system
      {Phoenix.PubSub, name: PetriDish.PubSub},
      # Start the Endpoint (http/https)
      PetriDishWeb.Endpoint,
      # Start the ArenaRegistry
      PetriDish.Game.ArenaRegistry,
      # Start the ArenaSupervisor
      PetriDish.Game.ArenaSupervisor
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PetriDish.Supervisor]

    # Attach telemetry handlers for game metrics
    PetriDish.Telemetry.attach_handlers()

    supervisor = Supervisor.start_link(children, opts)

    # Start default arenas
    start_default_arenas()

    supervisor
  end

  # Start default arenas with different sizes
  defp start_default_arenas do
    # Arena 1 - Tiny
    PetriDish.Game.ArenaSupervisor.start_arena(
      :tiny_arena,
      [display_name: "Tiny Arena", arena_radius: 800, max_players: 8, update_interval: 50]
    )

    # Arena 2 - Small
    PetriDish.Game.ArenaSupervisor.start_arena(
      :small_arena,
      [display_name: "Small Arena", arena_radius: 1200, max_players: 12, update_interval: 50]
    )

    # Arena 3 - Medium
    PetriDish.Game.ArenaSupervisor.start_arena(
      :medium_arena,
      [display_name: "Medium Arena", arena_radius: 1800, max_players: 18, update_interval: 50]
    )

    # Arena 4 - Large
    PetriDish.Game.ArenaSupervisor.start_arena(
      :large_arena,
      [display_name: "Large Arena", arena_radius: 2400, max_players: 24, update_interval: 50]
    )

    # Arena 5 - Huge
    PetriDish.Game.ArenaSupervisor.start_arena(
      :huge_arena,
      [display_name: "Huge Arena", arena_radius: 3000, max_players: 30, update_interval: 50]
    )

    # Arena 6 - Massive
    PetriDish.Game.ArenaSupervisor.start_arena(
      :massive_arena,
      [display_name: "Massive Arena", arena_radius: 3600, max_players: 36, update_interval: 50]
    )
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    PetriDishWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
