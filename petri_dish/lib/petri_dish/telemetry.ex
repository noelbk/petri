defmodule PetriDish.Telemetry do
  @moduledoc """
  Telemetry module for PetriDish.
  Handles metrics collection and reporting for the game.
  """

  use Supervisor
  import Telemetry.Metrics

  @doc """
  Starts the telemetry supervisor.
  """
  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    children = [
      # Telemetry poller for periodic metrics
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns a list of metrics for the Phoenix LiveDashboard.
  """
  def metrics do
    [
      # Arena metrics
      counter("petri_dish.arena.blob_count.count",
        description: "Number of blobs in the arena"),
      counter("petri_dish.arena.food_count.count",
        description: "Number of food items in the arena"),

      # Consumption metrics
      counter("petri_dish.arena.consumption.food_eaten",
        description: "Total number of food items eaten"),
      counter("petri_dish.arena.consumption.blobs_eaten",
        description: "Total number of blobs eaten"),

      # Phoenix metrics
      summary("phoenix.endpoint.stop.duration",
        unit: {:native, :millisecond},
        description: "Phoenix endpoint stop duration"),
      summary("phoenix.router_dispatch.stop.duration",
        tags: [:route],
        unit: {:native, :millisecond},
        description: "Phoenix router dispatch stop duration"),

      # VM Metrics
      summary("vm.memory.total", unit: {:byte, :kilobyte}, description: "VM memory usage"),
      summary("vm.total_run_queue_lengths.total", description: "VM total run queue length"),
      summary("vm.total_run_queue_lengths.cpu", description: "VM CPU run queue length"),
      summary("vm.total_run_queue_lengths.io", description: "VM IO run queue length")
    ]
  end

  @doc """
  Returns a list of periodic measurements to be taken.
  """
  defp periodic_measurements do
    [
      # A function to measure VM stats periodically
      {__MODULE__, :measure_vm_stats, []}
    ]
  end

  @doc """
  Measures VM statistics.
  """
  def measure_vm_stats do
    # Measure memory usage
    try do
      :telemetry.execute(
        [:vm, :memory],
        %{total: :erlang.memory(:total)},
        %{}
      )

      # Measure run queue lengths
      case :erlang.statistics(:total_run_queue_lengths) do
        {total, cpu, io} ->
          :telemetry.execute(
            [:vm, :total_run_queue_lengths],
            %{total: total, cpu: cpu, io: io},
            %{}
          )
        _ ->
          # Handle case where statistics are not available in this format
          :telemetry.execute(
            [:vm, :total_run_queue_lengths],
            %{total: 0, cpu: 0, io: 0},
            %{}
          )
      end
    rescue
      e ->
        # Log the error but don't crash the telemetry process
        IO.puts("Error measuring VM stats: #{inspect(e)}")
    end
  end

  @doc """
  Attaches handlers for custom game metrics.
  Should be called during application startup.
  """
  def attach_handlers do
    # Attach handlers for arena metrics
    :telemetry.attach(
      "arena-blob-count-handler",
      [:petri_dish, :arena, :blob_count],
      &handle_arena_blob_count/4,
      nil
    )

    :telemetry.attach(
      "arena-food-count-handler",
      [:petri_dish, :arena, :food_count],
      &handle_arena_food_count/4,
      nil
    )

    :telemetry.attach(
      "arena-consumption-handler",
      [:petri_dish, :arena, :consumption],
      &handle_arena_consumption/4,
      nil
    )
  end

  # Telemetry event handlers

  # Store the last values to only log changes
  @blob_count_cache :blob_count_cache
  @food_count_cache :food_count_cache
  @food_eaten_cache :food_eaten_cache
  @blobs_eaten_cache :blobs_eaten_cache

  defp handle_arena_blob_count(_event, measurements, metadata, _config) do
    # Get the last blob count from the process dictionary
    last_count = Process.get(@blob_count_cache)

    # Only log if the count has changed
    if last_count != measurements.count do
      # Log blob count for debugging
      IO.puts("Arena blob count: #{measurements.count} (Arena: #{inspect(metadata.arena_id)})")

      # Store the new count
      Process.put(@blob_count_cache, measurements.count)
    end

    # Here you would typically send this to your metrics system
    # For Grafana integration, this would be exported to Prometheus
  end

  defp handle_arena_food_count(_event, measurements, metadata, _config) do
    # Get the last food count from the process dictionary
    last_count = Process.get(@food_count_cache)

    # Only log if the count has changed
    if last_count != measurements.count do
      # Log food count for debugging
      IO.puts("Arena food count: #{measurements.count} (Arena: #{inspect(metadata.arena_id)})")

      # Store the new count
      Process.put(@food_count_cache, measurements.count)
    end

    # Here you would typically send this to your metrics system
  end

  defp handle_arena_consumption(_event, measurements, metadata, _config) do
    # Get the last consumption values from the process dictionary
    # Initialize to nil if not set yet
    last_food_eaten = Process.get(@food_eaten_cache)
    last_blobs_eaten = Process.get(@blobs_eaten_cache)

    # Only log if either value has changed or if this is the first time (values are nil)
    if last_food_eaten != measurements.food_eaten || last_blobs_eaten != measurements.blobs_eaten do
      # Log consumption stats for debugging
      IO.puts("Arena consumption - Food eaten: #{measurements.food_eaten}, Blobs eaten: #{measurements.blobs_eaten} (Arena: #{inspect(metadata.arena_id)})")

      # Store the new values
      Process.put(@food_eaten_cache, measurements.food_eaten)
      Process.put(@blobs_eaten_cache, measurements.blobs_eaten)
    end

    # Here you would typically send this to your metrics system
  end
end
