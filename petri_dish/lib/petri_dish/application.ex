defmodule PetriDish.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Start the Telemetry supervisors
      PetriDishWeb.Telemetry,
      PetriDish.Telemetry,
      # Start the PubSub system
      {Phoenix.PubSub, name: PetriDish.PubSub},
      # Start the Endpoint (http/https)
      PetriDishWeb.Endpoint,
      # Start the Arena GenServer with 50ms update interval
      {PetriDish.Game.Arena, [update_interval: 50]}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PetriDish.Supervisor]

    # Attach telemetry handlers for game metrics
    PetriDish.Telemetry.attach_handlers()

    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    PetriDishWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
