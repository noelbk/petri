defmodule PetriDishWeb.Telemetry do
  use Supervisor
  import Telemetry.Metrics

  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    children = [
      # Telemetry poller will execute the given period measurements
      # every 10_000ms. Learn more here: https://hexdocs.pm/telemetry_metrics
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000}
      # Add reporters as children of your supervision tree.
      # {Telemetry.Metrics.ConsoleReporter, metrics: metrics()}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  def metrics do
    [
      # Phoenix Metrics
      summary("phoenix.endpoint.start.system_time",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.endpoint.stop.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.start.system_time",
        tags: [:route],
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.exception.duration",
        tags: [:route],
        unit: {:native, :millisecond}
      ),
      summary("phoenix.router_dispatch.stop.duration",
        tags: [:route],
        unit: {:native, :millisecond}
      ),
      summary("phoenix.socket_connected.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.channel_joined.duration",
        unit: {:native, :millisecond}
      ),
      summary("phoenix.channel_handled_in.duration",
        tags: [:event],
        unit: {:native, :millisecond}
      ),

      # Game Metrics
      summary("petri_dish.game.tick.duration",
        unit: {:native, :millisecond},
        description: "The time it takes to process a game tick"
      ),
      summary("petri_dish.game.blobs.count",
        description: "The number of blobs in the arena"
      ),
      summary("petri_dish.game.food.count",
        description: "The number of food items in the arena"
      ),
      summary("petri_dish.game.collisions.count",
        description: "The number of collisions per tick"
      ),
      summary("petri_dish.game.player.lifetime",
        unit: {:native, :millisecond},
        description: "How long a player blob survives"
      ),

      # Analytics Dashboard Metrics
      counter("petri_dish.arena.blob_count.count",
        description: "Number of blobs in the arena"),
      counter("petri_dish.arena.food_count.count",
        description: "Number of food items in the arena"),
      counter("petri_dish.arena.consumption.food_eaten",
        description: "Total number of food items eaten"),
      counter("petri_dish.arena.consumption.blobs_eaten",
        description: "Total number of blobs eaten"),

      # Add metrics for blob age distribution
      last_value("petri_dish.arena.blob_ages",
        description: "Age distribution of blobs in seconds"),
      last_value("petri_dish.arena.blob_sizes",
        description: "Size distribution of blobs")
    ]
  end

  defp periodic_measurements do
    [
      # A module, function and arguments to be invoked periodically.
      # This function must call :telemetry.execute/3 and a metric must be added above.
      {PetriDishWeb.Telemetry, :game_metrics, []}
    ]
  end

  @doc """
  Emits game metrics for telemetry.
  """
  def game_metrics do
    if Process.whereis(PetriDish.Game.Arena) do
      game_state = PetriDish.Game.Arena.get_state()

      # Emit blob count
      :telemetry.execute(
        [:petri_dish, :game, :blobs],
        %{count: map_size(game_state.blobs)},
        %{}
      )

      # Emit food count
      :telemetry.execute(
        [:petri_dish, :game, :food],
        %{count: map_size(game_state.food)},
        %{}
      )
    end
  end
end
